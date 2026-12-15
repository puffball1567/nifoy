## Vitest runs in a separate source tree with the project's installed packages.
import std/[algorithm, json, os, strutils, tables]
import nifkit/document
import ./[adapter, watch]

const VitestCli* = "node_modules/vitest/vitest.mjs"

proc vitestCommand*(args: seq[string]): Command =
  result.program = "node"
  result.args = @["../" & VitestCli]
  if "--help" in args or "-h" in args or "--version" in args or "-v" in args:
    result.preparation = dependenciesOnly
  elif ("--watch" in args or "-w" in args or "--ui" in args) and "--run" notin args:
    result.preparation = watchSources
  else:
    result.preparation = generateOnce
    if "--run" notin args: result.args.add "run"
  result.args.add args

proc isTest(path: string): bool =
  path.endsWith(".test.nif") or path.endsWith(".spec.nif")

proc resolveTestArgs*(args: seq[string]; outputs: Table[string, string]): seq[string] =
  ## Resolve file filters after planning. Short paths can match multiple tests.
  for i, arg in args:
    if arg.startsWith("-") or not isTest(arg) or
        (i > 0 and args[i - 1] in ["-t", "--testNamePattern", "--test-name-pattern"]):
      result.add arg
      continue
    let path = arg.normalizedPath().replace(DirSep, '/')
    if path in outputs:
      result.add outputs[path]
      continue
    var matches: seq[string]
    for source, output in outputs:
      if source.endsWith("/" & path): matches.add output
    if matches.len == 0:
      result.add arg
    else:
      matches.sort()
      result.add matches

proc testOptions*(config: JsonNode): JsonNode =
  result = config.field("test")
  if "runner" in result and result["runner"].getStr() != "vitest":
    raise newException(ValueError, "unsupported test.runner, expected vitest")
  if "runner" in result: result.delete("runner")
  if "dirs" in result: result.delete("dirs")

proc setupPaths*(options: JsonNode): seq[string] =
  if "setupFiles" notin options: return
  if options["setupFiles"].kind != JArray:
    raise newException(ValueError, "test.setupFiles must be an array of project-relative paths")
  for item in options["setupFiles"]:
    let path = item.getStr()
    if path.len == 0 or path.isAbsolute or '\\' in path or ':' in path or '\0' in path or
        ".." in path.split('/') or path.normalizedPath().startsWith(".nifoy/"):
      raise newException(ValueError, "expected a project-relative path in test.setupFiles")
    result.add path.normalizedPath().replace(DirSep, '/')

proc configureSetup*(options: JsonNode; paths: seq[string]; outputs: Table[string, string]) =
  if paths.len == 0: return
  let files = newJArray()
  for path in paths:
    if path.endsWith(".nif") and path notin outputs:
      raise newException(ValueError, "could not resolve test setup module: " & path)
    let output = if path.endsWith(".nif"): outputs[path] else: "src/" & path
    files.add %("./" & output)
  options["setupFiles"] = files

proc testEntry*(root: string; config: JsonNode; outDir, output: string;
                setup: seq[string]): NifDocument =
  ## One in-memory entry lets Nifkit resolve shared Nim outputs and detect
  ## collisions across the entire suite. This entry is never published.
  var paths: seq[string]
  for path in sourceFiles(root, testDirs(root, config), outDir):
    if isTest(path):
      paths.add relativePath(path, root, '/')
  paths.sort()
  for path in setup:
    if path.endsWith(".nif"): paths.add path
  result = newNifDocument()
  let tsx = result.newCompound("tsx")
  let destination = result.newCompound("output")
  destination.add result.newString(output)
  tsx.add destination
  for path in paths:
    let reference = result.newCompound("nif")
    reference.add result.newString(path)
    let statement = result.newCompound("import")
    statement.add reference
    tsx.add statement
  let body = result.newCompound("module")
  body.add result.newString("export {}")
  tsx.add body
  result.add tsx
