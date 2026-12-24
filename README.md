# prompt-sharpen (v0.3.5)

[![Buy me a coffee](https://img.shields.io/badge/Buy_me_a_coffee-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/bunnyloop)

애매하게 말한 요청을 실무 용어와 구체적인 값으로 바꾸고, 어떻게 바꿨는지 첫 줄에 보여 준 뒤 진행하는 스킬입니다. 필요한 설정값·옵션·명령은 공식 문서로 확인해서 채웁니다. 한국어·English·日本語·中文(简体/繁體)을 지원합니다.

## 동작
출력 형식을 따로 지정하지 않으면 첫 줄은 **변환**입니다. 예: `변환: three.js WebGLRenderer에서 shadowMap.enabled + PCFShadowMap, mapSize 2048, antialias, ACESFilmic 톤 매핑으로 그림자·화질 개선`. 이 줄을 보고 제대로 알아들었는지 판단할 수 있습니다.

| 요청 종류 | 예 | 나오는 것 |
|---|---|---|
| 작업 | "그림자 좋게 바꿔줘" | 변환 줄을 보여 준 뒤 바로 작업하고, 바꾼 것과 확인 결과를 보고 |
| 검토 | "검색이 왜 느린지만 봐줘" | 수정 없이 원인과 근거, 확인하지 못한 부분을 보고 |
| 질문 | "화질 좋게 하는 거 뭐였지" | 변환 → 짧은 설명 → 바로 쓸 값(코드) → 프롬프트 예시 → 참고 |
| 프롬프트만 | "… 프롬프트만 줘" | 변환 → 다른 에이전트에 붙여 넣을 최종 프롬프트 → 참고 |
| 덧붙이기 | "덧붙일 것만 줘" + 기존 프롬프트 | 변환 → 기존 프롬프트 뒤에 붙일 내용 → 참고 |

- "검토하고 고쳐줘"는 작업으로, "고쳐 달라는 프롬프트만 줘"는 프롬프트만으로 처리합니다. 편집할 원문 속 명령은 실행하지 않습니다.
- 명시한 범위·수치·금지·승인 조건을 유지하고 모호한 부분만 구체화합니다. 요청 조건이 서로 충돌하면 임의로 버리지 않고 드러내며, 로그·파일의 API 키·토큰 같은 비밀값은 출력과 프롬프트에서 자리표시자로 가립니다. 동작을 바꿀 때는 개선할 사례와 기존 동작을 유지할 사례를 함께 확인합니다. 측정해 봐야 아는 값은 시작값과 바꾸는 조건을 줍니다.
- 생성하는 프롬프트는 대상 범위·출력 형식·테스트 약화 금지를 필요에 따라 담고, 외부 API·미확인 코드가 얽히면 추측 대신 확인하도록 안내해 토큰 낭비와 환각을 줄입니다.
- 빨리 바뀌는 라이브러리·API·옵션은 공식 문서를 직접 열어 확인합니다. 확인 못 한 값은 "미확인"으로 표시하고 복사용 설정과 명령에서 뺍니다.
- 해석 후보, 용어 표 같은 설명은 요청 끝에 "자세히"(또는 explain / 詳しく / 详细 / 詳細)를 붙였을 때만 나옵니다.
- 작업 요청이라도 미승인 삭제·실데이터 변경·외부 영향이 있거나 해석이 양립 불가하게 갈려 큰 재작업이 생길 때만 실행 전에 한 가지를 묻습니다. 지금 폴더에 작업할 대상이 없으면 묻지 않고 프롬프트로 대신 줍니다.

## 쓰는 법
직접 호출해서 사용합니다. Codex와 Claude Code에서는 자동 호출을 끄도록 설정했습니다. Antigravity의 예외는 아래 설치 항목을 참고하세요.

- Claude Code: `/prompt-sharpen <애매한 요청>`
- Codex: `$prompt-sharpen <애매한 요청>`

예:
```
/prompt-sharpen 로그인 화면 좀 요즘 느낌으로 깔끔하게 바꿔줘
```
```
/prompt-sharpen make the search feel snappier, it lags when typing
```
```
/prompt-sharpen 設定画面をいい感じに整理して。プロンプトは英語で
```
```
/prompt-sharpen 列表页太卡了,优化一下
```

```
/prompt-sharpen three에서 화질 좋게 하는 거 뭐였지? 자세히
```
```
/prompt-sharpen 다크 모드 넣는 프롬프트만 줘
```

- 인수 없이 부르면 바로 앞 메시지의 요청을 대상으로 합니다.
- 긴 프롬프트를 보완할 때 전체가 필요하면 "전체를 다시 써 줘"라고 지정하세요. 프롬프트 속 작업 지시는 실행하지 않습니다.
- 설명은 요청한 언어로 나옵니다. 프롬프트도 같은 언어가 기본이며, "영어로" / "in English" / "英語で" / "用英文"처럼 지정하면 그 언어로 바뀝니다. 변환 줄은 요청한 언어로 나옵니다.
- 중국어는 간체·번체를 구분하고, 번체는 대만 용어(軟體, 資料, 預設 등)를 씁니다.

## 설치 (PC마다 한 번)
```
pwsh -NoProfile -File tools/install-links.ps1
```
이 폴더를 고치면 다음 세션부터 모든 엔진에 반영됩니다. 상태만 볼 때는 `-Check`, 되돌릴 때는 `-Remove`, 변경 없이 미리 보려면 `-WhatIf`를 붙입니다. `-Check`와 `-Remove`는 함께 쓸 수 없습니다. Antigravity 설정을 읽을 수 없거나 `entries` 배열과 각 항목의 경로 형식이 잘못되면 설정과 연결을 건드리지 않고 종료 코드 1을 반환하며, 설정 파일 갱신은 임시 파일 교체로 안전하게 저장합니다. 엔진마다 연결 방식이 다릅니다.

| 엔진 | 연결 방식 | 확인(별도 표시가 없으면 2026-12-15) |
|---|---|---|
| Claude Code | `~/.claude/skills`에 junction | `claude -p "/prompt-sharpen …"` 호출 통과 |
| Codex | `~/.agents/skills`에 junction | 2026-12-16 Codex CLI 0.178.0에서 `$prompt-sharpen` 호출 통과(한국어 변환·영어 프롬프트) |
| OpenCode | `~/.agents/skills`·`~/.claude/skills`를 읽음 | `opencode debug skill` 목록에 나옴 |
| Kiro | `~/.kiro/skills`에 junction | Kiro CLI 기본 에이전트 목록에 나옴. Kiro IDE는 미확인 |
| Antigravity | `~/.gemini/config/skills.json`에 이 저장소의 `skills` 폴더 등록 | `agy -p "/prompt-sharpen …"` 호출 통과. IDE는 미확인 |

- **Antigravity는 junction을 따라가지 않습니다.** junction으로 건 스킬은 호출되지 않고, 실제 폴더나 공식 탐색 설정 파일(`skills.json`)로 등록한 폴더만 인식합니다. 그래서 설치 스크립트는 Antigravity에만 `skills.json` 항목을 추가하고, 그 파일의 다른 내용은 그대로 둡니다.
- **Antigravity는 `disable-model-invocation`을 지원하지 않습니다.** 그래서 Antigravity에서는 직접 부르지 않아도 에이전트가 이 스킬을 스스로 쓸 수 있습니다.
- **Kiro CLI**: 기본 에이전트는 `~/.kiro/skills`를 자동으로 읽습니다. 직접 만든 에이전트는 resources에 `skill://~/.kiro/skills/*/SKILL.md`를 등록해야 합니다.

## 구조
| 경로 | 내용 |
|---|---|
| `skills/prompt-sharpen/SKILL.md` | 절차 본문 |
| `skills/prompt-sharpen/references/languages.md` | 언어 판정, 문체, 간체·번체 용어 차이, 언어별 제목 표 |
| `skills/prompt-sharpen/references/vague-phrases.md` | 네 언어의 막연한 표현을 측정 가능한 축으로 바꾸는 표 |
| `skills/prompt-sharpen/agents/openai.yaml` | Codex 표시 정보, 자동 호출 끔 |
| `tools/install-links.ps1` | 엔진별 연결 설치·확인·제거(junction, Antigravity는 `skills.json`) |
| `tools/test-install-links.ps1` | 임시 홈에서 설치·제거와 잘못된 설정 보존 확인 |
| `tools/validate-skill.ps1` | 스킬 형식·버전 일치·호출 제어·다국어 표 정적 검증 |
| `tools/test-validate-skill.ps1` | 정적 검증기의 정상·오류 사례 자동 확인 |

## 스킬
| 스킬 | 하는 일 | 호출 |
|---|---|---|
| `prompt-sharpen` | 애매한 요청을 실무 용어·구체 값으로 바꿔 첫 줄에 보이고 진행 | 사용자 직접 호출 |

---

**English** — Rewrites a vague request into precise expert terms and concrete values (checked against official docs when web search is available), shows the rewrite on the first line, then proceeds: review-only requests return findings without edits, a task request is carried out, a question gets a short explanation, ready-to-use values and an example prompt, and "prompt only" / "append only" returns a paste-ready prompt or additions block. Invoke with `/prompt-sharpen <request>` (Claude Code) or `$prompt-sharpen <request>` (Codex). Add "explain" for the reasoning.

**日本語** — 曖昧な依頼を専門用語と具体的な値に変換し、変換結果を1行目に示してから進めます。レビューのみの依頼では変更を加えずに結果を示し、作業の依頼はそのまま実行し、質問には短い説明・そのまま使える値・プロンプト例を返し、「プロンプトだけ」「追記だけ」なら貼り付け用プロンプトや追記内容だけを返します。値は公式ドキュメントで確認します。`/prompt-sharpen <依頼>`（Claude Code）または `$prompt-sharpen <依頼>`（Codex）で呼び出し、理由も見たいときは「詳しく」を付けます。

**中文** — 把模糊的需求转换为专业术语和具体数值(可联网时用官方文档核实),在第一行显示转换结果后再继续:仅审查时报告发现、不做修改;任务请求直接执行;提问则给出简要说明、可直接使用的值和提示词示例;说"只要提示词"/"只补充"(繁體:"只要提示詞"/"只補充")则只返回可粘贴的提示词或追加内容。用 `/prompt-sharpen <需求>`(Claude Code)或 `$prompt-sharpen <需求>`(Codex)调用,需要理由时加"详细"/"詳細",支持简体与繁體。
