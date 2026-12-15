proc nextCount(current: int): int {.exportc.} =
  current + 1

{.emit: "export { nextCount };".}
