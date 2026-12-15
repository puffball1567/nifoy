import std/[json, os, tables]
import ./frameworks

proc initProject*(directory: string; framework = "react") =
  let adapter = selectFramework(%*{"framework": framework})
  var files = adapter.starter(framework)
  let ignore = directory / ".gitignore"
  if not fileExists(ignore) and not symlinkExists(ignore):
    files[".gitignore"] = "/.nifoy/\n/dist/\n"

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
