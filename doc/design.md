# Nifoy の設計と実装の分担

## 目的

Nifoy は NIF と Nim を使うフロントエンド開発ツール。画面とプロジェクト設定を NIF で書き、ブラウザーで動かす Nim コードを JavaScript にコンパイルして ES モジュールとして取り込む。画面には React、Ionic React、Solid のコンポーネントを使える。状態管理やイベント処理はテンプレート内に TypeScript で書ける。[Nim で実装した React コンポーネント](../examples/nim-component/frontend/counter.nim)を [NIF の画面](../examples/nim-component/frontend/views/Home.nif)から読み込むこともできる。この例では Nim の JavaScript 連携機能を使って React を呼び出す。

Nifoy は Nifkit を呼び出し、返された生成計画に従って Nim をコンパイルし、TS・TSX・JavaScript を配置する。NIF の構文や各ノードの意味、TS・TSX への変換規則は Nifkit が定義する。Nifkit は単独でも使える。

フロントエンドの npm 依存とビルド設定は `nifoy.nif` に記述する。Nim パッケージの依存は Nimble と `.nimble` ファイルで管理する。現在の Nifoy は `nim js` を直接呼び出すため、利用する Nim パッケージはそのコンパイラーから参照できるようにしておく。

## 責務と受け渡し

| 担当 | 責務 |
| --- | --- |
| Nifkit の NIF／BIF コーデック | 標準 NIF と BIF の読み書き、共通ツリーの提供 |
| Nifkit の TS・TSX 変換 | TS・TSX モジュールの検証と生成、参照元と参照先の出力先を使った import パス解決 |
| Nifkit の XML・JSON 変換 | 各形式に対応する NIF ツリーの変換。Nifoy の設定では JSON 変換を利用する |
| Nifoy の CLI | フロントエンド設定の読み込み、npm の呼び出し、Nim の JS ビルド、生成物の配置、開発サーバーの起動とフロントエンドの変更監視 |
| Nifoy のフレームワークアダプター | 既定の依存、テンプレートの変換方法、起動用ファイルと設定、開発・本番ビルドのコマンドを決める |
| npm・Vite | npm 依存の解決とインストール、JS モジュールの解決、JSX の変換、本番バンドル、開発時の配信と更新 |

### フレームワークの切り替え

Nifoy 本体は Nim で実装する。アプリごとに `nifoy.nif` の `framework` でフレームワークを一つ選ぶ。省略時は `react` を使い、未対応の値はエラーにする。[選択処理](../src/nifoy/frameworks.nim)を一か所にまとめ、`add`・`build`・`dev` は同じ選択結果を使う。

[アダプター](../src/nifoy/adapter.nim)は、既定の依存と開発・本番用コマンドを提供する。`build` と `dev` では、プロジェクトルートと設定を受け取り、生成するソース、設定・起動用ファイル、Nim ソースと JS 出力先の組を `BuildPlan` にまとめて返す。`add` はテンプレートの変換を必要としない。

React、Ionic React、Solid は [TSX と Vite を使う実装](../src/nifoy/vite_tsx.nim)を共有する。ここで単一の `entry` を読み、編集用構文を正規化するローダーを渡して `planTsxProject(projectRoot, entry, loader)` を呼ぶ。Nifkit は型付き import をたどり、入口の出力先、出力パスごとの TS・TSX、Nim のビルド入力をメモリ上で返す。既にモジュール指定子が確定しているツリーには `renderTsModule` と `renderTsxModule` も使える。

画面のルーティングはアプリが選ぶフレームワークやライブラリに任せる。将来 SvelteKit などを追加する場合、アダプターはそのフレームワークの規約に沿ってファイルを配置し、ビルドを起動する。共通の `BuildPlan` は TSX、Vite、入口の数を規定しない。SvelteKit は現時点では未対応。

切り替えると既定の依存と生成ファイルが変わる。`nifoy.nif` に明示した依存は維持する。たとえばカウンターの `useState` は React 固有なので、別のフレームワークに移すときはテンプレート側も書き換える。Nim の `nextCount` はそのまま利用できる。

### 変換の入口と標準 NIF

Nifkit 0.5.2 以降では、トップレベルの `(ts …)` が TypeScript、`(tsx …)` が TSX の入口になる。独立したヘッダー `(.lang "ts")` と `(.lang "tsx")` は省略できる。指定した場合は本文のノード名と一致させる。出力先を明示する場合も、`ts` には `.ts`、`tsx` には `.tsx` を使う。

`ts`、`tsx`、`import`、`output`、`setup`、`expr`、`module` は標準 NIF の複合ノードで表せる。各ノードの意味と組み合わせは Nifkit が定義する。Nifoy は編集時に使える行単位のバッククォートフェンス `ts`、`tsx`、`js`、`jsx` を文字列ノードに変換してから NIF として読み込む。たとえば `nifoy normalize frontend/views/Counter.nif` で、`niftools` に渡せる標準 NIF が得られる。交換後のツリーから TS・TSX を生成するときも、型付き import があれば参照先のソースとプロジェクト内での位置が必要になる。

Nifkit のコーデックの対象は NIF 2027 と BIF v5。Nimony の `niftools` との往復テストでは、末尾ドットを持つグローバルシンボルのモジュール接尾辞と、`field\2Ename` のような識別子のエスケープを確認している。正規化済みの TSX テンプレートも往復テストの対象。上流 NIF の任意の行ベース構文と、Nifoy が編集用に受け付けるコードフェンスは別の仕様として扱う。

## テンプレート

[カウンターの実例](../examples/counter/frontend/views/Counter.nif)を簡略化すると、次のようになる。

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

- `setup` はコンポーネント関数の中で JSX を返す前に出力される。ローカル変数、フック、イベントハンドラーをここに書ける。
- `expr` は JSX の子や属性の式になる。`(kv onClick (expr "increment"))` は `onClick={increment}` になる。
- `(only A B as C)` は `import { A, B as C } from "…"` になる。デフォルト import は `(default Component)` を使う。Nim 由来のモジュールにも同じ import 構文を使える。
- Nim 側は `exportc` で生成名を固定し、`emit` で ES モジュールの `export` を記述する。[サンプルの Nim コード](../examples/counter/frontend/logic.nim)を参照。生成先には `.js` と `.mjs` のどちらも指定できる。Nifoy の生成プロジェクトでは `package.json` の `type` が `module` になる。

### ソースの位置と生成先

- `(nif "…")` と `(nim "…")` の入力パスは、宣言を書いた NIF ファイルのディレクトリから解決する。
- NIF の出力先は、参照先テンプレート自身の `(output "…")` で指定する。Nim の出力先は `(nim "…" (output "…"))` で指定する。同じ Nim ソースに異なる明示出力先が指定された場合はエラーになる。
- 出力先の指定は生成 Web プロジェクトのルートが基準になる。省略時は `src/` の下にプロジェクトルートからのソース相対パスを置き、拡張子を `.ts`、`.tsx` または `.js` に変える。生成先の衝突やプロジェクト外への参照は計画時に検出される。
- TS・TSX の相対 import は、取り込む側の**出力ディレクトリ**から参照先の**出力ファイル**までのパスになる。たとえば参照先が `src/ui/Instructions.tsx` なら、上の例は `../ui/Instructions.tsx` を取り込む。参照先の出力を移すと import も更新される。文字列で指定した `"react"` などはそのまま出力し、Vite が解決する。

### 手書きのコードとアセット

[カラーパレット](../examples/assets/frontend/Home.nif)では、NIF の `setup` に TypeScript で React の状態とイベント処理を書き、`expr` で手書きの TSX コンポーネントにハンドラーを渡す。色の変換は [Nim](../examples/assets/frontend/color.nim)、クリップボード操作は [JavaScript](../examples/assets/frontend/copy.js) が担当する。Nifoy は `setup` と `expr` のコードをそのまま Nifkit に渡す。

`frontend/Home.nif` に `(import "./style.css")` と書くと、Nifoy は `frontend/style.css` を `.nifoy/web/src/frontend/style.css` に配置する。テンプレートが `(output "src/views/Home.tsx")` を指定した場合、アダプターは配置対象のファイルを確認し、Nifkit に渡す文字列 import を `../frontend/style.css` に調整する。手書きのファイル同士の相対パスは維持する。CSS 内の画像やフォントの参照は Vite が解決する。

- `assetDirs` の既定値は入口を含む最上位ディレクトリ。入口がプロジェクト直下ならプロジェクト全体を対象とする。対象を限定するには `(kv "assetDirs" (aconstr "frontend" "shared/ui"))` と書く。`(aconstr)` で自動配置を無効にできる。
- [配置処理](../src/nifoy/assets.nim)は JS、TS、JSX、TSX、CSS、画像、フォントなどを対象とし、隠しファイル、シンボリックリンク、依存・キャッシュ・出力ディレクトリを除く。生成する TS・TSX・JS と衝突した場合は配置前にエラーにする。
- `dev` は配置したファイルの内容が変わると、そのファイルだけを更新する。追加・削除・改名時は生成計画を作り直し、前回の配置記録にある不要なコピーを取り除く。Nim 由来の JS と手書きの JS は別々に記録する。
- 固定名で配信するファイルはプロジェクト直下の `public/` に置く。Vite がそのまま配信・コピーする。`outDir` が `public/ui` などで `public/` と重なる場合、自動設定を無効にする。`vite.publicDir` の明示指定を優先する。

## プロジェクト設定と開発の流れ

`nifoy init [DIRECTORY]` でプロジェクトを作る。ディレクトリの省略時は現在地を使う。既定は React で、`--framework solid` と `--framework ionic-react` でも初期化できる。アダプターが設定とサンプルを用意し、Nifoy が全ファイルの衝突を確認してから書き込む。既存の `.gitignore` は維持する。

`nifoy.nif` は NIF の JSON 方言で書く。`(oconstr (kv key value) …)` がオブジェクト、`(aconstr …)` が配列になる。Nifkit の JSON エクスポーターを通じて設定を読み、Nifoy が `package.json`、`tsconfig.json`、`vite.config.mjs` を組み立てる。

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

本番成果物の `outDir` は `nifoy.nif` のあるディレクトリからの相対パスで、`.nifoy` を除くプロジェクト配下を指定する。新規プロジェクトでは `dist` を指定する。省略時は従来の `vite.build.outDir` が有効になり、両方を省略すると `.nifoy/web/dist/` に出力する。テンプレートの `output` や Nim の JS 出力先は引き続き `.nifoy/web/` が基準になる。

1. `nifoy add PACKAGE[@VERSION]` は npm で依存をインストールし、`nifoy.nif` と `nifoy.lock.json` を更新する。テンプレートにそのパッケージの import を書けるようになる。
2. `nifoy build` は TS・TSX の計画を取得し、参照した Nim を `nim js` でビルドする。必要な npm 依存をそろえてから、TS・TSX・JS・設定・起動用ファイルを `.nifoy/web/` に配置して Vite で本番ビルドする。
3. `nifoy dev` はソースを監視する。React の画面を編集すると、Vite が Fast Refresh でコンポーネントを更新する。Nim の生成 JS が変わると、ブラウザーを再読み込みする。NIF の解析や Nim のコンパイルに失敗した場合は、直前に生成できたファイルを残して診断を出す。

依存宣言と一致する `nifoy.lock.json` がある場合、作業領域を新規作成するときはその内容を `package-lock.json` に配置し、`npm ci` で復元する。開発者が管理するファイルは `nifoy.nif` と `nifoy.lock.json`。変更をリポジトリで共有するときはこの2ファイルを含める。

### Vite の操作

React、Ionic React、Solid のアダプターは `.nifoy/web/` でプロジェクトにインストールした Vite を起動する。`dev`、`build`、`preview` のオプションはそのまま Vite に渡す。コマンドラインの相対パスはこのディレクトリが基準になる。

| 操作 | Nifoy の処理 |
| --- | --- |
| `nifoy dev --port 3010` | フロントエンドを生成し、Vite とソース監視を起動する |
| `nifoy build --sourcemap` | フロントエンドを生成し、指定したオプションで本番ビルドする |
| `nifoy build --watch` | NIF・Nim・アセットを監視し、Vite が変更を再バンドルする |
| `nifoy preview --port 4173` | 設定を反映し、ビルド済みの成果物をローカルで配信する。ソースの再生成は行わない |
| `nifoy vite --version`、`nifoy vite build --help` | Vite が未導入なら依存をそろえ、NIF と Nim のビルドを省略する |

`nifoy vite` からも Vite のコマンドを直接呼べる。`nifoy vite build` と `nifoy vite preview` では、それぞれ `nifoy build`、`nifoy preview` と同じ準備を行う。

### Ionic React と Capacitor

[Ionic サンプル](../examples/ionic/README.md)は React のマウント処理を再利用し、Ionic の依存とモバイル用 viewport を追加する。画面と実行時の初期化は NIF の TSX と TS で記述し、計算は Nim に任せる。

`nifoy ionic config` は Nifkit の JSON 変換を使って、プロジェクト直下の `ionic.config.nif` と `capacitor.config.nif` を同名の JSON に変換する。両方を先に検査し、生成後に編集された JSON を保護する。Ionic React の `dev` と `build` はこの処理を自動で行う。`watch` が `frontend/` だけでも、両設定ファイルは監視される。

`nifoy cap` はプロジェクト直下の npm 依存から Capacitor CLI を起動する。`add`、`copy`、`sync` は `outDir` と `webDir` の一致を確認してから Web をビルドする。`open` は IDE を起動する。ネイティブのコンパイルと署名は各プラットフォームのツールが担当する。

### フロントエンドテスト

Vitest のテスト本文は `module` に書く。JSX を含む [Counter.test.nif](../examples/counter/frontend/views/Counter.test.nif) は `(tsx …)` で記述し、`Counter.test.tsx` を生成する。Nim 関数を検証する [logic.spec.nif](../examples/counter/tests/logic.spec.nif) と共通の [setup.nif](../examples/counter/tests/setup.nif) は `(ts …)` で記述し、それぞれ `logic.spec.ts` と `setup.ts` を生成する。テストランナーはプロジェクト設定で選ぶ。現時点では Vitest に対応している。

- `nifoy add --dev vitest` で開発依存を追加する。DOM が必要な場合は `jsdom` も追加し、`test.environment` に指定する。[カウンターの設定例](../examples/counter/nifoy.nif)では `test.setupFiles` に共通の準備処理を記述した NIF を指定している。
- `nifoy test` は通常、アプリの入口がある最上位ディレクトリと `tests/` を探索する。入口が直下ならプロジェクト全体を対象にする。バックエンドと同居する場合などは `test.dirs` で対象を限定できる。
- Nifoy は対象のテストと準備用 NIF を import する入口をメモリ上に作り、Nifkit にまとめて渡す。各テストから参照する画面や Nim モジュールは同じ計画に含まれる。これにより、同じ Nim ファイルのコンパイルを一度にまとめ、異なるファイルの出力先が重なった場合は配置前に検出できる。
- テスト用の配置先は `.nifoy/web/.tests/`。アプリと npm の依存を共有し、生成物の一覧と Nim のキャッシュは分ける。通常の `dev` と `build` ではテスト用の入口を作らない。
- `nifoy test tests/logic.spec.nif` のように元の NIF パスでテストを指定できる。Nifoy は `output` で変更した出力先も反映して Vitest に渡す。監視中に選択したテストの出力先が変わると、新しいパスで Vitest を再起動する。
- `nifoy test` は一度実行して終了する。`nifoy test --watch` では Nifoy が NIF と Nim の変更を検出し、Vitest が更新されたファイルに応じて再実行する。テストの選別、アサーション、カバレッジの集計は Vitest が担当する。

### ライセンス表記

`nifoy licenses` は CLI に収録した[サードパーティのライセンス](../THIRD_PARTY_NOTICES.md)を表示する。`nifoy licenses --npm` は現在インストールされている npm パッケージを開発用の依存も含めて調べる。Capacitor プロジェクトではルートの依存も調べる。外部コマンドとして呼び出すツールは CLI の同梱物に含めない。ネイティブアプリに組み込むライブラリは別途確認する。

生成した Vite 設定では、ビルド時にバンドルのモジュール情報から npm パッケージを特定し、出力先に `THIRD_PARTY_LICENSES.txt` を作る。Nim から生成した JS が含まれる場合は、文字列変換などの共通処理に対応する Nim の著作権表示と MIT ライセンス本文もこのファイルに収録する。アプリ画面に表示を追加する処理はない。

外部の Nim パッケージ、手動で配置したフォントや画像などの追加表記は、プロジェクト直下の `THIRD_PARTY_NOTICES.txt` に記載する。ビルド時にその内容を一覧へ追記する。配布前に検出漏れやライセンス本文の不足がないか確認する。

## バックエンドとの連携

### React と Laravel を HTTP API でつなぐ例

たとえば React Router が `/ui/users` に対応する画面を表示し、その画面が `GET /api/users` を呼び出す。Laravel はリクエストを受け取り、アクセス権を確認してデータベースから取得したユーザー一覧を JSON で返す。

| 担当 | 管理する範囲 |
| --- | --- |
| フロントエンドアプリ | 画面のルーティング、状態管理、API 呼び出し、レスポンスの表示 |
| Nifoy | フロントエンドのビルドと変更監視、開発時の API 転送設定、公開 URL と成果物の出力先の設定 |
| バックエンドアプリ | API のルーティング、認証・認可、業務ロジック、データベース、サーバーの依存管理・ビルド・起動・変更監視 |

開発時は API サーバーを別に起動し、Vite が `/api` へのリクエストを転送する。本番で `/ui/users` を直接開く場合、配信サーバーが画面用の URL に対して `/ui/index.html` を返すように設定する。API と静的ファイルはそれぞれの経路で処理する。

リポジトリは分けても、モノレポにまとめてもよい。フロントエンドは単独でデプロイできる。同じプロジェクトで配信する場合は、バックエンドが公開するディレクトリを `outDir` に指定できる。

### Nim 製バックエンドとの連携

Jazzy Framework や Prologue を使う場合も同じ分担になる。ブラウザーとサーバーの両方で動く型定義や処理は、共通の Nim モジュールやパッケージとして共有できる。Nifoy がコンパイルするのは画面から参照する JavaScript 向けのコードだけで、サーバーのビルドと運用はバックエンド側で行う。

[連携サンプル](../examples/backend/README.md)では同じ画面から Jazzy Framework または Prologue の API を呼び出せる。`backend` はフロントエンドから見た接続と配信の設定で、各アダプターが[共通設定](../src/nifoy/settings.nim)を開発サーバーとビルドツールの設定に変換する。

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

- `backend.proxy` は開発時の URL 接頭辞と転送先を対応付ける。例では `/api/greeting` を同じパスで転送する。本番の API ルーティングはバックエンド側で設定する。
- `backend.base` は静的ファイルの公開 URL のパス。`backend.manifest` を有効にすると、バックエンドのテンプレートは `public/ui/manifest.json` の `index.html` からハッシュ付きファイル名を取得できる。
- 共通設定を優先し、競合しない `vite` の設定を残す。`outDir` 指定時は出力先を既定で空にしない。同名のファイルは置き換わるため、生成物専用のディレクトリを使う。
- `watch` はフロントエンドが監視するディレクトリの配列。共用の Nim コードがあれば `(aconstr "frontend" "shared")` のように追加する。`nifoy.nif` とルートの `nim.cfg`、`config.nims` も監視する。省略時は従来どおりプロジェクト全体を対象とする。

## 実装を分ける単位

| 作業単位 | 変更箇所 | 受け入れ条件 |
| --- | --- | --- |
| Nifkit の変換・相互運用 | Nifkit の `src/nifkit/tsx_project.nim`、`markup.nim`、`json_export.nim` と各テスト | 展開された TS・TSX、Nim のビルド入力、JSON が期待どおりになる。標準 NIF／BIF の交換後も同じツリーに基づいて変換できる |
| Nifoy のプロジェクト管理 | [CLI](../src/nifoy.nim) と [編集用構文](../src/nifoy/sources.nim) | `add`・`build`・`dev` が Nifkit の計画に従って動く。依存の復元、生成先変更、失敗後の再ビルドを CLI から確認できる |
| アプリと結合検証 | [サンプル](../examples/counter)と各フレームワークでの動作確認 | npm パッケージ、別 NIF のコンポーネント、Nim 由来の ES モジュールを画面で併用できる。フレームワークごとに本番ビルドと開発時の更新を確認する |

作業をまたぐ変更は、先に NIF の入力例と期待する TSX・出力パス・診断を共有すると並行して進めやすい。`planTsxProject` の戻り値を合意しておけば、Nifkit 側はファイル解決と出力テスト、Nifoy 側はコンパイルと配置のテストを個別に進められる。

## 検証済みの範囲と未決事項

- Nifkit の `nimble verify` と Nimony `niftools` との往復テストが通過した。Nifoy の編集用構文も、標準 NIF への変換をテストしている。
- React、Ionic React、Solid の本番ビルドを確認した。React はブラウザーでも、Nifkit が解決した別 NIF の import、Nim 関数の呼び出し、状態を保持したテンプレート更新、出力先変更、無効な編集からの復旧、Nim 変更後のページ更新を確認した。
- `nifoy add` で依存宣言とロックファイルが更新され、ロックに基づく新規作業領域での `npm ci` と本番ビルドも確認した。
- Solid の開発時の更新は実ブラウザーでの確認が残っている。
