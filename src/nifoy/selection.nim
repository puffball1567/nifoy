## Options before the subcommand belong to Nifoy. Vite and Vitest keep theirs.
import std/[os, strutils]
import ./settings

type Selection* = object
  config*, entry*: string
  mobile*: array[2, string]

proc selectInputs*(args: var seq[string]): Selection =
  var i = 0
  while i < args.len:
    let parts = args[i].split('=', 1)
    let key = parts[0]
    if key notin ["--config", "-c", "--entry", "--ionic-config", "--capacitor-config"]: break
    inc i
    var path: string
    if parts.len == 2: path = parts[1]
    elif i < args.len:
      path = args[i]
      inc i
    if path.splitFile.ext != ".nif" or not fileExists(path):
      raise newException(ValueError, key & " expects an existing .nif file: " & path)
    template assign(field: untyped) =
      if field.len > 0: raise newException(ValueError, "duplicate option: " & key)
      field = absolutePath(path).normalizedPath()
    case key
    of "--config", "-c": assign(result.config)
    of "--entry": assign(result.entry)
    of "--ionic-config": assign(result.mobile[0])
    of "--capacitor-config": assign(result.mobile[1])
    else: discard
  args = args[i .. ^1]

proc projectRoot*(inputs: Selection): string =
  # A selected config can live in a subdirectory or be the only project file.
  result = if inputs.config.len > 0: inputs.config.parentDir else: getCurrentDir()
  while not fileExists(result / ConfigName):
    let parent = result.parentDir
    if parent == result or parent.len == 0:
      if inputs.config.len > 0: return inputs.config.parentDir
      raise newException(ValueError, "could not find " & ConfigName)
    result = parent

proc configPath*(inputs: Selection; root: string): string =
  if inputs.config.len > 0: inputs.config else: root / ConfigName
