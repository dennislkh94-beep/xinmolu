# 戰鬥切片 · 抉擇紀錄與分析

> **用途**：驗證設計初衷——獻祭非惟一解、團滅機會不過低、技能／獻祭對象不過熱或過冷。  
> **資料**：本地 JSONL（`user://playtest_events.jsonl`），不接雲端。  
> **分析**：[`tools/analyze_playtest.py`](../tools/analyze_playtest.py)

試玩前請告知玩家：會寫入**匿名操作紀錄**（無姓名；僅 session／run id 與戰鬥抉擇）。

---

## 1. 設計假說與 KPI 門檻

小樣本先當**警示帶**，不是統計顯著性。建議凑滿約 **10+ 完整 run**（或 3 人 × 3 趟）再調參。

| 假說 | 主指標 | 通過帶 | 偏離時優先調 |
|------|--------|--------|--------------|
| 獻祭非惟一解 | 通關趟中用過獻祭的比例；無獻祭通關率 | 獻祭使用約 **25%–70%**；無獻祭通關 ≥ **20%** | 敵強度、血祭爆發、道基詞條 |
| 團滅不過低 | `campaign_wipe` / `campaign_clear` / `reset` | 團滅率約 **15%–40%**；失敗多落在後關 | 關卡血量、頭目、走火／獻祭代償 |
| 技能不過熱 | 各 `skill_id` 佔該道基 `action_skill` 比例 | 單技 ＜ **55%**；＜ **10%** 標冷 | 倍率、心魔代價、射程、治療 |
| 獻祭對象／儀軌 | `victim_dao` × `rite` | 單一 dao 作牲 ＜ **60%**；血祭與道基在有祭趟內皆 ≥ **25%** | 儀軌收益、强逼機率、药修補償 |
| 調息／走火有感 | 每通關趟 `action_breathe`／`collapse` | 調息中位數 ≥ **1**；走火不可≈0，也不可每回合 | 心魔增速、調息減量 |

輔助（不解讀為單獨否決）：强逼失敗率、換欄移動、血餘丹使用、關末 HP／心魔快照。

分析腳本對每項印 `PASS` / `WARN` / `FAIL`。

---

## 2. 事件綱要（schema 1）

只在**已承諾抉擇**結算時寫入。不記錄 hover、非法點擊。

共用欄位：`ts`, `schema`, `session_id`, `run_id`, `stage_id`, `event`, `build`, 其餘見下。

| event | 時機 | 關鍵欄位 |
|-------|------|----------|
| `run_start` | 戰役開始 | `familiarity`（`first`／`familiar`／`unspecified`） |
| `run_end` | 通關／團滅／重置 | `outcome`（`clear`／`wipe`／`reset`）, `stages_cleared`, `sacrifice_used` |
| `stage_start` | 進關 | `stage_index`, `title` |
| `stage_end` | 本關勝負 | `winner`, `round_index`, `party`（HP／心魔摘要） |
| `action_skill` | 技能命中結算前／後 | `actor_id`, `dao`, `skill_id`, `target_id`, `target_side` |
| `action_move` | 移動成功 | `actor_id`, `from_x/y`, `to_x/y`, `column_changed`, `heart_demon_gained` |
| `action_breathe` | 調息 | `actor_id`, `relieved`, `heart_demon` |
| `sacrifice_attempt` | 强逼擲骰（自願可不發或 `self:true` 成功） | `self`, `actor_id`, `victim_id`, `victim_dao`, `chance`, `success` |
| `sacrifice_success` | 儀軌成功 | `rite`, `victim_id`, `victim_dao`, `forced` |
| `collapse` | 走火 | `actor_id`, `target_id`, `hit_ally` |
| `blood_pill` | 血餘丹 | `actor_id`, `target_id`, `healed` |

實作：Autoload [`PlaytestTelemetry`](../game/scripts/playtest_telemetry.gd)；埋點在 [`battle_controller.gd`](../game/scripts/battle_controller.gd)。`--headless` 時預設關閉寫入。

---

## 3. 試玩協議

1. 每位玩家至少 **3 趟**完整三關戰役（可含失敗）。  
2. 開打前設定熟悉度（編輯器遠端或開打前改 `PlaytestTelemetry.familiarity` 為 `first`／`familiar`；預設 `unspecified`）。  
3. 玩完後問卷三題（與 JSONL 對照）：  
   - 最常用的技能是？  
   - 若不准獻祭，你覺得還打不打得過？  
   - 難度：太易／剛好／太難  
4. 收集各機器 `user://playtest_events.jsonl`（路徑會印在戰鬥日誌），集中後跑分析腳本。  
5. 調參後換 `build` 字串或清檔再測一輪；結論寫入本文「已採納調參」或 [`style/HISTORY.md`](style/HISTORY.md)。

### 已採納調參

| 日期 | 依據 | 改動 |
|------|------|------|
| （尚無） | | |

---

## 4. 決策流

1. 指標 `WARN`／`FAIL` → 對假說，先改 [`COMBAT_MATH.md`](COMBAT_MATH.md)／遭遇與獻祭常數。  
2. 避免單次手感誤判；熟人試玩團滅率可略低於 15%，但通關若接近 100% 仍應警惕。  
3. 不為此加遠端後台或即時儀表板（切片範圍外）。
