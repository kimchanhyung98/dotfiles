# 테스트

기능과 설계는 [프로젝트 문서](../docs/README.md), 개발 준비는 [구조와 개발 환경](../docs/development/architecture.md)을 따른다.

테스트는 빠른 공통 검사와 플랫폼별 통합 검사로 나눈다.
`Makefile`은 실행 환경을 선택하고 macOS에서 Linux 테스트용 컨테이너를 준비한다.
`tests/run.sh`는 Linux와 Codespaces 검사에 사용할 임시 홈과 XDG 경로를 만들고 종료 시 정리한다.

## 명령과 실행 경로

| 명령 | 역할 |
|---|---|
| `make check` | macOS·Linux 공통의 빠른 정적·격리 검사 |
| `make test` | 현재 host에서 실행할 수 있는 전체 플랫폼 검사 |
| `make test-macos` | macOS 로컬 통합 검사 |
| `make test-linux` | Linux에서는 로컬, macOS에서는 Ubuntu 26.04 Docker 통합 검사 |

**Linux와 Codespaces에서 로컬로 실행하는 통합 검사는 실제 패키지와 시스템 설정을 바꿀 수 있다.**
폐기 가능한 호스트에서만 `DOTFILES_TEST_ALLOW_SYSTEM_CHANGES=true make test` 또는 `DOTFILES_TEST_ALLOW_SYSTEM_CHANGES=true make test-linux`를 실행한다.
macOS의 Docker 검사와 GitHub Actions는 각 테스트 환경 안에서만 시스템 변경을 허용한다.

`make test`의 실행 순서는 현재 환경에 따라 달라진다.

| 현재 환경 | 실행 순서 |
|---|---|
| macOS | 공통 검사 → macOS 로컬 → Linux·Codespaces Docker |
| Ubuntu 26.04 non-root | 공통 검사 → macOS 생략 → Linux 로컬 |
| GitHub Codespaces | 공통 검사 → macOS 생략 → Codespaces 로컬 |

`make test-macos`는 macOS가 아니면 실패한다. `make test-linux`는 macOS에서만
Docker CLI와 daemon을 확인한다. 일반 Linux에서는 non-root Ubuntu 26.04와
chezmoi를 확인하고, Codespaces에서는 `CODESPACES=true`를 기준으로 별도 suite를
선택한다. 그 밖의 OS와 Linux 배포판은 지원하지 않는다.

## 빠른 공통 검사

```sh
make check
```

`make check`는 `tests/run.sh local`을 실행한다. Docker, network, 실제 credential을
사용하지 않으며 pre-commit hook도 같은 명령을 사용한다.

검사 범위:

- 설치기·훅·홈 설정의 셸 문법과 프로젝트 JSON·GitHub YAML 파싱
- Husky 커밋 제목과 브랜치 이름 검증, 보호 훅의 허용·차단 예시
- `.chezmoiroot`의 `home` 경로와 Ruler 설치 버전 일치
- Linux·Codespaces 테스트의 단독 적용 차단과 임시 홈 격리
- ShellCheck가 있으면 셸 스크립트의 오류 검사
- 홈 Codex·omp 설정 렌더링과 배포 결과
- 반복 가능한 dotfiles update와 dirty source 차단
- 실제 chezmoi로 반복 스크립트 적용 후 검증 성공과 관리 파일 불일치 감지
- 최초 설치·반복 업데이트의 로그, 터미널 입력, 실패 종료 코드 보존
- GitHub project bootstrap과 Doppler `.env` fixture
- 구 공용 스킬 경로·도구별 링크 제거, 링크 대상·도구별 실제 디렉토리 보존과 재실행
- 홈 Ruler 설정과 임시 샘플 지침·스킬을 사용한 실제 CLI 배포, 수동 Git 제외 규칙 보존, 3개 출력 경로의 재적용·제거와 동명 사용자 스킬 보존
- 로컬 Git 원격으로 YAML 스킬의 최초 설치·브랜치 갱신과 실행 권한 보존 확인
- 홈에서 `setup` 실행, 준비 명령 실패 시 Ruler 배포 중단
- 원격 실패 시 기존 배포본 보존, 목록 밖 사용자 스킬 보존
- 홈과 프로젝트의 스킬 목록 일치 및 브랜치 변경 반영
- 대소문자만 다른 진입 파일이 여러 개면 `SKILL.md`를 우선하고 정확한 이름이 없으면 배포 중단
- 진입 파일 누락·디렉터리·빈 교체 파일이 있으면 기존 스킬 원본과 출력 유지, 유효한 교체 파일 허용
- 프로젝트에서 다운로드 경로의 Git 제외 규칙 누락, 직접 추적하는 진입 파일의 빈 내용·심볼릭 링크 감지 시 Ruler 배포 중단

이 검사는 배포 구조를 확인한다. 각 에이전트의 모델 호출, Cursor 자동화,
스킬별 외부 서비스와 전체 실행 흐름을 검증하지 않는다.
`bash tests/local/skills/sync.sh`는 프로젝트와 홈의 YAML 동기화를 검사한다.
Linux 통합 검사에서 uv 설치 명령은 fixture로 대체한다.

외부 API와 repository는 임시 fixture와 가짜 command로 대체하며 실제 사용자
HOME은 변경하지 않는다.

변경분의 공백 검사는 별도로 `git diff --check`를 실행한다. 브랜치명 검사는
pre-push hook과 별도 GitHub Actions workflow가 담당한다.

## 테스트 구조

테스트 케이스는 다음 경로에 둔다.

```text
tests/{environment}/{function}/{name}.sh
```

`tests/run.sh`는 선택한 환경(`local`, `macos`, `linux`, `codespaces`)의 테스트를 경로순으로 각각 새 Bash 프로세스에서 실행한다.
`linux`와 `codespaces`는 이어서 `tests/linux-common/`의 공통 검사를 실행한다.
하나라도 실패하면 해당 명령과 위치를 출력하고 전체 검사 후 0이 아닌 상태로 종료한다.

`tests/lib/`는 공통 helper, `tests/fixtures/`는 fixture를 제공하며 직접 실행되는
테스트 케이스가 아니다. 주 검사 대상은 `home/`의 관리 소스와 배포 결과이며,
설치 진입점인 `install.sh`도 검사한다.
새 테스트는 내부 함수 호출 여부보다 command의 exit
status, 생성된 파일, 렌더링 결과처럼 사용자가 관찰할 수 있는 동작을 확인한다.

chezmoi 적용 검사는 `home/`을 임시 소스로 복사하고 캐시를 임시 HOME 안에 둔다.
일반 검사는 `.chezmoiexternal.toml`을 제외한다. 외부 스킬 동기화 검사는
GitHub 주소가 테스트용 로컬 저장소를 가리키도록 Git을 설정한다. 정적·템플릿 검사는 checkout의
`home/`을 직접 읽기도 한다.

필요한 도구와 패키지를 준비한 뒤에는 테스트를 네트워크 없이 실행할 수 있다.
도구·패키지 설치와 Docker 이미지 빌드는 다운로드를 위해 네트워크가 필요하다.
외부 아카이브와 서비스의 실제 가용성은 별도 검증 대상이다.

## macOS 통합 검사

```sh
make test-macos
```

macOS suite는 임시 HOME에서 다음을 확인한다.

- 최초 chezmoi config의 대화형 필수 입력과 headless 실행 거부
- managed template 렌더링과 apply dry-run
- AI 도구 설정 렌더 결과와 Codex 템플릿·배포 파일의 일치
- cmux, Rectangle, Stats와 Brewfile 관련 설정
- 최소 PATH에서 AI 도구 탐색과 Claude의 CodeGraph MCP 등록
- Homebrew의 전체 Brewfile 동기화, 기존 xcodes 보존과 설치·검사 실패 처리
- egasu 최초 설치와 실패 시 재시도, 기존 앱과 업데이트 설정 보존
- Cloudflare CLI 1회 설치, `cf` 누락 시 재설치와 다른 `cf` 명령 충돌 경고
- Stats 설정 적용 시 실행 기록·인증 정보 보존과 신규 설치 시 과거 기록 미생성
- Stats 설정 가져오기 실패 시 종료한 앱만 다시 열고 종료 코드 유지
- 원격 변경 없는 반복 업데이트에서 macOS 설정 복원, 배경화면 지정과 관련 프로세스 재시작
- Orca 플러그인의 누락 설치, 기존 상태 보존, 앱 연결과 승인·오류 처리
- Orca 상태 훅 등록·보존과 비슷한 이름의 훅 파일 제외
- tokscale 매월 1·4·7·10·13·16·19·22·25·28일 14시 및 dotfiles 매월 1·16일 12시 launchd 계약
- 예약 업데이트 종료 후 LaunchAgent 재등록, 실패 기록과 임시 작업 정리
- state/cache gate가 없는 예약 작업과 tokscale submit wrapper
- project bootstrap과 Doppler 실패가 dotfiles 실패로 전이되지 않는 계약
- Ruler 스킬 원본·호환 링크, 한·영 공통 지침 원본의 배포 내용과 영어판 링크 대상
- Zsh 설정과 렌더된 공통·macOS script의 Bash 문법·ShellCheck

Stats와 egasu 검사는 실제 `defaults` 명령을 임시 plist에만 실행한다.
egasu 설치는 모의 DMG로, 앱 종료는 격리된 테스트 프로세스로 확인한다.

설정 렌더와 command 동작은 fixture에서 검사하므로 실제 사용자 HOME이나 macOS
설정은 변경하지 않는다. Codex 검사는 버전이 아니라 렌더된 설정의 일치와 CLI의
strict config 로딩 성공 여부를 확인한다.

Orca 검사는 가짜 `orca`, `open`, `sleep` 명령을 사용한다. 실제 Homebrew 앱 설치,
GUI 시작, 공식 카탈로그 다운로드와 플러그인 승인은 이 검사에 포함되지 않는다.

## Ubuntu 통합 검사

```sh
make test-linux
```

위 명령은 macOS에서 `tests/linux/Dockerfile`로 Ubuntu 26.04 이미지를 만들고 일반 사용자로 실행한다.
Linux 호스트에서는 현재 checkout의 `home/`을 복사한 임시 소스로 적용과 검증을 수행한다.
두 환경 모두 `tests/linux/chezmoi/apply.sh`나 `tests/codespaces/chezmoi/apply.sh`를 단독 실행하면 홈에 쓰기 전에 중단한다.

검사 범위:

- Ubuntu 26.04와 non-root 실행 조건
- actual `chezmoi apply` 후 스크립트·외부 아카이브를 제외한 관리 파일의 `chezmoi verify`
- macOS 전용 target 제외
- 로그인 셸, 시간대 파일의 경로와 읽기 권한, 기본 편집기 설정
- 작은따옴표를 포함한 이메일로 스크립트 렌더링
- yq 다운로드 검증 실패 시 기존 실행 파일 보존과 임시 파일 정리
- CodeGraph 설치 실패 후 재실행과 사용자 경로 설치
- Zsh 설정과 공통 skills topology
- 렌더된 공통·Linux script의 Bash 문법·ShellCheck

apply 단계의 외부 API와 AI CLI는 fixture command로 대체하므로, 이 suite는 외부
installer나 서비스 가용성을 검증하지 않는다.

Linux 로컬 적용 검사는 HOME·테스트 소스·캐시를 임시 경로에 둔다. 패키지, login shell,
locale, timezone 같은 system baseline은 실제 OS에 적용될 수 있으므로 준비된
Ubuntu 26.04 테스트 환경이나 CI에서 실행한다.

## Codespaces 통합 검사

macOS의 `make test-linux`는 같은 Ubuntu image의 새 container에
`CODESPACES=true`를 주입해 Codespaces suite도 실행한다. 실제 Codespaces에서는
Linux 로컬 경로로 실행한다.

검사 범위:

- GitHub 환경 변수 기반 non-interactive config 생성
- 필수 identity 값 누락 거부
- actual apply와 verify
- login shell과 timezone 변경 제외
- SSH bootstrap, project clone과 Doppler 설정 제외
- macOS desktop target 제외
- Ruler 스킬 복사본·공통 지침 링크와 Zsh 설정

## Docker 격리

Docker build context는 `install.sh`, `home/`, `tests/` allowlist만 사용한다. Git
metadata, `.env` 계열 파일, credential과 private key 패턴은 image에 포함하지
않으며 테스트 image는 non-root `testuser`로 실행한다.

Linux와 Codespaces는 같은 image를 쓰지만 각각 새 container에서 실행하므로 한
suite의 HOME과 시스템 변경이 다른 suite에 남지 않는다. 로컬에는
`dotfiles-test` image와 build cache가 남아 다음 실행에서 재사용된다.

Docker 검사는 Linux/Codespaces apply와 macOS 전용 항목 제외를 확인한다.
macOS Homebrew cask 설치와 Orca GUI·플러그인 동작은 실제 macOS에서 별도로
검증해야 한다. Linux의 headless Orca 실행은 이 검증을 대신하지 못한다.

## GitHub Actions

`.github/workflows/test-dotfiles.yml`은 pull request와 `main` branch push에서
실행된다.
Ubuntu에서 테스트 스크립트도 ShellCheck로 검사한다.

| job | 실행 범위 |
|---|---|
| macOS | `make check`, `make test-macos` |
| Ubuntu 26.04 | `make test`로 공통·Linux 검사 |
| Codespaces | 별도 Ubuntu 26.04 러너에서 `CODESPACES=true`로 `make test-linux` 실행 |

Ubuntu job은 runner에서 직접 실행하며 Docker job은 없다. Docker 경로는 macOS의
`make test-linux`가 담당한다. 브랜치명과 PR 제목 workflow는 별도로 유지한다.

## 필요한 도구

공통 검사는 Bash, Git, chezmoi, jq, yq, Zsh, `script`, Node.js와 `npm ci --ignore-scripts`로 설치한 Ruler를 사용하며 ShellCheck가 있으면 추가 검사를 수행한다.
macOS 통합 검사는 이 도구와 ShellCheck, Codex CLI, Kimi CLI,
macOS 기본 도구인 `expect`, `plutil` 등을 사용한다. Codex와 Kimi CLI는 필수다.
Antigravity와 Kiro CLI는 설치된 경우에만 해당 CLI 검사를 추가한다. macOS에서 Linux 통합
검사를 실행할 때는 실행 중인 Docker daemon이 필요하다. Linux 로컬 통합 검사는
non-root Ubuntu 26.04, chezmoi와 ShellCheck를 전제로 하며, 패키지나 system
baseline 적용이 필요하면 `sudo`를 사용한다.
