# 공통 지침

여러 에이전트에서 작업 목표, 변경 범위와 보고 기준을 공유한다.
사용자 전역 지침과 이 저장소의 프로젝트 지침은 각각 별도 원본으로 관리한다.

## 원본과 생성 결과

| 범위 | 원본 | 생성·배포 결과 |
|---|---|---|
| 사용자 전역 영어판 | `home/dot_ruler/AGENTS.md` | `~/.ruler/AGENTS.md`에서 `~/AGENTS.md` 생성 |
| 사용자 전역 한국어판 | `home/AGENTS.ko.md.tmpl` | `~/AGENTS.ko.md`에 직접 배포 |
| 이 프로젝트 | `.ruler/AGENTS.md` | 루트 `AGENTS.md`, `CLAUDE.md`, `.kiro/steering/ruler_kiro_instructions.md` 생성 |

한국어판은 영어판과 같은 지침을 읽기 위한 문서다.
Ruler 원본 디렉터리 밖에 두어 두 언어가 하나의 지침으로 합쳐지지 않게 한다.
프로젝트 지침은 사용자 전역 원본을 자동 복사하지 않는다.

지침은 목표와 근거 확인, 판단과 진행, 기존 작업 보호, 언어와 문서 작성, 완료 보고를 정의한다.
에이전트의 실행 권한과 모델 설정은 [실행 정책](execution.md)에 별도로 둔다.
지침 파일 자체가 운영체제의 접근 권한을 강제하지는 않는다.

## 사용자 지침 연결

홈 Ruler 설정은 Claude·Codex·Kiro의 영어 지침 출력을 모두 `~/AGENTS.md`로 모은다.
chezmoi는 각 도구의 사용자 지침 경로를 이 파일에 연결한다.

| 사용자 경로 | 링크 대상 |
|---|---|
| `~/.claude/CLAUDE.md` | `../AGENTS.md` |
| `~/.codex/AGENTS.md` | `../AGENTS.md` |
| `~/.copilot/copilot-instructions.md` | `../AGENTS.md` |
| `~/.gemini/GEMINI.md` | `../AGENTS.md` |
| `~/.kimi-code/AGENTS.md` | `../AGENTS.md` |
| `~/.kiro/steering/AGENTS.md` | `../../AGENTS.md` |
| `~/.omp/agent/AGENTS.md` | `../../AGENTS.md` |

도구별 프로젝트 지침과 사용자 지침의 최종 적용은 각 도구의 로딩 규칙을 따른다.
이 저장소는 공통 내용과 경로를 제공하며 모든 도구의 지침 우선순위를 동일하게 바꾸지는 않는다.

## 생성 명령

| 명령 | 범위 |
|---|---|
| `npm run ruler:preview` | 프로젝트의 준비된 원본으로 적용 내용 미리 보기 |
| `npm run ruler:apply` | 프로젝트 지침과 준비된 스킬 생성 |
| `ruler apply --local-only --project-root "$HOME" --dry-run` | 홈의 준비된 원본으로 적용 내용 미리 보기 |
| `ruler apply --local-only --project-root "$HOME"` | 홈 지침과 준비된 스킬 생성 |

홈에서는 chezmoi가 원본을 먼저 배포하며 이후 [스킬 동기화](skills.md)의 마지막 단계가 Ruler를 실행한다.
프로젝트의 `npm ci`도 `prepare`에서 Ruler를 실행한다.
위 Ruler 명령 자체는 외부 스킬을 다운로드하지 않는다.

두 범위 모두 `--local-only`를 사용해 다른 전역 Ruler 설정을 섞지 않는다.
MCP 전파, 하위 에이전트 배포, `.gitignore` 자동 수정과 백업 파일 생성은 꺼져 있다.
`.ruler/skills/` 밖의 Markdown은 지침에 합쳐질 수 있으므로 기능 문서는 `docs/`에 둔다.

## 기존 머신의 이전

배포 전 스크립트는 Ruler 생성 표시가 없는 기존 `~/AGENTS.md`를 `~/.ruler/AGENTS.md`로 옮긴다.
두 원본이 이미 함께 있으면 덮어쓰지 않고 중단한다.
이전 후에는 저장소의 현재 원본을 적용하고 생성 결과를 다시 만든다.
기존 지침의 로컬 변경을 현재 원본과 자동 병합하는 과정은 아니다.

도구별 지침 경로에 일반 파일이 있으면 관리 링크 적용과 충돌할 수 있다.
현재 파일 내용과 [적용 차이](../configuration/management.md)를 확인한 뒤 필요한 내용을 원본에 반영한다.

## 구현 근거

- [홈 영어 원본](../../home/dot_ruler/AGENTS.md), [한국어 원본](../../home/AGENTS.ko.md.tmpl), [홈 출력 설정](../../home/dot_ruler/ruler.toml)
- [프로젝트 원본](../../.ruler/AGENTS.md), [프로젝트 출력 설정](../../.ruler/ruler.toml)
- [이전 스크립트](../../home/.chezmoiscripts/run_once_before_00-ruler-migrate.sh.tmpl), [생성 검사](../../tests/local/skills/ruler.sh)
