<div align="center">

<img src="../../finch-logo.jpeg" alt="Finch のロゴ" width="192" />

<h1>Finch for Mac</h1>

<p>Mac のノッチ周辺から音楽や予定、ファイルにすぐアクセスできる、ネイティブのワークスペース。</p>

<p>
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg">macOS 27 版をダウンロード</a></strong> ·
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg">macOS 14 / 15 / 26 互換版</a></strong> ·
  <a href="https://github.com/joyayim/Finch/releases">すべてのリリース</a>
</p>

<p>
  <a href="../INSTALL.md">インストールガイド</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=bug_report.yml">不具合を報告</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=feature_request.yml">機能を提案</a> ·
  <a href="../../CHANGELOG.md">変更履歴</a> ·
  <a href="../ROADMAP.md">ロードマップ</a>
</p>

<p>
  <a href="https://github.com/joyayim/Finch/releases/latest"><img src="https://img.shields.io/github/v/release/joyayim/Finch?display_name=tag&amp;style=flat" alt="GitHub の最新リリース" /></a>
  <a href="../INSTALL.md"><img src="https://img.shields.io/badge/macOS-27%2B%20%7C%2014%20%2F%2015%20%2F%2026-0075CA?style=flat" alt="macOS 27 以降の通常版と macOS 14・15・26 の互換版" /></a>
  <a href="../INSTALL.md"><img src="https://img.shields.io/badge/Platform-Apple%20Silicon-24292F?style=flat&amp;logo=apple" alt="Apple シリコン" /></a>
  <a href="../../CONTRIBUTING.md"><img src="https://img.shields.io/badge/Swift-6.4-F05138?style=flat&amp;logo=swift&amp;logoColor=white" alt="Swift 6.4" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/License-MIT%20%2B%20NO%20CLAUDE-57606a?style=flat" alt="MIT + NO CLAUDE" /></a>
</p>

<p>
  <a href="https://x.com/imjoyayim"><img src="../assets/badges/follow-x.svg" alt="X で @imjoyayim をフォロー" /></a>
  <a href="https://xhslink.com/o/7MCxjIFIQDg"><img src="../assets/badges/follow-xiaohongshu.svg" alt="小紅書で @Joya乔亚言 をフォロー" /></a>
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/commit-activity/m/joyayim/Finch?label=commit%20activity&amp;color=1a7f37&amp;style=flat" alt="直近 1 か月のコミット数" /></a>
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/last-commit/joyayim/Finch?label=last%20commit&amp;color=0969da&amp;style=flat" alt="最新のコミット" /></a>
  <a href="https://github.com/joyayim/Finch/issues?q=is%3Aissue+is%3Aclosed"><img src="https://img.shields.io/github/issues-closed-raw/joyayim/Finch?label=issues%20closed&amp;color=57606a&amp;style=flat" alt="クローズ済みの Issue" /></a>
  <a href="https://github.com/joyayim/Finch/releases"><img src="https://img.shields.io/github/downloads/joyayim/Finch/total?label=downloads&amp;color=8250df&amp;style=flat" alt="リリースの総ダウンロード数" /></a>
</p>

<p>
  <a href="README.en.md"><kbd>English</kbd></a>
  <a href="../../README.md"><kbd>简体中文</kbd></a>
  <kbd><strong>日本語</strong></kbd>
  <a href="README.ko.md"><kbd>한국어</kbd></a>
</p>

</div>

## ダウンロードとインストール

**Finch 1.0.1（ビルド 2）** には、Apple シリコン搭載 Mac 向けに 2 つの DMG があります。** → この Mac について**を開き、macOS のバージョンとチップを確認してから、対応する方を選んでください。

| macOS | インストーラー |
| --- | --- |
| **macOS 27 以降** | [通常版](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg)。macOS 27 以上が必要です。対応する機器ではネイティブのタッチ検出が使えます。インストーラーは検証済みですが、macOS 27 の実機での起動は未確認です。 |
| **macOS 26 Tahoe、15 Sequoia、14 Sonoma** | [互換版](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg)。マウスやトラックパッドで操作できます。macOS 26.6.2 で起動を確認済みです。14 と 15 では実機での起動を確認していません。 |
| **macOS 13 以前、または Intel Mac** | 対応するインストーラーはありません。 |

1. ダウンロードした DMG を開きます。
2. `Finch.app` を「アプリケーション」にドラッグします。
3. 「アプリケーション」フォルダから Finch を起動します。

> [!NOTE]
> どちらの DMG に含まれるアプリも ad-hoc 署名されており、Apple の公証は受けていません。開発元を確認できないと表示された場合は、GitHub のリリースページから取得したことを確認し、[SHA-256 チェックサム](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-SHA256SUMS.txt)と照合してください。macOS のバージョンが合わないと表示された場合は、上の表に沿って DMG を選び直してください。

## Finch でできること

| ワークスペース | 主な機能 |
| --- | --- |
| Finch | ポモドーロタイマー、音量調整、CPU とメモリの使用状況、ミニカレンダー。 |
| 歌詞 | Spotify と Apple Music の再生情報、アルバムアートワーク、曲に合わせて表示される歌詞。 |
| カレンダー | 月表示、今日の予定、予定に含まれる会議リンクへのアクセス。 |
| トレイ | ドラッグしたファイルの一時保管、AirDrop、ファイル形式の変換、クリップボード履歴の検索。 |
| AI エージェント | ローカルで動くコーディングツールの状態を表示。連携済みのツールから届いた承認リクエストに応答できます。 |
| ウィジェット | ToDo、メモ、macOS の「リマインダー」との同期、ローカルのショートカットの実行。 |
| プロンプター | 原稿を取り込み、タイマーや声に合わせたスクロールで読み進められます。 |
| ミラー | フロントカメラによる左右反転プレビューと、画面を使った補助照明。 |

メニューバー付近にポインタを合わせるとプレビューが表示され、クリックするとワークスペースが開きます。`Esc` で閉じられます。アプリの表示言語は、システム設定に従うほか、英語、簡体字中国語、繁体字中国語、日本語を選べます。

## 権限とプライバシー

アカウント登録は不要です。Finch はテレメトリを送信せず、主なデータは `~/Library/Application Support/Finch/` に保存します。音楽機能は曲情報や歌詞の照合に Apple iTunes と LRCLIB を利用するため、ネットワーク接続が必要になる場合があります。

カレンダーやリマインダーの読み取り、Spotify や Apple Music の操作、ミラーのカメラ、プロンプターの音声追従は、利用する機能に応じて macOS の権限を使います。AI エージェントの連携用アドレス `127.0.0.1:27182` は、この Mac からのみアクセスできます。

ソースからビルドする場合は [貢献ガイド](../../CONTRIBUTING.md) をご覧ください。

[MIT + NO CLAUDE](../../LICENSE) は MIT をベースにした独自ライセンスです。対象となる Finch のコードや文書を Anthropic の Claude モデルに入力したり、その学習、ファインチューニング、評価に使ったりすることを禁止します。旧バージョンに対してすでに付与された [MIT ライセンス](../licenses/legacy-mit.txt)の権利は引き続き有効です。

コミュニティの[行動規範](../../CODE_OF_CONDUCT.md)、[アクセシビリティの案内](../../ACCESSIBILITY.md)、脆弱性を非公開で報告するための[セキュリティポリシー](../../SECURITY.md)もご覧ください。各文書は英語と簡体字中国語で読めます。
