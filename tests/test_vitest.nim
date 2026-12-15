import std/[json, os, strutils, tables, tempfiles, unittest]
import nifkit/json_export
import ../src/nifoy/[assets, frameworks, vitest, watch]

const Counter = currentSourcePath().parentDir.parentDir / "examples" / "counter"

suite "NIF frontend tests":
  test "the runner uses the project installation and forwards filters and options":
    for name in ["react", "solid"]:
      let adapter = selectFramework(%*{"framework": name})
      let run = adapter.command("test", @["--", "Counter.test.nif", "-t", "two words", "--coverage"])
      check run.program == "node"
      check run.preparation == generateOnce
      check run.args == @["../" & VitestCli, "run", "Counter.test.nif", "-t", "two words", "--coverage"]
      check adapter.command("test", @["--version"]).preparation == dependenciesOnly
      for option in ["--watch", "-w", "--ui"]:
        let watch = adapter.command("test", @[option])
        check watch.preparation == watchSources
        check watch.args == @["../" & VitestCli, option]

  test "tests and setup share one graph and stay outside the app":
    let config = parseJson(nifToJson(readFile(Counter / ConfigName)))
    let adapter = selectFramework(config)
    let app = adapter.plan(Counter, config)
    let suite = adapter.plan(Counter, config, testing = true)
    let component = "src/frontend/views/Counter.test.tsx"
    let logic = "src/tests/logic.spec.ts"
    check component notin app.sources and logic notin app.sources
    check "src/tests/setup.ts" notin app.sources
    check "jsdom" notin app.support["vite.config.mjs"]
    check "index.html" notin suite.support
    check "src/__nifoy_entry.tsx" notin suite.sources
    check suite.modules == app.modules
    check suite.modules.len == 1
    check "../../views/Counter.tsx" in suite.sources[component]
    check "../logic/counter.js" in suite.sources[logic]
    check "export default" notin suite.sources[logic]
    check "vi.stubGlobal" in suite.sources["src/tests/setup.ts"]
    let vite = suite.support["vite.config.mjs"]
    check "jsdom" in vite and "./src/tests/setup.ts" in vite
    check "runner" notin vite
    let args = adapter.command("test", @["Counter.test.nif", "./tests/logic.spec.nif",
                                         "-t", "logic.spec.nif", "--coverage"]).args
    check suite.resolveTestArgs(args) ==
      @["../" & VitestCli, "run", component, logic, "-t", "logic.spec.nif", "--coverage"]
    check ".ts" in adapter.sourceExtensions
    check config["test"]["setupFiles"][0].getStr() == "tests/setup.nif"

  test "discovery honors directories, compound suffixes, setup outputs and the watch list":
    let root = createTempDir("nifoy-suite-", "")
    defer: removeDir(root)
    writeFile(root / ConfigName, "")
    for dir in ["frontend", "specs", "specs/dist", "specs/node_modules", "specs/bundle", "specs/.cache"]:
      createDir(root / dir)
      writeFile(root / dir / "Ignored.nif", "broken")
      if dir != "specs": writeFile(root / dir / "Ignored.spec.nif", "broken")
    writeFile(root / "specs/abc.dom.spec.nif", """(tsx (module "export const value = 42"))""")
    writeFile(root / "specs/setup.nif", """(tsx (output "helpers/setup.tsx") (module "export const setup = true"))""")
    writeFile(root / "specs/helpers.ts", "export const value = 1")
    let config = %*{"entry": "frontend/Home.nif", "watch": ["frontend"],
      "outDir": "specs/bundle", "test": {"dirs": ["specs"],
        "setupFiles": ["specs/setup.nif", "specs/helpers.ts"]}}
    let plan = selectFramework(config).plan(root, config, true)
    check plan.sources.len == 2
    check "src/specs/abc.dom.spec.tsx" in plan.sources
    check "src/specs/helpers.ts" in plan.assets
    check "./helpers/setup.tsx" in plan.support["vite.config.mjs"]
    check "./src/specs/helpers.ts" in plan.support["vite.config.mjs"]
    check root / "specs/abc.dom.spec.nif" in sourceTimes(root, watchDirs(root, config, true))
    check root / "specs/abc.dom.spec.nif" notin sourceTimes(root, watchDirs(root, config))
    config["assetDirs"] = newJArray()
    check "src/specs/helpers.ts" notin selectFramework(config).plan(root, config, true).assets
    plan.assets.publish()
    check fileExists(root / workDir(true) / "src/specs/helpers.ts")
    check not fileExists(root / WebDir / "src/specs/helpers.ts")

  test "source filters follow explicit outputs for mixed TS and TSX, including short paths":
    let root = createTempDir("nifoy-mixed-tests-", "")
    defer: removeDir(root)
    writeFile(root / ConfigName, "")
    createDir(root / "tests")
    createDir(root / "frontend")
    writeFile(root / "tests/state.test.nif",
      """(ts (output "unit/renamed.test.ts") (module "export const n: number = 1"))""")
    writeFile(root / "frontend/state.test.nif", """(tsx (module "export const view = <p />"))""")
    writeFile(root / "tests/init.nif",
      """(ts (output "support/start.ts") (module "export const ready = true"))""")
    let config = %*{"entry": "frontend/Home.nif", "test": {"setupFiles": ["tests/init.nif"]}}
    for name in ["react", "solid"]:
      config["framework"] = %name
      let plan = selectFramework(config).plan(root, config, true)
      check "./support/start.ts" in plan.support["vite.config.mjs"]
      check plan.resolveTestArgs(@["tests/state.test.nif"]) == @["unit/renamed.test.ts"]
      check plan.resolveTestArgs(@["state.test.nif"]) ==
        @["src/frontend/state.test.tsx", "unit/renamed.test.ts"]
      check plan.resolveTestArgs(@["state", "--watch"]) == @["state", "--watch"]

  test "different test inputs cannot write the same output":
    let root = createTempDir("nifoy-conflict-", "")
    defer: removeDir(root)
    writeFile(root / ConfigName, "")
    for name in ["a.spec.nif", "b.test.nif"]:
      writeFile(root / name, """(tsx (output "src/same.test.tsx") (module "export const test = true"))""")
    let config = %*{"entry": "Home.nif"}
    expect CatchableError: discard selectFramework(config).plan(root, config, true)

  test "bad test settings fail only when testing":
    for options in [%*{"runner": "unknown"}, %*{"dirs": ["../other"]}, %*{"dirs": []},
                    %*{"setupFiles": ["../setup.nif"]}, %*{"setupFiles": 123}]:
      let config = %*{"entry": "frontend/views/Counter.nif", "test": options}
      let adapter = selectFramework(config)
      discard adapter.plan(Counter, config)
      expect ValueError: discard adapter.plan(Counter, config, true)
