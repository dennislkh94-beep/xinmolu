# 心魔錄 · PHASE 3 分週切片

> **用途**：業餘個人開發的 P3 **分週方向／目標／驗收**——開機先看「本週焦點」。  
> **不是**：風格憲法（→ [`STYLE_CHECK.md`](STYLE_CHECK.md)＋[`style/EXPEDITION.md`](style/EXPEDITION.md)）、PHASE 總勾選真相（→ [`DEV_PROGRESS.md`](DEV_PROGRESS.md) PHASE 3）、奪基節奏（→ [`style/PLOT.md`](style/PLOT.md) 章預算）。  
> **維護**：每週改該週「狀態」；卡點寫一行；與 DEV_PROGRESS PHASE 3 勾選同步。  
> **文案**：繁體。

**本週焦點**：`P3a — 導演骨架（假戰鬥）`  
**上次更新**：2026-12-11

---

## 定位與開工閘門

| 項 | 說明 |
|----|------|
| 對齊 | DEV_PROGRESS PHASE 3 完成定義；回城契約見 `style/EXPEDITION.md` |
| **開工閘門** | P2 已於 2026-12-11 標 **已驗收**（見 DEV_PROGRESS）。未驗收前勿開工本檔實作 |
| 信封 | [`game/scripts/game_session.gd`](../game/scripts/game_session.gd) `pack_outbound`／`write_inbound`／`apply_inbound` **不變語意** |
| 現況 | `begin_expedition_scene()` 直進 `battle.tscn` → P3 改由**探索導演場景**接管 |

### 全 P3 不做

自由大地圖、隨機房圖、Ink 長對話樹、物品欄取捨 UI、十基完整數值表、章奪基硬閘 UI、P4 等級／效能、同時雙開大改同一批戰鬥檔。

---

## 目標閉環（驗收北極星）

```text
啟程 → 探索導演（固定短線）→ 非戰鬥事件≥1 + 戰鬥≥1
     → write_inbound → 回城可見傷／魔／空位／靈石
     → 可再啟程；敗／撤退非靜默重來
```

### 預設短線節點序

結構鎖定（標題可微調，勿改成自由分岐大地圖）：

```text
祠堂事件 → 戰鬥A → 戰鬥B（頭目／末節）
```

- **撤退**：掛在事件選項，或戰鬥敗確認後 → 既有 `fail`／wipe／memorial／流言流。  
- **信封**：通關 → `write_inbound(..., "clear", stones)`；敗／撤退全滅態 → `fail`（對齊 P2）。

```text
小鎮啟程
  → 探索導演
       → 祠堂事件 ──撤退──► inbound fail → 回城
       → 戰鬥A ──wipe──► inbound fail → 回城
       → 戰鬥B（末節勝）→ write_inbound clear → 回城
  → 可再啟程
```

---

## 與 DEV_PROGRESS PHASE 3 對照

| DEV_PROGRESS 完成定義 | 主要落在 |
|----------------------|----------|
| 固定短線＋戰鬥＋≥1 非戰鬥 | P3a 路由 → P3b 真戰鬥 → P3c 事件 |
| 戰鬥為可呼叫模組 | P3b |
| 回城可見後果 | P3a stub 起；P3d 收斂可讀性 |
| 可奪基候選人交祭壇 | P3b／P3d |
| 撤退或失敗非靜默 | P3a 敗流；P3c 旁白 |
| F5：出→一趟→回→再出 | P3c 起完整；P3d 簽收 |

PHASE 3 表項勾選仍以 [`DEV_PROGRESS.md`](DEV_PROGRESS.md) 為準；本檔管**週切片**。

---

## 週 P3a — 導演骨架（假戰鬥）

| 欄位 | 內容 |
|------|------|
| **方向** | 用導演場景取代直進 battle；固定路由；節點「下一步」推進；戰鬥位先 **stub**（一鍵模擬勝／敗） |
| **目標** | 證明「啟程→導演→回城」信封，不依賴真戰鬥 |
| **範圍** | 新 `expedition_director` 場景／腳本、路由常數或 Resource；`begin_expedition_scene` 改指向導演；`GameSession` 可加 `expedition_run` 暫存（當前節點、累計靈石） |
| **非目標** | 真戰鬥、精緻事件 UI、章硬閘、改 COMBAT_MATH 公式 |
| **狀態** | `進行中` |
| **卡點** | |

### 驗收

- [ ] 啟程進入導演而非 `battle.tscn`
- [ ] 固定節點序可走完；stub 勝 → `write_inbound` clear；stub 敗 → fail／wipe 與 P2 一致
- [ ] 回城摘要可見；可再啟程
- [ ] town headless 不紅；可加 expedition smoke（stub 全勝／全敗各一）
- [ ] 你 F5：看懂「這是秘境導演」

---

## 週 P3b — 真戰鬥掛接

| 欄位 | 內容 |
|------|------|
| **方向** | 導演呼叫現有戰鬥；**非末節**結束把 `party_carry` 交回導演續跑；**末節勝／任一全滅**才趟終寫 inbound |
| **目標** | 戰鬥為可呼叫模組，不再是唯一假導演（戰役內自管多關與導演不雙開） |
| **範圍** | [`battle_controller.gd`](../game/scripts/battle_controller.gd) **最小 diff**（單場模式或導演回呼）；旁路「戰役內自管三關」與導演搶戲 |
| **非目標** | 新兵種、調參大改、房圖、第二條路線 |
| **狀態** | `未開始` |
| **卡點** | |

### 驗收

- [ ] 短線至少 1～2 場真戰鬥可打完
- [ ] 關間狀態（心魔／HP）帶入下一場
- [ ] 通關回城：重傷／入魔可交祭壇；靈石僅通關入帳
- [ ] 全滅回城：出征者進 memorial／移出名冊＋流言（既有規則）
- [ ] combat＋town＋expedition headless 綠
- [ ] 你 F5：出城一趟真打再回

---

## 週 P3c — 非戰鬥事件＋撤退可讀

| 欄位 | 內容 |
|------|------|
| **方向** | ≥1 非戰鬥遭遇（預設「廢祠／小坑」二選一：付靈石減心魔 vs 拒／窺→心魔或旁白）；撤退或敗退旁白可讀 |
| **目標** | DEV_PROGRESS「戰鬥＋至少一種非戰鬥」勾滿 |
| **範圍** | 事件 UI 用現有 InkUI；數字進 `COMBAT_MATH` 或 `GameSession` 常數小表；不開對話框架專案 |
| **非目標** | Ink／Yarn 長樹、多事件庫、隨機遭遇表 |
| **狀態** | `未開始` |
| **卡點** | |

### 驗收

- [ ] 一趟內必經該事件（路由固定經過）
- [ ] 兩選項後果可讀，且影響回城狀態或資源至少一項
- [ ] 撤退或敗：非靜默重來（旁白＋名冊／流言／空位之一）
- [ ] 你 F5：完整「出→事→戰→回→再出」
- [ ] DEV_PROGRESS PHASE 3 主表項可標實作完成（正式「已驗收」仍待你勾日期）

---

## 週 P3d — 收斂與章預算記帳（不加硬閘）

| 欄位 | 內容 |
|------|------|
| **方向** | 回城後果對齊「傷病／流言／空位／物資至少一」同屏可讀；`duoji_count_total`／`heavy_blow_log` 保持記帳；PLOT 章奪基預算待有章狀態再閘 |
| **目標** | P3 可進入「待你驗收／已驗收」；為 P4 留乾淨接口 |
| **範圍** | 回城摘要／HUD 可讀性；文件狀態同步；必要時 `style/HISTORY.md` 追加一行 |
| **非目標** | 章奪基硬拒絕 UI、P4 成長骨架、美術換皮（P5） |
| **狀態** | `未開始` |
| **卡點** | |

### 驗收

- [ ] 回城至少兩類後果同屏可讀
- [ ] 可奪基路徑：重傷／入魔→窟／廬→壇，F5 一次跑通
- [ ] 本檔與 DEV_PROGRESS 狀態同步
- [ ] 明確不開章奪基硬拒絕 UI
- [ ] （若移動探索硬約束）`style/HISTORY.md` 已追加一行

---

## Agent／協作邊界

| 線 | 注意 |
|----|------|
| 探索導演 | 主控開任務單；未來可加 `expedition-agent` rule（本檔不強制改 rules） |
| 戰鬥 I／O | 僅最小 diff；避免與戰鬥線同時改同一批 `battle_*.gd` |
| 小鎮 | 回城 UI／摘要可讀；信封語意由 GameSession 單一真相 |
| 風格 | 事件口吻 → `PRESENTATION`；回城規則 → `EXPEDITION`；勿整讀 `docs/style/` |

---

## 開機檢查清單（複製用）

```text
[ ] 閘門：P2 已 F5？
[ ] 本週焦點是否只留一個（P3a／b／c／d）？
[ ] 本週非目標是否仍成立（無範圍膨脹）？
[ ] headless：town／combat／（有則）expedition
[ ] 你 F5：對應該週驗收句
[ ] 勾本檔週驗收＋必要時勾 DEV_PROGRESS PHASE 3
```
