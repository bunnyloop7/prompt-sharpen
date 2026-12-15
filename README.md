# prompt-sharpen (v0.1.0)

애매하게 설명한 요청을 코딩 에이전트가 정확히 알아듣는 프롬프트 하나로 다시 써 주는 스킬입니다. 한국어·English·日本語·中文(简体/繁體) 입력과 출력을 지원합니다.

## 하는 일
1. **의도 복원**: 하고 싶은 것을 다시 정리합니다. 해석이 갈리면 후보와 가르는 기준을 보여 주고, 가장 그럴듯한 쪽으로 진행합니다. 오타·구어체도 뜻으로 복원합니다.
2. **현행 용어 매핑**: 설명을 실무자가 지금 쓰는 용어로 바꿉니다. 빨리 바뀌는 라이브러리·API·옵션은 웹에서 공식 문서로 확인하고 링크와 확인 날짜를 붙입니다. 확인 못 한 것은 "미확인"으로 표시합니다.
3. **깊이 보강**: 범위는 넓히지 않고, 원자료·방법·판정 기준을 더해 품질 기준을 올립니다.
4. **최종 프롬프트 1개**: 목표 / 배경·현재 상태 / 요구사항 / 범위 밖 / 완료 기준·검증 / 실험으로 정할 것 / 사용자 결정 필요 순서로, 바로 붙여 넣을 수 있게 냅니다.

프롬프트를 만드는 데서 끝나고, 요청된 작업 자체는 하지 않습니다. 실행까지 원하면 "바로 해"처럼 명시합니다.

## 쓰는 법
직접 부를 때만 동작합니다(자동 실행 꺼짐).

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

- 인수 없이 부르면 바로 앞 메시지의 요청을 다듬습니다.
- 설명은 요청한 언어로 나옵니다. 최종 프롬프트도 같은 언어가 기본이며, "영어로" / "in English" / "英語で" / "用英文"처럼 지정하면 그 언어로 바뀝니다.
- 중국어는 간체·번체를 구분하고, 번체는 대만 용어(軟體, 資料, 預設 등)를 씁니다.

## 설치 (PC마다 한 번)
```
pwsh -NoProfile -File tools/install-links.ps1
```
`skills/` 아래 스킬을 각 엔진의 전역 스킬 폴더(`~/.agents/skills`, `~/.claude/skills`, `~/.gemini/config/skills`, `~/.kiro/skills`)에 junction으로 연결합니다. 이 폴더를 고치면 다음 세션부터 모든 엔진에 반영됩니다. 상태만 볼 때는 `-Check`, 링크를 뗄 때는 `-Remove`를 붙입니다.
- **Antigravity**: Windows junction으로 건 스킬은 목록에 나타나지 않는 것이 self-improve-loop에서 확인되었습니다(2026-12-11).
- **Kiro CLI**: 에이전트 설정의 resources에 `skill://~/.kiro/skills/**/SKILL.md`를 따로 등록해야 합니다.

## 구조
| 경로 | 내용 |
|---|---|
| `skills/prompt-sharpen/SKILL.md` | 절차 본문 |
| `skills/prompt-sharpen/references/languages.md` | 언어 판정, 문체, 간체·번체 용어 차이, 언어별 제목 표 |
| `skills/prompt-sharpen/references/vague-phrases.md` | 네 언어의 막연한 표현을 측정 가능한 축으로 바꾸는 표 |
| `skills/prompt-sharpen/agents/openai.yaml` | Codex 표시 정보, 자동 호출 끔 |
| `tools/install-links.ps1` | 엔진별 링크 설치·확인·제거 |

## 스킬
| 스킬 | 하는 일 | 호출 |
|---|---|---|
| `prompt-sharpen` | 애매한 요청을 정확한 프롬프트 하나로 | 사용자 직접 호출 |

---

**English** — Rewrites a vague request into one precise prompt a coding agent can act on: restate intent, map to current expert terms (checked against official docs when web search is available), deepen without widening scope, and output a single paste-ready prompt. Invoke with `/prompt-sharpen <request>` (Claude Code) or `$prompt-sharpen <request>` (Codex). Explanations follow your language; add "in English" etc. to choose the prompt language.

**日本語** — 曖昧な依頼を、コーディングエージェントが正確に理解できるプロンプト1つに書き直します。意図の整理 → 現行の専門用語への対応(Web検索で公式ドキュメントを確認)→ 範囲を広げずに深掘り → そのまま貼れる最終プロンプト。`/prompt-sharpen <依頼>` で呼び出します。

**中文** — 把模糊的需求改写成编码代理能准确理解的一条提示词:复述意图 → 对照当前专业术语(可联网时用官方文档核实)→ 不扩大范围地深化 → 输出可直接粘贴的最终提示词。用 `/prompt-sharpen <需求>` 调用,支持简体与繁體。
