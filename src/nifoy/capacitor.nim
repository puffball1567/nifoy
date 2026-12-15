## Run the project's Capacitor CLI from the native project root.
import std/[json, os]
import ./[ionic, settings]

const
  CapUsage* = "nifoy cap (add | sync | copy | open) [android | ios] [OPTIONS...]"
  CapCli* = "node_modules/@capacitor/cli/bin/capacitor"

type CapPlan* = object
  args*: seq[string]
  build*: bool
  install*: string

proc planCap*(root: string; config: JsonNode; args: seq[string]): CapPlan =
  if args.len == 0 or args[0] notin ["add", "sync", "copy", "open", "--version", "-V"]:
    raise newException(ValueError, "usage: " & CapUsage)
  let help = "--help" in args or "-h" in args
  if not help and args[0] in ["add", "open"] and
      (args.len < 2 or args[1] notin ["android", "ios"]):
    raise newException(ValueError, "expected android or ios after cap " & args[0])
  checkCapConfig(root)
  let manifest = root / "package.json"
  if not fileExists(manifest) or not fileExists(root / CapConfig):
    raise newException(ValueError, "expected package.json and " & CapConfig &
      " next to nifoy.nif. Use nifoy init my-app --framework ionic-react for a new app")
  let pkg = parseJson(readFile(manifest))
  if pkg{"devDependencies", "@capacitor/cli"} == nil and pkg{"dependencies", "@capacitor/cli"} == nil:
    raise newException(ValueError, "declare @capacitor/cli in the project's package.json")
  result.build = not help and args[0] in ["add", "sync", "copy"]
  if result.build:
    let webDir = parseJson(readFile(root / CapConfig)){"webDir"}.getStr()
    let outDir = webSettings(root, config).outDir
    if webDir.len == 0 or webDir.isAbsolute or outDir.len == 0 or
        absolutePath(root / webDir).normalizedPath() != outDir:
      raise newException(ValueError, "set webDir in " & CapConfig &
        " and outDir in nifoy.nif to the same project-relative directory")
  if not fileExists(root / CapCli):
    result.install = if fileExists(root / "package-lock.json") and not dirExists(root / "node_modules"):
                       "ci"
                     else: "install"
  result.args = @[CapCli] & args
