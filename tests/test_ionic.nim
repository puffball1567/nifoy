import std/[json, os, strutils, tables, tempfiles, unittest]
import nifkit/json_export
import ../src/nifoy/[capacitor, frameworks, initialize, ionic, selection, watch]

suite "Ionic React and Capacitor":
  setup:
    let root = createTempDir("nifoy-ionic-", "")
    initProject(root, "ionic-react")
    let config = parseJson(nifToJson(readFile(root / ConfigName)))
    let adapter = selectFramework(config)
    generateIonic(root, config)
  teardown:
    removeDir(root)

  test "offline starter builds a React graph with Ionic setup and Nim logic":
    check not dirExists(root / WebDir)
    check not dirExists(root / "node_modules")
    check "/node_modules/" in readFile(root / ".gitignore")
    check parseFile(root / CapConfig)["webDir"] == config["outDir"]
    let manifest = adapter.manifest(config)
    check "react" in manifest["dependencies"]
    check "@ionic/react" in manifest["dependencies"]
    check "@capacitor/cli" notin manifest["devDependencies"]
    check "@capacitor/cli" in parseFile(root / "package.json")["devDependencies"]
    let plan = adapter.plan(root, config)
    check "setupIonicReact()" in plan.sources["src/frontend/ionic.ts"]
    check "import \"../ionic.ts\"" in plan.sources["src/frontend/views/Home.tsx"]
    check "<IonButton" in plan.sources["src/frontend/views/Home.tsx"]
    check plan.modules.len == 1
    check "viewport-fit=cover" in plan.support["index.html"]
    check "@vitejs/plugin-react" in plan.support["vite.config.mjs"]
    check adapter.command("test", @[]).preparation == generateOnce

  test "project overrides win and other adapters keep their own dependencies":
    config["dependencies"] = %*{"@ionic/react": "8.8.21"}
    check adapter.manifest(config)["dependencies"]["@ionic/react"].getStr() == "8.8.21"
    for framework in ["solid", "react"]:
      let other = %*{"framework": framework}
      check "@ionic/react" notin selectFramework(other).manifest(other)["dependencies"]

  test "Nifkit renders project settings and preserves nested options and explicit webDir":
    check parseFile(root / "ionic.config.json")["integrations"]["capacitor"] == newJObject()
    check parseFile(root / CapConfig)["appId"].getStr() == "com.example.nifoy"
    let times = sourceTimes(root, @[root / "frontend"])
    for name in IonicConfigs: check root / name in times
    config["outDir"] = %"build/mobile"
    generateIonic(root, config)
    check parseFile(root / CapConfig)["webDir"] == config["outDir"]
    writeFile(root / "capacitor.config.nif", """(.lang "json")
(oconstr (kv "webDir" "dist") (kv "plugins" (oconstr
  (kv "Example" (oconstr (kv "enabled" (true)) (kv "items" (aconstr "a" "b")))))))""")
    generateIonic(root, config)
    let cap = parseFile(root / CapConfig)
    check cap["plugins"]["Example"] == %*{"enabled":true, "items":["a", "b"]}
    check cap["webDir"].getStr() == "dist"
    expect ValueError: discard planCap(root, config, @["sync"])

  test "malformed or conflicting input leaves both JSON files untouched":
    let original = readFile(root / "ionic.config.json")
    writeFile(root / "ionic.config.nif", """(oconstr (kv "name" "new"))""")
    for bad in ["(aconstr)", "(oconstr", """(oconstr (kv "a" "x") (kv "a" "y"))"""]:
      writeFile(root / "capacitor.config.nif", bad)
      expect ValueError: generateIonic(root, config)
      check readFile(root / "ionic.config.json") == original
    writeFile(root / "capacitor.config.nif", "(oconstr)")
    writeFile(root / CapConfig, "manual")
    expect ValueError: generateIonic(root, config)
    check readFile(root / CapConfig) == "manual"
    check readFile(root / "ionic.config.json") == original
    for name in IonicConfigs: removeFile(root / name)
    generateIonic(root, config)
    expect ValueError: generateIonic(root, config, required = true)
    check readFile(root / CapConfig) == "manual"

  test "capacitor uses the root CLI, restores dependencies and preserves platform options":
    let args = @["add", "ios", "--packagemanager", "SPM"]
    let add = planCap(root, config, args)
    check add.build and add.install == "install"
    check add.args == @[CapCli] & args
    writeFile(root / "package-lock.json", "{}")
    check planCap(root, config, @["sync"]).install == "ci"
    createDir((root / CapCli).parentDir)
    writeFile(root / CapCli, "")
    check planCap(root, config, @["sync", "android"]).install == ""
    check planCap(root, config, @["copy"]).build
    check not planCap(root, config, @["open", "ios"]).build
    check not planCap(root, config, @["add", "--help"]).build
    for invalid in [@["add"], @["open", "other"], @["unknown"]]:
      expect ValueError: discard planCap(root, config, invalid)

  test "never sync an unrelated directory or silently replace user configuration":
    config["outDir"] = %"public/app"
    expect ValueError: discard planCap(root, config, @["sync"])
    writeFile(root / CapConfig, """{"webDir":"public/app","appName":"Custom"}""")
    check planCap(root, config, @["copy", "ios"]).build
    check parseFile(root / CapConfig)["appName"].getStr() == "Custom"
    removeFile(root / CapConfig)
    expect ValueError: discard planCap(root, config, @["sync"])

  test "existing npm or native configuration prevents a partial scaffold":
    for filename in ["package.json", "capacitor.config.ts", "capacitor.config.js", CapConfig, "ionic.config.json", "ionic.config.nif"]:
      let existing = root / "other"
      createDir(existing)
      writeFile(existing / filename, "keep")
      expect ValueError: initProject(existing, "ionic-react")
      check readFile(existing / filename) == "keep"
      check not fileExists(existing / ConfigName)
      removeDir(existing)

  test "per-command files are independent of Vite options and default names":
    let configs = root / "profiles"
    createDir(configs)
    let mobile = configs / "my mobile.nif"
    let entry = root / "frontend/views/Home.nif"
    let ionic = configs / "project.nif"
    let cap = configs / "native.nif"
    writeFile(mobile, readFile(root / ConfigName))
    writeFile(ionic, """(oconstr (kv "name" "Alternate"))""")
    writeFile(cap, """(oconstr (kv "appName" "Selected"))""")
    var args = @["--config", mobile, "--entry=" & entry, "--ionic-config", ionic,
      "--capacitor-config=" & cap, "build", "--config", "custom.mjs"]
    let inputs = selectInputs(args)
    check args == @["build", "--config", "custom.mjs"]
    check inputs.projectRoot() == root
    check inputs.configPath(root) == mobile
    check inputs.entry == entry
    check inputs.mobile == [ionic, cap]
    let times = sourceTimes(root, @[], inputs)
    for path in [mobile, entry, ionic, cap]: check path in times
    check root / ConfigName notin times
    generateIonic(root, config, inputs = inputs.mobile)
    check parseFile(root / "ionic.config.json")["name"].getStr() == "Alternate"
    check parseFile(root / CapConfig)["appName"].getStr() == "Selected"
    check not fileExists(configs / "native.json")
    generateIonic(root, config, inputs = ["", cap])
    check parseFile(root / "ionic.config.json")["name"].getStr() == "Nifoy App"
    check parseFile(root / CapConfig)["appName"].getStr() == "Selected"
    generateIonic(root, config)
    check parseFile(root / CapConfig)["appName"].getStr() == "Nifoy App"

  test "bad explicit inputs never fall back to default files":
    let path = root / ConfigName
    for invalid in [@["--config"], @["--config", path, "-c", path, "build"],
                    @["--entry", root / "missing.nif", "dev"],
                    @["--ionic-config", root / "ionic.config.json", "build"],
                    @["--capacitor-config", root / "missing.nif", "cap", "sync"]]:
      var args = invalid
      expect ValueError: discard selectInputs(args)
    moveFile(path, root / "project.nif")
    var args = @["-c", root / "project.nif", "test"]
    let inputs = selectInputs(args)
    check inputs.projectRoot() == root
    discard adapter.plan(root, config, true, "project.nif")
