# Changelog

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
