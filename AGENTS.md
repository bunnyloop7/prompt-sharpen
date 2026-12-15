# prompt-sharpen 스킬 패키지 — 편집 규칙

이 폴더(`C:\AIProjects\skills\prompt-sharpen`)가 정본이다. 각 엔진은 `tools/install-links.ps1`이 만든 연결로 `skills/` 아래를 읽으므로, 이 폴더에 체크아웃된 내용이 곧 모든 엔진이 쓰는 현재 스킬이다. 대상 엔진은 Codex, Claude Code, Antigravity, OpenCode, Kiro 다섯 개다. Antigravity는 junction을 따라가지 않으므로 `~/.gemini/config/skills.json` 항목으로 연결한다(2026-12-15 `agy` 1.5.31에서 확인).

## 고치는 절차
1. **branch**: 이 폴더는 `main`을 체크아웃해 둔다. 고칠 때는 작업 branch(가능하면 동기화 폴더 밖 worktree)에서 고치고, `main` 통합은 사용자 승인 뒤에만 한다.
2. **형식**: 엔진은 못 읽는 스킬을 오류 없이 빼 버린다. 다음을 지킨다.
   - `SKILL.md`·`agents/openai.yaml`은 LF 줄바꿈(`.gitattributes`가 강제).
   - frontmatter 키는 `name`, `description`, `license`, `allowed-tools`, `metadata`, `disable-model-invocation`만. `name`은 폴더명과 같다.
   - `description`은 1,024자 이하, `<`·`>` 금지, 큰따옴표로 감싼다.
   - 사용자 전용 표시 2종은 짝으로 둔다: `disable-model-invocation: true` ↔ `openai.yaml`의 `policy.allow_implicit_invocation: false`.
   - `openai.yaml`의 `short_description`은 25~64자, `default_prompt`에 `$prompt-sharpen`을 넣는다.
3. **버전**: 동작이 바뀌면 `metadata.version`과 `README.md` 첫 줄 버전을 함께 올린다.
4. **언어**: 네 언어(한국어·English·日本語·中文 简/繁)를 모두 지원해야 한다. 출력 문구나 제목을 더하면 `references/languages.md`의 표에 다섯 칸(한·영·일·简·繁)을 모두 채운다.
5. **실제 로드 확인**: 고친 뒤 엔진이 실제로 읽는지 본다. Git Bash에서 실행할 때는 `/prompt-sharpen`이 경로로 바뀌지 않게 `MSYS_NO_PATHCONV=1`을 둔다.
   - `pwsh -NoProfile -File tools/install-links.ps1 -Check`
   - Claude Code: `claude -p "/prompt-sharpen <짧은 요청>"`가 스킬 절차대로 답한다.
   - Antigravity: `agy -p "/prompt-sharpen <짧은 요청>"` 뒤 `~/.gemini/antigravity-cli/log/` 최신 로그에 `expanded slash command "prompt-sharpen" (skill)`이 있다. 모델에게 스킬 목록을 묻는 방식은 쓰지 않는다(2만 토큰 예산을 넘으면 목록에서 빠진다).
   - OpenCode: `opencode debug skill` 목록에 나온다.
   - Kiro CLI: 기본 에이전트로 스킬 목록에 나온다.
   - Codex: `codex exec '$prompt-sharpen <짧은 요청>'`가 스킬 절차대로 답한다.
6. **설치 스크립트를 고쳤으면** 실제 홈이 아니라 `-HomeDir <임시 폴더>`로 설치·`-Check`·재실행·`-Remove`를 pwsh와 Windows PowerShell 5.1 둘 다에서 시험한다.
