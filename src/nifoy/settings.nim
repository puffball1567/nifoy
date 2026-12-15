## Project settings shared by all frontend adapters.
import std/[json, os, strutils, uri]

const
  ConfigName* = "nifoy.nif"
  WebDir* = ".nifoy/web"

proc workDir*(testing: bool): string =
  if testing: WebDir / ".tests" else: WebDir

type WebSettings* = object
  testing*: bool
  testAnchor*: string
  outDir*, base*: string
  proxy*: JsonNode
  manifest*: JsonNode

proc field*(config: JsonNode; key: string): JsonNode =
  if config.hasKey(key):
    if config[key].kind != JObject:
      raise newException(ValueError, key & " must be an object")
    return config[key].copy()
  newJObject()

proc projectDir(root, key: string; value: JsonNode): string =
  let path = value.getStr()
  if path.strip().len == 0 or path.isAbsolute or '\\' in path or ':' in path or '\0' in path:
    raise newException(ValueError, key & " must be a project-relative directory using forward slashes")
  let relative = path.normalizedPath()
  if relative in [".", "..", ".nifoy"] or relative.startsWith(".." & $DirSep) or
      relative.startsWith(".nifoy" & $DirSep):
    raise newException(ValueError, key & " must be a project subdirectory outside .nifoy")
  absolutePath(root / relative)

proc entryDir(root: string; config: JsonNode): string =
  let parts = config{"entry"}.getStr().normalizedPath().split(DirSep)
  if parts.len > 1: projectDir(root, "entry", %parts[0]) else: root

proc testDirs*(root: string; config: JsonNode): seq[string] =
  let options = config.field("test")
  if "dirs" in options:
    if options["dirs"].kind != JArray or options["dirs"].len == 0:
      raise newException(ValueError, "test.dirs must be a nonempty array of directories")
    for value in options["dirs"]:
      result.add projectDir(root, "test.dirs", value)
  else:
    result.add entryDir(root, config)
    if result[0] != root and result[0] != root / "tests": result.add root / "tests"

proc watchDirs*(root: string; config: JsonNode; testing = false): seq[string] =
  if "watch" notin config: return @[root]
  if config["watch"].kind != JArray or config["watch"].len == 0:
    raise newException(ValueError, "watch must be a nonempty array of directories")
  for value in config["watch"]:
    result.add projectDir(root, "watch", value)
  if testing:
    for dir in testDirs(root, config):
      if dir notin result: result.add dir

proc webSettings*(root: string; config: JsonNode): WebSettings =
  if "outDir" in config:
    result.outDir = projectDir(root, "outDir", config["outDir"])
  let backend = config.field("backend")
  if "base" in backend:
    result.base = backend["base"].getStr()
    if not result.base.startsWith("/") or result.base.startsWith("//") or
        not result.base.endsWith("/"):
      raise newException(ValueError, "backend.base must be a URL path such as /ui/")
  if "manifest" in backend:
    result.manifest = backend["manifest"]
    if result.manifest.kind != JBool:
      raise newException(ValueError, "backend.manifest must be a boolean")
  result.proxy = backend.field("proxy")
  for prefix, target in result.proxy:
    let url = parseUri(target.getStr())
    if not prefix.startsWith("/") or url.scheme notin ["http", "https"] or url.hostname.len == 0:
      raise newException(ValueError, "backend.proxy must map URL paths to HTTP or HTTPS targets")

proc assetDirs*(root: string; config: JsonNode): seq[string] =
  if "assetDirs" in config:
    if config["assetDirs"].kind != JArray:
      raise newException(ValueError, "assetDirs must be an array of directories")
    for value in config["assetDirs"]:
      result.add projectDir(root, "assetDirs", value)
  else:
    result.add entryDir(root, config)
