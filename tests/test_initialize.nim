import std/[json, os, strutils, tables, tempfiles, unittest]
import nifkit/[document, json_export]
import ../src/nifoy/[frameworks, initialize]

suite "Project initialization":
  setup:
    let root = createTempDir("nifoy-init-", "")
  teardown:
    removeDir(root)

  test "creates a complete project without installing dependencies":
    let app = root / "new app"
    initProject(app)
    let config = parseNif(readFile(app / ConfigName)).renderJson().parseJson()
    check config["framework"].getStr() == "react"
    check config["outDir"].getStr() == "dist"
    check not dirExists(app / WebDir)
    check "/dist/" in readFile(app / ".gitignore")
    let plan = selectFramework(config).plan(app, config)
    check "src/frontend/views/Home.tsx" in plan.sources
    check plan.modules.len == 1
    check fileExists(plan.modules[0].path)
    check "../../dist" in plan.support["vite.config.mjs"]

  test "existing directories keep unrelated files and ignore rules":
    writeFile(root / ".gitignore", "/custom/\n")
    writeFile(root / "README.md", "Notes")
    initProject(root, "solid")
    check readFile(root / ".gitignore") == "/custom/\n"
    check readFile(root / "README.md") == "Notes"
    let config = parseNif(readFile(root / ConfigName)).renderJson().parseJson()
    check config["framework"].getStr() == "solid"
    let plan = selectFramework(config).plan(root, config)
    check "vite-plugin-solid" in plan.support["vite.config.mjs"]
    expect ValueError: initProject(root)

  test "a conflict leaves no partial starter":
    createDir(root / "frontend")
    writeFile(root / "frontend/logic.nim", "# existing")
    expect ValueError: initProject(root)
    check readFile(root / "frontend/logic.nim") == "# existing"
    check not fileExists(root / ConfigName)
    check not dirExists(root / "frontend/views")
    check not fileExists(root / ".gitignore")

  test "invalid framework creates no files":
    expect ValueError: initProject(root / "app", "unknown")
    check not dirExists(root / "app")
