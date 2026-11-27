<div align="center">

<img src="docs/images/logo.png" width="88" alt="">

# agent-notify

**모든 AI 코딩 에이전트를 위한 Windows 알림.**<br>
Claude Code, Codex, Copilot, Cursor 같은 에이전트가 일을 끝내거나 나를 부를 때 바로 알려줘요.

[![guard](https://github.com/SeungJuAn/my-partner/actions/workflows/guard.yml/badge.svg)](https://github.com/SeungJuAn/my-partner/actions/workflows/guard.yml)
![Windows 10 | 11](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4)
![PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-5391FE)
![dependencies: 0](https://img.shields.io/badge/dependencies-0-2ea44f)
![network: none](https://img.shields.io/badge/network-none-2ea44f)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

[English](README.md) · 한국어

</div>

## 왜 만들었나요

에이전트에 일을 맡기고 다른 창에서 일하다 10분 뒤에 돌아와 보면, 9분 전에
이미 끝나 있거나 그동안 내내 승인을 기다리고 있어요. 도구마다 알려주는
방식이 다르고, 다른 창을 보고 있으면 대부분 아무 신호도 주지 않아요.

agent-notify는 각 도구의 훅에 연결해서 한 가지 모양의 Windows 알림으로
바꿔 줘요. 어떤 에이전트를 쓰든 똑같이 보이고 똑같이 동작해요.

## 기능

| | 이벤트 | 언제 |
|:-:|---|---|
| <img src="src/icons/done.png" width="40" alt=""> | **작업 완료** | 에이전트 응답이 끝났을 때. 응답 앞부분을 보여줘요. |
| <img src="src/icons/approval.png" width="40" alt=""> | **승인 대기** | 에이전트가 허락을 기다릴 때. 도구 이름만 보여주고 명령은 보여주지 않아요. |
| <img src="src/icons/question.png" width="40" alt=""> | **질문** | 에이전트가 질문했거나 계획을 확인받으려 할 때. |
| <img src="src/icons/error.png" width="40" alt=""> | **오류** | 사용량 한도 같은 오류로 에이전트가 멈췄을 때. |

- 🔔 **모든 도구가 같은 모양의 알림.** 어느 프로젝트의 어느 도구에서 왔는지
  알림에 적혀 있어요.
- 🎯 **누르면 돌아가요.** Claude Code는 VS Code에서 그 프로젝트를 열고,
  Codex는 앱에서 그 대화를 열어요.
- 🧩 **깔끔한 설치.** 스크립트가 PC에 있는 도구를 찾아서 바꿀 내용을 먼저
  보여줘요. 백업을 남기고, 제거할 때는 자기가 넣은 것만 정확히 지워요.
- 🔒 **작고, 인터넷을 안 써요.** `src/`의 PowerShell이 760줄 정도예요.
  인터넷 연결, 다운로드, 관리자 권한, 의존성이 없어요.
- 🎨 **내 방식대로.** 평범한 알림 말고 다른 걸 원하면, 이벤트를 내 프로그램이
  받게 할 수 있어요. 데스크톱 펫, 트레이 아이콘, 책상 위 조명 같은 것들이요.
  [docs/events.md](docs/events.md)를 보세요.
- 🌐 **한국어와 영어.** Windows 표시 언어를 따라가요.

## 지원 도구

| 도구 | 완료 | 승인 | 질문 | 오류 |
|---|:-:|:-:|:-:|:-:|
| Claude Code | ✅ | ✅ | ✅ | ✅ |
| Codex | ✅ | ✅ | — | — |
| GitHub Copilot CLI | ✅ | ✅ | ✅ | ✅ |
| Cursor | ✅ | — | — | ✅ |
| Gemini CLI | ✅ | ✅ | — | — |
| Qwen Code | ✅ | ✅ | — | ✅ |
| Factory Droid | ✅ | ✅ | ✅ | — |
| Cline | ✅ | — | — | — |
| Auggie | ✅ | — | — | ✅ |

Devin과 Continue는 Claude Code의 훅을 그대로 실행해서, Claude Code를
연결하면 같이 동작해요. 줄표(—)는 그 도구에 해당 훅이 없다는 뜻이에요.

> [!IMPORTANT]
> **지금까지 실제 도구로 시험한 건 Claude Code 어댑터뿐이에요.** 나머지는
> 각 도구의 문서를 보고 만들었고 예시 입력으로만 시험했어요. 도구별 자세한
> 내용은 [docs/tools.md](docs/tools.md)에 있어요. 써 보셨다면 어땠는지
> 이슈로 알려 주세요.

## 빠른 시작

먼저 [설치 전 주의사항](#설치-전-주의사항)을 읽어 주세요. 짧고 중요해요.

### 모든 도구: 설치 스크립트

```powershell
git clone https://github.com/SeungJuAn/my-partner
cd my-partner
# 미리보기: 바뀔 내용만 보여주고 아무것도 안 바꿔요
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -WhatIf
# 설치
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

스크립트가 찾은 도구와 할 일을 보여주고, 바꾸기 전에 물어봐요. 도구를 직접
고르려면 `-Target claude,cursor`처럼 `-Target`을 붙이세요. `-Yes`를 붙이면
묻지 않고 진행해요.

몇몇 도구는 한 단계가 더 필요해요.

- **Codex**는 새 훅을 승인해야 실행해요. 앱은 설정 → Hooks, CLI는
  `/hooks`에서 승인하세요.
- **Copilot CLI**는 시작할 때 훅을 읽어요. 다시 시작하세요.
- **Claude Code**는 새 세션부터 훅이 적용돼요.

### Claude Code만: 플러그인

```text
/plugin marketplace add SeungJuAn/my-partner
/plugin install agent-notify@agent-notify
```

VS Code 확장에서는 `/plugins`를 입력하고 **Marketplaces**와 **Plugins** 탭을
쓰면 돼요.

<details>
<summary>설치 스크립트가 바꾸는 것</summary>

| 위치 | 내용 |
|---|---|
| `%LOCALAPPDATA%\agent-notify\app` | `src/` 복사본 |
| `~/.claude/settings.json` | 훅 항목 추가, 옆에 백업 저장 |
| `~/.codex/hooks.json` | 훅 항목 추가, 백업 |
| `~/.copilot/hooks/agent-notify.json` | 전용 훅 파일 |
| `~/.cursor/hooks.json` | 훅 항목 추가, 백업 |
| `~/.gemini/settings.json`, `~/.qwen/settings.json`, `~/.augment/settings.json` | 훅 항목 추가, 백업 |
| `~/.factory/settings.json` 또는 `hooks.json` | 훅 항목 추가, 백업 |
| `Documents\Cline\Hooks\TaskComplete.ps1` | 작은 스크립트. 그 자리에 파일이 없을 때만 |

PC에서 찾은 도구만 건드려요. 다른 설정과 훅은 그대로 둬요. 설정 파일이
일반 JSON이 아니면(예: 주석이 들어 있으면) 건드리지 않고 그렇다고
알려줘요.

실행 중에는 `%LOCALAPPDATA%\agent-notify`에 써요. 직접 만든 `config.json`과
`recent\` 안의 작은 표시 파일이 여기에 있어요.

</details>

## 설치 전 주의사항

> [!WARNING]
> **이 도구는 에이전트가 멈추거나 나를 부를 때마다 내 권한으로 스크립트를
> 실행해요.** 이 저장소에서만 받고, 설치 전에 코드를 읽어 보세요. 포크나
> 재업로드본은 직접 읽어 보기 전까지 믿지 마세요. 이 프로젝트는
> `irm … | iex` 같은 한 줄 설치를 절대 요구하지 않아요.

> [!CAUTION]
> **한 이벤트에 알림이 두 번 올 수 있어요.** Claude Code 플러그인과
> 스크립트를 둘 다 설치했거나, 이미 다른 알림 훅을 쓰고 있거나, 도구 자체
> 알림(Codex, VS Code)이 켜져 있을 때 그래요. 하나만 남기세요.

> [!NOTE]
> **비공식 도구예요.** 어느 도구의 제작사와도 관계가 없고, 보증이나 후원도
> 받지 않아요. 제품 이름은 각 회사의 상표이고, 이 도구가 무엇과 함께
> 쓰이는지 설명하려고만 썼어요.

알아 두면 좋은 것:

- **알림에 응답 앞부분과 질문 내용이 보여요.** 화면 공유나 발표 중이라면
  `"showResponseText": false`로 꺼 두세요. 승인 알림에는 명령이나 경로가
  절대 보이지 않아요.
- **훅은 바뀌어요.** 이 도구들은 아직 새롭고 훅 형식이 자주 바뀌어요.
  그쪽이 업데이트되면, 여기서 고칠 때까지 해당 어댑터의 알림이 안 올 수
  있어요.
- **회사 PC:** 다른 프로그램이 PowerShell을 실행하는 걸 보안 프로그램이
  경고할 수 있어요. 먼저 IT 담당자에게 확인하세요.
- Windows **방해 금지 모드**에서는 알림이 숨겨져요.
- **누르면 편집기나 앱이 열려요. 터미널은 아니에요.** 터미널에서 돌린
  세션은 어느 프로젝트였는지만 알림으로 알려줘요.

## 동작 방식

```mermaid
flowchart LR
    tools["Claude Code · Codex · Copilot<br/>Cursor · Gemini CLI · …"] -->|"도구의 훅<br/>(stdin JSON)"| notify["src/notify.ps1"]
    notify --> adapter["src/adapters/*.ps1<br/>(도구마다 하나)"]
    adapter -->|"완료 · 승인 · 질문<br/>오류 · 작업 시작"| event["공통 이벤트 하나"]
    event -->|기본| toast["Windows 알림"]
    event -->|"화면이 켜져 있으면"| inbox[("inbox/*.json")]
    inbox --> display["내가 만든 화면<br/>(펫, 트레이 아이콘, …)"]
```

`notify.ps1`은 아무것도 출력하지 않고 항상 0으로 끝나요. 알림에 문제가
생겨도 에이전트 작업은 방해하지 않아요. 2초 안에 두 번 온 같은 이벤트는 한
번만 보여줘요.

## 내 방식대로 만들기

**화면(display)** 은 Windows 알림 대신 이벤트를 받는 프로그램이에요.
실행되는 동안 정해진 이름의 뮤텍스를 잡고 있고, inbox 폴더의 작은 JSON
파일을 읽어요. 규칙은 그게 전부예요.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File examples\console-display.ps1
```

[examples/console-display.ps1](examples/console-display.ps1)은 50줄 정도의
동작하는 화면이에요. 이벤트 형식은 [docs/events.md](docs/events.md)에
있어요. 화면만 받는 `working`(작업 시작) 이벤트도 거기에 설명돼 있어요.

## 설정

`%LOCALAPPDATA%\agent-notify\config.json`을 만들면 돼요. 빠진 항목은
기본값을 써요.

```json
{
  "language": "auto",
  "showResponseText": true,
  "sound": true,
  "toast": true,
  "toastWithDisplay": false,
  "dedupeSeconds": 2,
  "sources": { "cursor": false }
}
```

| 항목 | 뜻 |
|---|---|
| `language` | `auto`(Windows 표시 언어), `en`, `ko` |
| `showResponseText` | `false`면 응답·질문·오류 내용을 이벤트에 넣지 않아요 |
| `sound` | 알림 소리 내기 |
| `toast` | `false`면 Windows 알림을 아예 띄우지 않아요 |
| `toastWithDisplay` | `true`면 화면이 켜져 있어도 Windows 알림을 같이 띄워요 |
| `dedupeSeconds` | 이 시간 안에 다시 온 같은 이벤트는 버려요 (`0`이면 끔) |
| `sources` | 도구 이름을 `false`로 두면 그 도구를 꺼요. 이름은 [docs/tools.md](docs/tools.md)에 있어요 |

## 제거

- **스크립트:**
  `powershell -NoProfile -ExecutionPolicy Bypass -File .\uninstall.ps1`.
  `-WhatIf`를 붙이면 미리보기, `-Purge`를 붙이면 `config.json`까지 지워요.
- **플러그인:** `/plugin uninstall agent-notify`.

## 자주 묻는 질문

<details>
<summary><b>내 코드나 프롬프트가 어디로 전송되나요?</b></summary>

아니요. 인터넷 통신 코드가 아예 없어요. 그런 코드가 들어오면 CI
검사(`tools/guard.ps1`)가 실패해요. 내가 보낸 프롬프트는 이벤트에도 넣지
않아요.
</details>

<details>
<summary><b>왜 .exe가 아니라 PowerShell인가요?</b></summary>

내 PC에서 무엇이 실행되는지 직접 읽어 볼 수 있게 하려고요. 실행 파일은
그냥 믿고 써야 하지만, 스크립트는 한 줄씩 확인할 수 있어요. 대신 이벤트마다
PowerShell이 켜지는 데 0.5초쯤 걸려요. 백그라운드에서 돌아요.
</details>

<details>
<summary><b>내가 쓰는 도구가 목록에 없어요.</b></summary>

에이전트가 멈출 때 명령을 실행할 수 있는 도구라면 아마 추가할 수 있어요.
어댑터 쓰는 법은 [CONTRIBUTING.md](CONTRIBUTING.md)에 있어요. 작은 파일
하나와 예시 입력이면 돼요.
</details>

<details>
<summary><b>알림이 두 번씩 와요.</b></summary>

같은 이벤트를 두 군데서 알리고 있어요. 플러그인과 스크립트를 둘 다 썼거나,
예전에 직접 넣은 훅이 남아 있거나, 도구 자체 알림이 켜져 있는 경우예요.
하나만 남기세요.
</details>

<details>
<summary><b>macOS나 Linux는요?</b></summary>

지원하지 않아요. 스크립트는 Windows PowerShell용이고 알림은 Windows
알림이에요.
</details>

## 앞으로

약속이 아니라 아이디어예요. 원하는 게 있으면 이슈로 알려 주세요.

- [ ] 어댑터마다 실제 도구로 확인하기
- [ ] OpenCode와 Amp (훅 명령 대신 작은 플러그인이 필요해요)
- [ ] 터미널에서 돌린 세션은 터미널 창을 앞으로 띄우기
- [ ] winget이나 Scoop 패키지

## 기여

이슈와 PR 환영해요. 특히 어댑터가 실제 도구에서 어떻게 동작했는지 알려
주시면 큰 도움이 돼요. 이 코드는 다른 사람 PC에서 돌아가서 규칙이 엄격해요.
먼저 [CONTRIBUTING.md](CONTRIBUTING.md)를 읽어 주세요. 보안 문제는 이슈로
올리지 말고 [SECURITY.md](SECURITY.md)대로 알려 주세요.

## 라이선스

[MIT](LICENSE)
