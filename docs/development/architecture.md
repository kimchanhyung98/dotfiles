# 구조와 개발 환경

홈에 배포할 환경과 이 저장소를 수정할 개발 환경을 분리한다.
홈 설정을 바꾸는 원본은 `home/`에 있고, 프로젝트 지침·스킬과 개발 의존성은 루트에서 관리한다.

## 구성 요소

| 경로 | 책임 |
|---|---|
| `install.sh` | 운영체제 확인, chezmoi 설치와 최초 적용, 설치 로그 |
| `home/` | 홈 배포 원본과 템플릿 |
| `home/.chezmoiscripts/` | 이전·설치·설정·배포 후 처리. 공통·macOS·Linux로 분리 |
| `home/dot_local/bin/` | 설치된 환경에서 실행할 운영 명령 |
| `home/dot_ruler/` | 사용자 전역 지침·스킬 목록·생성 설정 |
| `.ruler/` | 이 저장소의 프로젝트 지침·스킬 목록·생성 설정 |
| `package.json`, `package-lock.json` | 프로젝트 Ruler·Husky 의존성과 생성 명령 |
| `Makefile` | 개발 준비와 플랫폼별 테스트 실행 |
| `tests/` | 공통 정적·격리 검사, 플랫폼별 적용 검사와 fixture |
| `.github/workflows/` | CI 검사와 저장소 규칙 |
| `docs/` | 현재 기능의 목적·동작·적용 조건 |

## 배포 흐름

```mermaid
flowchart TD
    Install[설치 진입점] --> Config[머신 데이터 구성]
    Config --> Before[이전과 사전 준비]
    Before --> Apply[홈 파일과 일반 스크립트 적용]
    Apply --> After[배포 후 처리]
    After --> HomeSkills[홈 스킬 원본 동기화]
    HomeSkills --> HomeRuler[홈 지침 생성과 스킬 복사]
    After --> Platform[앱 설정과 예약 등록]
    After --> Projects[일반 머신 프로젝트 준비]
    Init[프로젝트 개발 준비] --> Dependencies[npm 의존성과 Husky]
    Dependencies --> ProjectSkills[프로젝트 스킬 원본 동기화]
    ProjectSkills --> ProjectRuler[프로젝트 지침 생성과 스킬 복사]
```

그림의 배포 후 항목은 책임 구분이며 서로 간의 병렬 실행이나 고정 순서를 뜻하지 않는다.
실제 실행 조건은 [설정 원본과 적용](../configuration/management.md)을 따른다.
`npm ci`의 `prepare`에서도 먼저 로컬 Ruler를 적용한다. 이후 프로젝트 동기화가 외부 스킬을 준비하고 다시 적용한다.

## 개발 준비

저장소 루트에서 `make init`을 실행한다.
이 명령은 Docker CLI·daemon과 `npm`, `yq`를 확인한 뒤 `npm ci`를 실행한다.
Husky와 프로젝트 지침을 준비하고, 외부 스킬 원본을 가져온 뒤 Ruler 출력을 만든다.
`.env`를 생성하거나 Compose 서비스를 시작하지 않는다.

이미 준비된 로컬 원본의 출력만 확인할 때는 `npm run ruler:preview`, 적용할 때는 `npm run ruler:apply`를 사용한다.
홈 원본 변경은 프로젝트 Ruler 명령으로 배포되지 않는다.
홈의 실제 적용과 테스트용 적용도 구분한다. 검사는 [테스트 문서](../../tests/README.md)의 격리 환경에서 실행한다.

## 변경 위치

| 변경하려는 것 | 수정할 곳 |
|---|---|
| 홈의 공통 동작 | `home/`의 원본 파일 |
| OS에 따른 값 | 해당 `.tmpl` 조건 또는 OS별 스크립트 |
| 설치·재적용 조건 | 관련 `.chezmoiscripts/` 파일과 원본 해시 |
| 홈 외부 스킬 | `home/dot_ruler/scripts/skills.yaml` |
| 프로젝트 외부 스킬 | `.ruler/scripts/skills.yaml` |
| 지침 문구 | `home/dot_ruler/AGENTS.md`, `.ruler/AGENTS.md` 원본 |
| 동작 검증 | `tests/{환경}/{기능}/` |

프로젝트의 생성 지침, 도구별 스킬 출력, 다운로드 캐시와 가상환경은 Git에서 제외한다.
직접 작성한 스킬은 원본에서 추적하고 외부 다운로드 묶음은 해당 제외 규칙을 따른다.
생성된 `AGENTS.md`나 도구별 복사본을 수정해도 다음 생성에서 유지되지 않는다.

## 검증과 CI

`make check`는 공통 정적·격리 검사이며 pre-commit도 같은 명령을 실행한다.
설치기와 저장소의 셸 스크립트, Husky 검증기, 프로젝트 훅 설정, GitHub YAML과 Ruler 설치 버전을 확인한다.
`make test-macos`는 macOS 통합 검사, `make test-linux`는 호스트에 따라 Linux 로컬 또는 Docker 검사를 실행한다.
`make test`가 현재 플랫폼에 필요한 경로를 묶는다.
Linux에서 로컬 통합 검사를 실행하면 패키지나 운영체제 설정이 바뀔 수 있다.
폐기 가능한 테스트 환경에서만 `DOTFILES_TEST_ALLOW_SYSTEM_CHANGES=true make test`를 실행한다.

GitHub Actions는 PR과 `main` push에서 macOS와 Ubuntu 검사를 실행한다.
Ubuntu와 Codespaces 분기는 서로 다른 Ubuntu 러너에서 실행해 셸·시간대 설정이 다음 검사로 이어지지 않게 한다.
로컬 Docker 검사, 실제 Codespaces와 실제 데스크톱 앱 확인은 같은 증거가 아니다.
실행 조건·도구·검증 한계의 상세 기준은 [테스트 실행과 검증 범위](../../tests/README.md)에 둔다.

## 구현 근거

- [개발 명령](../../Makefile), [의존성과 npm 명령](../../package.json), [Git 제외 규칙](../../.gitignore)
- [테스트 실행기](../../tests/run.sh), [CI](../../.github/workflows/test-dotfiles.yml), [pre-commit](../../.husky/pre-commit)
