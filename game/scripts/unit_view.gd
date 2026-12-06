extends Panel
## 戰場格（暗黑地牢風）：圖標 + 血／心魔條 + 狀態圖標。細部數值在左下名冊。

signal unit_clicked(combatant: Combatant)
signal cell_clicked(pos: Vector2i, combatant: Combatant)
signal unit_hovered(combatant: Combatant)
signal unit_unhovered(combatant: Combatant)

const HP_BAR_H: int = 14
const DEMON_BAR_H: int = 8
const FLOAT_FADE_SEC: float = 1.5
const FLOAT_HOLD_SEC: float = 0.52

var combatant: Combatant = null
var selected: bool = false
var targetable: bool = false
var is_current_actor: bool = false
var move_dest: bool = false
var frontier_edge: bool = false

@onready var icon_label: Label = $VBox/IconLabel
@onready var status_row: HBoxContainer = $VBox/StatusRow
@onready var empty_label: Label = $EmptyLabel
@onready var hp_bar_host: Control = $VBox/HpBarHost
@onready var hp_bg: ColorRect = $VBox/HpBarHost/HpBg
@onready var hp_fill: ColorRect = $VBox/HpBarHost/HpFill
@onready var hp_ticks: Control = $VBox/HpBarHost/HpTicks
@onready var hp_value: Label = $VBox/HpBarHost/HpValue
@onready var demon_bar_host: Control = $VBox/DemonBarHost
@onready var demon_bg: ColorRect = $VBox/DemonBarHost/DemonBg
@onready var demon_fill: ColorRect = $VBox/DemonBarHost/DemonFill


func _ready() -> void:
	gui_input.connect(_on_gui_input)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	if hp_bar_host:
		hp_bar_host.resized.connect(_on_hp_bar_resized)
	refresh()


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


func set_move_dest(v: bool) -> void:
	move_dest = v
	_update_modulate()


func set_frontier_edge(v: bool) -> void:
	frontier_edge = v
	if combatant == null or not combatant.is_alive():
		_apply_empty_style()


func _set_body_visible(v: bool) -> void:
	if icon_label:
		icon_label.visible = v
	if status_row:
		status_row.visible = v
	if hp_bar_host:
		hp_bar_host.visible = v
	if demon_bar_host:
		demon_bar_host.visible = v and combatant != null and combatant.uses_heart_demon()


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
		icon_label.add_theme_font_size_override("font_size", 14 if name_len <= 5 else 11)

	_refresh_hp_bar()
	_refresh_demon_bar()
	_rebuild_status_icons()
	_apply_unit_style()
	_update_modulate()


func _apply_empty_style() -> void:
	var style_empty := StyleBoxFlat.new()
	style_empty.bg_color = Color(0.1, 0.09, 0.08, 0.9)
	style_empty.set_border_width_all(1)
	style_empty.border_color = Color(0.28, 0.22, 0.18)
	if frontier_edge:
		style_empty.border_width_right = 3
		style_empty.border_color = Color(0.65, 0.32, 0.24)
	add_theme_stylebox_override("panel", style_empty)


func _apply_unit_style() -> void:
	var style := StyleBoxFlat.new()
	if combatant.is_ally():
		style.bg_color = Color(0.16, 0.26, 0.3, 0.96)
	else:
		style.bg_color = Color(0.32, 0.12, 0.12, 0.96)
	var possessed: bool = combatant.uses_heart_demon() and combatant.possessed
	if possessed:
		style.bg_color = style.bg_color.lerp(Color(0.35, 0.08, 0.28, 0.96), 0.45)
	if targetable:
		style.bg_color = style.bg_color.lightened(0.18)
		style.set_border_width_all(2)
		style.border_color = Color(0.82, 0.74, 0.48, 0.95)
	elif possessed:
		style.set_border_width_all(3)
		style.border_color = Color(0.72, 0.22, 0.48, 1)
	else:
		style.set_border_width_all(2)
		style.border_color = Color(0.55, 0.45, 0.35)
	if frontier_edge:
		style.border_width_right = 3
		if not targetable and not possessed:
			style.border_color = Color(0.7, 0.35, 0.28)
	style.set_corner_radius_all(3)
	add_theme_stylebox_override("panel", style)


func _rebuild_status_icons() -> void:
	if status_row == null:
		return
	for child in status_row.get_children():
		child.queue_free()
	if combatant == null or not combatant.is_alive():
		return
	if is_current_actor:
		_add_status_chip("動", Color(0.85, 0.7, 0.35), "本回合行動者")
	if combatant.uses_heart_demon() and combatant.possessed:
		var tip: String = "入魔"
		if combatant.turn_affliction != "":
			tip = "入魔·%s" % combatant.turn_affliction
		_add_status_chip("魔", Color(0.75, 0.25, 0.55), tip)
	elif combatant.uses_heart_demon() and combatant.max_heart_demon > 0 \
			and float(combatant.heart_demon) / float(combatant.max_heart_demon) >= 0.7:
		_add_status_chip("壓", Color(0.55, 0.35, 0.65), "心魔偏高")
	if combatant.hp * 2 <= combatant.max_hp:
		_add_status_chip("危", Color(0.7, 0.3, 0.25), "殘血")
	for entry in combatant.status_labels():
		var code: String = str(entry.get("code", "?"))
		var tip: String = str(entry.get("tip", ""))
		var col: Color = _status_chip_color(code)
		_add_status_chip(code, col, tip)


func _status_chip_color(code: String) -> Color:
	match code:
		"傷":
			return Color(0.78, 0.42, 0.28)
		"嘲":
			return Color(0.72, 0.55, 0.28)
		"防":
			return Color(0.35, 0.55, 0.7)
		"氣":
			return Color(0.55, 0.68, 0.4)
		"毒":
			return Color(0.4, 0.62, 0.35)
		"破":
			return Color(0.65, 0.35, 0.3)
		"震":
			return Color(0.7, 0.55, 0.25)
		"蓄":
			return Color(0.75, 0.45, 0.2)
		"脫":
			return Color(0.4, 0.4, 0.45)
		_:
			return Color(0.45, 0.4, 0.38)


func _add_status_chip(txt: String, col: Color, tip: String) -> void:
	# PanelContainer 可接收滑鼠並顯示 tooltip
	var wrap := PanelContainer.new()
	wrap.tooltip_text = tip
	wrap.mouse_filter = Control.MOUSE_FILTER_PASS
	wrap.custom_minimum_size = Vector2(18, 16)
	var bg := StyleBoxFlat.new()
	bg.bg_color = col
	bg.set_corner_radius_all(2)
	bg.content_margin_left = 3
	bg.content_margin_right = 3
	bg.content_margin_top = 1
	bg.content_margin_bottom = 1
	wrap.add_theme_stylebox_override("panel", bg)
	var chip := Label.new()
	chip.text = txt
	chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.add_theme_font_size_override("font_size", 10)
	chip.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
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
	hp_value.text = "%d" % combatant.hp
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
		demon_fill.color = Color(0.82, 0.2, 0.5, 1)
	elif ratio >= 1.0:
		demon_fill.color = Color(0.75, 0.25, 0.55, 1)
	else:
		demon_fill.color = Color(0.48, 0.28, 0.62, 1)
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
	mark.color = Color(0.95, 0.85, 0.55, 0.95)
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


func show_float_text(lines: Array, emphasize: bool = false) -> void:
	## lines: Array of {text, color}
	var host := Control.new()
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.z_index = 20
	add_child(host)
	var y: float = 4.0
	for entry in lines:
		var lab := Label.new()
		lab.text = str(entry.get("text", ""))
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.add_theme_font_size_override("font_size", 16 if emphasize else 12)
		lab.add_theme_color_override("font_color", entry.get("color", Color.WHITE) as Color)
		lab.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		lab.add_theme_constant_override("outline_size", 4)
		lab.position = Vector2(2, y)
		lab.size = Vector2(maxi(40, int(size.x) - 4), 18)
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host.add_child(lab)
		y += 16.0 if not emphasize else 20.0
	var tw := create_tween()
	tw.tween_property(host, "modulate:a", 0.0, FLOAT_FADE_SEC).set_delay(FLOAT_HOLD_SEC)
	tw.tween_callback(host.queue_free)


func _update_modulate() -> void:
	if selected or is_current_actor:
		modulate = Color(1.25, 1.15, 0.85)
	elif targetable:
		# 淺色可選目標：柔和亮黃，不搶行動者高光
		modulate = Color(1.18, 1.16, 1.05)
	elif move_dest:
		modulate = Color(0.85, 1.25, 0.95)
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
