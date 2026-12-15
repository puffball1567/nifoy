# Third-party notices

## Nifoy CLI

The CLI uses the following components. Run `nifoy licenses` to read the
notices and license texts embedded in the executable.

| Component | Copyright | License |
| --- | --- | --- |
| Nifkit | 2026 nifkit contributors | [MIT](licenses/nifkit.txt) |
| [Nim runtime and standard library](https://nim-lang.org/) | 2006–2026 Andreas Rumpf | [MIT](licenses/nim.txt) |
| Dragonbox in Nim's standard library | 2020 Junekey Jeon and 2020 Alexander Bolz | [Boost Software License 1.0](licenses/BSL-1.0.txt) |
| Schubfach in Nim's standard library | 2020 Alexander Bolz | [Boost Software License 1.0](licenses/BSL-1.0.txt) |
| Nim's Windows environment helper, adapted from Folly | Facebook, Inc. and its affiliates | [Apache License 2.0](licenses/Apache-2.0.txt) |

## Frontend applications

The adapters use [React and React DOM](https://github.com/facebook/react/blob/main/LICENSE)
or [Solid](https://github.com/solidjs/solid/blob/main/LICENSE) with
[Vite](https://github.com/vitejs/vite/blob/main/packages/vite/LICENSE.md)
and [plugin-react](https://github.com/vitejs/vite-plugin-react) or
[vite-plugin-solid](https://github.com/solidjs/solid-vite-plugin).
The installed versions depend on the project's configuration and lockfile.

Run `nifoy licenses --npm` in the application to inspect installed npm
packages, including transitive dependencies and development tools.
Production builds include `THIRD_PARTY_LICENSES.txt` with notices from
packages used in the bundle and the Nim runtime when applicable.
For additional libraries, fonts, images, or other material outside npm,
put the required notices in `THIRD_PARTY_NOTICES.txt` next to `nifoy.nif`.
Review missing-text warnings and the resulting file before distribution.

## Optional backend examples

These libraries are installed separately by developers running the
[backend examples](examples/backend/README.md).

| Component | License |
| --- | --- |
| [Jazzy Framework](https://github.com/canermastan/jazzy-framework) | [MIT](licenses/jazzy.txt) |
| [Prologue](https://github.com/planety/prologue) | [Apache License 2.0](licenses/Apache-2.0.txt) |

Each server project manages the notices for its own dependencies.
