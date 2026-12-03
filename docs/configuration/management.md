# 설정 원본과 적용

설정은 저장소의 원본, 홈에 배포한 파일, 도구가 실행 중 만드는 데이터로 나눈다.
어느 파일을 수정해야 다음 갱신에도 변경이 남는지는 이 구분에 따라 결정된다.

## 원본과 배포 파일

저장소의 `.chezmoiroot`는 배포 원본을 `home/`으로 지정한다.
루트의 개발 설정과 `docs/`는 홈에 배포되지 않는다. 최소 chezmoi 버전은 `.chezmoiversion`에서 정한다.

| 원본 표기 | 배포 의미 | 예 |
|---|---|---|
| `dot_` | 이름 앞의 `.` | `home/dot_gitconfig.tmpl` → `~/.gitconfig` |
| `.tmpl` | 머신 데이터로 렌더링 | `home/dot_zshrc.tmpl` → `~/.zshrc` |
| `executable_` | 실행 권한 추가 | `home/dot_local/bin/executable_skills-sync` → `~/.local/bin/skills-sync` |
| `private_` | 그룹·다른 사용자 권한 제거 | `private_settings.json.tmpl` → 사용자 전용 설정 파일 |
| `symlink_` | 파일 내용의 경로로 링크 생성 | `home/symlink_dot_skills` → `~/.skills` |

세부 속성은 [chezmoi 원본 속성](https://www.chezmoi.io/reference/source-state-attributes/)을 따른다.

| 데이터 종류 | 수정·보존 기준 |
|---|---|
| 관리 설정 | `home/`의 대응 원본을 수정한다. 일반 템플릿 배포는 로컬 추가 값을 자동 병합하지 않는다. |
| 지침·스킬 생성 결과 | `.ruler/` 원본을 수정한 뒤 다시 생성한다. 홈과 프로젝트의 원본은 별개다. |
| 앱에 가져오는 설정 | 배포 파일을 스크립트가 앱 저장소에 반영한다. 보존 규칙은 [데스크톱](../environment/desktop.md)과 [사용량 관리](../operations/usage.md)를 따른다. |
| 로컬 데이터 | 인증·세션·캐시·개인 비밀은 도구나 사용자가 소유한다. 저장소에 추가하지 않는다. |

## 머신별 데이터

최초 입력과 감지 결과는 기본적으로 `~/.config/chezmoi/chezmoi.toml`에 저장한다.

| 값 | 쓰임 |
|---|---|
| `name` | Git 작성자명, 최초 공개 저장소 조회 계정 |
| `email` | Git 작성자 이메일, SSH 키 생성 안내 |
| `deviceName` | 사용량 제출의 기기 식별자 |
| `hostname` | macOS에서는 `scutil` 결과 우선, 실패하면 chezmoi 호스트명 |
| `isAppleSilicon` | macOS ARM64 여부 |
| `homebrewPrefix` | macOS에서는 `brew --prefix` 결과 우선. 없으면 ARM64 `/opt/homebrew`, 그 밖에는 `/usr/local` |

운영체제와 아키텍처는 `.chezmoi.os`, `.chezmoi.arch`로 분기한다.
환경별 제외 목록은 [`.chezmoiignore`](../../home/.chezmoiignore)에 있다.
Linux에는 데스크톱 앱 설정, LaunchAgent와 `dotfiles-update`를 배포하지 않는다.
터미널 표현 설정과 공통 셸·에이전트 설정은 배포한다.

## 적용 시점

| 실행 조건 | 의미 | 이 저장소의 예 |
|---|---|---|
| `run_once_` | 렌더링된 내용이 성공적으로 실행된 적 없을 때 실행 | 초기 패키지 준비, 기존 원본 이전, 프로젝트 준비 |
| `run_onchange_` | 같은 이름으로 마지막에 성공한 내용과 다르면 실행 | 패키지 목록, 앱 설정, 예약 등록 |
| 일반 `run_` | 적용할 때마다 실행 | macOS 시스템 설정, 홈 스킬 동기화 |

`before_`는 파일 배포 전, `after_`는 배포 후다.
나머지 스크립트는 관리 대상 적용 순서에서 실행한다.
숫자 접두사만으로 공통 디렉터리와 OS 하위 디렉터리 사이의 전역 실행 순서를 판단하지 않는다.
패키지나 plist의 내용이 실행 조건에 영향을 줘야 하는 스크립트는 해당 원본의 해시를 템플릿에 포함한다.

실패한 스크립트는 성공 이력으로 기록되지 않아 다음 적용에서 다시 실행 대상이 된다.
단, 프로젝트 준비처럼 실패를 경고로 바꾸고 성공 종료하는 단계는 사용자가 별도로 재시도해야 한다.

## 변경 확인과 적용 명령

다음 명령은 현재 chezmoi 소스를 기준으로 한다.

| 명령 | 범위 |
|---|---|
| `chezmoi source-path` | 현재 배포 원본 위치 확인 |
| `chezmoi diff` | 원본과 현재 홈의 차이 확인 |
| `chezmoi apply` | 파일과 실행 대상 스크립트 적용 |
| `chezmoi verify --exclude=scripts` | 스크립트 상태를 제외한 관리 대상 일치 확인 |

이 checkout이 현재 chezmoi 소스가 아니라면 저장소 루트에서 `chezmoi --source "$PWD/home" diff`로 비교한다.
개별 파일만 비교할 때는 뒤에 대상 경로를 지정한다.
`chezmoi cat ~/.codex/config.toml` 같은 조회는 템플릿 결과를 확인하며 스킬 설치 스크립트를 실행하지 않는다.

적용 전에 로컬 MCP, 플러그인, 프로젝트 신뢰와 훅 설정을 확인한다.
관리 파일에 포함된 로컬 값은 적용 시 사라질 수 있다. 유지할 비밀 없는 공통 설정은 원본에 반영한다.
인증이나 머신별 실행 데이터는 해당 도구의 로컬 저장소에 둔다.

## 제거와 기존 머신 전환

[`.chezmoiremove`](../../home/.chezmoiremove)는 나열된 경로가 없는 상태를 계속 유지한다.
현재 목록에는 구형 에이전트 설정·스킬 경로, 이전 예약 작업·시각 파일과 과거 설치 명령이 포함된다.
한 번 실행한 삭제의 기록으로 사용하지 않는다.

- 배포 전 스크립트는 구 공용 스킬 경로와 도구별 스킬 링크를 정리한다.
- 지침과 외부 스킬은 현재 저장소 원본·YAML 목록을 기준으로 다시 배포한다.
- 정리 범위는 [공통 지침](../agents/instructions.md)과 [스킬 배포](../agents/skills.md)를 따른다.

## 구현 근거

- [원본 루트](../../.chezmoiroot), [최소 버전](../../.chezmoiversion), [데이터 생성](../../home/.chezmoi.toml.tmpl)
- [적용 스크립트](../../home/.chezmoiscripts/), [강제 갱신과 검증](../../home/dot_local/bin/executable_dotfiles-update)
