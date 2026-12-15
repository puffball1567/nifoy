# Place a Nim component in a NIF page

Write the page layout in NIF, import a React component from Nim, then run
`nifoy build` to produce a production bundle in `dist/`.

Nifkit generates TSX and resolves imports. Nifoy calls `nim js`, places the
JavaScript alongside the generated frontend modules and installs the npm
dependencies. Vite bundles the page and the compiled component together.

In [Home.nif](frontend/views/Home.nif), the `(Counter)` node determines
where the button appears. [counter.nim](frontend/counter.nim) calls React's
`useState` and `createElement` with Nim's JavaScript interop. The component
defines the button, reads its state and handles clicks in Nim.

Follow the [installation guide](../../README.md#getting-started) to set up Nifoy, Nim and Node.js.
From this directory, run

```sh
nifoy build
nifoy preview
```

Open the preview URL and click **Count: 0**. The button should read **Count: 1**.

Stop the preview with Ctrl+C and run `nifoy test`. The
[component test](frontend/views/Home.test.nif) renders the page in jsdom
and checks the initial label and two clicks.

## Follow the generated import

The path `../counter.nim` is relative to `frontend/views/Home.nif`.
Nifkit resolves the named import and emits the following TSX in
`.nifoy/web/src/frontend/views/Home.tsx`.

```tsx
import { Counter } from "../counter.js";

export default function View() {
  return (<main><h1>{"Nim component"}</h1><Counter /></main>);
}
```

Nifoy compiles `frontend/counter.nim` to `.nifoy/web/src/frontend/counter.js`.
The `exportc` pragma preserves the name `Counter`, and the final `emit`
exports it from the JavaScript module. Edit the NIF and Nim sources and
run `nifoy build` to regenerate both files.

For an example that keeps React state in the template and calls a Nim
function to update the count, see [Counter.nif](../counter/frontend/views/Counter.nif).
