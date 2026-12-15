import std/[json, os, osproc, sets, strutils, tables, tempfiles]
import nifkit/[document, json_export]
import nifoy/[assets, capacitor, files, frameworks, initialize, ionic, licenses, selection, sources, watch]

const
  NimblePkgVersion {.strdefine.} = "0.2.1"
  AddUsage = "nifoy add [--dev] PACKAGE[@VERSION]"
  InitUsage = "nifoy init [DIRECTORY] [--framework NAME]"

type Project = object
  root, path, lock: string
  inputs: Selection
  config: JsonNode
  tree: NifDocument
  adapter: FrameworkAdapter

proc invalid(message: string) {.noreturn.} =
  raise newException(ValueError, message)

proc run(command: string; args: openArray[string]; directory: string) =
  let process = startProcess(command, directory, args, options = {poUsePath, poParentStreams})
  defer: process.close()
  let status = process.waitForExit()
  if status != 0: invalid(command & " exited with status " & $status)

proc loadProject(inputs: Selection): Project =
  result.inputs = inputs
  result.root = inputs.projectRoot()
  result.path = inputs.configPath(result.root)
  result.lock = result.path.changeFileExt("lock.json")
  result.tree = parseNif(readFile(result.path))
  result.config = result.tree.renderJson().parseJson()
  if result.config.kind != JObject: invalid(result.path & " must contain a JSON object")
  if inputs.entry.len > 0:
    result.config["entry"] = %relativePath(inputs.entry, result.root, '/')
  result.adapter = selectFramework(result.config)

proc generateSettings(project: Project; required = false) =
  generateIonic(project.root, project.config, required, project.inputs.mobile)

proc matchingLock(lock: string; wanted: JsonNode): bool =
  if lock.len == 0: return false
  let root = lock.parseJson(){"packages", ""}
  root != nil and root{"dependencies"} == wanted["dependencies"] and
    root{"devDependencies"} == wanted["devDependencies"]

proc syncDependencies(project: Project; testing = false): string =
  let web = project.root / WebDir
  let wanted = project.adapter.manifest(project.config)
  let runner = project.adapter.testPackage
  if testing and runner notin wanted["devDependencies"] and runner notin wanted["dependencies"]:
    invalid("install the test runner with nifoy add --dev " & runner)
  let packageText = wanted.pretty() & "\n"
  let saved = project.lock
  let working = web / "package-lock.json"
  let marker = web / ".dependencies"
  let lock = if fileExists(saved): readFile(saved) else: ""
  writeChanged(web / "package.json", packageText)
  if lock.len != 0: writeChanged(working, lock)
  if lock.len != 0 and fileExists(marker) and readFile(marker) == packageText & lock and
      fileExists(web / project.adapter.installedFile) and
      (not testing or fileExists(web / project.adapter.testInstalledFile)):
    return lock
  let command = if matchingLock(lock, wanted): "ci" else: "install"
  run("npm", [command, "--include=dev", "--no-audit", "--no-fund"], web)
  result = readFile(working)
  writeChanged(marker, packageText & result)

proc buildSources(project: Project; testing: bool; command: var Command): Assets =
  if not testing and (project.config{"framework"}.getStr() == "ionic-react" or
      project.inputs.mobile != default(array[2, string])):
    project.generateSettings()
  let anchor = if fileExists(project.root / ConfigName): ConfigName else: project.path.extractFilename
  var plan = project.adapter.plan(project.root, project.config, testing, anchor)
  if plan.resolveTestArgs != nil:
    command.args = plan.resolveTestArgs(command.args)
  let web = project.root / workDir(testing)
  let stage = createTempDir("nifoy-js-", "")
  defer: removeDir(stage)
  for index, item in plan.modules:
    let destination = stage / $index / item.output.extractFilename
    createDir(destination.parentDir)
    run("nim", ["js", "--hints:off", "--nimcache:" & web / ".nimcache" / $index,
                "-o:" & destination, item.path], project.root)
  let lock = syncDependencies(project, testing)

  plan.assets.publish()
  var generated = newJArray()
  var present: HashSet[string]
  for index, item in plan.modules:
    writeChanged(web / item.output, readFile(stage / $index / item.output.extractFilename))
    generated.add %item.output
    present.incl item.output
  for path, content in plan.sources:
    writeChanged(web / path, content)
    generated.add %path
    present.incl path
  # Publish startup files only after the sources they reference are in place.
  for path, content in plan.support:
    writeChanged(web / path, content)

  let generatedList = web / ".generated.json"
  if fileExists(generatedList):
    for item in readFile(generatedList).parseJson():
      let previous = item.getStr()
      if previous.len != 0 and previous notin present and previous notin plan.assets and
          not previous.isAbsolute and not previous.normalizedPath().startsWith(".." & $DirSep) and
          previous.splitFile.ext in project.adapter.sourceExtensions and
          previous notin plan.support and
          not previous.startsWith("node_modules/") and fileExists(web / previous):
        removeFile(web / previous)
  writeChanged(generatedList, $generated & "\n")
  writeChanged(project.lock, lock)
  result = move(plan.assets)

proc watchProject(project: Project; action: string; args: seq[string]; request: Command) =
  let root = project.root
  let testing = action == "test"
  let web = root / workDir(testing)
  var watched = watchDirs(root, project.config, testing)
  var previous = sourceTimes(root, watched, project.inputs)
  proc launch(command: Command): Process =
    startProcess(command.program, web, command.args, options = {poUsePath, poParentStreams})
  var command = request
  var assets = buildSources(project, testing, command)
  var server = launch(command)
  defer:
    if server.running(): server.terminate()
    server.close()
  while server.running():
    sleep(250)
    try:
      let latest = sourceTimes(root, watched, project.inputs)
      if latest != previous or assets.refresh():
        previous = latest
        let updated = loadProject(project.inputs)
        var nextCommand = updated.adapter.command(action, args)
        if nextCommand != request:
          invalid("restart nifoy to use the new frontend command")
        let nextWatch = watchDirs(root, updated.config, testing)
        if nextWatch != watched:
          watched = nextWatch
          previous = sourceTimes(root, watched, project.inputs)
        assets = buildSources(updated, testing, nextCommand)
        # A selected NIF test may have changed its extension or explicit output.
        if nextCommand != command:
          server.terminate()
          discard server.waitForExit()
          server.close()
          command = nextCommand
          server = launch(command)
    except CatchableError as error:
      stderr.writeLine error.msg
  if server.peekExitCode() != 0: invalid("frontend process exited unsuccessfully")

proc frontend(project: Project; action: string; args: seq[string]) =
  let testing = action == "test"
  let web = project.root / workDir(testing)
  var command = project.adapter.command(action, args)
  case command.preparation
  of watchSources:
    watchProject(project, action, args, command)
    return
  of generateOnce:
    discard buildSources(project, testing, command)
  of dependenciesOnly, previewBundle:
    if testing or project.inputs.config.len > 0 or command.preparation == previewBundle or not fileExists(web / project.adapter.installedFile):
      let lock = syncDependencies(project, testing)
      if testing: createDir(web)
      writeChanged(project.lock, lock)
    if command.preparation == previewBundle:
      for path, content in project.adapter.previewFiles(project.root, project.config):
        writeChanged(web / path, content)
  run(command.program, command.args, web)

proc capacitorCommand(inputs: Selection; args: seq[string]) =
  if args.len == 0 or args[0] in ["--help", "-h"]:
    echo "Usage: ", CapUsage
    echo "add, sync and copy build the web app first. open launches the native IDE."
    return
  let project = loadProject(inputs)
  project.generateSettings()
  let plan = planCap(project.root, project.config, args)
  if plan.install.len > 0:
    run("npm", [plan.install, "--include=dev", "--no-audit", "--no-fund"], project.root)
  if not fileExists(project.root / CapCli):
    invalid("could not find the project's Capacitor CLI after npm installation")
  if plan.build:
    frontend(project, "build", @[])
  run("node", plan.args, project.root)

proc keyIndex(node: NifNode; key: string): int =
  for index in 0 ..< node.len:
    if node[index][0].text == key: return index
  -1

proc addPackage(project: Project; specifier: string; dev: bool) =
  let group = if dev: "devDependencies" else: "dependencies"
  let separator = specifier.rfind('@')
  let name = if separator > 0: specifier[0 ..< separator] else: specifier
  let version = if separator > 0: specifier[separator + 1 .. ^1] else: "latest"
  let parts = name.split('/')
  if (name.startsWith("@") and parts.len != 2) or
      (not name.startsWith("@") and parts.len != 1) or name.len == 0 or version.len == 0:
    invalid("expected a package name with an optional @version")
  for index, part in parts:
    let value = if index == 0 and part.startsWith("@"): part[1 .. ^1] else: part
    if value.len == 0 or value[0] in {'.', '_'}:
      invalid("invalid npm package name")
    for ch in value:
      if ch notin {'a'..'z', '0'..'9', '-', '_', '.', '~'}: invalid("invalid npm package name")

  var objectNode: NifNode
  for candidate in project.tree:
    if candidate.kind == nfCompound and candidate.tag == "oconstr":
      objectNode = candidate
    elif candidate.kind == nfCompound and candidate.tag == ".lang" and candidate.len == 2:
      objectNode = candidate[1]
  let other = objectNode.keyIndex(if dev: "dependencies" else: "devDependencies")
  if other >= 0:
    let previous = objectNode[other][1]
    if previous.kind != nfCompound or previous.tag != "oconstr":
      invalid("package dependencies must be an object")
    let existing = previous.keyIndex(name)
    if existing >= 0: discard previous.remove(existing)
  let index = objectNode.keyIndex(group)
  var deps: NifNode
  if index < 0:
    let field = project.tree.newCompound("kv")
    field.add project.tree.newString(group)
    deps = project.tree.newCompound("oconstr")
    field.add deps
    objectNode.add field
  else:
    deps = objectNode[index][1]
    if deps.kind != nfCompound or deps.tag != "oconstr":
      invalid(group & " must be an object")
  let old = deps.keyIndex(name)
  if old < 0:
    let field = project.tree.newCompound("kv")
    field.add project.tree.newString(name)
    field.add project.tree.newString(version)
    deps.add field
  else:
    deps[old][1] = project.tree.newString(version)

  var updated = project
  updated.config = project.tree.renderJson().parseJson()
  let lock = syncDependencies(updated)
  writeChanged(project.path, updated.tree.renderNif() & "\n")
  writeChanged(project.lock, lock)

proc initCommand(args: seq[string]) =
  var directory, framework: string
  var i = 1
  while i < args.len:
    let arg = args[i]
    if arg in ["-h", "--help"]:
      echo "Usage: ", InitUsage
      echo "Frameworks: react (default), solid, ionic-react"
      return
    elif arg == "--framework" and framework.len == 0 and i + 1 < args.len:
      inc i
      framework = args[i]
      if framework.len == 0: invalid("usage: " & InitUsage)
    elif not arg.startsWith("-") and arg.len > 0 and directory.len == 0:
      directory = arg
    else:
      invalid("usage: " & InitUsage)
    inc i
  if directory.len == 0: directory = "."
  if framework.len == 0: framework = "react"
  initProject(directory, framework)
  echo "Created ", framework, " project in ", directory
  echo "Run nifoy dev or nifoy build from the project directory."

proc main() =
  var args = commandLineParams()
  let inputs = selectInputs(args)
  if args.len == 0 or args[0] in ["-h", "--help"]:
    echo "Usage: ", InitUsage
    echo "       nifoy (dev | build | preview) [OPTIONS...]"
    echo "       nifoy vite [COMMAND] [OPTIONS...]"
    echo "       nifoy test [FILTERS...] [--watch | --ui] [--coverage] [OPTIONS...]"
    echo "       nifoy ionic config"
    echo "       ", CapUsage
    echo "       ", AddUsage
    echo "       nifoy normalize FILE | licenses [--npm]"
    echo "       nifoy --version"
    echo "Project options before the command: --config FILE (-c), --entry FILE,"
    echo "  --ionic-config FILE, --capacitor-config FILE (each selects a .nif file)"
    echo "Run nifoy vite --help for the project's Vite options."
    return
  case args[0]
  of "--version", "-v":
    echo "nifoy ", NimblePkgVersion
  of "init":
    initCommand(args)
  of "dev", "build", "preview", "vite", "test":
    frontend(loadProject(inputs), args[0], args[1 .. ^1])
  of "ionic":
    if args != @["ionic", "config"]: invalid("usage: nifoy ionic config")
    let project = loadProject(inputs)
    project.generateSettings(required = true)
  of "cap":
    capacitorCommand(inputs, args[1 .. ^1])
  of "licenses":
    if args.len == 1:
      stdout.write CliNotices
    elif args == @["licenses", "--npm"]:
      let root = inputs.projectRoot()
      let web = root / WebDir
      if not fileExists(web / "package-lock.json") or not dirExists(web / "node_modules"):
        invalid("no installed npm packages found. Run nifoy dev or nifoy build first")
      let report = @["--input-type=module", "-e", NpmNotices & "\ninstalledNotices()"]
      run("node", report, web)
      if fileExists(root / CapConfig) and fileExists(root / "package-lock.json") and
          dirExists(root / "node_modules"):
        run("node", report, root)
    else: invalid("usage: nifoy licenses [--npm]")
  of "add":
    let dev = args.len > 1 and args[1] in ["--dev", "-D"]
    if args.len != (if dev: 3 else: 2): invalid("usage: " & AddUsage)
    addPackage(loadProject(inputs), args[^1], dev)
  of "normalize":
    if args.len != 2: invalid("usage: nifoy normalize FILE")
    echo parseNif(normalizeTemplate(readFile(args[1]))).renderNif()
  else: invalid("unknown command: " & args[0])

when isMainModule:
  try:
    main()
  except CatchableError as error:
    stderr.writeLine "nifoy: " & error.msg
    quit 1
