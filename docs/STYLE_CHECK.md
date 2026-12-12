# 心魔錄 · 風格檢查（入口）

> **用途**：重大改動前／合併前對照風格邊界。不符合者不應進主線，除非先修訂對應分冊並在 [`style/HISTORY.md`](style/HISTORY.md) 說明為何移動。  
> **範圍**：東方黑暗修仙 × 暗黑地牢式壓力經營的 2D 驗證切片（Godot / GDScript）。  
> **版本**：v0.5 · 多層分冊（本檔為薄入口）  
> **姊妹檔**（不併入 style 樹）：[`COMBAT_MATH.md`](COMBAT_MATH.md)（數字）、[`DEV_PROGRESS.md`](DEV_PROGRESS.md)（勾選）、[`DUOJI.md`](DUOJI.md)（奪基規則）、[`GROWTH.md`](GROWTH.md)（角色成長／效能／異化槽）、[`DAO_BASES.md`](DAO_BASES.md)（道基驗收板）、[`P3_WEEKLY.md`](P3_WEEKLY.md)（PHASE 3 分週方向／驗收）  
> **文案**：繁體。

**Agent：先讀本檔路由，禁止預設整讀 `docs/style/`。**

---

## 分冊一覽

| 冊 | 路徑 | 內容 |
|----|------|------|
| 核心 | [`style/CORE.md`](style/CORE.md) | 定位、DD 借鏡、母題／調性／名詞、奪基風格短約束、自洽六問、快速否決 |
| 情節 | [`style/PLOT.md`](style/PLOT.md) | 逆命四章北極星 |
| 戰鬥 | [`style/COMBAT.md`](style/COMBAT.md) | 戰鬥環基線＋獻祭／自願風格 |
| 秘境／回城 | [`style/EXPEDITION.md`](style/EXPEDITION.md) | 關結算、重傷／入魔回城、共業風格 |
| 表現 | [`style/PRESENTATION.md`](style/PRESENTATION.md) | 水墨方案 A、文案、音效方向、字體 F1 |
| 清單 | [`style/CHECKLIST.md`](style/CHECKLIST.md) | 何時重大改動＋§8 檢查表 |
| 變更史 | [`style/HISTORY.md`](style/HISTORY.md) | append-only 筆記＋舊基準體檢歸檔 |

---

## Agent 調用 LOGIC

| 角色／任務 | 必讀 | 條件加讀 | 預設不讀 |
|------------|------|----------|----------|
| **主控 · 重大改動** | 本入口 → `CHECKLIST` → `CORE` | 觸及域則加對應冊 | `HISTORY`（除非移動邊界） |
| **戰鬥 Agent** | `COMBAT` | 結算／回城 I/O → `EXPEDITION`；調參 → `COMBAT_MATH` | `PLOT`、`PRESENTATION`、`HISTORY` |
| **小鎮 Agent** | `EXPEDITION`＋`DUOJI` | 成長／異化槽 → `GROWTH`；母題 → `CORE`；祭壇 UI 色 → `PRESENTATION` | `COMBAT` 全文、`PLOT`、`HISTORY` |
| **成長／升級／效能** | [`GROWTH.md`](GROWTH.md) | 祭壇細節 → `DUOJI`；曲線數字 → `COMBAT_MATH` | 整棵 `style/` |
| **道基設計／驗收** | [`DAO_BASES.md`](DAO_BASES.md) | 流程 → `DUOJI`；數字 → `COMBAT_MATH` | 整棵 `style/` |
| **UI／套色** | `PRESENTATION` | — | 其餘 |
| **敘事／章節節奏** | `PLOT`＋`CORE` | — | 戰鬥細則 |
| **P3 探索分週** | [`P3_WEEKLY.md`](P3_WEEKLY.md) | 回城契約 → `EXPEDITION`；勾選 → `DEV_PROGRESS` | 整棵 `style/`、P4 成長 |
| **邊界為何變成這樣** | `HISTORY` 對應日期列 | 再打開現行冊核對條文 | — |

**硬規則**

1. 先讀本入口路由，再只打開必讀／條件加讀。  
2. 移動硬約束：改**現行分冊**＋在 `style/HISTORY.md` **追加一行**（勿改寫舊列）。  
3. 調參／公式 → 只動 `COMBAT_MATH`＋程式；進度勾選 → 只動 `DEV_PROGRESS`。  
4. 跨域爭議以 `CORE` 母題三柱為準；領域細節以該冊＋姊妹檔為準。  
5. 新領域（如秘境探索 P3+）：新增一冊＋在本表加一列，**不**回填巨石單檔。

---

## 舊 § → 新路徑（遷移對照）

| 舊錨 | 新位置 |
|------|--------|
| §0、§8 | [`style/CHECKLIST.md`](style/CHECKLIST.md) |
| §1–§3.3、§6、§7.2、§10 | [`style/CORE.md`](style/CORE.md) |
| §3.4 | [`style/PLOT.md`](style/PLOT.md) |
| §4 閉環引言、§4.1、§7.1 | [`style/COMBAT.md`](style/COMBAT.md) |
| §4.2、§4.3 | [`style/EXPEDITION.md`](style/EXPEDITION.md) |
| §5 | [`style/PRESENTATION.md`](style/PRESENTATION.md) |
| §7 變更筆記、§9 體檢 | [`style/HISTORY.md`](style/HISTORY.md) |
| §11 維護 | 本檔「維護」 |

分冊內保留 `<!-- legacy: §x -->` 註記以利搜尋；**不**維護雙份正文。

---

## 維護

- 所有者：專案主設計決策者；**真相入口為本檔＋分冊**，不是聊天記憶。  
- 小修直接改對應分冊；移動硬約束必須追加 `HISTORY`。  
- **調參數字／公式**不進風格分冊。  
- **階段完成與否**記 `DEV_PROGRESS`，不在此堆疊功能清單。  
- 與程式衝突時：先修到一致，再標註「程式暫緩／文件暫緩」之一，禁止長期雙真相。
