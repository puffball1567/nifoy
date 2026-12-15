# How Nifoy builds a frontend

A page can use [TypeScript in a NIF template](../examples/counter/frontend/views/Counter.nif)
to manage React state and call Nim functions. It can also
[place a component](../examples/nim-component/frontend/views/Home.nif)
whose rendering, state and event handlers live in
[Nim](../examples/nim-component/frontend/counter.nim). Both approaches
use the same build process.

## From source files to a browser bundle

| Component | Responsibility |
| --- | --- |
| Nifkit | Read and write NIF and BIF, validate modules, generate TS and TSX, and resolve imports using the generated file paths. Its JSON exporter reads Nifoy settings. |
| [Nifoy CLI](../src/nifoy.nim) | Load the project, run `nim js` and npm, place generated files, start frontend tools and watch for changes. |
| [Framework adapter](../src/nifoy/adapter.nim) | Choose dependencies, startup code, configuration files and commands for the selected framework. |
| npm | Resolve and install frontend dependencies. |
| Vite | Resolve JavaScript modules, transform JSX, serve the app during development and bundle it for production. |

Nifkit also supports XML conversion and can run independently. Nifoy uses
the project plan returned by Nifkit. Manage Nim dependencies with Nimble
and the application's `.nimble` file. The compiler that Nifoy invokes with
`nim js` must be able to find those packages.

### Framework selection

The [framework selector](../src/nifoy/frameworks.nim) reads `framework`
from the selected configuration. It defaults to `react` and rejects unknown
values. The `add`, `build` and `dev` commands share this selection.
`add` needs only the dependency manifest. For `build` and `dev`, the adapter
returns a `BuildPlan` containing generated sources, startup and configuration
files, assets, and pairs of Nim inputs and JavaScript outputs.

React, Ionic React and Solid share the [TSX and Vite implementation](../src/nifoy/vite_tsx.nim).
It passes one entry and a loader that normalizes source text to
`planTsxProject(projectRoot, entry, loader)`. Nifkit follows typed imports
and returns the entry's output path, TS and TSX sources by destination,
and Nim compilation inputs. `renderTsModule` and `renderTsxModule` can
also render trees whose module specifiers are already resolved.

Switching adapters changes the defaults and generated files. Explicit
dependencies stay in place. A React hook such as `useState` needs a
framework-specific replacement when moving to Solid. The counter's
[nextCount function](../examples/counter/frontend/logic.nim) can stay the same.

The application and its router handle navigation. The shared build plan
leaves the choice of template format, build tool and number of entries to
each adapter. A future adapter could follow a framework's file conventions
for routing. Nifoy currently has no SvelteKit adapter.

### NIF syntax and interoperability

With Nifkit 0.5.2 or later, `(ts …)` defines a TypeScript module and
`(tsx …)` defines a TSX module. An optional standalone `(.lang "ts")` or
`(.lang "tsx")` header must match the body. Explicit output paths must
use the corresponding `.ts` or `.tsx` extension.

Nifkit defines the meaning of the standard NIF compound nodes `ts`, `tsx`,
`import`, `output`, `setup`, `expr` and `module`. Nifoy's
[source loader](../src/nifoy/sources.nim) turns line-delimited `ts`, `tsx`,
`js` and `jsx` code fences into NIF string nodes. For example, run
`nifoy normalize frontend/views/Counter.nif` in the counter project to get
standard NIF for `niftools`. Fences are an editing convenience specific to
Nifoy. After a round trip, resolving typed imports still requires the
referenced sources and their positions in the project.

Nifkit's codecs support NIF 2027 and BIF v5. Round-trip tests with Nimony's
`niftools` cover module suffixes on global symbols with trailing dots,
escaped identifiers such as `field\2Ename`, and normalized TSX templates.

## Templates and imports

This simplified [counter](../examples/counter/frontend/views/Counter.nif)
shows how to use a NIF component and a Nim function in one view.

````nif
(.nif27)
(.lang "tsx")
(tsx
  (output "src/views/Counter.tsx")
  (import "react" (only useState))
  (import (nif "../components/Instructions.nif") (default Instructions))
  (import (nim "../logic.nim" (output "src/logic/counter.js"))
    (only nextCount as incrementCount))
  (setup
```ts
    const [count, setCount] = useState(0)
    const increment = () => setCount(current => incrementCount(current))
```
  )
  (main
    (Instructions)
    (p "Count: " (expr "count"))
    (button (kv onClick (expr "increment")) "+1")))
````

- `setup` runs inside the component function before it returns JSX. Put
  local variables, hooks and event handlers here.
- `expr` supplies a JSX child or attribute expression. For example,
  `(kv onClick (expr "increment"))` becomes `onClick={increment}`.
- `(only A B as C)` generates `import { A, B as C } from "…"`. Use
  `(default Component)` for a default import. Both forms work for Nim modules.
- In [Nim](../examples/counter/frontend/logic.nim), `exportc` preserves
  a function's name and `emit` supplies the ES module export. JavaScript
  output can use `.js` or `.mjs`. The generated `package.json` sets
  `type` to `module`.

### Source and output paths

Resolve `(nif "…")` and `(nim "…")` inputs relative to the NIF file
declaring the import. A NIF template specifies its own `(output "…")`.
A Nim import can specify `(nim "…" (output "…"))`. Giving one Nim source
two different explicit outputs is an error.

Output paths start at `.nifoy/web/`. By default, the source path relative
to the project root appears under `src/` with a `.ts`, `.tsx` or `.js`
extension. Planning catches output collisions and references outside the
project.

A relative module import connects the importing file's **output directory**
to the target's **output file**. If `Instructions` generates
`src/ui/Instructions.tsx`, the counter above imports `../ui/Instructions.tsx`.
Moving the output updates the import. Vite resolves package names such as
`react`.

### Handwritten code and assets

In the [color palette](../examples/assets/frontend/Home.nif), `setup` handles
React state and `expr` passes a handler to a handwritten TSX component.
[Nim](../examples/assets/frontend/color.nim) converts colors and
[JavaScript](../examples/assets/frontend/copy.js) handles the clipboard.
Nifoy passes the code inside `setup` and `expr` through to Nifkit.

For `(import "./style.css")` in `frontend/Home.nif`, Nifoy mirrors
`frontend/style.css` to `.nifoy/web/src/frontend/style.css`. If the template
sets `(output "src/views/Home.tsx")`, the adapter adjusts the import to
`../frontend/style.css`. Handwritten files retain their relative paths.
Vite resolves images and fonts referenced in CSS.

- `assetDirs` defaults to the top-level directory containing the entry. A
  root-level entry selects the entire project. Limit the scan with
  `(kv "assetDirs" (aconstr "frontend" "shared/ui"))` or disable it with
  an empty `(aconstr)`.
- The [asset scanner](../src/nifoy/assets.nim) includes JS, TS, JSX, TSX,
  CSS, images and fonts. It skips hidden files, symlinks, dependencies,
  caches and output directories. A collision with generated code stops
  the build before files are copied.
- During `dev`, editing a mirrored file updates only that file. Adding,
  removing or renaming files rebuilds the plan and removes obsolete copies.
  Mirrored JavaScript and Nim-generated JavaScript have separate records.
- Use `public/` for files that Vite should serve and copy unchanged. An
  overlapping `outDir` such as `public/ui` disables automatic public directory
  mapping. An explicit `vite.publicDir` takes precedence.

## Project configuration and development

`nifoy init [DIRECTORY]` defaults to the current directory and React.
Use `--framework solid` or `--framework ionic-react` for another starter.
Nifoy checks for conflicts before writing files and preserves an existing
`.gitignore`.

The project configuration uses the NIF JSON dialect. An object uses
`(oconstr (kv key value) …)` and an array uses `(aconstr …)`. Nifoy reads
the configuration through Nifkit's JSON exporter and generates
`package.json`, `tsconfig.json` and `vite.config.mjs`.

```nif
(.nif27)
(.lang "json")
(oconstr
  (kv "entry" "frontend/views/Counter.nif")
  (kv "framework" "react")
  (kv "outDir" "backend/static")
  (kv "dependencies" (oconstr
    (kv "react" "^19.0.0"))))
```

`outDir` is a project subdirectory outside `.nifoy/`. Starters use `dist/`.
When `outDir` is absent, `vite.build.outDir` applies relative to the Vite
root. The default destination is `.nifoy/web/dist/`. Template and Nim
output paths remain relative to `.nifoy/web/`.

1. `nifoy add PACKAGE[@VERSION]` installs an npm dependency and updates the
   selected configuration and its lockfile.
2. `nifoy build` gets the TS and TSX plan, compiles the referenced Nim
   modules with `nim js`, installs dependencies and writes the generated
   sources, settings and startup files to `.nifoy/web/`. Vite produces the bundle.
3. `nifoy dev` watches sources. Vite uses Fast Refresh for React edits and
   reloads the page when Nim-generated JavaScript changes. If parsing NIF
   or compiling Nim fails, Nifoy reports the error and retains the last
   successfully generated sources.

Commit the configuration and its sibling lockfile together. The defaults
are `nifoy.nif` and `nifoy.lock.json`. With `nifoy --config web.nif build`,
Nifoy uses `web.lock.json`. When the lock matches the declared dependencies,
Nifoy copies it to `package-lock.json` in a new workspace and runs `npm ci`.
See [switching targets](../README.md#5-switch-between-web-and-mobile-builds)
for entry, Ionic and Capacitor overrides.

### Vite commands

The adapters run the project's Vite in `.nifoy/web/`. Relative paths in Vite
arguments start there. Nifoy forwards options after `dev`, `build` and
`preview`. The longer `nifoy vite build` and `nifoy vite preview` forms run
the same preparation.

| Command | Behavior |
| --- | --- |
| `nifoy dev --port 3010` | Generate sources, start Vite and watch for edits. |
| `nifoy build --sourcemap` | Generate sources and build with source maps. |
| `nifoy build --watch` | Watch NIF, Nim and assets while Vite rebuilds. |
| `nifoy preview --port 4173` | Apply preview settings and serve the previous bundle without regenerating sources. |
| `nifoy vite --version` or `nifoy vite build --help` | Install Vite if missing and skip NIF and Nim compilation. |

### Ionic React and Capacitor

The [Ionic example](../examples/ionic/README.md) uses React's mounting
code and adds Ionic dependencies and a mobile viewport. The page and
initialization use TSX and TS in NIF. Nim computes the next count.

`nifoy ionic config` uses Nifkit to convert `ionic.config.nif` and
`capacitor.config.nif` to JSON at the project root. Nifoy checks both
inputs before writing and protects manually edited JSON. Ionic React
runs this step during `dev` and `build`. Both configuration files remain
watched even if `watch` lists only `frontend/`.

`nifoy cap` runs the Capacitor CLI from the root npm installation.
`add`, `copy` and `sync` check that `outDir` and `webDir` agree, then
build the web app. `open` starts the IDE. Platform tools handle native
compilation and signing.

### Frontend tests

Vitest runs test bodies written in `module`. The JSX in
[Counter.test.nif](../examples/counter/frontend/views/Counter.test.nif)
uses `(tsx …)` and generates `Counter.test.tsx`.
[logic.spec.nif](../examples/counter/tests/logic.spec.nif) and
[setup.nif](../examples/counter/tests/setup.nif) use `(ts …)` and generate
`logic.spec.ts` and `setup.ts`.

- Install Vitest with `nifoy add --dev vitest`. For DOM tests add `jsdom`
  and set `test.environment`. The [counter configuration](../examples/counter/nifoy.nif)
  uses `test.setupFiles` for shared setup.
- By default `nifoy test` searches the top-level directory containing the
  app entry and `tests/`. A root-level entry selects the whole project.
  Set `test.dirs` to narrow discovery in a shared repository.
- Nifoy builds an in-memory entry importing the tests and setup modules.
  Nifkit plans their dependencies together. This lets Nifoy compile each
  shared Nim module once and detect output collisions before writing.
- Tests run in `.nifoy/web/.tests/`. They share npm dependencies with
  the app and keep separate generated file lists and Nim caches. Normal
  `dev` and `build` runs omit the test entry.
- `nifoy test tests/logic.spec.nif` maps the source path to the generated
  output, including custom `output` paths. In watch mode, a changed output
  path for a selected test restarts Vitest with the new path.
- `nifoy test` runs once. With `--watch`, Nifoy regenerates changed NIF
  and Nim sources and Vitest reruns affected tests. Vitest handles test
  selection, assertions and coverage.

### Third-party notices

`nifoy licenses` prints the [notices embedded in the CLI](../THIRD_PARTY_NOTICES.md).
`nifoy licenses --npm` inventories installed packages, including development
tools and root dependencies for Capacitor projects. Users install external
tools separately. Review libraries included in native apps separately.

The generated Vite configuration uses bundle metadata to write
`THIRD_PARTY_LICENSES.txt` beside the production assets. When the bundle
includes compiled Nim code, the report includes Nim's copyright and MIT
license for runtime helpers such as string conversion. The report adds
no application UI.

Add notices for external Nim packages, manually supplied fonts, images
and other assets to `THIRD_PARTY_NOTICES.txt` at the project root. Nifoy
appends them to the report. Review missing texts and omissions before
distribution.

## Connecting to a backend

### React and Laravel over HTTP

React Router might display `/ui/users` and request `GET /api/users`.
Laravel checks permissions, queries the database and returns JSON.

| Owner | Responsibilities |
| --- | --- |
| Frontend application | Page routes, state, API calls and rendering responses. |
| Nifoy | Frontend builds, file watching, development proxy settings, public URLs and output paths. |
| Backend application | API routes, authentication, authorization, business logic, database access, server dependencies, builds and processes. |

Run the API separately in development. Vite forwards requests under `/api`.
For direct visits to `/ui/users` in production, configure the server to
return `/ui/index.html` for client-side routes. Handle API calls and static
files on their own paths.

The projects can use separate repositories or a shared repository.
Deploy the frontend independently or set `outDir` to a directory the
backend serves.

### Nim backends

The [backend example](../examples/backend/README.md) uses the same page
with Jazzy Framework or Prologue. Browser and server code can share Nim
modules or packages that work on both targets. Nifoy compiles the browser
dependencies referenced by the page. The backend builds and runs its own
server.

Each adapter translates [shared settings](../src/nifoy/settings.nim) into
development server and build options.

```nif
(.nif27)
(.lang "json")
(oconstr
  (kv "entry" "frontend/Home.nif")
  (kv "framework" "react")
  (kv "watch" (aconstr "frontend"))
  (kv "outDir" "public/ui")
  (kv "backend" (oconstr
    (kv "base" "/ui/")
    (kv "manifest" (true))
    (kv "proxy" (oconstr
      (kv "/api" "http://127.0.0.1:8080"))))))
```

- `backend.proxy` maps URL prefixes to development targets. The example
  forwards `/api/greeting` with the original path. Configure production
  API routing on the backend.
- `backend.base` sets the public URL path. With `backend.manifest` enabled,
  a server template can find hashed asset names under the `index.html` key
  in `public/ui/manifest.json`.
- Shared settings take precedence and unrelated `vite` options remain in
  effect. An explicit `outDir` preserves unrelated files by default.
  Matching filenames are replaced, so use a dedicated output directory.
- `watch` takes project-relative directories. Use `(aconstr "frontend" "shared")`
  to include shared Nim code. Nifoy also watches the selected settings,
  `nim.cfg` and `config.nims` at the root. Omit `watch` to scan the project.

## Extending and testing Nifoy

For changes spanning both projects, agree on sample NIF inputs, generated
TSX, output paths and expected diagnostics first. The return value of
`planTsxProject` lets each project test its part independently.

| Area | What to verify |
| --- | --- |
| Nifkit conversion and interoperability | Test TS and TSX, Nim compilation inputs and JSON in `tsx_project.nim`, `markup.nim` and `json_export.nim`. Verify conversion after a standard NIF and BIF round trip. |
| Nifoy project management | Exercise the [CLI](../src/nifoy.nim) and [source normalization](../src/nifoy/sources.nim). Check dependency restoration, output relocation and rebuilding after errors. |
| Application integration | Combine npm packages, [NIF components](../examples/counter) and compiled Nim modules. Check production builds and live updates for each adapter. |

### Verification coverage

- Nifkit's `nimble verify` and Nimony `niftools` round trips have passed.
  Nifoy tests conversion of code fences to standard NIF.
- Production builds have been verified for React, Ionic React and Solid.
  React browser checks cover imported NIF components, Nim calls, state
  preservation across template edits, output relocation, recovery after
  invalid edits and page reloads after Nim changes.
- Dependency checks cover `nifoy add`, lockfile updates, restoring a fresh
  workspace with `npm ci` and building the production bundle.
- Live updates for Solid still need verification in a browser.
