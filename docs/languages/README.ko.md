<div align="center">

<h1>Finch for Mac</h1>

<p><strong>Mac 화면 상단에 자리 잡은 작업 공간.</strong><br />하던 일을 멈추지 않고 지금 재생 중인 곡을 확인하고, 다음 회의에 참여하고, 파일을 놓거나 로컬 AI 에이전트 요청에 응답할 수 있습니다.</p>

<p>
  <a href="../../README.md"><kbd>English</kbd></a>
  <a href="README.zh-CN.md"><kbd>简体中文</kbd></a>
  <a href="README.ja.md"><kbd>日本語</kbd></a>
  <kbd><strong>한국어</strong></kbd>
</p>

<p><img src="../assets/readme/hero-ko.png" alt="Finch for Mac: 음악, 캘린더, 파일 트레이, 로컬 AI 에이전트를 한 작업 공간에" width="960" /></p>

<p>
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg">macOS 27 이상용 다운로드</a></strong> ·
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg">macOS 14 / 15 / 26용 다운로드</a></strong> ·
  <a href="https://github.com/joyayim/Finch/releases">모든 릴리스</a>
</p>

<p>
  <a href="../INSTALL.md">설치 가이드</a> ·
  <a href="../../CHANGELOG.md">변경 내역</a> ·
  <a href="../ROADMAP.md">로드맵</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=bug_report.yml">버그 신고</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=feature_request.yml">기능 제안</a>
</p>

<p>
  <a href="https://github.com/joyayim/Finch/releases/latest"><img src="https://img.shields.io/github/v/release/joyayim/Finch?display_name=tag&amp;style=flat" alt="GitHub 최신 릴리스" /></a>
  <a href="../INSTALL.md"><img src="https://img.shields.io/badge/macOS-27%2B%20%7C%2014%20%2F%2015%20%2F%2026-0075CA?style=flat" alt="macOS 27 이상 기본판과 macOS 14, 15, 26 호환판" /></a>
  <a href="../INSTALL.md"><img src="https://img.shields.io/badge/Platform-Apple%20Silicon-24292F?style=flat&amp;logo=apple" alt="Apple Silicon" /></a>
  <a href="../../CONTRIBUTING.md"><img src="https://img.shields.io/badge/Swift-6.4-F05138?style=flat&amp;logo=swift&amp;logoColor=white" alt="Swift 6.4" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/License-MIT%20%2B%20NO%20CLAUDE-57606a?style=flat" alt="MIT + NO CLAUDE" /></a>
</p>

</div>

Finch는 SwiftUI와 AppKit으로 만든 네이티브 Mac 앱입니다. 노치 옆에 포인터를 올려 집중 타이머, 다음 회의 시작 시각, Codex의 승인 대기 여부를 확인하세요. 클릭하면 작업 공간이 열리고 `Esc`를 누르면 닫힙니다. 계정이 필요 없으며 주요 데이터는 Mac에 저장됩니다.

[설치](#다운로드-및-설치) · [시작하기](#시작하기) · [작업 공간](#작업-공간-둘러보기) · [AI 에이전트 브리지](#로컬-ai-에이전트-연결) · [개인정보 보호](#권한-및-개인정보-보호) · [빌드](#소스에서-빌드)

## 다운로드 및 설치

** → 이 Mac에 관하여**에서 macOS 버전과 칩을 확인하세요. Finch **1.0.1(빌드 2)**은 **Apple Silicon(arm64)**용 DMG 두 가지를 제공합니다. 내 Mac에 맞는 파일을 선택하세요.

| Mac 구성 | 다운로드 |
| --- | --- |
| **macOS 27 이상** | [기본판](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg). macOS 27.0 이상이 필요하며, 지원되는 기기에서 네이티브 터치 입력을 감지합니다. 패키징과 서명 검사를 통과했으며 macOS 27이 설치된 실제 기기에서의 실행은 아직 확인하지 않았습니다. |
| **macOS 26 Tahoe, 15 Sequoia 또는 14 Sonoma** | [호환판](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg). macOS 14.0 이상이 필요하며 마우스나 트랙패드로 조작합니다. macOS 26.6.2에서 실행을 확인했으며 macOS 14와 15는 아직 실제 기기에서 테스트하지 않았습니다. |
| **Intel Mac 또는 macOS 13 이하** | 이 릴리스에는 설치 파일이 없습니다. |

DMG를 열고 `Finch.app`을 **응용 프로그램** 폴더로 드래그한 뒤 그곳에서 실행하세요. 첫 실행과 문제 해결은 [설치 가이드](../INSTALL.md)를 참고하세요.

> [!TIP]
> macOS에서 이 버전의 Finch를 사용할 수 없다고 표시되면 위 표를 확인해 알맞은 빌드를 다운로드하세요. 두 DMG에 담긴 앱은 모두 임시(ad hoc) 서명 상태이며 Apple의 공증을 받지 않았습니다. macOS가 개발자를 확인할 수 없다면 공식 릴리스에서 받은 DMG인지 확인하고 [SHA-256 체크섬](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-SHA256SUMS.txt)을 대조하세요.

## 시작하기

Finch는 노치 양옆에 나타납니다. 노치가 없는 화면에서는 **Finch 설정 → 일반**에서 가상 아일랜드를 켜세요.

| 하고 싶은 일 | 방법 |
| --- | --- |
| **활동을 한눈에 보기** | 어느 쪽이든 포인터를 올리면 음악, 회의, 파일 트레이, 타이머, AI 에이전트 활동을 미리 볼 수 있습니다. 양옆에는 재생 중인 음악, 다가오는 회의, 승인 대기 중인 요청 같은 실시간 상태도 표시됩니다. |
| **작업 공간 열기** | 어느 한쪽이나 미리 보기 카드를 클릭하세요. 메뉴 막대의 Finch 아이콘에서 **다이내믹 아일랜드 열기/닫기**를 선택하거나, 제스처가 켜져 있다면 아일랜드를 아래로 쓸어내려도 됩니다. |
| **작업 공간 전환 또는 닫기** | 하단 탐색 막대를 사용하거나 왼쪽 또는 오른쪽으로 쓸어넘기세요. 작업 공간에 포커스가 있을 때 `Esc`를 누르면 닫힙니다. 바깥을 클릭하거나 위로 쓸어올려도 됩니다. |
| **파일 놓기** | Finder에서 파일을 화면 상단으로 드래그하거나, 드래그하는 동안 포인터를 흔들어 트레이를 띄운 뒤 표시된 곳에 놓으세요. **드롭 영역** 설정에서 이 동작을 바꿀 수 있습니다. |

**Finch 설정**에서 아일랜드 스타일과 소재를 고르고, 포인터를 올렸을 때의 동작과 제스처, 탐색 방식을 조정할 수 있습니다. 앱은 영어, 중국어 간체, 중국어 번체, 일본어를 지원하며 시스템 언어를 따르도록 설정할 수도 있습니다.

## 작업 공간 둘러보기

<table>
  <tr>
    <td width="50%" valign="top">
      <a href="../assets/features/workspace.webp"><img src="../assets/features/workspace.webp" alt="집중 타이머, 음량 조절, 시스템 상태를 보여 주는 Finch 작업 공간" /></a><br />
      <strong>작업 공간</strong><br />
      집중 타이머를 시작하고 음량을 조절하거나 CPU와 메모리 사용량을 확인하세요.
    </td>
    <td width="50%" valign="top">
      <a href="../assets/features/lyrics.webp"><img src="../assets/features/lyrics.webp" alt="재생에 맞춰 표시되는 가사와 재생 제어" /></a><br />
      <strong>가사</strong><br />
      Spotify 또는 Apple Music에서 재생에 맞춰 가사를 보고 음악을 제어하세요.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="../assets/features/calendar.webp"><img src="../assets/features/calendar.webp" alt="월간 캘린더, 일정, 회의 링크" /></a><br />
      <strong>캘린더</strong><br />
      일정을 살펴보고 한 번의 클릭으로 회의에 참여하세요.
    </td>
    <td width="50%" valign="top">
      <a href="../assets/features/tray.webp"><img src="../assets/features/tray.webp" alt="파일 트레이, Markdown에서 PDF로 변환, AirDrop" /></a><br />
      <strong>트레이</strong><br />
      파일을 놓고 형식을 변환하거나 AirDrop으로 공유하세요. 클립보드 기록에서도 항목을 찾을 수 있습니다.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="../assets/features/agents.webp"><img src="../assets/features/agents.webp" alt="AI 에이전트 작업 공간의 Codex 명령 승인 요청" /></a><br />
      <strong>AI 에이전트</strong><br />
      로컬 에이전트의 활동을 보고 연동된 도구의 요청을 승인하거나 거부하세요.
    </td>
    <td width="50%" valign="top">
      <a href="../assets/features/widgets.webp"><img src="../assets/features/widgets.webp" alt="할 일, 메모, macOS 단축어" /></a><br />
      <strong>위젯</strong><br />
      할 일을 완료로 표시하고 메모를 남기거나 macOS 단축어를 실행하세요.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <a href="../assets/features/prompter.webp"><img src="../assets/features/prompter.webp" alt="프롬프터 원고, 스크롤 모드, 속도 조절" /></a><br />
      <strong>프롬프터</strong><br />
      원고를 불러와 카운트다운 뒤 자동으로 스크롤하거나 읽는 목소리에 맞춰 글을 움직일 수 있습니다.
    </td>
    <td width="50%" valign="top">
      <a href="../assets/features/mirror.webp"><img src="../assets/features/mirror.webp" alt="좌우 반전 카메라 미리 보기와 따뜻한 보조 조명" /></a><br />
      <strong>미러</strong><br />
      회의 전에 카메라 화면을 확인하고 화면의 보조 조명을 조절하세요.
    </td>
  </tr>
</table>

## 로컬 AI 에이전트 연결

Finch는 기본적으로 `http://127.0.0.1:27182`에서 요청을 받습니다. OpenAI Codex, Claude Code 또는 터미널 스크립트에서 [`finch-hook.sh`](../../Scripts/finch-hook.sh)를 실행하거나 브리지에 이벤트를 보내 연결하세요. 아일랜드에 활동과 사용량이 표시되며, 결정이 필요한 요청은 승인 카드에서 처리할 수 있습니다.

```mermaid
flowchart LR
    CLI["로컬 AI 에이전트 또는 스크립트"] -->|"HTTP JSON (127.0.0.1:27182)"| Bridge["Finch 브리지"]
    Bridge -->|"활동 및 사용량"| Island["아일랜드 및 AI 에이전트 작업 공간"]
    Bridge -->|"승인 대기 (wait: true)"| Card["승인 카드: 승인 또는 거부"]
    Card -->|"결정 결과를 JSON으로 반환"| CLI
```

```bash
# 브리지 상태 확인
./Scripts/finch-hook.sh health

# 세션 활동 보고
./Scripts/finch-hook.sh event "Codex" "main" "running_tool" "Running swift test..." 32000

# Finch에서 승인 결과를 기다리기
./Scripts/finch-hook.sh approve "Codex" "Bash" "swift test" "$PWD"

# 예시 값으로 사용량 보고
./Scripts/finch-hook.sh usage "Codex" 0.35 0.22 "2h until reset"
```

**Finch 설정 → AI 에이전트**에 대체 포트 `27183`이 표시되면 스크립트를 실행할 때 `FINCH_PORT=27183`을 지정하세요. `approve`는 호출한 쪽에 결정 결과를 돌려주며, 실행을 계속할지는 호출한 쪽에서 정합니다.

## 권한 및 개인정보 보호

Finch는 계정이 필요 없고 사용 데이터를 전송하지 않습니다. 주요 데이터는 `~/Library/Application Support/Finch/`에, 가사 캐시는 `~/Library/Caches/Finch/Lyrics/`에 저장됩니다. Finch는 음악 정보와 앨범 표지를 Apple iTunes에서, 가사를 LRCLIB에서 찾습니다. 이 검색에는 인터넷 연결이 필요합니다.

| macOS 권한 | 사용 목적 | 사용 시점 |
| --- | --- | --- |
| **캘린더 및 미리 알림** | 일정을 읽고, 이벤트를 추가하고, 완료하지 않은 할 일을 가져옵니다. | 캘린더 또는 위젯에서 접근을 허용할 때. |
| **자동화(Apple Events)** | Spotify 또는 Apple Music에서 현재 곡을 동기화하고 재생이나 음량을 제어합니다. | 가사 또는 음량 조절 기능을 사용할 때. |
| **카메라** | 좌우 반전된 화면을 실시간으로 미리 봅니다. | 미러가 열려 있는 동안. 미러에서 나가거나 작업 공간을 닫으면 카메라가 꺼집니다. |
| **마이크** | 프롬프터의 음성 따라가기 모드에 사용할 마이크 입력 레벨을 Mac에서 측정합니다. | 음성 따라가기가 켜져 있을 때만 사용합니다. 음성을 녹음하거나 저장하지 않습니다. |

## 소스에서 빌드

**Apple Silicon Mac**, **Swift 6.4**, **macOS 27 SDK가 포함된 Xcode**가 필요합니다. 두 배포 대상에서 같은 도구를 사용합니다.

```bash
git clone https://github.com/joyayim/Finch.git
cd Finch

# macOS 14 호환 대상으로 테스트
FINCH_DEPLOYMENT=macos14 swift test

# macOS 27 기본판 빌드
./Scripts/build_app.sh

# macOS 26, 15, 14에서는 다음 명령 사용: FINCH_DEPLOYMENT=macos14 ./Scripts/build_app.sh
open build/Finch.app
```

<details>
<summary><strong>릴리스 패키징, 서명 및 공증</strong></summary>

```bash
# macOS 27 기본판 패키징
./Scripts/package_release_dmg.sh

# macOS 14 이상 호환판 패키징
FINCH_DEPLOYMENT=macos14 ./Scripts/package_release_dmg.sh

# Developer ID와 Hardened Runtime으로 서명한 뒤 공증 요청
APP_VERSION="1.0.1" \
BUILD_NUMBER="2" \
DEVELOPER_ID_APP="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="finch-notary" \
./Scripts/package_release_dmg.sh
```

[권한 설정 파일](../../Packaging/Finch.entitlements), [로고 원본](../../finch-logo.jpeg), [macOS 앱 아이콘](../../Packaging/AppIcon.icns), [빌드 스크립트](../../Scripts/build_app.sh), [패키징 스크립트](../../Scripts/package_release_dmg.sh)를 참고하세요.

</details>

## 자주 묻는 질문

- **Finch가 내 macOS 버전과 호환되지 않는다고 표시됩니다.** **이 Mac에 관하여**에서 버전과 칩을 확인하고 [다운로드 표](#다운로드-및-설치)에서 해당하는 빌드를 선택하세요.
- **회의가 표시되지 않습니다.** Finch의 **캘린더** 작업 공간에서 캘린더 접근을 허용하거나 **시스템 설정 → 개인정보 보호 및 보안 → 캘린더**를 확인하세요.
- **가사가 재생 중인 곡과 맞지 않습니다.** Spotify 또는 Apple Music 데스크톱 앱에서 곡을 재생하고, macOS가 요청하면 자동화 접근을 허용하세요.
- **아일랜드 위치가 화면과 맞지 않습니다.** 메뉴 막대 아이콘을 클릭하거나 아일랜드를 우클릭하여 **Finch 설정**을 여세요. 상단 여백, 노치 양옆의 여유 너비, 포인터를 올렸을 때의 표시 지연 시간을 조절하세요.

## 문서 및 기여

- [설치 및 첫 실행](../INSTALL.md)에서 빌드 선택, 체크섬, 권한을 안내합니다.
- [변경 내역](../../CHANGELOG.md)에서 배포된 변경 사항을, [로드맵](../ROADMAP.md)에서 검토 중인 아이디어를 확인하세요.
- [기여 가이드](../../CONTRIBUTING.md)에서 빌드, 테스트, 변경 사항 제출 방법을 안내합니다.
- [행동 강령](../../CODE_OF_CONDUCT.md)과 [접근성 안내](../../ACCESSIBILITY.md)를 참고하세요. 취약점은 [보안 정책](../../SECURITY.md)에 따라 비공개로 신고하세요.

[MIT + NO CLAUDE](../../LICENSE)는 MIT를 기반으로 한 별도 라이선스입니다. 이 라이선스가 적용되는 Finch 코드나 문서를 Anthropic의 Claude 모델에 사용하는 것을 금지합니다. 이전 버전에 부여된 [MIT 라이선스 권한](../licenses/legacy-mit.txt)은 계속 유효합니다.

<p align="center">
  <a href="https://x.com/imjoyayim">X에서 @imjoyayim 팔로우</a> ·
  <a href="https://xhslink.com/o/7MCxjIFIQDg">샤오홍슈에서 @Joya乔亚言 팔로우</a>
</p>

<p align="center">
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/commit-activity/m/joyayim/Finch?label=commit%20activity&amp;color=1a7f37&amp;style=flat" alt="최근 한 달 커밋 활동" /></a>
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/last-commit/joyayim/Finch?label=last%20commit&amp;color=0969da&amp;style=flat" alt="최근 커밋" /></a>
  <a href="https://github.com/joyayim/Finch/issues?q=is%3Aissue+is%3Aclosed"><img src="https://img.shields.io/github/issues-closed-raw/joyayim/Finch?label=issues%20closed&amp;color=57606a&amp;style=flat" alt="닫힌 이슈" /></a>
  <a href="https://github.com/joyayim/Finch/releases"><img src="https://img.shields.io/github/downloads/joyayim/Finch/total?label=downloads&amp;color=8250df&amp;style=flat" alt="릴리스 다운로드 합계" /></a>
</p>
