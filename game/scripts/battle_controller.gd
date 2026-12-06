extends Control
## UI：三關戰役、射程目標、入魔抽取、敵 AI。

enum UiMode {
	IDLE, PICK_SKILL, PICK_TARGET, PICK_MOVE, RESOLVING,
	PICK_SACRIFICE_VICTIM, PICK_SACRIFICE_RITE, PICK_SACRIFICE_ENEMY, PICK_BLOOD_PILL_TARGET,
}
enum CampaignStatus { PLAYING, CLEARED, FAILED }

var state: BattleState
var ui_mode: UiMode = UiMode.IDLE
var selected_attacker: Combatant = null
var highlighted_skill: SkillData = null
var confirmed_skill: SkillData = null
var sacrifice_victim: Combatant = null
var sacrifice_is_self: bool = true
var sacrifice_rite: String = ""
## 右下檢視的敵方（點選後顯示）
var inspected_enemy: Combatant = null
## 獻祭選角時滑鼠懸停的單位
var hovered_sacrifice_unit: Combatant = null
var cell_views: Dictionary = {}
var _flow_token: int = 0

const LOG_COLOR_ALLY := "#8eb8a0"
const LOG_COLOR_ENEMY := "#d09090"

var campaign: Array[EncounterData] = []
var stage_index: int = 0
var campaign_status: CampaignStatus = CampaignStatus.PLAYING
var _advancing_stage: bool = false
## id -> snap；另含 "__expedition__" 探險殘響
var party_carry: Dictionary = {}

@onready var battle_grid: GridContainer = $Margin/VBox/Battlefield
@onready var log_label: RichTextLabel = $Margin/VBox/Bottom/LogPanel/Log
@onready var actor_info: RichTextLabel = $Margin/VBox/Bottom/ActorPanel/ActorInfo
@onready var inspect_title: Label = $Margin/VBox/Bottom/InspectPanel/InspectMargin/InspectVBox/InspectTitle
@onready var inspect_stats: RichTextLabel = $Margin/VBox/Bottom/InspectPanel/InspectMargin/InspectVBox/InspectStats
@onready var inspect_skills: VBoxContainer = $Margin/VBox/Bottom/InspectPanel/InspectMargin/InspectVBox/InspectSkills
@onready var status_label: Label = $Margin/VBox/Header/StatusLabel
@onready var avg_demon_label: Label = $Margin/VBox/Header/AvgDemonLabel
@onready var hint_label: Label = $Margin/VBox/Header/HintLabel
@onready var turn_order_label: Label = $Margin/VBox/Header/TurnOrderLabel
@onready var stage_label: Label = $Margin/VBox/Header/TitleRow/StageLabel
@onready var reset_button: Button = $Margin/VBox/Header/TitleRow/ResetButton
@onready var move_button: Button = $Margin/VBox/SkillPanel/SkillMargin/SkillHBox/OtherActions/MoveButton
@onready var skip_button: Button = $Margin/VBox/SkillPanel/SkillMargin/SkillHBox/OtherActions/SkipButton
@onready var sacrifice_button: Button = $Margin/VBox/SkillPanel/SkillMargin/SkillHBox/OtherActions/SacrificeButton
@onready var skill_panel: PanelContainer = $Margin/VBox/SkillPanel
@onready var skill_unit_label: Label = $Margin/VBox/SkillPanel/SkillMargin/SkillHBox/SkillLeft/SkillUnitLabel
@onready var skill_buttons: HBoxContainer = $Margin/VBox/SkillPanel/SkillMargin/SkillHBox/SkillLeft/SkillButtons
@onready var skill_desc: Label = $Margin/VBox/SkillPanel/SkillMargin/SkillHBox/SkillDesc
@onready var item_grid: GridContainer = $Margin/VBox/SkillPanel/SkillMargin/SkillHBox/ItemBag/ItemGrid
@onready var use_skill_button: Button = $Margin/VBox/SkillPanel/SkillMargin/SkillHBox/SkillLeft/SkillActions/UseSkillButton
@onready var cancel_skill_button: Button = $Margin/VBox/SkillPanel/SkillMargin/SkillHBox/SkillLeft/SkillActions/CancelSkillButton

const ITEM_BAG_SLOTS: int = 10
const ITEM_ID_BLOOD_PILL := &"blood_pill"


func _ready() -> void:
	move_button.pressed.connect(_on_move_pressed)
	skip_button.pressed.connect(_on_skip_pressed)
	sacrifice_button.pressed.connect(_on_sacrifice_pressed)
	reset_button.pressed.connect(_on_reset_pressed)
	use_skill_button.pressed.connect(_on_use_skill_pressed)
	cancel_skill_button.pressed.connect(_on_cancel_skill_pressed)
	use_skill_button.visible = false
	_style_skill_panel()
	_build_item_bag_slots()
	_build_grid_cells()
	_start_campaign()


func _style_skill_panel() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.1, 0.09, 0.95)
	style.set_border_width_all(1)
	style.border_color = Color(0.4, 0.32, 0.26)
	style.set_corner_radius_all(4)
	skill_panel.add_theme_stylebox_override("panel", style)
	_style_action_button(move_button, Color(0.22, 0.32, 0.28, 1))
	_style_action_button(skip_button, Color(0.28, 0.22, 0.32, 1))
	_style_action_button(sacrifice_button, Color(0.38, 0.16, 0.14, 1))


func _build_item_bag_slots() -> void:
	while item_grid.get_child_count() > 0:
		var old: Node = item_grid.get_child(0)
		item_grid.remove_child(old)
		old.free()
	for i in range(ITEM_BAG_SLOTS):
		var slot := Button.new()
		slot.custom_minimum_size = Vector2(40, 32)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.focus_mode = Control.FOCUS_NONE
		slot.clip_text = true
		slot.add_theme_font_size_override("font_size", 10)
		_style_item_slot(slot, false)
		item_grid.add_child(slot)


func _style_item_slot(btn: Button, filled: bool) -> void:
	var normal := StyleBoxFlat.new()
	if filled:
		normal.bg_color = Color(0.22, 0.28, 0.18, 1)
		normal.border_color = Color(0.55, 0.62, 0.4)
	else:
		normal.bg_color = Color(0.14, 0.12, 0.11, 1)
		normal.border_color = Color(0.32, 0.28, 0.24)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	normal.content_margin_left = 2
	normal.content_margin_right = 2
	normal.content_margin_top = 2
	normal.content_margin_bottom = 2
	btn.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = normal.bg_color.lightened(0.1)
	btn.add_theme_stylebox_override("hover", hover)
	var disabled_sb := normal.duplicate()
	disabled_sb.bg_color = Color(0.12, 0.11, 0.1, 1)
	disabled_sb.border_color = Color(0.25, 0.22, 0.2)
	btn.add_theme_stylebox_override("disabled", disabled_sb)


func _style_action_button(btn: Button, bg: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.set_border_width_all(1)
	normal.border_color = Color(0.55, 0.48, 0.38)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = bg.lightened(0.12)
	btn.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate()
	pressed.bg_color = bg.darkened(0.1)
	btn.add_theme_stylebox_override("pressed", pressed)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.14, 0.12, 0.11, 1)
	disabled.border_color = Color(0.3, 0.26, 0.22)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_font_size_override("font_size", 14)


func _build_grid_cells() -> void:
	for child in battle_grid.get_children():
		child.queue_free()
	cell_views.clear()
	battle_grid.columns = BattleState.GRID_W

	var unit_script: Script = load("res://scripts/unit_view.gd") as Script
	# GridContainer 按行填充：先 x 再換 y
	for y in range(BattleState.GRID_H):
		for x in range(BattleState.GRID_W):
			var cell := _make_unit_cell(unit_script)
			cell.custom_minimum_size = Vector2(110, 72)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
			cell.set_meta("grid_pos", Vector2i(x, y))
			cell.tooltip_text = "格 (%d,%d)" % [x + 1, y + 1]
			battle_grid.add_child(cell)
			cell_views[Vector2i(x, y)] = cell
			cell.unit_clicked.connect(_on_unit_clicked)
			cell.cell_clicked.connect(_on_cell_clicked)
			cell.unit_hovered.connect(_on_unit_hovered)
			cell.unit_unhovered.connect(_on_unit_unhovered)


func _make_unit_cell(unit_script: Script) -> Panel:
	var cell := Panel.new()
	cell.set_script(unit_script)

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
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(vbox)

	var icon_l := Label.new()
	icon_l.name = "IconLabel"
	icon_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_l.custom_minimum_size = Vector2(0, 26)
	icon_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	icon_l.add_theme_font_size_override("font_size", 14)
	icon_l.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	icon_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	icon_l.clip_text = true
	icon_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(icon_l)

	var status_row := HBoxContainer.new()
	status_row.name = "StatusRow"
	status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	status_row.custom_minimum_size = Vector2(0, 14)
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(status_row)

	var hp_host := Control.new()
	hp_host.name = "HpBarHost"
	hp_host.custom_minimum_size = Vector2(0, 14)
	hp_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hp_host)

	var hp_bg := ColorRect.new()
	hp_bg.name = "HpBg"
	hp_bg.color = Color(0.12, 0.16, 0.12, 1)
	hp_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_host.add_child(hp_bg)

	var hp_fill := ColorRect.new()
	hp_fill.name = "HpFill"
	hp_fill.color = Color(0.28, 0.62, 0.32, 1)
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
	hp_value.add_theme_font_size_override("font_size", 10)
	hp_value.add_theme_color_override("font_color", Color(0.95, 0.95, 0.9, 1))
	hp_value.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hp_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_host.add_child(hp_value)

	var demon_host := Control.new()
	demon_host.name = "DemonBarHost"
	demon_host.custom_minimum_size = Vector2(0, 8)
	demon_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	demon_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(demon_host)

	var demon_bg := ColorRect.new()
	demon_bg.name = "DemonBg"
	demon_bg.color = Color(0.14, 0.1, 0.16, 1)
	demon_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	demon_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demon_host.add_child(demon_bg)

	var demon_fill := ColorRect.new()
	demon_fill.name = "DemonFill"
	demon_fill.color = Color(0.48, 0.28, 0.62, 1)
	demon_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	demon_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demon_host.add_child(demon_fill)

	return cell


func _start_campaign() -> void:
	_telemetry_end_run_if_needed("reset")
	campaign = EncounterData.campaign()
	stage_index = 0
	party_carry.clear()
	campaign_status = CampaignStatus.PLAYING
	_advancing_stage = false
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
	state = BattleState.make_battle_from_encounter(enc, p_seed, _excluded_ally_ids())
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
	# 体／剑數值已寫進 party_carry 的 max_hp／防／攻等，勿重複套用。
	# 药修道基每場重掛回流與血餘丹充能。
	if _expedition_has_mod_id("alchemy_dregs") or int(exp.get("end_turn_hp_regen", 0)) > 0:
		state.end_turn_hp_regen = int(exp.get(
			"end_turn_hp_regen", Combatant.ALCHEMY_END_TURN_REGEN
		))
		state.blood_pill_charges = int(exp.get("blood_pill_charges_per_battle", 1))
	if state.sacrifice_done:
		var name_hint: String = str(exp.get("victim_name", state.sacrificed_victim_id))
		var rite_hint: String = "血祭" if state.sacrificed_rite == Combatant.RITE_BLOOD else "道基"
		state.append_log("本趟已獻祭·%s（%s）。缺席者不再歸隊。" % [name_hint, rite_hint])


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
			party_carry[c.id] = {
				"sacrificed": true,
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
			"was_dead": not c.is_alive(),
			"sacrificed": false,
		}


func _build_expedition_dict_from_state(prev: Dictionary = {}) -> Dictionary:
	var mods: Array = prev.get("mods", []) as Array
	if state.sacrificed_rite == Combatant.RITE_DAO and mods.is_empty():
		# 若剛在本場獻祭，mods 應已由成功結算寫入 prev；否則保留
		pass
	return {
		"sacrifice_done": state.sacrifice_done,
		"victim_id": state.sacrificed_victim_id,
		"victim_name": prev.get("victim_name", state.sacrificed_victim_id),
		"rite": state.sacrificed_rite,
		"dao": state.sacrificed_dao,
		"mods": mods,
		"end_turn_hp_regen": state.end_turn_hp_regen,
		"blood_pill_charges_per_battle": 1 if state.end_turn_hp_regen > 0 else 0,
	}


func _record_sacrifice_expedition(victim: Combatant, rite: String, mods: Array) -> void:
	var victim_name: String = victim.display_name if victim else state.sacrificed_victim_id
	party_carry[state.sacrificed_victim_id] = {
		"sacrificed": true,
		"rite": rite,
		"dao": state.sacrificed_dao,
		"display_name": victim_name,
		"stage_index": stage_index,
	}
	party_carry["__expedition__"] = {
		"sacrifice_done": true,
		"victim_id": state.sacrificed_victim_id,
		"victim_name": victim_name,
		"rite": rite,
		"dao": state.sacrificed_dao,
		"mods": mods,
		"end_turn_hp_regen": state.end_turn_hp_regen,
		"blood_pill_charges_per_battle": 1 if state.end_turn_hp_regen > 0 else 0,
	}


func _clear_skill_selection() -> void:
	selected_attacker = null
	highlighted_skill = null
	confirmed_skill = null
	sacrifice_victim = null
	sacrifice_is_self = true
	sacrifice_rite = ""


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
		elif ui_mode == UiMode.PICK_SACRIFICE_VICTIM and c != null and c.is_alive() and c.is_ally():
			can_target = true
		elif ui_mode == UiMode.PICK_SACRIFICE_ENEMY and c != null and c.is_alive() and not c.is_ally():
			can_target = true
		elif ui_mode == UiMode.PICK_BLOOD_PILL_TARGET and c != null and c.is_alive() and c.is_ally():
			can_target = true
		cell.set_targetable(can_target)
		cell.set_move_dest(move_cells.has(pos))


func _refresh_log() -> void:
	log_label.clear()
	if state == null:
		return
	var start: int = maxi(0, state.log_lines.size() - 16)
	for i in range(start, state.log_lines.size()):
		log_label.append_text(_colorize_log_line(state.log_lines[i]) + "\n")
	_refresh_avg_demon()


func _refresh_avg_demon() -> void:
	if avg_demon_label == null:
		return
	if state == null:
		avg_demon_label.text = "隊重心魔 平均 —"
		return
	var living: Array[Combatant] = state.living(Combatant.CombatSide.ALLY)
	if living.is_empty():
		avg_demon_label.text = "隊重心魔 平均 —"
		return
	var sum: int = 0
	var possessed_n: int = 0
	for c in living:
		sum += c.heart_demon
		if c.possessed:
			possessed_n += 1
	var avg: int = int(round(float(sum) / float(living.size())))
	if possessed_n > 0:
		avg_demon_label.text = "隊重心魔 平均 %d（%d人入魔）" % [avg, possessed_n]
	else:
		avg_demon_label.text = "隊重心魔 平均 %d" % avg


func _cell_for(combatant: Combatant) -> Node:
	if combatant == null:
		return null
	return cell_views.get(Vector2i(combatant.grid_x, combatant.grid_y))


func _show_skill_float(caster: Combatant, target: Combatant, result: Dictionary) -> void:
	if result.is_empty():
		return
	var cell: Node = _cell_for(target)
	if cell == null or not cell.has_method("show_float_text"):
		cell = _cell_for(caster)
	if cell == null or not cell.has_method("show_float_text"):
		return
	var lines: Array = []
	var cname: String = caster.display_name if caster else "?"
	var tname: String = target.display_name if target else "?"
	if bool(result.get("windup", false)):
		lines.append({"text": "%s 蓄力" % cname, "color": Color(0.9, 0.7, 0.35)})
		cell.call("show_float_text", lines, false)
		return
	lines.append({"text": "%s→%s" % [cname, tname], "color": Color(0.85, 0.8, 0.7)})
	if bool(result.get("dodged", false)):
		lines.append({"text": "閃", "color": Color(0.7, 0.85, 1.0)})
		cell.call("show_float_text", lines, false)
		return
	var healed: int = int(result.get("healed", 0))
	var healed_total: int = int(result.get("healed_total", 0))
	if healed > 0 or healed_total > 0:
		lines.append({
			"text": "+%d" % maxi(healed, healed_total),
			"color": Color(0.45, 0.85, 0.55),
		})
	var dmg: int = int(result.get("damage_dealt", 0))
	var is_crit: bool = bool(result.get("crit", false))
	if dmg > 0:
		var dmg_col: Color = Color(1.0, 0.55, 0.25) if is_crit else Color(0.95, 0.92, 0.88)
		var dmg_txt: String = "%d" % dmg
		if is_crit:
			dmg_txt = "會心 %d" % dmg
		lines.append({"text": dmg_txt, "color": dmg_col})
	# 敵方無心魔槽：打敵不顯示心魔飄字；僅當目標自身有心魔（我方）才顯示
	if target != null and target.uses_heart_demon():
		var crit_demon: int = int(result.get("crit_heart_demon", 0))
		if crit_demon > 0:
			lines.append({"text": "心魔+%d" % crit_demon, "color": Color(0.85, 0.35, 0.75)})
		var demon_gain: int = int(result.get("heart_demon_gained", 0))
		# 友方互打／治療相關才在此格顯示；攻擊敵方的自增心魔不飄在敵格
		if demon_gain > 0 and caster != null and caster == target:
			lines.append({"text": "心魔+%d" % demon_gain, "color": Color(0.75, 0.4, 0.85)})
	var counter: int = int(result.get("countershock_damage", 0))
	if counter > 0:
		lines.append({"text": "反震%d" % counter, "color": Color(0.85, 0.7, 0.3)})
	if lines.size() > 1:
		cell.call("show_float_text", lines, is_crit)


func _show_breathe_float(actor: Combatant, result: Dictionary) -> void:
	var cell: Node = _cell_for(actor)
	if cell == null or not cell.has_method("show_float_text"):
		return
	var relieved: int = int(result.get("relieved", 0))
	var lines: Array = [
		{"text": "心魔−%d" % relieved, "color": Color(0.45, 0.85, 0.6)},
		{"text": "守勢", "color": Color(0.5, 0.7, 0.9)},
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
		{"text": label, "color": Color(0.45, 0.75, 0.35) if kind == "poison" else Color(0.9, 0.55, 0.4)},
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
		actor_info.append_text("[color=#888]無行動者[/color]")
		return
	var actor: Combatant = state.current_actor() if not state.is_ended() else null
	if actor == null or not actor.is_alive():
		actor_info.append_text("[color=#888]等待下一位…[/color]")
		return
	var side_col: String = "#c9b896" if actor.is_ally() else "#c98888"
	var dao: String = (" · %s" % actor.dao_path) if actor.dao_path != "" else ""
	actor_info.append_text("[color=%s]行動中[/color]\n" % side_col)
	actor_info.append_text("[color=#e8dcc0]%s%s[/color]\n" % [actor.display_name, dao])
	actor_info.append_text("HP %d/%d" % [actor.hp, actor.max_hp])
	if actor.uses_heart_demon():
		actor_info.append_text("  心魔 %d/%d" % [actor.heart_demon, actor.max_heart_demon])
	actor_info.append_text("\n攻%d  防%d  速%d\n閃%d%%  會%d%%（×%.1f）\n" % [
		actor.attack_power, actor.defense, actor.speed,
		int(round(actor.dodge_chance * 100.0)),
		int(round(actor.crit_chance * 100.0)),
		actor.crit_multiplier,
	])
	actor_info.append_text("站位 欄%d 排%d\n" % [actor.grid_x + 1, actor.grid_y + 1])
	if actor.is_ally() and not actor.skills.is_empty():
		var names: PackedStringArray = PackedStringArray()
		for s in actor.skills:
			if s != null:
				names.append(s.skill_name)
		actor_info.append_text("技能：%s" % "／".join(names))


func _refresh_inspect_panel() -> void:
	for child in inspect_skills.get_children():
		child.queue_free()
	if inspected_enemy == null or not inspected_enemy.is_alive():
		inspected_enemy = null
		inspect_title.text = "點選敵方查看"
		inspect_stats.clear()
		inspect_stats.append_text("[color=#666]右欄留白——點戰場上的敵人顯示詳情。[/color]")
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


func _refresh_hud() -> void:
	stage_label.text = "關卡 %d/%d · %s" % [
		stage_index + 1, campaign.size(), state.encounter_title if state else "",
	]

	if campaign_status == CampaignStatus.CLEARED:
		status_label.text = "秘境清空 · 偽丹使已滅"
		hint_label.text = "三關皆破。可重置戰役再戰。"
		turn_order_label.text = "速度序：（戰役結束）"
		_set_action_buttons(false, false, false)
		return

	if state.is_ended():
		ui_mode = UiMode.IDLE
		match state.winner:
			"ally":
				status_label.text = "本關勝利 · 第 %d 回合" % state.round_index
				if stage_index >= campaign.size() - 1:
					hint_label.text = "頭目已斬。戰役結束。"
				else:
					hint_label.text = "即將進入下一關…"
			"enemy":
				status_label.text = "本關敗北 · 第 %d 回合" % state.round_index
				hint_label.text = "秘境失手。可重置戰役。"
				campaign_status = CampaignStatus.FAILED
			_:
				status_label.text = "結束 · 第 %d 回合" % state.round_index
				hint_label.text = "戰鬥結束。"
		turn_order_label.text = "速度序：（結束）"
		_set_action_buttons(false, false, false)
		return

	var remaining: String = state.turn_order.remaining_label()
	turn_order_label.text = "速度序：%s" % state.turn_order.order_label(false)
	turn_order_label.tooltip_text = ("剩餘：%s" % remaining) if remaining != "" else turn_order_label.text

	var actor: Combatant = state.current_actor()
	if actor == null:
		status_label.text = "第 %d 回合 · %s" % [state.round_index, BattlePhase.label(state.phase())]
		hint_label.text = "回合銜接中"
		_set_action_buttons(false, false, false)
		return

	var side: String = "我方" if actor.is_ally() else "敵方"
	var demon_warn: String = ""
	if actor.is_ally() and actor.possessed:
		demon_warn = " · 入魔"
		if actor.turn_affliction != "" and actor.turn_affliction != Combatant.AFFLICTION_NONE:
			demon_warn += "·%s" % actor.turn_affliction
	elif actor.is_ally() and actor.heart_demon >= int(Combatant.POSSESSION_THRESHOLD * 0.85):
		demon_warn = " · 將入魔"
	status_label.text = "第 %d 回合 · %s（%s 速%d）%s" % [
		state.round_index, actor.display_name, side, actor.speed, demon_warn,
	]

	match ui_mode:
		UiMode.PICK_SKILL:
			hint_label.text = "選技能，或右側移動／調息／獻祭"
			_set_action_buttons(true, true, true)
		UiMode.PICK_TARGET:
			var target_hint: String = "敵方" if confirmed_skill != null and confirmed_skill.is_enemy_target() else "我方"
			hint_label.text = "「%s」——直接點合法%s" % [
				confirmed_skill.skill_name if confirmed_skill else "技能", target_hint,
			]
			_set_action_buttons(false, false, false)
		UiMode.PICK_MOVE:
			hint_label.text = "點亮格移動一格（前後改欄心魔+%d）" % Combatant.MOVE_COLUMN_HEART_DEMON
			_set_action_buttons(true, true, false)
		UiMode.PICK_SACRIFICE_VICTIM:
			hint_label.text = "點自身＝自願必成；點隊友＝強逼（懸停看成功率）"
			_set_action_buttons(false, false, true)
		UiMode.PICK_SACRIFICE_RITE:
			hint_label.text = "選擇儀軌：血祭（爆發）或道基（探險團輔）"
			_set_action_buttons(false, false, false)
		UiMode.PICK_SACRIFICE_ENEMY:
			hint_label.text = "血祭——點敵方目標（無視射程）"
			_set_action_buttons(false, false, false)
		UiMode.PICK_BLOOD_PILL_TARGET:
			hint_label.text = "血餘丹——點我方治療目標"
			_set_action_buttons(false, false, false)
		UiMode.RESOLVING:
			hint_label.text = "結算中"
			_set_action_buttons(false, false, false)
		_:
			if actor.is_ally():
				hint_label.text = "選技能，或右側移動／調息／獻祭"
				_set_action_buttons(true, true, true)
			else:
				hint_label.text = "敵方行動中"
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
	for child in skill_buttons.get_children():
		child.queue_free()

	skill_panel.visible = true

	var actor: Combatant = null
	if state != null and not state.is_ended():
		actor = state.current_actor()

	if ui_mode == UiMode.PICK_SACRIFICE_RITE and sacrifice_victim != null:
		skill_unit_label.text = "獻祭儀軌 · %s" % sacrifice_victim.display_name
		var blood_btn := Button.new()
		blood_btn.text = "血祭"
		blood_btn.custom_minimum_size = Vector2(100, 32)
		blood_btn.pressed.connect(_on_rite_chosen.bind(Combatant.RITE_BLOOD))
		skill_buttons.add_child(blood_btn)
		var dao_btn := Button.new()
		dao_btn.text = "道基"
		dao_btn.custom_minimum_size = Vector2(100, 32)
		dao_btn.pressed.connect(_on_rite_chosen.bind(Combatant.RITE_DAO))
		skill_buttons.add_child(dao_btn)
		skill_desc.text = "%s\n%s" % [
			state.describe_rite(sacrifice_victim, Combatant.RITE_BLOOD),
			state.describe_rite(sacrifice_victim, Combatant.RITE_DAO),
		]
		use_skill_button.disabled = true
		cancel_skill_button.disabled = false
		return

	var interactive: bool = (
		actor != null
		and actor.is_ally()
		and state.phase() == BattlePhase.Phase.PLAYER_TURN
		and ui_mode in [
			UiMode.IDLE, UiMode.PICK_SKILL, UiMode.PICK_TARGET, UiMode.PICK_MOVE,
			UiMode.PICK_SACRIFICE_VICTIM, UiMode.PICK_SACRIFICE_ENEMY, UiMode.PICK_BLOOD_PILL_TARGET,
		]
	)

	if interactive:
		var show_for: Combatant = selected_attacker if selected_attacker != null else actor
		skill_unit_label.text = "%s 的技能" % show_for.display_name
		for skill in show_for.skills:
			var btn := Button.new()
			btn.text = skill.skill_name
			btn.custom_minimum_size = Vector2(100, 32)
			btn.clip_text = true
			btn.pressed.connect(_on_skill_highlight.bind(show_for, skill))
			if highlighted_skill != null and highlighted_skill.skill_id == skill.skill_id:
				btn.modulate = Color(1.2, 1.1, 0.85)
			if confirmed_skill != null and confirmed_skill.skill_id == skill.skill_id:
				btn.modulate = Color(1.35, 1.2, 0.75)
			if ui_mode != UiMode.PICK_SKILL and ui_mode != UiMode.IDLE and ui_mode != UiMode.PICK_TARGET:
				btn.disabled = true
			skill_buttons.add_child(btn)

		if ui_mode == UiMode.PICK_MOVE:
			skill_desc.text = "移動中：點相鄰亮格。前後改欄心魔+%d。" % Combatant.MOVE_COLUMN_HEART_DEMON
		elif ui_mode == UiMode.PICK_SACRIFICE_VICTIM:
			skill_desc.text = _sacrifice_victim_desc(actor)
		elif ui_mode == UiMode.PICK_SACRIFICE_ENEMY:
			skill_desc.text = state.describe_rite(sacrifice_victim, Combatant.RITE_BLOOD)
		elif ui_mode == UiMode.PICK_BLOOD_PILL_TARGET:
			skill_desc.text = "殘藥代償：血餘丹治療我方 %d。本場剩餘 %d。" % [
				Combatant.ALCHEMY_BLOOD_PILL_HEAL, state.blood_pill_charges,
			]
		elif confirmed_skill != null:
			skill_desc.text = confirmed_skill.get_full_description(show_for)
		elif highlighted_skill != null:
			skill_desc.text = highlighted_skill.get_full_description(show_for)
		else:
			skill_desc.text = "點技能後，右側顯示說明；再點目標施放。"

		use_skill_button.visible = false
		use_skill_button.disabled = true
		cancel_skill_button.disabled = false
	else:
		skill_unit_label.text = "技能"
		skill_desc.text = "等待行動…"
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
	var enemy_r: Dictionary = state.enemy_ai_act()
	if enemy != null and not enemy_r.is_empty():
		var tid: String = str(enemy_r.get("defender_id", ""))
		var tgt: Combatant = state.get_by_id(tid) if tid != "" else null
		if tgt == null and enemy_r.has("hits"):
			var hits: Array = enemy_r.get("hits", []) as Array
			if not hits.is_empty() and hits[0] is Dictionary:
				tgt = state.get_by_id(str((hits[0] as Dictionary).get("defender_id", "")))
		_show_skill_float(enemy, tgt if tgt else enemy, enemy_r)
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
	if state.winner != "ally":
		campaign_status = CampaignStatus.FAILED
		_telemetry_end_run_if_needed("wipe")
		_refresh_hud()
		return
	_snapshot_party()
	if stage_index >= campaign.size() - 1:
		campaign_status = CampaignStatus.CLEARED
		state.append_log("—— 秘境三關已破，偽丹使隕落 ——")
		_telemetry_end_run_if_needed("clear")
		_refresh_all()
		return
	_advancing_stage = true
	var token: int = _flow_token
	await get_tree().create_timer(1.0).timeout
	if token != _flow_token:
		_advancing_stage = false
		return
	stage_index += 1
	_advancing_stage = false
	_load_current_stage()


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

	if ui_mode == UiMode.PICK_SACRIFICE_ENEMY:
		if combatant.is_ally() or not combatant.is_alive():
			hint_label.text = "血祭需點選敵方"
			return
		_resolve_sacrifice(combatant)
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
		hint_label.text = "輪到【%s】——選技能或右側行動" % combatant.display_name
		_refresh_all()
		return


func _sacrifice_victim_desc(actor: Combatant) -> String:
	var base: String = "點自身＝英勇自願（必成；隊友心魔%s～+%s）；點隊友＝強逼。懸停可看成功率。" % [
		str(Combatant.SACRIFICE_SELF_WITNESS_DEMON_MIN),
		str(Combatant.SACRIFICE_SELF_WITNESS_DEMON_MAX),
	]
	if hovered_sacrifice_unit == null or actor == null:
		return base
	if not hovered_sacrifice_unit.is_alive() or not hovered_sacrifice_unit.is_ally():
		return base
	var preview: Dictionary = state.sacrifice_success_preview(actor, hovered_sacrifice_unit)
	return "%s\n→ 【%s】%s" % [
		base, hovered_sacrifice_unit.display_name, str(preview.get("label", "")),
	]


func _on_unit_hovered(combatant: Combatant) -> void:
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
	if hovered_sacrifice_unit != combatant:
		return
	hovered_sacrifice_unit = null
	if ui_mode == UiMode.PICK_SACRIFICE_VICTIM:
		hint_label.text = "點自身＝自願必成；點隊友＝強逼（懸停看成功率）"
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
	sacrifice_rite = ""
	confirmed_skill = skill
	var valids: Array[Combatant] = Targeting.valid_targets(state, actor, confirmed_skill)
	if valids.is_empty():
		confirmed_skill = null
		ui_mode = UiMode.PICK_SKILL
		hint_label.text = "「%s」沒有合法目標" % skill.skill_name
		_refresh_skill_panel()
		return
	ui_mode = UiMode.PICK_TARGET
	if skill.is_self_cast():
		hint_label.text = "「%s」——再點自身發動" % skill.skill_name
	else:
		hint_label.text = "「%s」——淺色格為可選目標" % skill.skill_name
	_refresh_all()


func _on_use_skill_pressed() -> void:
	# 保留相容：改為與點技能相同，直接進入選目標
	if highlighted_skill == null:
		return
	var actor: Combatant = state.current_actor()
	if actor == null:
		return
	_on_skill_highlight(actor, highlighted_skill)


func _on_cancel_skill_pressed() -> void:
	if state.is_ended() or ui_mode == UiMode.RESOLVING:
		return
	if ui_mode == UiMode.PICK_TARGET:
		confirmed_skill = null
		highlighted_skill = null
		ui_mode = UiMode.PICK_SKILL
	elif ui_mode == UiMode.PICK_MOVE:
		ui_mode = UiMode.PICK_SKILL
	elif ui_mode in [
		UiMode.PICK_SACRIFICE_VICTIM, UiMode.PICK_SACRIFICE_RITE,
		UiMode.PICK_SACRIFICE_ENEMY, UiMode.PICK_BLOOD_PILL_TARGET,
	]:
		sacrifice_victim = null
		sacrifice_rite = ""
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
	var skill_r: Dictionary = state.perform_skill(selected_attacker, target, confirmed_skill)
	_show_skill_float(selected_attacker, target, skill_r)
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
	ui_mode = UiMode.RESOLVING
	var breathe_r: Dictionary = state.perform_breathe(actor)
	_show_breathe_float(actor, breathe_r)
	PlaytestTelemetry.emit_event("action_breathe", {
		"actor_id": actor.id,
		"relieved": int(breathe_r.get("relieved", 0)),
		"heart_demon": int(breathe_r.get("heart_demon", actor.heart_demon)),
	})
	_clear_skill_selection()
	state.finish_actor_turn()
	_refresh_all()
	_drive_phase()


func _on_sacrifice_pressed() -> void:
	if state.is_ended() or ui_mode == UiMode.RESOLVING:
		return
	if state.phase() != BattlePhase.Phase.PLAYER_TURN:
		return
	var actor: Combatant = state.current_actor()
	if actor == null or not actor.is_ally():
		return
	if not state.can_start_sacrifice(actor):
		state.append_log("無法獻祭（本趟已用過，或無人可牲）。")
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
	sacrifice_rite = ""
	hovered_sacrifice_unit = null
	selected_attacker = actor
	ui_mode = UiMode.PICK_SACRIFICE_VICTIM
	state.append_log("%s 起念獻祭——點自身或隊友。" % actor.display_name)
	_refresh_all()


func _on_sacrifice_victim_picked(actor: Combatant, victim: Combatant) -> void:
	if victim == null or not victim.is_alive() or not victim.is_ally():
		return
	sacrifice_is_self = victim == actor
	if sacrifice_is_self:
		sacrifice_victim = victim
		PlaytestTelemetry.emit_event("sacrifice_attempt", {
			"self": true,
			"actor_id": actor.id,
			"victim_id": victim.id,
			"victim_dao": victim.dao_path,
			"chance": 1.0,
			"success": true,
		})
		ui_mode = UiMode.PICK_SACRIFICE_RITE
		state.append_log("自願獻祭：%s——選擇血祭或道基。" % victim.display_name)
		_refresh_all()
		return

	# 強逼：先擲骰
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
	ui_mode = UiMode.PICK_SACRIFICE_RITE
	state.append_log("強逼成功：以 %s 為牲——選擇儀軌。" % victim.display_name)
	_refresh_all()


func _on_rite_chosen(rite: String) -> void:
	if sacrifice_victim == null:
		return
	sacrifice_rite = rite
	if rite == Combatant.RITE_BLOOD and state.blood_rite_needs_enemy_target(sacrifice_victim):
		ui_mode = UiMode.PICK_SACRIFICE_ENEMY
		state.append_log("血祭已選——點敵方承受一擊。")
		_refresh_all()
		return
	_resolve_sacrifice(null)


func _resolve_sacrifice(enemy_target: Combatant) -> void:
	var actor: Combatant = state.current_actor()
	if actor == null or sacrifice_victim == null or sacrifice_rite == "":
		return
	ui_mode = UiMode.RESOLVING
	_refresh_hud()
	var result: Dictionary = state.perform_sacrifice_success(
		actor, sacrifice_victim, sacrifice_rite, enemy_target, sacrifice_is_self
	)
	if bool(result.get("ok", false)):
		PlaytestTelemetry.emit_event("sacrifice_success", {
			"rite": sacrifice_rite,
			"victim_id": sacrifice_victim.id,
			"victim_dao": sacrifice_victim.dao_path,
			"forced": not sacrifice_is_self,
			"actor_id": actor.id,
		})
		_record_sacrifice_expedition(
			sacrifice_victim, sacrifice_rite, result.get("mods", []) as Array
		)
	_clear_skill_selection()
	if state.is_ended():
		_refresh_all()
		_on_battle_finished()
		return
	state.finish_actor_turn()
	_refresh_all()
	_drive_phase()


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
	ui_mode = UiMode.RESOLVING
	_refresh_hud()
	var pill_r: Dictionary = state.use_blood_pill(actor, target)
	if bool(pill_r.get("ok", false)):
		PlaytestTelemetry.emit_event("blood_pill", {
			"actor_id": actor.id,
			"target_id": target.id,
			"healed": int(pill_r.get("healed", 0)),
		})
	_clear_skill_selection()
	state.finish_actor_turn()
	_refresh_all()
	_drive_phase()


func _on_reset_pressed() -> void:
	_start_campaign()

