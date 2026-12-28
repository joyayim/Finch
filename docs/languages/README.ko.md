<div align="center">

<img src="../../finch-logo.jpeg" alt="Finch 로고" width="192" />

<h1>Finch for Mac</h1>

<p>Mac의 노치 주변에서 음악, 일정, 파일을 바로 열 수 있는 네이티브 작업 공간입니다.</p>

<p>
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg">macOS 27용 다운로드</a></strong> ·
  <strong><a href="https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg">macOS 14 / 15 / 26 호환판</a></strong> ·
  <a href="https://github.com/joyayim/Finch/releases">모든 릴리스</a>
</p>

<p>
  <a href="../INSTALL.md">설치 가이드</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=bug_report.yml">버그 신고</a> ·
  <a href="https://github.com/joyayim/Finch/issues/new?template=feature_request.yml">기능 제안</a> ·
  <a href="../../CHANGELOG.md">변경 내역</a> ·
  <a href="../ROADMAP.md">로드맵</a>
</p>

<p>
  <a href="https://github.com/joyayim/Finch/releases/latest"><img src="https://img.shields.io/github/v/release/joyayim/Finch?display_name=tag&amp;style=flat" alt="GitHub 최신 릴리스" /></a>
  <a href="../INSTALL.md"><img src="https://img.shields.io/badge/macOS-27%2B%20%7C%2014%20%2F%2015%20%2F%2026-0075CA?style=flat" alt="macOS 27 이상 기본판과 macOS 14·15·26 호환판" /></a>
  <a href="../INSTALL.md"><img src="https://img.shields.io/badge/Platform-Apple%20Silicon-24292F?style=flat&amp;logo=apple" alt="Apple Silicon" /></a>
  <a href="../../CONTRIBUTING.md"><img src="https://img.shields.io/badge/Swift-6.4-F05138?style=flat&amp;logo=swift&amp;logoColor=white" alt="Swift 6.4" /></a>
  <a href="../../LICENSE"><img src="https://img.shields.io/badge/License-MIT%20%2B%20NO%20CLAUDE-57606a?style=flat" alt="MIT + NO CLAUDE" /></a>
</p>

<p>
  <a href="https://x.com/imjoyayim"><img src="../assets/badges/follow-x.svg" alt="X에서 @imjoyayim 팔로우" /></a>
  <a href="https://xhslink.com/o/7MCxjIFIQDg"><img src="../assets/badges/follow-xiaohongshu.svg" alt="샤오홍슈에서 @Joya乔亚言 팔로우" /></a>
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/commit-activity/m/joyayim/Finch?label=commit%20activity&amp;color=1a7f37&amp;style=flat" alt="최근 한 달 커밋 활동" /></a>
  <a href="https://github.com/joyayim/Finch/commits/main/"><img src="https://img.shields.io/github/last-commit/joyayim/Finch?label=last%20commit&amp;color=0969da&amp;style=flat" alt="최근 커밋" /></a>
  <a href="https://github.com/joyayim/Finch/issues?q=is%3Aissue+is%3Aclosed"><img src="https://img.shields.io/github/issues-closed-raw/joyayim/Finch?label=issues%20closed&amp;color=57606a&amp;style=flat" alt="닫힌 이슈" /></a>
  <a href="https://github.com/joyayim/Finch/releases"><img src="https://img.shields.io/github/downloads/joyayim/Finch/total?label=downloads&amp;color=8250df&amp;style=flat" alt="릴리스 다운로드 합계" /></a>
</p>

<p>
  <a href="README.en.md"><kbd>English</kbd></a>
  <a href="../../README.md"><kbd>简体中文</kbd></a>
  <a href="README.ja.md"><kbd>日本語</kbd></a>
  <kbd><strong>한국어</strong></kbd>
</p>

</div>

## 다운로드 및 설치

**Finch 1.0.1(빌드 2)**은 Apple Silicon Mac용 DMG 두 가지를 제공합니다. ** → 이 Mac에 관하여**에서 macOS 버전과 칩을 확인한 뒤, 해당하는 설치 파일 하나를 선택하세요.

| macOS | 설치 파일 |
| --- | --- |
| **macOS 27 이상** | [기본판](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS27-arm64.dmg). macOS 27 이상이 필요합니다. 지원되는 하드웨어에서는 네이티브 터치 감지 기능을 사용합니다. 설치 파일은 검증했으며 macOS 27 기기에서의 실행은 아직 확인하지 않았습니다. |
| **macOS 26 Tahoe, 15 Sequoia, 14 Sonoma** | [호환판](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-macOS14-compat-arm64.dmg). 마우스와 트랙패드로 조작할 수 있습니다. macOS 26.6.2에서 실행을 확인했으며, 14와 15에서는 실제 기기로 테스트하지 않았습니다. |
| **macOS 13 이하 또는 Intel Mac** | 지원되는 설치 파일이 없습니다. |

1. 다운로드한 DMG 파일을 엽니다.
2. `Finch.app`을 **응용 프로그램** 폴더로 드래그합니다.
3. 응용 프로그램 폴더에서 Finch를 엽니다.

> [!NOTE]
> 두 DMG에 들어 있는 앱은 ad-hoc 서명되어 있으며 Apple 공증을 받지 않았습니다. 개발자를 확인할 수 없다는 메시지가 표시되면 GitHub 릴리스에서 받은 파일인지 확인하고 [SHA-256 체크섬](https://github.com/joyayim/Finch/releases/download/v1.0.1/Finch-1.0.1-SHA256SUMS.txt)을 비교하세요. 사용 중인 macOS에서 열 수 없다고 표시되면 위 표에서 시스템에 맞는 DMG를 다시 선택하세요.

## Finch로 할 수 있는 일

| 작업 공간 | 주요 기능 |
| --- | --- |
| Finch | 포모도로 타이머, 볼륨 조절, CPU 및 메모리 사용량, 미니 캘린더. |
| 가사 | Spotify와 Apple Music의 재생 정보, 앨범 이미지, 음악에 맞춰 표시되는 가사. |
| 캘린더 | 월간 보기, 오늘 일정, 일정에 포함된 화상 회의 링크 열기. |
| 트레이 | 드래그한 파일 임시 보관, AirDrop, 파일 형식 변환, 클립보드 기록 검색. |
| AI 에이전트 | 로컬에서 실행 중인 코딩 도구의 상태 확인 및 연동된 도구의 승인 요청에 응답. |
| 위젯 | 할 일, 메모, macOS 미리 알림 동기화, Mac에 저장된 단축어 실행. |
| 프롬프터 | 원고를 불러온 후 카운트다운이나 목소리에 반응하는 스크롤로 읽기. |
| 거울 | 좌우가 반전된 전면 카메라 미리 보기와 화면 조명. |

메뉴 막대 주변에 포인터를 올리면 미리 보기가 나타나고, 클릭하면 작업 공간이 열립니다. `Esc` 키로 닫을 수 있습니다.

이 README는 한국어로 제공됩니다. 앱의 표시 언어는 영어, 중국어 간체, 중국어 번체, 일본어이며, 시스템 언어를 따르도록 설정할 수도 있습니다.

## 권한 및 개인정보 보호

계정 등록이 필요 없으며 사용 현황 데이터를 전송하지 않습니다. 주요 데이터는 Mac의 `~/Library/Application Support/Finch/`에 저장됩니다. 음악 기능은 곡 정보와 가사를 찾기 위해 Apple iTunes와 LRCLIB에 연결할 수 있습니다.

캘린더와 미리 알림 접근, Spotify 및 Apple Music 제어, 거울의 카메라, 프롬프터의 음성 감지에는 해당 기능을 사용할 때 macOS 권한이 필요합니다. AI 에이전트 연동 주소 `127.0.0.1:27182`는 같은 Mac에서만 접근할 수 있습니다.

소스에서 빌드하려면 [기여 가이드](../../CONTRIBUTING.md)를 참고하세요.

[MIT + NO CLAUDE](../../LICENSE)는 MIT를 기반으로 한 별도 라이선스입니다. 적용 대상인 Finch 코드나 문서를 Anthropic의 Claude 모델에 입력하거나 해당 모델의 학습, 미세 조정 또는 평가에 사용하는 것을 금지합니다. 이전 버전에 이미 부여된 [MIT 라이선스](../licenses/legacy-mit.txt) 권한은 계속 유효합니다.

커뮤니티 [행동 강령](../../CODE_OF_CONDUCT.md), [접근성 안내](../../ACCESSIBILITY.md), 취약점을 비공개로 신고하는 방법을 설명한 [보안 정책](../../SECURITY.md)도 참고하세요. 문서는 영어와 중국어 간체로 제공됩니다.
