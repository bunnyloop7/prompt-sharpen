# prompt-sharpen 스킬 패키지 — 편집 규칙

이 폴더(`C:\AIProjects\skills\prompt-sharpen`)가 정본이다. 각 엔진은 `tools/install-links.ps1`이 만든 junction으로 `skills/` 아래를 읽으므로, 이 폴더에 체크아웃된 내용이 곧 모든 엔진이 쓰는 현재 스킬이다.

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
5. **실제 로드 확인**: 고친 뒤 엔진이 실제로 읽는지 본다.
   - `pwsh -NoProfile -File tools/install-links.ps1 -Check`
   - Claude Code: `claude -p "/prompt-sharpen <짧은 요청>"`가 스킬 절차대로 답하는지 확인한다.
