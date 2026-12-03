# dotfiles 문서

개인 개발 환경의 목표, 기능별 동작과 운영 기준을 정리한다.
문서는 기능과 도메인을 기준으로 나누며, 각 기능이 사용하는 도구는 해당 문서에서 설명한다.

## 읽는 순서

1. [목표와 지원 범위](product/overview.md)에서 관리 대상과 환경별 차이를 확인한다.
2. [주요 사용 흐름](product/workflows.md)에서 최초 설치, 설정 변경, 작업 준비와 갱신을 구분한다.
3. [설정 원본과 적용](configuration/management.md)에서 저장소 원본, 배포 파일과 로컬 데이터의 관계를 확인한다.
4. 아래 목차에서 필요한 기능의 동작과 제약을 확인한다.

## 도메인별 목차

| 도메인 | 문서 |
|---|---|
| 기획 | [목표와 지원 범위](product/overview.md), [주요 사용 흐름](product/workflows.md) |
| 환경 구성 | [최초 설치](configuration/installation.md), [설정 원본과 적용](configuration/management.md), [소프트웨어 공급](configuration/software.md) |
| 작업 환경 | [셸과 명령 실행](environment/shell.md), [터미널과 작업 공간](environment/terminal.md), [데스크톱과 입력](environment/desktop.md) |
| 프로젝트 준비 | [저장소와 버전 관리](projects/repositories.md), [비밀과 환경 변수](projects/secrets.md) |
| 에이전트 협업 | [공통 지침](agents/instructions.md), [스킬 배포](agents/skills.md), [실행 정책](agents/execution.md), [도구 연동](agents/integrations.md) |
| 운영 | [갱신과 예약 실행](operations/updates.md), [진단과 로그](operations/diagnostics.md), [사용량 확인과 제출](operations/usage.md) |
| 개발 | [구조와 개발 환경](development/architecture.md), [테스트 실행과 검증 범위](../tests/README.md) |

## 문서의 기준

현재 저장소의 코드·설정·테스트를 동작의 기준으로 삼는다. 각 문서는 관련 구현으로 연결한다.
설정값의 전체 목록은 원본 파일에서 관리하고, 문서에는 기능을 이해하거나 변경할 때 필요한 값과 조건을 적는다.
외부 도구의 동작이 필요한 설명에는 공식 자료를 연결한다.

새 기능은 담당 도메인 문서에 추가한다. 독립된 주제가 되면 기능 이름으로 문서를 나눈다.
구현 도구를 교체해도 기능의 목적과 적용 범위를 같은 문서에서 추적할 수 있어야 한다.
동작 변경 시 관련 문서와 목차를 함께 갱신하고, 과거 작업 결과나 일회성 검사 수치는 본문에 쌓지 않는다.

문서는 저장소가 선언한 동작을 설명한다. 설치된 앱의 현재 상태, 실제 계정 인증과 외부 서비스의 가용성은 별도 실행 확인이 필요하다.
