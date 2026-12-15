import std/[json, os, strutils, tables, unittest]
import nifkit/json_export
import ../src/nifoy/[frameworks, watch]

const Example = currentSourcePath().parentDir.parentDir / "examples" / "backend"

suite "Backend integration":
  test "the same backend settings work with either frontend":
    let config = parseJson(nifToJson(readFile(Example / ConfigName)))
    config["vite"] = %*{"server": {"port": 5000, "proxy": {"/other": "http://localhost:9000"}}}
    for framework in ["react", "solid"]:
      config["framework"] = %framework
      let plan = selectFramework(config).plan(Example, config)
      let vite = plan.support["vite.config.mjs"]
      check "\"base\":\"/ui/\"" in vite
      check "\"outDir\":\"../../public/ui\"" in vite
      check "\"manifest\":\"manifest.json\"" in vite
      check "\"/api\":\"http://127.0.0.1:8080\"" in vite
      check "\"/other\":\"http://localhost:9000\"" in vite
      check "\"port\":5000" in vite
      check "fetch(\"/api/greeting\")" in plan.sources["src/frontend/Home.tsx"]

  test "frontend watches exclude server code and retain project settings":
    let config = parseJson(nifToJson(readFile(Example / ConfigName)))
    let watched = sourceTimes(Example, watchDirs(Example, config))
    check (Example / ConfigName) in watched
    check (Example / "frontend/Home.nif") in watched
    for file in ["jazzy_server.nim", "prologue_server.nim"]:
      let path = Example / "backend" / file
      check path notin watched
      check path in sourceTimes(Example, watchDirs(Example, newJObject()))

  test "bad integration settings report errors before a build":
    for backend in [%*{"base": "ui"}, %*{"manifest": "yes"},
                    %*{"proxy": {"/api": "localhost"}}, %*{"proxy": {"api": "http://localhost"}}]:
      expect ValueError: discard webSettings(Example, %*{"backend": backend})
    expect ValueError: discard watchDirs(Example, %*{"watch": ["../other"]})
    expect ValueError: discard watchDirs(Example, %*{"watch": []})
