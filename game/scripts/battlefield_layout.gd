class_name BattlefieldLayout
extends RefCounted
## 戰場格幾何：半場隨敵起欄比例切分；**格寬／格高固定**（不隨界線前推縮放），
## 只改欄位原點與間距。全身佔位格目標高約 150–188。

## 左右台口：門樓／枯樹可被站位遮住；格子略往兩側推開。
const PAD_LEFT := 112.0
const PAD_RIGHT := 80.0
const PAD_X := PAD_LEFT
const PAD_Y := 4.0
const GAP := 18.0
const CELL_W_MAX := 176.0
const CELL_H_MAX := 188.0
## 三排佔用可用高度的比例（含輕微斜俯）
const ROW_FILL := 0.98
## 排與排的腳線間距：只留淺縱深，讓三排都站在近景地面上。
const ROW_STEP := 52.0


static func compute(
	w: float,
	h: float,
	split_x: int,
	cols: int = BattleState.GRID_W,
	rows: int = BattleState.GRID_H
) -> Dictionary:
	split_x = clampi(split_x, 1, cols - 1)
	var ally_cols: int = split_x
	var enemy_cols: int = cols - split_x
	var usable_w: float = maxf(w - PAD_LEFT - PAD_RIGHT, 80.0)
	var usable_h: float = maxf(h - PAD_Y * 2.0, 80.0)
	var mid_x: float = PAD_LEFT + usable_w * float(ally_cols) / float(cols)
	var ally_band: float = maxf(mid_x - PAD_LEFT - GAP * 0.5, 40.0)
	var enemy_band: float = maxf(w - PAD_RIGHT - mid_x - GAP * 0.5, 40.0)
	var ally_pitch: float = ally_band / float(ally_cols)
	var enemy_pitch: float = enemy_band / float(enemy_cols)

	## 格尺寸：全場均勻欄距，並以「最窄合法半場」（前推至敵僅 1 欄）為上限
	var uniform_pitch: float = usable_w / float(cols)
	var worst_ally_cols: int = cols - 1
	var worst_enemy_cols: int = 1
	var worst_mid: float = PAD_LEFT + usable_w * float(worst_ally_cols) / float(cols)
	var worst_ally_band: float = maxf(worst_mid - PAD_LEFT - GAP * 0.5, 40.0)
	var worst_enemy_band: float = maxf(w - PAD_RIGHT - worst_mid - GAP * 0.5, 40.0)
	var worst_pitch: float = minf(
		worst_ally_band / float(worst_ally_cols),
		worst_enemy_band / float(worst_enemy_cols)
	)
	var base_cw: float = minf(minf(uniform_pitch * 0.88, worst_pitch * 0.92), CELL_W_MAX)
	var base_ch: float = minf(usable_h / float(rows) * ROW_FILL, CELL_H_MAX)
	var front_bottom: float = h - PAD_Y
	var row_step: float = minf(ROW_STEP, maxf(28.0, (usable_h - base_ch) / float(maxi(rows - 1, 1))))

	var cells: Dictionary = {}
	for y in range(rows):
		var depth: float = float(y) / float(maxi(rows - 1, 1))
		## 輕微斜俯：後排略小；全身仍要落在 120px 級可視高度
		var scale_row: float = lerpf(0.96, 1.02, depth)
		var ch: float = base_ch * scale_row
		var cw: float = base_cw * scale_row
		var from_front: float = float(rows - 1 - y)
		var row_y: float = front_bottom - from_front * row_step - ch
		row_y = maxf(PAD_Y, row_y)
		var skew: float = (0.5 - depth) * 4.0
		for x in range(cols):
			var on_enemy: bool = x >= split_x
			var local_x: int = x if not on_enemy else x - split_x
			var pitch: float = enemy_pitch if on_enemy else ally_pitch
			var origin: float = PAD_LEFT if not on_enemy else mid_x + GAP * 0.5
			var px: float = origin + float(local_x) * pitch + (pitch - cw) * 0.5 + skew
			px = clampf(px, PAD_LEFT, w - cw - PAD_RIGHT)
			cells[Vector2i(x, y)] = Rect2(px, row_y, cw, ch)
	return {
		"mid_x": mid_x,
		"ally_cols": ally_cols,
		"enemy_cols": enemy_cols,
		"base_cw": base_cw,
		"base_ch": base_ch,
		"pad_y": PAD_Y,
		"cells": cells,
	}
