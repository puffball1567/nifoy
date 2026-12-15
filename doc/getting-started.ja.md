# Nifoy を使い始める

Nifoy は NIF で書いた画面と Nim のロジックを Vite で動かすフロントエンド用 CLI です。React と Solid に対応しています。API サーバーや画面のルーティングはアプリ側で管理します。

## インストール

[Nim](https://nim-lang.org/install.html) 2.2 以上と Nimble、Git、npm 付きの [Node.js](https://nodejs.org/) を用意します。Node.js は 24 LTS を推奨します。アプリのビルドでも Nim を使うため、インストール後も `nim` を実行できる状態にしておきます。

Linux x86-64 では、リリースの CLI アーカイブを展開して `nifoy` を `PATH` の通った場所に置く方法もあります。Nifkit は実行ファイルに組み込まれています。アプリの開発には Nim、Node.js、npm が必要です。

[v0.1 のソース](https://github.com/puffball1567/nifoy/releases/tag/v0.1) を展開し、`nifoy.nimble` のあるディレクトリで実行します。

```sh
nimble install -y
nifoy --version
```

Nimble が Nifkit 0.5.2 以上をインストールします。`nifoy 0.1.0` と出れば準備完了です。コマンドが見つからない場合は Nimble の実行ファイルの配置先（通常は `~/.nimble/bin`）を `PATH` に追加してください。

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
