import std/jsffi

{.emit: "import { createElement, useState } from 'react';".}

proc useCount(initial: int): JsObject {.importjs: "useState(#)".}
proc value(state: JsObject): int {.importjs: "#[0]".}
proc update(state: JsObject; next: int) {.importjs: "#[1](#)".}
proc button(onClick: proc (); label: cstring): JsObject {.
  importjs: "createElement('button', { onClick: # }, #)".}

proc Counter(): JsObject {.exportc.} =
  let state = useCount(0)
  let count = state.value
  proc increment() =
    state.update(count + 1)
  button(increment, cstring("Count: " & $count))

{.emit: "export { Counter };".}
