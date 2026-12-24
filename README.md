# UsageMonitor

macOS 상단 메뉴바에서 다양한 AI CLI(Claude Code, AGY, Codex 등)의 사용량과 잔여량을 실시간으로 확인하는 경량 네이티브 앱입니다.

A lightweight native macOS menu bar app that monitors real-time usage and remaining quotas across multiple AI CLIs (Claude Code, AGY, Codex, etc.).

[한국어](#주요-기능-features) · [English](#english-version)

---

## 주요 기능 (Features)

- **메뉴바 상시 표시 (Menu Bar Status)**: 상단 메뉴바에 아이콘과 남은 양(%)을 한눈에 표시합니다. 조회 가능한 CLI가 없으면 `표시안됨`으로 표시됩니다.
- **적응형 상세 팝오버 (Adaptive Popover)**:
  - **1개 표시**: 내용에 맞춘 컴팩트 가로 폭(`360pt`)과 단일 풀폭 카드
  - **2~4개 표시**: `520pt` 2열 균등 높이 카드 (3개일 때는 하단 카드 풀폭 확장)
  - **5개 이상 표시**: 요약 카드(클릭 시 세부 항목 펼침) 및 `460pt` 초과 시 자동 스크롤
- **다중 AI CLI 지원 (Multi-CLI Support)**:
  - Claude Code (`claude -p /usage`)
  - AGY CLI (`agy -p /usage`)
  - ChatGPT / Codex (`codex exec /usage`)
  - Gemini CLI, GitHub Copilot, OpenCode CLI, Qwen CLI, GLM CLI, DeepSeek CLI, Kimi CLI
  - *실제로 설치되어 있고 사용량 조회가 가능한 CLI만 자동으로 표시됩니다.*
- **업체 선택 (Provider Filter)**: 설정(`⚙️`)에서 표시할 업체를 선택할 수 있습니다(기본: 전체).
- **갱신 주기 & 자동 실행 (Refresh & Launch at Login)**: `30초 / 1분 / 5분` 주기 설정 및 macOS 로그인 시 자동 실행(기본 ON)을 지원합니다.

---

## 빌드 및 실행 (Build & Run)

### 요구 사항 (Requirements)
- macOS 13.0+ (Apple Silicon / `arm64`)
- Xcode Command Line Tools (`swiftc`)

### 빌드 옵션 (Build Options)
```bash
chmod +x build.sh
./build.sh                 # 릴리즈 빌드 (기본값, build/UsageMonitor.app)
./build.sh debug           # 디버그 빌드 (-Onone -g -D DEBUG, strip 생략)
./build.sh release --dmg   # 릴리즈 빌드 + DMG 패키징 (build/UsageMonitor.dmg)
./build.sh debug --dmg     # 디버그 빌드 + DMG 패키징
open build/UsageMonitor.app
```

### 테스트 (Tests)
```bash
mkdir -p build
swiftc Sources/Models.swift Sources/UsageParser.swift Tests/ParserTests.swift -o build/ParserTests
./build/ParserTests
```

---

## 프로젝트 구조 (Project Structure)

```text
.
├── Sources/
│   ├── Models.swift          # 데이터 모델 및 AIProvider 정의
│   ├── UsageParser.swift     # CLI 출력 파서
│   ├── UsageService.swift    # 백그라운드 CLI 실행, 타이머, 로그인 자동 실행 관리
│   ├── MenuBarView.swift     # SwiftUI 적응형 팝오버 UI
│   └── UsageMonitorApp.swift # AppKit NSStatusBar + NSPopover 진입점
├── Tests/
│   └── ParserTests.swift     # 파서 단위 테스트
├── Assets/
│   ├── AppIcon.icns          # macOS 앱 아이콘 (Tri-Arc Pulse)
│   └── LogoMark.png          # 단색 템플릿 로고
├── logo_concepts/            # SVG 로고 콘셉트 및 마스터 파일
├── build.sh                  # Release/Debug 빌드 및 DMG 패키징 스크립트
└── README.md
```

---

## English Version

### Features

- **Menu Bar Status**: Displays provider icons and remaining percentages directly in the macOS menu bar (`표시안됨` when no CLI data is available).
- **Adaptive Detail Popover**:
  - **1 CLI**: Automatically shrinks to a compact `360pt` width with a full-width card.
  - **2–4 CLIs**: `520pt` 2-column equal-height card grid (with full-width bottom card when showing 3 CLIs).
  - **5+ CLIs**: Compact summary cards (click any card to expand all items) with automatic vertical scrolling beyond `460pt`.
- **Multi-CLI Support**: Claude Code, AGY CLI, ChatGPT / Codex, Gemini CLI, GitHub Copilot, OpenCode CLI, Qwen CLI, GLM CLI, DeepSeek CLI, and Kimi CLI *(only installed CLIs returning valid usage data are displayed)*.
- **Provider Filter & Controls**: Toggle visible CLIs via settings (`⚙️`), choose refresh interval (`30s / 1m / 5m`), and configure Launch at Login (ON by default).

### Build & Run

- **Requirements**: macOS 13.0+ (Apple Silicon / `arm64`), Xcode Command Line Tools (`swiftc`)

```bash
# Build & launch app
chmod +x build.sh
./build.sh                 # Release build (default, build/UsageMonitor.app)
./build.sh debug           # Debug build (-Onone -g -D DEBUG, unstripped)
./build.sh release --dmg   # Release build + DMG package (build/UsageMonitor.dmg)
./build.sh debug --dmg     # Debug build + DMG package
open build/UsageMonitor.app

# Run parser tests
mkdir -p build
swiftc Sources/Models.swift Sources/UsageParser.swift Tests/ParserTests.swift -o build/ParserTests
./build/ParserTests
```

### Project Structure

- `Sources/Models.swift` — Data models & `AIProvider` definitions
- `Sources/UsageParser.swift` — CLI output parsers & quota sorting
- `Sources/UsageService.swift` — Background CLI runner, timer & Launch at Login manager
- `Sources/MenuBarView.swift` — SwiftUI adaptive popover UI
- `Sources/UsageMonitorApp.swift` — AppKit `NSStatusBar` & `NSPopover` entry point
- `Tests/ParserTests.swift` — Unit tests for CLI parsers
- `build.sh` — Release/Debug `.app` build & DMG packaging script
