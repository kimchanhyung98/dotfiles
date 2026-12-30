# 터미널과 작업 공간

명령을 읽는 화면과 여러 작업을 전환하는 공간을 구성한다.
터미널 표현은 공통 설정으로 관리하고, 작업 공간·알림·앱 단축키는 해당 앱 설정에 둔다.

## 관리 경계

| 기능 | 구현·설정 | 범위 |
|---|---|---|
| 글꼴·색상·여백·셸 통합 | Ghostty `~/.config/ghostty/config` | 공통 배포. macOS 전용 키는 템플릿으로 분기 |
| 작업 공간·자동 명명·소켓 제어 | cmux `~/.config/cmux/cmux.json` | macOS에서 배포 |
| 작업 파일 확인과 문서 편집 확장 | Orca 플러그인 | macOS에서 누락된 확장 설치 |
| 터미널 앱 설치 | Brewfile의 Ghostty·cmux·Orca·iTerm2, CLI의 tmux | 설치와 설정 배포는 별개 |

Linux에는 공통 터미널 표현 파일을 배포하지만 Ghostty 앱 설치는 포함하지 않는다.
iTerm2·tmux의 사용자 설정 파일은 이 저장소에서 배포하지 않는다.
Orca의 프로필 DB와 일반 앱 설정도 관리하지 않는다. 확장 동작은 [도구 연동](../agents/integrations.md)에 있다.

## 화면과 입력

| 항목 | 선언한 값 |
|---|---|
| 글꼴 | `D2Coding`, `font-size = 13.5`, `adjust-cell-height = 1` |
| 색상 | `Gruvbox Dark` |
| 여백 | 좌우 8, 상하 4, 균등 분배 |
| 배경 | 불투명도 `0.8`, 블러 `20` |
| 분할 영역 | 비활성 불투명도 `0.65`, 구분선 `#504945` |
| 입력·종료 | 붙여넣기 보호와 닫기 확인 활성화 |
| 셸 | Zsh 통합, `scrollback-limit-lines = 10000` |
| macOS 키 | Option을 Alt로 전달, 글꼴 두께 보정 |

cmux의 작업 탭과 겹치지 않도록 `window-show-tab-bar = never`를 선언한다.
Option을 이용한 문자 입력은 Alt 전달 설정의 영향을 받는다.

cmux는 Ghostty 설정을 읽는다. 글꼴이나 테마를 바꾸는 원본은 앱별 작업 공간 파일이 아니라 공통 터미널 설정이다.
Ghostty의 macOS Application Support 설정은 XDG 설정 뒤에 읽혀 값을 덮어쓸 수 있다.
이 저장소는 `~/.config/ghostty/config`만 관리한다. 경로와 리로드 조건은 [Ghostty 설정](https://ghostty.org/docs/config)에 따른다.

## 작업 공간 자동화

| 기능 | cmux 선언 |
|---|---|
| 로컬 자동화 연결 | `automation.socketControlMode = allowAll` |
| 에이전트 통합 | `automation.claudeCodeIntegration = true` |
| 대화 기반 자동 명명 | `workspaceAutoNaming = true`, `autoNamingAgent = claude` |
| 유휴 작업 자원 회수 | `terminal.agentHibernation.enabled = true` |
| 단축키 충돌 방지 | 원본에 나열된 앱 단축키 13개의 첫 바인딩 비움 |

전역 JSON에 선언한 앱 설정은 Settings UI 값보다 우선한다.
프로젝트의 `.cmux/cmux.json`은 작업 명령·액션·알림 훅을 정할 수 있지만 전역 앱 환경설정을 바꾸지는 않는다.
배포 뒤 `cmux reload-config` 또는 `Cmd+Shift+,`로 다시 읽는다. [cmux 설정 규칙](https://cmux.com/docs/configuration)

`allowAll`은 비밀번호 확인 없이 로컬 소켓 접근을 허용한다.
소켓 파일 권한은 `0666`이며 실제 접근에는 상위 디렉터리 권한도 영향을 준다. [소켓 모드 구현](https://github.com/manaflow-ai/cmux/blob/main/Packages/macOS/CmuxSettings/Sources/CmuxSettings/SocketControl/SocketControlMode%2BSocketControl.swift)
자동 명명은 대화에서 만든 제목을 작업 공간에 표시하므로 UI에 남는 이름에도 대화 내용이 반영된다.

## 복원 범위

작업 공간 복원은 창 배치와 작업 디렉터리 복원이다.
지원 에이전트는 세션 ID가 수집되고 자동 재개가 켜져 있으면 자체 재개 명령으로 돌아올 수 있다.
일반 개발 서버나 임의 프로세스의 메모리 상태까지 복원하지 않는다. [세션 복원](https://cmux.com/docs/session-restore)

유휴 에이전트 종료·재개에는 복원 가능한 세션, 백그라운드 상태와 앱의 유휴 판단이 필요하다.
설정을 켠 것만으로 모든 프로세스를 일시 중지했다가 복구하는 기능은 아니다.
이 저장소는 세션 스냅샷이나 작업 기록을 배포하지 않는다.

## 구현 근거

- [터미널 표현 원본](../../home/dot_config/ghostty/config.tmpl), [작업 공간 원본](../../home/dot_config/cmux/cmux.json.tmpl)
- [Ghostty·cmux 설정 검사](../../tests/macos/config/terminal.sh)
