# Bilingua.nvim の開発とテスト

導入と基本操作は [README](README.md)、コマンドと設定の詳細は [Neovim ヘルプ](doc/bilingua.txt) にあります。

## 不具合の報告と質問

[GitHub Issues](https://github.com/popura/bilingua.nvim/issues/new) では、文書本文、ファイルパス、プロンプト、モデルの応答、認証情報を伏せてください。再現用の文書には架空の内容を使います。脆弱性の詳細や攻撃に使える手順は公開しないでください。

| 件名 | 書いてほしい情報 |
|---|---|
| `[Bug]` | Neovim と Codex CLI または llama.cpp のバージョン、翻訳サービス、再現手順、期待した結果、実際の結果、エラーコード |
| `[Question]` | やりたいこと、関係する設定とコマンド、`:BilinguaStatus` の該当項目 |

個人で管理しているプロジェクトのため、メンテナーが必要と判断した Issue と Pull Request を確認します。

## 変更を提案する

1. [実装仕様](bilingua-nvim-implementation-spec.md)で変更に関係する要件と受け入れ条件を、[用語集](TERMS.md)で表記を確認します。
2. 変更後の挙動を確認できるテストと実装を用意します。利用者の操作が変わる場合は README とヘルプも更新します。
3. [通常の検証](#通常の検証)を実行します。
4. [Pull Request](https://github.com/popura/bilingua.nvim/pulls) に変更理由、検証結果、互換性への影響を書きます。

## 通常の検証

Git、Neovim 0.10 以上、StyLua、Luacheck を用意します。CI では StyLua 2.5.2 を使います。通常のテストは模擬サーバーとローカルのテストデータを使うので、翻訳サービスへの接続や認証は不要です。

```sh
git clone https://github.com/popura/bilingua.nvim.git
cd bilingua.nvim
```

以降のコマンドはリポジトリのルートで実行します。

```sh
sh scripts/test.sh
stylua --check lua plugin tests scripts/benchmark.lua scripts/benchmark_runner.lua scripts/live_codex_test.lua scripts/live_llama_test.lua scripts/live_llama_session_test.lua
luacheck lua plugin tests scripts/benchmark.lua scripts/benchmark_runner.lua scripts/live_codex_test.lua scripts/live_llama_test.lua scripts/live_llama_session_test.lua
nvim --headless -u NONE -c "helptags doc" -c "qa!"
```

各テストが `ok` になり、末尾に `1..N` と表示されることを確認します。`N` はテストの総数です。ヘルプのタグを変更したら、生成された `doc/tags` も変更に含めてください。

Lua 5.1 の構文を使い、静的検査には共通の `.luacheckrc` を適用します。拡張は `api_version = 1` と各種インターフェースの必須メソッドを満たす必要があります。詳細は `:help bilingua-registry` を参照してください。

[CI](.github/workflows/ci.yml) は Ubuntu で書式と静的検査を確認し、Neovim 0.10.4 と stable でテストします。nightly の失敗は許容します。実際の翻訳サービスを使うテストは CI に含めません。

## 変更に応じた検証

### Codex のプロトコル

Codex CLI 0.146.0 以上が必要です。インストールした CLI からスキーマを生成し、Bilingua.nvim が使うメソッド、フィールド、値があるか確認します。CI では週次または手動で最新版の CLI に対して実行します。

```sh
sh scripts/check-codex-schema.sh
```

### 文書解析のベンチマーク

プレーンテキストと Markdown の解析、文書単位の追跡にかかる時間を測ります。出力には Neovim のバージョン、文書単位の数、バイト数、反復数、所要時間の最小値・中央値・最大値が含まれます。機種に依存するため合否の閾値は設けていません。

```sh
sh scripts/benchmark.sh
```

| 環境変数 | 内容 | 既定値 | 範囲 |
|---|---|---:|---:|
| `BILINGUA_BENCHMARK_UNITS` | 文書単位の数 | 2,000 | 1–2,000 |
| `BILINGUA_BENCHMARK_ITERATIONS` | 反復数 | 3 | 1–100 |
| `BILINGUA_BENCHMARK_PAYLOAD_BYTES` | 単位ごとのデータ量（バイト） | 1,000 | 1–1,000 |

### 実際の翻訳サービスを使うテスト

以下のテストは明示的に有効にした場合だけ実行します。別の Neovim を使う場合は `BILINGUA_NVIM` に実行ファイルの絶対パスを指定します。

**Codex** では、認証済みのアカウントから固定のテストデータを送信します。外部サービスへの送信と利用料金を確認してから実行してください。既定のモデルと推論の強度、構造化出力、終了処理を確認し、成功すると `LIVE_CODEX_TEST passed` と表示します。

```sh
BILINGUA_RUN_LIVE_CODEX=1 sh scripts/test-live-codex.sh
```

**llama-server** では、[サーバーを起動](README.md#ローカルの-llama-server-を使う場合)してから必要なテストを選びます。接続先は `BILINGUA_LLAMA_SERVER_URL`（既定 `http://127.0.0.1:8080`）、モデルは `BILINGUA_LLAMA_SERVER_MODEL`（既定 `auto`）で指定します。

```sh
BILINGUA_RUN_LIVE_LLAMA=1 sh scripts/test-live-llama.sh
BILINGUA_RUN_LIVE_LLAMA=1 sh scripts/test-live-llama-session.sh
```

最初のテストは初期翻訳、差分同期、保護した文字列の復元、終了後のサーバーの応答を確認します。二つ目は Neovim のコマンドから双方向同期、状態表示、処理中の強制停止までを確認します。成功時の表示はそれぞれ `LIVE_LLAMA_TEST passed` と `LIVE_LLAMA_SESSION_TEST passed` です。
