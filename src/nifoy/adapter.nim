## A framework plans files in memory. The CLI handles compilation and installation.
import std/[json, tables]
import ./[assets, settings]
export settings

type
  BuildPlan* = object
    sources*, support*: OrderedTable[string, string]
    modules*: seq[tuple[path, output: string]]
    assets*: Assets
    resolveTestArgs*: proc(args: seq[string]): seq[string] {.closure.}
  Preparation* = enum
    dependenciesOnly, previewBundle, generateOnce, watchSources
  Command* = object
    preparation*: Preparation
    program*: string
    args*: seq[string]
  FrameworkAdapter* = object
    dependencies*, devDependencies*: JsonNode
    starter*: proc(framework: string): OrderedTable[string, string]
    planFiles*: proc(root: string; config: JsonNode; settings: WebSettings): BuildPlan {.closure.}
    command*: proc(action: string; args: seq[string]): Command
    previewFiles*: proc(root: string; config: JsonNode): OrderedTable[string, string] {.closure.}
    installedFile*, testPackage*, testInstalledFile*: string
    sourceExtensions*: seq[string]

proc plan*(adapter: FrameworkAdapter; root: string; config: JsonNode; testing = false;
           testAnchor = ConfigName): BuildPlan =
  var settings = webSettings(root, config)
  settings.testing = testing
  settings.testAnchor = testAnchor
  result = adapter.planFiles(root, config, settings)
  for path in result.sources.keys: result.assets.reserve(path)
  for path in result.support.keys: result.assets.reserve(path)
  for item in result.modules: result.assets.reserve(item.output)

proc manifest*(adapter: FrameworkAdapter; config: JsonNode): JsonNode =
  result = %*{"name": "nifoy-app", "version": "0.0.0", "private": true, "type": "module"}
  for key, defaults in [("dependencies", adapter.dependencies),
                        ("devDependencies", adapter.devDependencies)].items:
    let group = config.field(key)
    for name, version in defaults:
      if name notin group: group[name] = version
    for name, version in group:
      if version.kind != JString or version.getStr().len == 0:
        raise newException(ValueError, "expected a version range for " & name)
    result[key] = group
