extends Panel
## 戰場格：小名＋全身佔位剪影＋腳下血／心魔條。細部數值在左下名冊。

signal unit_clicked(combatant: Combatant)
signal cell_clicked(pos: Vector2i, combatant: Combatant)
signal unit_hovered(combatant: Combatant)
signal unit_unhovered(combatant: Combatant)

const HP_BAR_H: int = 11
const DEMON_BAR_H: int = 5
const STATUS_CHIP_MAX: int = 4
const FLOAT_FADE_SEC: float = 1.5
const FLOAT_HOLD_SEC: float = 0.52

var combatant: Combatant = null
var selected: bool = false
var targetable: bool = false
var is_current_actor: bool = false
var move_dest: bool = false
var frontier_edge: bool = false
## 敵方共業色檔（-1＝未套用）
var karma_tier: int = -1
var _karma_tween: Tween = null
var _fx_tween: Tween = null
var _fx_home: Vector2 = Vector2.ZERO
var _fx_home_valid: bool = false

@onready var icon_label: Label = $VBox/FigureHost/IconLabel
@onready var intent_label: Label = $VBox/IntentLabel
@onready var figure_host: Control = $VBox/FigureHost
@onready var figure: Control = $VBox/FigureHost/Figure
@onready var status_row: HBoxContainer = $VBox/FigureHost/StatusRow
@onready var empty_label: Label = $EmptyLabel
@onready var hp_bar_host: Control = $VBox/HpBarHost
@onready var hp_bg: ColorRect = $VBox/HpBarHost/HpBg
@onready var hp_fill: ColorRect = $VBox/HpBarHost/HpFill
@onready var hp_ticks: Control = $VBox/HpBarHost/HpTicks
@onready var hp_value: Label = $VBox/HpBarHost/HpValue
@onready var demon_bar_host: Control = $VBox/DemonBarHost
@onready var demon_bg: ColorRect = $VBox/DemonBarHost/DemonBg
@onready var demon_fill: ColorRect = $VBox/DemonBarHost/DemonFill
var silhouette: SilhouetteDraw = null


## 程式佔位全身剪影：冷青灰、腳底對齊、袍擺收在格內
class SilhouetteDraw extends Control:
	var face_right: bool = true
	var fill: Color = Color("4A5E62")
	var possessed: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func configure(ally: bool, is_possessed: bool, karma: int) -> void:
		face_right = ally
		possessed = is_possessed
		if ally:
			fill = Color("4A6268")
		else:
			match clampi(karma, 0, 3):
				1:
					fill = Color("6A5A48")
				2:
					fill = Color("6A4A46")
				3:
					fill = Color("6A403C")
				_:
					fill = Color("5A5652")
		if possessed:
			fill = fill.lerp(InkUI.XINMO, 0.4)
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 16.0:
			return
		var cx: float = w * 0.5
		var foot_y: float = h - 1.0
		var body_h: float = minf(h * 0.98, 140.0)
		body_h = maxf(body_h, h * 0.92)
		var dir: float = 1.0 if face_right else -1.0
		var robe_w: float = minf(w * 0.46, body_h * 0.38)
		var head_r: float = body_h * 0.11
		var head_c := Vector2(cx + dir * body_h * 0.03, foot_y - body_h + head_r + body_h * 0.08)
		## 笠／冠：寬扁橢圓，略偏向面向
		var hat_w: float = head_r * 2.35
		var hat_h: float = head_r * 0.55
		draw_colored_polygon(
			_ellipse(Vector2(head_c.x + dir * 1.0, head_c.y - head_r * 0.55), hat_w, hat_h),
			fill.darkened(0.12)
		)
		draw_circle(head_c, head_r, fill)
		## 袍身：上窄下寬，寬度收在格內
		var shoulder_y: float = head_c.y + head_r * 0.85
		var hip_y: float = foot_y - body_h * 0.22
		var robe := PackedVector2Array([
			Vector2(cx - robe_w * 0.42, shoulder_y),
			Vector2(cx + robe_w * 0.42, shoulder_y),
			Vector2(cx + robe_w * 0.72, hip_y),
			Vector2(cx + robe_w * 0.58, foot_y),
			Vector2(cx - robe_w * 0.58, foot_y),
			Vector2(cx - robe_w * 0.72, hip_y),
		])
		draw_colored_polygon(robe, fill)
		## 前袖：標示朝向
		var sleeve := PackedVector2Array([
			Vector2(cx + dir * robe_w * 0.2, shoulder_y + body_h * 0.06),
			Vector2(cx + dir * robe_w * 0.78, shoulder_y + body_h * 0.16),
			Vector2(cx + dir * robe_w * 0.7, shoulder_y + body_h * 0.28),
			Vector2(cx + dir * robe_w * 0.18, shoulder_y + body_h * 0.18),
		])
		draw_colored_polygon(sleeve, fill.darkened(0.08))
		## 腳：對齊底邊中心
		var foot_w: float = robe_w * 0.22
		draw_rect(Rect2(cx - foot_w * 1.3, foot_y - body_h * 0.06, foot_w, body_h * 0.06), fill.darkened(0.15))
		draw_rect(Rect2(cx + foot_w * 0.3, foot_y - body_h * 0.06, foot_w, body_h * 0.06), fill.darkened(0.15))

	func _ellipse(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in range(16):
			var a: float = TAU * float(i) / 16.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		return pts


func _ready() -> void:
	gui_input.connect(_on_gui_input)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	_ensure_silhouette()
	if hp_bar_host:
		hp_bar_host.resized.connect(_on_hp_bar_resized)
	if figure_host:
		figure_host.resized.connect(_on_figure_host_resized)
	_sync_figure_rect()
	refresh()


func _ensure_silhouette() -> void:
	if figure == null:
		figure = get_node_or_null("VBox/FigureHost/Figure") as Control
	if figure == null:
		return
	var old: Node = figure.get_node_or_null("Silhouette")
	if old is SilhouetteDraw:
		silhouette = old as SilhouetteDraw
		return
	var drawn := SilhouetteDraw.new()
	drawn.name = "Silhouette"
	drawn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	drawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	figure.add_child(drawn)
	if old != null:
		old.queue_free()
	silhouette = drawn


func _on_figure_host_resized() -> void:
	_sync_figure_rect()
	_place_status_row()
	if silhouette:
		silhouette.queue_redraw()


func _sync_figure_rect() -> void:
	if figure == null or figure_host == null:
		return
	## 僅在靜止時對齊宿主；演出中保留位移
	if _fx_tween == null or not _fx_tween.is_running():
		figure.position = Vector2.ZERO
	figure.size = figure_host.size
	if silhouette:
		silhouette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _place_status_row() -> void:
	if status_row == null or figure_host == null:
		return
	var ally: bool = combatant == null or combatant.is_ally()
	status_row.alignment = BoxContainer.ALIGNMENT_BEGIN if ally else BoxContainer.ALIGNMENT_END
	## 我方標在左側、敵方標在右側，避開臉與腳下血條
	if ally:
		status_row.set_anchors_preset(Control.PRESET_TOP_LEFT)
		status_row.offset_left = 2.0
		status_row.offset_right = minf(78.0, figure_host.size.x * 0.55)
	else:
		status_row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		status_row.offset_right = -2.0
		status_row.offset_left = -minf(78.0, figure_host.size.x * 0.55)
	status_row.offset_top = 2.0
	status_row.offset_bottom = 16.0
	status_row.grow_horizontal = Control.GROW_DIRECTION_END if ally else Control.GROW_DIRECTION_BEGIN


func bind(c: Combatant) -> void:
	combatant = c
	refresh()


func clear_unit() -> void:
	combatant = null
	selected = false
	targetable = false
	is_current_actor = false
	move_dest = false
	refresh()


func set_selected(v: bool) -> void:
	selected = v
	_update_modulate()


func set_targetable(v: bool) -> void:
	targetable = v
	if combatant != null and combatant.is_alive():
		_apply_unit_style()
	_update_modulate()


func set_current_actor(v: bool) -> void:
	is_current_actor = v
	_update_modulate()
	_rebuild_status_icons()
	if combatant != null and combatant.is_alive():
		_apply_unit_style()


func set_move_dest(v: bool) -> void:
	move_dest = v
	_update_modulate()


func set_frontier_edge(v: bool) -> void:
	frontier_edge = v
	if combatant == null or not combatant.is_alive():
		_apply_empty_style()


func set_karma_tier(tier: int, animate: bool = false) -> void:
	var t: int = clampi(tier, 0, 3)
	var changed: bool = karma_tier != t
	karma_tier = t
	if combatant != null and combatant.is_alive() and not combatant.is_ally():
		_apply_unit_style()
		if animate and changed:
			_flash_karma_transition()


func _flash_karma_transition() -> void:
	if _karma_tween != null:
		_karma_tween.kill()
	modulate = Color(1.4, 1.25, 1.15, 1.0)
	_karma_tween = create_tween()
	_karma_tween.tween_property(
		self, "modulate", Color.WHITE, BattleState.KARMA_TIER_TRANSITION_SEC
	)


static func karma_enemy_colors(tier: int) -> Dictionary:
	match clampi(tier, 0, 3):
		1:
			return {
				"bg": Color("E5D4B8"),
				"border": Color("A87840"),
			}
		2:
			return {
				"bg": Color("E8C8C0"),
				"border": InkUI.KARMA,
			}
		3:
			return {
				"bg": Color("E0B4AC"),
				"border": InkUI.SACRIFICE.darkened(0.05),
			}
		_:
			return {
				"bg": InkUI.ENEMY_CELL_BASE,
				"border": InkUI.ENEMY_BORDER,
			}


func _set_body_visible(v: bool) -> void:
	if icon_label:
		icon_label.visible = v
		if figure_host:
			figure_host.visible = v
	if intent_label and not v:
		intent_label.visible = false
	if figure_host:
		figure_host.visible = v
	if status_row:
		status_row.visible = v
	if hp_bar_host:
		hp_bar_host.visible = v
	if demon_bar_host:
		demon_bar_host.visible = v and combatant != null and combatant.uses_heart_demon()


func set_intent_text(text: String) -> void:
	if intent_label == null:
		intent_label = get_node_or_null("VBox/IntentLabel") as Label
	if intent_label == null:
		return
	var t := text.strip_edges()
	intent_label.text = t
	intent_label.visible = t != "" and combatant != null and combatant.is_alive()
	if t != "":
		intent_label.tooltip_text = t
		InkUI.apply_label_font(intent_label, 9, false, InkUI.KARMA)


func refresh() -> void:
	if combatant == null or not combatant.is_alive():
		if empty_label:
			empty_label.visible = true
			empty_label.text = "·"
		_set_body_visible(false)
		if demon_bar_host:
			demon_bar_host.visible = false
		_apply_empty_style()
		_update_modulate()
		return

	if empty_label:
		empty_label.visible = false
	_set_body_visible(true)

	if icon_label:
		if combatant.is_elite and not combatant.is_ally():
			icon_label.text = "◆%s" % combatant.display_name
			icon_label.tooltip_text = "精英 · %s" % combatant.display_name
		else:
			icon_label.text = combatant.display_name
			icon_label.tooltip_text = "%s · %s" % [
				combatant.display_name,
				combatant.dao_path if combatant.dao_path != "" else ("敵" if not combatant.is_ally() else ""),
			]
		var name_len: int = icon_label.text.length()
		InkUI.apply_label_font(icon_label, 11 if name_len <= 5 else 10, false, InkUI.INK)
		icon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	_refresh_hp_bar()
	_refresh_demon_bar()
	_rebuild_status_icons()
	_refresh_silhouette()
	_place_status_row()
	_apply_unit_style()
	_update_modulate()


func _refresh_silhouette() -> void:
	_ensure_silhouette()
	if silhouette == null or combatant == null:
		return
	silhouette.configure(
		combatant.is_ally(),
		combatant.uses_heart_demon() and combatant.possessed,
		karma_tier if karma_tier >= 0 else 0
	)


func _apply_empty_style() -> void:
	var style_empty := StyleBoxFlat.new()
	style_empty.bg_color = InkUI.EMPTY_CELL
	style_empty.set_border_width_all(1)
	style_empty.border_color = InkUI.EMPTY_BORDER
	add_theme_stylebox_override("panel", style_empty)
	if empty_label:
		InkUI.apply_label_font(empty_label, 14, false, InkUI.MUTED)


func _apply_unit_style() -> void:
	var style := StyleBoxFlat.new()
	if combatant.is_ally():
		style.bg_color = InkUI.ALLY_CELL
		style.border_color = InkUI.ALLY_BORDER
	else:
		var kc: Dictionary = karma_enemy_colors(karma_tier if karma_tier >= 0 else 0)
		style.bg_color = kc["bg"]
		style.border_color = kc["border"]
	var possessed: bool = combatant.uses_heart_demon() and combatant.possessed
	if possessed:
		style.bg_color = style.bg_color.lerp(InkUI.XINMO.lightened(0.35), 0.45)
	if targetable:
		style.bg_color = style.bg_color.lerp(InkUI.TARGET_GLOW, 0.35)
		style.set_border_width_all(3)
		style.border_color = InkUI.TARGET_BORDER
	elif possessed:
		style.set_border_width_all(3)
		style.border_color = InkUI.XINMO
	elif is_current_actor:
		style.set_border_width_all(3)
		style.border_color = InkUI.KARMA.lightened(0.15)
	else:
		style.set_border_width_all(2)
	style.set_corner_radius_all(3)
	add_theme_stylebox_override("panel", style)


func _rebuild_status_icons() -> void:
	if status_row == null:
		return
	for child in status_row.get_children():
		child.queue_free()
	if combatant == null or not combatant.is_alive():
		status_row.visible = false
		return
	## 優先序：魔／壓 → 技能暫時效果（守／氣／防…）→ 危；「動」改由邊框提示
	var pending: Array[Dictionary] = []
	if combatant.uses_heart_demon() and combatant.possessed:
		var tip: String = "入魔"
		if combatant.turn_affliction != "":
			tip = "入魔·%s" % combatant.turn_affliction
		pending.append({"txt": "魔", "col": InkUI.XINMO_POSSESSED, "tip": tip})
	elif combatant.uses_heart_demon() and combatant.max_heart_demon > 0 \
			and float(combatant.heart_demon) / float(combatant.max_heart_demon) >= 0.7:
		pending.append({"txt": "壓", "col": InkUI.XINMO, "tip": "心魔偏高"})
	for entry in combatant.status_labels():
		pending.append({
			"txt": str(entry.get("code", "?")),
			"col": _status_chip_color(str(entry.get("code", "?"))),
			"tip": str(entry.get("tip", "")),
		})
	if combatant.hp * 2 <= combatant.max_hp:
		pending.append({"txt": "危", "col": InkUI.SACRIFICE, "tip": "殘血"})
	var shown: int = 0
	for item in pending:
		if shown >= STATUS_CHIP_MAX:
			break
		_add_status_chip(str(item["txt"]), item["col"] as Color, str(item["tip"]))
		shown += 1
	status_row.visible = shown > 0


func _status_chip_color(code: String) -> Color:
	match code:
		"傷":
			return InkUI.SACRIFICE.lightened(0.15)
		"甲":
			return InkUI.SACRIFICE.lightened(0.05)
		"嘲":
			return InkUI.KARMA.lightened(0.1)
		"防":
			return InkUI.SECONDARY
		"守":
			return InkUI.FLOAT_DODGE.lightened(0.15)
		"氣":
			return InkUI.DUOJI.lightened(0.2)
		"毒":
			return InkUI.DUOJI
		"破":
			return InkUI.SACRIFICE
		"震":
			return InkUI.KARMA
		"蓄":
			return InkUI.KARMA.lightened(0.05)
		"脫":
			return InkUI.MUTED
		"衛":
			return InkUI.SECONDARY.lightened(0.1)
		_:
			return InkUI.MUTED


func _add_status_chip(txt: String, col: Color, tip: String) -> void:
	# PanelContainer 可接收滑鼠並顯示 tooltip
	var wrap := PanelContainer.new()
	wrap.tooltip_text = tip
	wrap.mouse_filter = Control.MOUSE_FILTER_PASS
	wrap.custom_minimum_size = Vector2(14, 13)
	var bg := StyleBoxFlat.new()
	bg.bg_color = col
	bg.set_corner_radius_all(2)
	bg.content_margin_left = 2
	bg.content_margin_right = 2
	bg.content_margin_top = 0
	bg.content_margin_bottom = 0
	wrap.add_theme_stylebox_override("panel", bg)
	var chip := Label.new()
	chip.text = txt
	chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(chip, 9, false, Color("F5F0EA"))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(chip)
	status_row.add_child(wrap)


func _refresh_hp_bar() -> void:
	if hp_fill == null or hp_value == null or combatant == null:
		return
	var ratio: float = 0.0
	if combatant.max_hp > 0:
		ratio = clampf(float(combatant.hp) / float(combatant.max_hp), 0.0, 1.0)
	hp_fill.anchor_left = 0.0
	hp_fill.anchor_top = 0.0
	hp_fill.anchor_bottom = 1.0
	hp_fill.anchor_right = ratio
	hp_fill.offset_left = 0
	hp_fill.offset_top = 0
	hp_fill.offset_right = 0
	hp_fill.offset_bottom = 0
	## 數字置於整條血量軌道中央（非填色段中央）
	hp_value.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hp_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_value.text = "%d" % combatant.hp
	InkUI.apply_label_font(hp_value, 10, false, InkUI.HP_TEXT)
	hp_value.add_theme_color_override("font_outline_color", Color(0.12, 0.14, 0.12, 0.9))
	hp_value.add_theme_constant_override("outline_size", 2)
	_clear_hp_ticks()


func _on_hp_bar_resized() -> void:
	_clear_hp_ticks()


func _clear_hp_ticks() -> void:
	if hp_ticks == null:
		return
	for child in hp_ticks.get_children():
		child.queue_free()


func _refresh_demon_bar() -> void:
	if demon_bar_host == null:
		return
	if combatant == null or not combatant.uses_heart_demon():
		demon_bar_host.visible = false
		return
	demon_bar_host.visible = true
	var ratio: float = 0.0
	if combatant.max_heart_demon > 0:
		ratio = clampf(float(combatant.heart_demon) / float(combatant.max_heart_demon), 0.0, 1.0)
	demon_fill.anchor_left = 0.0
	demon_fill.anchor_top = 0.0
	demon_fill.anchor_bottom = 1.0
	demon_fill.anchor_right = ratio
	demon_fill.offset_left = 0
	demon_fill.offset_top = 0
	demon_fill.offset_right = 0
	demon_fill.offset_bottom = 0
	if combatant.possessed:
		demon_fill.color = InkUI.XINMO_POSSESSED
	elif ratio >= 1.0:
		demon_fill.color = InkUI.XINMO_HIGH
	else:
		demon_fill.color = InkUI.XINMO
	_rebuild_demon_clear_mark()


func _rebuild_demon_clear_mark() -> void:
	if demon_bar_host == null or combatant == null:
		return
	var old: Node = demon_bar_host.get_node_or_null("ClearMark")
	if old != null:
		old.queue_free()
	if combatant.max_heart_demon <= 0:
		return
	var clear_ratio: float = clampf(
		float(combatant.possession_clear_threshold()) / float(combatant.max_heart_demon),
		0.0,
		1.0
	)
	var mark := ColorRect.new()
	mark.name = "ClearMark"
	mark.color = InkUI.KARMA.lightened(0.25)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.tooltip_text = "入魔解除線（心魔≤%d）" % combatant.possession_clear_threshold()
	mark.anchor_left = clear_ratio
	mark.anchor_right = clear_ratio
	mark.anchor_top = 0.0
	mark.anchor_bottom = 1.0
	mark.offset_left = -1.0
	mark.offset_right = 1.0
	mark.z_index = 2
	demon_bar_host.add_child(mark)


func _fx_target() -> Control:
	return figure if figure != null else self


func _capture_fx_home() -> void:
	if not _fx_home_valid:
		_fx_home = Vector2.ZERO
		_fx_home_valid = true
	var t: Control = _fx_target()
	t.position = _fx_home
	t.scale = Vector2.ONE


func reset_fx_pose() -> void:
	if _fx_tween != null:
		_fx_tween.kill()
		_fx_tween = null
	var t: Control = _fx_target()
	t.position = Vector2.ZERO
	t.scale = Vector2.ONE
	t.modulate = Color.WHITE
	scale = Vector2.ONE
	modulate.a = 1.0
	_update_modulate()
	_fx_home_valid = false


## 重排格位前呼叫：停 tween、丟棄舊 home，不把格子拉回舊座標
func clear_fx_state() -> void:
	if _fx_tween != null:
		_fx_tween.kill()
		_fx_tween = null
	_fx_home_valid = false
	var t: Control = _fx_target()
	t.position = Vector2.ZERO
	t.scale = Vector2.ONE
	t.modulate = Color.WHITE
	scale = Vector2.ONE
	modulate.a = 1.0
	_update_modulate()


func is_combatant_dead_visual() -> bool:
	return combatant != null and not combatant.is_alive()


func play_lunge(delta: Vector2) -> void:
	_capture_fx_home()
	if _fx_tween != null:
		_fx_tween.kill()
	var t: Control = _fx_target()
	t.position = _fx_home
	_fx_tween = create_tween()
	_fx_tween.set_ignore_time_scale(true)
	_fx_tween.tween_property(t, "position", _fx_home + delta, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fx_tween.tween_property(t, "position", _fx_home, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 回復／輔助施術：輕抬＋柔亮，非攻擊拉出
func play_cast_support() -> void:
	_capture_fx_home()
	if _fx_tween != null:
		_fx_tween.kill()
	var t: Control = _fx_target()
	t.position = _fx_home
	t.modulate = Color(1.08, 1.12, 1.06, 1.0)
	_fx_tween = create_tween()
	_fx_tween.set_ignore_time_scale(true)
	_fx_tween.tween_property(t, "position", _fx_home + Vector2(0, -6), 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fx_tween.parallel().tween_property(t, "scale", Vector2(1.02, 1.05), 0.1)
	_fx_tween.tween_property(t, "position", _fx_home, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fx_tween.parallel().tween_property(t, "scale", Vector2.ONE, 0.14)
	_fx_tween.parallel().tween_property(t, "modulate", Color.WHITE, 0.14)


## 受治療／增益：向上脈衝＋語義色閃，非受擊擊退
func play_receive_support(is_heal: bool = true) -> void:
	_capture_fx_home()
	if _fx_tween != null:
		_fx_tween.kill()
	var t: Control = _fx_target()
	var flash: Color = Color(0.92, 1.18, 1.05, 1.0) if is_heal else Color(0.95, 1.1, 1.18, 1.0)
	t.modulate = flash
	_fx_tween = create_tween()
	_fx_tween.set_ignore_time_scale(true)
	_fx_tween.tween_property(t, "position", _fx_home + Vector2(0, -5), 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fx_tween.parallel().tween_property(t, "scale", Vector2(1.06, 1.08), 0.1)
	_fx_tween.tween_property(t, "position", _fx_home, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fx_tween.parallel().tween_property(t, "scale", Vector2.ONE, 0.16)
	_fx_tween.parallel().tween_property(t, "modulate", Color.WHITE, 0.16)


func play_hit_react(knock: Vector2, emphasize: bool = false) -> void:
	_capture_fx_home()
	if _fx_tween != null:
		_fx_tween.kill()
	## 更明顯閃白＋擠壓，避免「有時像沒受擊」；只動角色層
	var t: Control = _fx_target()
	var flash: Color = Color(1.55, 1.25, 1.15, 1.0) if emphasize else Color(1.38, 1.12, 1.05, 1.0)
	t.modulate = flash
	t.position = _fx_home
	_fx_tween = create_tween()
	_fx_tween.set_ignore_time_scale(true)
	_fx_tween.tween_property(t, "position", _fx_home + knock, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fx_tween.parallel().tween_property(t, "scale", Vector2(1.06, 0.90), 0.07)
	_fx_tween.tween_property(t, "position", _fx_home, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_fx_tween.parallel().tween_property(t, "scale", Vector2.ONE, 0.15)
	_fx_tween.parallel().tween_property(t, "modulate", Color.WHITE, 0.15)


func play_dodge(attack_dir: Vector2) -> void:
	_capture_fx_home()
	if _fx_tween != null:
		_fx_tween.kill()
	var t: Control = _fx_target()
	var side := Vector2(-attack_dir.y, attack_dir.x)
	if side.length_squared() < 0.01:
		side = Vector2(0, -1)
	side = side.normalized() * 12.0
	_fx_tween = create_tween()
	_fx_tween.set_ignore_time_scale(true)
	_fx_tween.tween_property(t, "position", _fx_home + side, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fx_tween.tween_property(t, "position", _fx_home, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_death_pop() -> void:
	_capture_fx_home()
	if _fx_tween != null:
		_fx_tween.kill()
	var t: Control = _fx_target()
	_fx_tween = create_tween()
	_fx_tween.set_ignore_time_scale(true)
	_fx_tween.tween_property(t, "scale", Vector2(1.08, 0.88), 0.06)
	_fx_tween.tween_property(t, "scale", Vector2(0.92, 0.92), 0.16)
	_fx_tween.parallel().tween_property(t, "modulate:a", 0.35, 0.16)


func show_float_text(lines: Array, emphasize: bool = false) -> void:
	## lines: Array of {text, color}；我方偏右、敵方偏左，避免遮名。
	if lines.is_empty():
		return
	var host := Control.new()
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.z_index = 20
	add_child(host)
	var ally_side: bool = combatant == null or combatant.is_ally()
	var x_off: float = size.x * 0.42 if ally_side else size.x * -0.08
	var y: float = 2.0
	for entry in lines:
		var lab := Label.new()
		lab.text = str(entry.get("text", ""))
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if ally_side else HORIZONTAL_ALIGNMENT_RIGHT
		InkUI.apply_label_font(lab, 16 if emphasize else 13, false, entry.get("color", InkUI.FLOAT_DMG) as Color)
		lab.add_theme_color_override("font_outline_color", InkUI.FLOAT_OUTLINE)
		lab.add_theme_constant_override("outline_size", 4)
		var lw: float = maxf(48.0, size.x * 0.55)
		lab.position = Vector2(x_off if ally_side else size.x - lw + x_off, y)
		lab.size = Vector2(lw, 20)
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(lab)
		y += 16.0 if not emphasize else 20.0
	## 飄出角色框（父格 clip_contents=false）
	var rise: float = 36.0 if emphasize else 28.0
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(host, "position:y", host.position.y - rise, FLOAT_FADE_SEC)
	tw.parallel().tween_property(host, "modulate:a", 0.0, FLOAT_FADE_SEC).set_delay(FLOAT_HOLD_SEC)
	tw.tween_callback(host.queue_free)


func _update_modulate() -> void:
	if selected or is_current_actor:
		modulate = Color(1.06, 1.04, 0.98)
	elif targetable:
		modulate = Color(1.12, 1.06, 0.98)
	elif move_dest:
		modulate = Color(0.96, 1.08, 1.04)
	else:
		modulate = Color.WHITE


func _on_mouse_entered() -> void:
	if combatant != null and combatant.is_alive():
		unit_hovered.emit(combatant)


func _on_mouse_exited() -> void:
	unit_unhovered.emit(combatant)


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var pos: Vector2i = Vector2i(-1, -1)
			if has_meta("grid_pos"):
				pos = get_meta("grid_pos")
			cell_clicked.emit(pos, combatant)
			if combatant != null and combatant.is_alive():
				unit_clicked.emit(combatant)
