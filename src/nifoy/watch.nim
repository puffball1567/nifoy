import std/[os, sets, strutils, tables, times]
import ./settings

iterator sourceFiles*(root: string; dirs: seq[string]; outDir = ""): string =
  var directories = dirs
  var seen: HashSet[string]
  while directories.len != 0:
    let directory = directories.pop()
    if directory in seen or directory == outDir or symlinkExists(directory): continue
    seen.incl directory
    for kind, path in walkDir(directory):
      let name = path.extractFilename
      if name.startsWith("."): continue
      case kind
      of pcDir:
        if name notin ["node_modules", "nimcache", "dist"] and path != root / "public":
          directories.add path
      of pcFile:
        if path.splitFile.ext in [".nif", ".nim", ".nims", ".cfg"]:
          yield path
      else: discard

proc sourceTimes*(root: string; watch: seq[string]): Table[string, Time] =
  for name in [ConfigName, "nim.cfg", "config.nims"]:
    let path = root / name
    if fileExists(path): result[path] = path.getLastModificationTime()
  for path in sourceFiles(root, watch):
    result[path] = path.getLastModificationTime()
