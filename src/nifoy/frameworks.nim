## Select the application framework from nifoy.nif.
import std/[json, tables]
import ./[adapter, vite_tsx]
export adapter

proc ionicStarter(framework: string): OrderedTable[string, string] =
  # Keep the runnable example and the installed CLI's offline starter identical.
  template includeFile(path: static string) =
    const content = staticRead("../../examples/ionic/" & path)
    result[path] = content
  includeFile("nifoy.nif")
  includeFile("package.json")
  includeFile("ionic.config.nif")
  includeFile("capacitor.config.nif")
  includeFile("frontend/views/Home.nif")
  includeFile("frontend/ionic.nif")
  includeFile("frontend/logic.nim")

proc selectFramework*(config: JsonNode): FrameworkAdapter =
  let name = if "framework" in config: config["framework"].getStr() else: "react"
  case name
  of "react", "ionic-react":
    result = viteTsx(
      dependencies = %*{"react": "^19.0.0", "react-dom": "^19.0.0"},
      vite = "^8.0.0", plugin = "@vitejs/plugin-react", pluginVersion = "^6.0.0",
      mount = """import { createRoot } from 'react-dom/client'
createRoot(document.getElementById('app')!).render(<View />)
""")
    if name == "ionic-react":
      result.dependencies["@ionic/react"] = %"^8.0.0"
      result.starter = ionicStarter
  of "solid":
    result = viteTsx(
      dependencies = %*{"solid-js": "^1.9.0"},
      vite = "^6.0.0", plugin = "vite-plugin-solid", pluginVersion = "^2.11.0",
      mount = """import { render } from 'solid-js/web'
render(() => <View />, document.getElementById('app')!)
""")
  else:
    raise newException(ValueError, "expected react, ionic-react or solid for framework")
