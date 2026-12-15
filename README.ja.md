# Termi

[English](README.md) · [اردو](README.ur.md) · [简体中文](README.zh-CN.md) · [Español](README.es.md) · **日本語**

macOS 向けのクリーンでミニマルなターミナル。Zig で書かれた高速なターミナルエンジンを、ネイティブの Swift インターフェイスで包んでいます。

macOS 26 以降、Apple シリコン搭載の Mac が必要です。

## 機能

- **状態がわかるタブ。** タブの右クリックメニューで色を付けると、タイトルとタブ右端のドットがその色になります。スピナーはコマンドの実行中、琥珀色のドットはベルが鳴ったこと、赤いマークは直前のコマンドが失敗したことを示します。
- **各ターミナルの下のボトムバー。** ファイルを添付（パスがプロンプトに入力されます）でき、git ブランチ（未コミットの変更があればドット付き）と、直前のコマンドの終了状態と所要時間を表示します。
- **設定ウインドウ。** システム設定風のページと検索機能。`settings.json` をその場で編集し、コメントも残します。
- **42 のテーマ。** 「テーマ」ページにプレビューカードがあり、システムのライト／ダークに合わせて切り替えることもできます。
- **Markdown ビューア。** Markdown ファイルのパスを Cmd クリックすると、ターミナルの横にレンダリングして開きます。ファイルが変わると再読み込みします。
- **アプリ内アップデート。** リリース版は新しいバージョンを確認し、ボトムバーで案内します。
- **zsh の履歴サジェストと fzf。** 入力中に履歴から薄い色の候補を表示し、Ctrl+R・Ctrl+T・Alt+C で fzf のリストを開きます。どちらも Termi に同梱され、設定でそれぞれオン・オフでき、自分の設定で読み込んでいる場合は Termi 側が引っ込みます。

![アクティビティマーク付きの色付きタブ](docs/screenshots/tabs.png)

![設定ウインドウ](docs/screenshots/settings.png)

![テーマページ](docs/screenshots/themes.png)

## インストール

[最新リリース](https://github.com/Faran52/termi/releases/latest)から `Termi-<バージョン>.dmg` をダウンロードして開き、Termi を「アプリケーション」にドラッグします。

ビルドはまだ公証されていないため、初回は macOS に起動をブロックされます。一度 Termi を開いてから、「システム設定 > プライバシーとセキュリティ」で「このまま開く」を選んでください。以降のアップデートはアプリ内からインストールされます。

## 設定

設定は `~/Library/Application Support/com.faran52.termi/settings.json` にあります。コメント（`//`、`/* */`）と末尾のカンマが使える JSON です。横に JSON Schema が書き出されるので、VS Code などのエディタですべてのキーの補完とチェックができます。設定ウインドウ（Termi > 設定…、または Cmd-,）も同じファイルを編集します。

独自のテーマは `settings.json` の横の `themes` フォルダに置きます。

## ビルド

Xcode（Metal Toolchain コンポーネント付き）、Zig 0.17、gettext が必要です。

```sh
zig build                                  # デバッグビルド: zig-out/Termi.app
zig build -Doptimize=ReleaseFast           # リリースビルド
zig build test                             # Zig と Xcode のユニットテスト、lint、フォーマットチェック
```

## ライセンス

MIT。[LICENSE](LICENSE) を参照してください。

サードパーティのコードとそのライセンス: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
