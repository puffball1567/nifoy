## Nifkit handles the JSON dialect. Only the two project-local files are managed.
import std/[json, os, tables]
import nifkit/json_export
import ./files

const
  CapConfig* = "capacitor.config.json"
  IonicConfigs* = ["ionic.config.nif", "capacitor.config.nif"]
  CapAlternatives* = ["capacitor.config.ts", "capacitor.config.js"]

proc checkCapConfig*(root: string) =
  for name in CapAlternatives:
    if fileExists(root / name) or symlinkExists(root / name):
      raise newException(ValueError, name & " takes precedence over " & CapConfig)

proc generateIonic*(root: string; config: JsonNode; required = false;
                    inputs: array[2, string] = ["", ""]) =
  var outputs: OrderedTable[string, string]
  let cache = root / ".nifoy" / "config"
  for i, source in IonicConfigs:
    let name = if inputs[i].len > 0: inputs[i] else: root / source
    if inputs[i].len == 0 and not fileExists(name): continue
    let target = source.changeFileExt("json")
    var value: JsonNode
    try:
      value = parseJson(nifToJson(readFile(name)))
    except CatchableError as error:
      raise newException(ValueError, name & ": " & error.msg)
    if value.kind != JObject:
      raise newException(ValueError, name & " must contain a JSON object")
    if target == CapConfig:
      checkCapConfig(root)
      if "webDir" notin value and "outDir" in config:
        value["webDir"] = config["outDir"]
    let content = value.pretty() & "\n"
    let path = root / target
    if symlinkExists(path) or dirExists(path) or
        (fileExists(path) and readFile(path) != content and
         (not fileExists(cache / target) or readFile(path) != readFile(cache / target))):
      raise newException(ValueError, "refusing to overwrite " & target &
        ". Move your changes to " & name & " and move the JSON file aside")
    outputs[target] = content

  if required and outputs.len == 0:
    raise newException(ValueError, "expected ionic.config.nif or capacitor.config.nif next to nifoy.nif")
  # Validate both documents and check for conflicts before replacing either file.
  for target, content in outputs:
    writeChanged(root / target, content)
    writeChanged(cache / target, content)
