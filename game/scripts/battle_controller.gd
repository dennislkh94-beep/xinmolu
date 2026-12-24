extends Control
## UI：三關戰役、射程目標、入魔抽取、敵 AI。

const BattlefieldLayoutScript := preload("res://scripts/battlefield_layout.gd")
const CombatFeedbackScript := preload("res://scripts/combat_feedback.gd")

enum UiMode {
	IDLE, PICK_SKILL, PICK_TARGET, PICK_MOVE, RESOLVING,
	PICK_SACRIFICE_VICTIM, PICK_BLOOD_PILL_TARGET, VOLUNTARY_OFFER,
}
enum CampaignStatus { PLAYING, CLEARED, FAILED }

var state: BattleState
var ui_mode: UiMode = UiMode.IDLE
var selected_attacker: Combatant = null
var highlighted_skill: SkillData = null
var confirmed_skill: SkillData = null
var sacrifice_victim: Combatant = null
var combat_fx: Node = null
var _shake_root: Control = null
## 右下檢視的敵方（點選後顯示）
var inspected_enemy: Combatant = null
## 獻祭選角時滑鼠懸停的單位
var hovered_sacrifice_unit: Combatant = null
## 一般懸停（選目標時用於效能絕對區間）
var hovered_unit: Combatant = null
var voluntary_offerer: Combatant = null
var cell_views: Dictionary = {}
var _flow_token: int = 0

const LOG_COLOR_ALLY := InkUI.LOG_ALLY
const LOG_COLOR_ENEMY := InkUI.LOG_ENEMY

var campaign: Array[EncounterData] = []
var stage_index: int = 0
var campaign_status: CampaignStatus = CampaignStatus.PLAYING
var _advancing_stage: bool = false
## 技能演出中：禁止 layout 清掉受擊 tween（否則「有時沒受擊特效」）
var _feedback_busy: bool = false
## id -> snap；另含 "__expedition__" 探險殘響
var party_carry: Dictionary = {}
## 來自 GameSession.outbound.members；空則用預設三人（上限四）
var _roster_members: Array = []
var _return_to_town: bool = false

@onready var battle_grid: Control = $Margin/VBox/Battlefield
@onready var actor_info: RichTextLabel = $Margin/VBox/Bottom/ActorPanel/ActorInfo
@onready var inspect_title: Label = $Margin/VBox/Bottom/InspectPanel/InspectMargin/InspectVBox/InspectTitle
@onready var inspect_stats: RichTextLabel = $Margin/VBox/Bottom/InspectPanel/InspectMargin/InspectVBox/InspectStats
@onready var inspect_skills: VBoxContainer = $Margin/VBox/Bottom/InspectPanel/InspectMargin/InspectVBox/InspectSkills
@onready var status_label: Label = $Margin/VBox/Header/StatusLabel
@onready var avg_demon_label: Label = $Margin/VBox/Header/AvgDemonLabel
@onready var hint_label: Label = $Margin/VBox/Bottom/CommandPanel/CommandMargin/CommandHBox/CommandVBox/HintLabel
@onready var turn_order_row: HBoxContainer = $Margin/VBox/Header/TurnOrderRow
@onready var stage_label: Label = $Margin/VBox/Header/StageLabel
@onready var reset_button: Button = $Margin/VBox/Header/ResetButton
@onready var move_button: Button = $Margin/VBox/Bottom/CommandPanel/CommandMargin/CommandHBox/CommandVBox/ActionRow/MoveButton
@onready var skip_button: Button = $Margin/VBox/Bottom/CommandPanel/CommandMargin/CommandHBox/CommandVBox/ActionRow/SkipButton
@onready var sacrifice_button: Button = $Margin/VBox/Bottom/CommandPanel/CommandMargin/CommandHBox/CommandVBox/ActionRow/SacrificeButton
@onready var skill_panel: PanelContainer = $Margin/VBox/Bottom/CommandPanel
@onready var skill_buttons: HBoxContainer = $Margin/VBox/Bottom/CommandPanel/CommandMargin/CommandHBox/CommandVBox/SkillButtons
@onready var skill_desc: RichTextLabel = $Margin/VBox/Bottom/CommandPanel/CommandMargin/CommandHBox/SkillDesc
@onready var item_grid: GridContainer = $Margin/VBox/Bottom/CommandPanel/CommandMargin/CommandHBox/ItemVBox/ItemGrid
@onready var use_skill_button: Button = $Margin/VBox/Bottom/CommandPanel/CommandMargin/CommandHBox/CommandVBox/ActionRow/UseSkillButton
@onready var cancel_skill_button: Button = $Margin/VBox/Bottom/CommandPanel/CommandMargin/CommandHBox/CommandVBox/ActionRow/CancelSkillButton
@onready var main_vbox: VBoxContainer = $Margin/VBox

const ITEM_BAG_SLOTS: int = 10
const ITEM_ID_BLOOD_PILL := &"blood_pill"

var karma_bar_host: Control = null
var karma_fill: ColorRect = null
var karma_label: Label = null
var karma_possessed_label: Label = null
var _ui_karma_tier: int = -1
var _divider: ColorRect = null
var _ground: ColorRect = null
var settlement: PanelContainer = null
var spirit_stones_run: int = 0
var _pending_settlement: Dictionary = {}


func _ready() -> void:
	move_button.pressed.connect(_on_move_pressed)
	skip_button.pressed.connect(_on_skip_pressed)
	sacrifice_button.pressed.connect(_on_sacrifice_pressed)
	reset_button.pressed.connect(_on_reset_pressed)
	use_skill_button.pressed.connect(_on_use_skill_pressed)
	cancel_skill_button.pressed.connect(_on_cancel_skill_pressed)
	use_skill_button.visible = false
	if avg_demon_label:
		avg_demon_label.visible = false
	_apply_ink_chrome()
	_style_skill_panel()
	_lock_chrome_heights()
	_build_item_bag_slots()
	_build_karma_bar()
	_build_settlement_overlay()
	_build_combat_fx()
	_build_grid_cells()
	if not battle_grid.resized.is_connected(_layout_iso_battlefield):
		battle_grid.resized.connect(_layout_iso_battlefield)
	_start_campaign()


func _build_combat_fx() -> void:
	combat_fx = CombatFeedbackScript.new()
	combat_fx.name = "CombatFeedback"
	add_child(combat_fx)


func _exit_tree() -> void:
	if combat_fx != null and combat_fx.has_method("shutdown"):
		combat_fx.call("shutdown")


func _build_settlement_overlay() -> void:
	var script: Script = load("res://scripts/settlement_overlay.gd") as Script
	settlement = PanelContainer.new()
	settlement.set_script(script)
	add_child(settlement)
	settlement.confirmed.connect(_on_settlement_confirmed)


func _apply_ink_chrome() -> void:
	var bg := get_node_or_null("Background") as ColorRect
	if bg:
		bg.color = InkUI.BG
	InkUI.apply_label_font(stage_label, 13, false, InkUI.SECONDARY)
	if status_label:
		status_label.visible = false
	if avg_demon_label:
		avg_demon_label.visible = false
	if hint_label:
		hint_label.visible = false
	var item_title := get_node_or_null("Margin/VBox/Bottom/CommandPanel/CommandMargin/CommandHBox/ItemVBox/ItemBagTitle") as Label
	if item_title:
		InkUI.apply_label_font(item_title, 11, false, InkUI.MUTED)
	if skill_desc:
		skill_desc.bbcode_enabled = true
		skill_desc.fit_content = false
		skill_desc.scroll_active = true
		skill_desc.meta_underlined = false
		InkUI.apply_richtext_font(skill_desc, 13, InkUI.SECONDARY)
		if not skill_desc.meta_hover_started.is_connected(_on_skill_desc_meta_hover):
			skill_desc.meta_hover_started.connect(_on_skill_desc_meta_hover)
		if not skill_desc.meta_hover_ended.is_connected(_on_skill_desc_meta_hover_end):
			skill_desc.meta_hover_ended.connect(_on_skill_desc_meta_hover_end)
	InkUI.apply_label_font(inspect_title, 13, false, InkUI.SACRIFICE)
	InkUI.apply_richtext_font(actor_info, 12, InkUI.INK)
	InkUI.apply_richtext_font(inspect_stats, 11, InkUI.INK)
	InkUI.apply_button_font(reset_button, 12)
	InkUI.apply_button_font(move_button, 14)
	InkUI.apply_button_font(skip_button, 14)
	InkUI.apply_button_font(sacrifice_button, 14)
	InkUI.apply_button_font(use_skill_button, 13)
	InkUI.apply_button_font(cancel_skill_button, 13)
	_style_neutral_button(reset_button)
	_style_neutral_button(use_skill_button)
	_style_neutral_button(cancel_skill_button)
	for panel_path in [
		"Margin/VBox/Bottom/ActorPanel",
		"Margin/VBox/Bottom/CommandPanel",
		"Margin/VBox/Bottom/InspectPanel",
	]:
		var panel := get_node_or_null(panel_path) as PanelContainer
		if panel:
			panel.add_theme_stylebox_override("panel", InkUI.panel_style())



func _build_karma_bar() -> void:
	## 水平跟 VBox 伸展即可；勿用戰場像素寬當 min_size（會撐破 Margin／觸發再排版）。
	karma_bar_host = PanelContainer.new()
	karma_bar_host.name = "KarmaBar"
	karma_bar_host.custom_minimum_size = Vector2(0, 18)
	karma_bar_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	karma_bar_host.add_theme_stylebox_override("panel", InkUI.panel_style(InkUI.PANEL, InkUI.STROKE, 3))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	karma_bar_host.add_child(row)

	var track := Control.new()
	track.name = "KarmaTrack"
	track.custom_minimum_size = Vector2(120, 12)
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.clip_contents = true
	row.add_child(track)

	var track_bg := ColorRect.new()
	track_bg.color = InkUI.HP_TRACK
	track_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	track_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(track_bg)

	karma_fill = ColorRect.new()
	karma_fill.name = "KarmaFill"
	karma_fill.color = _karma_bar_fill_color(0)
	karma_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	karma_fill.anchor_right = 0.0
	karma_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(karma_fill)

	karma_label = Label.new()
	karma_label.name = "KarmaLabel"
	karma_label.text = "共業 — · 清平"
	InkUI.apply_label_font(karma_label, 12, false, InkUI.KARMA)
	karma_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	karma_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(karma_label)

	karma_possessed_label = Label.new()
	karma_possessed_label.name = "KarmaPossessedLabel"
	karma_possessed_label.text = ""
	InkUI.apply_label_font(karma_possessed_label, 11, false, InkUI.XINMO)
	karma_possessed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	karma_possessed_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(karma_possessed_label)

	main_vbox.add_child(karma_bar_host)
	main_vbox.move_child(karma_bar_host, battle_grid.get_index())


func _karma_bar_fill_color(tier: int) -> Color:
	return InkUI.karma_fill(tier)


func _style_skill_panel() -> void:
	skill_panel.add_theme_stylebox_override("panel", InkUI.panel_style())
	_style_utility_button(move_button)
	_style_utility_button(skip_button)
	_style_sacrifice_button(sacrifice_button)


func _lock_chrome_heights() -> void:
	## 點選後說明／檢視變長時，禁止撐高底欄或技能列去擠戰場
	if skill_panel:
		skill_panel.clip_contents = true
		skill_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		skill_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if skill_desc:
		skill_desc.fit_content = false
		skill_desc.scroll_active = true
	var bottom := get_node_or_null("Margin/VBox/Bottom") as Control
	if bottom:
		bottom.clip_contents = true
		bottom.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		bottom.custom_minimum_size = Vector2(0, 180)
	if battle_grid:
		battle_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if inspect_stats:
		inspect_stats.fit_content = false
		inspect_stats.scroll_active = true
	_wrap_inspect_skills_scroll()


func _wrap_inspect_skills_scroll() -> void:
	if inspect_skills == null:
		return
	var parent: Node = inspect_skills.get_parent()
	if parent == null or parent is ScrollContainer:
		return
	var scroll := ScrollContainer.new()
	scroll.name = "InspectSkillsScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var idx: int = inspect_skills.get_index()
	parent.remove_child(inspect_skills)
	scroll.add_child(inspect_skills)
	parent.add_child(scroll)
	parent.move_child(scroll, idx)
	inspect_skills.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _style_utility_button(btn: Button) -> void:
	var normal := InkUI.button_style(InkUI.UTILITY_BTN, InkUI.UTILITY_BORDER, 3)
	btn.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = InkUI.UTILITY_BTN.lightened(0.08)
	btn.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate()
	pressed.bg_color = InkUI.UTILITY_BTN.darkened(0.08)
	btn.add_theme_stylebox_override("pressed", pressed)
	var disabled := InkUI.button_style(InkUI.UTILITY_DISABLED, InkUI.UTILITY_DISABLED_BORDER, 3)
	btn.add_theme_stylebox_override("disabled", disabled)
	InkUI.apply_button_font(btn, 14, InkUI.UTILITY_BTN_TEXT)
	btn.add_theme_color_override("font_disabled_color", InkUI.MUTED)
	InkUI.apply_button_font(btn, 12, InkUI.MUTED)


func _style_sacrifice_button(btn: Button) -> void:
	var normal := InkUI.button_style(InkUI.SACRIFICE_BTN, InkUI.SACRIFICE_BTN_BORDER, 6)
	normal.set_border_width_all(2)
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = InkUI.SACRIFICE_BTN.lightened(0.1)
	btn.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate()
	pressed.bg_color = InkUI.SACRIFICE_BTN.darkened(0.12)
	btn.add_theme_stylebox_override("pressed", pressed)
	var disabled := normal.duplicate()
	disabled.bg_color = InkUI.SACRIFICE.darkened(0.35)
	disabled.border_color = InkUI.MUTED
	btn.add_theme_stylebox_override("disabled", disabled)
	InkUI.apply_button_font(btn, 16, InkUI.SACRIFICE_BTN_TEXT)
	btn.text = "獻 祭"
	btn.tooltip_text = "獻祭其他隊友（可失敗）。成功：職業雙段＋團債心魔；本趟退場，回城移出名冊。"


func _build_item_bag_slots() -> void:
	while item_grid.get_child_count() > 0:
		var old: Node = item_grid.get_child(0)
		item_grid.remove_child(old)
		old.queue_free()
	for i in range(ITEM_BAG_SLOTS):
		var slot := Button.new()
		slot.custom_minimum_size = Vector2(32, 32)
		slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot.focus_mode = Control.FOCUS_NONE
		slot.clip_text = true
		InkUI.apply_button_font(slot, 10)
		_style_item_slot(slot, false)
		item_grid.add_child(slot)


func _style_item_slot(btn: Button, filled: bool) -> void:
	var normal := StyleBoxFlat.new()
	if filled:
		normal.bg_color = InkUI.DUOJI.lightened(0.45)
		normal.border_color = InkUI.DUOJI
	else:
		normal.bg_color = InkUI.PANEL.darkened(0.04)
		normal.border_color = InkUI.STROKE
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(0)
	normal.content_margin_left = 2
	normal.content_margin_right = 2
	normal.content_margin_top = 2
	normal.content_margin_bottom = 2
	btn.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = normal.bg_color.lightened(0.08)
	btn.add_theme_stylebox_override("hover", hover)
	var disabled_sb := normal.duplicate()
	disabled_sb.bg_color = InkUI.EMPTY_CELL
	disabled_sb.border_color = InkUI.STROKE.darkened(0.1)
	btn.add_theme_stylebox_override("disabled", disabled_sb)


func _skill_icon_path(skill: SkillData) -> String:
	match String(skill.skill_id):
		"smoke_pierce":
			return "res://assets/art/battle/temp/skill_smoke_pierce.png"
		"ask_blade":
			return "res://assets/art/battle/temp/skill_ask_blade.png"
		"sword_focus":
			return "res://assets/art/battle/temp/skill_sword_focus.png"
		_:
			return ""


func _square_icon_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := InkUI.button_style(bg, border, 0)
	style.content_margin_left = 2
	style.content_margin_right = 2
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	return style


func _style_skill_icon_button(btn: Button, skill: SkillData) -> void:
	var normal := _square_icon_style(InkUI.PANEL, InkUI.STROKE)
	btn.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = InkUI.PANEL.darkened(0.06)
	btn.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate()
	pressed.bg_color = InkUI.STROKE.lightened(0.2)
	btn.add_theme_stylebox_override("pressed", pressed)
	var disabled := normal.duplicate()
	disabled.bg_color = InkUI.EMPTY_CELL
	disabled.border_color = InkUI.STROKE.darkened(0.1)
	btn.add_theme_stylebox_override("disabled", disabled)
	var path: String = _skill_icon_path(skill)
	if path != "" and ResourceLoader.exists(path):
		btn.text = ""
		btn.icon = load(path) as Texture2D
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		btn.add_theme_constant_override("icon_max_width", 52)
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		btn.clip_contents = true
	else:
		btn.text = skill.skill_name
		InkUI.apply_button_font(btn, 11)


func _style_neutral_button(btn: Button) -> void:
	var normal := InkUI.button_style(InkUI.PANEL, InkUI.STROKE)
	btn.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = InkUI.PANEL.darkened(0.06)
	btn.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate()
	pressed.bg_color = InkUI.STROKE.lightened(0.2)
	btn.add_theme_stylebox_override("pressed", pressed)
	var disabled := normal.duplicate()
	disabled.bg_color = InkUI.EMPTY_CELL
	disabled.border_color = InkUI.STROKE.darkened(0.1)
	btn.add_theme_stylebox_override("disabled", disabled)


func _style_action_button(btn: Button, bg: Color) -> void:
	var normal := InkUI.button_style(bg, InkUI.STROKE)
	btn.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = bg.lightened(0.1)
	btn.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate()
	pressed.bg_color = bg.darkened(0.08)
	btn.add_theme_stylebox_override("pressed", pressed)
	var disabled := normal.duplicate()
	disabled.bg_color = InkUI.EMPTY_CELL
	disabled.border_color = InkUI.STROKE.darkened(0.1)
	btn.add_theme_stylebox_override("disabled", disabled)
	InkUI.apply_button_font(btn, 14)


func _build_grid_cells() -> void:
	for child in battle_grid.get_children():
		child.queue_free()
	cell_views.clear()
	_shake_root = Control.new()
	_shake_root.name = "ShakeRoot"
	_shake_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shake_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_grid.add_child(_shake_root)
	if combat_fx != null and combat_fx.has_method("setup"):
		combat_fx.call("setup", _shake_root)
	_ground = ColorRect.new()
	_ground.name = "IsoGround"
	_ground.color = Color("D8D2C6")
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shake_root.add_child(_ground)
	_divider = ColorRect.new()
	_divider.name = "SideDivider"
	_divider.color = InkUI.DIVIDER
	_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shake_root.add_child(_divider)

	var unit_script: Script = load("res://scripts/unit_view.gd") as Script
	for y in range(BattleState.GRID_H):
		for x in range(BattleState.GRID_W):
			var cell := _make_unit_cell(unit_script)
			cell.custom_minimum_size = Vector2(72, 120)
			cell.set_meta("grid_pos", Vector2i(x, y))
			cell.tooltip_text = "格 (%d,%d)" % [x + 1, y + 1]
			_shake_root.add_child(cell)
			cell_views[Vector2i(x, y)] = cell
			cell.unit_clicked.connect(_on_unit_clicked)
			cell.cell_clicked.connect(_on_cell_clicked)
			cell.unit_hovered.connect(_on_unit_hovered)
			cell.unit_unhovered.connect(_on_unit_unhovered)
	call_deferred("_layout_iso_battlefield")


func _layout_iso_battlefield() -> void:
	if battle_grid == null or cell_views.is_empty():
		return
	## 必須用實際戰場尺寸；若寫死下限，底欄一長高就會把前排裁掉，看起來像整頁上移
	var w: float = maxf(battle_grid.size.x, 80.0)
	var h: float = maxf(battle_grid.size.y, 80.0)
	## 共業條只跟水平伸展，勿把 min_width 設成戰場寬——會觸發 VBox 再排版迴圈變形
	if karma_bar_host != null:
		karma_bar_host.custom_minimum_size = Vector2(0, 18)
		karma_bar_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## 界線前推重排前清演出／震動，避免舊 tween／fx_home 把格「浮」回舊位
	## 演出進行中只改座標、不清 tween（否則受擊被 layout 掐掉）
	if not _feedback_busy and combat_fx != null and combat_fx.has_method("clear_shake"):
		combat_fx.call("clear_shake")
	var split_x: int = state.enemy_min_x if state != null else BattleState.ENEMY_MIN_X
	var layout: Dictionary = BattlefieldLayoutScript.compute(w, h, split_x)
	var mid_x: float = float(layout["mid_x"])
	var pad_y: float = float(layout.get("pad_y", BattlefieldLayoutScript.PAD_Y))
	var usable_h: float = maxf(h - pad_y * 2.0, 80.0)
	if _divider:
		var dw: float = 4.0
		_divider.position = Vector2(mid_x - dw * 0.5, pad_y)
		_divider.size = Vector2(dw, usable_h)
		_divider.z_index = 1
	var cells: Dictionary = layout["cells"] as Dictionary
	for pos in cell_views.keys():
		var cell: Control = cell_views[pos] as Control
		if cell == null:
			continue
		if not _feedback_busy:
			if cell.has_method("clear_fx_state"):
				cell.call("clear_fx_state")
			elif cell.has_method("reset_fx_pose"):
				cell.call("reset_fx_pose")
		var rect: Rect2 = cells.get(pos, Rect2()) as Rect2
		## 演出中勿硬寫 position，否則掐死受擊位移
		if not _feedback_busy:
			cell.position = rect.position
		cell.size = rect.size
		var unit: Combatant = state.get_at(pos.x, pos.y) if state != null else null
		var occupied: bool = unit != null and unit.is_alive()
		cell.z_index = (6 if occupied else 2) + pos.y
	if not _feedback_busy and combat_fx != null and combat_fx.has_method("setup") and _shake_root != null:
		combat_fx.call("setup", _shake_root)


func _make_unit_cell(unit_script: Script) -> Panel:
	var cell := Panel.new()
	cell.set_script(unit_script)
	## 允許傷害飄字超出角色框；血條等子節點各自 clip
	cell.clip_contents = false

	var empty := Label.new()
	empty.name = "EmptyLabel"
	empty.text = "·"
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty.set_anchors_preset(Control.PRESET_FULL_RECT)
	empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(empty)

	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	vbox.add_theme_constant_override("separation", 1)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.clip_contents = false
	cell.add_child(vbox)

	var intent_l := Label.new()
	intent_l.name = "IntentLabel"
	intent_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intent_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	intent_l.clip_text = true
	intent_l.visible = false
	intent_l.custom_minimum_size = Vector2(0, 11)
	intent_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	InkUI.apply_label_font(intent_l, 9, false, InkUI.KARMA)
	vbox.add_child(intent_l)

	## 全身佔位區；名字疊在框左下，狀態小標疊在側邊
	var figure_host := Control.new()
	figure_host.name = "FigureHost"
	figure_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	figure_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	figure_host.custom_minimum_size = Vector2(0, 96)
	figure_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	figure_host.clip_contents = false
	vbox.add_child(figure_host)

	var figure := Control.new()
	figure.name = "Figure"
	## 勿 FULL_RECT：前衝／受擊要改 position，錨點會把位移吃掉或打壞
	figure.position = Vector2.ZERO
	figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	figure.clip_contents = false
	figure_host.add_child(figure)

	var status_row := HBoxContainer.new()
	status_row.name = "StatusRow"
	status_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	status_row.add_theme_constant_override("separation", 2)
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_row.set_anchors_preset(Control.PRESET_TOP_LEFT)
	status_row.offset_left = 2
	status_row.offset_top = 2
	status_row.offset_right = 72
	status_row.offset_bottom = 16
	figure_host.add_child(status_row)

	var icon_l := Label.new()
	icon_l.name = "IconLabel"
	icon_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	icon_l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	icon_l.clip_text = true
	icon_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	icon_l.offset_left = 3
	icon_l.offset_top = -16
	icon_l.offset_right = 88
	icon_l.offset_bottom = -1
	InkUI.apply_label_font(icon_l, 11, false, InkUI.INK)
	figure_host.add_child(icon_l)

	var hp_host := Control.new()
	hp_host.name = "HpBarHost"
	hp_host.custom_minimum_size = Vector2(0, 12)
	hp_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_host.clip_contents = true
	vbox.add_child(hp_host)

	var hp_bg := ColorRect.new()
	hp_bg.name = "HpBg"
	hp_bg.color = InkUI.HP_TRACK
	hp_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_host.add_child(hp_bg)

	var hp_fill := ColorRect.new()
	hp_fill.name = "HpFill"
	hp_fill.color = InkUI.HP_FILL
	hp_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_host.add_child(hp_fill)

	var hp_ticks := Control.new()
	hp_ticks.name = "HpTicks"
	hp_ticks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hp_ticks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_host.add_child(hp_ticks)

	var hp_value := Label.new()
	hp_value.name = "HpValue"
	hp_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(hp_value, 10, false, InkUI.HP_TEXT)
	hp_value.add_theme_color_override("font_outline_color", Color(0.12, 0.14, 0.12, 0.9))
	hp_value.add_theme_constant_override("outline_size", 2)
	hp_value.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hp_value.offset_left = 0
	hp_value.offset_top = 0
	hp_value.offset_right = 0
	hp_value.offset_bottom = 0
	hp_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_host.add_child(hp_value)

	var demon_host := Control.new()
	demon_host.name = "DemonBarHost"
	demon_host.custom_minimum_size = Vector2(0, 5)
	demon_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	demon_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demon_host.clip_contents = true
	vbox.add_child(demon_host)

	var demon_bg := ColorRect.new()
	demon_bg.name = "DemonBg"
	demon_bg.color = InkUI.XINMO_TRACK
	demon_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	demon_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demon_host.add_child(demon_bg)

	var demon_fill := ColorRect.new()
	demon_fill.name = "DemonFill"
	demon_fill.color = InkUI.XINMO
	demon_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	demon_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demon_host.add_child(demon_fill)

	return cell


func _start_campaign() -> void:
	_flow_token += 1
	if combat_fx != null and combat_fx.has_method("shutdown"):
		combat_fx.call("shutdown")
	_telemetry_end_run_if_needed("reset")
	campaign = EncounterData.campaign()
	stage_index = 0
	party_carry.clear()
	spirit_stones_run = 0
	campaign_status = CampaignStatus.PLAYING
	_advancing_stage = false
	_pending_settlement.clear()
	_roster_members.clear()
	_return_to_town = false
	var gs: Node = get_node_or_null("/root/GameSession")
	if gs != null and gs.has_method("has_outbound") and gs.has_outbound():
		_roster_members = (gs.outbound.get("members", []) as Array).duplicate(true)
		_return_to_town = true
	if settlement != null:
		settlement.visible = false
	PlaytestTelemetry.begin_run()
	_load_current_stage(42)


func _telemetry_sacrifice_used() -> bool:
	if state != null and state.sacrifice_done:
		return true
	var exp: Dictionary = party_carry.get("__expedition__", {}) as Dictionary
	return bool(exp.get("sacrifice_done", false))


func _telemetry_end_run_if_needed(outcome: String) -> void:
	if not PlaytestTelemetry.has_active_run():
		return
	var cleared: int = stage_index
	if outcome == "clear":
		cleared = campaign.size()
	PlaytestTelemetry.end_run(outcome, cleared, _telemetry_sacrifice_used())


func _party_snap_for_telemetry() -> Array:
	var out: Array = []
	if state == null:
		return out
	for c in state.combatants:
		if not c.is_ally():
			continue
		out.append({
			"id": c.id,
			"dao": c.dao_path,
			"hp": c.hp,
			"max_hp": c.max_hp,
			"heart_demon": c.heart_demon,
			"alive": c.is_alive(),
			"sacrificed": c.id == state.sacrificed_victim_id,
		})
	return out


func _emit_stage_start() -> void:
	if state == null:
		return
	var enc_title: String = ""
	if stage_index >= 0 and stage_index < campaign.size():
		enc_title = campaign[stage_index].title
	PlaytestTelemetry.stage_id = state.encounter_id
	PlaytestTelemetry.emit_event("stage_start", {
		"stage_index": stage_index,
		"title": enc_title,
	})


func _emit_stage_end() -> void:
	if state == null:
		return
	PlaytestTelemetry.emit_event("stage_end", {
		"winner": state.winner,
		"round_index": state.round_index,
		"party": _party_snap_for_telemetry(),
	})


func _excluded_ally_ids() -> Array:
	var out: Array = []
	for key in party_carry.keys():
		if str(key) == "__expedition__":
			continue
		var snap: Variant = party_carry[key]
		if snap is Dictionary and bool(snap.get("sacrificed", false)):
			out.append(str(key))
	return out


func _load_current_stage(p_seed: int = 0) -> void:
	_flow_token += 1
	if p_seed == 0:
		p_seed = 40 + stage_index * 17
	var enc: EncounterData = campaign[stage_index]
	state = BattleState.make_battle_from_encounter(
		enc, p_seed, _excluded_ally_ids(), _roster_members
	)
	_apply_party_carry()
	_apply_expedition_to_state()
	_clear_skill_selection()
	inspected_enemy = null
	ui_mode = UiMode.IDLE
	_emit_stage_start()
	if PlaytestTelemetry.enabled and stage_index == 0:
		state.append_log("試玩紀錄：%s" % PlaytestTelemetry.absolute_path())
	_refresh_all()
	_drive_phase()


func _apply_party_carry() -> void:
	if party_carry.is_empty():
		return
	for c in state.combatants:
		if not c.is_ally():
			continue
		if not party_carry.has(c.id):
			continue
		var snap: Dictionary = party_carry[c.id]
		if bool(snap.get("sacrificed", false)):
			continue
		c.max_hp = int(snap.get("max_hp", c.max_hp))
		c.hp = clampi(int(snap.get("hp", c.hp)), 1, c.max_hp)
		c.max_heart_demon = int(snap.get("max_heart_demon", c.max_heart_demon))
		c.heart_demon = clampi(int(snap.get("heart_demon", 0)), 0, c.max_heart_demon)
		c.possessed = bool(snap.get("possessed", false))
		c.ever_possessed_this_trip = bool(snap.get("ever_possessed_this_trip", c.possessed))
		c.clarity_cleared_this_trip = bool(snap.get("clarity_cleared_this_trip", false))
		if snap.has("attack_power"):
			c.attack_power = int(snap.get("attack_power", c.attack_power))
		if snap.has("defense"):
			c.defense = int(snap.get("defense", c.defense))
		if snap.has("speed"):
			c.speed = int(snap.get("speed", c.speed))
		if snap.has("crit_chance"):
			c.crit_chance = float(snap.get("crit_chance", c.crit_chance))
		if snap.has("extra_attack_heart_demon"):
			c.extra_attack_heart_demon = int(snap.get("extra_attack_heart_demon", 0))
		c.try_enter_possession()
		c.try_clear_possession_by_threshold()
		if bool(snap.get("was_dead", false)):
			c.apply_death_return_penalties()
			state.append_log(
				"%s 被拖回戰場——殘軀（約二成血），攻防敏受創，心魔難安。" % c.display_name
			)


func _apply_expedition_to_state() -> void:
	var exp: Dictionary = party_carry.get("__expedition__", {}) as Dictionary
	if exp.is_empty():
		return
	state.sacrifice_done = bool(exp.get("sacrifice_done", false))
	state.sacrificed_victim_id = str(exp.get("victim_id", ""))
	state.sacrificed_rite = str(exp.get("rite", ""))
	state.sacrificed_dao = str(exp.get("dao", ""))
	state.voluntary_offer_used = bool(exp.get("voluntary_offer_used", false))
	state.spirit_stone_mult = float(exp.get("spirit_stone_mult", 1.0))
	# 體／劍殘響已寫進 party_carry 數值；藥祭每場重掛回流與血餘丹
	for mod in exp.get("mods", []) as Array:
		if mod is Dictionary:
			var mid: String = str((mod as Dictionary).get("id", ""))
			if mid == "alchemy_echo" or mid == "alchemy_dregs":
				state.apply_expedition_mod_dict(mod as Dictionary)
	if state.sacrifice_done:
		var name_hint: String = str(exp.get("victim_name", state.sacrificed_victim_id))
		state.append_log("本趟已獻／殉·%s（%s）。缺席者不再歸隊。" % [
			name_hint, state.sacrificed_dao,
		])
	if state.voluntary_offer_used and not state.sacrifice_done:
		state.append_log("本趟自願殉隊機會已過（曾拒或已問）。")


func _expedition_has_mod_id(mod_id: String) -> bool:
	var exp: Dictionary = party_carry.get("__expedition__", {}) as Dictionary
	for mod in exp.get("mods", []) as Array:
		if mod is Dictionary and str(mod.get("id", "")) == mod_id:
			return true
	return false


func _snapshot_party() -> void:
	var sacrificed_keep: Dictionary = {}
	for key in party_carry.keys():
		if str(key) == "__expedition__":
			continue
		var snap: Variant = party_carry[key]
		if snap is Dictionary and bool(snap.get("sacrificed", false)):
			sacrificed_keep[str(key)] = snap
	var exp_keep: Dictionary = party_carry.get("__expedition__", {}) as Dictionary
	if state != null and state.sacrifice_done:
		exp_keep = _build_expedition_dict_from_state(exp_keep)

	party_carry.clear()
	for key in sacrificed_keep.keys():
		party_carry[key] = sacrificed_keep[key]
	if not exp_keep.is_empty():
		party_carry["__expedition__"] = exp_keep

	if state == null:
		return
	for c in state.combatants:
		if not c.is_ally():
			continue
		if c.id == state.sacrificed_victim_id:
			var exp_now: Dictionary = party_carry.get("__expedition__", {}) as Dictionary
			party_carry[c.id] = {
				"sacrificed": true,
				"voluntary": bool(exp_now.get("voluntary_sacrifice", false)),
				"rite": state.sacrificed_rite,
				"dao": state.sacrificed_dao,
				"display_name": c.display_name,
				"stage_index": stage_index,
			}
			continue
		party_carry[c.id] = {
			"hp": c.hp,
			"max_hp": c.max_hp,
			"heart_demon": c.heart_demon,
			"max_heart_demon": c.max_heart_demon,
			"possessed": c.possessed,
			"ever_possessed_this_trip": c.ever_possessed_this_trip,
			"clarity_cleared_this_trip": c.clarity_cleared_this_trip,
			"attack_power": c.attack_power,
			"defense": c.defense,
			"speed": c.speed,
			"crit_chance": c.crit_chance,
			"extra_attack_heart_demon": c.extra_attack_heart_demon,
			"was_dead": not c.is_alive(),
			"sacrificed": false,
		}


func _build_expedition_dict_from_state(prev: Dictionary = {}) -> Dictionary:
	var mods: Array = prev.get("mods", []) as Array
	return {
		"sacrifice_done": state.sacrifice_done,
		"victim_id": state.sacrificed_victim_id,
		"victim_name": prev.get("victim_name", state.sacrificed_victim_id),
		"rite": state.sacrificed_rite,
		"dao": state.sacrificed_dao,
		"mods": mods,
		"end_turn_hp_regen": state.end_turn_hp_regen,
		"blood_pill_charges_per_battle": 1 if state.end_turn_hp_regen > 0 else 0,
		"voluntary_offer_used": state.voluntary_offer_used,
		"spirit_stone_mult": state.spirit_stone_mult,
	}


func _record_sacrifice_expedition(victim: Combatant, mods: Array, voluntary: bool = false) -> void:
	var victim_name: String = victim.display_name if victim else state.sacrificed_victim_id
	party_carry[state.sacrificed_victim_id] = {
		"sacrificed": true,
		"voluntary": voluntary,
		"rite": Combatant.RITE_BOUND,
		"dao": state.sacrificed_dao,
		"display_name": victim_name,
		"stage_index": stage_index,
	}
	var prev: Dictionary = party_carry.get("__expedition__", {}) as Dictionary
	party_carry["__expedition__"] = {
		"sacrifice_done": true,
		"victim_id": state.sacrificed_victim_id,
		"victim_name": victim_name,
		"rite": Combatant.RITE_BOUND,
		"dao": state.sacrificed_dao,
		"mods": mods,
		"end_turn_hp_regen": state.end_turn_hp_regen,
		"blood_pill_charges_per_battle": 1 if state.end_turn_hp_regen > 0 else 0,
		## 自願才標記；強逼不寫入自願旗，避免城鎮誤判
		"voluntary_offer_used": voluntary or bool(prev.get("voluntary_offer_used", false)),
		"voluntary_sacrifice": voluntary,
		"spirit_stone_mult": state.spirit_stone_mult,
	}


func _record_voluntary_refuse_expedition() -> void:
	var prev: Dictionary = party_carry.get("__expedition__", {}) as Dictionary
	prev["voluntary_offer_used"] = true
	party_carry["__expedition__"] = prev


func _clear_skill_selection() -> void:
	selected_attacker = null
	highlighted_skill = null
	confirmed_skill = null
	sacrifice_victim = null
	voluntary_offerer = null


func _refresh_all() -> void:
	_refresh_grid()
	_refresh_log()
	_refresh_actor_panel()
	_refresh_inspect_panel()
	_refresh_hud()
	_refresh_skill_panel()


func _refresh_grid() -> void:
	var actor: Combatant = state.current_actor() if state != null and not state.is_ended() else null
	var move_cells: Dictionary = {}
	if ui_mode == UiMode.PICK_MOVE and actor != null:
		for p in state.list_move_cells(actor):
			move_cells[p] = true
	var frontier_x: int = state.ally_max_x if state != null else BattleState.ALLY_MAX_X

	for pos in cell_views.keys():
		var cell = cell_views[pos]
		var c: Combatant = state.get_at(pos.x, pos.y) if state != null else null
		if c != null and c.is_alive():
			cell.bind(c)
		else:
			cell.clear_unit()
			if c != null and not c.is_alive():
				cell.get_node("EmptyLabel").text = "✗"
				cell.get_node("EmptyLabel").visible = true

		var is_sel: bool = selected_attacker != null and c == selected_attacker
		cell.set_selected(is_sel)
		cell.set_current_actor(actor != null and c == actor)
		cell.set_frontier_edge(pos.x == frontier_x)

		var can_target: bool = false
		if ui_mode == UiMode.PICK_TARGET and confirmed_skill != null and selected_attacker != null and c != null:
			can_target = Targeting.can_target(confirmed_skill, selected_attacker, c)
		elif ui_mode == UiMode.PICK_SACRIFICE_VICTIM and c != null and c.is_alive() and c.is_ally() \
				and selected_attacker != null and c != selected_attacker:
			can_target = true
		elif ui_mode == UiMode.PICK_BLOOD_PILL_TARGET and c != null and c.is_alive() and c.is_ally():
			can_target = true
		cell.set_targetable(can_target)
		cell.set_move_dest(move_cells.has(pos))
		if cell.has_method("set_karma_tier"):
			var animate_tint: bool = state != null and state.karma_tier_just_changed \
				and _ui_karma_tier >= 0 and _ui_karma_tier != state.karma_tier
			cell.call(
				"set_karma_tier",
				state.karma_tier if state != null else 0,
				animate_tint and c != null and not c.is_ally()
			)
		if cell.has_method("set_intent_text"):
			var intent_txt := ""
			if state != null and c != null and c.is_alive() and not c.is_ally():
				intent_txt = state.intent_line_for(c)
			cell.call("set_intent_text", intent_txt)
	if state != null:
		_ui_karma_tier = state.karma_tier
		state.karma_tier_just_changed = false
	_layout_iso_battlefield()


func _refresh_log() -> void:
	## 戰鬥記錄不再佔底欄；狀態改由關卡簽、行動格、屬性欄與飄字承擔。
	_refresh_karma_hud()


func _refresh_karma_hud() -> void:
	if karma_label == null:
		return
	if state == null:
		karma_label.text = "共業 — · 清平"
		if karma_fill:
			karma_fill.anchor_right = 0.0
			karma_fill.color = _karma_bar_fill_color(0)
		if karma_possessed_label:
			karma_possessed_label.text = ""
		return
	var preview: int = state.refresh_karma_preview()
	var locked_tier: int = state.karma_tier
	var tier_name: String = BattleState.karma_tier_name(locked_tier)
	karma_label.text = "共業 %d · %s" % [preview, tier_name]
	if karma_fill:
		karma_fill.anchor_right = clampf(float(preview) / 100.0, 0.0, 1.0)
		karma_fill.offset_right = 0
		karma_fill.color = _karma_bar_fill_color(locked_tier)
	if karma_possessed_label:
		var pn: int = state.possessed_ally_count()
		karma_possessed_label.text = ("%d人入魔" % pn) if pn > 0 else ""
	if avg_demon_label:
		avg_demon_label.visible = false


func _cell_for(combatant: Combatant) -> Node:
	if combatant == null:
		return null
	return cell_views.get(Vector2i(combatant.grid_x, combatant.grid_y))


func _show_skill_float(caster: Combatant, target: Combatant, result: Dictionary) -> void:
	if result.is_empty():
		return
	## 蓄力標在施術者（精英）格上，勿掛在鎖定的我方目標上
	var cell: Node = null
	if bool(result.get("windup", false)):
		cell = _cell_for(caster)
	else:
		cell = _cell_for(target)
		if cell == null or not cell.has_method("show_float_text"):
			cell = _cell_for(caster)
	if cell == null or not cell.has_method("show_float_text"):
		return
	var lines: Array = []
	var cname: String = caster.display_name if caster else "?"
	var is_crit: bool = bool(result.get("crit", false))
	if bool(result.get("windup", false)):
		var skn: String = str(result.get("skill_name", "蓄力"))
		var tname: String = target.display_name if target else "？"
		lines.append({"text": "蓄「%s」→%s" % [skn, tname], "color": InkUI.KARMA})
		cell.call("show_float_text", lines, false)
		return
	if bool(result.get("dodged", false)):
		lines.append({"text": "閃", "color": InkUI.FLOAT_DODGE})
		cell.call("show_float_text", lines, false)
		## 閃避仍可能自傷
		var self_miss: int = int(result.get("self_hp_damage", 0))
		if self_miss > 0 and caster != null:
			var ccell: Node = _cell_for(caster)
			if ccell != null and ccell.has_method("show_float_text"):
				ccell.call("show_float_text", [
					{"text": "自傷%d" % self_miss, "color": InkUI.SACRIFICE},
				], false)
		return
	var healed: int = int(result.get("healed", 0))
	var healed_total: int = int(result.get("healed_total", 0))
	if healed > 0 or healed_total > 0:
		lines.append({
			"text": "+%d" % maxi(healed, healed_total),
			"color": InkUI.FLOAT_HEAL,
		})
	var dmg: int = int(result.get("damage_dealt", 0))
	if dmg > 0:
		var dmg_col: Color = InkUI.FLOAT_CRIT if is_crit else InkUI.FLOAT_DMG
		var dmg_txt: String = "%d" % dmg
		if is_crit:
			dmg_txt = "會心%d" % dmg
		lines.append({"text": dmg_txt, "color": dmg_col})
	if target != null and target.uses_heart_demon():
		var crit_demon: int = int(result.get("crit_heart_demon", 0))
		if crit_demon > 0:
			lines.append({"text": "心魔+%d" % crit_demon, "color": InkUI.FLOAT_XINMO})
		var demon_gain: int = int(result.get("heart_demon_gained", 0))
		if demon_gain > 0 and caster != null and caster == target:
			lines.append({"text": "心魔+%d" % demon_gain, "color": InkUI.FLOAT_XINMO})
	var counter: int = int(result.get("countershock_damage", 0))
	if counter > 0:
		lines.append({"text": "反震%d" % counter, "color": InkUI.KARMA})
	if not lines.is_empty():
		cell.call("show_float_text", lines, is_crit)
	var self_hp: int = int(result.get("self_hp_damage", 0))
	if self_hp > 0 and caster != null:
		var self_cell: Node = _cell_for(caster)
		if self_cell != null and self_cell.has_method("show_float_text"):
			self_cell.call("show_float_text", [
				{"text": "自傷%d" % self_hp, "color": InkUI.SACRIFICE},
			], false)


func _play_skill_feedback(caster: Combatant, target: Combatant, result: Dictionary) -> void:
	_show_skill_float(caster, target, result)
	if combat_fx == null or not combat_fx.has_method("play_skill_result"):
		return
	var fx_result: Dictionary = result.duplicate(true)
	if target != null and not target.is_alive():
		fx_result["killed"] = true
	var atk_cell: Control = _cell_for(caster) as Control
	var tgt_cell: Control = _cell_for(target) as Control
	## 收集所有受傷格（列傷／軍勢），避免只播主目標
	var hit_cells: Array = []
	var seen: Dictionary = {}
	var add_cell := func(c: Combatant) -> void:
		if c == null:
			return
		var cell: Control = _cell_for(c) as Control
		if cell == null:
			return
		var key: String = c.id
		if seen.has(key):
			return
		seen[key] = true
		hit_cells.append(cell)
	add_cell.call(target)
	if result.has("hits") and result["hits"] is Array:
		for h in result["hits"] as Array:
			if h is Dictionary and int((h as Dictionary).get("damage_dealt", 0)) > 0:
				add_cell.call(state.get_by_id(str((h as Dictionary).get("defender_id", ""))))
	if result.has("junshi_followup") and result["junshi_followup"] is Dictionary:
		var jf: Dictionary = result["junshi_followup"] as Dictionary
		if int(jf.get("damage_dealt", 0)) > 0:
			add_cell.call(state.get_by_id(str(jf.get("defender_id", result.get("junshi_target_id", "")))))
			_show_skill_float(caster, state.get_by_id(str(jf.get("defender_id", ""))), jf)
	fx_result["hit_cells"] = hit_cells
	_feedback_busy = true
	await combat_fx.play_skill_result(atk_cell, tgt_cell, fx_result)
	_feedback_busy = false


func _show_breathe_float(actor: Combatant, result: Dictionary) -> void:
	var cell: Node = _cell_for(actor)
	if cell == null or not cell.has_method("show_float_text"):
		return
	var relieved: int = int(result.get("relieved", 0))
	var lines: Array = [
		{"text": "心魔−%d" % relieved, "color": InkUI.FLOAT_HEAL},
		{"text": "守勢", "color": InkUI.FLOAT_DODGE},
	]
	cell.call("show_float_text", lines, false)


func _flush_pending_float() -> void:
	if state == null or state.pending_float.is_empty():
		return
	var uid: String = str(state.pending_float.get("unit_id", ""))
	var unit: Combatant = state.get_by_id(uid)
	var cell: Node = _cell_for(unit)
	var dmg: int = int(state.pending_float.get("damage", 0))
	var kind: String = str(state.pending_float.get("kind", "poison"))
	state.pending_float = {}
	if cell == null or not cell.has_method("show_float_text") or dmg <= 0:
		return
	var label: String = "毒%d" % dmg if kind == "poison" else "傷%d" % dmg
	cell.call("show_float_text", [
		{"text": label, "color": InkUI.FLOAT_HEAL if kind == "poison" else InkUI.FLOAT_DMG},
	], false)


func _colorize_log_line(line: String) -> String:
	## 對白中的敵我角色名上色（先長名後短名，避免部分替換）
	var escaped: String = line.replace("[", "[lb]")
	if state == null:
		return escaped
	var names: Array[Dictionary] = []
	for c in state.combatants:
		if c == null or c.display_name == "":
			continue
		names.append({
			"name": c.display_name,
			"color": LOG_COLOR_ALLY if c.is_ally() else LOG_COLOR_ENEMY,
		})
	names.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["name"]).length() > str(b["name"]).length()
	)
	var out: String = escaped
	for entry in names:
		var nm: String = str(entry["name"])
		var col: String = str(entry["color"])
		out = out.replace(nm, "[color=%s]%s[/color]" % [col, nm])
	return out


func _refresh_actor_panel() -> void:
	actor_info.clear()
	if state == null:
		actor_info.append_text("[color=%s]無行動者[/color]" % InkUI.LOG_MUTED)
		return
	var actor: Combatant = state.current_actor() if not state.is_ended() else null
	if actor == null or not actor.is_alive():
		actor_info.append_text("[color=%s]等待下一位…[/color]" % InkUI.LOG_MUTED)
		return
	var name_col: String = "#2F6A72" if actor.is_ally() else InkUI.LOG_ENEMY
	var name_size: int = 20 if actor.display_name == "青煙" else 16
	var dao: String = (" · %s" % actor.dao_path) if actor.dao_path != "" else ""
	actor_info.append_text("[font_size=%d][color=%s]%s[/color][/font_size][color=%s]%s[/color]\n" % [
		name_size, name_col, actor.display_name, InkUI.LOG_SECONDARY, dao,
	])
	actor_info.append_text("HP %d/%d" % [actor.hp, actor.max_hp])
	if actor.uses_heart_demon():
		actor_info.append_text("  心魔 %d/%d" % [actor.heart_demon, actor.max_heart_demon])
	actor_info.append_text("\n攻%d  防%d  速%d\n閃%d%%  會%d%%（×%.1f）" % [
		actor.attack_power, actor.defense, actor.speed,
		int(round(actor.dodge_chance * 100.0)),
		int(round(actor.crit_chance * 100.0)),
		actor.crit_multiplier,
	])


func _refresh_inspect_panel() -> void:
	for child in inspect_skills.get_children():
		child.queue_free()
	if inspected_enemy == null or not inspected_enemy.is_alive():
		inspected_enemy = null
		inspect_title.text = "點選敵方查看"
		inspect_stats.clear()
		inspect_stats.append_text("[color=%s]右欄留白——點戰場上的敵人顯示詳情。[/color]" % InkUI.LOG_MUTED)
		return
	var e: Combatant = inspected_enemy
	inspect_title.text = e.display_name
	inspect_stats.clear()
	inspect_stats.append_text("HP %d/%d\n攻%d  防%d  速%d\n閃%d%%  會%d%%（×%.1f）\n站位 欄%d 排%d" % [
		e.hp, e.max_hp, e.attack_power, e.defense, e.speed,
		int(round(e.dodge_chance * 100.0)),
		int(round(e.crit_chance * 100.0)),
		e.crit_multiplier,
		e.grid_x + 1, e.grid_y + 1,
	])
	for skill in e.skills:
		if skill == null:
			continue
		var row := Button.new()
		row.text = skill.skill_name
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size = Vector2(0, 22)
		row.tooltip_text = skill.get_full_description(e)
		row.mouse_default_cursor_shape = Control.CURSOR_HELP
		row.pressed.connect(_on_inspect_skill_pressed.bind(e, skill))
		_style_neutral_button(row)
		InkUI.apply_button_font(row, 11)
		inspect_skills.add_child(row)


func _on_inspect_skill_pressed(enemy: Combatant, skill: SkillData) -> void:
	if enemy == null or skill == null:
		return
	inspect_stats.clear()
	inspect_stats.append_text("HP %d/%d\n攻%d  防%d  速%d\n閃%d%%  會%d%%（×%.1f）\n站位 欄%d 排%d\n\n" % [
		enemy.hp, enemy.max_hp, enemy.attack_power, enemy.defense, enemy.speed,
		int(round(enemy.dodge_chance * 100.0)),
		int(round(enemy.crit_chance * 100.0)),
		enemy.crit_multiplier,
		enemy.grid_x + 1, enemy.grid_y + 1,
	])
	inspect_stats.append_text(skill.get_full_description(enemy))


func _short_turn_name(full: String) -> String:
	var t: String = full.strip_edges()
	if t.length() <= 2:
		return t
	return t.substr(0, 2)


func _refresh_turn_order_chips(ended: bool) -> void:
	if turn_order_row == null:
		return
	for child in turn_order_row.get_children():
		turn_order_row.remove_child(child)
		child.queue_free()
	if ended or state == null:
		return
	var actor: Combatant = state.current_actor()
	var remaining_ids: Dictionary = {}
	for unit in state.turn_order.remaining_including_current():
		if unit != null:
			remaining_ids[unit.id] = true
	for unit in state.turn_order.round_order:
		if unit == null or not unit.is_alive():
			continue
		var chip := PanelContainer.new()
		chip.custom_minimum_size = Vector2(30, 24)
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.tooltip_text = unit.display_name
		var is_now: bool = actor != null and unit == actor
		var waiting: bool = remaining_ids.has(unit.id)
		var bg := StyleBoxFlat.new()
		if is_now:
			bg.bg_color = InkUI.INK
			bg.border_color = InkUI.INK
		elif waiting:
			bg.bg_color = InkUI.PANEL.darkened(0.08)
			bg.border_color = InkUI.STROKE
		else:
			bg.bg_color = InkUI.EMPTY_CELL
			bg.border_color = InkUI.EMPTY_BORDER
		bg.set_border_width_all(1)
		bg.set_corner_radius_all(2)
		bg.content_margin_left = 4
		bg.content_margin_right = 4
		chip.add_theme_stylebox_override("panel", bg)
		var lab := Label.new()
		lab.text = _short_turn_name(unit.display_name)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var fg: Color = Color("F5F0EA") if is_now else (InkUI.INK if waiting else InkUI.MUTED)
		InkUI.apply_label_font(lab, 11, false, fg)
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(lab)
		turn_order_row.add_child(chip)


func _refresh_hud() -> void:
	var enc_title: String = state.encounter_title if state != null else ""
	if enc_title.strip_edges() == "":
		enc_title = "第一關．廢徑遭遇"
	stage_label.text = enc_title
	stage_label.tooltip_text = "關卡 %d/%d · 第 %d 回合" % [
		stage_index + 1, campaign.size(), state.round_index if state != null else 1,
	]

	if campaign_status == CampaignStatus.CLEARED:
		hint_label.text = "三關皆破。可重置再戰。"
		_refresh_turn_order_chips(true)
		_set_action_buttons(false, false, false)
		return

	if state.is_ended():
		ui_mode = UiMode.IDLE
		match state.winner:
			"ally":
				if stage_index >= campaign.size() - 1:
					hint_label.text = "頭目已斬。戰役結束。"
				else:
					hint_label.text = "即將進入下一關…"
			"enemy":
				hint_label.text = "秘境失手。可重置戰役。"
				campaign_status = CampaignStatus.FAILED
			_:
				hint_label.text = "戰鬥結束。"
		_refresh_turn_order_chips(true)
		_set_action_buttons(false, false, false)
		return

	_refresh_turn_order_chips(false)

	var actor: Combatant = state.current_actor()
	if actor == null:
		hint_label.text = "回合銜接中"
		_set_action_buttons(false, false, false)
		return

	match ui_mode:
		UiMode.PICK_SKILL:
			hint_label.text = ""
			_set_action_buttons(true, true, true)
		UiMode.PICK_TARGET:
			hint_label.text = ""
			_set_action_buttons(false, false, false)
		UiMode.PICK_MOVE:
			hint_label.text = "點亮格移動一格（前後改欄心魔+%d）" % Combatant.MOVE_COLUMN_HEART_DEMON
			_set_action_buttons(true, true, false)
		UiMode.PICK_SACRIFICE_VICTIM:
			hint_label.text = "點隊友獻祭（不可自身；懸停看成功率）"
			_set_action_buttons(false, false, true)
		UiMode.VOLUNTARY_OFFER:
			hint_label.text = "有人願以身相抵——接受或拒絕"
			_set_action_buttons(false, false, false)
		UiMode.PICK_BLOOD_PILL_TARGET:
			hint_label.text = "血餘丹——點我方治療目標"
			_set_action_buttons(false, false, false)
		UiMode.RESOLVING:
			hint_label.text = "結算中"
			_set_action_buttons(false, false, false)
		_:
			if actor.is_ally():
				hint_label.text = ""
				_set_action_buttons(true, true, true)
			else:
				hint_label.text = ""
				_set_action_buttons(false, false, false)


func _set_action_buttons(can_move: bool, can_breathe: bool, can_sacrifice: bool) -> void:
	move_button.disabled = not can_move
	skip_button.disabled = not can_breathe
	var sac_ok: bool = (
		can_sacrifice
		and state != null
		and not state.sacrifice_done
		and state.can_start_sacrifice(state.current_actor())
	)
	sacrifice_button.disabled = not sac_ok
	_refresh_item_bag(can_breathe)


func _refresh_skill_panel() -> void:
	while skill_buttons.get_child_count() > 0:
		var old_skill: Node = skill_buttons.get_child(0)
		skill_buttons.remove_child(old_skill)
		## 不可在 pressed 回呼裡立刻 free 該鈕，否則 GUI 鎖死、後面按鈕全點不到
		old_skill.queue_free()

	skill_panel.visible = true

	var actor: Combatant = null
	if state != null and not state.is_ended():
		actor = state.current_actor()

	if ui_mode == UiMode.VOLUNTARY_OFFER and voluntary_offerer != null:
		_set_skill_desc_plain("自願殉隊 · %s" % voluntary_offerer.display_name)
		var accept_btn := Button.new()
		accept_btn.text = "接受殉隊"
		accept_btn.custom_minimum_size = Vector2(110, 32)
		accept_btn.pressed.connect(_on_voluntary_accept)
		_style_action_button(accept_btn, InkUI.SACRIFICE.lightened(0.3))
		skill_buttons.add_child(accept_btn)
		var refuse_btn := Button.new()
		refuse_btn.text = "拒絕（留人）"
		refuse_btn.custom_minimum_size = Vector2(110, 32)
		refuse_btn.pressed.connect(_on_voluntary_refuse)
		_style_neutral_button(refuse_btn)
		InkUI.apply_button_font(refuse_btn, 13)
		skill_buttons.add_child(refuse_btn)
		var pkg_lines: PackedStringArray = state.describe_bound_package_lines(
			voluntary_offerer, true
		)
		_set_skill_desc_plain("%s 願以身相抵（本趟僅此一次）。\n【代價】本趟各關不再上場；回城移出名冊，不可歸隊（無流言）。\n【接受】%s；生還者心魔各−%d。\n【拒絕】全員心魔−%d；提議者心魔+%d；本場攻＋%d防＋%d；此人留下；本趟不再問詢。" % [
			voluntary_offerer.display_name,
			"；".join(pkg_lines),
			Combatant.VOLUNTARY_ACCEPT_TEAM_DEMON,
			Combatant.VOLUNTARY_REFUSE_TEAM_DEMON,
			Combatant.VOLUNTARY_REFUSE_OFFERER_DEMON,
			Combatant.VOLUNTARY_REFUSE_ATK,
			Combatant.VOLUNTARY_REFUSE_DEF,
		])
		use_skill_button.disabled = true
		cancel_skill_button.disabled = true
		return

	var interactive: bool = (
		actor != null
		and actor.is_ally()
		and state.phase() == BattlePhase.Phase.PLAYER_TURN
		and ui_mode in [
			UiMode.IDLE, UiMode.PICK_SKILL, UiMode.PICK_TARGET, UiMode.PICK_MOVE,
			UiMode.PICK_SACRIFICE_VICTIM, UiMode.PICK_BLOOD_PILL_TARGET,
		]
	)

	if interactive:
		var show_for: Combatant = selected_attacker if selected_attacker != null else actor
		for skill in show_for.skills:
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(56, 56)
			btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			btn.clip_text = true
			btn.tooltip_text = skill.skill_name
			btn.pressed.connect(_on_skill_highlight.bind(show_for, skill))
			_style_skill_icon_button(btn, skill)
			if highlighted_skill != null and highlighted_skill.skill_id == skill.skill_id:
				btn.modulate = Color(1.08, 1.05, 0.96)
			if confirmed_skill != null and confirmed_skill.skill_id == skill.skill_id:
				btn.modulate = Color(1.12, 1.08, 0.94)
			if ui_mode != UiMode.PICK_SKILL and ui_mode != UiMode.IDLE and ui_mode != UiMode.PICK_TARGET:
				btn.disabled = true
			skill_buttons.add_child(btn)
		## 預留第四技能空框；現階段不顯示內容
		while skill_buttons.get_child_count() < 4:
			var reserved := Panel.new()
			reserved.custom_minimum_size = Vector2(56, 56)
			reserved.mouse_filter = Control.MOUSE_FILTER_IGNORE
			reserved.tooltip_text = "未習得"
			var empty_style := StyleBoxFlat.new()
			empty_style.bg_color = InkUI.EMPTY_CELL
			empty_style.border_color = InkUI.EMPTY_BORDER
			empty_style.set_border_width_all(1)
			empty_style.set_corner_radius_all(0)
			reserved.add_theme_stylebox_override("panel", empty_style)
			skill_buttons.add_child(reserved)

		if ui_mode == UiMode.PICK_MOVE:
			_set_skill_desc_plain(
				"移動中：點相鄰亮格。前後改欄心魔+%d。" % Combatant.MOVE_COLUMN_HEART_DEMON
			)
		elif ui_mode == UiMode.PICK_SACRIFICE_VICTIM:
			_set_skill_desc_plain(_sacrifice_victim_desc(actor))
		elif ui_mode == UiMode.PICK_BLOOD_PILL_TARGET:
			_set_skill_desc_plain("殘藥代償：血餘丹治療我方 %d。本場剩餘 %d。" % [
				Combatant.ALCHEMY_BLOOD_PILL_HEAL, state.blood_pill_charges,
			])
		elif confirmed_skill != null:
			var tip_tgt: Combatant = hovered_unit
			if tip_tgt == null or not tip_tgt.is_alive() \
					or not Targeting.can_target(confirmed_skill, show_for, tip_tgt):
				tip_tgt = null
			_set_skill_desc_bbcode(confirmed_skill.get_full_description_bbcode(show_for, tip_tgt))
		elif highlighted_skill != null:
			_set_skill_desc_bbcode(highlighted_skill.get_full_description_bbcode(show_for, null))
		else:
			_set_skill_desc_plain("")

		use_skill_button.visible = false
		use_skill_button.disabled = true
		cancel_skill_button.disabled = false
	else:
		_set_skill_desc_plain("")
		use_skill_button.visible = false
		use_skill_button.disabled = true
		cancel_skill_button.disabled = true


func _drive_phase() -> void:
	if state == null:
		return
	if state.is_ended():
		_refresh_all()
		_on_battle_finished()
		return

	match state.phase():
		BattlePhase.Phase.PLAYER_TURN:
			await _run_player_turn_entry()
		BattlePhase.Phase.ENEMY_TURN:
			ui_mode = UiMode.RESOLVING
			_refresh_all()
			_run_enemy_turn()
		_:
			_refresh_all()


func _run_player_turn_entry() -> void:
	var token: int = _flow_token
	_flush_pending_float()
	var actor: Combatant = state.current_actor()
	selected_attacker = actor
	highlighted_skill = null
	confirmed_skill = null
	# 入魔：回合開始抽取澄明／無效果／五態
	if actor != null and actor.uses_heart_demon():
		actor.try_enter_possession()
	if actor != null and actor.possessed:
		ui_mode = UiMode.RESOLVING
		_refresh_all()
		await get_tree().create_timer(0.35).timeout
		if token != _flow_token or state == null or state.is_ended():
			_refresh_all()
			return
		var roll: Dictionary = state.roll_possession_turn(actor)
		PlaytestTelemetry.emit_event("possession_roll", {
			"actor_id": actor.id,
			"affliction": str(roll.get("affliction", "")),
			"forced_end": bool(roll.get("forced_end", false)),
		})
		if bool(roll.get("forced_end", false)):
			var atk: Variant = roll.get("attack", {})
			if atk is Dictionary and not (atk as Dictionary).is_empty():
				var tid: String = str((atk as Dictionary).get("defender_id", ""))
				var hit_ally: bool = false
				for c in state.combatants:
					if c.id == tid:
						hit_ally = c.is_ally()
						break
				PlaytestTelemetry.emit_event("collapse", {
					"actor_id": actor.id,
					"target_id": tid,
					"hit_ally": hit_ally,
					"affliction": str(roll.get("affliction", "")),
				})
			if state.is_ended():
				_refresh_all()
				_on_battle_finished()
				return
			state.finish_actor_turn()
			_refresh_all()
			await get_tree().create_timer(0.2).timeout
			if token != _flow_token:
				return
			_drive_phase()
			return
		# 澄明／無效果／狂煞／偽仙／同墮：仍可由玩家行動
		_refresh_all()
	if actor != null and state.can_trigger_voluntary_offer(actor):
		voluntary_offerer = actor
		ui_mode = UiMode.VOLUNTARY_OFFER
		state.append_log("%s 低聲道：願以身換你們一條生路——" % actor.display_name)
		_refresh_all()
		return
	ui_mode = UiMode.PICK_SKILL
	_refresh_all()


func _run_enemy_turn() -> void:
	var token: int = _flow_token
	_flush_pending_float()
	await get_tree().create_timer(0.4).timeout
	if token != _flow_token or state == null or state.is_ended():
		_refresh_all()
		return
	if state.phase() != BattlePhase.Phase.ENEMY_TURN:
		return
	var enemy: Combatant = state.current_actor()
	## 精英／頭目出手前再播一次意向（與格上預告一致）
	if enemy != null and BattleState._is_telegraph_enemy(enemy):
		var intent_line: String = state.intent_line_for(enemy)
		if intent_line != "":
			var ecell: Node = _cell_for(enemy)
			if ecell != null and ecell.has_method("show_float_text"):
				ecell.call("show_float_text", [
					{"text": intent_line, "color": InkUI.KARMA},
				], false)
			hint_label.text = "%s：%s" % [enemy.display_name, intent_line]
			await get_tree().create_timer(0.35).timeout
			if token != _flow_token or state == null or state.is_ended():
				_refresh_all()
				return
	var enemy_r: Dictionary = state.enemy_ai_act()
	if enemy != null and not enemy_r.is_empty():
		var tid: String = str(enemy_r.get("defender_id", ""))
		var tgt: Combatant = state.get_by_id(tid) if tid != "" else null
		if tgt == null and enemy_r.has("hits"):
			var hits: Array = enemy_r.get("hits", []) as Array
			if not hits.is_empty() and hits[0] is Dictionary:
				tgt = state.get_by_id(str((hits[0] as Dictionary).get("defender_id", "")))
		await _play_skill_feedback(enemy, tgt if tgt else enemy, enemy_r)
		if token != _flow_token:
			return
	if state.is_ended():
		_refresh_all()
		_on_battle_finished()
		return
	state.finish_actor_turn()
	_refresh_all()
	await get_tree().create_timer(0.2).timeout
	if token != _flow_token:
		return
	_drive_phase()


func _on_battle_finished() -> void:
	if state == null or not state.is_ended():
		return
	if _advancing_stage:
		return
	_emit_stage_end()
	_advancing_stage = true
	var enc: EncounterData = campaign[stage_index] if stage_index < campaign.size() else null
	var earned: int = SpiritStones.compute_earned(enc, state) if enc != null else 0
	var bank: bool = SpiritStones.should_bank(state.winner)
	var banked: int = earned if bank else 0
	if bank:
		spirit_stones_run += banked
	var is_final: bool = stage_index >= campaign.size() - 1
	var mode: String = "stage_fail"
	if state.winner == "ally":
		mode = "final_merge" if is_final else "stage_win"
	_pending_settlement = {
		"mode": mode,
		"earned": earned,
		"banked": banked,
		"bank": bank,
		"is_final": is_final,
		"winner": state.winner,
	}
	if settlement != null and settlement.has_method("show_settlement"):
		settlement.call("show_settlement", {
			"mode": mode,
			"bbcode": _build_settlement_bbcode(mode, earned, banked, bank),
		})
	else:
		_on_settlement_confirmed()


func _build_settlement_bbcode(mode: String, earned: int, banked: int, bank: bool) -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("[color=%s]%s[/color]\n" % [InkUI.LOG_SECONDARY, state.encounter_title if state else ""])
	for c in state.combatants:
		if c == null or not c.is_ally():
			continue
		if c.id == state.sacrificed_victim_id:
			lines.append("· %s — [color=%s]本趟已獻／缺席[/color]\n" % [c.display_name, InkUI.LOG_ENEMY])
			continue
		var parts: PackedStringArray = PackedStringArray()
		if not c.is_alive():
			parts.append("[color=%s]此役倒下[/color]" % InkUI.LOG_ENEMY)
		else:
			parts.append("HP %d/%d" % [c.hp, c.max_hp])
		parts.append("心魔 %d" % c.heart_demon)
		var xinmo_bits: PackedStringArray = PackedStringArray()
		if c.possessed:
			xinmo_bits.append("入魔中")
		if c.ever_possessed_this_trip:
			xinmo_bits.append("曾入魔")
		if c.clarity_cleared_this_trip:
			xinmo_bits.append("澄明解除")
		if not xinmo_bits.is_empty():
			parts.append("[color=%s]%s[/color]" % [InkUI.LOG_XINMO, "／".join(xinmo_bits)])
		lines.append("· %s — %s\n" % [c.display_name, " · ".join(parts)])
	lines.append("\n")
	if bank:
		lines.append("本場靈石 [color=%s]+%d[/color]（累計 %d）\n" % [InkUI.LOG_ALLY, banked, spirit_stones_run])
	else:
		lines.append("本應可得靈石 %d，[color=%s]盡數散佚[/color]。\n" % [earned, InkUI.LOG_ENEMY])
		lines.append("旁白：棄子敗走，秘境不記得誰來過——只記得誰沒走出去。\n")
		if _return_to_town:
			lines.append("[color=%s]此趟出征者將不歸鎮上（失踪／敗亡）。[/color]\n" % InkUI.LOG_ENEMY)
	if mode == "final_merge" or mode == "expedition_clear":
		lines.append("\n[color=%s]—— 秘境彙總 ——[/color]\n" % InkUI.LOG_SECONDARY)
		lines.append("累計靈石 %d\n" % spirit_stones_run)
		var heavy: PackedStringArray = PackedStringArray()
		var still_poss: PackedStringArray = PackedStringArray()
		for c in state.combatants:
			if c == null or not c.is_ally():
				continue
			if c.id == state.sacrificed_victim_id:
				continue
			if not c.is_alive():
				heavy.append(c.display_name)
			if c.possessed:
				still_poss.append(c.display_name)
		if heavy.is_empty():
			lines.append("重傷：無（趟末能站起者皆歸；關間曾倒≠重傷）\n")
		else:
			lines.append("重傷（趟末無法站起→藥廬）：%s\n" % "、".join(heavy))
		if still_poss.is_empty():
			lines.append("入魔歸來：無（當下已壓下或不入魔）\n")
		else:
			lines.append("入魔歸來（仍入魔→鎮魔窟）：%s\n" % "、".join(still_poss))
	return "".join(lines)


func _on_settlement_confirmed() -> void:
	var mode: String = str(_pending_settlement.get("mode", ""))
	var is_final: bool = bool(_pending_settlement.get("is_final", false))
	_pending_settlement.clear()
	if mode == "stage_fail" or state == null or state.winner != "ally":
		campaign_status = CampaignStatus.FAILED
		_telemetry_end_run_if_needed("wipe")
		_advancing_stage = false
		_snapshot_party()
		if _return_to_town_if_needed("fail"):
			return
		_refresh_hud()
		return
	_snapshot_party()
	var exp: Dictionary = party_carry.get("__expedition__", {}) as Dictionary
	exp["spirit_stones"] = spirit_stones_run
	party_carry["__expedition__"] = exp
	if is_final or mode == "final_merge":
		campaign_status = CampaignStatus.CLEARED
		state.append_log("—— 秘境三關已破，偽丹使隕落 ——")
		_telemetry_end_run_if_needed("clear")
		_advancing_stage = false
		if _return_to_town_if_needed("clear"):
			return
		_refresh_all()
		return
	stage_index += 1
	_advancing_stage = false
	_load_current_stage()


func _return_to_town_if_needed(outcome: String) -> bool:
	if not _return_to_town:
		return false
	var gs: Node = get_node_or_null("/root/GameSession")
	if gs == null:
		return false
	if gs.has_method("write_inbound"):
		gs.write_inbound(party_carry, outcome, spirit_stones_run)
	get_tree().change_scene_to_file("res://scenes/town.tscn")
	return true


func _on_cell_clicked(pos: Vector2i, _combatant: Combatant) -> void:
	if state.is_ended() or ui_mode != UiMode.PICK_MOVE:
		return
	if state.phase() != BattlePhase.Phase.PLAYER_TURN:
		return
	var actor: Combatant = state.current_actor()
	if actor == null or not actor.is_ally():
		return
	if pos.x < 0:
		return
	if not state.can_move_to(actor, pos.x, pos.y):
		state.append_log("無法移至 (%d,%d)（需相鄰空格，且不越本方半場）。" % [pos.x, pos.y])
		_refresh_log()
		return
	_resolve_player_move(actor, pos.x, pos.y)


func _on_unit_clicked(combatant: Combatant) -> void:
	if state.is_ended() or ui_mode == UiMode.RESOLVING:
		return
	if state.phase() != BattlePhase.Phase.PLAYER_TURN:
		return

	var actor: Combatant = state.current_actor()
	if actor == null:
		return

	if ui_mode == UiMode.PICK_MOVE:
		return

	if ui_mode == UiMode.PICK_SACRIFICE_VICTIM:
		_on_sacrifice_victim_picked(actor, combatant)
		return

	if ui_mode == UiMode.VOLUNTARY_OFFER:
		return

	if ui_mode == UiMode.PICK_BLOOD_PILL_TARGET:
		if not combatant.is_ally() or not combatant.is_alive():
			hint_label.text = "血餘丹需點選我方"
			return
		_resolve_blood_pill(actor, combatant)
		return

	# 點敵：更新右下詳情（非結算模式皆可）
	if not combatant.is_ally() and combatant.is_alive():
		inspected_enemy = combatant
		_refresh_inspect_panel()

	if ui_mode == UiMode.PICK_TARGET and confirmed_skill != null and selected_attacker != null:
		if not Targeting.can_target(confirmed_skill, selected_attacker, combatant):
			hint_label.text = "無法選此目標：%s" % Targeting.deny_reason(
				confirmed_skill, selected_attacker, combatant
			)
			_refresh_inspect_panel()
			return
		_resolve_player_action(combatant)
		return

	if combatant.is_ally():
		if combatant != actor:
			hint_label.text = "尚未輪到該單位（速度序）"
			return
		selected_attacker = combatant
		highlighted_skill = null
		confirmed_skill = null
		ui_mode = UiMode.PICK_SKILL
		hint_label.text = ""
		_refresh_all()
		return


func _sacrifice_victim_desc(actor: Combatant) -> String:
	var base: String = "點隊友獻祭（不可自身）。懸停看成功率與職業雙段效果。"
	if hovered_sacrifice_unit == null or actor == null:
		return base
	if not hovered_sacrifice_unit.is_alive() or not hovered_sacrifice_unit.is_ally():
		return base
	var preview: Dictionary = state.sacrifice_success_preview(actor, hovered_sacrifice_unit)
	return "%s\n→ 【%s】%s" % [
		base, hovered_sacrifice_unit.display_name, str(preview.get("label", "")),
	]


func _on_unit_hovered(combatant: Combatant) -> void:
	hovered_unit = combatant
	if ui_mode == UiMode.PICK_TARGET and confirmed_skill != null:
		_refresh_skill_panel()
	if ui_mode != UiMode.PICK_SACRIFICE_VICTIM:
		return
	if combatant == null or not combatant.is_alive() or not combatant.is_ally():
		return
	hovered_sacrifice_unit = combatant
	var actor: Combatant = state.current_actor() if state != null else null
	var preview: Dictionary = state.sacrifice_success_preview(actor, combatant) if state != null else {}
	hint_label.text = "獻祭·%s：%s" % [
		combatant.display_name, str(preview.get("label", "")),
	]
	_refresh_skill_panel()


func _on_unit_unhovered(combatant: Combatant) -> void:
	if hovered_unit == combatant:
		hovered_unit = null
		if ui_mode == UiMode.PICK_TARGET and confirmed_skill != null:
			_refresh_skill_panel()
	if hovered_sacrifice_unit != combatant:
		return
	hovered_sacrifice_unit = null
	if ui_mode == UiMode.PICK_SACRIFICE_VICTIM:
		hint_label.text = "點隊友獻祭（不可自身；懸停看成功率）"
		_refresh_skill_panel()


func _on_skill_highlight(unit: Combatant, skill: SkillData) -> void:
	if state.is_ended() or ui_mode == UiMode.RESOLVING:
		return
	var actor: Combatant = state.current_actor()
	if actor == null or unit != actor:
		return
	selected_attacker = unit
	highlighted_skill = skill
	sacrifice_victim = null
	confirmed_skill = skill
	var valids: Array[Combatant] = Targeting.valid_targets(state, actor, confirmed_skill)
	if valids.is_empty():
		confirmed_skill = null
		ui_mode = UiMode.PICK_SKILL
		hint_label.text = "「%s」沒有合法目標" % skill.skill_name
		_refresh_skill_panel()
		return
	ui_mode = UiMode.PICK_TARGET
	hint_label.text = ""
	_refresh_all()


func _on_use_skill_pressed() -> void:
	# 保留相容：改為與點技能相同，直接進入選目標
	if highlighted_skill == null:
		return
	var actor: Combatant = state.current_actor()
	if actor == null:
		return
	_on_skill_highlight(actor, highlighted_skill)


func _set_skill_desc_plain(plain: String) -> void:
	if skill_desc == null:
		return
	skill_desc.clear()
	skill_desc.append_text(plain)


func _set_skill_desc_bbcode(bbcode: String) -> void:
	if skill_desc == null:
		return
	skill_desc.clear()
	skill_desc.append_text(bbcode)


func _on_skill_desc_meta_hover(meta_v: Variant) -> void:
	if skill_desc == null:
		return
	skill_desc.tooltip_text = SkillData.fx_tip(str(meta_v))


func _on_skill_desc_meta_hover_end(_meta_v: Variant) -> void:
	if skill_desc == null:
		return
	skill_desc.tooltip_text = ""


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			if _try_cancel_selection_by_right_click():
				get_viewport().set_input_as_handled()


func _try_cancel_selection_by_right_click() -> bool:
	if state == null or state.is_ended() or ui_mode == UiMode.RESOLVING:
		return false
	if ui_mode in [
		UiMode.PICK_TARGET, UiMode.PICK_MOVE,
		UiMode.PICK_SACRIFICE_VICTIM, UiMode.PICK_BLOOD_PILL_TARGET,
	]:
		_on_cancel_skill_pressed()
		return true
	if highlighted_skill != null or confirmed_skill != null:
		_on_cancel_skill_pressed()
		return true
	return false


func _on_cancel_skill_pressed() -> void:
	if state.is_ended() or ui_mode == UiMode.RESOLVING:
		return
	if ui_mode == UiMode.PICK_TARGET:
		confirmed_skill = null
		highlighted_skill = null
		ui_mode = UiMode.PICK_SKILL
	elif ui_mode == UiMode.PICK_MOVE:
		ui_mode = UiMode.PICK_SKILL
	elif ui_mode in [UiMode.PICK_SACRIFICE_VICTIM, UiMode.PICK_BLOOD_PILL_TARGET]:
		sacrifice_victim = null
		hovered_sacrifice_unit = null
		ui_mode = UiMode.PICK_SKILL
	else:
		highlighted_skill = null
		confirmed_skill = null
		ui_mode = UiMode.PICK_SKILL
	_refresh_all()


func _resolve_player_action(target: Combatant) -> void:
	if selected_attacker == null or confirmed_skill == null:
		return
	var token: int = _flow_token
	ui_mode = UiMode.RESOLVING
	_refresh_hud()
	PlaytestTelemetry.emit_event("action_skill", {
		"actor_id": selected_attacker.id,
		"dao": selected_attacker.dao_path,
		"skill_id": String(confirmed_skill.skill_id),
		"skill_name": confirmed_skill.skill_name,
		"target_id": target.id,
		"target_side": "ally" if target.is_ally() else "enemy",
	})
	var caster: Combatant = selected_attacker
	var skill_r: Dictionary = state.perform_skill(caster, target, confirmed_skill)
	await _play_skill_feedback(caster, target, skill_r)
	if token != _flow_token:
		return
	_clear_skill_selection()
	if state.is_ended():
		_refresh_all()
		_on_battle_finished()
		return
	state.finish_actor_turn()
	_refresh_all()
	_drive_phase()


func _resolve_player_move(actor: Combatant, to_x: int, to_y: int) -> void:
	ui_mode = UiMode.RESOLVING
	_refresh_hud()
	var from_x: int = actor.grid_x
	var from_y: int = actor.grid_y
	var move_r: Dictionary = state.perform_move(actor, to_x, to_y)
	if bool(move_r.get("ok", false)):
		PlaytestTelemetry.emit_event("action_move", {
			"actor_id": actor.id,
			"from_x": from_x,
			"from_y": from_y,
			"to_x": to_x,
			"to_y": to_y,
			"column_changed": to_x != from_x,
			"heart_demon_gained": int(move_r.get("heart_demon_gained", 0)),
		})
	_clear_skill_selection()
	if state.is_ended():
		_refresh_all()
		_on_battle_finished()
		return
	state.finish_actor_turn()
	_refresh_all()
	_drive_phase()


func _on_move_pressed() -> void:
	if state.is_ended() or ui_mode == UiMode.RESOLVING:
		return
	if state.phase() != BattlePhase.Phase.PLAYER_TURN:
		return
	var actor: Combatant = state.current_actor()
	if actor == null or not actor.is_ally():
		return
	if ui_mode == UiMode.PICK_MOVE:
		ui_mode = UiMode.PICK_SKILL
		_refresh_all()
		return
	var cells: Array[Vector2i] = state.list_move_cells(actor)
	if cells.is_empty():
		state.append_log("%s 四周無路可移。" % actor.display_name)
		_refresh_log()
		return
	highlighted_skill = null
	confirmed_skill = null
	selected_attacker = actor
	ui_mode = UiMode.PICK_MOVE
	state.append_log("%s 準備移動——點相鄰亮格（前後改欄心魔+%d）。" % [
		actor.display_name, Combatant.MOVE_COLUMN_HEART_DEMON,
	])
	_refresh_all()


func _on_skip_pressed() -> void:
	if state.is_ended() or ui_mode == UiMode.RESOLVING:
		return
	if state.phase() != BattlePhase.Phase.PLAYER_TURN:
		return
	var actor: Combatant = state.current_actor()
	if actor == null or not actor.is_ally():
		return
	var token: int = _flow_token
	ui_mode = UiMode.RESOLVING
	var breathe_r: Dictionary = state.perform_breathe(actor)
	_show_breathe_float(actor, breathe_r)
	PlaytestTelemetry.emit_event("action_breathe", {
		"actor_id": actor.id,
		"relieved": int(breathe_r.get("relieved", 0)),
		"heart_demon": int(breathe_r.get("heart_demon", actor.heart_demon)),
	})
	if combat_fx != null and combat_fx.has_method("play_breathe"):
		await combat_fx.play_breathe(_cell_for(actor) as Control)
	if token != _flow_token:
		return
	_clear_skill_selection()
	state.finish_actor_turn()
	_refresh_all()
	_drive_phase()


func _on_sacrifice_pressed() -> void:
	if state.is_ended() or ui_mode == UiMode.RESOLVING or ui_mode == UiMode.VOLUNTARY_OFFER:
		return
	if state.phase() != BattlePhase.Phase.PLAYER_TURN:
		return
	var actor: Combatant = state.current_actor()
	if actor == null or not actor.is_ally():
		return
	if not state.can_start_sacrifice(actor):
		state.append_log("無法獻祭（本趟已用過，或無其他隊友可牲）。")
		_refresh_log()
		return
	if ui_mode == UiMode.PICK_SACRIFICE_VICTIM:
		ui_mode = UiMode.PICK_SKILL
		hovered_sacrifice_unit = null
		_refresh_all()
		return
	highlighted_skill = null
	confirmed_skill = null
	sacrifice_victim = null
	hovered_sacrifice_unit = null
	selected_attacker = actor
	ui_mode = UiMode.PICK_SACRIFICE_VICTIM
	state.append_log("%s 起念獻祭——點隊友（不可自身）。" % actor.display_name)
	_refresh_all()


func _on_sacrifice_victim_picked(actor: Combatant, victim: Combatant) -> void:
	if victim == null or not victim.is_alive() or not victim.is_ally():
		return
	if victim == actor:
		hint_label.text = "不可獻祭自身"
		state.append_log("不可獻祭自身——自願殉隊由危局觸發。")
		_refresh_log()
		return

	var roll: Dictionary = state.roll_force_sacrifice(actor, victim)
	state.append_log(str(roll.get("log", "")))
	PlaytestTelemetry.emit_event("sacrifice_attempt", {
		"self": false,
		"actor_id": actor.id,
		"victim_id": victim.id,
		"victim_dao": victim.dao_path,
		"chance": float(roll.get("chance", 0.0)),
		"success": bool(roll.get("ok", false)),
	})
	if not bool(roll.get("ok", false)):
		ui_mode = UiMode.RESOLVING
		state.perform_force_sacrifice_fail(actor, victim)
		_clear_skill_selection()
		if state.is_ended():
			_refresh_all()
			_on_battle_finished()
			return
		state.finish_actor_turn()
		_refresh_all()
		_drive_phase()
		return

	sacrifice_victim = victim
	_resolve_sacrifice(null)


func _resolve_sacrifice(enemy_target: Combatant) -> void:
	var actor: Combatant = state.current_actor()
	if actor == null or sacrifice_victim == null:
		return
	ui_mode = UiMode.RESOLVING
	_refresh_hud()
	var result: Dictionary = state.perform_sacrifice_success(
		actor, sacrifice_victim, enemy_target, false
	)
	if bool(result.get("ok", false)):
		PlaytestTelemetry.emit_event("sacrifice_success", {
			"rite": Combatant.RITE_BOUND,
			"victim_id": sacrifice_victim.id,
			"victim_dao": sacrifice_victim.dao_path,
			"forced": true,
			"voluntary": false,
			"actor_id": actor.id,
		})
		_record_sacrifice_expedition(sacrifice_victim, result.get("mods", []) as Array, false)
	_clear_skill_selection()
	if state.is_ended():
		_refresh_all()
		_on_battle_finished()
		return
	state.finish_actor_turn()
	_refresh_all()
	_drive_phase()


func _on_voluntary_accept() -> void:
	if ui_mode != UiMode.VOLUNTARY_OFFER or voluntary_offerer == null or state == null:
		return
	var victim: Combatant = voluntary_offerer
	ui_mode = UiMode.RESOLVING
	_refresh_hud()
	PlaytestTelemetry.emit_event("sacrifice_attempt", {
		"self": true,
		"voluntary": true,
		"actor_id": victim.id,
		"victim_id": victim.id,
		"victim_dao": victim.dao_path,
		"chance": 1.0,
		"success": true,
	})
	var result: Dictionary = state.perform_sacrifice_success(victim, victim, null, true)
	if bool(result.get("ok", false)):
		PlaytestTelemetry.emit_event("sacrifice_success", {
			"rite": Combatant.RITE_BOUND,
			"victim_id": victim.id,
			"victim_dao": victim.dao_path,
			"forced": false,
			"voluntary": true,
			"actor_id": victim.id,
		})
		_record_sacrifice_expedition(victim, result.get("mods", []) as Array, true)
	_clear_skill_selection()
	if state.is_ended():
		_refresh_all()
		_on_battle_finished()
		return
	state.finish_actor_turn()
	_refresh_all()
	_drive_phase()


func _on_voluntary_refuse() -> void:
	if ui_mode != UiMode.VOLUNTARY_OFFER or voluntary_offerer == null or state == null:
		return
	var offerer: Combatant = voluntary_offerer
	state.perform_voluntary_refuse(offerer)
	_record_voluntary_refuse_expedition()
	PlaytestTelemetry.emit_event("voluntary_refuse", {
		"actor_id": offerer.id,
		"dao": offerer.dao_path,
	})
	voluntary_offerer = null
	selected_attacker = offerer
	ui_mode = UiMode.PICK_SKILL
	_refresh_all()


func _refresh_item_bag(can_use_items: bool) -> void:
	if item_grid == null:
		return
	if item_grid.get_child_count() != ITEM_BAG_SLOTS:
		_build_item_bag_slots()
	var charges: int = state.blood_pill_charges if state != null else 0
	var items: Array[Dictionary] = []
	if charges > 0:
		items.append({
			"id": ITEM_ID_BLOOD_PILL,
			"label": "血餘丹×%d" % charges if charges > 1 else "血餘丹",
			"tip": "殘藥代償：治療我方 %d。點選後再點目標。" % Combatant.ALCHEMY_BLOOD_PILL_HEAL,
		})
	for i in range(ITEM_BAG_SLOTS):
		var slot: Button = item_grid.get_child(i) as Button
		if slot == null:
			continue
		var conns: Array = slot.pressed.get_connections()
		for c in conns:
			slot.pressed.disconnect(c.callable)
		slot.modulate = Color.WHITE
		if i < items.size():
			var it: Dictionary = items[i]
			var item_id: StringName = it["id"] as StringName
			slot.text = str(it["label"])
			slot.tooltip_text = str(it["tip"])
			var allow: bool = can_use_items
			if ui_mode == UiMode.PICK_BLOOD_PILL_TARGET and item_id == ITEM_ID_BLOOD_PILL:
				allow = true
				slot.modulate = Color(1.25, 1.2, 0.9)
			slot.disabled = not allow
			_style_item_slot(slot, true)
			slot.pressed.connect(_on_item_slot_pressed.bind(item_id))
		else:
			slot.text = ""
			slot.tooltip_text = "空欄"
			slot.disabled = true
			_style_item_slot(slot, false)


func _on_item_slot_pressed(item_id: StringName) -> void:
	if item_id == ITEM_ID_BLOOD_PILL:
		_on_blood_pill_item_pressed()


func _on_blood_pill_item_pressed() -> void:
	if state.is_ended() or ui_mode == UiMode.RESOLVING:
		return
	if state.phase() != BattlePhase.Phase.PLAYER_TURN:
		return
	var actor: Combatant = state.current_actor()
	if actor == null or not actor.is_ally():
		return
	if state.blood_pill_charges <= 0:
		return
	if ui_mode == UiMode.PICK_BLOOD_PILL_TARGET:
		ui_mode = UiMode.PICK_SKILL
		_refresh_all()
		return
	highlighted_skill = null
	confirmed_skill = null
	selected_attacker = actor
	ui_mode = UiMode.PICK_BLOOD_PILL_TARGET
	hint_label.text = "血餘丹——點我方治療目標"
	_refresh_all()


func _resolve_blood_pill(actor: Combatant, target: Combatant) -> void:
	var token: int = _flow_token
	ui_mode = UiMode.RESOLVING
	_refresh_hud()
	var pill_r: Dictionary = state.use_blood_pill(actor, target)
	if bool(pill_r.get("ok", false)):
		PlaytestTelemetry.emit_event("blood_pill", {
			"actor_id": actor.id,
			"target_id": target.id,
			"healed": int(pill_r.get("healed", 0)),
		})
		pill_r["support"] = true
		pill_r["heal_fx"] = true
		await _play_skill_feedback(actor, target, pill_r)
		if token != _flow_token:
			return
	_clear_skill_selection()
	state.finish_actor_turn()
	_refresh_all()
	_drive_phase()


func _on_reset_pressed() -> void:
	_start_campaign()
