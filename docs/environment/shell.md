# 셸과 명령 실행

대화형 셸에서 경로, 편집기, 명령 기록과 도구 통합을 일관되게 준비한다.
`~/.zshrc`는 설정을 직접 모으지 않고 `~/.config/zsh`의 모듈을 정해진 순서로 읽는다.
읽을 수 없는 모듈은 건너뛴다.

## 초기화 순서

| 모듈 | 역할 |
|---|---|
| `00-core.zsh` | 기록 10,000개, 셸 간 기록 공유, 중복·공백 시작 명령의 기록 규칙, Emacs 편집 키 |
| `10-env.zsh` | 미설정된 `LANG`, `EDITOR`, `VISUAL`의 기본값 |
| `20-path.zsh` | Homebrew 환경과 사용자 실행 경로 |
| `30-plugins.zsh` | Oh My Zsh, Git, 자동 제안과 구문 강조 |
| `40-tools.zsh` | direnv, mise, fzf, Bun, zoxide와 Kimi 실행 경로 |
| `50-aliases.zsh` | 파일 탐색과 Git 단축 명령 |
| `60-secrets.zsh` | 로컬 전용 환경 변수 파일 로드 |

`LANG`이 없으면 설치된 로케일 중 `en_US.UTF-8`, `C.UTF-8` 순으로 선택한다.
편집기 기본값은 `vim`이며 기존 `EDITOR`·`VISUAL` 값을 유지한다.
Oh My Zsh가 없으면 경고를 출력하고 플러그인 없이 셸을 계속 시작한다.

## 실행 경로

macOS에서는 Homebrew `shellenv`를 중복 로드하지 않는다.
로그인 셸에서는 `~/.local/bin`, Homebrew, 기존 경로 순으로 정리해 시스템의 `path_helper`가 바꾼 순서를 복원한다.
비로그인 하위 셸은 부모가 넘긴 경로 순서를 유지한다. `~/.local/bin`이 없을 때만 앞에 추가한다.

Bun이 설치돼 있으면 `~/.bun/bin`을 앞에 추가한다.
Kimi의 기본 설치 경로 `~/.kimi-code/bin`은 뒤에 추가해 함께 설치된 검색 도구가 시스템 도구를 가리지 않게 한다.
`KIMI_NO_MODIFY_PATH=1`로 설치기가 관리 중인 셸 파일을 다시 수정하지 않도록 한다.
대화형 `brew`는 별도 래퍼 없이 Homebrew를 직접 실행한다.
macOS에서는 Cloudflare CLI 설치 스크립트를 처음 적용하거나 스크립트 내용이 바뀔 때 `cf`와 `cloudflare`를 확인한다.
둘 중 하나가 없으면 설치하고, `cf`가 다른 프로그램을 가리키면 `cloudflare` 명령을 사용하도록 안내한다.

## 로그인 환경

일반 Ubuntu에서는 기본 로그인 셸을 Zsh로 바꾸고 `en_US.UTF-8` 로케일과 `Asia/Seoul` 시간대 설정을 시도한다.
변경 권한이나 `/etc/shells` 등록 조건이 맞지 않으면 경고와 수동 명령을 출력한다.
Codespaces에서는 이 시스템 변경을 건너뛴다.

Linux의 공통 시스템 단계는 `~/.profile`에 편집기와 `~/.local/bin` 경로를 중복 없이 추가한다.
대화형 셸 모듈과 별도이므로 셸을 거치지 않는 예약 작업은 필요한 환경 변수를 자체 설정한다.

## 파일 확인과 편집

`bat`은 줄 번호·헤더·테두리·페이징 없이 구문 강조만 사용한다.
Vim은 UTF-8, 줄 번호, 네 칸 들여쓰기와 공백 확장을 기본으로 한다.
검색은 대소문자를 기본적으로 구분하지 않고 대문자가 있는 패턴은 구분한다.
swap·backup 파일 생성은 꺼져 있다.

프로젝트별 환경 변수 로딩은 direnv가 설치돼 있을 때 연결한다.
개인 비밀 파일의 위치와 저장 기준은 [비밀과 환경 변수](../projects/secrets.md)를 따른다.

## 구현 근거

- [셸 진입점](../../home/dot_zshrc.tmpl), [모듈 원본](../../home/dot_config/zsh/)
- [Ubuntu 로그인 환경](../../home/.chezmoiscripts/linux/run_onchange_02-shell-baseline.sh.tmpl), [프로필 설정](../../home/.chezmoiscripts/linux/run_onchange_05-system-baseline.sh.tmpl)
- [파일 뷰어](../../home/dot_config/bat/config), [편집기](../../home/dot_vimrc)
