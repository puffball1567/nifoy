## Select the application framework from nifoy.nif.
import std/json
import ./[adapter, vite_tsx]
export adapter

proc selectFramework*(config: JsonNode): FrameworkAdapter =
  let name = if "framework" in config: config["framework"].getStr() else: "react"
  case name
  of "react":
    viteTsx(
      dependencies = %*{"react": "^19.0.0", "react-dom": "^19.0.0"},
      vite = "^8.0.0", plugin = "@vitejs/plugin-react", pluginVersion = "^6.0.0",
      mount = """import { createRoot } from 'react-dom/client'
createRoot(document.getElementById('app')!).render(<View />)
""")
  of "solid":
    viteTsx(
      dependencies = %*{"solid-js": "^1.9.0"},
      vite = "^6.0.0", plugin = "vite-plugin-solid", pluginVersion = "^2.11.0",
      mount = """import { render } from 'solid-js/web'
render(() => <View />, document.getElementById('app')!)
""")
  else:
    raise newException(ValueError, "expected react or solid for framework")
