import std/[json, os, strutils, tables, tempfiles, unittest]
import nifkit/json_export
import ../src/nifoy/[assets, frameworks]

const Example = currentSourcePath().parentDir.parentDir / "examples" / "assets"

suite "Local web assets":
  test "mixed NIF, TypeScript, JS, CSS and Nim with a custom output":
    let config = nifToJson(readFile(Example / ConfigName)).parseJson()
    let plan = selectFramework(config).plan(Example, config)
    let home = plan.sources["src/views/Home.tsx"]
    check "import \"../frontend/styles/site.css\";" in home
    check "import Palette from \"../frontend/components/Palette.tsx\";" in home
    check "import { copyColor } from \"../frontend/copy.js\";" in home
    check "import { rgbLabel } from \"../frontend/color.js\";" in home
    check "function pick(hex: string)" in home
    check "<Palette onPick={pick}" in home
    check "src/frontend/styles/waves.svg" in plan.assets
    check "src/frontend/colors.ts" in plan.assets
    check "src/frontend/color.nim" notin plan.assets
    check "src/public/palette.txt" notin plan.assets
    check "\"publicDir\":\"../../public\"" in plan.support["vite.config.mjs"]

  setup:
    let root = createTempDir("nifoy-assets-", "")
    let front = root / "frontend"
    let web = root / WebDir
    let config = %*{"entry": "frontend/Home.nif"}
    let adapter = selectFramework(config)
    createDir(front)
    writeFile(front / "Home.nif", """(tsx (import "./site.css") (p "Hi"))""")
  teardown:
    removeDir(root)

  test "preserves local paths, binary data and untracked files across updates":
    writeFile(front / "site.css", "body {}")
    writeFile(front / "logo.png", "\x89PNG\0\r\n\xff")
    writeFile(front / "helper.js", "export const a = 1")
    var plan = adapter.plan(root, config)
    check "import \"./site.css\";" in plan.sources["src/frontend/Home.tsx"]
    plan.assets.publish()
    let dest = web / "src/frontend"
    check readFile(dest / "logo.png") == readFile(front / "logo.png")
    writeFile(dest / "unmanaged.js", "// kept")
    writeFile(front / "site.css", "body { color: red }")
    check not plan.assets.refresh()
    check readFile(dest / "site.css") == "body { color: red }"
    moveFile(front / "helper.js", front / "moved.js")
    removeFile(front / "logo.png")
    check plan.assets.refresh()
    adapter.plan(root, config).assets.publish()
    check not fileExists(dest / "helper.js")
    check not fileExists(dest / "logo.png")
    check fileExists(dest / "moved.js")
    check readFile(dest / "unmanaged.js") == "// kept"

  test "conflicts with NIF or Nim outputs are diagnosed before publishing":
    writeFile(front / "Home.tsx", "export default 123")
    expect ValueError: discard adapter.plan(root, config)
    removeFile(front / "Home.tsx")
    writeFile(front / "logic.nim", "discard")
    writeFile(front / "logic.js", "export default 123")
    writeFile(front / "Home.nif", """(tsx (import (nim "./logic.nim")) (p))""")
    expect ValueError: discard adapter.plan(root, config)
    check not dirExists(web)

  test "a TSX component imports a generated TS module with relocated assets":
    writeFile(front / "Home.nif", """(tsx (import (nif "./format.nif") (only label))
      (p (expr "label")))""")
    writeFile(front / "format.nif", """(.lang "ts")
(ts (output "shared/format.ts")
  (import "./labels.ts" (only title))
  (module "export const label: string = title"))""")
    writeFile(front / "labels.ts", "export const title = 'Home'")
    let plan = adapter.plan(root, config)
    check "../../shared/format.ts" in plan.sources["src/frontend/Home.tsx"]
    check "../src/frontend/labels.ts" in plan.sources["shared/format.ts"]
    writeFile(front / "format.nif", """(ts (module "export const count = 1"))""")
    writeFile(front / "format.ts", "export const count = 2")
    expect ValueError: discard adapter.plan(root, config)

  test "moving from handwritten TSX to NIF protects the new generated file":
    writeFile(front / "Other.tsx", "export default 123")
    adapter.plan(root, config).assets.publish()
    removeFile(front / "Other.tsx")
    writeFile(front / "Home.nif", """(tsx (output "src/frontend/Other.tsx") (p))""")
    let path = web / "src/frontend/Other.tsx"
    writeFile(path, "generated")
    adapter.plan(root, config).assets.publish()
    check readFile(path) == "generated"

  test "additional roots, extensionless imports and URL suffixes":
    config["assetDirs"] = %*["frontend", "shared"]
    createDir(root / "shared")
    writeFile(root / "shared/theme.ts", "export const theme = {}")
    writeFile(front / "icon.svg", "<svg/>")
    writeFile(front / "Home.nif", """(tsx (output "views/Start.tsx")
      (import "../shared/theme" (only theme))
      (import "./icon.svg?url" (default icon))
      (import "pkg" (default P)) (P))""")
    let home = adapter.plan(root, config).sources["views/Start.tsx"]
    check "../src/shared/theme" in home
    check "../src/frontend/icon.svg?url" in home
    check "from \"pkg\"" in home
    config["assetDirs"] = %*["../outside"]
    expect ValueError: discard adapter.plan(root, config)

  test "skips hidden files, build output, caches and symlinks":
    config["outDir"] = %"frontend/bundle"
    for name in [".local", "node_modules", "nimcache", "dist", "bundle"]:
      createDir(front / name)
      writeFile(front / name / "skip.js", "ignored")
    writeFile(front / ".env.js", "ignored")
    when defined(posix):
      writeFile(root / "outside.js", "ignored")
      createSymlink(root / "outside.js", front / "link.js")
    let plan = adapter.plan(root, config)
    plan.assets.publish()
    check not dirExists(web / "src")

  test "the backend's public directory is excluded and explicit Vite options win":
    for output in ["public", "public/ui"]:
      config["outDir"] = %output
      let plan = adapter.plan(root, config)
      check "\"publicDir\":false" in plan.support["vite.config.mjs"]
    config["vite"] = %*{"publicDir": "../../frontend/static"}
    let plan = adapter.plan(root, config)
    check "\"publicDir\":\"../../frontend/static\"" in plan.support["vite.config.mjs"]
