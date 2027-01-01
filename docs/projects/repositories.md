# 저장소와 버전 관리

새 머신에서 작업할 저장소를 준비하고 공통 Git 동작을 설정한다.
현재 저장소 공급원은 GitHub의 개인 계정 공개 저장소다.

## 저장소 선택

`projects-bootstrap`은 사용자 조회와 저장소 목록 조회에 인증 없는 GitHub REST API를 사용한다.
개인 계정만 허용하며 조직 계정은 오류로 처리한다.
이름순으로 첫 페이지의 최대 100개 저장소를 조회한 뒤 공개·비보관 저장소를 선택한다.
fork는 포함하고, 다음 페이지는 조회하지 않는다.

기본 대상은 `~/Documents/GitHub/<저장소명>`이다.
`PROJECTS_ROOT`로 복제 경로를 바꿨다면 수동 재시도 때도 같은 값을 지정한다.

| 대상 상태 | 동작 |
|---|---|
| 경로 없음 | API가 제공한 `clone_url`로 복제 |
| `.git` 디렉터리 또는 파일 존재 | 기존 저장소 유지. pull·reset·브랜치 전환 없음 |
| Git 저장소가 아닌 경로 존재 | 덮어쓰지 않고 해당 항목 실패 기록 |
| 일부 복제 실패 | 성공한 저장소를 유지하고 실패 목록 출력 |

복제 시도 중 성공이 하나라도 있으면 일부 실패를 경고로 처리하고 종료 코드 0을 반환한다.
시도한 복제가 모두 실패하면 1을 반환한다.
계정·API 조회 실패도 1, 잘못된 명령 인자는 2다.
선택된 저장소가 없거나 모두 기존 저장소면 성공 종료한다.

## 실행 입구

| 명령 | 결과 |
|---|---|
| `projects-bootstrap --dry-run GITHUB_NAME` | 실제 API를 조회해 예정된 복제 대상 표시 |
| `projects-bootstrap GITHUB_NAME` | 누락된 저장소 복제 |
| `projects-doppler-sync` | 복제와 별개로 누락된 개발용 환경 파일 준비 |

`GITHUB_NAME`에는 개인 계정의 사용자명을 넣는다.
dry-run도 API·네트워크가 필요하지만 저장소 디렉터리를 만들거나 복제하지 않는다.
환경 파일 규칙은 [비밀과 환경 변수](secrets.md)에 있다.

## 최초 설치와 재시도

일반 머신의 최초 적용 후 스크립트가 `name`을 계정으로 사용해 복제를 실행한다.
복제 명령이 성공하면 환경 파일 준비를 이어서 실행한다.
이 래퍼는 명령 누락·실패를 경고로 바꾸고 성공 종료하므로 dotfiles의 핵심 설치를 중단하지 않는다.
실패 뒤에는 위 명령으로 해당 단계만 수동 재시도한다.

Codespaces에서는 두 단계를 모두 건너뛴다.
예약 갱신은 프로젝트 준비 명령을 별도로 호출하지 않는다.
단, 최초 적용 스크립트의 렌더링 내용이 새로 바뀌면 chezmoi의 `run_once_` 규칙에 따라 다시 실행 대상이 될 수 있다.

## Git 기본값

| 설정 | 값 |
|---|---|
| 작성자 | 머신 데이터의 `name`, `email` |
| 기본 브랜치 | `main` |
| 편집기·줄바꿈 | `vim`, `core.autocrlf = input` |
| pull | merge 방식 |
| push | 현재 브랜치, upstream 자동 설정 |
| 충돌 표시 | `diff3` |
| fetch | 제거된 원격 브랜치 참조 정리 |
| 공통 제외 | `~/.gitignore_global` |

예약 갱신은 `~/.gitconfig`를 덮어쓴다.
공통 설정과 겹치지 않는 기기별 설정은 `${XDG_CONFIG_HOME:-$HOME/.config}/git/config`에 둔다.
셸에서만 `XDG_CONFIG_HOME`을 지정했다면 예약 갱신과 공유할 설정은 기본 경로 `~/.config/git/config`에서도 읽을 수 있게 한다.

macOS 사전 단계와 일반 Ubuntu의 Git 단계는 GitHub SSH host key를 준비한다.
등록할 키는 스크립트에 지정된 지문과 비교한다. 계정의 개인 SSH 키를 생성하거나 GitHub에 등록하는 작업은 수행하지 않는다.
Codespaces는 제공된 저장소 인증을 유지한다.

## 구현 근거

- [저장소 준비 명령](../../home/dot_local/bin/executable_projects-bootstrap), [최초 적용 연결](../../home/.chezmoiscripts/run_once_after_90-projects-bootstrap.sh.tmpl)
- [Git 설정](../../home/dot_gitconfig.tmpl), [공통 제외 규칙](../../home/dot_gitignore_global)
- [Linux SSH 준비](../../home/.chezmoiscripts/linux/run_onchange_03-git-baseline.sh.tmpl), [복제 검사](../../tests/local/projects/bootstrap.sh)
