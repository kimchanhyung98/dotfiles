# 갱신과 예약 실행

저장소의 변경을 실행 환경에 반영하고 적용 결과를 확인한다.
macOS에는 로그와 사전 검사를 포함한 갱신 명령을 배포하며, Linux에는 별도 예약 작업을 만들지 않는다.

## 수동 갱신

관리 파일의 로컬 변경을 유지해야 한다면 먼저 원본에 반영한다.
`dotfiles-update`는 홈의 관리 파일을 원본 상태로 강제 적용한다.

macOS에서는 다음 순서로 실행한다.

```sh
chezmoi diff
dotfiles-update
```

명령은 아래 순서로 처리한다.

1. 현재 chezmoi 소스의 Git 상태를 확인한다. Git이 보고하는 로컬 변경이 있으면 중단한다.
2. `chezmoi update --no-tty --force`로 원격 변경을 받아 적용한다.
3. `chezmoi verify --exclude=scripts`로 관리 대상의 일치를 확인한다.

스크립트 실패는 적용 단계에서 처리한다. 검증에서 스크립트를 제외하는 것은 실행 오류를 무시한다는 뜻이 아니다.
이 명령은 앱이 실행 중 관리 파일에 추가한 로컬 값도 덮어쓸 수 있다.
계정 인증·세션 전체를 백업하거나 모든 변경을 되돌리는 기능은 없다.

Linux에서는 `chezmoi diff`, `chezmoi update`, `chezmoi verify --exclude=scripts`를 직접 실행한다.
이 경로에는 `dotfiles-update`의 사전 Git 검사·강제 적용·실행 로그 래퍼가 없다.
원격 변경 없이 현재 원본만 적용하려면 `chezmoi apply`를 사용한다.

## 갱신되는 항목

| 항목 | 반영 조건 |
|---|---|
| 관리 파일·링크 | 현재 원본과 템플릿 결과 적용 |
| macOS 시스템 설정 | 매 적용 후 다시 설정하고 관련 프로세스 재시작 |
| 홈 외부 스킬 | 매 적용 후 브랜치는 최신 커밋을 받고 고정 커밋은 캐시에 없을 때만 받아 배포 |
| 패키지·앱 설정·예약 등록 | 관련 `run_onchange_` 내용이 바뀔 때 |
| 초기 설치 단계 | 성공한 적 없는 `run_once_` 내용일 때 |
| 이 프로젝트의 개발용 스킬 | 홈 갱신과 별개. 프로젝트 동기화 명령으로 갱신 |

프로젝트 복제·환경 파일 준비를 예약 실행에서 매번 다시 호출하지 않는다.
초기 단계의 재실행 조건은 [설정 원본과 적용](../configuration/management.md)을 따른다.

## macOS 예약

| 작업 | LaunchAgent | 달력 조건 |
|---|---|---|
| 설정 갱신 | `dev.dotfiles.update` | 매월 1일·16일 12:00 |
| 사용량 제출 | `ai.tokscale.submit` | 매월 1·4·7·10·13·16·19·22·25·28일 14:00 |

두 작업은 사용자 GUI 세션의 LaunchAgent로 각각 등록한다.
`RunAtLoad = false`이므로 등록 자체가 작업 실행을 요청하지는 않는다.
달력 기준은 시스템 시간대다. 한국 시각 운영은 시스템 시간대가 `Asia/Seoul`인 경우를 기준으로 한다.
작업에 전달하는 `TZ` 환경 변수만으로 시스템 예약 시간대가 바뀌지는 않는다.

성공·실패 시각을 저장해 다음 날짜를 계산하지 않는다.
사용량 제출은 지정된 날짜 목록이므로 월 경계까지 항상 3일 간격인 것은 아니다.
실패해도 다음 달력 조건은 유지된다.

## 예약 등록 변경

등록 스크립트는 plist 문법과 실행 파일을 확인한 뒤 기존 작업을 내리고 다시 등록한다.
일반 적용과 수동 갱신에서는 즉시 재등록한다.

예약 갱신이 자기 LaunchAgent를 갱신하는 경우에는 주 작업을 종료시키지 않도록 독립 작업으로 넘긴다.
독립 작업은 주 갱신 프로세스가 끝날 때까지 기다렸다가 재등록한다.
재등록 성공 시 임시 스크립트와 작업을 제거하고, 실패 시 재시도할 수 있도록 유지한다.
주 갱신 성공과 이후 재등록 성공은 별도 결과이므로 [진단 로그](diagnostics.md)를 함께 확인한다.

## 구현 근거

- [갱신 명령](../../home/dot_local/bin/executable_dotfiles-update), [갱신 검사](../../tests/local/operations/dotfiles-update.sh)
- [갱신 일정](../../home/Library/LaunchAgents/dev.dotfiles.update.plist.tmpl), [등록·재등록](../../home/.chezmoiscripts/darwin/run_onchange_after_08-dotfiles-update-launchd.sh.tmpl)
- [사용량 일정](../../home/Library/LaunchAgents/ai.tokscale.submit.plist.tmpl), [재등록 검사](../../tests/macos/launchd/reload.sh)
