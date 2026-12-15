import std/[json, strutils, tables, unittest]
import ../src/nifoy/[frameworks, licenses]

suite "Frontend commands":
  test "both adapters forward dev options without changing the watcher":
    for name in ["react", "solid"]:
      let adapter = selectFramework(%*{"framework": name})
      let options = @["--host", "127.0.0.1", "--port", "3010", "--open", "/two words"]
      let dev = adapter.command("dev", options)
      check dev.program == "node"
      check dev.args == @[adapter.installedFile] & options
      check dev.preparation == watchSources
      check adapter.command("dev", @["--"] & options) == dev
      check adapter.command("vite", options) == dev
      check adapter.command("vite", @["serve"]).preparation == watchSources
      check adapter.command("vite", @[]).preparation == watchSources

  test "build and watch have matching passthrough forms":
    let adapter = selectFramework(newJObject())
    let build = adapter.command("build", @["--sourcemap", "--mode", "staging"])
    check build.preparation == generateOnce
    check build.args == @[adapter.installedFile, "build", "--sourcemap", "--mode", "staging"]
    check build == adapter.command("vite", @["build", "--sourcemap", "--mode", "staging"])
    check adapter.command("build", @["--watch"]).preparation == watchSources
    check adapter.command("vite", @["build", "-w"]).preparation == watchSources
    check adapter.command("vite", @["optimize", "--force"]).args ==
      @[adapter.installedFile, "optimize", "--force"]

  test "preview reads output settings without compiling a template":
    let config = %*{"outDir": "frontend/dist", "vite": {"preview": {"port": 4111}}}
    let adapter = selectFramework(config)
    let command = adapter.command("preview", @["--port", "4112"])
    check command.preparation == previewBundle
    check command.args == @[adapter.installedFile, "preview", "--port", "4112"]
    check command == adapter.command("vite", @["preview", "--port", "4112"])
    let files = adapter.previewFiles(".", config)
    check files.len == 1
    check "../../frontend/dist" in files["vite.config.mjs"]
    check "\"preview\":{\"port\":4111}" in files["vite.config.mjs"]

  test "help and version skip source preparation":
    let adapter = selectFramework(newJObject())
    for action in ["vite", "dev", "build", "preview"]:
      check adapter.command(action, @["--help"]).preparation == dependenciesOnly
    check adapter.command("vite", @["--version"]).preparation == dependenciesOnly
    check adapter.command("vite", @["build", "--watch", "-h"]).preparation == dependenciesOnly

  test "CLI embeds license notices independently of the current application":
    check "Copyright (c) 2026 nifkit contributors" in CliNotices
    check "Andreas Rumpf" in CliNotices
    check "Boost Software License - Version 1.0" in CliNotices
    check "Apache License" in CliNotices
    check "Jazzy Framework" notin CliNotices
    check "Capacitor" notin CliNotices
    check "Vite" notin CliNotices
