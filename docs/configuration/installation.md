# 최초 설치

새 머신에 사용자 설정과 개발 도구를 배포한다. 대상 환경은 [지원 범위](../product/overview.md)를 따른다.
설치 과정은 패키지 다운로드, 홈 파일 배포와 플랫폼별 설정 변경을 수행한다.
기존 머신에서는 먼저 [설정 원본과 적용](management.md)의 로컬 변경 보존 조건을 확인한다.

## 일반 macOS와 Ubuntu

1. 이름, 이메일과 기기명을 준비한다. `name`은 Git 작성자명과 GitHub 사용자명에 함께 쓰이므로 GitHub 사용자명을 입력한다.
2. 대화형 터미널에서 다음 명령 중 하나를 실행한다. chezmoi가 이미 설치돼 있으면 첫 번째 명령을 사용한다.

```sh
chezmoi init --apply kimchanhyung98
```

```sh
curl -fsSL https://raw.githubusercontent.com/kimchanhyung98/dotfiles/main/install.sh | bash
```

3. 프롬프트에 `name`, `email`, `deviceName`을 입력한다. 빈 값과 공백만 있는 값은 거부된다.
4. 설치 출력에 나온 로그인·권한 요청을 처리한다. 프로젝트 환경 파일 준비에 실패했다면 [비밀과 환경 변수](../projects/secrets.md)의 재시도 절차를 따른다.
5. 터미널을 다시 열고 `dotfiles-doctor`를 실행한다. 실패 항목과 선택 항목의 구분은 [진단과 로그](../operations/diagnostics.md)를 따른다.

bootstrap은 chezmoi가 없으면 `~/.local/bin`에 설치한다.
`curl | bash`로 실행해도 `/dev/tty`를 설정 입력에 연결한다. 제어 터미널이 없으면 일반 머신의 bootstrap을 중단한다.
직접 실행한 최초 `chezmoi init`도 필수 데이터가 없으면 대화형 입력을 요구한다.

설치 중 macOS 시스템 설정과 Dock·Finder가 다시 적용된다.
Ubuntu에서는 패키지 설치에 관리자 권한이 필요할 수 있다.
필수 단계 실패 시 전체 설치는 실패 상태로 끝나며, 완료한 작업 전체를 자동으로 되돌리지는 않는다.
로컬 문제를 해결한 뒤에는 같은 설치 명령을 다시 실행한다.
초기화 후 원격 변경이 필요하면 [운영체제별 수동 갱신 절차](../operations/updates.md#수동-갱신)를 따른다.
macOS에서 `dotfiles-update` 배포 전에 설치가 중단됐다면 `PATH="$HOME/.local/bin:$PATH" chezmoi update`로 원격 변경을 적용한다.

## GitHub Codespaces

GitHub의 dotfiles 설치 기능에서 이 저장소를 지정한다.
Ubuntu 환경에서 `CODESPACES=true`가 있으면 bootstrap이 비대화형으로 실행된다.
최초 config에는 다음 환경 변수가 필요하다.

| 환경 변수 | 저장되는 값 |
|---|---|
| `GITHUB_USER` | `name` |
| `GIT_COMMITTER_EMAIL` | `email` |
| `CODESPACE_NAME` | `deviceName` |

필수 변수가 없으면 config 생성을 중단한다. 값이 저장된 뒤에는 기존 데이터를 재사용한다.
Codespaces에서는 프로젝트 복제와 환경 파일 준비를 건너뛰며, 컨테이너의 로그인 셸·로케일·시간대와 GitHub 인증을 유지한다.

## 설치 후 별도 준비

설정 배포는 외부 계정 로그인을 대신하지 않는다.
사용할 에이전트와 앱에서 로그인하고, [사용량 제출](../operations/usage.md)이 필요하면 제출용 로그인을 완료한다.
macOS의 JetBrains Toolbox와 Raycast는 설치 후 안내만 출력하며 자동 설치하지 않는다.
앱 확장의 승인 대기는 [도구 연동](../agents/integrations.md)에서 다룬다.

`install.sh`는 실행 로그를 남긴다. 직접 실행한 `chezmoi init --apply`는 같은 로그 래퍼를 거치지 않는다.
로그 경로와 실패 확인 방법은 [진단과 로그](../operations/diagnostics.md)에 있다.

## 구현 근거

- [bootstrap](../../install.sh), [필수 입력과 config 생성](../../home/.chezmoi.toml.tmpl)
- [수동 설치 안내](../../home/.chezmoiscripts/darwin/run_once_after_99-manual-install.sh.tmpl)
- [일반 머신 입력 검사](../../tests/macos/bootstrap/config.sh), [Codespaces 입력 검사](../../tests/codespaces/bootstrap/config.sh)
