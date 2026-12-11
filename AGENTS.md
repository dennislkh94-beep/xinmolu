# 心魔錄 · Agent 協調協議

主 Agent（本聊天／協調角色）負責下指示、排優先級、擋偏題。領域 Agent（如戰鬥聊天）只在邊界內實作。  
**真相來源是倉庫文件，不是某個聊天的記憶。**

---

## 角色

| 角色 | 職責 | 主要依據 |
|------|------|----------|
| **主控（Orchestrator）** | 定目標、拆任務、驗收標準、跨系統取捨 | 本檔、[`docs/STYLE_CHECK.md`](docs/STYLE_CHECK.md) 入口路由 |
| **戰鬥（Battle）** | 只改戰鬥切片；跑 headless | `.cursor/rules/battle-agent.mdc`、[`docs/style/COMBAT.md`](docs/style/COMBAT.md) |
| **小鎮（Town）** | 只改城鎮 hub／名冊／祭壇／出征回城契約；可選 town headless | `.cursor/rules/town-agent.mdc`、`DEV_PROGRESS` PHASE 2、`DUOJI.md`、[`GROWTH.md`](docs/GROWTH.md)（異化槽／成長）、[`docs/style/EXPEDITION.md`](docs/style/EXPEDITION.md) |
| **（未來）秘境探索** | 另開聊天 + 專用 rule；未建立前勿假裝已有 | 入口路由加冊；理想閉環見 `COMBAT`／`EXPEDITION`；P3+ |

人手開 Godot F5＝玩法／手感驗收；Agent 不可用「我覺得可以」代替。

---

## 風格文件調用（強制）

完整路由表見 [`docs/STYLE_CHECK.md`](docs/STYLE_CHECK.md)。摘要：

1. **先讀入口**，再只打開必讀／條件加讀分冊；**禁止**預設整讀 `docs/style/`。  
2. 重大改動：入口 → [`CHECKLIST`](docs/style/CHECKLIST.md) → [`CORE`](docs/style/CORE.md) → 域冊。  
3. 移動硬約束：改現行分冊＋在 [`HISTORY.md`](docs/style/HISTORY.md) **追加一行**。  
4. 數字 → `COMBAT_MATH`；進度勾選 → `DEV_PROGRESS`；奪基規則 → `DUOJI`。

---

## 派工流程

1. 主控用一句話寫清：**目標、範圍、非目標、完成定義**。  
2. 戰鬥任務交給戰鬥聊天／套用 battle rule 的對話；避免兩線同時改同一批戰鬥檔。  
3. 重大改動先對 [`docs/style/CHECKLIST.md`](docs/style/CHECKLIST.md)；移動硬約束則寫 [`docs/style/HISTORY.md`](docs/style/HISTORY.md)。  
4. 戰鬥回報須含：改動摘要、`headless` 是否 `ALL_TESTS_PASSED`、是否待你 F5。  
5. 主控合併結論到文件或下一條任務；不要只留在聊天裡。

### 任務單模板（主控 → 戰鬥）

```text
目標：
範圍：game/scripts/** 、game/scenes/battle.tscn（必要時 style/COMBAT.md、EXPEDITION.md）
非目標：
完成定義：
  - headless ALL_TESTS_PASSED
  - （可選）你 F5 檢查：…
```

---

## 路徑邊界（速查）

| 路徑 | 擁有者 |
|------|--------|
| `game/scripts/**`（戰鬥／遭遇／結算等）、`game/scenes/battle.tscn` | 戰鬥 |
| `game/scenes/town*`、`game/scripts/town_*.gd`、`game/scripts/game_session.gd`、`game/scripts/headless_town_test.gd` | 小鎮 |
| `docs/STYLE_CHECK.md`、`docs/style/**`、`docs/SETUP.md`、`docs/DEV_PROGRESS.md` | 主控為主；戰鬥／小鎮僅在各自基線／PHASE 勾選變更時補註 |
| `AGENTS.md`、`.cursor/rules/**` | 主控 |

---

## 衝突與並行

- 同一檔案同一時間只允許一條 Agent 線修改。  
- 跨戰鬥＋小鎮的需求：主控開單拆成兩段，先定接口再實作。  
- 風格爭議以 `STYLE_CHECK` 入口＋分冊為準；不足先補文件再寫碼。

---

## 建議聊天用法

- **主控聊天**：優先級、CHECKLIST、跨系統、驗收回饋轉任務。  
- **戰鬥聊天**：只執行戰鬥任務單（`.cursor/rules/battle-agent.mdc`）。  
- **小鎮聊天**：只執行城鎮任務單（`.cursor/rules/town-agent.mdc`）；跨戰鬥 I/O 先由主控開單。  
- 新領域：先加 `.cursor/rules/<domain>-agent.mdc`＋必要時新 style 分冊，再開專用聊天。

### 任務單模板（主控 → 小鎮）

```text
目標：
範圍：game/scenes/town* 、game/scripts/town_*.gd 、game/scripts/game_session.gd（必要時 DEV_PROGRESS P2／DUOJI／style/EXPEDITION）
非目標：
完成定義：
  - （可選）town headless ALL_TESTS_PASSED
  - 你 F5：名冊→啟程→戰鬥→回城…
```

---

## 全域 GameDev Agent Skills（本機）

來源：[awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills)。已以 **user-global** 裝給 Cursor（`%USERPROFILE%\.agents\skills\`），不綁本 repo。

| 類別 | 已裝 |
|------|------|
| **Router** | `router`（依題目分派其他 skill） |
| **Godot** | `godot-*` 全套（含 `godot-gdscript`、`godot-gdscript-headless-testing` 等） |
| **Workflows** | `game-docs`、`prototype-fast`、`game-jam` |
| **Genre／Disciplines** | `rpg`；以及 `game-feel`、`game-ui-ux`、`save-systems`、`dialogue-systems`、`input-systems`、`level-design`、`game-ai`、`performance-optimization`、`create-game-assets` |

用法：對話裡可 `/skill-name`（如 `/godot-gdscript`），或讓 Agent 依描述自動選；不確定時先走 `router`。  
更新：`npx skills update -g`。清單：`npx skills list -g`。未裝齊 79 個（避免 listing 預算爆掉）；缺某個再 `npx skills add gamedev-skills/awesome-gamedev-agent-skills -a cursor -g -y --skill <name>`。
