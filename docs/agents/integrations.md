# 도구 연동

코드 조회, 문서 검색, 브라우저 작업과 파일 편집 기능을 에이전트 작업 환경에 연결한다.
연결 설정 배포, 실행 파일 설치와 외부 계정 승인은 각각 다른 단계다.

## 코드·문서·브라우저 연결

| 기능 | 연결 명령 | 설정 대상 |
|---|---|---|
| 코드 그래프 조회 | `codegraph serve --mcp` | Claude 사용자 MCP, Copilot·Antigravity 설정 |
| 문서 조회 | `npx -y @upstash/context7-mcp@latest` | Copilot·Antigravity 설정 |
| 브라우저 작업 | `npx -y @playwright/mcp@latest` | Copilot·Antigravity 설정 |
| 단계별 추론 도구 | `npx -y @modelcontextprotocol/server-sequential-thinking@latest` | Copilot·Antigravity 설정 |

Claude의 CodeGraph 등록은 CLI로 수행한다.
이미 이름이 등록돼 있으면 유지하고, 명령이 없거나 등록에 실패하면 경고를 남긴다.
런타임 파일 `~/.claude.json` 전체를 chezmoi로 배포하지 않는다.

Copilot과 Antigravity는 각 MCP 파일에 같은 명령·인자를 선언한다.
Codex 홈 템플릿의 `[mcp_servers]`에는 현재 개별 서버 선언이 없다.
주석 예제를 활성 서버로 해석하거나 CodeGraph가 모든 도구에 등록됐다고 판단하지 않는다.
Ruler의 MCP 전파는 비활성화돼 있다.

## 에이전트 확장

Claude는 설정 파일의 `enabledPlugins`와 marketplace 선언을 사용한다.
활성 항목에는 코드 검토, 단순화, PR 검토, 보안 안내, 문서 조회, 브라우저 작업, 도식 작성과 Codex 연결이 포함된다.
[홈 설정](../../home/dot_claude/settings.json.tmpl)에서 활성화한 `code-simplifier`, `context7`, `vercel`은 [이 프로젝트](../../.claude/settings.json)에서만 비활성화한다.

Codex는 프로젝트와 홈 설정의 `[plugins]`와 `[marketplaces]`에 확장을 선언한다.
설정에 이름이 있다는 사실과 플러그인이 실제 설치·인증되어 작업에 성공한다는 사실은 구분한다.

## 작업 파일과 문서 지원

macOS 작업 앱의 확장은 Orca 공식 카탈로그에서 누락된 항목만 설치한다.

| 기능 | 플러그인 ID |
|---|---|
| 테마·파일 아이콘 | `stablyai.orca-oled-theme`, `stablyai.orca-material-icons` |
| HTTP·서비스 파일 | `stablyai.orca-http`, `stablyai.orca-systemd` |
| 문서·표 | `stablyai.orca-docx`, `stablyai.orca-spreadsheet` |
| 이미지 주석 | `stablyai.orca-image-markup` |

설치 목록을 조회하려면 실행 중인 로컬 앱과 연결돼야 한다.
처음 연결에 실패하면 앱을 백그라운드로 열고 1초 간격으로 최대 15회 다시 확인한다.
계속 실패하면 적용을 중단한다.

이미 설치된 확장의 버전·비활성화 상태는 유지하고 목록 밖 항목을 삭제하지 않는다.
새 항목은 실행 시 공식 카탈로그가 제공하는 버전을 사용한다.
확장을 설치하는 것과 테마를 실제 선택하는 것은 별개다.

## 승인과 실패

Orca 설치 명령이 승인을 요구하면 스크립트는 자동 승인하지 않는다.
CLI가 출력한 권한과 재실행 명령을 확인한 뒤 승인하고 다시 적용한다.
한 확장이 실패해도 나머지를 처리하며, 승인 대기만 있으면 3, 일반 오류가 있으면 1로 종료한다.
실패한 적용은 다음 실행에서 누락된 항목을 다시 시도한다.

## Orca 상태 훅

macOS에서 전체 `chezmoi apply`를 실행하면 설정 배포 후 `orca agent hooks on --json`으로 상태 훅을 등록한다.
Orca에서 훅을 꺼도 다음 전체 적용 때 다시 켜진다.
Claude·Kimi·Kiro 설정에는 Orca가 생성한 훅을 유지하고 Gemini의 `~/.gemini/settings.json`은 삭제하지 않는다.
Claude의 `statusLine`은 Orca의 `claude-statusline.sh`를 호출하는 경우에만 유지한다.
OpenCode 플러그인은 Orca가 생성하고 갱신하므로 macOS에서 `~/.config/opencode/plugins`는 chezmoi가 관리하지 않는다.
등록에 실패하면 `orca agent hooks status --json`으로 에이전트별 상태를 확인한다.
훅 등록과 Codex의 훅 신뢰 승인은 별개다.
이 저장소는 작업 앱의 프로필 DB 복사나 복원 명령을 설정 배포 수단으로 사용하지 않는다.

## 구현 근거

- [Claude 연결](../../home/.chezmoiscripts/darwin/run_once_11-ai-claude.sh.tmpl), [Linux 설치·연결](../../home/.chezmoiscripts/linux/run_once_04-ai-tools.sh.tmpl)
- [Copilot MCP](../../home/dot_copilot/mcp-config.json.tmpl), [Antigravity MCP](../../home/dot_gemini/config/mcp_config.json.tmpl), [Codex 확장](../../home/dot_codex/private_config.toml.tmpl)
- [작업 앱 확장 설치](../../home/.chezmoiscripts/darwin/run_onchange_after_10-orca-plugins.sh.tmpl), [연결·승인 검사](../../tests/macos/apps/orca.sh)
- [Orca 상태 훅 등록](../../home/.chezmoiscripts/darwin/run_after_11-orca-agent-hooks.sh.tmpl), [Orca 공식 문서](https://orca.dev/docs/agents/hooks-memory)
