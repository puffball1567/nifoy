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

## Tools installed separately

Nifoy invokes Nim, npm, Vite, Vitest and the project's Capacitor CLI as
external programs. The Nifoy distribution includes its own starter source.
Developers install the tools and framework packages separately. Run
`nifoy licenses --npm` for an inventory of installed dependencies, including
development tools. It reads the web lockfile and, for Capacitor projects,
the installed root packages. This inventory is for inspection.

## Code distributed with an application

The generated Vite configuration writes `THIRD_PARTY_LICENSES.txt` next to
the production bundle. It collects notices for code and assets included in
the web build, including the Nim runtime and Vite's preload polyfill when
used. The selected framework may contribute [React and React DOM](https://github.com/facebook/react/blob/main/LICENSE),
[Solid](https://github.com/solidjs/solid/blob/main/LICENSE) or
[Ionic Framework](https://github.com/ionic-team/ionic-framework/blob/main/LICENSE).
The actual versions come from the application lockfile.

If `@ionic/react` omits its license file, the report references the MIT text
from `@ionic/core` only when the versions, repository, exact dependency and
license agree. Missing or mismatched texts still produce warnings.

Capacitor copies the web report with the web assets. For a native release,
review the [Capacitor runtime](https://github.com/ionic-team/capacitor/blob/main/LICENSE),
platform libraries and plugins included in the native binary separately.
For additional libraries, fonts, images or other material outside the web
report, put notices in `THIRD_PARTY_NOTICES.txt` next to `nifoy.nif`.
Review missing-text warnings and the resulting file before distribution.

## Optional backend examples

These libraries are installed separately by developers running the
[backend examples](examples/backend/README.md).

| Component | License |
| --- | --- |
| [Jazzy Framework](https://github.com/canermastan/jazzy-framework) | [MIT](licenses/jazzy.txt) |
| [Prologue](https://github.com/planety/prologue) | [Apache License 2.0](licenses/Apache-2.0.txt) |

Each server project manages the notices for its own dependencies.
