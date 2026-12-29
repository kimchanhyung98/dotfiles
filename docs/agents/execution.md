# 실행 정책

에이전트가 사용할 모델, 승인 방식과 작업 상태 설정을 관리한다.
아래 값은 저장소의 선언이며, 실행 환경의 상위 정책이나 프로젝트 설정이 반영된 최종 권한을 뜻하지는 않는다.

## 모델과 작업 방식

| 도구 | 모델·추론 선언 | 상태·사용 방식 |
|---|---|---|
| Claude Code | `opus`, advisor `opus`, effort `xhigh` | 한국어, thinking 활성화, 원격 제어 비활성화 |
| Codex | `gpt-6.3-astra`, effort `xhigh`, plan effort `ultra` | 로컬 메모리 활성화, 세션당 서브에이전트 최대 16개, 재개 시 저장된 작업 디렉터리 사용 |
| Antigravity | `gemini-4-neon-high` | 피드백 설문 비활성화 |
| Kimi Code | `kimi-code/k3.1-pro`, effort `high` | plan 모드 기본값, 텔레메트리 비활성화 |
| Kiro CLI | `claude-opus-5`, effort `xhigh` | `yolo` 에이전트, 텔레메트리·콘텐츠 공유 비활성화 |
| omp | 기본 GPT-6.3 Astra, 계획·하위 작업 Gemini Neon High, 검토·이미지 분석 Claude Opus 5.6 | Astra와 Opus는 서로 대체, Neon 실패 시 Opus 사용, advisor와 편집 시 LSP 진단 활성화 |

모델 이름과 세부 옵션의 전체 목록은 각 설정 원본을 따른다.
omp는 `@role`로 다른 역할의 모델을 참조하고, 대체 모델은 `retry.fallbackChains`에서 모델별로 지정한다.
Hermes와 Copilot의 기본 모델 설정 파일은 이 저장소에서 배포하지 않는다.

## 승인과 접근 범위

| 도구 | 기본 선언 | 별도 제한 |
|---|---|---|
| Claude Code | `permissions.defaultMode = bypassPermissions` | 비밀 경로 읽기와 상위 경로 편집 deny |
| Codex | `approval_policy = on-request`, `default_permissions = :danger-full-access` | 명시적으로 선택하는 `workspace` 권한 프로필에 파일·네트워크 규칙 |
| Antigravity | `toolPermission`, `artifactReviewPolicy` 모두 `always-proceed` | 명령·파일·MCP 허용 목록 |
| Kimi Code | `default_permission_mode = auto` | 읽기·`AgentSwarm` 허용, `Bash(rm -rf*)` 거부 |
| Kiro CLI | `allowedTools = ["@builtin"]` | 도구별 경로·명령 deny |
| omp | `tools.approvalMode = yolo` | push·sudo·삭제·전역 설치 관련 Bash 패턴 deny |

명령·경로 패턴은 해당 도구가 처리하는 규칙이다.
셸 하위 프로세스나 모든 외부 쓰기를 차단하는 운영체제 격리를 보장하지 않는다.
격리가 필요한 작업은 별도의 제한된 실행 환경에서 수행한다.

Claude Code와 Codex의 [공통 훅](../../.hooks/pre_tool_use.sh)이 차단한 명령은 사용자 승인 후 `USER_APPROVED=1`을 앞에 붙여 재시도한다.
홈 Kimi·Kiro·omp 설정은 작업 저장소의 `.hooks/*.sh`를 전역 훅으로 실행하도록 연결하지 않는다.
Kiro의 사용자 에이전트에 포함된 프롬프트는 원본 파일의 스냅샷이며 CLI 업데이트가 자동 교체하지 않는다.

## 관리 파일과 로컬 상태

| 도구 | 배포 파일 | 배포하지 않는 데이터 예 |
|---|---|---|
| Claude Code | `~/.claude/settings.json` | 로그인, 세션, 런타임 `~/.claude.json` |
| Codex | `~/.codex/config.toml` | 인증 저장소, 세션·기억 데이터 |
| Antigravity | `~/.gemini/antigravity-cli/settings.json` | 로그인 데이터 |
| Kimi Code | `~/.kimi-code/config.toml` | `credentials/`, 세션, `tui.toml`, `mcp.json` |
| Kiro CLI | `~/.kiro/settings/cli.json`, `~/.kiro/agents/yolo.json` | 세션과 CLI 명령 기록 |
| omp | `~/.omp/agent/config.yml` | `agent.db`, `models.yml`, `RULES.md` |

Codex, Antigravity와 Kiro의 설정에는 chezmoi `private_` 속성을 사용한다.
omp의 이력과 세션을 다른 사용자가 읽지 못하도록 `~/.omp/agent` 디렉터리는 `700`으로 유지한다.
Codex CLI는 `cli_auth_credentials_store = "file"`로 인증 정보를 파일에 저장하며 저장소에서 인증 정보 자체는 관리하지 않는다.
Codex 홈 설정을 갱신할 때 기존 프로젝트별 `trust_level` 값인 `trusted`와 `untrusted`를 유지한다.
현재 기기의 `hooks.state`에서 SHA-256 형식의 `trusted_hash`를 유지하고 `enabled` 값이 있으면 함께 유지한다.
기기의 `tui.screen_reader_detection_done`은 불리언 값만 유지한다.
새 기기에 신뢰 기록을 복사하지 않으며, 훅 정의가 바뀌면 Codex에서 다시 승인해야 한다.
설정이 심볼릭 링크이면 대상 파일에서 신뢰 기록을 읽고 링크만 일반 파일로 교체한다.
링크 대상이 없거나 일반 파일이 아니면 링크를 그대로 두고 적용을 중단한다.
`~/.codex/config.toml`이나 `~/.kimi-code/config.toml`의 TOML 문법이 잘못되면 `--force`로도 해당 파일을 덮어쓰지 않는다.
오류 메시지에 표시된 줄을 고친 뒤 `chezmoi apply`를 다시 실행한다.
강제 갱신은 Kimi의 모델 목록과 기본 설정, omp 설정을 저장소 원본으로 되돌린다.
Kimi Code에 로그인한 기기에서는 모델·검색·페이지 조회에 필요한 지역별 API 주소와 OAuth 인증 파일 참조를 유지한다.
macOS에서는 Claude·Kimi·Kiro 설정에 [Orca 상태 훅](integrations.md#orca-상태-훅)을 유지한다.
다른 앱이 추가한 훅과 로컬 MCP 설정은 자동 병합하지 않는다.

적용 전 차이 확인과 유지할 값의 반영 기준은 [설정 원본과 적용](../configuration/management.md)을 따른다.
프로젝트 루트와 `home/`의 공통 AI 설정은 특별한 이유가 없으면 동일하게 유지한다.
Codex 설정의 기존 샘플 주석과 섹션을 보존하며 활성 키만 남기는 방식으로 다시 직렬화하지 않는다.

## 구현 근거

- [Claude 설정](../../home/dot_claude/settings.json.tmpl), [Codex 홈 설정](../../home/dot_codex/private_config.toml.tmpl), [Codex 프로젝트 설정](../../.codex/config.toml)
- [Antigravity 설정](../../home/dot_gemini/antigravity-cli/private_settings.json.tmpl), [Kimi 설정](../../home/dot_kimi-code/config.toml.tmpl)
- [Kiro 설정](../../home/dot_kiro/settings/private_cli.json.tmpl), [사용자 에이전트](../../home/dot_kiro/agents/yolo.json.tmpl), [omp 설정](../../home/dot_omp/private_agent/config.yml)
