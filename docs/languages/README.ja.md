<div align="center">

<h1>Finch for Mac</h1>

<p><strong>Mac の画面上部に、すぐに使えるワークスペースを。</strong><br />作業の手を止めずに、再生中の曲を確認したり、次の会議に参加したり、ファイルを置いたり、ローカル AI エージェントのリクエストに応答したりできます。</p>

<p>
  <a href="../../README.md"><kbd>English</kbd></a>
  <a href="README.zh-CN.md"><kbd>简体中文</kbd></a>
  <kbd><strong>日本語</strong></kbd>
  <a href="README.ko.md"><kbd>한국어</kbd></a>
</p>

<p><img src="../assets/readme/hero-ja.png" alt="Finch for Mac：音楽、カレンダー、ファイルトレイ、ローカル AI エージェントをひとつのワークスペースに" width="960" /></p>

<p>
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg">macOS 27 以降向けをダウンロード</a></strong> ·
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg">macOS 14 / 15 / 26 向けをダウンロード</a></strong> ·
  <a href="https://github.com/joyayim/Finch/releases">すべてのリリース</a>
</p>

<p>
  <a href="../INSTALL.md">インストールガイド</a> ·
  <a href="../../CHANGELOG.md">変更履歴</a> ·
  <a href="../ROADMAP.md">ロードマップ</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=bug_report.yml">不具合を報告</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=feature_request.yml">機能をリクエスト</a>
</p>

<p>
  <a href="https://github.com/joyayim/Finch/releases/latest"><img src="https://img.shields.io/github/v/release/joyayim/Finch?display_name=tag&amp;style=flat" alt="GitHub の最新リリース" /></a>
  <a href="../INSTALL.md"><img src="https://img.shields.io/badge/macOS-27%2B%20%7C%2014%20%2F%2015%20%2F%2026-0075CA?style=flat" alt="macOS 27 以降向けの標準版と、macOS 14、15、26 向けの互換版" /></a>
  <a href="../INSTALL.md"><img src="https://img.shields.io/badge/Platform-Apple%20Silicon-24292F?style=flat&amp;logo=apple" alt="Apple シリコン" /></a>
  <a href="../../CONTRIBUTING.md"><img src="https://img.shields.io/badge/Swift-6.4-F05138?style=flat&amp;logo=swift&amp;logoColor=white" alt="Swift 6.4" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/License-MIT%20%2B%20NO%20CLAUDE-57606a?style=flat" alt="MIT + NO CLAUDE" /></a>
</p>

</div>

Finch は SwiftUI と AppKit で作られたネイティブ Mac アプリです。ノッチのそばにポインタを合わせると、集中タイマーの残り時間、次の会議の開始時刻、Codex の承認待ちをすぐに確認できます。クリックでワークスペースを開き、`Esc` で閉じます。アカウントは不要で、主なデータは Mac に保存されます。

[インストール](#ダウンロードとインストール) · [基本操作](#基本操作) · [ワークスペース](#ワークスペース一覧) · [AI エージェントブリッジ](#ローカル-ai-エージェントの接続) · [プライバシー](#権限とプライバシー) · [ビルド](#ソースからビルド)

## ダウンロードとインストール

** → この Mac について**で macOS のバージョンとチップを確認します。Finch **1.0.1（ビルド 2）**には、**Apple シリコン（arm64）**向けの DMG が 2 種類あります。お使いの Mac に合うものを選んでください。

| お使いの Mac | ダウンロード |
| --- | --- |
| **macOS 27 以降** | [標準版](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg)。macOS 27.0 が必要で、対応ハードウェアではネイティブのタッチ入力を検出できます。パッケージと署名は検証済みですが、macOS 27 の実機での起動は未確認です。 |
| **macOS 26 Tahoe、15 Sequoia、14 Sonoma** | [互換版](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg)。macOS 14.0 以降で、マウスまたはトラックパッドで操作します。macOS 26.6.2 で起動を確認済みです。macOS 14 と 15 は実機で未検証です。 |
| **Intel Mac または macOS 13 以前** | このリリースに対応するインストーラはありません。 |

DMG を開き、`Finch.app` を**アプリケーション**フォルダにドラッグして、そこから開きます。初回起動やトラブル時の手順は[インストールガイド](../INSTALL.md)をご覧ください。

> [!TIP]
> macOS がこのバージョンの Finch に対応していないと表示されたら、上の表で対応するビルドを確認し、ダウンロードしてください。どちらの DMG もアドホック署名済みで、Apple の公証は受けていません。開発元を確認できない場合は、公式リリースから DMG を入手したことを確認し、[SHA-256 チェックサム](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-SHA256SUMS.txt)を照合してください。

## 基本操作

Finch はノッチの左右に表示されます。ノッチのない画面では、**Finch 設定 → 一般**から仮想アイランドを有効にできます。

| 目的 | 操作 |
| --- | --- |
| **状況をひと目で確認する** | 左右どちらかにポインタを合わせると、音楽、会議、ファイルトレイ、タイマー、AI エージェントの状況をプレビューできます。音楽の再生中、会議の直前、承認待ちなどの状況も左右に表示されます。 |
| **ワークスペースを開く** | 左右どちらか、またはプレビューカードをクリックします。メニューバーの Finch アイコンから**ダイナミックアイランドの表示切替**を選ぶか、ジェスチャーを有効にしてアイランドを下にスワイプすることもできます。 |
| **切り替える・閉じる** | 下部のナビゲーションを使うか、左右にスワイプします。ワークスペースにフォーカスがある場合は `Esc` で閉じられます。外側をクリックするか、上にスワイプしても閉じられます。 |
| **ファイルをドロップする** | Finder から画面上部にファイルをドラッグします。ドラッグ中にポインタを振ってトレイを表示することもできます。表示された領域にファイルをドロップします。この動作は**ドロップゾーン**の設定で変更できます。 |

**Finch 設定**では、アイランドのスタイルや素材を選び、ホバー、ジェスチャー、ナビゲーションを調整できます。アプリの表示言語は英語、中国語（簡体字・繁体字）、日本語に対応し、システムの言語にも合わせられます。

## ワークスペース一覧

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="../assets/features/workspace.webp"><img src="../assets/features/workspace.webp" alt="集中タイマー、音量操作、システム状況を表示した Finch ワークスペース" /></a><br />
      <strong>ワークスペース</strong><br />
      集中タイマーを開始し、音量を調整したり、CPU とメモリの使用量を確認したりできます。
    </td>
    <td width="50%" valign="top">
      <a href="../assets/features/lyrics.webp"><img src="../assets/features/lyrics.webp" alt="同期歌詞と音楽の再生コントロール" /></a><br />
      <strong>歌詞</strong><br />
      Spotify や Apple Music の再生に合わせて歌詞を表示し、再生を操作できます。
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="../assets/features/calendar.webp"><img src="../assets/features/calendar.webp" alt="月間カレンダー、予定、会議リンク" /></a><br />
      <strong>カレンダー</strong><br />
      予定を確認し、ワンクリックで会議に参加できます。
    </td>
    <td width="50%" valign="top">
      <a href="../assets/features/tray.webp"><img src="../assets/features/tray.webp" alt="ファイルトレイ、Markdown から PDF への変換、AirDrop" /></a><br />
      <strong>トレイ</strong><br />
      ファイルのドロップや形式変換、AirDrop での共有、クリップボード履歴の検索ができます。
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="../assets/features/agents.webp"><img src="../assets/features/agents.webp" alt="AI エージェントのワークスペースで Codex のコマンドを承認する画面" /></a><br />
      <strong>AI エージェント</strong><br />
      ローカルのエージェントの状況を確認し、連携したツールからのリクエストを承認または拒否できます。
    </td>
    <td width="50%" valign="top">
      <a href="../assets/features/widgets.webp"><img src="../assets/features/widgets.webp" alt="タスク、メモ、macOS のショートカット" /></a><br />
      <strong>ウィジェット</strong><br />
      タスクを完了にしたり、メモを書いたり、macOS のショートカットを実行したりできます。
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="../assets/features/prompter.webp"><img src="../assets/features/prompter.webp" alt="プロンプターの原稿、スクロールモード、速度調整" /></a><br />
      <strong>プロンプター</strong><br />
      原稿を読み込み、カウントダウン後に自動でスクロールさせたり、話すペースに合わせてスクロールさせたりできます。
    </td>
    <td width="50%" valign="top">
      <a href="../assets/features/mirror.webp"><img src="../assets/features/mirror.webp" alt="左右反転したカメラプレビューと暖色の補助ライト" /></a><br />
      <strong>ミラー</strong><br />
      会議の前にカメラ映りを確認し、画面の補助ライトを調整できます。
    </td>
  </tr>
</table>

## ローカル AI エージェントの接続

Finch はデフォルトで `http://127.0.0.1:27182` で接続を待ち受けます。[`finch-hook.sh`](../../Scripts/finch-hook.sh) を呼び出すか、ブリッジにイベントを送信すると、OpenAI Codex、Claude Code、ターミナルのスクリプトを接続できます。アイランドに動作状況と使用量を表示し、判断が必要なリクエストには承認カードを開けます。

```mermaid
flowchart LR
    CLI["ローカル AI エージェントまたはスクリプト"] -->|"HTTP JSON (127.0.0.1:27182)"| Bridge["Finch ブリッジ"]
    Bridge -->|"動作状況と使用量"| Island["アイランドと AI エージェントのワークスペース"]
    Bridge -->|"承認待ち (wait: true)"| Card["承認カード：承認または拒否"]
    Card -->|"判断結果を JSON で返す"| CLI
```

```bash
# ブリッジの稼働を確認
./Scripts/finch-hook.sh health

# セッションの動作状況を送信
./Scripts/finch-hook.sh event "Codex" "main" "running_tool" "Running swift test..." 32000

# Finch で承認または拒否が選ばれるまで待つ
./Scripts/finch-hook.sh approve "Codex" "Bash" "swift test" "$PWD"

# サンプル値で使用量を送信
./Scripts/finch-hook.sh usage "Codex" 0.35 0.22 "2h until reset"
```

**Finch 設定 → AI エージェント**に代替ポート `27183` が表示されている場合は、`FINCH_PORT=27183` を指定してスクリプトを実行してください。`approve` は判断結果を呼び出し元に返します。処理を続けるかどうかは呼び出し元が決めます。

## 権限とプライバシー

Finch はアカウントの作成を求めず、テレメトリも送信しません。主なデータは `~/Library/Application Support/Finch/`、歌詞のキャッシュは `~/Library/Caches/Finch/Lyrics/` に保存されます。曲のメタデータとアートワークは Apple iTunes に、歌詞は LRCLIB に問い合わせます。これらの取得にはインターネット接続が必要です。

| macOS の権限 | 用途 | 使用するタイミング |
| --- | --- | --- |
| **カレンダーとリマインダー** | 予定の表示、予定の追加、未完了タスクの取り込み。 | カレンダーまたはウィジェットでアクセスを許可したとき。 |
| **オートメーション（Apple Events）** | Spotify や Apple Music の再生曲と同期し、再生や音量を操作。 | 歌詞または音量コントロールを使うとき。 |
| **カメラ** | ライブ映像を左右反転して表示。 | ミラーを開いている間。ミラーから離れるか、ワークスペースを閉じるとカメラは停止します。 |
| **マイク** | プロンプターの音声追従モードで、マイクの音量を Mac 上で測定。 | 音声追従を有効にしている間のみ。音声の録音や保存は行いません。 |

## ソースからビルド

**Apple シリコン搭載 Mac**、**Swift 6.4**、**macOS 27 SDK を含む Xcode** が必要です。どちらのビルドにも同じツールチェーンを使います。

```bash
git clone https://github.com/joyayim/Finch.git
cd Finch

# macOS 14 の互換ターゲットでテスト
FINCH_DEPLOYMENT=macos14 swift test

# macOS 27 向けの標準版をビルド
./Scripts/build_app.sh

# macOS 26、15、14 の場合は FINCH_DEPLOYMENT=macos14 ./Scripts/build_app.sh を使う
open build/Finch.app
```

<details>
<summary><strong>リリースのパッケージ作成、署名、公証</strong></summary>

```bash
# macOS 27 向けの標準版をパッケージ化
./Scripts/package_release_dmg.sh

# macOS 14 以降向けの互換版をパッケージ化
FINCH_DEPLOYMENT=macos14 ./Scripts/package_release_dmg.sh

# Developer ID と Hardened Runtime で署名し、公証を申請
APP_VERSION="1.0.1" \
BUILD_NUMBER="2" \
DEVELOPER_ID_APP="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="finch-notary" \
./Scripts/package_release_dmg.sh
```

[権限設定](../../Packaging/Finch.entitlements)、[オリジナルのロゴ](../../finch-logo.jpeg)、[macOS アプリのアイコン](../../Packaging/AppIcon.icns)、[ビルドスクリプト](../../Scripts/build_app.sh)、[パッケージ作成スクリプト](../../Scripts/package_release_dmg.sh)も参照してください。

</details>

## よくある質問

- **Finch が現在の macOS に対応していないと表示されます。** **この Mac について**で macOS のバージョンとチップを確認し、[ダウンロード表](#ダウンロードとインストール)から対応するビルドを選んでください。
- **会議が表示されません。** Finch の**カレンダー**でアクセスを許可するか、**システム設定 → プライバシーとセキュリティ → カレンダー**を確認してください。
- **再生中の曲と歌詞が同期しません。** デスクトップ版の Spotify または Apple Music で曲を再生し、macOS の確認画面が表示されたらオートメーションを許可してください。
- **アイランドが画面にうまく合いません。** メニューバーのアイコン、またはアイランドの右クリックから **Finch 設定**を開き、上部の余白、ノッチを避ける幅、ホバーの待ち時間を調整してください。

## ドキュメントと開発への参加

- [インストールと初回起動](../INSTALL.md)では、ビルドの選び方、チェックサム、権限を説明しています。
- [変更履歴](../../CHANGELOG.md)にはリリース済みの変更を、[ロードマップ](../ROADMAP.md)には検討中の案を記載しています。
- [コントリビューションガイド](../../CONTRIBUTING.md)では、ビルド、テスト、変更の提出方法を説明しています。
- [行動規範](../../CODE_OF_CONDUCT.md)と[アクセシビリティについて](../../ACCESSIBILITY.md)もご覧ください。脆弱性は、[セキュリティポリシー](../../SECURITY.md)に従って非公開で報告してください。

[MIT + NO CLAUDE](../../LICENSE) は MIT をベースにした独自のライセンスです。対象となる Finch のコードやドキュメントを Anthropic の Claude モデルで使用することを禁じています。以前のバージョンに付与された [MIT ライセンス上の権利](../licenses/legacy-mit.txt)は引き続き有効です。

<p align="center">
  <a href="https://x.com/imjoyayim">X で @imjoyayim をフォロー</a> ·
  <a href="https://xhslink.com/o/7MCxjIFIQDg">小紅書で @Joya乔亚言 をフォロー</a>
</p>

<p align="center">
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/commit-activity/m/joyayim/Finch?label=commit%20activity&amp;color=1a7f37&amp;style=flat" alt="過去 1 か月間のコミット数" /></a>
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/last-commit/joyayim/Finch?label=last%20commit&amp;color=0969da&amp;style=flat" alt="直近のコミット" /></a>
  <a href="https://github.com/joyayim/Finch/issues?q=is%3Aissue+is%3Aclosed"><img src="https://img.shields.io/github/issues-closed-raw/joyayim/Finch?label=issues%20closed&amp;color=57606a&amp;style=flat" alt="クローズ済みの Issue 数" /></a>
  <a href="https://github.com/joyayim/Finch/releases"><img src="https://img.shields.io/github/downloads/joyayim/Finch/total?label=downloads&amp;color=8250df&amp;style=flat" alt="リリースの累計ダウンロード数" /></a>
</p>
