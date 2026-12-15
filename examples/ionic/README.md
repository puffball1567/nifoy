# Ionic React with Capacitor

Run `nifoy dev` here or create a fresh project with
`nifoy init my-app --framework ionic-react`. Use Node.js 22 or later
with npm for Capacitor 8. The first web build only installs web packages.
Click **Increment** to call [nextCount](frontend/logic.nim) from
[Home.nif](frontend/views/Home.nif). [frontend/ionic.nif](frontend/ionic.nif)
initializes Ionic React and imports its CSS. Pass any
[Ionic runtime options](https://ionicframework.com/docs/developing/config) to
`setupIonicReact()` there.

## Configure the project

Keep the following files beside [nifoy.nif](nifoy.nif). Each uses the NIF
JSON dialect, so a nested object uses `oconstr`, an array uses `aconstr`
and a boolean uses `(true)` or `(false)`.

| Edit | Generated at the project root | Settings reference |
| --- | --- | --- |
| [ionic.config.nif](ionic.config.nif) | `ionic.config.json` | [Ionic CLI](https://ionicframework.com/docs/cli/configuration) |
| [capacitor.config.nif](capacitor.config.nif) | `capacitor.config.json` | [Capacitor](https://capacitorjs.com/docs/config) |

Choose the project name in the first file. Set your own `appId` and
`appName` in the second **before adding a platform**. Run
`nifoy ionic config` to render the JSON files through Nifkit without
installing packages or compiling the app. You can inspect the results or
use them with separately installed tools. The Ionic React starter also
regenerates them during development, builds and Capacitor operations.

Set `outDir` in `nifoy.nif` to a dedicated directory such as `dist`.
Capacitor copies that directory into the app. If you omit `webDir`, Nifoy
fills it from `outDir`. An explicit `webDir` must resolve to the same
directory for `add`, `copy` and `sync`.

In an existing project you can keep a hand-written JSON file by omitting
its corresponding NIF file. To migrate, transfer the values to NIF and move
the original JSON aside. Nifoy stops if a generated JSON file has been
edited or if a competing Capacitor JS or TS config exists. If you clear
`.nifoy/`, also clear the generated JSON after saving any local changes.

## Switch targets

Run `nifoy --config web.nif build` here to build the same Ionic screen with
the React adapter in `dist-web/`. Run `nifoy build` to return to the Ionic
defaults. The example includes [web.nif](web.nif) as an optional second
configuration. See [target selection](../../README.md#5-switch-between-web-and-mobile-builds)
for the four independent file options.

To add mobile builds to a React app, save [nifoy.nif](nifoy.nif) as
`phone.nif` and point `entry` at the existing view. Retain any dependencies
used by that view. Choose a separate output directory. Use
`nifoy --config phone.nif build` for the web assets. For native projects,
add the two settings files above and merge the Capacitor dependencies
from [package.json](package.json) into your root manifest. Use
`nifoy --config phone.nif cap add android` for the first Android build.

## Prepare native projects

Run each `add` once, choosing the platforms you use.

```sh
nifoy cap add android
nifoy cap add ios --packagemanager SPM
nifoy cap sync
```

`add`, `sync` and `copy` build the web app first. Use `nifoy cap copy android`
for a web-only change or `nifoy cap sync ios` to update native plugins too.
Omit the platform on `sync` or `copy` to update all added platforms.
`nifoy cap open android` opens Android Studio. On macOS, `nifoy cap open ios`
opens Xcode. Use the [native development environment](https://capacitorjs.com/docs/getting-started/environment-setup)
for compiling, signing and testing on a device.

## Dependencies and distribution

- Web dependencies live in `.nifoy/web/`. Use `nifoy add` for the frontend.
- [package.json](package.json) at the root declares Capacitor and its
  platforms. Nifoy installs them when the local CLI is missing. Use npm in
  the root to change native dependencies. Commit `package-lock.json`,
  `nifoy.lock.json`, the NIF sources and your native projects.
- `nifoy licenses --npm` inventories both installations. The web build
  includes a separate `THIRD_PARTY_LICENSES.txt` for bundled code. Review
  [native notices](../../THIRD_PARTY_NOTICES.md) before distributing an app.
