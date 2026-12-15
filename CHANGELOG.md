# Changelog

## v0.2

Nifoy now supports Ionic React and Capacitor for Android and iOS projects.

- Create an Ionic React starter with `nifoy init mobile --framework ionic-react`.
  The example connects an Ionic button to compiled Nim logic.
- Reuse a view across web and mobile builds. Select project settings,
  the entry view, Ionic CLI settings and Capacitor settings independently
  with `--config`, `--entry`, `--ionic-config` and `--capacitor-config`
  before the command. Each project configuration gets its own lockfile.
- Generate Ionic and Capacitor JSON files from NIF with `nifoy ionic config`.
  The starter derives Capacitor's web directory from the build output.
- Build and transfer web assets with `nifoy cap add`, `sync` or `copy`.
  Use `nifoy cap open` to continue in Android Studio or Xcode.
- Distinguish CLI notices, installed development dependencies and licenses
  for the web bundle. The setup guides include configuration and code examples.

### Verification

Nim, Node.js and Vitest tests passed. React, Solid and Ionic React production
builds passed. Switching targets preserved the default settings and lockfile.
The bundled Ionic counter incremented in jsdom. Android and iOS project
generation and synchronization passed with matching web assets and notices.
Native compilation, signing and device testing remain separate steps.

## v0.1

Nifoy's first release builds React and Solid frontends from NIF templates
and Nim application logic.

- Create a project with `nifoy init` and use `dev`, `build` and `preview`
  to run Vite. Forward additional options with `nifoy vite`.
- Mix NIF modules, compiled Nim functions, TypeScript, JSX, CSS and static
  assets. Configure the output directory, public URL, API proxy and manifest
  for an independently managed backend.
- Install frontend packages with `nifoy add` and restore them from
  `nifoy.lock.json`. Use `--dev` for development dependencies.
- Write Vitest tests and setup modules in NIF. Use `nifoy test` to run
  individual files, a full suite or a watch session.
- Inspect third-party notices and include license texts in production builds.

### Verification

Nim and Node.js tests passed. React and Solid starters produced production
bundles. The counter's component and logic tests passed in Vitest, including
individual file selection and reruns after source changes.
