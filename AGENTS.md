# 心魔錄 · Agent 協調協議

主 Agent（本聊天／協調角色）負責下指示、排優先級、擋偏題。領域 Agent（如戰鬥聊天）只在邊界內實作。  
**真相來源是倉庫文件，不是某個聊天的記憶。**

---

## 角色

| 角色 | 職責 | 主要依據 |
|------|------|----------|
| **主控（Orchestrator）** | 定目標、拆任務、驗收標準、跨系統取捨 | 本檔、`docs/STYLE_CHECK.md` |
| **戰鬥（Battle）** | 只改戰鬥切片；跑 headless | `.cursor/rules/battle-agent.mdc`、§4.1 |
| **（未來）小鎮／秘境** | 另開聊天 + 專用 rule；未建立前勿假裝已有 | `STYLE_CHECK` §4 閉環 |

人手開 Godot F5＝玩法／手感驗收；Agent 不可用「我覺得可以」代替。

---

## 派工流程

1. 主控用一句話寫清：**目標、範圍、非目標、完成定義**。  
2. 戰鬥任務交給戰鬥聊天／套用 battle rule 的對話；避免兩線同時改同一批戰鬥檔。  
3. 重大改動先對 `docs/STYLE_CHECK.md` **§8**；移動硬約束則寫 **§7 筆記**。  
4. 戰鬥回報須含：改動摘要、`headless` 是否 `ALL_TESTS_PASSED`、是否待你 F5。  
5. 主控合併結論到文件或下一條任務；不要只留在聊天裡。

### 任務單模板（主控 → 戰鬥）

```text
目標：
範圍：game/scripts/** 、game/scenes/battle.tscn（必要時 STYLE_CHECK §4.1/§7/§9）
非目標：
完成定義：
  - headless ALL_TESTS_PASSED
  - （可選）你 F5 檢查：…
```

---

## 路徑邊界（速查）

| 路徑 | 擁有者 |
|------|--------|
| `game/scripts/**`、`game/scenes/battle.tscn` | 戰鬥 |
| `docs/STYLE_CHECK.md`、`docs/SETUP.md` | 主控為主；戰鬥僅在戰鬥基線變更時補註 |
| `AGENTS.md`、`.cursor/rules/**` | 主控 |
| 未來 `game/scenes/town*` 等 | 小鎮 Agent（尚未建立） |

---

## 衝突與並行

- 同一檔案同一時間只允許一條 Agent 線修改。  
- 跨戰鬥＋小鎮的需求：主控開單拆成兩段，先定接口再實作。  
- 風格爭議以 `STYLE_CHECK` 為準；不足先補文件再寫碼。

---

## 建議聊天用法

- **主控聊天**：優先級、§8 檢查、跨系統、驗收回饋轉任務。  
- **Game turn-based battle slice（或同等戰鬥聊天）**：只執行戰鬥任務單。  
- 新領域：先加 `.cursor/rules/<domain>-agent.mdc`，再開專用聊天。
