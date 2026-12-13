# Bilingua.nvim

Neovim で原文と訳文を並べて編集できるプラグインです。どちらを編集しても、もう一方の対応する箇所に変更が反映されます。

テキストや Markdown のファイルで `:BilinguaStart` を実行すると、隣に日本語訳が開きます。たとえば英語の会議案内を日本語で読み、訳文の開始時刻を「10時」から「11時」に直すと、英文の時刻も変わります。

[![CI](https://github.com/popura/bilingua.nvim/actions/workflows/ci.yml/badge.svg)](https://github.com/popura/bilingua.nvim/actions/workflows/ci.yml)
![Neovim 0.10 以上](https://img.shields.io/badge/Neovim-0.10%2B-57A143?logo=neovim&logoColor=white)
[![Apache License 2.0](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE)

[インストール](#インストール) · [翻訳サービスを選ぶ](#翻訳サービスを選ぶ) · [最初の同期](#最初の同期) · [操作一覧](#操作一覧) · [設定](#設定) · [困ったとき](#困ったとき)

> [!IMPORTANT]
> **訳文を編集すると、原文のバッファも書き換わります。** 原文は自動保存されません。変更を残すには原文を確認し、`:write` で保存します。訳文は一時バッファで、翻訳を終了すると消えます。
>
> 既定の Codex では、文書の内容が外部サービスに送信され、料金が発生する場合があります。手元の文書を使う前に、[送信される内容](#文書の送信と保存)を確認してください。

<details>
<summary>原文と訳文を並べて編集する様子を見る（GIF）</summary>

![Bilingua.nvim で原文と訳文の対応箇所を同期する操作](assets/demo.gif)

</details>

## インストール

Neovim 0.10 以上が必要です。以下のどちらかの方法で導入します。外部の Lua ライブラリは不要です。

**Neovim の標準パッケージを使う場合**は、シェルで次を実行します。Linux・macOS で標準のデータディレクトリを使う例です。

```sh
git clone https://github.com/popura/bilingua.nvim.git \
  "${XDG_DATA_HOME:-$HOME/.local/share}/nvim/site/pack/plugins/start/bilingua.nvim"
```

<details>
<summary>Dein.vim を使う場合</summary>

`init.vim` の `dein#begin()` と `dein#end()` の間に次の行を追加します。

```vim
call dein#add('popura/bilingua.nvim')
```

設定を読み直し、Neovim で `:call dein#install()` を実行します。Dein.vim 自体の導入方法は[公式リポジトリ](https://github.com/Shougo/dein.vim)を参照してください。

</details>

Neovim を起動し直し、`:help bilingua` でヘルプが開くことを確認します。

## 翻訳サービスを選ぶ

既定では **Codex** を使います。ローカルで翻訳するには [llama-server の設定](#ローカルの-llama-server-を使う場合)に進んでください。その場合、Codex の導入や認証は不要です。

Codex を使うには、[Codex CLI](https://github.com/openai/codex#installing-and-running-codex-cli) 0.146.0 以上と、テキスト入力に対応したモデルが必要です。シェルでバージョンと認証状態を確認します。

```sh
codex --version
codex login status
```

未認証なら `codex login` を実行します。既定のモデルは `gpt-5.6-luna`、推論の強度は `low` です。このモデルを使える場合、プラグインの設定は不要です。別のモデルを指定するには `:help bilingua-codex` を参照してください。

## 最初の同期

1. **サンプルを開きます。** シェルで一時ディレクトリに英語のファイルを作成し、Neovim で開きます。

   ```sh
   demo_dir=$(mktemp -d) &&
   printf '%s\n' 'The meeting starts at 10:00.' > "$demo_dir/meeting.txt" &&
   nvim "$demo_dir/meeting.txt"
   ```

2. **原文から訳文を作ります。** Neovim で次を実行します。`en` は原文の言語です。言語を自動検出するには引数を省略します。

   ```vim
   :BilinguaStart en
   ```

   右側に訳文が開きます。翻訳中は `Translating 0/1…` のように進捗が表示されます。訳文に `✓` が付いたら編集できます。

3. **訳文から原文へ変更を反映します。** 右側の訳文を「会議は11時に始まります。」に書き換え、`Esc` で挿入モードを抜けます。再び `✓` が付いたら、左側の英文でも開始時刻が 11 時になったことを確認します。訳し方はモデルによって異なります。

4. **翻訳を終了して原文を保存します。** `:BilinguaStop` を実行すると訳文が閉じます。原文の変更を確認してから、`:write` でファイルに保存します。

次からは編集したいファイルを開き、手順 2 から始められます。無名バッファには先にファイル名を付けてください。コードや表を含む文書では、開始前に [Markdown の扱い](#markdown-の扱い)を確認してください。

## 操作一覧

翻訳の開始から終了までが一つのセッションです。段落や見出しなど、両側で対応する箇所ごとに同期します。移動や個別の同期では本文にカーソルを置いてください。

| やりたいこと | コマンド | 既定のキー |
|---|---|---|
| 翻訳を始める | `:BilinguaStart` または `:BilinguaStart en` | `<leader>bs` |
| 原文と訳文の対応箇所を行き来する | `:BilinguaToggle` | `<leader>bb` |
| 次／前の対応箇所へ移動する | `:BilinguaNext` / `:BilinguaPrev` | `]b` / `[b` |
| カーソル位置を今すぐ同期する | `:BilinguaSync` | `<leader>by` |
| 競合を残してほかの変更をまとめて同期する | `:BilinguaSyncAll` | `<leader>ba` |
| 競合した箇所で原文を採用し、訳文を更新する | `:BilinguaUseSource` | `<leader>bo` |
| 競合した箇所で訳文を採用し、原文を更新する | `:BilinguaUseJapanese` | `<leader>bj` |
| 状態と翻訳に使っているモデルを確認する | `:BilinguaStatus` | — |
| 開始処理またはカーソル位置の同期を再試行する | `:BilinguaRetry` | — |
| 編集内容を保って翻訳サービスに再接続する | `:BilinguaRestartBackend` | — |
| 翻訳を終了して原文を残す | `:BilinguaStop` | `<leader>bq` |
| 翻訳を終了して原文も閉じる | `:BilinguaQuit` | `<leader>bQ` |

キーはノーマルモードで使います。`<leader>` は Neovim の設定に従います。未設定なら `\` です。開始以外のキーは初期翻訳が完了してから、原文と訳文のバッファ内で使えます。

### 記号の読み方と競合の解決

| 表示 | 意味と操作 |
|---|---|
| `✓` | 同期済みです。ファイルへの保存は別途必要です。 |
| `S` / `J` | 原文／訳文に未同期の変更があります。 |
| `…` | 同期中です。反対側の同じ箇所を編集する前に完了を待ちます。 |
| `!` | 競合しています。両側を見比べて、どちらの内容を残すか決めます。 |
| `×` | 変更を適用できませんでした。エラーの原因を確認し、`:BilinguaRetry` で再試行します。 |

同じ箇所を同期前に両側で編集した場合などに `!` が付きます。**選んだ側の内容で反対側が更新されます。**

1. 両側の変更を残す場合は、先に必要な文を一方にまとめます。編集後は自動同期を待つか、`:BilinguaSyncAll` で変更を読み直します。競合していない箇所はこのとき同期されます。
2. 競合した箇所にカーソルを置きます。原文を採用するなら `:BilinguaUseSource`、訳文を採用するなら `:BilinguaUseJapanese` を実行します。訳文が日本語以外でもコマンドは同じです。
3. `✓` が付いたら、反対側の内容を確認します。

### 終了するときの注意

`:BilinguaStop` は既定で、未同期の訳文を原文へ反映してから訳文を閉じます。原文だけを編集した箇所は、変更を原文に残して翻訳を中断します。競合や同期エラーがあると訳文は閉じません。原因を解消して再度実行してください。

原文も閉じる場合は `:BilinguaQuit` を使います。原文に未保存の変更があれば、保存するかどうかを確認できます。

**末尾に `!` が付くコマンドは未同期の訳文を破棄します。**

- `:BilinguaStop!` は強制終了し、反映済みの変更を含めて原文を残します。初期翻訳中も使えます。
- `:BilinguaStart!` は強制終了後に同じ原文から翻訳をやり直します。
- `:BilinguaQuit!` は**原文の未保存の変更も破棄**して閉じます。

## 設定

`init.lua` の `require("bilingua").setup({...})` に変更したい項目だけを書きます。`setup()` を複数回呼ぶと、最後の呼び出しで省略した項目は既定値に戻ります。**翻訳サービスの指定も含めて、一つの `setup()` にまとめてください。**

`init.vim` を使っている場合は、プラグインの読み込み設定の後に `lua << EOF` と `EOF` をそれぞれ独立した行に書き、間に Lua の設定例を貼り付けます。

たとえば、訳文を下に表示し、自分で同期のタイミングを選ぶには次のように設定します。

```lua
require("bilingua").setup({
  layout = { direction = "horizontal", target_position = "below" },
  sync = { automatic = false },
})
```

この場合、編集後は `:BilinguaSync` または `:BilinguaSyncAll` で同期します。初期翻訳と、通常終了時に訳文を原文へ反映する処理は引き続き行われます。

| やりたいこと | `setup({ ... })` に書く例 | 既定値 |
|---|---|---|
| 原文の言語を英語に固定する | `source_language = "en"` | `"auto"` |
| 訳文の言語をフランス語にする | `target_language = "fr"` | `"ja"` |
| 自動同期までの待ち時間を 1 秒にする | `sync = { debounce_ms = 1000 }` | `700` ミリ秒 |
| 挿入モードを抜けたときの即時同期を切る | `sync = { on_insert_leave = false }` | `true` |
| 反対側のカーソルの追従を切る | `layout = { follow_cursor = false }` | `true` |
| 既定のキー割り当てをすべて無効にする | `mappings = { enabled = false }` | `true` |

同じ項目の設定は `sync = { debounce_ms = 1000, on_insert_leave = false }` のようにまとめます。設定の説明は `:help bilingua-configuration`、すべての既定値は `:help bilingua-defaults` で確認できます。

### ローカルの llama-server を使う場合

llama.cpp の [llama-server](https://github.com/ggml-org/llama.cpp/tree/master/tools/server)、`curl`、チャットテンプレートに対応した指示応答用モデルを用意します。`/path/to/model.gguf` をモデルのパスに置き換え、別のターミナルでサーバーを起動しておきます。

```sh
llama-server -m /path/to/model.gguf --host 127.0.0.1 --port 8080 --alias local-translator
```

`init.lua` で翻訳サービスを指定し、Neovim を起動し直します。ほかの設定がある場合は、既存の `setup()` に `translation` の行を追加します。`init.vim` での書き方は[設定](#設定)を参照してください。

```lua
require("bilingua").setup({
  translation = { backend = "llama_server" },
})
```

既定の接続先は `http://127.0.0.1:8080` です。`/v1/models` が返すモデル ID が一つなら自動で選びます。複数ある場合の指定方法は `:help bilingua-llama-server` を参照してください。サーバーの起動・停止は利用者が行います。

設定が済んだら[最初の同期](#最初の同期)を試します。`:BilinguaStatus` の `Backend` と `Model` で、使用中のサービスとモデルを確認できます。

## 困ったとき

| 症状 | 確認すること |
|---|---|
| `:BilinguaStart` が見つからない | Neovim を再起動して `:echo exists(':BilinguaStart')` を実行します。`2` なら登録済みです。`0` なら[インストール先やプラグインの読み込み設定](#インストール)を確認します。 |
| 翻訳を開始できない | 編集可能な通常のファイルで実行します。Codex では `codex login status`、llama-server ではサーバーの起動とモデル ID を確認し、原文で `:BilinguaRetry` を実行します。 |
| `E_DOCUMENT_TOO_LARGE` が出る | 長い段落を空行で分けるか、ファイルを小さくします。文書全体や段落の上限は `:help bilingua-config-limits` で確認できます。 |
| 自動で同期されない | `:BilinguaStatus` の `Auto sync` を見ます。`disabled` は手動設定です。`paused` ならエラーの原因を解消し、`:BilinguaRestartBackend` を実行します。 |
| 訳文のウィンドウだけを閉じてしまった | 原文で `:BilinguaToggle` を実行すると再表示できます。バッファ自体を削除すると未同期の変更が失われます。 |
| `:BilinguaStop` が完了しない | `!` や `×` を解消します。同期がタイムアウトした場合は訳文を確認して再度停止します。翻訳サービスの再起動中は完了を待ちます。 |

## Markdown の扱い

Markdown では見出し、段落、リスト項目、引用文を翻訳します。コードブロック、表、数式ブロックなどはそのまま複製します。インラインコードや URL は翻訳中に保護します。

Markdown 用の Tree-sitter パーサーや同梱クエリを利用できない場合、既定では警告を表示し、プレーンテキストとして扱います。**この場合、コードブロックや表も翻訳対象になり得ます。**

プレーンテキストへの切り替えを防ぐには、翻訳を始める前に `setup()` に `documents = { fallback_to_plaintext = false }` を加えます。開始後は `:BilinguaStatus` の `Document adapter` で処理方法を確認できます。詳しくは `:help bilingua-markdown` を参照してください。

## 文書の送信と保存

初期翻訳では文書の翻訳対象部分を、同期時には変更箇所の編集前後の内容と周辺の対訳を翻訳サービスに渡します。機密情報の自動検出や匿名化は行いません。

Codex の隔離設定はローカルでの操作を制限します。モデルへの送信には適用されません。標準の llama-server 接続では、同じマシンで動くサーバーに HTTP で文書の内容を渡します。

Bilingua.nvim は訳文や翻訳履歴をファイルに保存しません。ローカルの llama-server を含め、各サービスが保持するログやキャッシュはそのサービスの設定に従います。詳しくは `:help bilingua-security` を参照してください。

## 詳細と問い合わせ

- [Neovim ヘルプ](doc/bilingua.txt) — `:help bilingua` で開き、リンク上で `Ctrl-]` を押すと詳細へ移動できます。
- [用語集](TERMS.md) · [開発・テストと貢献方法](CONTRIBUTING.md) · [Apache License 2.0](LICENSE)
- [不具合の報告・使い方の質問](https://github.com/popura/bilingua.nvim/issues/new)には、再現手順、利用環境、エラーコードを添えてください。文書本文、認証情報、個人情報、脆弱性の詳細は公開しないでください。
