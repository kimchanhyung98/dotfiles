# 진단과 로그

설치 상태, 설정 일치와 실제 서비스 동작은 서로 다른 확인 대상이다.
진단 명령은 필요한 파일·명령의 존재를 확인하고, 검증 명령은 배포 파일을 원본과 비교한다.

## 상태 확인

| 명령 | 확인하는 것 | 확인하지 않는 것 |
|---|---|---|
| `dotfiles-doctor` | OS, 명령·설정 존재, 일부 버전·플러그인 선언, 지침·스킬 링크 | 로그인 유효성, 모델 호출, 모든 앱 기능 |
| `chezmoi diff` | 현재 소스와 홈 배포 상태의 차이 | 외부 서비스 성공 여부 |
| `chezmoi verify --exclude=scripts` | 스크립트를 제외한 관리 대상 일치 | GUI 표시와 실행 중인 앱의 메모리 상태 |
| `make check` | 개발용 정적·격리 검사 | 실제 사용자 홈의 설치 완료 여부 |

doctor에서 필수 항목이 실패하면 종료 코드 1을 반환한다.
Claude·Codex·Doppler, 핵심 셸 도구와 관리 파일·링크는 필수 검사에 포함된다.
Copilot·CodeGraph·Antigravity·Hermes·Kimi·Kiro CLI·omp와 언어 런타임은 선택 명령 검사다.
선택 CLI와 별개로 그 도구의 관리 설정이나 공통 지침 링크는 필수 파일 검사일 수 있다.

doctor는 존재·선언 중심 검사이므로 성공해도 외부 계정 인증을 보장하지 않는다.
정확한 필수·선택 구분은 [진단 명령 원본](../../home/dot_local/bin/executable_dotfiles-doctor)을 따른다.

## 실행 로그

로그 루트는 `${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/logs`다.

| 파일 | 기록 범위 |
|---|---|
| `install-YYYYmmdd-HHMMSS-PID.log` | `install.sh` 실행 |
| `update-YYYYmmdd-HHMMSS-PID.log` | 수동·예약 `dotfiles-update` 실행 |
| `launchd-reload-YYYYmmdd-HHMMSS-PID.log` | 예약 갱신 뒤 독립 작업의 LaunchAgent 재등록 |

설치·갱신 로그는 stdout과 stderr를 합쳐 콘솔과 파일에 기록한다.
시작·종료 시각과 종료 코드를 남기며 새 파일 권한은 `0600`이다.
HUP·INT·TERM으로 중단되면 각각 129·130·143으로 종료한다.
직접 실행한 chezmoi 명령과 개별 사용량 제출은 이 로그 래퍼를 거치지 않는다.

주 갱신의 종료 코드에는 뒤이어 실행되는 독립 재등록 결과가 포함되지 않는다.
자동 로그 보존 기간이나 정기 삭제 작업은 정의돼 있지 않다.
외부 명령 출력도 기록되므로 공유할 때는 내용에 비밀이 포함됐는지 확인한다.

## 실패별 확인 위치

| 증상 | 확인할 내용 | 다음 작업 |
|---|---|---|
| 최초 설정이 터미널을 요구함 | 일반 머신의 제어 터미널과 필수 입력 | 대화형 터미널에서 설치 재실행 |
| 자동 갱신이 소스 변경으로 중단됨 | 실제 소스 저장소의 Git 상태 | 필요한 변경을 보존·정리한 뒤 재실행 |
| Brewfile 검사 실패 | 누락 패키지와 tap·설치 오류 | 원인을 해결하고 다시 적용 |
| 원본 이전 충돌 | 기존 `.skills`·`.ruler/skills`, `AGENTS.md`·`.ruler/AGENTS.md` | 두 원본을 검토해 유지할 내용을 정리 |
| 스킬 갱신 실패 | Git 캐시, YAML 경로, yq·uv와 `setup` 출력 | 실패 원인을 해결하고 동기화 재실행 |
| 일부 프로젝트가 없음 | 조회 범위와 실패 목록 | [저장소 준비](../projects/repositories.md) 명령 재실행 |
| 환경 파일이 없음 | 기존 경로, 로그인, `unmatched` 집계 | [환경 파일 준비](../projects/secrets.md) 확인 |
| 앱 확장 승인 대기 | CLI가 출력한 요청 권한 | 승인 명령 확인 후 다시 적용 |
| 사용량 제출 인증 실패 | 제출용 로그인과 `bunx` | [사용량 제출](usage.md) 로그인 갱신 |

재시도는 실패한 기능의 명령으로 수행한다.
전체 chezmoi 상태를 초기화해 모든 초기 설치를 다시 실행하는 방식은 일반 복구 절차로 사용하지 않는다.
개발 검사의 실행 환경과 한계는 [테스트 문서](../../tests/README.md)에 있다.

## 구현 근거

- [설치 로그](../../install.sh), [갱신 로그](../../home/dot_local/bin/executable_dotfiles-update)
- [설치·종료 코드 검사](../../tests/local/operations/install.sh), [재등록 검사](../../tests/macos/launchd/reload.sh)
