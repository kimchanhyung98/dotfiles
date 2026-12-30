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

최초 로그인과 예약 제출에 같은 버전의 tokscale을 사용한다.

```sh
bunx tokscale@4.28.0 login
```

- 예약 작업은 기본적으로 `~/.config/tokscale/credentials.json`으로 인증한다.
  대화형 셸에만 설정한 `TOKSCALE_API_TOKEN`은 전달되지 않는다.
- `whoami`로 인증을 확인한 뒤 `deviceName`을 `TOKSCALE_DEVICE_NAME`으로 전달해 제출한다.
  GitHub 별표 요청은 거절한다.
- 인증이나 제출에 실패하면 종료 코드 1을 반환한다.

## 예약과 수동 실행

[예약 일정](updates.md)에 따라 매월 1일부터 28일까지 3일 간격으로 14시에 실행한다.
`~/.config/tokscale/submit.sh`를 직접 실행하면 미리 보기 없이 사용량을 제출한다.

## 구현 근거

- [표시 앱 설치·설정](../../home/.chezmoiscripts/darwin/run_onchange_after_09-egasu.sh.tmpl), [설치 검사](../../tests/macos/apps/egasu.sh)
- [제출 래퍼](../../home/dot_config/tokscale/executable_submit.sh.tmpl), [제출 일정](../../home/Library/LaunchAgents/ai.tokscale.submit.plist.tmpl)
- [예약·제출 검사](../../tests/macos/launchd/schedules.sh)
