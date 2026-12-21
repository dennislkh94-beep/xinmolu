class_name BattlefieldLayout
extends RefCounted
## 戰場格幾何：半場隨敵起欄比例切分；**格寬／格高固定**（不隨界線前推縮放），
## 只改欄位原點與間距。全身佔位格目標高約 150–170。

const PAD_X := 16.0
const PAD_Y := 6.0
const GAP := 18.0
const CELL_W_MAX := 168.0
const CELL_H_MAX := 170.0
## 三排佔用可用高度的比例（含輕微斜俯）
const ROW_FILL := 0.96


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
	var usable_w: float = maxf(w - PAD_X * 2.0, 80.0)
	var usable_h: float = maxf(h - PAD_Y * 2.0, 80.0)
	var mid_x: float = PAD_X + usable_w * float(ally_cols) / float(cols)
	var ally_band: float = maxf(mid_x - PAD_X - GAP * 0.5, 40.0)
	var enemy_band: float = maxf(w - PAD_X - mid_x - GAP * 0.5, 40.0)
	var ally_pitch: float = ally_band / float(ally_cols)
	var enemy_pitch: float = enemy_band / float(enemy_cols)

	## 格尺寸：全場均勻欄距，並以「最窄合法半場」（前推至敵僅 1 欄）為上限
	var uniform_pitch: float = usable_w / float(cols)
	var worst_ally_cols: int = cols - 1
	var worst_enemy_cols: int = 1
	var worst_mid: float = PAD_X + usable_w * float(worst_ally_cols) / float(cols)
	var worst_ally_band: float = maxf(worst_mid - PAD_X - GAP * 0.5, 40.0)
	var worst_enemy_band: float = maxf(w - PAD_X - worst_mid - GAP * 0.5, 40.0)
	var worst_pitch: float = minf(
		worst_ally_band / float(worst_ally_cols),
		worst_enemy_band / float(worst_enemy_cols)
	)
	var base_cw: float = minf(minf(uniform_pitch * 0.88, worst_pitch * 0.92), CELL_W_MAX)
	var base_ch: float = minf(usable_h / float(rows) * ROW_FILL, CELL_H_MAX)

	var cells: Dictionary = {}
	for y in range(rows):
		var depth: float = float(y) / float(maxi(rows - 1, 1))
		## 輕微斜俯：後排略小；全身仍要落在 120px 級可視高度
		var scale_row: float = lerpf(0.96, 1.02, depth)
		var ch: float = base_ch * scale_row
		var cw: float = base_cw * scale_row
		var row_y: float = PAD_Y + depth * (usable_h - base_ch * 1.02)
		var skew: float = (0.5 - depth) * 4.0
		for x in range(cols):
			var on_enemy: bool = x >= split_x
			var local_x: int = x if not on_enemy else x - split_x
			var pitch: float = enemy_pitch if on_enemy else ally_pitch
			var origin: float = PAD_X if not on_enemy else mid_x + GAP * 0.5
			var px: float = origin + float(local_x) * pitch + (pitch - cw) * 0.5 + skew
			px = clampf(px, PAD_X * 0.25, w - cw - PAD_X * 0.25)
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
