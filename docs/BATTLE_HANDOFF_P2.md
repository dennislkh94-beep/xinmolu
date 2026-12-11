# 戰鬥任務單 · P2 出征／回城 I/O（已落地）

> 主控 → 戰鬥；範圍僅信封銜接。城鎮 UI 屬小鎮 Agent。

## 目標

出征讀 `GameSession.outbound`；CLEARED／FAILED 結算確認後寫 `inbound` 並回 `town.tscn`。

## 範圍

- `game/scripts/battle_controller.gd`（讀 outbound、回城）
- `game/scripts/battle_state.gd`（`make_ally_from_roster_entry`／`roster_members` 參數、`skill_tag` 標記）
- `game/scripts/skill_data.gd`（`SkillTag` 五類）

## 非目標

- 城鎮 UI、奪基數值表擴充、探索房圖

## 完成定義

- [x] 有 outbound 時用名冊成員開戰；無則預設三人（相容 headless／直接開 battle）
- [x] 末關勝／任一關敗：結算確認 → `write_inbound` → `town.tscn`
- [x] 技能五類標籤可供改命預覽
- [ ] 你 F5：小鎮啟程 → 打完／敗北 → 回城摘要
