# 사용량 확인과 제출

AI 사용량을 화면에서 확인하는 기능과 외부 집계 서비스에 제출하는 기능을 따로 준비한다.
표시 앱을 설치했다고 제출 인증까지 완료되지는 않는다.
현재 두 기능은 macOS에 배포한다.

## 사용량 표시

macOS에서 `/Applications/egasu.app`이 없으면 [egasu 최신 정식 릴리스](https://github.com/kimchanhyung98/egasu/releases/latest)의 DMG를 받는다.
GitHub 로그인 없이 내려받으며 앱의 서명, 번들 ID와 실행 파일을 확인한 뒤 설치한다.
설치에 실패하면 원인을 해결한 뒤 `chezmoi apply`로 다시 시도한다.
같은 번들 ID(`com.kimchanhyung98.openusage`)의 `OpenUsage.app`이 있으면 추가 설치를 생략하고 기존 앱의 인앱 업데이트로 전환한다.

`~/.config/egasu/egasu.plist`의 표시 설정은 기존 설정과 호환되는 `com.kimchanhyung98.openusage` 도메인에 적용한다.
`egasu.app`이 설치돼 있으면 설정 적용 후 해당 앱을 연다.
업데이트와 베타 채널 설정은 앱에서 관리한다.

| 설정 영역 | 선언한 기준 |
|---|---|
| 표현 | 시스템 테마, 사용량 기준 표시, 사용 속도 표시선 |
| 시간 | 24시간, 절대 리셋 시각 |
| 표시 대상 | 활성 프로바이더, 지표 순서·확장 상태, 메뉴 막대 고정 |
| 요약 | 오늘의 토큰 기준 |

앱 계정과 실제 사용량 수집 데이터는 이 plist 배포로 복제하지 않는다.
로컬 인증 파일도 저장되는 `~/.config/egasu` 디렉터리는 `700`으로 유지한다.
표시할 지표의 전체 목록은 [설정 원본](../../home/dot_config/private_egasu/egasu.plist)을 따른다.

## 사용량 제출

제출 작업은 `bunx tokscale@latest`를 사용한다.
초기 로그인은 사용자가 터미널에서 실행한다.

```sh
bunx tokscale@latest login
```

예약 실행의 기본 인증 경로는 `~/.config/tokscale/credentials.json`이다.
`TOKSCALE_API_TOKEN`도 읽을 수 있지만 대화형 셸에만 설정한 값은 LaunchAgent에 자동 전달되지 않는다.
기기명은 머신 데이터의 `deviceName`을 `TOKSCALE_DEVICE_NAME`으로 넘긴다.

래퍼는 다음 순서로 동작한다.

1. 인증 파일 또는 환경 변수와 `bunx` 존재를 확인한다.
2. `whoami`를 비대화형으로 실행해 인증을 확인한다.
3. `submit`을 실행하며 선택적 GitHub star 요청에 `n`을 한 번 전달한다.

인증 확인이나 제출이 실패하면 종료 코드 1을 반환한다.
제출 성공 시각을 별도 상태로 저장하지 않는다.
명령은 실제 외부 제출을 수행하며, 제출 데이터 형식과 집계 방식은 사용 중인 CLI가 결정한다.

## 예약과 수동 실행

예약은 매월 1·4·7·10·13·16·19·22·25·28일 14:00이다.
시간대와 등록 방식은 [갱신과 예약 실행](updates.md)을 따른다.
래퍼는 로그인 셸을 읽지 않고 Bun·Homebrew 경로와 `TZ=Asia/Seoul`을 직접 지정한다.

설치된 래퍼 `~/.config/tokscale/submit.sh`를 실행하면 같은 인증 확인과 제출을 수행한다.
이 명령에는 미리 보기 기능이 없다.
제출 출력은 별도 영구 로그 파일로 저장하지 않으며 설치·갱신 로그와도 분리돼 있다.

## 구현 근거

- [표시 앱 설치·설정](../../home/.chezmoiscripts/darwin/run_onchange_after_09-egasu.sh.tmpl), [설치 검사](../../tests/macos/apps/egasu.sh)
- [제출 래퍼](../../home/dot_config/tokscale/executable_submit.sh.tmpl), [제출 일정](../../home/Library/LaunchAgents/ai.tokscale.submit.plist.tmpl)
- [예약·제출 검사](../../tests/macos/launchd/schedules.sh)
