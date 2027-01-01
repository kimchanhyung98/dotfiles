# 소프트웨어 공급

개발 환경에 필요한 실행 파일과 앱을 준비한다.
설치 목록, 설치 방식과 사용자 설정을 분리하므로 설정을 바꾸는 일이 항상 재설치를 뜻하지는 않는다.

## 환경별 공급 경로

| 기능 | macOS | Ubuntu·Codespaces |
|---|---|---|
| 기본 CLI와 언어 도구 | [Brewfile](../../home/Brewfile)의 formula | [패키지 스크립트](../../home/.chezmoiscripts/linux/run_once_before_01-install-packages.sh.tmpl)의 apt 목록 |
| 데스크톱 앱과 폰트 | Brewfile의 cask | 설치하지 않음 |
| 셸 프레임워크·플러그인 | chezmoi 외부 아카이브 | 같은 아카이브 |
| 공통 지침·스킬 배포 도구 | Node.js·npm과 Ruler | Node.js·npm과 Ruler |
| YAML·Python 환경 준비 | Homebrew의 yq·uv | mikefarah/yq 실행 파일과 uv 설치 스크립트 |
| 프로젝트 비밀 조회 | Homebrew의 Doppler | 사용자 로컬 경로에 Doppler 설치 |

macOS 사전 단계는 Xcode Command Line Tools와 Homebrew를 준비한다.
Apple Silicon에서는 Rosetta 설치도 시도한다.
Node.js는 Brewfile에서 관리하며 Bun은 별도로 설치한다.
예약 제출에 필요한 Bun 설치가 실패하면 경고를 표시하고 다음 적용에서 다시 시도한다.
Ubuntu의 `bat` 패키지가 `batcat`만 제공하면 `~/.local/bin/bat` 링크를 만든다.

## 패키지 동기화

macOS에서는 Brewfile 해시가 바뀌면 `brew bundle`로 누락 항목을 설치하고 기존 항목을 갱신한다.
이미 설치된 `xcodes`는 갱신에서 제외한다.
Homebrew 밖에서 설치한 Orca와 Stats는 실행 파일과 번들 ID를 확인한 뒤 설치와 최종 검사에서 제외한다.
Homebrew로 설치한 두 앱은 계속 갱신한다.
최종 `brew bundle check --no-upgrade`가 실패하면 적용도 실패한다.
Orca는 `stablyai/orca` tap과 `stablyai/orca/orca` cask를 명시해 같은 이름의 다른 앱과 구분한다.

Ubuntu에서는 apt 목록의 미설치 항목을 찾아 설치한다. 이 단계는 매 적용마다 전체 패키지를 업그레이드하는 작업이 아니다.
현재 필요한 런타임과 유틸리티의 정확한 목록은 위 원본 파일을 기준으로 한다.
Linux amd64·arm64에 `mikefarah/yq`가 없으면 [설치 스크립트](../../home/.chezmoitemplates/install-linux-yq.sh)가 [v4.54.3](https://github.com/mikefarah/yq/releases/tag/v4.54.3)의 SHA-256을 검증한 뒤 설치한다.
다른 아키텍처에서는 `mikefarah/yq`를 미리 설치한다.

Brewfile에서 이름을 지워도 설치된 패키지가 자동 제거되지는 않는다.
`brew bundle cleanup --file="$(chezmoi source-path)/Brewfile"`은 제거 후보를 확인하는 명령이다.
현재 자동화는 `--force` 정리를 실행하지 않는다.

## 에이전트 실행 파일

| 실행 파일·기능 | 설치 경로 | 실패 처리 |
|---|---|---|
| Claude Code, Codex | 각각의 standalone 설치 스크립트 | 다운로드·설치·명령 확인 실패 시 중단 |
| Copilot | macOS cask, Linux 설치 스크립트 | Linux에서는 경고. macOS에서는 Brewfile 검사 실패 시 중단 |
| Antigravity, Hermes, Kimi Code, Kiro CLI, omp | 각각의 설치 스크립트 | 선택 설치 실패는 경고 |
| 코드 조회용 CodeGraph | npm 전역 패키지 | npm 부재·설치 실패는 경고 |

설치 블록은 기존 명령이 있으면 대체로 재설치를 생략한다.
따라서 설치 스크립트를 다시 실행하는 것과 모든 CLI를 최신 버전으로 갱신하는 것은 다르다.
macOS는 실행 파일 준비와 Claude MCP 등록을 별도 단계로 나누고, Linux는 같은 AI 설치 스크립트에서 처리한다.

Kimi Code 설치에는 `KIMI_NO_MODIFY_PATH=1`을 지정해 관리 중인 셸 설정의 수정을 막는다.
omp는 `--binary`로 설치한다.
모델·실행 권한과 로그인 경계는 [실행 정책](../agents/execution.md)에서 다룬다.

## 외부 원본과 버전

| 원본 | 갱신 조건 |
|---|---|
| Oh My Zsh와 두 Zsh 플러그인 | chezmoi가 외부 상태를 읽을 때 `168h` 캐시 기준으로 갱신 |
| [홈 외부 스킬](../agents/skills.md#원본-목록) | 적용 후 스킬 동기화 또는 수동 `skills-sync` 실행 |
| [프로젝트 외부 스킬](../agents/skills.md#원본-목록) | `make init` 또는 프로젝트 동기화 스크립트 실행 |
| Ruler | 홈과 Docker에서도 [`package.json`](../../package.json)에 지정한 버전 사용 |
| egasu | 최초 설치 시 GitHub 최신 정식 릴리스의 DMG를 받고 이후 앱에서 업데이트 |
| [사용량 제출 CLI](../operations/usage.md#사용량-제출) | 로그인과 제출에 동일한 버전 고정 |

외부 아카이브의 `refreshPeriod`는 자체 예약 작업이 아니다.
스킬의 원본·경로·준비 명령은 [스킬 배포](../agents/skills.md)의 YAML 목록에서 관리한다.
사용량 관련 앱과 제출 작업은 [사용량 확인과 제출](../operations/usage.md)을 따른다.

## 구현 근거

- [macOS 사전 준비](../../home/.chezmoiscripts/darwin/run_once_before_01-prerequisites.sh.tmpl), [패키지 동기화](../../home/.chezmoiscripts/darwin/run_onchange_03-brew-packages.sh.tmpl)
- [macOS AI 설치](../../home/.chezmoiscripts/darwin/run_once_10-ai-core.sh.tmpl), [Linux AI 설치](../../home/.chezmoiscripts/linux/run_once_04-ai-tools.sh.tmpl)
- [외부 셸 리소스](../../home/.chezmoiexternal.toml), [홈 배포 도구 준비](../../home/.chezmoiscripts/run_after_06-skills.sh.tmpl)
