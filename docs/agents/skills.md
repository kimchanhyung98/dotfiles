# 스킬 배포

재사용할 작업 절차와 필요한 참고 자료·실행 파일을 함께 배포한다.
외부 원본을 가져오는 단계와 에이전트별 출력 경로에 복사하는 단계를 분리한다.

## 원본 목록

현재 프로젝트와 홈의 YAML 목록은 같은 원본을 사용한다.

| 묶음 | 원본 | 가져오는 경로 | 설치 이름 |
|---|---|---|---|
| Pstack | `cursor/plugins`, `skills.yaml`에 지정한 커밋 | `pstack` 전체 | `pstack` |
| OKF | `open-knowledge-format/open-knowledge-format`, `main` | `skills/okf-generate` | `okf-generate` |
| OKF | 같은 저장소 | `skills/okf-consume` | `okf-consume` |
| Knowledge Wiki | `anthropics/claude-quickstarts`, `skills.yaml`에 지정한 커밋 | `managed-agents/knowledge-wiki` | `knowledge-wiki` |
| Pretty Mermaid | `kimchanhyung98/pretty-mermaid`, `main` | `skills/pretty-mermaid` | `pretty-mermaid` |

`knowledge-wiki`는 노트북과 스크립트를 원본 디렉터리 구조로 배포한다.
`knowledge-wiki/SKILL.md.prefix`로 원본 앞에 스킬 이름과 설명을 추가한다.
노트북과 스크립트는 `knowledge-wiki/` 안에서 바로 실행할 수 있다.
위키를 실제로 생성할 때는 Anthropic Managed Agents 인증이 필요하다.

Pstack 루트의 `SKILL.md`는 `pstack/SKILL.md.replace` 추가·교체 파일로 만드는 진입 스킬이다.
Claude Code는 `.claude/skills/<이름>/SKILL.md` 한 단계만 스킬로 인식하므로 `pstack/skills/` 아래의 개별 스킬을 직접 등록하지 못한다.
진입 스킬은 작업에 맞는 개별 스킬의 `SKILL.md`를 읽고 따르게 한다.

## 진입 파일과 내용 변경

동기화 스크립트는 목록에 등록한 각 스킬의 최상위 진입 파일명을 `SKILL.md`로 맞춘다.
압축을 풀기 전에 Git에서 파일명을 확인하고, 정확한 이름의 `SKILL.md`가 있으면 해당 파일을 우선한다.
`skill.md`나 `Skill.MD`처럼 대소문자만 다른 파일이 여러 개이고 정확한 이름의 `SKILL.md`가 없으면 동기화를 중단한다.

- 대소문자를 구분하지 않는 파일 시스템에서는 `SKILL.md`와 충돌하는 다른 표기의 파일을 추출하지 않는다.
  대소문자만 다른 파일이 하나뿐이면 실제 파일명을 `SKILL.md`로 변경한다.
- 대소문자를 구분하는 파일 시스템에서는 원래 경로를 참조하는 문서를 위해 원본을 남기고 `SKILL.md`로 복사한다.

내용 변경 파일은 프로젝트의 `.ruler/overrides/<설치 이름>/`와 홈 배포 원본의 `home/dot_ruler/overrides/<설치 이름>/`에서 관리한다.
진입 파일명을 맞춘 뒤 다음 순서로 적용한다.

1. `<파일명>.replace`로 파일을 만들거나 전체 내용을 교체한다.
2. `<파일명>.prefix`의 내용을 기존 파일 맨 앞에 붙인다.
3. `<파일명>.append`의 내용을 파일 끝에 추가한다.

`.replace`와 `.append`는 원본에 없는 파일도 새로 만든다.
진입 파일은 기존 스킬을 교체하기 전에 검사한다.
`SKILL.md.replace`가 있으면 그 파일에 내용이 있어야 하고, 없으면 원본의 `SKILL.md`에 내용이 있어야 한다.
진입 파일이 디렉터리나 심볼릭 링크이면 동기화를 중단한다.
이 검사는 스킬마다 차례로 실행하므로, 같은 실행에서 앞서 처리한 스킬 원본은 새 커밋으로 바뀐 상태로 남는다.
프로젝트에서는 `SKILL.md`를 Git 제외 대상으로 등록하거나 직접 추적해야 한다.
제외 규칙이 빠지면 이전 다운로드가 남아 있어도 배포하지 않는다.
직접 추적하는 진입 파일도 없거나 비어 있으면 Ruler를 실행하지 않는다.

## 홈과 프로젝트의 분리

| 항목 | 프로젝트 | 홈 |
|---|---|---|
| 목록 원본 | `.ruler/scripts/skills.yaml` | `home/dot_ruler/scripts/skills.yaml` |
| 실행 시 목록 | 프로젝트 원본 그대로 | `~/.ruler/scripts/skills.yaml` |
| 원격 캐시 | `.temp/upstream/<id>.git` | `${XDG_CACHE_HOME:-$HOME/.cache}/ruler/upstream/<id>.git` |
| 스킬 원본 | `.ruler/skills` | `~/.ruler/skills` |
| 추가·교체 파일 | `.ruler/overrides` | `~/.ruler/overrides` |
| 준비 명령의 작업 디렉터리 | 프로젝트 루트 | 사용자 홈 |

YAML에는 `id`, `url`, `skills`와 원본 버전을 지정하는 `branch` 또는 `commit`을 선언한다.
각 스킬의 `path`는 원격 저장소 안의 경로이고 `name`은 배포 원본에 사용할 디렉터리 이름이다.
선택 항목인 `setup`은 Bash 명령이며 동기화할 때마다 실행한다.
이 목록과 준비 명령은 신뢰하는 저장소 설정으로 관리한다.

## 동기화와 배포

모든 원본은 원격 캐시의 `<id>.git`에 커밋을 가져온 뒤 `git archive`로 지정한 경로만 추출한다.
캐시에 남은 파일이나 로컬 수정은 배포에 섞이지 않는다.
브랜치를 지정한 원본은 동기화할 때마다 해당 브랜치의 끝 커밋을 가져와 배포한다.
원격에서 브랜치를 되돌리면 다음 동기화부터 되돌린 커밋의 내용을 배포한다.
Pstack과 Knowledge Wiki는 검토하지 않은 지침이나 스크립트가 자동으로 배포되지 않도록 원본 커밋의 40자리 SHA로 버전을 고정한다.
고정한 커밋이 캐시에 있으면 원격에 접속하지 않고, 없을 때만 원격에서 가져온다.
커밋을 가져오거나 추출하지 못하면 배포를 중단한다.
이전 버전이 브랜치 원본용으로 만든 작업 디렉터리 캐시(`<id>`)는 더 이상 사용하지 않으므로 지워도 된다.
고정한 스킬을 갱신하려면 원본 변경을 검토한 뒤 프로젝트와 홈의 `skills.yaml`에서 해당 원본의 `commit`을 같은 SHA로 변경한다.
필요한 원본을 복사하고 준비 명령을 마친 뒤 Ruler를 실행한다.
준비 명령이 실패하면 Ruler 단계로 진행하지 않는다.

| 명령·진입점 | 동작 |
|---|---|
| `bash .ruler/scripts/skills-sync.sh` | 프로젝트 외부 원본 갱신·환경 준비·배포 |
| `make init` | 프로젝트 의존성을 준비한 뒤 같은 동기화 실행 |
| `~/.local/bin/skills-sync` | 설치된 홈 목록으로 원본 갱신·환경 준비·배포 |
| `chezmoi apply` | 홈 원본 배포 후 Ruler 설치 확인과 홈 동기화 실행 |
| `npm ci`·Ruler 적용 명령 | 로컬에 준비된 원본만 생성·복사. 외부 원본 갱신 없음 |

별도 `--update` 옵션은 없다.
동기화에 Git·Bash·mikefarah/yq와 Ruler가 필요하다.

Ruler가 만드는 스킬 출력은 다음 세 실제 디렉터리다.

| 대상 | 프로젝트 출력 | 홈 출력 |
|---|---|---|
| Claude | `.claude/skills` | `~/.claude/skills` |
| Codex 공용 경로 | `.agents/skills` | `~/.agents/skills` |
| Kiro | `.kiro/skills` | `~/.kiro/skills` |

`~/.skills`는 `~/.ruler/skills`를 가리키는 호환 링크다.
Antigravity 설정은 이 링크를 원본 경로로 지정한다.
Copilot·Kimi·omp용 별도 복사본은 생성하지 않는다.
도구별 출력 복사와 실제 도구의 스킬 탐색·실행은 구분한다.

## 교체·보존·실패 조건

프로젝트 동기화는 Git에서 제외한 다운로드 파일만 정리하고 추적 중인 직접 작성 파일을 보존한다.
외부 묶음의 제외 규칙은 `.ruler/skills/.gitignore`에서 관리한다.
홈 동기화는 YAML에 나열한 설치 이름의 디렉터리를 교체하고 목록 밖 사용자 원본은 보존한다.

목록에서 항목을 빼는 것만으로 이미 남아 있는 원본 디렉터리를 자동 제거하지 않는다.
원본에서 제거된 스킬은 이후 Ruler 적용의 관리 대상 정리 규칙을 따른다.
Ruler 0.3.46에서 마지막 스킬 원본까지 없앤 경우에는 `--no-skills`로 기존 관리 출력을 정리해야 한다.
프로젝트 명령은 `npm run ruler:apply -- --no-skills`다.
비관리 출력과 같은 이름이 충돌하면 Ruler는 기존 비관리 스킬을 보존하고 해당 배포를 건너뛴다.

원격 갱신·준비 명령 실패는 이후 배포를 중단한다.
그전에 갱신한 캐시나 원본 전체를 자동 복구하는 트랜잭션은 없다.
배포 결과가 유지됐더라도 원본까지 변경 전 상태라는 뜻은 아니다.

- 배포 전 스크립트는 기존 `~/.skills`를 제거하며 그 안의 스킬을 이전하거나 백업하지 않는다.
- `~/.claude/skills`, `~/.agents/skills`, `~/.codex/skills`, `~/.kiro/skills`가 심볼릭 링크이면 링크만 제거한다.
  Codex 시스템 스킬 등 실제 디렉터리는 유지한다.
- 이후 현재 YAML 목록으로 외부 스킬을 받고 Ruler로 배포한다.

Ruler는 파일을 배포하며 스킬의 외부 서비스·모델·런타임을 대신 준비하지 않는다.
필요한 별도 환경은 해당 스킬의 실행 조건을 따른다.

## 구현 근거

- [프로젝트 목록](../../.ruler/scripts/skills.yaml), [프로젝트 동기화](../../.ruler/scripts/skills-sync.sh)
- [홈 목록](../../home/dot_ruler/scripts/skills.yaml), [홈 동기화](../../home/dot_ruler/scripts/skills-sync.sh)
- [이전 검사](../../tests/local/skills/migrate.sh), [동기화 검사](../../tests/local/skills/sync.sh), [Ruler 출력 검사](../../tests/local/skills/ruler.sh)
