# Nifoy を使い始める

NIF で画面を組み立て、Nim で書いたコンポーネントを配置すると、**`nifoy build`** で本番用のバンドルを作れます。NIF 内の TypeScript で状態やイベントを扱い、Nim に計算を任せる方法もあります。

Nifkit が NIF から TSX と import 文を生成します。Nifoy は参照先の Nim モジュールを `nim js` でコンパイルし、生成したファイルを配置して npm の依存をそろえます。最後に Vite が画面と Nim 由来の JavaScript をまとめます。

Nifoy は React、Ionic React、Solid に対応しています。API サーバーや画面のルーティングはアプリ側で管理します。

## インストール

[Nim](https://nim-lang.org/install.html) 2.2 以上と Nimble、Git、npm 付きの [Node.js](https://nodejs.org/) を用意します。Node.js は 24 LTS を推奨します。アプリのビルドでも Nim を使うため、インストール後も `nim` を実行できる状態にしておきます。

Linux x86-64 では、リリースの CLI アーカイブを展開して `nifoy` を `PATH` の通った場所に置く方法もあります。Nifkit は実行ファイルに組み込まれています。アプリの開発には Nim、Node.js、npm が必要です。

[v0.2.1 のソース](https://github.com/puffball1567/nifoy/releases/tag/v0.2.1) を展開し、`nifoy.nimble` のあるディレクトリで実行します。

```sh
nimble install -y
nifoy --version
```

Nimble が Nifkit 0.5.2 以上をインストールします。`nifoy 0.2.1` と出れば準備完了です。コマンドが見つからない場合は Nimble の実行ファイルの配置先（通常は `~/.nimble/bin`）を `PATH` に追加してください。

## 最初の画面を動かす

プロジェクトを置きたいディレクトリで実行します。

```sh
nifoy init my-app
cd my-app
nifoy dev
```

React が既定です。Solid を使う場合は最初の行を `nifoy init my-app --framework solid` に置き換えます。初回は npm がフロントエンドの依存を取得します。Vite が表示した URL を開き、**Hello from Nim!** と表示されることを確認します。

| ファイル | 役割 |
| --- | --- |
| `frontend/views/Home.nif` | 最初の画面。見出しや説明文を編集できます。 |
| `frontend/logic.nim` | 画面に渡す挨拶を返します。保存すると Nim が再コンパイルされます。 |
| `nifoy.nif` | 入口、フレームワーク、監視対象、出力先、npm 依存を指定します。 |
| `nifoy.lock.json` | npm の依存バージョンを記録します。ソースと一緒に Git に含めます。 |

開発サーバーは Ctrl+C で終了できます。既存のプロジェクトでは `nifoy init` を実行します。既存の `.gitignore` は変更しないため、生成先の `/.nifoy/` と `/dist/` は必要に応じて追加します。

## ビルドと確認

```sh
nifoy build
nifoy preview
```

新規プロジェクトでは `dist/` に配信用ファイルが生成されます。`preview` は直前のビルドを確認するコマンドです。ソースを更新したら再度ビルドしてください。出力先は `nifoy.nif` の `outDir` で変更できます。既存の同名ファイルを上書きするため、専用ディレクトリを指定します。

## Nim で書いた React コンポーネントを NIF に配置する

先ほど作った React スターターの `frontend/views/Home.nif` を次の内容に置き換え、`frontend/counter.nim` を追加します。

**[frontend/views/Home.nif](../examples/nim-component/frontend/views/Home.nif)** では、`Counter` を読み込み、見出しの下に配置します。`../counter.nim` はこの NIF ファイルから見た相対パスです。

```nif
(.nif27)
(.lang "tsx")
(tsx
  (import (nim "../counter.nim") (only Counter))
  (main
    (h1 "Nim component")
    (Counter)))
```

**[frontend/counter.nim](../examples/nim-component/frontend/counter.nim)** では、ボタンの描画、状態管理、クリック時の処理を書きます。Nim の JavaScript 連携機能で React の `useState` と `createElement` を呼び、最後の行で `Counter` を ES モジュールとして公開します。

```nim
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
```

もう一度 `nifoy build` と `nifoy preview` を実行します。付属の[完成例](../examples/nim-component/README.md)を使う場合は、Nifoy のソースを展開したディレクトリから次のコマンドを実行します。

```sh
cd examples/nim-component
nifoy build
nifoy preview
```

プレビューで **Count: 0** を押すと **Count: 1** に変わります。完成例では、プレビューを止めて `nifoy test` を実行すると、[2 回続けて押すテスト](../examples/nim-component/frontend/views/Home.test.nif)も試せます。

[もう一つのカウンター](../examples/counter/frontend/views/Counter.nif)では、描画や状態管理を NIF 内の TypeScript に書き、数値を増やす処理だけを Nim に任せています。

## Ionic React で Android・iOS 向けに準備する

Capacitor 8 を使う場合は Node.js 22 以上を用意します。次のコマンドでプロジェクトを作り、ブラウザーで **Increment** を押してカウントが増えることを確認します。

```sh
nifoy init mobile --framework ionic-react
cd mobile
nifoy dev
```

Ctrl+C で停止し、`nifoy.nif` と同じ階層にある次のファイルを編集します。

| 編集するファイル | 生成されるファイル | 用途と設定項目 |
| --- | --- | --- |
| [ionic.config.nif](../examples/ionic/ionic.config.nif) | `ionic.config.json` | プロジェクト名や連携先。[Ionic CLI 公式](https://ionicframework.com/docs/cli/configuration) |
| [capacitor.config.nif](../examples/ionic/capacitor.config.nif) | `capacitor.config.json` | アプリ ID、表示名、プラグインなど。[Capacitor 公式](https://capacitorjs.com/docs/config) |

たとえば、プラットフォームを追加する前に `capacitor.config.nif` の ID と表示名を自分のアプリ用に変更します。

```nif
(.nif27)
(.lang "json")
(oconstr
  (kv "appId" "com.example.counter")
  (kv "appName" "Counter"))
```

`nifoy ionic config` を実行すると、Nifkit が設定を JSON に変換し、Nifoy がプロジェクト直下に配置します。設定だけを確認でき、npm のインストールやビルドは発生しません。`webDir` を省略すると `nifoy.nif` の `outDir` が使われます。明示する場合は同じディレクトリを指定します。

Ionic React では `dev` と `build` でも自動生成します。変更は元の NIF に書きます。既存の JSON を維持する場合は対応する設定用 NIF を置かず、NIF へ移行する場合は元の JSON を退避してから生成します。Ionic の画面表示などの[実行時設定](https://ionicframework.com/docs/developing/config)は [frontend/ionic.nif](../examples/ionic/frontend/ionic.nif) の `setupIonicReact()` に渡します。

利用するプラットフォームを一度だけ追加し、以降は変更後に `sync` します。

```sh
nifoy cap add android
nifoy cap sync android
nifoy cap open android
```

iOS では `nifoy cap add ios --packagemanager SPM` で追加し、`sync` と `open` の対象を `ios` にします。`add`、`sync`、`copy` は設定を生成し、Web をビルドしてから Capacitor を呼び出します。ネイティブのビルドや署名には Android Studio または macOS 上の Xcode を使います。[Ionic サンプル](../examples/ionic/README.md)にも手順があります。

<details>
<summary>設定から画面までのコード例</summary>

スターターには次のファイルが含まれます。先ほどの ID と表示名の例は自分のアプリ用に置き換えます。

**`nifoy.nif`**  画面の入口と Web の出力先を指定します。

````nif
(.nif27)
(.lang "json")
(oconstr
  (kv "entry" "frontend/views/Home.nif")
  (kv "framework" "ionic-react")
  (kv "watch" (aconstr "frontend"))
  (kv "outDir" "dist"))
````

**`ionic.config.nif`**  Ionic CLI にプロジェクト名と Capacitor 連携を伝えます。

````nif
(.nif27)
(.lang "json")
(oconstr
  (kv "name" "Nifoy App")
  (kv "type" "react")
  (kv "integrations" (oconstr
    (kv "capacitor" (oconstr)))))
````

**`frontend/ionic.nif`**  Ionic React を初期化し、スタイルを読み込みます。

````nif
(.nif27)
(.lang "ts")
(ts
  (import "\40ionic/react" (only setupIonicReact))
  (import "\40ionic/react/css/core.css")
  (import "\40ionic/react/css/padding.css")
  (module
```ts
setupIonicReact()
```
  ))
````

**`frontend/logic.nim`**  カウントを増やす処理を JavaScript から呼べるようにします。

````nim
proc nextCount(current: int): int {.exportc.} =
  current + 1

{.emit: "export { nextCount };".}
````

**`frontend/views/Home.nif`**  React が状態を保持します。ボタンを押すと Nim の関数が次の値を返します。

````nif
(.nif27)
(.lang "tsx")
(tsx
  (import (nif "../ionic.nif"))
  (import "react" (only useState))
  (import "\40ionic/react" (only IonApp IonPage IonContent IonButton))
  (import (nim "../logic.nim") (only nextCount))
  (setup
```ts
  const [count, setCount] = useState(0)
  const increment = () => setCount(current => nextCount(current))
```
  )
  (IonApp
    (IonPage
      (IonContent
        (kv className "ion-padding")
        (h1 "Nifoy and Ionic")
        (p "Count: " (expr "count"))
        (IonButton (kv onClick (expr "increment")) "Increment")))))
````

</details>

## 同じ画面を Web と Ionic でビルドする

Ionic スターターに次の [web.nif](../examples/ionic/web.nif) を追加します。画面が Ionic のコンポーネントを使っているので、React 側でも `@ionic/react` を依存に含めます。

```nif
(.nif27)
(.lang "json")
(oconstr
  (kv "entry" "frontend/views/Home.nif")
  (kv "framework" "react")
  (kv "dependencies" (oconstr (kv "\40ionic/react" "^8.0.0")))
  (kv "watch" (aconstr "frontend"))
  (kv "outDir" "dist-web"))
```

```sh
nifoy build
nifoy --config web.nif build
nifoy --config web.nif preview
```

既定の Ionic 設定では `dist/`、Web 設定では `dist-web/` に出力されます。逆に、既存の React プロジェクトでは [Ionic 用の設定](../examples/ionic/nifoy.nif) を `phone.nif` として保存し、`entry` を既存の画面に合わせて `nifoy --config phone.nif build` を実行します。ネイティブ側に同期するときは [Capacitor の依存と設定](../examples/ionic/README.md) も用意し、初回は `nifoy --config phone.nif cap add android` で追加します。

次のオプションはコマンド名の前に置きます。必要なものだけを選べます。

| オプション | 省略時 | 切り替えるもの |
| --- | --- | --- |
| `--config` または `-c` | `nifoy.nif` | フレームワーク、依存、出力先など |
| `--entry` | 選択した設定の `entry` | プロジェクト内の入口画面 |
| `--ionic-config` | `ionic.config.nif` | Ionic CLI の設定 |
| `--capacitor-config` | `capacitor.config.nif` | Capacitor の設定 |

たとえば、環境ごとの設定を次のパスに用意して、追加済みの Android に同期できます。

```sh
nifoy --config phone.nif --entry frontend/views/Home.nif \
  --ionic-config configs/ionic.nif --capacitor-config configs/android.nif \
  cap sync android
```

引数のパスは実行したディレクトリが基準です。設定内のパスはプロジェクト直下が基準です。`--config` の場合は選んだファイルのディレクトリから上に `nifoy.nif` を探し、なければそのファイルのディレクトリを使います。設定ごとに `web.lock.json` などが生成されるので Git に含めます。作業領域とネイティブプロジェクトは共通のため、ビルドは順番に実行します。Vite に渡す `--config` は `nifoy build --config vite.mjs` のようにコマンド名の後に置きます。

## テストを試す

Nifoy のソースを展開したディレクトリから、付属のカウンターを使って動作を確認できます。

```sh
cd examples/counter
nifoy test
nifoy test tests/logic.spec.nif
nifoy test --watch
```

[画面操作のテスト](../examples/counter/frontend/views/Counter.test.nif) は TSX、[Nim 関数のテスト](../examples/counter/tests/logic.spec.nif) は TS として生成されます。自分のプロジェクトには `nifoy add --dev vitest` で追加できます。DOM を使う場合は `nifoy add --dev jsdom` も実行し、[設定例](../examples/counter/nifoy.nif)のように環境を指定します。

[主要コマンド一覧](../README.md#commands) · [設定と設計](design.md) · [バックエンドとの連携例](../examples/backend/README.md)
