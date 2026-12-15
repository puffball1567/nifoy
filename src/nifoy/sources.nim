import std/strutils
import nifkit/document

proc invalid(message: string) {.noreturn.} =
  raise newException(ValueError, message)

proc emitString(value: string): string =
  let tree = newNifDocument()
  tree.add tree.newString(value)
  tree.renderNif()

proc openingFence(line: string): int =
  var count = 0
  while count < line.len and line[count] == '`': inc count
  if count >= 3 and line[count .. ^1] in ["ts", "tsx", "js", "jsx"]:
    return count

proc normalizeTemplate*(source: string): string =
  ## Converts line-delimited JS/TS fences into standard NIF string nodes.
  var fence, fenceLine, lineNumber = 0
  var code: string
  var quote = '\0'
  for line in source.splitLines(keepEol = true):
    inc lineNumber
    let trimmed = line.strip()
    if fence != 0:
      if trimmed.len == fence and trimmed == repeat('`', fence):
        result.add emitString(code)
        result.add repeat('\n', lineNumber - fenceLine + 1)
        code.setLen(0)
        fence = 0
      else:
        code.add line
      continue
    if quote == '\0':
      fence = openingFence(trimmed)
      if fence != 0:
        fenceLine = lineNumber
        continue
    result.add line
    var index = 0
    while index < line.len:
      let c = line[index]
      if c == '\\':
        inc index
      elif c == quote:
        quote = '\0'
      elif quote == '\0' and c in {'"', '\'', '#'}:
        quote = c
      inc index
  if fence != 0: invalid("unclosed code fence at line " & $fenceLine)
