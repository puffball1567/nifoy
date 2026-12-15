import std/[json, os, tables]
import ./[frameworks, ionic]

proc initProject*(directory: string; framework = "react") =
  let adapter = selectFramework(%*{"framework": framework})
  var files = adapter.starter(framework)
  let ignore = directory / ".gitignore"
  if not fileExists(ignore) and not symlinkExists(ignore):
    files[".gitignore"] = "/.nifoy/\n/dist/\n"
    if "package.json" in files: files[".gitignore"].add "/node_modules/\n"

  if "ionic.config.nif" in files:
    checkCapConfig(directory)
    for name in ["ionic.config.json", CapConfig]:
      if fileExists(directory / name) or dirExists(directory / name) or symlinkExists(directory / name):
        raise newException(ValueError, "existing configuration: " & name)
      if ".gitignore" in files: files[".gitignore"].add "/" & name & "\n"

  # Check the whole starter before creating anything, including parent directories.
  for path in files.keys:
    let target = directory / path
    if fileExists(target) or dirExists(target) or symlinkExists(target):
      raise newException(ValueError, "refusing to overwrite " & path)
    var parent = path.parentDir
    while parent.len > 0:
      if fileExists(directory / parent) or symlinkExists(directory / parent):
        raise newException(ValueError, "cannot create starter files under " & parent)
      parent = parent.parentDir

  for path, content in files:
    let target = directory / path
    createDir(target.parentDir)
    writeFile(target, content)
