proc rgbLabel(color: int): cstring {.exportc.} =
  let red = (color shr 16) and 255
  let green = (color shr 8) and 255
  let blue = color and 255
  cstring("rgb(" & $red & ", " & $green & ", " & $blue & ")")

{.emit: "export { rgbLabel };".}
