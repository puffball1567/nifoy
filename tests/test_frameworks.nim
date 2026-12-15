import std/[json, os, strutils, tables, unittest]
import ../src/nifoy/frameworks

const
  Counter = currentSourcePath().parentDir.parentDir / "examples" / "counter"
  Entry = "src/__nifoy_entry.tsx"

suite "Framework selection":
  test "React is the default and preserves project overrides":
    let config = %*{
      "entry": "frontend/views/Counter.nif",
      "dependencies": {"react": "19.0.0"},
      "devDependencies": {"vite": "^8.1.0"},
      "vite": {"build": {"outDir": "bundle"}},
      "tsconfig": {"compilerOptions": {"target": "ESNext"}}}
    let adapter = selectFramework(config)
    let manifest = adapter.manifest(config)
    check manifest["dependencies"]["react"].getStr() == "19.0.0"
    check "react-dom" in manifest["dependencies"]
    check manifest["devDependencies"]["vite"].getStr() == "^8.1.0"
    check "react-dom" notin config["dependencies"]
    let plan = adapter.plan(Counter, config)
    check "src/views/Counter.tsx" in plan.sources
    check "src/ui/Instructions.tsx" in plan.sources
    check plan.modules.len == 1
    check plan.modules[0].output == "src/logic/counter.js"
    check "./views/Counter.tsx" in plan.support[Entry]
    check "bundle" in plan.support["vite.config.mjs"]
    check plan.support["tsconfig.json"].parseJson(){"compilerOptions", "target"}.getStr() == "ESNext"

  test "switching frameworks replaces defaults, plugin and bootstrap together":
    let config = %*{"entry": "frontend/components/Instructions.nif"}
    for name in ["react", "solid", "react"]:
      config["framework"] = %name
      let adapter = selectFramework(config)
      let manifest = adapter.manifest(config)
      let plan = adapter.plan(Counter, config)
      let react = name == "react"
      check ("react" in manifest["dependencies"]) == react
      check ("solid-js" in manifest["dependencies"]) == (not react)
      check ("react-dom/client" in plan.support[Entry]) == react
      check ("solid-js/web" in plan.support[Entry]) == (not react)
      for plugin in ["@vitejs/plugin-react", "vite-plugin-solid"]:
        let selected = (plugin == "@vitejs/plugin-react") == react
        check (plugin in manifest["devDependencies"]) == selected
        check (plugin in plan.support["vite.config.mjs"]) == selected
      check "src/ui/Instructions.tsx" in plan.sources

  test "invalid framework values do not silently select React":
    expect ValueError: discard selectFramework(%*{"framework": "unknown"})
    expect ValueError: discard selectFramework(%*{"framework": 1})

suite "Project output directory":
  test "outDir overrides only the destination for both adapters":
    let config = %*{
      "entry": "frontend/components/Instructions.nif",
      "outDir": "backend/static",
      "vite": {"build": {"outDir": "legacy", "sourcemap": true}}}
    for framework in ["react", "solid"]:
      config["framework"] = %framework
      let plan = selectFramework(config).plan(Counter, config)
      let vite = plan.support["vite.config.mjs"]
      check "\"outDir\":\"../../backend/static\"" in vite
      check "\"sourcemap\":true" in vite
      check "\"emptyOutDir\":false" in vite
      check config{"vite", "build", "outDir"}.getStr() == "legacy"

  test "omitting outDir leaves Vite defaults intact":
    let config = %*{"entry": "frontend/components/Instructions.nif"}
    let plan = selectFramework(config).plan(Counter, config)
    check "outDir" notin plan.support["vite.config.mjs"]

  test "invalid output directories fail during planning":
    let config = %*{"entry": "frontend/components/Instructions.nif"}
    let adapter = selectFramework(config)
    for path in ["", "  ", ".", "foo/..", "../outside", "/absolute", ".nifoy/web", "C:/dist"]:
      config["outDir"] = %path
      expect ValueError: discard adapter.plan(Counter, config)
    config["outDir"] = %123
    expect ValueError: discard adapter.plan(Counter, config)
