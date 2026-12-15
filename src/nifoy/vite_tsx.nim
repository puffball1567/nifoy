## Shared implementation for single-entry TSX applications on Vite.
import std/[json, os, strutils, tables]
import nifkit/[document, tsx_project]
import ./[adapter, assets, licenses, sources, vitest]

const
  EntryFile = "src/__nifoy_entry.tsx"
  ViteCli = "node_modules/vite/bin/vite.js"

proc validateOutput(path: string) =
  if path in [EntryFile, "vite.config.mjs"] or path.startsWith("node_modules/") or
      path.startsWith(".nifoy/") or path.startsWith(".tests/") or path.startsWith("dist/"):
    raise newException(ValueError, "output overlaps Nifoy's generated files: " & path)

proc starter(framework: string): OrderedTable[string, string] =
  result[ConfigName] = """(.nif27)
(.lang "json")
(oconstr
  (kv "entry" "frontend/views/Home.nif")
  (kv "framework" "$1")
  (kv "watch" (aconstr "frontend"))
  (kv "outDir" "dist"))
""" % framework
  result["frontend/views/Home.nif"] = """(.nif27)
(.lang "tsx")
(tsx
  (import (nim "../logic.nim") (only greeting))
  (setup
```ts
  const message = greeting()
```
  )
  (main
    (h1 (expr "message"))
    (p "Edit frontend/views/Home.nif to get started.")))
"""
  result["frontend/logic.nim"] = """proc greeting(): cstring {.exportc.} =
  "Hello from Nim!"

{.emit: "export { greeting };".}
"""

proc viteOptions(root: string; config: JsonNode; settings: WebSettings; outDir: var string): JsonNode =
  result = config.field("vite")
  let viteRoot = absolutePath(result{"root"}.getStr("."), absolutePath(root / workDir(settings.testing)))
  outDir = settings.outDir
  if outDir.len == 0:
    outDir = absolutePath(result{"build", "outDir"}.getStr("dist"), viteRoot).normalizedPath()
  if "publicDir" notin result:
    let public = root / "public"
    # A backend may serve its own public tree containing the frontend bundle.
    if outDir.isRelativeTo(public) or public.isRelativeTo(outDir) or symlinkExists(public):
      result["publicDir"] = %false
    else:
      result["publicDir"] = %relativePath(public, viteRoot, '/')
  if settings.base.len > 0: result["base"] = %settings.base
  if settings.proxy.len > 0:
    let server = result.field("server")
    let proxy = server.field("proxy")
    for prefix, target in settings.proxy:
      proxy[prefix] = target
    server["proxy"] = proxy
    result["server"] = server
  if settings.outDir.len > 0 or settings.manifest != nil:
    let build = result.field("build")
    if settings.outDir.len > 0:
      build["outDir"] = %relativePath(settings.outDir, viteRoot, '/')
      # The backend may also keep its own files here.
      if "emptyOutDir" notin build: build["emptyOutDir"] = %false
    if settings.manifest != nil:
      build["manifest"] = if settings.manifest.getBool(): %"manifest.json" else: %false
    result["build"] = build

proc loadTemplate(path: string; assets: Assets): tuple[tree: NifDocument, output, extension: string] =
  result.tree = parseNif(normalizeTemplate(readFile(path)))
  for node in result.tree:
    if node.kind != nfCompound or node.tag notin ["ts", "tsx"]: continue
    result.extension = "." & node.tag
    for child in node:
      if child.kind == nfCompound and child.tag == "output" and child.len == 1 and
          child[0].kind == nfString:
        result.output = child[0].text.normalizedPath().replace(DirSep, '/')
    if result.output.len == 0: continue
    for child in node:
      if child.kind == nfCompound and child.tag == "import" and child.len > 0 and
          child[0].kind == nfString:
        let original = child[0].text
        let resolved = assets.assetImport(path, result.output, original)
        if resolved != original: child[0].text = resolved

proc viteConfig(options: JsonNode; plugin: string): string =
  let viteConfig = "import plugin from " & $(%plugin) & "\n" & """
import { extname, relative, sep } from 'node:path'

const nimReload = {
  name: 'nifoy-nim-reload',
  handleHotUpdate({ file, modules, server, timestamp }) {
    if (!['.js', '.mjs'].includes(extname(file))) return
    const output = relative(process.cwd(), file).split(sep).join('/')
    if (!JSON.parse(readFileSync('.generated.json', 'utf8')).includes(output)) return
    const invalidated = new Set()
    for (const module of modules) {
      server.moduleGraph.invalidateModule(module, invalidated, timestamp, true)
    }
    server.ws.send({ type: 'full-reload' })
    return []
  }
}
"""
  result = viteConfig & NpmNotices & "\nexport default { ..." &
    $options & ", plugins: [plugin(), nimReload, thirdPartyNotices(" & $(%NimLicense) & ")] }\n"

proc planViteTsx(root: string; config: JsonNode; settings: WebSettings; plugin, mount: string): BuildPlan =
  let entry = config{"entry"}.getStr()
  if entry.len == 0: raise newException(ValueError, "set entry to a NIF file in nifoy.nif")
  var outDir: string
  let options = viteOptions(root, config, settings, outDir)
  var localFiles = planAssets(root, config, outDir, settings.testing)
  var plan: TsxProject
  if settings.testing:
    let test = testOptions(config)
    let setup = setupPaths(test)
    let suite = testEntry(root, config, outDir, EntryFile, setup)
    var outputs: Table[string, string]
    # The loader needs an existing path at the project root for relative imports.
    let anchor = expandFilename(root / settings.testAnchor)
    plan = planTsxProject(root, settings.testAnchor, proc(path: string): NifDocument =
      if path == anchor: return suite
      let loaded = loadTemplate(path, localFiles)
      let source = relativePath(path, root, '/')
      outputs[source] = if loaded.output.len > 0: loaded.output
                        else: "src/" & source.changeFileExt(loaded.extension)
      loaded.tree)
    plan.tsx.del(plan.entry)
    configureSetup(test, setup, outputs)
    result.resolveTestArgs = proc(args: seq[string]): seq[string] =
      resolveTestArgs(args, outputs)
    options["test"] = test
    result.support["vite.config.mjs"] = "import plugin from " & $(%plugin) &
      "\nexport default { ..." & $options & ", plugins: [plugin()] }\n"
  else:
    plan = planTsxProject(root, entry, proc(path: string): NifDocument =
      loadTemplate(path, localFiles).tree)
    let path = "./" & relativePath(plan.entry, "src", '/')
    result.support[EntryFile] = "import View from " & $(%path) & "\n" & mount
    result.support["vite.config.mjs"] = viteConfig(options, plugin)
    let viewport = if config{"framework"}.getStr() == "ionic-react":
                     """<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">"""
                   else: ""
    result.support["index.html"] =
      "<!doctype html>\n<html><head><meta charset=\"utf-8\">" & viewport & "</head><body>" &
      "<div id=\"app\"></div><script type=\"module\" src=\"/" & EntryFile &
      "\"></script></body></html>\n"
  result.assets = move(localFiles)
  for path in plan.tsx.keys: validateOutput(path)
  for item in plan.modules:
    validateOutput(item.output)
    result.modules.add (item.path, item.output)
  result.sources = plan.tsx
  let tsconfig = config.field("tsconfig")
  let compiler = tsconfig.field("compilerOptions")
  let defaults = %*{"target": "ES2022", "module": "ESNext", "moduleResolution": "Bundler",
                     "jsx": "preserve", "allowJs": true, "noEmit": true,
                     "allowImportingTsExtensions": true}
  for key, value in defaults:
    if key notin compiler: compiler[key] = value
  tsconfig["compilerOptions"] = compiler
  result.support["tsconfig.json"] = tsconfig.pretty() & "\n"

proc viteCommand(action: string; args: seq[string]): Command =
  var forwarded = args
  if forwarded.len > 0 and forwarded[0] == "--": forwarded.delete(0)
  if action == "test": return vitestCommand(forwarded)
  var subcommand = action
  if action == "vite":
    subcommand = if forwarded.len == 0 or forwarded[0].startsWith("-"): "dev" else: forwarded[0]
  elif action != "dev":
    forwarded.insert(action, 0)
  result = Command(program: "node", args: @[ViteCli] & forwarded)
  if "--help" in forwarded or "-h" in forwarded or
      "--version" in forwarded or "-v" in forwarded:
    result.preparation = dependenciesOnly
  elif subcommand == "preview":
    result.preparation = previewBundle
  elif subcommand in ["dev", "serve"] or
      (subcommand == "build" and ("--watch" in forwarded or "-w" in forwarded)):
    result.preparation = watchSources
  else:
    result.preparation = generateOnce

proc viteTsx*(dependencies: JsonNode; vite, plugin, pluginVersion, mount: string): FrameworkAdapter =
  result.dependencies = dependencies
  result.devDependencies = %*{"vite": vite}
  result.devDependencies[plugin] = %pluginVersion
  result.starter = starter
  result.planFiles = proc(root: string; config: JsonNode; settings: WebSettings): BuildPlan =
    planViteTsx(root, config, settings, plugin, mount)
  result.command = viteCommand
  result.previewFiles = proc(root: string; config: JsonNode): OrderedTable[string, string] =
    var outDir: string
    let options = viteOptions(root, config, webSettings(root, config), outDir)
    result["vite.config.mjs"] = viteConfig(options, plugin)
  result.installedFile = ViteCli
  result.testPackage = "vitest"
  result.testInstalledFile = VitestCli
  result.sourceExtensions = @[".ts", ".tsx", ".js", ".mjs"]
