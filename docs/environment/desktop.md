# 데스크톱과 입력

macOS의 창 배치, 파일 탐색, 키 입력과 시스템 상태 표시를 설정한다.
운영체제에 직접 쓰는 값과 앱에 가져오는 설정은 적용 시점이 다르다.

## 운영체제 설정

시스템 설정 스크립트는 파일 배포 후 매번 실행한다.
수동 적용과 예약 갱신 모두 로컬에서 바꾼 관리 값을 다시 적용한다.

| 영역 | 선언한 동작 |
|---|---|
| Dock | 자동 숨김·확대, 아이콘 48pt, 최근 앱 숨김, scale 최소화, 숨긴 앱 반투명 표시, Spaces 자동 재정렬 끔 |
| 파일 탐색 | 경로·상태 막대, 확장자·숨김 파일 표시, 폴더 우선, 현재 폴더 검색 |
| 외부 볼륨 | 네트워크·USB 볼륨의 `.DS_Store` 생성 방지 |
| 키보드 | `KeyRepeat = 2`, `InitialKeyRepeat = 15`, 길게 누르기 팝오버와 자동 교정·대문자·대시·마침표·따옴표 변환 끔 |
| 트랙패드 | 탭하여 클릭 끔 |
| 스크린샷 | Desktop에 PNG 저장, 창 그림자 제외 |
| 문서 저장 | 새 문서를 로컬 디스크에 저장하도록 설정 |
| 배경화면 | 배포된 이미지가 있으면 모든 데스크톱에 지정 시도 |

적용 뒤 Dock·Finder·SystemUIServer를 재시작한다.
배경화면 지정과 프로세스 재시작 실패는 전체 적용 실패로 처리하지 않는다.
스크립트 성공만으로 모든 데스크톱의 시각적 결과를 확인한 것은 아니다.

## 창 배치

Rectangle 설정 원본을 `~/.config/rectangle/RectangleConfig.json`에 배포한다.
앱 설정 단계는 이를 `~/Library/Application Support/Rectangle/RectangleConfig.json`으로 복사해 다음 앱 실행에서 가져오도록 준비한다.
이 단계는 설정 내용이 바뀔 때 실행하며, 현재 창 배치나 작업 세션을 저장하지 않는다.

단축키와 이동 설정의 전체 목록은 [창 배치 원본](../../home/dot_config/rectangle/RectangleConfig.json)을 따른다.
다른 앱과 충돌하는 단축키는 실제 입력 환경에서 확인한다.

## 시스템 상태 표시

Stats의 표시 설정 원본을 배포한 뒤 앱을 종료하고 `defaults import`로 반영한다.
적용 전에 실행 중이던 Stats만 백그라운드에서 다시 연다.
설정 가져오기가 실패해도 종료한 Stats는 다시 열고, 스크립트는 원래 오류 코드로 실패한다.
기존 `remote_id`, `access_token`, `refresh_token`은 로컬 설정에서 읽어 가져올 파일에 보존한다.
임시 디렉터리와 파일은 사용자 전용 권한으로 만들고 작업 뒤 제거한다.

원본에는 `version`, `updater_check_ts`, `support_ts`를 넣지 않는다.
과거 앱 버전과 실행 시각을 다른 머신에 복제하지 않기 위해서다.
이 가져오기 경로는 선언하지 않은 기존 값을 유지하므로 해당 로컬 기록을 보존한다.
관련 동작은 [설정 보존 검사](../../tests/macos/apps/stats.sh)에서 확인한다.

시스템 자원 표시와 AI 사용량 표시는 별도 기능이다.
계정별 사용량 앱의 설치·설정은 [사용량 확인과 제출](../operations/usage.md)에 있다.

## 구현 근거

- [macOS 시스템 설정](../../home/.chezmoiscripts/darwin/run_after_02-macos-settings.sh.tmpl)
- [앱 설정 적용](../../home/.chezmoiscripts/darwin/run_onchange_after_05-app-settings.sh.tmpl), [상태 표시 원본](../../home/dot_config/stats/Stats.plist)
- [반복 적용 검사](../../tests/macos/apps/settings.sh)
