## Mirror local browser modules and assets alongside generated sources.
import std/[algorithm, json, os, sets, strutils, tables, times]
import ./[files, settings]

type
  Asset = tuple[path: string, modified: Time, size: BiggestInt]
  AssetFiles = Table[string, Asset]
  Assets* = object
    root, outDir, web: string
    dirs: seq[string]
    files: AssetFiles
    reserved: HashSet[string]

const ModuleExts = [".js", ".jsx", ".ts", ".tsx", ".mjs", ".cjs", ".mts", ".cts"]

proc browserFile(name: string): bool =
  if name.startsWith(".") or name in ["package.json", "package-lock.json", "tsconfig.json"] or
      name.endsWith(".lock.json") or '\\' in name or ':' in name: return false
  let ext = name.splitFile.ext.toLowerAscii()
  ext in ModuleExts or ext in [
    ".css", ".scss", ".sass", ".less", ".styl", ".stylus", ".pcss", ".postcss",
    ".json", ".svg", ".png", ".jpg", ".jpeg", ".gif", ".webp", ".avif", ".ico",
    ".bmp", ".apng", ".woff", ".woff2", ".ttf", ".otf", ".eot",
    ".mp3", ".wav", ".ogg", ".mp4", ".webm", ".webmanifest", ".wasm", ".txt"]

proc scan(assets: Assets): AssetFiles =
  var pending = assets.dirs
  while pending.len > 0:
    let dir = pending.pop()
    if dir == assets.outDir or symlinkExists(dir): continue
    for kind, path in walkDir(dir):
      let name = path.extractFilename()
      if name.startsWith(".") or '\\' in name or ':' in name: continue
      case kind
      of pcDir:
        if name notin ["node_modules", "dist", "nimcache"] and path != assets.root / "public":
          pending.add path
      of pcFile:
        if not browserFile(name): continue
        let output = "src/" & relativePath(path, assets.root, '/')
        if output in assets.reserved:
          raise newException(ValueError, "asset conflicts with generated file: " & output)
        let info = getFileInfo(path)
        result[output] = (path, info.lastWriteTime, info.size)
      else: discard

proc planAssets*(root: string; config: JsonNode; outDir: string; testing = false): Assets =
  result.root = root
  result.outDir = outDir
  result.dirs = assetDirs(root, config)
  result.web = root / workDir(testing)
  if testing and "assetDirs" notin config:
    for dir in testDirs(root, config):
      if dir notin result.dirs: result.dirs.add dir
  result.files = result.scan()

proc reserve*(assets: var Assets; output: string) =
  if output in assets.files:
    raise newException(ValueError, "asset conflicts with generated file: " & output)
  assets.reserved.incl output

proc assetImport*(assets: Assets; source, output, specifier: string): string =
  ## A custom output can move relative to the original module and its assets.
  result = specifier
  if not (specifier.startsWith("./") or specifier.startsWith("../")): return
  let suffix = specifier.find({'?', '#'})
  let stop = if suffix < 0: specifier.len else: suffix
  let path = (source.parentDir / specifier[0 ..< stop]).normalizedPath()
  let target = "src/" & relativePath(path, assets.root, '/')
  if target notin assets.files:
    var found = false
    for ext in ModuleExts:
      if (target & ext) in assets.files or (target & "/index" & ext) in assets.files:
        found = true
        break
    if not found: return
  result = relativePath(absolutePath(target), absolutePath(output.parentDir), '/')
  if not result.startsWith("../"): result = "./" & result
  result.add specifier[stop .. ^1]

proc publish*(assets: Assets) =
  let web = assets.web
  let manifest = web / ".assets.json"
  var outputs: seq[string]
  for output, file in assets.files:
    writeChanged(web / output, readFile(file.path))
    outputs.add output
  if fileExists(manifest):
    for item in readFile(manifest).parseJson():
      let old = item.getStr()
      if old.startsWith("src/") and old notin assets.files and old notin assets.reserved and
          ".." notin old.split('/') and '\\' notin old and ':' notin old and
          browserFile(old.extractFilename()) and fileExists(web / old):
        removeFile(web / old)
  outputs.sort()
  writeChanged(manifest, $(%outputs) & "\n")

proc contains*(assets: Assets; output: string): bool =
  output in assets.files

proc refresh*(assets: var Assets): bool =
  ## Content edits go directly to Vite. A changed file set may affect import resolution.
  let current = assets.scan()
  if current.len != assets.files.len: return true
  for output in current.keys:
    if output notin assets.files: return true
  for output, file in current:
    if file != assets.files[output]:
      writeChanged(assets.web / output, readFile(file.path))
  assets.files = current
