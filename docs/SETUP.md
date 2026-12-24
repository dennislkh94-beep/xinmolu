# 心魔錄 · 本機建設與執行

## 你已具備

- **Godot 4.7.2**（WinGet 安裝）  
  - 編輯器：`%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe`  
  - 主控台版（跑測試較方便）：同目錄下的 `Godot_v4.7.2-stable_win64_console.exe`  
- 專案路徑：`C:\Users\user\Projects\xinmolu\game`  
- 專案標註相容 Godot **4.3+**（4.7 可直接開啟）

> PATH 裡目前**沒有** `godot` 指令別名；下列指令請用完整路徑，或先自行加入 PATH／捷徑。

為方便複製，可先設變數（PowerShell）：

```powershell
$Godot = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe"
$GodotConsole = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
$Project = "C:\Users\user\Projects\xinmolu\game"
```

---

## 用編輯器玩（小鎮 → 戰鬥閉環）

1. 執行 `$Godot`（或開始功能表搜尋 Godot）。
2. **Import** → 選 `C:\Users\user\Projects\xinmolu\game\project.godot`。
3. 開啟後按右上角 **Play（F5）**；主場景為 `scenes/town.tscn`（小鎮 hub）。
4. 小鎮：名冊／鎮魔窟（祭壇）／藥廬／招賢棧／啟程。啟程編隊後進入既有三關戰鬥；結算確認後回城。
5. 戰鬥操作：選技能（注意射程高亮）→「使用」→ 點合法目標；「調息」減心魔；心魔滿會走火（可傷友）。

**道基 F5 捷徑（僅編輯器 debug）**：小鎮標題列右側「試玩捷徑」→ 解鎖銳金／吞刃／厚土／苦汞，備妥靈石與道種，並放入三名重傷材料（試刃／試土／試汞）。不必先打一趟弄重傷。正式驗收仍可走完整奪基閉環。開局重傷的「斷金」也可直接奪銳金。

若要單獨開戰鬥場景：編輯器中開啟 `scenes/battle.tscn` 再 Play 該場景（無出征名單時用預設三人）。

---

## 無畫面邏輯測試

```powershell
& $GodotConsole --headless --path $Project --script res://scripts/headless_combat_test.gd
& $GodotConsole --headless --path $Project --script res://scripts/headless_town_test.gd
```

看到 `ALL_TESTS_PASSED` 即通過。

---

## 試玩抉擇紀錄（JSONL）

手玩（F5）時，Autoload `PlaytestTelemetry` 會把技能／移動／調息／獻祭／走火／關卡勝負寫入：

`user://playtest_events.jsonl`

開第一關時戰鬥日誌會印出**本機絕對路徑**。詳細假說與 KPI 見 [`PLAYTEST_ANALYTICS.md`](PLAYTEST_ANALYTICS.md)。

`--headless` 測試預設**不寫入**。熟悉度可在開打前於遠端除錯器設 `PlaytestTelemetry.familiarity` 為 `first` 或 `familiar`。

分析（收集多名玩家的 jsonl 後）：

```powershell
cd C:\Users\user\Projects\xinmolu
python tools/analyze_playtest.py path\to\playtest_events.jsonl
# 範例資料（驗證腳本用）：
python tools/analyze_playtest.py tools/sample_playtest_events.jsonl
```

腳本會印 `PASS`／`WARN`／`FAIL`。凑滿約 10+ 完整 run 再調參較穩。

---

## 「建設遊戲」建議順序

本專案是**驗證切片**，不是一次做完商業成品。階段驗收清單見 [`DEV_PROGRESS.md`](DEV_PROGRESS.md)（PHASE 0–5）。

每次大改前跑 [`style/CHECKLIST.md`](style/CHECKLIST.md)（先讀 [`STYLE_CHECK.md`](STYLE_CHECK.md) 路由）。  
**調參**：技能／獻祭／心魔／戰死懲罰等，統一看 [`COMBAT_MATH.md`](COMBAT_MATH.md) §0 調參地圖（改表內常數＋對應 `combatant.gd`／`battle_state.gd`／`encounter_data.gd`）。數字不要寫進風格分冊。  
**UI 色／字**：方案 A＋F1 見 [`style/PRESENTATION.md`](style/PRESENTATION.md)；程式入口 `game/scripts/ink_ui.gd`，字體在 `game/fonts/`。

---

## 匯出可執行檔（可選）

1. 編輯器選單 **Project → Export…**  
2. 若尚未下載範本：**Manage Export Templates** 安裝與 4.7 對應的模板。  
3. 新增 **Windows Desktop** 預設，選輸出路徑，**Export Project**。  

切片階段不必急著匯出；F5 執行即可驗證。

---

## 常見問題

- **開啟專案版本提示**：4.3 專案用 4.7 開啟通常可直接升級；若提示轉換，接受即可。  
- **找不到 Godot**：`winget install GodotEngine.GodotEngine`  
- **只改腳本**：存檔後回編輯器，場景會重載；大改可重按 F5。  
- **Cursor GameDev skills**：本機已全域安裝 Godot／router／workflows 等；清單與用法見 [`AGENTS.md`](../AGENTS.md)「全域 GameDev Agent Skills」。
