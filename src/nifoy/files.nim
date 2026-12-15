import std/[os, tempfiles]

proc writeChanged*(path, value: string) =
  if fileExists(path) and readFile(path) == value: return
  createDir(path.parentDir)
  let (file, pending) = createTempFile(".nifoy-", ".tmp", path.parentDir)
  defer:
    if fileExists(pending): removeFile(pending)
  try:
    file.write(value)
  finally:
    file.close()
  moveFile(pending, path)
