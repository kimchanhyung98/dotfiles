# 비밀과 환경 변수

## 개발용 환경 파일

`projects-doppler-sync`는 `PROJECTS_ROOT`(기본값 `~/Documents/GitHub`) 바로 아래의 Git 저장소와 worktree에서 누락된 `.env`만 만든다.
디렉터리 이름과 같은 Doppler 프로젝트의 `local` 설정을 받아 권한 `0600`으로 저장한다.

- 기존 `.env` 파일·디렉터리·심볼릭 링크는 보존한다.
- Git이 추적하는 `.env`는 삭제된 상태여도 복원하지 않는다.
- Git이 [`.env`와 `.env.tmp.*`](../../home/dot_gitignore_global)를 모두 무시하는 저장소에서만 다운로드한다.
- 프로젝트 경로나 `.git`이 심볼릭 링크이거나 Git이 저장소를 확인할 수 없으면 건너뛴다.
- 다운로드 실패와 빈 응답은 프로젝트별로 구분해 출력하고 `unmatched`로 합산한다.

## 로그인과 재시도

환경 파일을 만들 대상이 있을 때만 Doppler 로그인을 확인한다.
인증이 필요하거나 설치 중 로그인을 건너뛰었다면 대화형 터미널에서 다시 실행한다.

```sh
projects-doppler-sync
```

## 셸의 개인 환경 변수

Zsh는 읽을 수 있는 `~/.config/zsh/secrets.local.zsh`가 있으면 마지막 모듈에서 불러온다.
이 파일은 저장소에서 배포하지 않는다.
프로젝트별 환경은 설치된 direnv의 Zsh 통합을 이용할 수 있다.

예약 작업은 대화형 셸의 비밀 파일을 자동으로 읽지 않는다.
사용량 제출의 인증 경로처럼 예약 실행에 필요한 인증은 [해당 기능](../operations/usage.md)에서 별도로 정의한다.

## 설정과 인증의 소유권

에이전트 설정 파일에는 모델·권한·확장을 선언하고 실제 키와 토큰은 각 도구의 로그인 저장소에 둔다.
`~/.claude.json`은 런타임 소유 파일로 배포에서 제외하고 필요한 MCP 항목만 CLI로 등록한다.
일부 앱은 설정과 인증을 같은 저장소에 두므로 [앱 설정 가져오기](../environment/desktop.md)의 보존 규칙을 따른다.

원본에 키를 넣거나 인증 DB를 복사하는 방식으로 다른 머신을 준비하지 않는다.
로컬 추가 설정이 관리 파일과 겹치는 경우의 처리 기준은 [설정 원본과 적용](../configuration/management.md)에 있다.

## 구현 근거

- [환경 파일 준비](../../home/dot_local/bin/executable_projects-doppler-sync), [생성·보존 검사](../../tests/local/projects/doppler-sync.sh)
- [개인 셸 비밀 로드](../../home/dot_config/zsh/60-secrets.zsh), [배포 제외](../../home/.chezmoiignore)
