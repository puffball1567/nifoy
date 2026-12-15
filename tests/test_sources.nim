import std/unittest
import nifkit/[document, markup]
import ../src/nifoy/sources

suite "Nifoy editing syntax":
  test "fences preserve code through a standard NIF round trip":
    let input = """(.nif27)
(.lang "tsx")
(tsx
  (setup
```ts
const label = String(3)
```
  )
  (p (expr "label")))"""
    let canonical = normalizeTemplate(input)
    let tree = parseNif(canonical)
    check tree[2][0][0].text == "const label = String(3)\n"
    check parseNif(tree.renderNif()).renderTsxModule() == tree.renderTsxModule()
  test "ordinary NIF stays readable and missing fences get a diagnostic":
    let ordinary = "(.nif27)\n(.lang \"tsx\")\n(tsx (p \"text\"))"
    check normalizeTemplate(ordinary) == ordinary
    expect ValueError: discard normalizeTemplate("```ts\nlet x = 1")
