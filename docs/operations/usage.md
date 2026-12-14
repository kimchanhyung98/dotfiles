# 사용량 확인과 제출

AI 사용량을 화면에서 확인하는 기능과 외부 집계 서비스에 제출하는 기능을 따로 준비한다.
표시 앱을 설치했다고 제출 인증까지 완료되지는 않는다.
현재 두 기능은 macOS에 배포한다.

## 사용량 표시

표시 앱의 설치 스크립트는 `kimchanhyung98/openusage`의 최신 릴리스 주소를 조회한다.
스크립트가 기대하는 파일은 `OpenUsage-<version>.dmg`이며 설치 대상은 `/Applications/OpenUsage.app`이다.
설치된 버전이 같으면 재설치를 생략한다.
릴리스 조회·설치 실패는 경고로 남기고 설정 가져오기를 계속한다.

설정 원본은 `~/.config/openusage/OpenUsage.plist`에 배포한다.
스크립트는 앱을 종료하고 `com.robinebers.openusage`에 `defaults import`를 실행한 뒤 설치된 앱을 다시 연다.
이 단계는 스크립트나 설정 해시가 바뀔 때 실행하며 매번 적용할 때 최신 릴리스를 확인하는 작업은 아니다.

| 설정 영역 | 선언한 기준 |
|---|---|
| 업데이트 | 자동 업데이트 켬, 베타 업데이트 끔 |
| 표현 | 시스템 테마, compact 밀도, 사용량 기준 표시 |
| 시간 | 24시간, 절대 리셋 시각 |
| 표시 대상 | 활성 프로바이더, 지표 순서·확장 상태, 메뉴 막대 고정 |
| 요약 | 오늘의 토큰 기준 |

앱 계정과 실제 사용량 수집 데이터는 이 plist 배포로 복제하지 않는다.
표시할 지표의 전체 목록은 [설정 원본](../../home/dot_config/openusage/OpenUsage.plist)을 따른다.
저장소가 기대하는 릴리스 파일과 외부 최신 릴리스의 실제 호환성은 별도 설치 확인 대상이다.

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

- [표시 앱 설치·설정](../../home/.chezmoiscripts/darwin/run_onchange_after_09-openusage.sh.tmpl), [설치 검사](../../tests/macos/apps/openusage.sh)
- [제출 래퍼](../../home/dot_config/tokscale/executable_submit.sh.tmpl), [제출 일정](../../home/Library/LaunchAgents/ai.tokscale.submit.plist.tmpl)
- [예약·제출 검사](../../tests/macos/launchd/schedules.sh)
