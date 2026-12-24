extends Control
## 小鎮 hub：名冊／鎮魔窟（祭壇）／藥廬／招賢棧／啟程。

enum PanelKind { NONE, ROSTER, CAVE, CLINIC, RECRUIT, DEPART, ALTAR }

var _kind: PanelKind = PanelKind.NONE
var _overlay: PanelContainer
var _title: Label
var _meta: Label
var _body: RichTextLabel
var _list: VBoxContainer
var _list_scroll: ScrollContainer
var _actions: HBoxContainer
var _detail_scroll: ScrollContainer
var _detail_content: VBoxContainer
var _card: PanelContainer
var _depart_board: VBoxContainer
var _formation_grid: GridContainer
var _depart_hint: Label
var _depart_confirm_btn: Button
var _altar_board: VBoxContainer
var _altar_tabs: HBoxContainer
var _altar_body: VBoxContainer
var _altar_gate: VBoxContainer
var _altar_work: VBoxContainer
var _altar_phase: String = "gate" ## gate＝首屏雙區；work＝已選奪基／改命
var _confirm_overlay: PanelContainer
var _confirm_title: Label
var _confirm_scroll: ScrollContainer
var _confirm_content: VBoxContainer
var _confirm_ok_btn: Button
var _confirm_kind: String = "" ## duoji | gaiming_char | gaiming_skill | depart
var _confirm_payload: Dictionary = {}
var _selected_id: String = ""
var _depart_selected: Array = [] ## ids
## id -> {col, row}；我方半場 col 0 後排／col 1 前排，row 0–2
var _depart_placements: Dictionary = {}
var _depart_focus_id: String = ""
var _altar_mode: String = "duoji" ## duoji | gaiming
var _gaiming_char: String = ""
var _gaiming_skill: String = ""
var _gaiming_tag: String = ""
var _gaiming_skill_name: String = ""
var _gaiming_seed_index: int = 0 ## 改命選用的道種索引（庫存陣列）
var _gaiming_pick_base: String = "" ## 改命右欄選定道基（確認後生效）
var _recruit_pick_index: int = -1
var _recruit_stock_bar: PanelContainer
var _recruit_stock_lbl: Label
var _return_overlay: PanelContainer
var _return_body: RichTextLabel
var _duoji_beat: int = 0 ## 1其人 2落墨 3合卷
var _lore_btn: Button
var _lore_overlay: PanelContainer
var _lore_title: Label
var _lore_body: RichTextLabel
var _lore_extra: VBoxContainer
var _lore_on_dismiss: Callable = Callable()
var _lore_fragments: Array = [] ## [{id,title,body}] 僅真正殘頁（初次奪基／改命）
var _lore_archive_mode: bool = false ## 匣列表中；重讀勿在按鈕回呼裡 free
var _seed_overlay: PanelContainer
var _seed_grid: GridContainer
var _seed_hint: Label
const SEED_INV_COLS := 5
const SEED_INV_SLOTS := 20 ## 物品欄格數（可捲）
var _clinic_badge: Label
var _cave_badge: Label
var _clinic_panel: PanelContainer
var _cave_panel: PanelContainer
var _echo_overlay: PanelContainer
var _echo_label: Label
var _hudaolu_panel: PanelContainer
var _hudaolu_list: GridContainer
var _hudaolu_empty: Label
var _altar_side_title: Label
var _altar_side_footer: VBoxContainer
var _duoji_portrait: PanelContainer
var _duoji_portrait_title: Label
var _duoji_portrait_sub: Label
var _duoji_portrait_bark: Label ## 狀態旁白；日後依過程擴寫
var _defer_hudaolu_base: String = "" ## 奪基回壇前短暫延遲再墨寫
var _hudaolu_count_lbl: Label
const ALTERATION_SLOTS_UI := 2 ## GROWTH 異化槽上限顯示；不改 GameSession 規則
const HUDAOLU_CAPACITY := 20 ## 護道錄規劃上限（UI 容量）
const LORE_HUDAOLU := "hudaolu_prologue"
const LORE_GAIMING := "gaiming_prologue"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_chrome()
	_refresh_meta()
	_refresh_aftermath_badges()
	if GameSession.inbound.is_empty() == false:
		var r: Dictionary = GameSession.apply_inbound_and_clear_outbound()
		_show_return_banner(str(r.get("msg", "")))
		_refresh_aftermath_badges()
	elif GameSession.last_return_summary != "":
		_show_return_banner(GameSession.last_return_summary)


func _build_chrome() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = InkUI.BG
	add_child(bg)

	# 遠山／鎮影佔位（陰鬱水墨，非陽光仙門）
	var mist := ColorRect.new()
	mist.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mist.color = Color(0.35, 0.42, 0.44, 0.18)
	add_child(mist)
	var ridge := ColorRect.new()
	ridge.anchor_left = 0.0
	ridge.anchor_right = 1.0
	ridge.anchor_top = 0.55
	ridge.anchor_bottom = 1.0
	ridge.offset_top = 0
	ridge.color = Color(0.22, 0.26, 0.28, 0.35)
	add_child(ridge)

	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("margin_left", 24)
	root.add_theme_constant_override("margin_right", 24)
	root.add_theme_constant_override("margin_top", 16)
	root.add_theme_constant_override("margin_bottom", 16)
	add_child(root)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	root.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "寄居小鎮"
	InkUI.apply_label_font(title, 26, true, InkUI.INK)
	header.add_child(title)

	_meta = Label.new()
	_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InkUI.apply_label_font(_meta, 14, false, InkUI.SECONDARY)
	header.add_child(_meta)

	if OS.is_debug_build():
		var dbg := Button.new()
		dbg.text = "試玩捷徑"
		dbg.tooltip_text = "跳過出征負傷：解鎖改命圖鑑，備妥靈石／道種／奪基材料。僅編輯器 debug。"
		InkUI.apply_label_font(dbg, 12, false, InkUI.MUTED)
		dbg.pressed.connect(_on_debug_altar_slice_pressed)
		header.add_child(dbg)

	var blurb := Label.new()
	blurb.text = "先安頓傷魔 → 再上祭道壇奪基／改命 → 編隊啟程。此處不是逛商店。"
	InkUI.apply_label_font(blurb, 12, false, InkUI.MUTED)
	vbox.add_child(blurb)

	var landmarks := HBoxContainer.new()
	landmarks.add_theme_constant_override("separation", 14)
	landmarks.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(landmarks)

	## 三帶：日常｜善後｜逆命（祭壇主視覺）
	landmarks.add_child(_make_landmark_band("〔日常〕", [
		{"label": "名冊", "kind": PanelKind.ROSTER, "hint": "管隊·看詳情", "band": "daily"},
		{"label": "招賢棧", "kind": PanelKind.RECRUIT, "hint": "耗靈石招人", "band": "daily"},
	], 0.85))
	landmarks.add_child(_make_landmark_band("〔善後〕", [
		{"label": "藥廬", "kind": PanelKind.CLINIC, "hint": "重傷休養（有價）", "band": "aftermath", "key": "clinic"},
		{"label": "鎮魔窟", "kind": PanelKind.CAVE, "hint": "入魔關押·奪基去祭壇", "band": "aftermath", "key": "cave"},
	], 0.95))
	landmarks.add_child(_make_landmark_band("〔逆命〕", [
		{"label": "祭道壇", "kind": PanelKind.ALTAR, "hint": "奪基／異化改命", "band": "altar"},
		{"label": "啟程", "kind": PanelKind.DEPART, "hint": "編隊出秘境", "band": "depart"},
	], 1.35))

	_overlay = PanelContainer.new()
	_overlay.visible = false
	_overlay.z_index = 40
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(0.12, 0.11, 0.1, 0.55), Color(0, 0, 0, 0), 0)
	)
	add_child(_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(900, 520)
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card.add_theme_stylebox_override("panel", InkUI.panel_style(InkUI.PANEL, InkUI.STROKE, 6))
	center.add_child(_card)
	var card := _card

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 22) ## 避開捲軸／右緣裁切
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	card.add_child(margin)

	var cv := VBoxContainer.new()
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cv.add_theme_constant_override("separation", 8)
	margin.add_child(cv)

	var top := HBoxContainer.new()
	cv.add_child(top)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InkUI.apply_label_font(_title, 18, true, InkUI.INK)
	top.add_child(_title)
	_lore_btn = Button.new()
	_lore_btn.text = "殘頁"
	_lore_btn.visible = false
	_lore_btn.tooltip_text = "查看過往護道錄殘頁"
	InkUI.apply_button_font(_lore_btn, 13)
	_lore_btn.add_theme_stylebox_override(
		"normal", InkUI.button_style(InkUI.DUOJI.lightened(0.45), InkUI.DUOJI)
	)
	_lore_btn.pressed.connect(_on_lore_archive_pressed)
	top.add_child(_lore_btn)
	var close_btn := Button.new()
	close_btn.text = "關閉"
	InkUI.apply_button_font(close_btn, 13)
	close_btn.add_theme_stylebox_override("normal", InkUI.button_style(InkUI.UTILITY_BTN, InkUI.UTILITY_BORDER))
	close_btn.pressed.connect(_close_panel)
	top.add_child(close_btn)

	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InkUI.apply_richtext_font(_body, 12, InkUI.SECONDARY)
	cv.add_child(_body)

	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	cv.add_child(split)

	_list_scroll = ScrollContainer.new()
	_list_scroll.custom_minimum_size = Vector2(168, 300)
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.size_flags_stretch_ratio = 0.42
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(_list_scroll)
	var list_pad := MarginContainer.new()
	list_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_pad.add_theme_constant_override("margin_right", 10)
	_list_scroll.add_child(list_pad)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	list_pad.add_child(_list)

	_detail_scroll = ScrollContainer.new()
	_detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_scroll.size_flags_stretch_ratio = 1.55
	_detail_scroll.custom_minimum_size = Vector2(420, 200)
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(_detail_scroll)
	var detail_pad := MarginContainer.new()
	detail_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_pad.add_theme_constant_override("margin_right", 14) ## 名冊／招賢詳情不貼捲軸
	detail_pad.add_theme_constant_override("margin_left", 2)
	_detail_scroll.add_child(detail_pad)
	_detail_content = VBoxContainer.new()
	_detail_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_content.add_theme_constant_override("separation", 10)
	detail_pad.add_child(_detail_content)

	_altar_board = VBoxContainer.new()
	_altar_board.visible = false
	_altar_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_altar_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_altar_board.add_theme_constant_override("separation", 8)
	split.add_child(_altar_board)

	## 啟程底欄：左站位 · 中攜帶 · 右確認（不佔右側詳情位）
	_depart_board = VBoxContainer.new()
	_depart_board.visible = false
	_depart_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_depart_board.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_depart_board.add_theme_constant_override("separation", 8)
	cv.add_child(_depart_board)
	_build_depart_board()
	var altar_split := HBoxContainer.new()
	altar_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	altar_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	altar_split.add_theme_constant_override("separation", 12)
	_altar_board.add_child(altar_split)

	## 左：首屏入口（奪基+改命）或工作區；右：獨立護道錄
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.4
	left_col.add_theme_constant_override("separation", 8)
	altar_split.add_child(left_col)

	_altar_gate = VBoxContainer.new()
	_altar_gate.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_altar_gate.add_theme_constant_override("separation", 12)
	left_col.add_child(_altar_gate)

	_altar_work = VBoxContainer.new()
	_altar_work.visible = false
	_altar_work.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_altar_work.add_theme_constant_override("separation", 8)
	left_col.add_child(_altar_work)
	_altar_tabs = HBoxContainer.new()
	_altar_tabs.add_theme_constant_override("separation", 8)
	_altar_work.add_child(_altar_tabs)
	_altar_body = VBoxContainer.new()
	_altar_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_altar_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_altar_body.add_theme_constant_override("separation", 6)
	_altar_work.add_child(_altar_body)

	_build_hudaolu_panel()
	altar_split.add_child(_hudaolu_panel)

	## 招賢棧：石／言固定底欄（不隨候選列表長短跳動）
	_recruit_stock_bar = PanelContainer.new()
	_recruit_stock_bar.visible = false
	_recruit_stock_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recruit_stock_bar.add_theme_stylebox_override(
		"panel", InkUI.panel_style(InkUI.BG, InkUI.STROKE, 4)
	)
	cv.add_child(_recruit_stock_bar)
	var stock_m := MarginContainer.new()
	stock_m.add_theme_constant_override("margin_left", 10)
	stock_m.add_theme_constant_override("margin_right", 14)
	stock_m.add_theme_constant_override("margin_top", 6)
	stock_m.add_theme_constant_override("margin_bottom", 6)
	_recruit_stock_bar.add_child(stock_m)
	_recruit_stock_lbl = Label.new()
	_recruit_stock_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InkUI.apply_label_font(_recruit_stock_lbl, 12, true, InkUI.SECONDARY)
	stock_m.add_child(_recruit_stock_lbl)

	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 8)
	cv.add_child(_actions)

	_build_confirm_dialog()
	_build_return_dialog()
	_build_echo_overlay()
	_build_lore_overlay()
	_build_seed_overlay()


func _build_hudaolu_panel() -> void:
	## 規劃約 20 格：雙欄捲動；改命工作區改為分職業選基
	_hudaolu_panel = PanelContainer.new()
	_hudaolu_panel.custom_minimum_size = Vector2(200, 0)
	_hudaolu_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hudaolu_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hudaolu_panel.size_flags_stretch_ratio = 0.85
	_hudaolu_panel.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(InkUI.DUOJI.r, InkUI.DUOJI.g, InkUI.DUOJI.b, 0.10), InkUI.DUOJI, 4)
	)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 8)
	m.add_theme_constant_override("margin_right", 8)
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 8)
	_hudaolu_panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	m.add_child(v)
	_altar_side_title = Label.new()
	_altar_side_title.text = "護道錄"
	InkUI.apply_label_font(_altar_side_title, 14, true, InkUI.DUOJI)
	v.add_child(_altar_side_title)
	_hudaolu_count_lbl = Label.new()
	_hudaolu_count_lbl.text = "已錄 0／%d" % HUDAOLU_CAPACITY
	InkUI.apply_label_font(_hudaolu_count_lbl, 10, false, InkUI.MUTED)
	v.add_child(_hudaolu_count_lbl)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 240)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_hudaolu_list = GridContainer.new()
	_hudaolu_list.columns = 2
	_hudaolu_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hudaolu_list.add_theme_constant_override("h_separation", 6)
	_hudaolu_list.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_hudaolu_list)
	_hudaolu_empty = Label.new()
	_hudaolu_empty.text = "卷上空白。\n尚無道基入錄。"
	_hudaolu_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(_hudaolu_empty, 11, false, InkUI.MUTED)
	_hudaolu_list.add_child(_hudaolu_empty)
	_altar_side_footer = VBoxContainer.new()
	_altar_side_footer.add_theme_constant_override("separation", 6)
	v.add_child(_altar_side_footer)


func _clear_hudaolu_list() -> void:
	if _hudaolu_list == null:
		return
	while _hudaolu_list.get_child_count() > 0:
		var c: Node = _hudaolu_list.get_child(0)
		_hudaolu_list.remove_child(c)
		c.queue_free()


func _clear_altar_side_footer() -> void:
	if _altar_side_footer == null:
		return
	while _altar_side_footer.get_child_count() > 0:
		var c: Node = _altar_side_footer.get_child(0)
		_altar_side_footer.remove_child(c)
		c.queue_free()


func _refresh_altar_side_panel(highlight_base: String = "") -> void:
	## 改命工作區：右欄＝分職業選基；其餘＝護道錄
	if _altar_phase == "work" and _altar_mode == "gaiming":
		_refresh_gaiming_base_side()
	else:
		_refresh_hudaolu_panel(highlight_base)


func _refresh_hudaolu_panel(highlight_base: String = "") -> void:
	if _hudaolu_list == null:
		return
	if _altar_side_title != null:
		_altar_side_title.text = "護道錄"
		InkUI.apply_label_font(_altar_side_title, 14, true, InkUI.DUOJI)
	_clear_altar_side_footer()
	_clear_hudaolu_list()
	_hudaolu_list.columns = 2
	var bases: Array = []
	for b in GameSession.unlocked_dao_bases:
		var name_b := str(b)
		if _defer_hudaolu_base != "" and name_b == _defer_hudaolu_base:
			continue ## 奪基回壇前延遲墨寫
		bases.append(name_b)
	if _hudaolu_count_lbl != null:
		_hudaolu_count_lbl.text = "已錄 %d／%d" % [
			GameSession.unlocked_dao_bases.size(), HUDAOLU_CAPACITY,
		]
	if bases.is_empty() and _defer_hudaolu_base == "":
		_hudaolu_empty = Label.new()
		_hudaolu_empty.text = "卷上空白。\n尚無道基入錄。"
		_hudaolu_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		InkUI.apply_label_font(_hudaolu_empty, 11, false, InkUI.MUTED)
		_hudaolu_list.add_child(_hudaolu_empty)
		return
	if bases.is_empty():
		## 僅有延遲墨寫中的那一枚
		_hudaolu_empty = Label.new()
		_hudaolu_empty.text = "墨未乾……"
		InkUI.apply_label_font(_hudaolu_empty, 11, false, InkUI.MUTED)
		_hudaolu_list.add_child(_hudaolu_empty)
		return
	for name_b in bases:
		_hudaolu_list.add_child(_make_hudaolu_chip(str(name_b), str(name_b) == highlight_base))


func _ensure_gaiming_pick_base() -> void:
	if _gaiming_pick_base != "" and GameSession.is_dao_unlocked(_gaiming_pick_base):
		if GameSession.has_gaiming_table(_gaiming_pick_base):
			return
	_gaiming_pick_base = GameSession.default_gaiming_dao_base()


func _refresh_gaiming_base_side() -> void:
	## 右欄：分職業列出已解鎖道基；確認鈕鎖定本回合改命用基
	if _hudaolu_list == null:
		return
	_ensure_gaiming_pick_base()
	if _altar_side_title != null:
		_altar_side_title.text = "選用道基"
		InkUI.apply_label_font(_altar_side_title, 14, true, InkUI.XINMO)
	if _hudaolu_count_lbl != null:
		_hudaolu_count_lbl.text = (
			"點選後按確認。現用「%s」" % _gaiming_pick_base
			if _gaiming_pick_base != ""
			else "尚無可刻之道基"
		)
	_clear_hudaolu_list()
	_clear_altar_side_footer()
	_hudaolu_list.columns = 1

	var by_path: Dictionary = {}
	for b in GameSession.unlocked_dao_bases:
		var base := str(b)
		var path := GameSession.dao_path_of_base(base)
		if path == "":
			path = "其他"
		if not by_path.has(path):
			by_path[path] = []
		(by_path[path] as Array).append(base)

	var path_order: Array = [
		Combatant.DAO_SWORD, Combatant.DAO_BODY, Combatant.DAO_ALCHEMY, "其他",
	]
	var any := false
	for path in path_order:
		if not by_path.has(path):
			continue
		var bases: Array = by_path[path] as Array
		if bases.is_empty():
			continue
		any = true
		var path_lbl := Label.new()
		path_lbl.text = str(path)
		InkUI.apply_label_font(path_lbl, 11, true, InkUI.SECONDARY)
		_hudaolu_list.add_child(path_lbl)
		for base_v in bases:
			var base := str(base_v)
			var table_ok := GameSession.has_gaiming_table(base)
			var btn := Button.new()
			btn.text = base if table_ok else "%s（無異化表）" % base
			btn.disabled = not table_ok
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			InkUI.apply_button_font(btn, 12, InkUI.INK if table_ok else InkUI.MUTED)
			var selected := table_ok and base == _gaiming_pick_base
			if table_ok:
				_style_hover_button(
					btn,
					InkUI.XINMO.lightened(0.45) if selected else InkUI.BG,
					InkUI.XINMO if selected else InkUI.STROKE
				)
				var cap := base
				btn.pressed.connect(func() -> void:
					_gaiming_pick_base = cap
					_refresh_gaiming_base_side()
					_refresh_altar_gaiming_skills()
				)
			else:
				btn.add_theme_stylebox_override(
					"disabled",
					InkUI.button_style(InkUI.UTILITY_DISABLED, InkUI.UTILITY_DISABLED_BORDER)
				)
			_hudaolu_list.add_child(btn)

	if not any:
		var empty := Label.new()
		empty.text = "卷上無基，無可選。"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		InkUI.apply_label_font(empty, 11, false, InkUI.MUTED)
		_hudaolu_list.add_child(empty)

	var confirm := Button.new()
	confirm.text = (
		"確認用「%s」" % _gaiming_pick_base
		if _gaiming_pick_base != ""
		else "無可確認"
	)
	confirm.disabled = _gaiming_pick_base == ""
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InkUI.apply_button_font(confirm, 13)
	if not confirm.disabled:
		confirm.add_theme_stylebox_override(
			"normal", InkUI.button_style(InkUI.XINMO.lightened(0.35), InkUI.XINMO)
		)
		confirm.pressed.connect(func() -> void:
			_flash_echo("改命將刻「%s」。" % _gaiming_pick_base)
		)
	else:
		confirm.add_theme_stylebox_override(
			"disabled",
			InkUI.button_style(InkUI.UTILITY_DISABLED, InkUI.UTILITY_DISABLED_BORDER)
		)
	_altar_side_footer.add_child(confirm)


func _make_hudaolu_chip(name_b: String, is_new: bool) -> Button:
	var chip := Button.new()
	chip.text = name_b
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chip.custom_minimum_size = Vector2(0, 30)
	chip.clip_text = true
	InkUI.apply_button_font(chip, 12, InkUI.INK)
	chip.add_theme_stylebox_override(
		"normal",
		InkUI.button_style(
			Color(InkUI.DUOJI.r, InkUI.DUOJI.g, InkUI.DUOJI.b, 0.28 if is_new else 0.14),
			InkUI.DUOJI,
			4
		)
	)
	chip.tooltip_text = "查看「%s」來源" % name_b
	var base_cap := name_b
	chip.pressed.connect(func() -> void: _open_dao_origin_popup(base_cap))
	if is_new:
		chip.modulate = Color(1, 1, 1, 0)
		chip.scale = Vector2(0.92, 0.92)
		chip.pivot_offset = Vector2(40, 15)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(chip, "modulate:a", 1.0, 0.65)
		tw.tween_property(chip, "scale", Vector2.ONE, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return chip


func _make_materials_reserve(title: String, lines: PackedStringArray) -> PanelContainer:
	## 奪基／改命工作區預留「其他材料」欄（道種等）
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(InkUI.BG.r, InkUI.BG.g, InkUI.BG.b, 0.5), InkUI.STROKE, 4)
	)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	m.add_child(v)
	var t := Label.new()
	t.text = title
	InkUI.apply_label_font(t, 12, true, InkUI.SECONDARY)
	v.add_child(t)
	for line in lines:
		var lbl := Label.new()
		lbl.text = str(line)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		InkUI.apply_label_font(lbl, 11, false, InkUI.MUTED)
		v.add_child(lbl)
	return panel


func _build_lore_overlay() -> void:
	_lore_overlay = PanelContainer.new()
	_lore_overlay.visible = false
	_lore_overlay.z_index = 96
	_lore_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lore_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_lore_overlay.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(0.1, 0.09, 0.08, 0.72), Color(0, 0, 0, 0), 0)
	)
	add_child(_lore_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lore_overlay.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 360)
	card.add_theme_stylebox_override("panel", InkUI.panel_style(InkUI.PANEL, InkUI.DUOJI, 6))
	center.add_child(card)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	card.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)
	_lore_title = Label.new()
	InkUI.apply_label_font(_lore_title, 18, true, InkUI.DUOJI)
	v.add_child(_lore_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 200)
	v.add_child(scroll)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 8)
	scroll.add_child(inner)
	_lore_body = RichTextLabel.new()
	_lore_body.bbcode_enabled = true
	_lore_body.fit_content = true
	_lore_body.scroll_active = false
	_lore_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lore_body.custom_minimum_size = Vector2(460, 0)
	InkUI.apply_richtext_font(_lore_body, 13, InkUI.INK)
	inner.add_child(_lore_body)
	_lore_extra = VBoxContainer.new()
	_lore_extra.add_theme_constant_override("separation", 6)
	inner.add_child(_lore_extra)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	var ok := Button.new()
	ok.text = "合上"
	ok.custom_minimum_size = Vector2(120, 36)
	InkUI.apply_button_font(ok, 14)
	ok.add_theme_stylebox_override(
		"normal", InkUI.button_style(InkUI.DUOJI.lightened(0.35), InkUI.DUOJI)
	)
	ok.pressed.connect(_on_lore_dismiss)
	row.add_child(ok)


func _is_true_lore_fragment(id: String) -> bool:
	return id == LORE_HUDAOLU or id == LORE_GAIMING


func _remember_lore_fragment(id: String, title: String, body: String) -> void:
	if not _is_true_lore_fragment(id):
		return
	for f in _lore_fragments:
		if f is Dictionary and str(f.get("id", "")) == id:
			return
	_lore_fragments.append({"id": id, "title": title, "body": body})


func _clear_lore_extra() -> void:
	while _lore_extra.get_child_count() > 0:
		var c: Node = _lore_extra.get_child(0)
		_lore_extra.remove_child(c)
		c.queue_free()


func _show_lore_popup(
	id: String,
	title: String,
	body_bbcode: String,
	on_dismiss: Callable = Callable(),
	remember: bool = true
) -> void:
	_lore_archive_mode = false
	if remember:
		_remember_lore_fragment(id, title, body_bbcode)
	_lore_on_dismiss = on_dismiss
	_lore_title.text = title
	_lore_body.text = body_bbcode
	_clear_lore_extra()
	_lore_overlay.visible = true


## 匣內重讀：勿在按鈕 pressed 回呼裡清掉按鈕本體（會卡住）。
func _reread_lore_fragment(id: String, title: String, body: String) -> void:
	_lore_archive_mode = false
	_lore_on_dismiss = Callable()
	_lore_title.text = title
	_lore_body.text = body
	_clear_lore_extra()
	_lore_overlay.visible = true


func _on_lore_dismiss() -> void:
	_lore_overlay.visible = false
	_lore_archive_mode = false
	var cb := _lore_on_dismiss
	_lore_on_dismiss = Callable()
	if cb.is_valid():
		cb.call()


func _on_lore_archive_pressed() -> void:
	_lore_on_dismiss = Callable()
	_lore_archive_mode = true
	_clear_lore_extra()
	_lore_title.text = "過往殘頁"
	if _lore_fragments.is_empty():
		_lore_body.text = "匣中尚無殘頁。\n初次奪基或改命時，錄會自己落下墨痕。"
		_lore_overlay.visible = true
		return
	_lore_body.text = "點選一頁重讀。這些不是說明書，是錄上自己掉下的紙。"
	for f in _lore_fragments:
		if not (f is Dictionary):
			continue
		var frag: Dictionary = f
		var btn := Button.new()
		btn.text = str(frag.get("title", "殘頁"))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		InkUI.apply_button_font(btn, 12)
		btn.add_theme_stylebox_override(
			"normal", InkUI.button_style(InkUI.BG, InkUI.DUOJI)
		)
		var fid := str(frag.get("id", ""))
		var ftitle := str(frag.get("title", ""))
		var fbody := str(frag.get("body", ""))
		btn.pressed.connect(func() -> void:
			## deferred：避開在按鈕回呼內 queue_free 自身
			call_deferred("_reread_lore_fragment", fid, ftitle, fbody)
		)
		_lore_extra.add_child(btn)
	_lore_overlay.visible = true


func _hudaolu_prologue_text() -> String:
	return (
		"欲奪其基者，先擇[b]傷殘[/b]、[b]入魔[/b]之軀立於壇前。\n\n"
		+ "以壇火抽離其天生道基——肉身如飛升般化散，元靈稱作解脫；\n"
		+ "護道之人獲天道虛名庇佑，持錄上之道斬妖除魔。\n\n"
		+ "然墨痕落處，鎮上便少一個寄居的影子。\n"
		+ "流言會記得；錄不會替你後悔。"
	)


func _gaiming_prologue_text() -> String:
	return (
		"改命不是賜福。\n\n"
		+ "錄上已有之道，可被強行刻進尚存之人的技能——\n"
		+ "鋒芒會更深，代價也會長在施法的呼吸裡。\n\n"
		+ "一技一痕，不可磨。選錯了，也只能帶著它出征。"
	)


func _popup_duoji_prologue_if_needed() -> bool:
	## 僅初次入奪基；回傳是否正在擋流程
	if GameSession.seen_duoji_prologue:
		return false
	_show_lore_popup(
		LORE_HUDAOLU,
		"《護道錄》殘頁",
		_hudaolu_prologue_text(),
		func() -> void:
			GameSession.seen_duoji_prologue = true
			_altar_phase = "work"
			_altar_mode = "duoji"
			_rebuild_panel()
	)
	return true


func _popup_gaiming_prologue_if_needed() -> bool:
	if GameSession.seen_gaiming_prologue:
		return false
	_show_lore_popup(
		LORE_GAIMING,
		"《護道錄》殘頁 · 改命",
		_gaiming_prologue_text(),
		func() -> void:
			GameSession.seen_gaiming_prologue = true
			_altar_phase = "work"
			_altar_mode = "gaiming"
			_rebuild_panel()
	)
	return true


func _open_dao_origin_popup(base: String) -> void:
	## 點已錄道基：來源＋各技能類可解鎖詞條（色碼正負）
	var entry: Dictionary = GameSession.describe_dao_base_entry(base)
	var passive: Dictionary = GameSession.innate_passive_info(base)
	var catalog := GameSession.format_dao_base_block(entry)
	var srcs: PackedStringArray = entry.get("sources", PackedStringArray()) as PackedStringArray
	var src_line := "、".join(srcs) if not srcs.is_empty() else "（佚名）"
	var body := (
		"%s\n\n"
		+ "體質殘響：%s\n%s\n\n"
		+ "[color=%s]立繪／傷魔態佔位——待後補。[/color]"
	) % [
		catalog,
		str(passive.get("title", "")),
		str(passive.get("summary", "")),
		InkUI.LOG_MUTED,
	]
	## 來源窗≠殘頁：不進殘頁匣、不擋下次入壇
	_show_lore_popup("dao_" + base, "護道錄 · %s" % base, body, Callable(), false)
	var art := PanelContainer.new()
	art.custom_minimum_size = Vector2(0, 88)
	art.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(0.75, 0.73, 0.68, 0.5), InkUI.STROKE, 4)
	)
	var al := Label.new()
	al.text = "奪自 · %s" % src_line
	al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	al.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(al, 12, false, InkUI.DUOJI)
	art.add_child(al)
	_lore_extra.add_child(art)


func _flash_echo(msg: String) -> void:
	if _echo_label == null or _echo_overlay == null:
		return
	_echo_label.text = msg
	_echo_overlay.visible = true
	_echo_overlay.modulate = Color(1, 1, 1, 1)
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(_echo_overlay, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func() -> void:
		if _echo_overlay != null:
			_echo_overlay.visible = false
			_echo_overlay.modulate = Color(1, 1, 1, 1)
	)


func _build_echo_overlay() -> void:
	_echo_overlay = PanelContainer.new()
	_echo_overlay.visible = false
	_echo_overlay.z_index = 100
	_echo_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_echo_overlay.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_echo_overlay.offset_left = -180
	_echo_overlay.offset_right = 180
	_echo_overlay.offset_top = -48
	_echo_overlay.offset_bottom = 48
	_echo_overlay.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(InkUI.PANEL, InkUI.DUOJI, 6)
	)
	add_child(_echo_overlay)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 14)
	m.add_theme_constant_override("margin_top", 10)
	m.add_theme_constant_override("margin_bottom", 10)
	_echo_overlay.add_child(m)
	_echo_label = Label.new()
	_echo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_echo_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(_echo_label, 14, true, InkUI.DUOJI)
	m.add_child(_echo_label)


func _build_return_dialog() -> void:
	_return_overlay = PanelContainer.new()
	_return_overlay.visible = false
	_return_overlay.z_index = 95
	_return_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_return_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_return_overlay.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(0.1, 0.09, 0.08, 0.72), Color(0, 0, 0, 0), 0)
	)
	add_child(_return_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_return_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(480, 280)
	card.add_theme_stylebox_override("panel", InkUI.panel_style(InkUI.PANEL, InkUI.DUOJI, 6))
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	card.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	margin.add_child(v)

	var title := Label.new()
	title.text = "回城摘要"
	InkUI.apply_label_font(title, 18, true, InkUI.INK)
	v.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 160)
	v.add_child(scroll)
	_return_body = RichTextLabel.new()
	_return_body.bbcode_enabled = true
	_return_body.fit_content = true
	_return_body.scroll_active = false
	_return_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_return_body.custom_minimum_size = Vector2(420, 0)
	InkUI.apply_richtext_font(_return_body, 13, InkUI.INK)
	scroll.add_child(_return_body)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	var ok := Button.new()
	ok.text = "已知悉"
	ok.custom_minimum_size = Vector2(120, 36)
	InkUI.apply_button_font(ok, 14)
	ok.add_theme_stylebox_override(
		"normal",
		InkUI.button_style(InkUI.DUOJI.lightened(0.35), InkUI.DUOJI)
	)
	ok.pressed.connect(_on_return_dismiss)
	row.add_child(ok)


func _build_confirm_dialog() -> void:
	_confirm_overlay = PanelContainer.new()
	_confirm_overlay.visible = false
	_confirm_overlay.z_index = 90
	_confirm_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm_overlay.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(0.1, 0.09, 0.08, 0.72), Color(0, 0, 0, 0), 0)
	)
	add_child(_confirm_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(780, 500)
	card.add_theme_stylebox_override("panel", InkUI.panel_style(InkUI.PANEL, InkUI.DUOJI, 6))
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	card.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)

	_confirm_title = Label.new()
	InkUI.apply_label_font(_confirm_title, 18, true, InkUI.INK)
	v.add_child(_confirm_title)

	_confirm_scroll = ScrollContainer.new()
	_confirm_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_confirm_scroll.custom_minimum_size = Vector2(0, 360)
	_confirm_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_confirm_scroll)
	var confirm_pad := MarginContainer.new()
	confirm_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_pad.add_theme_constant_override("margin_right", 12)
	_confirm_scroll.add_child(confirm_pad)
	_confirm_content = VBoxContainer.new()
	_confirm_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_content.add_theme_constant_override("separation", 10)
	confirm_pad.add_child(_confirm_content)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)

	var cancel := Button.new()
	cancel.text = "取消"
	cancel.custom_minimum_size = Vector2(100, 36)
	InkUI.apply_button_font(cancel, 14)
	cancel.add_theme_stylebox_override("normal", InkUI.button_style(InkUI.UTILITY_BTN, InkUI.UTILITY_BORDER))
	cancel.pressed.connect(_on_confirm_cancel)
	row.add_child(cancel)

	_confirm_ok_btn = Button.new()
	_confirm_ok_btn.text = "確認"
	_confirm_ok_btn.custom_minimum_size = Vector2(120, 36)
	InkUI.apply_button_font(_confirm_ok_btn, 14, InkUI.SACRIFICE_BTN_TEXT)
	_confirm_ok_btn.add_theme_stylebox_override(
		"normal",
		InkUI.button_style(InkUI.SACRIFICE_BTN, InkUI.SACRIFICE_BTN_BORDER)
	)
	_confirm_ok_btn.pressed.connect(_on_confirm_ok)
	row.add_child(_confirm_ok_btn)


func _clear_confirm_content() -> void:
	while _confirm_content.get_child_count() > 0:
		var c: Node = _confirm_content.get_child(0)
		_confirm_content.remove_child(c)
		c.free()


func _confirm_add_bbcode(bbcode: String) -> void:
	if bbcode.strip_edges() == "":
		return
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rtl.custom_minimum_size = Vector2(660, 0)
	InkUI.apply_richtext_font(rtl, 12, InkUI.INK)
	rtl.text = bbcode
	_confirm_content.add_child(rtl)


func _make_affix_chip(affix_name: String, kind: String) -> PanelContainer:
	## kind neg＝獻祭紅／pos＝奪基青；不以文字標正反
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var border: Color = InkUI.SACRIFICE if kind == "neg" else InkUI.DUOJI
	var bg: Color
	var fg: Color
	if kind == "neg":
		bg = Color(InkUI.SACRIFICE.r, InkUI.SACRIFICE.g, InkUI.SACRIFICE.b, 0.16)
		fg = InkUI.SACRIFICE
	else:
		bg = Color(InkUI.DUOJI.r, InkUI.DUOJI.g, InkUI.DUOJI.b, 0.14)
		fg = InkUI.DUOJI.darkened(0.15)
	panel.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(bg, border, 4)
	)
	var lbl := Label.new()
	lbl.text = affix_name
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(lbl, 12, false, fg)
	panel.add_child(lbl)
	panel.tooltip_text = GameSession.affix_tooltip(affix_name)
	lbl.tooltip_text = panel.tooltip_text
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	return panel


func _make_affix_chance_block(affix_name: String, kind: String, chance: float) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 2)
	var chip := _make_affix_chip(affix_name, kind)
	chip.custom_minimum_size = Vector2(0, 34)
	box.add_child(chip)
	var odds := Label.new()
	if chance >= 0.999:
		odds.text = "必帶 · 100%"
	else:
		odds.text = "機率 %.0f%%" % (chance * 100.0)
	odds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(
		odds, 10, false, InkUI.XINMO if kind == "neg" else InkUI.DUOJI
	)
	box.add_child(odds)
	return box


func _make_empty_affix_chip(text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(InkUI.BG.r, InkUI.BG.g, InkUI.BG.b, 0.35), InkUI.STROKE, 4)
	)
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(lbl, 11, false, InkUI.MUTED)
	panel.add_child(lbl)
	return panel


func _build_duoji_affix_preview(cat: Dictionary, source_name: String, already_unlocked: bool) -> void:
	var base := str(cat.get("base", ""))
	var head := Label.new()
	if already_unlocked:
		head.text = "道基預覽 · %s（圖鑑已有，確認僅產道種）" % base
	else:
		head.text = "待錄道基 · %s（確認後入圖鑑）" % base
	InkUI.apply_label_font(head, 14, true, InkUI.DUOJI)
	_confirm_content.add_child(head)

	var src := Label.new()
	src.text = "來源角色：%s" % source_name
	InkUI.apply_label_font(src, 11, false, InkUI.SECONDARY)
	_confirm_content.add_child(src)

	if not bool(cat.get("table_ready", false)):
		var muted := Label.new()
		muted.text = "異化表未開放（確認後僅圖鑑登錄）。"
		InkUI.apply_label_font(muted, 12, false, InkUI.MUTED)
		_confirm_content.add_child(muted)
		return

	var neg_title := Label.new()
	neg_title.text = "必帶詞條"
	InkUI.apply_label_font(neg_title, 12, true, InkUI.SACRIFICE)
	_confirm_content.add_child(neg_title)

	var neg_row := HBoxContainer.new()
	neg_row.add_theme_constant_override("separation", 8)
	_confirm_content.add_child(neg_row)
	var neg := str(cat.get("negative", ""))
	if neg == "":
		neg_row.add_child(_make_empty_affix_chip("（無）"))
	else:
		var chip := _make_affix_chip(neg, "neg")
		chip.custom_minimum_size = Vector2(120, 36)
		neg_row.add_child(chip)

	var pos_title := Label.new()
	pos_title.text = "各技能類可解鎖（懸停看細節）"
	InkUI.apply_label_font(pos_title, 12, true, InkUI.DUOJI)
	_confirm_content.add_child(pos_title)

	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 8)
	_confirm_content.add_child(cols)

	var by_tag: Dictionary = cat.get("positives_by_tag", {}) as Dictionary
	for tk in ["attack", "defense", "heal", "weaken", "support"]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 6)
		cols.add_child(col)

		var col_head := Label.new()
		col_head.text = GameSession.tag_short_of(tk)
		col_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		InkUI.apply_label_font(col_head, 12, true, InkUI.SECONDARY)
		col.add_child(col_head)

		var pool: Array = by_tag.get(tk, []) as Array
		if pool.is_empty():
			col.add_child(_make_empty_affix_chip("不可異化"))
		else:
			for p in pool:
				col.add_child(_make_affix_chip(str(p), "pos"))


func _build_depart_board() -> void:
	_depart_hint = Label.new()
	_depart_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(_depart_hint, 11, false, InkUI.SECONDARY)
	_depart_board.add_child(_depart_hint)
	var wipe_warn := Label.new()
	wipe_warn.text = "警示：若隊伍全滅，出征者永久失踪、移出名冊。"
	wipe_warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(wipe_warn, 11, false, InkUI.SACRIFICE)
	_depart_board.add_child(wipe_warn)

	var foot := HBoxContainer.new()
	foot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_theme_constant_override("separation", 12)
	_depart_board.add_child(foot)

	## 左下：站位
	var form_col := VBoxContainer.new()
	form_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_col.size_flags_stretch_ratio = 1.15
	form_col.add_theme_constant_override("separation", 6)
	foot.add_child(form_col)
	var form_title := Label.new()
	form_title.text = "站位（後｜前）"
	InkUI.apply_label_font(form_title, 13, true, InkUI.INK)
	form_col.add_child(form_title)
	_formation_grid = GridContainer.new()
	_formation_grid.columns = 2
	_formation_grid.add_theme_constant_override("h_separation", 6)
	_formation_grid.add_theme_constant_override("v_separation", 6)
	form_col.add_child(_formation_grid)
	for row in range(3):
		for col in range(2):
			var cell := Button.new()
			cell.custom_minimum_size = Vector2(120, 48)
			cell.clip_text = true
			cell.set_meta("col", col)
			cell.set_meta("row", row)
			InkUI.apply_button_font(cell, 11)
			_style_hover_button(cell, InkUI.ALLY_CELL, InkUI.ALLY_BORDER)
			var c := col
			var r := row
			cell.pressed.connect(func() -> void: _on_formation_cell(c, r))
			cell.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
					var occ := _occupant_at(c, r)
					if occ != "":
						_depart_remove(occ)
					cell.get_viewport().set_input_as_handled()
			)
			_formation_grid.add_child(cell)

	## 正下：攜帶物
	var items_col := VBoxContainer.new()
	items_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items_col.size_flags_stretch_ratio = 1.0
	items_col.add_theme_constant_override("separation", 6)
	foot.add_child(items_col)
	var items_title := Label.new()
	items_title.text = "攜帶物品"
	InkUI.apply_label_font(items_title, 13, true, InkUI.INK)
	items_col.add_child(items_title)
	var items_panel := PanelContainer.new()
	items_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	items_panel.custom_minimum_size = Vector2(0, 120)
	items_panel.add_theme_stylebox_override("panel", InkUI.panel_style(InkUI.BG, InkUI.STROKE, 4))
	items_col.add_child(items_panel)
	var items_margin := MarginContainer.new()
	items_margin.add_theme_constant_override("margin_left", 10)
	items_margin.add_theme_constant_override("margin_right", 10)
	items_margin.add_theme_constant_override("margin_top", 8)
	items_margin.add_theme_constant_override("margin_bottom", 8)
	items_panel.add_child(items_margin)
	var items_lbl := Label.new()
	items_lbl.text = "暫無物品可帶。"
	items_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(items_lbl, 12, false, InkUI.MUTED)
	items_margin.add_child(items_lbl)

	## 右下：確認啟程
	var confirm_col := VBoxContainer.new()
	confirm_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_col.size_flags_stretch_ratio = 0.75
	confirm_col.add_theme_constant_override("separation", 8)
	foot.add_child(confirm_col)
	var confirm_spacer := Control.new()
	confirm_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	confirm_col.add_child(confirm_spacer)
	_depart_confirm_btn = Button.new()
	_depart_confirm_btn.text = "確認啟程"
	_depart_confirm_btn.custom_minimum_size = Vector2(0, 48)
	_depart_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InkUI.apply_button_font(_depart_confirm_btn, 15, InkUI.INK)
	_style_hover_button(
		_depart_confirm_btn, InkUI.DUOJI.lightened(0.28), InkUI.DUOJI
	)
	_depart_confirm_btn.pressed.connect(_on_depart_confirm)
	confirm_col.add_child(_depart_confirm_btn)
	var tip := Label.new()
	tip.text = "左鍵選取／再點反選\n右鍵移出隊伍"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(tip, 10, false, InkUI.MUTED)
	confirm_col.add_child(tip)


func _make_landmark_band(title: String, specs: Array, stretch: float) -> VBoxContainer:
	var band := VBoxContainer.new()
	band.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	band.size_flags_vertical = Control.SIZE_EXPAND_FILL
	band.size_flags_stretch_ratio = stretch
	band.add_theme_constant_override("separation", 6)
	var band_lbl := Label.new()
	band_lbl.text = title
	InkUI.apply_label_font(band_lbl, 11, true, InkUI.LANDMARK_BAND_LABEL)
	band.add_child(band_lbl)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	band.add_child(row)
	for spec in specs:
		if not (spec is Dictionary):
			continue
		row.add_child(_make_landmark(spec as Dictionary))
	return band


func _make_landmark(spec: Dictionary) -> PanelContainer:
	var label := str(spec.get("label", ""))
	var kind: int = int(spec.get("kind", PanelKind.ROSTER))
	var hint := str(spec.get("hint", ""))
	var band := str(spec.get("band", "daily"))
	var key := str(spec.get("key", ""))

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	match band:
		"altar":
			panel.custom_minimum_size = InkUI.LANDMARK_MIN_ALTAR
			panel.size_flags_stretch_ratio = 1.7
			panel.add_theme_stylebox_override(
				"panel",
				InkUI.panel_style(InkUI.PANEL, InkUI.DUOJI, 8)
			)
		"depart":
			panel.custom_minimum_size = InkUI.LANDMARK_MIN_DEPART
			panel.size_flags_stretch_ratio = 1.1
			panel.add_theme_stylebox_override(
				"panel",
				InkUI.panel_style(InkUI.PANEL, InkUI.SECONDARY, 6)
			)
		"aftermath":
			panel.custom_minimum_size = InkUI.LANDMARK_MIN_AFTERMATH
			panel.add_theme_stylebox_override(
				"panel",
				InkUI.panel_style(InkUI.PANEL, InkUI.XINMO if kind == PanelKind.CLINIC else InkUI.KARMA, 6)
			)
		_:
			panel.custom_minimum_size = InkUI.LANDMARK_MIN_DAILY
			panel.add_theme_stylebox_override(
				"panel",
				InkUI.panel_style(InkUI.PANEL, InkUI.STROKE, 6)
			)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 8)
	margin.add_child(inner)

	var head := HBoxContainer.new()
	inner.add_child(head)
	var name_l := Label.new()
	name_l.text = label
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_size := 22 if band == "altar" else (18 if band == "depart" else 16)
	InkUI.apply_label_font(name_l, title_size, true, InkUI.INK if band != "altar" else InkUI.DUOJI)
	head.add_child(name_l)
	var badge := Label.new()
	badge.visible = false
	badge.text = "!"
	InkUI.apply_label_font(badge, 12, true, InkUI.LANDMARK_AFTERMATH_BADGE)
	head.add_child(badge)
	if key == "clinic":
		_clinic_badge = badge
		_clinic_panel = panel
	elif key == "cave":
		_cave_badge = badge
		_cave_panel = panel

	var hint_l := Label.new()
	hint_l.text = hint
	hint_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	InkUI.apply_label_font(hint_l, 11, false, InkUI.MUTED)
	inner.add_child(hint_l)

	var btn := Button.new()
	btn.text = "進入" if band != "altar" else "上祭壇"
	btn.size_flags_vertical = Control.SIZE_SHRINK_END
	InkUI.apply_button_font(btn, 13 if band != "altar" else 15)
	if band == "altar":
		btn.add_theme_stylebox_override(
			"normal",
			InkUI.button_style(InkUI.DUOJI.lightened(0.28), InkUI.DUOJI)
		)
	elif band == "depart":
		btn.add_theme_stylebox_override(
			"normal",
			InkUI.button_style(InkUI.UTILITY_BTN, InkUI.UTILITY_BORDER)
		)
	else:
		btn.add_theme_stylebox_override(
			"normal",
			InkUI.button_style(InkUI.DUOJI.lightened(0.5), InkUI.STROKE)
		)
	btn.pressed.connect(func() -> void: open_panel(kind as PanelKind))
	inner.add_child(btn)
	return panel


func _refresh_aftermath_badges() -> void:
	var wounded_n: int = GameSession.list_wounded().size()
	var possessed_n: int = GameSession.list_possessed_return().size()
	if _clinic_badge != null:
		_clinic_badge.visible = wounded_n > 0
		_clinic_badge.text = "%d" % wounded_n if wounded_n > 0 else ""
	if _cave_badge != null:
		_cave_badge.visible = possessed_n > 0
		_cave_badge.text = "%d" % possessed_n if possessed_n > 0 else ""
	if _clinic_panel != null:
		_clinic_panel.modulate = Color(1, 1, 1, 1) if wounded_n > 0 else Color(1, 1, 1, 0.55)
		if wounded_n <= 0:
			_clinic_panel.add_theme_stylebox_override(
				"panel",
				InkUI.panel_style(InkUI.LANDMARK_SOFT_BG, InkUI.LANDMARK_SOFT_BORDER, 6)
			)
		else:
			_clinic_panel.add_theme_stylebox_override(
				"panel",
				InkUI.panel_style(InkUI.PANEL, InkUI.XINMO, 6)
			)
	if _cave_panel != null:
		_cave_panel.modulate = Color(1, 1, 1, 1) if possessed_n > 0 else Color(1, 1, 1, 0.55)
		if possessed_n <= 0:
			_cave_panel.add_theme_stylebox_override(
				"panel",
				InkUI.panel_style(InkUI.LANDMARK_SOFT_BG, InkUI.LANDMARK_SOFT_BORDER, 6)
			)
		else:
			_cave_panel.add_theme_stylebox_override(
				"panel",
				InkUI.panel_style(InkUI.PANEL, InkUI.KARMA, 6)
			)


func _refresh_meta() -> void:
	_meta.text = GameSession.status_line()
	_meta.tooltip_text = GameSession.rumor_tier_tooltip()


func _on_debug_altar_slice_pressed() -> void:
	var r: Dictionary = GameSession.debug_prepare_altar_slice()
	_refresh_meta()
	_refresh_aftermath_badges()
	_show_return_banner(str(r.get("msg", "")))


func _show_return_banner(msg: String) -> void:
	_refresh_meta()
	if msg.strip_edges() == "":
		return
	if _return_overlay == null or _return_body == null:
		return
	_return_body.text = msg
	_return_overlay.visible = true


func _on_return_dismiss() -> void:
	if _return_overlay != null:
		_return_overlay.visible = false
	## 關閉後不再於下次進鎮重彈同一摘要
	GameSession.last_return_summary = ""
	_refresh_meta()


func _close_panel() -> void:
	if _confirm_overlay != null:
		_confirm_overlay.visible = false
	if _lore_overlay != null:
		_lore_overlay.visible = false
	if _seed_overlay != null:
		_seed_overlay.visible = false
	_confirm_kind = ""
	_confirm_payload.clear()
	_lore_on_dismiss = Callable()
	_overlay.visible = false
	_kind = PanelKind.NONE
	_selected_id = ""
	_altar_phase = "gate"
	if _lore_btn != null:
		_lore_btn.visible = false
	_refresh_meta()


func open_panel(kind: PanelKind) -> void:
	if kind != PanelKind.RECRUIT:
		_recruit_pick_index = -1
	_kind = kind
	_selected_id = ""
	_depart_selected.clear()
	_depart_placements.clear()
	_depart_focus_id = ""
	_altar_mode = "duoji"
	_altar_phase = "gate"
	_gaiming_char = ""
	_gaiming_skill = ""
	_gaiming_tag = ""
	_gaiming_skill_name = ""
	_overlay.visible = true
	if _lore_btn != null:
		_lore_btn.visible = kind == PanelKind.ALTAR
	if _card != null:
		if kind == PanelKind.DEPART:
			_card.custom_minimum_size = Vector2(960, 560)
		elif kind == PanelKind.ALTAR:
			_card.custom_minimum_size = Vector2(980, 580)
		else:
			_card.custom_minimum_size = Vector2(900, 520)
	_rebuild_panel()


func _clear_actions() -> void:
	for c in _actions.get_children():
		c.queue_free()


func _add_action(text: String, cb: Callable, style: String = "neutral") -> void:
	var btn := Button.new()
	btn.text = text
	var bg: Color
	var bd: Color
	var fg: Color = InkUI.INK
	match style:
		"duoji":
			bg = InkUI.DUOJI.lightened(0.28)
			bd = InkUI.DUOJI
			fg = InkUI.INK
		"gaiming":
			bg = InkUI.XINMO.lightened(0.42)
			bd = InkUI.XINMO
			fg = InkUI.INK
		"danger":
			bg = InkUI.SACRIFICE_BTN
			bd = InkUI.SACRIFICE_BTN_BORDER
			fg = InkUI.SACRIFICE_BTN_TEXT
		_:
			bg = InkUI.UTILITY_BTN
			bd = InkUI.UTILITY_BORDER
	InkUI.apply_button_font(btn, 13, fg)
	btn.add_theme_stylebox_override("normal", InkUI.button_style(bg, bd))
	btn.pressed.connect(cb)
	_actions.add_child(btn)


func _rebuild_panel() -> void:
	_clear_actions()
	for c in _list.get_children():
		c.queue_free()
	_set_detail_message("點選左側角色查看詳情。")
	var is_depart := _kind == PanelKind.DEPART
	var is_altar := _kind == PanelKind.ALTAR
	var is_recruit := _kind == PanelKind.RECRUIT
	## 啟程：右側顯示友方隊員資訊；底欄另置站位／攜帶／確認
	_detail_scroll.visible = not is_altar
	_depart_board.visible = is_depart
	_altar_board.visible = is_altar
	if _recruit_stock_bar != null:
		_recruit_stock_bar.visible = is_recruit
		if is_recruit:
			_refresh_recruit_stock_bar()
	if _lore_btn != null:
		_lore_btn.visible = is_altar
	if _list_scroll != null:
		## 祭壇首屏不顯示材料；進入奪基／改命後才出列表
		_list_scroll.visible = (not is_altar) or _altar_phase == "work"
	match _kind:
		PanelKind.ROSTER:
			_title.text = "名冊"
			_body.text = "在冊可編隊；下方空位為奪基／殉隊／失踪者（只讀）。"
			_fill_roster_with_memorial()
		PanelKind.CAVE:
			_title.text = "鎮魔窟"
			_body.text = "入魔歸來者關押於此。要奪其道基，請上〔逆命〕祭道壇——不在窟內動手。"
			_fill_roster_list(GameSession.list_possessed_return())
			_add_action("前往祭道壇", func() -> void: open_panel(PanelKind.ALTAR), "duoji")
		PanelKind.CLINIC:
			_title.text = "藥廬"
			_body.text = "重傷休養（靈石 %d）。療傷只救人；奪基／改命請上祭道壇。" % GameSession.heal_cost()
			_fill_roster_list(GameSession.list_wounded())
			_add_action("療傷", _on_heal_pressed)
		PanelKind.RECRUIT:
			_title.text = "招賢棧"
			_fill_recruit_panel()
		PanelKind.DEPART:
			_title.text = "啟程"
			_body.text = "左鍵加入／選取隊員；再點同一人反選。右鍵移出隊伍。下方左欄排站位，確認在右下。"
			_fill_depart_list()
			_refresh_depart_board()
			_refresh_depart_member_info()
		PanelKind.ALTAR:
			_title.text = "祭道壇"
			_fill_altar()
		_:
			pass
	_refresh_meta()
	_refresh_aftermath_badges()


func _clear_detail() -> void:
	while _detail_content.get_child_count() > 0:
		var c: Node = _detail_content.get_child(0)
		_detail_content.remove_child(c)
		c.free()


func _set_detail_message(text: String) -> void:
	_clear_detail()
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(lbl, 12, false, InkUI.SECONDARY)
	_detail_content.add_child(lbl)


func _sync_list_width() -> void:
	## 列寬交給容器撐滿可視區。禁止把「已撐開的寬」寫回最小寬：
	## 改命每次點角色都會重填列表，否則左欄最小寬會一格格變大，把中欄／護道錄向右擠。
	if _list == null:
		return
	_list.custom_minimum_size = Vector2(0, 0)


func _fill_roster_list(entries: Array) -> void:
	_sync_list_width()
	if entries.is_empty():
		var empty := Label.new()
		empty.text = "（空）"
		InkUI.apply_label_font(empty, 13, false, InkUI.MUTED)
		_list.add_child(empty)
		return
	for e in entries:
		if not (e is Dictionary):
			continue
		_list.add_child(_roster_row(e as Dictionary))


func _fill_roster_with_memorial() -> void:
	_sync_list_width()
	var living: Array = GameSession.roster
	if living.is_empty() and GameSession.memorial.is_empty():
		var empty := Label.new()
		empty.text = "（空）"
		InkUI.apply_label_font(empty, 13, false, InkUI.MUTED)
		_list.add_child(empty)
		return
	if not living.is_empty():
		var live_h := Label.new()
		live_h.text = "〔在冊〕"
		InkUI.apply_label_font(live_h, 11, true, InkUI.SECONDARY)
		_list.add_child(live_h)
		for e in living:
			if e is Dictionary:
				_list.add_child(_roster_row(e as Dictionary))
	if not GameSession.memorial.is_empty():
		var mem_h := Label.new()
		mem_h.text = "〔空位〕"
		InkUI.apply_label_font(mem_h, 11, true, InkUI.MUTED)
		_list.add_child(mem_h)
		for m in GameSession.memorial:
			if m is Dictionary:
				_list.add_child(_memorial_row(m as Dictionary))


func _roster_row(e: Dictionary) -> Button:
	var id := str(e.get("id", ""))
	var btn := Button.new()
	var flags: PackedStringArray = PackedStringArray()
	if GameSession.is_anchor_entry(e):
		flags.append("契")
	if bool(e.get("severely_wounded", false)):
		flags.append("傷")
	if bool(e.get("possessed_return", false)):
		flags.append("魔")
	var flag_s := (" · " + "、".join(flags)) if not flags.is_empty() else ""
	## 左側短選單：姓名＋職業／道基短標，細節在右側
	btn.text = "%s\n%s·%s%s" % [
		str(e.get("display_name", id)),
		str(e.get("dao_path", "")),
		str(e.get("innate_dao_base", "？")),
		flag_s,
	]
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.custom_minimum_size = Vector2(0, 44)
	InkUI.apply_button_font(btn, 11)
	var bg := InkUI.BG
	var bd := InkUI.STROKE
	if GameSession.is_anchor_entry(e):
		bd = InkUI.DUOJI
	if _kind == PanelKind.ALTAR and _altar_mode == "gaiming" and id == _gaiming_char:
		bg = InkUI.XINMO.lightened(0.55)
		bd = InkUI.XINMO
	btn.add_theme_stylebox_override("normal", InkUI.button_style(bg, bd))
	btn.pressed.connect(func() -> void: _select_entry(id))
	return btn


func _memorial_row(e: Dictionary) -> Button:
	var id := str(e.get("id", ""))
	var fate := GameSession.fate_label(str(e.get("fate", "")))
	var btn := Button.new()
	var anchor_mark := "契·" if bool(e.get("is_anchor", false)) else ""
	btn.text = "%s%s\n空位·%s·%s" % [
		anchor_mark,
		str(e.get("display_name", id)),
		fate,
		str(e.get("innate_dao_base", "？")),
	]
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.custom_minimum_size = Vector2(0, 44)
	InkUI.apply_button_font(btn, 11, InkUI.MUTED)
	btn.add_theme_stylebox_override(
		"normal",
		InkUI.button_style(InkUI.BG.darkened(0.04), InkUI.MUTED)
	)
	var mem_id := id
	btn.pressed.connect(func() -> void: _show_memorial_detail(mem_id))
	return btn


func _select_entry(id: String) -> void:
	_selected_id = id
	if _kind == PanelKind.DEPART:
		_on_depart_pick(id)
		return
	if _kind == PanelKind.ALTAR and _altar_mode == "duoji":
		_open_duoji_confirm(id)
		return
	if _kind == PanelKind.ALTAR and _altar_mode == "gaiming":
		## 點角直選：技能出現在中欄；不再跳窗確認角色
		_gaiming_char = id
		_gaiming_skill = ""
		_gaiming_tag = ""
		_gaiming_skill_name = ""
		_refresh_altar_gaiming_skills()
		return
	_show_roster_detail(GameSession.find_roster(id))


func _show_memorial_detail(id: String) -> void:
	_selected_id = id
	var e := GameSession.find_memorial(id)
	_clear_detail()
	if e.is_empty():
		_set_detail_message("（空位未記）")
		return
	var name_lbl := Label.new()
	name_lbl.text = str(e.get("display_name", id))
	InkUI.apply_label_font(name_lbl, 18, true, InkUI.MUTED)
	_detail_content.add_child(name_lbl)
	var fate_l := Label.new()
	fate_l.text = "結局：%s%s" % [
		GameSession.fate_label(str(e.get("fate", ""))),
		" · 契" if bool(e.get("is_anchor", false)) else "",
	]
	InkUI.apply_label_font(fate_l, 13, true, InkUI.DUOJI)
	_detail_content.add_child(fate_l)
	var head := Label.new()
	head.text = "%s · 天生「%s」 · 出征 %d · 交戰 %d" % [
		str(e.get("dao_path", "")),
		str(e.get("innate_dao_base", "？")),
		int(e.get("expeditions", 0)),
		int(e.get("battles", 0)),
	]
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(head, 12, false, InkUI.SECONDARY)
	_detail_content.add_child(head)
	var origin := str(e.get("origin_line", ""))
	if origin != "":
		var ol := Label.new()
		ol.text = origin
		ol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		InkUI.apply_label_font(ol, 12, false, InkUI.INK)
		_detail_content.add_child(ol)
	var echo := Label.new()
	echo.text = str(e.get("echo", ""))
	echo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(echo, 12, false, InkUI.MUTED)
	_detail_content.add_child(echo)
	var note := Label.new()
	note.text = "空位不可編隊、不可療傷——只留帳本。"
	InkUI.apply_label_font(note, 11, false, InkUI.MUTED)
	_detail_content.add_child(note)


func _open_duoji_confirm(id: String) -> void:
	var prev: Dictionary = GameSession.preview_duoji_outcome(id)
	if not bool(prev.get("ok", false)):
		_refresh_altar_duoji_detail()
		_altar_body.add_child(_make_rtl_block(str(prev.get("msg", "無法預覽"))))
		return
	_selected_id = id
	_duoji_beat = 1
	_show_duoji_beat(id, prev)


func _show_duoji_beat(id: String, prev: Dictionary) -> void:
	var e := GameSession.find_roster(id)
	var payload := {"id": id, "prev": prev, "beat": _duoji_beat}
	var title := "護道錄 · %s" % _duoji_beat_heading(_duoji_beat)
	var ok_text := "奪其道基" if _duoji_beat >= 3 else "翻頁"
	_show_confirm("duoji", payload, title, "", ok_text, "duoji")
	_build_duoji_beat_ui(e, prev)


func _duoji_beat_heading(beat: int) -> String:
	match beat:
		1:
			return "其人"
		2:
			return "落墨"
		_:
			return "合卷"


func _duoji_is_anchor_special(e: Dictionary) -> bool:
	## 有專稿的錨點（目前：斷金）；其餘錨點／寄居者走模板
	return GameSession.anchor_key_of(e) == "duanjin"


func _duoji_is_duanjin(e: Dictionary) -> bool:
	return _duoji_is_anchor_special(e)


func _duoji_prose_for_beat(beat: int, e: Dictionary, prev: Dictionary) -> String:
	if _duoji_is_anchor_special(e):
		match beat:
			1:
				return _duoji_prose_duanjin_person(e, prev)
			2:
				return _duoji_prose_duanjin_ink(e, prev)
			_:
				return _duoji_prose_duanjin_seal(e, prev)
	match beat:
		1:
			return _duoji_prose_generic_person(e, prev)
		2:
			return _duoji_prose_generic_ink(e, prev)
		_:
			return _duoji_prose_generic_seal(e, prev)


func _duoji_prose_generic_person(e: Dictionary, prev: Dictionary) -> String:
	var name_v := str(prev.get("name", e.get("display_name", "")))
	var dao := str(e.get("dao_path", ""))
	var innate := str(e.get("innate_dao_base", prev.get("dao_base", "？")))
	var origin := str(e.get("origin_line", "")).strip_edges()
	if origin.is_empty():
		if str(e.get("origin", "")) == "recruit" or str(e.get("id", "")).begins_with("recruit_"):
			origin = "求訪那日進棧，簽下名冊。"
		else:
			origin = "編入名冊已久，來由未詳。"
	return (
		"%s，%s修士。\n"
		+ "身內天生一枚「%s」。\n"
		+ "%s"
	) % [name_v, dao, innate, origin]


func _duoji_prose_generic_ink(e: Dictionary, prev: Dictionary) -> String:
	var name_v := str(prev.get("name", e.get("display_name", "")))
	var trips := int(e.get("expeditions", 0))
	var battles := int(e.get("battles", 0))
	var marks: PackedStringArray = PackedStringArray()
	if bool(e.get("severely_wounded", false)):
		marks.append("體殘")
	if bool(e.get("possessed_return", false)):
		marks.append("入魔未淨")
	var mark_s := "、".join(marks) if not marks.is_empty() else "尚可站立"
	var body := ""
	if trips <= 0 and battles <= 0:
		body = "名冊上有名，卻幾乎未出過鎮門。壇上記他：%s。" % mark_s
	elif trips <= 0:
		body = "未隨隊出征，卻已歷 %d 場爭鬥。壇上記他：%s。" % [battles, mark_s]
	else:
		body = "隨隊出征 %d 次，歷 %d 場。壇上記他：%s。" % [trips, battles, mark_s]
	return "落墨記往。\n%s\n護道錄要的不是姓名，是這枚尚未被抽離的道。\n（「%s」靜立。）" % [
		body,
		name_v,
	]


func _duoji_prose_generic_seal(e: Dictionary, prev: Dictionary) -> String:
	var name_v := str(prev.get("name", e.get("display_name", "")))
	var dao_base := str(prev.get("dao_base", e.get("innate_dao_base", "")))
	var already := not bool(prev.get("gain_unlock", false))
	var quality := str(prev.get("quality", ""))
	var outcome := (
		"卷上早已有「%s」。再奪只餘道種（%s），道基不再新錄。"
		% [dao_base, quality]
		if already
		else "護道錄將新錄「%s」，並結成道種（%s）。" % [dao_base, quality]
	)
	return (
		"合卷。\n"
		+ "肉身記作飛升，元靈稱作解脫——實際上是抽空。\n"
		+ "%s\n"
		+ "「%s」再不歸鎮。流言會漲。\n"
		+ "他喉間似有未散的掙扎。你聽得見，也可以當沒聽見。"
	) % [outcome, name_v]


func _duoji_prose_duanjin_person(e: Dictionary, prev: Dictionary) -> String:
	var innate := str(e.get("innate_dao_base", prev.get("dao_base", "劍心")))
	return (
		"斷金，劍修。\n"
		+ "身內天生一枚「%s」。\n"
		+ "魔窟救回，與棄徒同住於鎮。"
	) % innate


func _duoji_prose_duanjin_ink(_e: Dictionary, _prev: Dictionary) -> String:
	return (
		"落墨記往。\n"
		+ "同出魔窟一場；鎮內共處數日。\n"
		+ "他傷未癒，卻仍肯立於你側。\n"
		+ "（斷金未言，目光卻始終落在祭壇上。）"
	)


func _duoji_prose_duanjin_seal(e: Dictionary, prev: Dictionary) -> String:
	var dao_base := str(prev.get("dao_base", e.get("innate_dao_base", "劍心")))
	var already := not bool(prev.get("gain_unlock", false))
	var quality := str(prev.get("quality", ""))
	var unlock_line := (
		"卷上舊痕再染，只餘道種（%s）。" % quality
		if already
		else "護道錄新錄「%s」，道種入庫（%s）。" % [dao_base, quality]
	)
	return (
		"合卷。\n"
		+ "肉身記作飛升，元靈稱作解脫——實際上是抽空。\n"
		+ "%s\n"
		+ "斷金再不歸鎮。鎮上會多一句說不清的閒話。\n"
		+ "他喉間似有未散的掙扎。你聽得見，也可以當沒聽見。"
	) % unlock_line


func _duoji_status_bark(e: Dictionary) -> String:
	## 立繪旁短句；隨合卷加深
	if _duoji_beat >= 3:
		if _duoji_is_duanjin(e):
			return "他喉間似有未散的掙扎。"
		return "合卷之前，仍可作罷。"
	if _duoji_beat >= 2:
		if _duoji_is_duanjin(e):
			return "目光落在祭壇上，未言。"
		return "靜立。落墨已開始。"
	if bool(e.get("possessed_return", false)) and bool(e.get("severely_wounded", false)):
		return "他眼白裡還有魔氣，傷口卻已不再流血——像提前空了一半。"
	if bool(e.get("possessed_return", false)):
		return "入魔歸來者站在壇前，呼吸與壇火不同步。"
	if bool(e.get("severely_wounded", false)):
		return "重傷未癒。他靠著石階，仍被迫抬頭看你。"
	return "他沒有求饒，也沒有答應。只是等落筆。"


func _build_duoji_beat_ui(e: Dictionary, prev: Dictionary) -> void:
	## 同頁累積：翻頁追加段落，不換頁清空
	_clear_confirm_content()
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 14)
	_confirm_content.add_child(row)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.size_flags_stretch_ratio = 1.35
	text_col.add_theme_constant_override("separation", 10)
	row.add_child(text_col)

	var max_beat: int = clampi(_duoji_beat, 1, 3)
	for b in range(1, max_beat + 1):
		var is_current := b == max_beat
		var head := Label.new()
		head.text = "· %s" % _duoji_beat_heading(b)
		InkUI.apply_label_font(
			head,
			12,
			true,
			InkUI.INK if is_current else InkUI.MUTED
		)
		text_col.add_child(head)
		var rtl := RichTextLabel.new()
		rtl.bbcode_enabled = true
		rtl.fit_content = true
		rtl.scroll_active = false
		rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rtl.custom_minimum_size = Vector2(300, 0)
		var body := _duoji_prose_for_beat(b, e, prev)
		if is_current:
			InkUI.apply_richtext_font(rtl, 13, InkUI.INK)
			rtl.text = body
		else:
			InkUI.apply_richtext_font(rtl, 12, InkUI.MUTED)
			rtl.text = "[color=#%s]%s[/color]" % [InkUI.MUTED.to_html(false), body]
		text_col.add_child(rtl)

	row.add_child(_make_duoji_portrait(e, prev))


func _make_duoji_portrait(e: Dictionary, prev: Dictionary) -> PanelContainer:
	_duoji_portrait = PanelContainer.new()
	_duoji_portrait.custom_minimum_size = Vector2(168, 260)
	_duoji_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_duoji_portrait.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(0.72, 0.70, 0.64, 0.65), InkUI.DUOJI, 4)
	)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 12)
	m.add_theme_constant_override("margin_bottom", 12)
	_duoji_portrait.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	var art := Label.new()
	art.text = "立繪"
	art.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(art, 11, false, InkUI.MUTED)
	v.add_child(art)
	_duoji_portrait_title = Label.new()
	_duoji_portrait_title.text = str(prev.get("name", e.get("display_name", "")))
	_duoji_portrait_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_duoji_portrait_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(_duoji_portrait_title, 16, true, InkUI.INK)
	v.add_child(_duoji_portrait_title)
	_duoji_portrait_sub = Label.new()
	_duoji_portrait_sub.text = "%s\n天生「%s」" % [
		str(e.get("dao_path", "")),
		str(e.get("innate_dao_base", prev.get("dao_base", "？"))),
	]
	_duoji_portrait_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_duoji_portrait_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(_duoji_portrait_sub, 11, false, InkUI.SECONDARY)
	v.add_child(_duoji_portrait_sub)
	_duoji_portrait_bark = Label.new()
	_duoji_portrait_bark.text = _duoji_status_bark(e)
	_duoji_portrait_bark.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(_duoji_portrait_bark, 11, false, InkUI.MUTED)
	v.add_child(_duoji_portrait_bark)
	_duoji_portrait.modulate = Color(1, 1, 1, 1)
	return _duoji_portrait


func _open_gaiming_skill_confirm(sid: String, tag_key: String, sname: String) -> void:
	_gaiming_skill = sid
	_gaiming_tag = tag_key
	_gaiming_skill_name = sname
	_ensure_gaiming_pick_base()
	var diff: Dictionary = GameSession.preview_skill_gaiming_diff(
		_gaiming_char, sid, tag_key, _gaiming_pick_base
	)
	if not bool(diff.get("ok", false)):
		_refresh_altar_gaiming_skills()
		return
	var already := bool(diff.get("already", false))
	var ok_label := "已知悉" if already else "確認異化"
	_show_confirm(
		"gaiming_skill",
		{"skill_id": sid, "tag": tag_key, "name": sname, "already": already},
		"確認異化 · %s" % str(diff.get("skill_name", sname)),
		"",
		ok_label,
		"gaiming"
	)
	_build_gaiming_skill_compare(diff)
	_refresh_gaiming_confirm_ok_state(already)


func _refresh_gaiming_confirm_ok_state(already: bool) -> void:
	## 無道種→灰鈕不可按；靈石不足→可看但懸停提示；未解鎖基機制上不會進此窗
	if _confirm_ok_btn == null:
		return
	if already:
		_confirm_ok_btn.disabled = false
		_confirm_ok_btn.tooltip_text = ""
		return
	var stone_need := GameSession.GAIMING_STONE_COST
	var seed_need := GameSession.GAIMING_SEED_COST
	var stones_ok := GameSession.spirit_stones >= stone_need
	var seeds_ok := GameSession.dao_seeds.size() >= seed_need
	if not seeds_ok:
		_confirm_ok_btn.disabled = true
		_confirm_ok_btn.tooltip_text = "沒有道種，無法確認異化。"
		_confirm_ok_btn.add_theme_stylebox_override(
			"disabled",
			InkUI.button_style(InkUI.UTILITY_DISABLED, InkUI.UTILITY_DISABLED_BORDER)
		)
		return
	if not stones_ok:
		_confirm_ok_btn.disabled = true
		_confirm_ok_btn.tooltip_text = "不夠靈石（需 %d，現有 %d）。" % [
			stone_need, GameSession.spirit_stones,
		]
		_confirm_ok_btn.add_theme_stylebox_override(
			"disabled",
			InkUI.button_style(InkUI.UTILITY_DISABLED, InkUI.UTILITY_DISABLED_BORDER)
		)
		return
	_confirm_ok_btn.disabled = false
	_confirm_ok_btn.tooltip_text = ""


func _build_gaiming_skill_compare(diff: Dictionary) -> void:
	## 去重：左一句現況／右一句異化後；詞條框＋費用單行
	_clear_confirm_content()
	var already := bool(diff.get("already", false))
	var bf: Dictionary = diff.get("before_fields", {}) as Dictionary

	var compare := HBoxContainer.new()
	compare.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	compare.add_theme_constant_override("separation", 12)
	_confirm_content.add_child(compare)

	var left := _make_section_shell("現況")
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	compare.add_child(left)
	var left_body: VBoxContainer = left.get_meta("body") as VBoxContainer
	var left_line := Label.new()
	left_line.text = "%s（%s）· %s · 心魔代價 %d" % [
		str(bf.get("skill_name", "")),
		str(bf.get("tag_label", "")),
		str(bf.get("power_line", "")),
		int(bf.get("heart_demon", 0)),
	]
	left_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(left_line, 12, false, InkUI.INK)
	left_body.add_child(left_line)

	var right := _make_section_shell(
		"異化後 · 已刻入" if already else "異化後 · %s" % str(diff.get("dao_base", ""))
	)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	compare.add_child(right)
	var right_body: VBoxContainer = right.get_meta("body") as VBoxContainer
	var neg_name := str(diff.get("negative", ""))
	var pos_list: Array = diff.get("positives", []) as Array
	var pos_names: PackedStringArray = PackedStringArray()
	for entry in pos_list:
		if entry is Dictionary:
			pos_names.append(str((entry as Dictionary).get("name", "")))
	var right_line := Label.new()
	if already and not pos_names.is_empty():
		right_line.text = "「%s」＋「%s」" % [neg_name, pos_names[0]]
	else:
		right_line.text = "必帶「%s」；自〔%s〕抽一" % [
			neg_name if neg_name != "" else "—",
			"、".join(pos_names) if not pos_names.is_empty() else "無",
		]
	right_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(right_line, 12, false, InkUI.INK)
	right_body.add_child(right_line)

	if neg_name != "":
		right_body.add_child(
			_make_affix_chance_block(neg_name, "neg", float(diff.get("negative_chance", 1.0)))
		)
	if not pos_list.is_empty():
		var pos_row := HBoxContainer.new()
		pos_row.add_theme_constant_override("separation", 6)
		right_body.add_child(pos_row)
		for entry in pos_list:
			if entry is Dictionary:
				var en: Dictionary = entry
				pos_row.add_child(
					_make_affix_chance_block(
						str(en.get("name", "")), "pos", float(en.get("chance", 0.0))
					)
				)

	var cost := Label.new()
	if already:
		cost.text = "費用：已異化，不再扣費。"
	else:
		cost.text = "費用：靈石 %d ＋ 道種 %d · 道基「%s」（不可撤銷）" % [
			int(diff.get("stone_cost", 0)),
			int(diff.get("seed_cost", 0)),
			str(diff.get("dao_base", _gaiming_pick_base)),
		]
	cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(cost, 12, true, InkUI.SECONDARY)
	_confirm_content.add_child(cost)
	if not already:
		_confirm_content.add_child(_make_gaiming_confirm_seed_block())


func _show_confirm(
	kind: String,
	payload: Dictionary,
	title: String,
	body_bbcode: String,
	ok_text: String,
	ok_style: String
) -> void:
	_confirm_kind = kind
	_confirm_payload = payload
	_confirm_title.text = title
	_clear_confirm_content()
	_confirm_add_bbcode(body_bbcode)
	_confirm_ok_btn.text = ok_text
	match ok_style:
		"danger":
			## 保留分支但不給奪基用（奪基必須 duoji 色，禁止與獻祭同色）
			InkUI.apply_button_font(_confirm_ok_btn, 14, InkUI.SACRIFICE_BTN_TEXT)
			_confirm_ok_btn.add_theme_stylebox_override(
				"normal",
				InkUI.button_style(InkUI.SACRIFICE_BTN, InkUI.SACRIFICE_BTN_BORDER)
			)
		"gaiming":
			InkUI.apply_button_font(_confirm_ok_btn, 14, InkUI.INK)
			_confirm_ok_btn.add_theme_stylebox_override(
				"normal",
				InkUI.button_style(InkUI.XINMO.lightened(0.35), InkUI.XINMO)
			)
		_:
			## duoji 與預設：奪基色（禁止走 danger／獻祭紅）
			InkUI.apply_button_font(_confirm_ok_btn, 14, InkUI.INK)
			_confirm_ok_btn.add_theme_stylebox_override(
				"normal",
				InkUI.button_style(InkUI.DUOJI.lightened(0.22), InkUI.DUOJI)
			)
	_confirm_overlay.visible = true


func _on_confirm_cancel() -> void:
	_confirm_overlay.visible = false
	_confirm_kind = ""
	_confirm_payload.clear()
	_duoji_beat = 0
	if _kind == PanelKind.ALTAR and _altar_mode == "duoji":
		_selected_id = ""
		_refresh_altar_duoji_detail()
	elif _kind == PanelKind.ALTAR and _altar_mode == "gaiming":
		## 取消選角／選技：不寫入
		if _gaiming_char != "" and _gaiming_skill != "":
			_gaiming_skill = ""
			_gaiming_tag = ""
			_gaiming_skill_name = ""
		_refresh_altar_gaiming_skills()


func _on_confirm_ok() -> void:
	var kind := _confirm_kind
	var payload: Dictionary = _confirm_payload.duplicate(true)
	match kind:
		"duoji":
			var beat := int(payload.get("beat", _duoji_beat))
			var id := str(payload.get("id", ""))
			var prev: Dictionary = payload.get("prev", {}) as Dictionary
			if beat < 3:
				_duoji_beat = beat + 1
				_show_duoji_beat(id, prev)
				return
			## 合卷：先落筆，再墨褪立繪；overlay 暫留
			_confirm_kind = ""
			_confirm_payload.clear()
			_duoji_beat = 0
			_confirm_ok_btn.disabled = true
			var name_gone := str(prev.get("name", id))
			var r: Dictionary = GameSession.try_duoji(id)
			_selected_id = ""
			_play_duoji_ink_fade(r, name_gone)
		"gaiming_skill":
			_confirm_overlay.visible = false
			_confirm_kind = ""
			_confirm_payload.clear()
			if bool(payload.get("already", false)):
				_refresh_altar_gaiming_skills()
				return
			_gaiming_skill = str(payload.get("skill_id", ""))
			_gaiming_tag = str(payload.get("tag", ""))
			_gaiming_skill_name = str(payload.get("name", ""))
			var char_id := _gaiming_char
			_ensure_gaiming_pick_base()
			var r2: Dictionary = GameSession.try_gaiming(
				char_id,
				_gaiming_skill,
				_gaiming_tag,
				_gaiming_pick_base,
				_gaiming_seed_index
			)
			var skill_label := _gaiming_skill_name
			var dao_used := str(r2.get("dao_base", GameSession.default_gaiming_dao_base()))
			_gaiming_skill = ""
			_gaiming_tag = ""
			_gaiming_skill_name = ""
			## 完成後停在改命工作區
			_altar_phase = "work"
			_altar_mode = "gaiming"
			_refresh_meta()
			_refresh_altar_gaiming_skills()
			var char_e := GameSession.find_roster(char_id)
			var char_name := str(char_e.get("display_name", char_id))
			var flavor := (
				"護道錄青光浮現，%s 獲得了「%s」的力量。\n"
				+ "「%s」已不可磨去。"
			) % [char_name, dao_used, skill_label]
			if not bool(r2.get("ok", false)):
				flavor = str(r2.get("msg", "改命未成。"))
			## 完成回聲≠殘頁跳窗
			_show_lore_popup(
				"gaiming_done_%s_%s" % [char_id, skill_label],
				"改命落筆",
				flavor,
				Callable(),
				false
			)
		"depart":
			_confirm_overlay.visible = false
			_confirm_kind = ""
			_confirm_payload.clear()
			var placements: Dictionary = payload.get("placements", {}) as Dictionary
			var pack: Dictionary = GameSession.pack_outbound(
				_depart_selected.duplicate(), placements, []
			)
			if not bool(pack.get("ok", false)):
				_depart_hint.text = str(pack.get("msg", "無法啟程"))
				return
			GameSession.begin_expedition_scene()
		_:
			_confirm_overlay.visible = false
			_confirm_kind = ""
			_confirm_payload.clear()


func _play_duoji_ink_fade(result: Dictionary, material_name: String) -> void:
	_refresh_meta()
	var unlocked := bool(result.get("unlocked", false))
	var base := str(result.get("dao_base", ""))
	var quality := str(result.get("quality", ""))
	## 立繪旁白改為退去瞬間
	if _duoji_portrait_bark != null:
		_duoji_portrait_bark.text = "墨色漫過眉眼。姓名先糊，接著是人。"
	if _duoji_portrait_title != null:
		InkUI.apply_label_font(_duoji_portrait_title, 16, true, InkUI.DUOJI.darkened(0.2))

	var portrait := _duoji_portrait
	var tw := create_tween()
	if portrait != null and is_instance_valid(portrait):
		## 墨褪：先壓暗再透明，如墨跡被水化開
		tw.tween_property(portrait, "modulate", Color(0.12, 0.14, 0.13, 0.85), 0.35)
		tw.tween_property(portrait, "modulate", Color(0.08, 0.1, 0.09, 0.0), 0.55)
	else:
		tw.tween_interval(0.2)
	tw.tween_callback(func() -> void:
		if _confirm_overlay != null:
			_confirm_overlay.visible = false
		if _confirm_ok_btn != null:
			_confirm_ok_btn.disabled = false
		## 回壇前；新道基延遲 0.2s 再墨寫浮現
		_altar_phase = "gate"
		_altar_mode = ""
		if unlocked and base != "":
			_defer_hudaolu_base = base
		else:
			_defer_hudaolu_base = ""
		_rebuild_panel()
		_refresh_aftermath_badges()
		var echo := "「%s」化散。" % material_name
		if unlocked:
			echo += " 墨將落於護道錄……"
		else:
			echo += " 道種入庫（%s）。" % quality
		echo += " 流言 %d。" % GameSession.rumor
		if _echo_label != null:
			_echo_label.text = echo
		if _echo_overlay != null:
			_echo_overlay.visible = true
			_echo_overlay.modulate = Color(1, 1, 1, 1)
			var tw2 := create_tween()
			tw2.tween_interval(2.2) ## 奪基完成回聲：略加長可讀
			tw2.tween_property(_echo_overlay, "modulate:a", 0.0, 0.55)
			tw2.tween_callback(func() -> void:
				if _echo_overlay != null:
					_echo_overlay.visible = false
					_echo_overlay.modulate = Color(1, 1, 1, 1)
			)
		if unlocked and base != "":
			var tw_ink := create_tween()
			tw_ink.tween_interval(0.2)
			tw_ink.tween_callback(func() -> void:
				_defer_hudaolu_base = ""
				_refresh_hudaolu_panel(base)
				if _echo_label != null:
					_echo_label.text = "「%s」化散。「%s」浮於護道錄。流言 %d。" % [
						material_name, base, GameSession.rumor,
					]
			)
	)


func _on_depart_pick(id: String) -> void:
	## 左鍵：未入隊→加入並選取；已選取→反選；入隊未選取→改為選取
	if _depart_selected.has(id):
		if _depart_focus_id == id:
			_depart_focus_id = ""
		else:
			_depart_focus_id = id
	else:
		if _depart_selected.size() >= GameSession.DEPART_MAX_MEMBERS:
			_depart_hint.text = "出征至多 %d 人。" % GameSession.DEPART_MAX_MEMBERS
			return
		_depart_selected.append(id)
		_auto_place(id)
		_depart_focus_id = id
	_fill_depart_list()
	_refresh_depart_board()
	_refresh_depart_member_info()


func _depart_remove(id: String) -> void:
	## 右鍵：移出出征隊伍
	if not _depart_selected.has(id):
		return
	_depart_selected.erase(id)
	_depart_placements.erase(id)
	if _depart_focus_id == id:
		_depart_focus_id = ""
	_fill_depart_list()
	_refresh_depart_board()
	_refresh_depart_member_info()
	if _depart_hint != null:
		_depart_hint.text = "已移出隊伍。"


func _refresh_depart_member_info() -> void:
	## 右側友方欄：顯示當前選取隊員資訊
	if _kind != PanelKind.DEPART:
		return
	if _depart_focus_id == "":
		_set_detail_message(
			"友方資訊\n\n左鍵點左側可出征者加入隊伍並選取；再點同一人可反選。\n右鍵移出隊伍。\n選取後可在左下站位格安排落點。"
		)
		return
	_show_roster_detail(GameSession.find_roster(_depart_focus_id))


func _auto_place(id: String) -> void:
	if _depart_placements.has(id):
		return
	var e := GameSession.find_roster(id)
	var prefer: Array = [
		[int(e.get("col", 1)), int(e.get("row", 1))],
		[1, 1], [1, 2], [0, 1], [1, 0], [0, 0], [0, 2],
	]
	for slot in prefer:
		var col: int = int(slot[0])
		var row: int = int(slot[1])
		if _occupant_at(col, row) == "":
			_depart_placements[id] = {"col": col, "row": row}
			return
	# 理論上 6 格夠 3 人
	_depart_placements[id] = {"col": 0, "row": 0}


func _occupant_at(col: int, row: int) -> String:
	for id in _depart_placements.keys():
		var p: Dictionary = _depart_placements[id]
		if int(p.get("col", -1)) == col and int(p.get("row", -1)) == row:
			return str(id)
	return ""


func _on_formation_cell(col: int, row: int) -> void:
	## 左鍵：無選取時點格上隊員→選取；有選取時落位（佔格則互換）
	var occ := _occupant_at(col, row)
	if _depart_focus_id == "":
		if occ != "":
			_depart_focus_id = occ
			_fill_depart_list()
			_refresh_depart_board()
			_refresh_depart_member_info()
		else:
			_depart_hint.text = "先左鍵選取隊員，再點空格落位。"
		return
	if not _depart_selected.has(_depart_focus_id):
		_depart_focus_id = ""
		_refresh_depart_board()
		_refresh_depart_member_info()
		return
	if occ != "" and occ != _depart_focus_id:
		var old: Dictionary = _depart_placements.get(_depart_focus_id, {"col": 0, "row": 0})
		_depart_placements[occ] = {"col": int(old.get("col", 0)), "row": int(old.get("row", 0))}
	_depart_placements[_depart_focus_id] = {"col": col, "row": row}
	_refresh_depart_board()
	_refresh_depart_member_info()


func _show_roster_detail(e: Dictionary) -> void:
	_clear_detail()
	if e.is_empty():
		_set_detail_message("（未選）")
		return

	## 左欄文＋血／心魔（右緣止於立繪左，中留空隙）；立繪同行上移
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 10)
	_detail_content.add_child(main)

	var head_row := HBoxContainer.new()
	head_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_theme_constant_override("separation", 18) ## 血槽／立繪之間留空，勿近貼
	main.add_child(head_row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_stretch_ratio = 1.0
	info.add_theme_constant_override("separation", 6)
	head_row.add_child(info)

	var name_lbl := Label.new()
	name_lbl.text = str(e.get("display_name", ""))
	InkUI.apply_label_font(name_lbl, 18, true, InkUI.INK)
	info.add_child(name_lbl)

	var alts: Dictionary = e.get("skill_alterations", {}) as Dictionary
	var innate := str(e.get("innate_dao_base", "？"))
	var status_bits: PackedStringArray = PackedStringArray()
	if bool(e.get("severely_wounded", false)):
		status_bits.append("重傷")
	if bool(e.get("possessed_return", false)):
		status_bits.append("入魔歸來")
	info.add_child(_make_roster_innate_head_row(
		str(e.get("dao_path", "")),
		innate,
		alts.size(),
		status_bits
	))
	var origin_line := str(e.get("origin_line", e.get("origin", "")))
	if origin_line != "":
		var ol := Label.new()
		ol.text = origin_line
		ol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		InkUI.apply_label_font(ol, 11, false, InkUI.MUTED)
		info.add_child(ol)
	var trip := Label.new()
	trip.text = "出征 %d · 交戰 %d" % [
		int(e.get("expeditions", 0)),
		int(e.get("battles", 0)),
	]
	InkUI.apply_label_font(trip, 11, false, InkUI.MUTED)
	info.add_child(trip)

	## 血／心魔放左欄：寬度＝文案欄，右緣對齊立繪左側（加 separation 空隙）
	info.add_child(_make_stat_bar(
		"血量",
		int(e.get("hp", 0)),
		maxi(1, int(e.get("max_hp", 1))),
		InkUI.HP_FILL,
		InkUI.HP_TRACK
	))
	info.add_child(_make_stat_bar(
		"心魔",
		int(e.get("heart_demon", 0)),
		maxi(1, int(e.get("max_heart_demon", 100))),
		InkUI.XINMO_HIGH,
		InkUI.XINMO_TRACK
	))

	head_row.add_child(_make_roster_portrait_block(e))

	main.add_child(_make_roster_attr_grid(e))

	var skill_sec := _make_section_shell("技能")
	main.add_child(skill_sec)
	var skill_body: VBoxContainer = skill_sec.get_meta("body") as VBoxContainer
	var dao_path := str(e.get("dao_path", ""))
	var summaries: Array = BattleState.skill_summaries_for_dao(dao_path)
	if summaries.is_empty():
		var empty_sk := Label.new()
		empty_sk.text = "（無技能資料）"
		InkUI.apply_label_font(empty_sk, 11, false, InkUI.MUTED)
		skill_body.add_child(empty_sk)
	else:
		for s in summaries:
			if not (s is Dictionary):
				continue
			skill_body.add_child(_make_roster_skill_card(e, s as Dictionary, alts))


func _make_roster_portrait_block(e: Dictionary) -> PanelContainer:
	var art := PanelContainer.new()
	art.custom_minimum_size = Vector2(120, 168)
	art.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	art.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(0.78, 0.76, 0.70, 0.55), InkUI.STROKE, 4)
	)
	var art_m := MarginContainer.new()
	art_m.add_theme_constant_override("margin_left", 8)
	art_m.add_theme_constant_override("margin_right", 8)
	art_m.add_theme_constant_override("margin_top", 8)
	art_m.add_theme_constant_override("margin_bottom", 8)
	art.add_child(art_m)
	var art_v := VBoxContainer.new()
	art_v.alignment = BoxContainer.ALIGNMENT_CENTER
	art_m.add_child(art_v)
	var art_title := Label.new()
	art_title.text = "立繪佔位"
	art_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(art_title, 11, true, InkUI.MUTED)
	art_v.add_child(art_title)
	var art_name := Label.new()
	art_name.text = str(e.get("display_name", ""))
	art_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(art_name, 14, true, InkUI.INK)
	art_v.add_child(art_name)
	return art


## 心魔槽下：4 列 × 2 行；受道基影響者以奪基／獻祭色示正負。
func _make_roster_attr_grid(e: Dictionary) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	var deltas: Dictionary = GameSession.innate_passive_deltas(
		str(e.get("innate_dao_base", ""))
	)
	var cells: Array = [
		{"key": "level", "icon": "級", "label": "等級", "text": "%d" % int(e.get("level", 1))},
		{
			"key": "attack_power",
			"icon": "攻",
			"label": "攻擊",
			"text": "%d" % int(e.get("attack_power", 0)),
		},
		{"key": "defense", "icon": "防", "label": "防禦", "text": "%d" % int(e.get("defense", 0))},
		{"key": "speed", "icon": "速", "label": "速度", "text": "%d" % int(e.get("speed", 0))},
		{
			"key": "dodge_chance",
			"icon": "閃",
			"label": "閃避",
			"text": "%.0f%%" % (float(e.get("dodge_chance", 0.0)) * 100.0),
		},
		{
			"key": "crit_chance",
			"icon": "會",
			"label": "會心",
			"text": "%.0f%%" % (float(e.get("crit_chance", 0.0)) * 100.0),
		},
		{
			"key": "crit_multiplier",
			"icon": "傷",
			"label": "會傷",
			"text": "×%.2f" % float(e.get("crit_multiplier", 1.5)),
		},
		{
			"key": "max_hp",
			"icon": "體",
			"label": "體魄",
			"text": "%d" % int(e.get("max_hp", 0)),
		},
	]
	for c in cells:
		if not (c is Dictionary):
			continue
		var key := str(c.get("key", ""))
		var tint := InkUI.INK
		if deltas.has(key):
			var d := float(deltas[key])
			if d > 0.0:
				tint = InkUI.DUOJI
			elif d < 0.0:
				tint = InkUI.SACRIFICE
		grid.add_child(_make_roster_attr_cell(
			str(c.get("icon", "")),
			str(c.get("label", "")),
			str(c.get("text", "")),
			tint
		))
	return grid


func _make_roster_attr_cell(
	icon_glyph: String,
	label: String,
	value: String,
	value_color: Color
) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 4)
	var icon := PanelContainer.new()
	icon.custom_minimum_size = Vector2(22, 22)
	icon.tooltip_text = label
	icon.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(0.72, 0.70, 0.64, 0.85), InkUI.STROKE, 3)
	)
	var glyph := Label.new()
	glyph.text = icon_glyph
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	InkUI.apply_label_font(glyph, 10, true, InkUI.SECONDARY)
	icon.add_child(glyph)
	row.add_child(icon)
	var val := Label.new()
	val.text = value
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InkUI.apply_label_font(val, 11, false, value_color)
	row.add_child(val)
	return row


## 職業 · 天生「基」 · 槽；LinkButton 點按跳窗（勿用 RTL：HBox 會塌成豎線）。
func _make_roster_innate_head_row(
	dao_path: String,
	innate: String,
	alt_count: int,
	status_bits: PackedStringArray
) -> HBoxContainer:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 0)

	var pre := Label.new()
	pre.text = "%s · " % dao_path
	InkUI.apply_label_font(pre, 12, false, InkUI.SECONDARY)
	head.add_child(pre)

	var innate_btn := LinkButton.new()
	innate_btn.text = "天生「%s」" % innate
	innate_btn.underline = LinkButton.UNDERLINE_MODE_ALWAYS
	innate_btn.tooltip_text = "點按查看道基說明"
	innate_btn.add_theme_color_override("font_color", InkUI.DUOJI)
	innate_btn.add_theme_color_override("font_hover_color", InkUI.DUOJI.lightened(0.15))
	innate_btn.add_theme_color_override("font_pressed_color", InkUI.DUOJI.darkened(0.1))
	InkUI.apply_label_font(innate_btn, 12, false, InkUI.DUOJI)
	var cap_base := innate
	innate_btn.pressed.connect(func() -> void:
		_open_innate_passive_popup(cap_base)
	)
	head.add_child(innate_btn)

	var post := Label.new()
	var status_s := (" · " + "、".join(status_bits)) if not status_bits.is_empty() else ""
	post.text = " · 異化槽 %d/%d%s" % [alt_count, ALTERATION_SLOTS_UI, status_s]
	InkUI.apply_label_font(post, 12, false, InkUI.SECONDARY)
	head.add_child(post)
	return head


func _open_innate_passive_popup(base: String) -> void:
	var passive: Dictionary = GameSession.innate_passive_info(base)
	var body := "%s\n\n%s\n%s\n%s" % [
		str(passive.get("title", base)),
		str(passive.get("summary", "")),
		str(passive.get("numbers", "")),
		str(passive.get("growth", "")),
	]
	_show_lore_popup("innate_" + base, "天生「%s」" % base, body, Callable(), false)


func _make_detail_section(title: String, lines: Array) -> PanelContainer:
	var shell := _make_section_shell(title)
	var body: VBoxContainer = shell.get_meta("body") as VBoxContainer
	for line in lines:
		var t := str(line)
		if t == "":
			continue
		var lbl := Label.new()
		lbl.text = t
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		InkUI.apply_label_font(lbl, 12, false, InkUI.INK)
		body.add_child(lbl)
	return shell


func _make_section_shell(title: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(InkUI.BG.r, InkUI.BG.g, InkUI.BG.b, 0.4), InkUI.STROKE, 4)
	)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	m.add_child(v)
	var h := Label.new()
	h.text = title
	InkUI.apply_label_font(h, 12, true, InkUI.SECONDARY)
	v.add_child(h)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	v.add_child(body)
	panel.set_meta("body", body)
	return panel


func _make_stat_bar(
	label: String,
	cur: int,
	mx: int,
	fill: Color,
	track: Color
) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var row := HBoxContainer.new()
	box.add_child(row)
	var name_lbl := Label.new()
	name_lbl.text = label
	name_lbl.custom_minimum_size = Vector2(36, 0)
	InkUI.apply_label_font(name_lbl, 11, true, InkUI.SECONDARY)
	row.add_child(name_lbl)
	var num := Label.new()
	num.text = "%d / %d" % [cur, mx]
	num.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	InkUI.apply_label_font(num, 11, false, InkUI.INK)
	row.add_child(num)
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = mx
	bar.value = clampi(cur, 0, mx)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 12) ## 名冊血／心魔略壓矮
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := StyleBoxFlat.new()
	bg.bg_color = track
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	box.add_child(bar)
	return box


func _make_affix_explain_row(affix_name: String, kind: String) -> HBoxContainer:
	## 左：詞題佔位；右：解釋（不再重複「詞：」前綴）
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	var chip := _make_affix_chip(affix_name, kind)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.custom_minimum_size = Vector2(64, 28)
	row.add_child(chip)
	var info := GameSession.affix_info(affix_name)
	var expl := Label.new()
	expl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	expl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var summary := str(info.get("summary", "")).strip_edges()
	var numbers := str(info.get("numbers", "")).strip_edges()
	if numbers != "" and numbers != "—":
		expl.text = "%s（%s）" % [summary, numbers]
	else:
		expl.text = summary if summary != "" else "—"
	InkUI.apply_label_font(expl, 11, false, InkUI.INK)
	row.add_child(expl)
	return row


func _make_roster_skill_card(entry: Dictionary, summary: Dictionary, alts: Dictionary) -> PanelContainer:
	var sid := str(summary.get("id", ""))
	var sname := str(summary.get("name", sid))
	var tag_label := str(summary.get("tag_label", ""))
	var altered := alts.has(sid)
	var alt: Dictionary = alts[sid] as Dictionary if altered else {}
	var border := InkUI.XINMO if altered else InkUI.STROKE
	var bg := (
		Color(InkUI.XINMO.r, InkUI.XINMO.g, InkUI.XINMO.b, 0.10)
		if altered
		else Color(InkUI.PANEL.r, InkUI.PANEL.g, InkUI.PANEL.b, 0.7)
	)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", InkUI.panel_style(bg, border, 4))
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 8)
	m.add_theme_constant_override("margin_right", 8)
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_bottom", 6)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	m.add_child(v)

	var sk := GameSession.find_skill_data(str(entry.get("dao_path", "")), sid)
	var head := Label.new()
	if altered and str(alt.get("dao_base", "")).strip_edges() != "":
		head.text = "%s．%s" % [sname, str(alt.get("dao_base", ""))]
	else:
		head.text = sname
	InkUI.apply_label_font(head, 12, true, InkUI.XINMO if altered else InkUI.INK)
	v.add_child(head)

	if sk != null and str(sk.description).strip_edges() != "":
		var flavor := Label.new()
		flavor.text = str(sk.description)
		flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		InkUI.apply_label_font(flavor, 11, false, InkUI.SECONDARY)
		v.add_child(flavor)

	var meta := Label.new()
	if sk != null:
		meta.text = sk.ui_bracket_line(tag_label)
	else:
		meta.text = "[%s]" % tag_label if tag_label != "" else ""
	meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(meta, 10, false, InkUI.MUTED)
	v.add_child(meta)

	## 資訊不多：常開詳情，無收合
	var full := RichTextLabel.new()
	full.bbcode_enabled = true
	full.fit_content = true
	full.scroll_active = false
	full.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	full.meta_underlined = false
	if sk != null:
		var probe: Combatant = BattleState.make_ally_from_roster_entry(entry)
		full.text = sk.get_mechanics_bbcode(probe, null, false, false)
		full.meta_hover_started.connect(func(meta_v: Variant) -> void:
			full.tooltip_text = SkillData.fx_tip(str(meta_v))
		)
		full.meta_hover_ended.connect(func(_meta: Variant) -> void:
			full.tooltip_text = ""
		)
	else:
		full.text = "（無）"
	InkUI.apply_richtext_font(full, 11, InkUI.SECONDARY)
	v.add_child(full)
	if altered:
		var src_n := str(alt.get("source_name", ""))
		if src_n != "":
			var legacy := Label.new()
			legacy.text = "刻自·%s" % src_n
			InkUI.apply_label_font(legacy, 11, true, InkUI.DUOJI)
			v.add_child(legacy)
		var neg := str(alt.get("negative", ""))
		var pos := str(alt.get("positive", ""))
		if neg != "":
			v.add_child(_make_affix_explain_row(neg, "neg"))
		if pos != "":
			v.add_child(_make_affix_explain_row(pos, "pos"))
	return panel


func _fill_depart_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	for e in GameSession.list_departable():
		if not (e is Dictionary):
			continue
		var id := str(e.get("id", ""))
		var btn := _roster_row(e as Dictionary)
		if _depart_selected.has(id):
			var mark := "◆ " if _depart_focus_id == id else "✓ "
			btn.text = mark + btn.text
			if _depart_focus_id == id:
				_style_hover_button(btn, InkUI.DUOJI.lightened(0.5), InkUI.DUOJI)
			else:
				_style_hover_button(btn, InkUI.ALLY_CELL, InkUI.ALLY_BORDER)
		## 右鍵移出（僅已入隊者有效）
		var cap_id := id
		btn.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				if _depart_selected.has(cap_id):
					_depart_remove(cap_id)
				btn.get_viewport().set_input_as_handled()
		)
		_list.add_child(btn)


func _refresh_depart_board() -> void:
	if _depart_hint != null:
		if _depart_selected.is_empty():
			_depart_hint.text = "尚未選人。左鍵點左側加入出征。"
		elif _depart_focus_id == "":
			_depart_hint.text = "已選 %d 人。左鍵選取隊員後點站位格；右鍵移出。" % _depart_selected.size()
		else:
			var e := GameSession.find_roster(_depart_focus_id)
			_depart_hint.text = "選取中：%s — 點空格落位；點他人格則互換。再左鍵反選，右鍵移出。" % str(
				e.get("display_name", _depart_focus_id)
			)
	if _formation_grid == null:
		return
	for cell in _formation_grid.get_children():
		if not (cell is Button):
			continue
		var btn: Button = cell
		var col: int = int(btn.get_meta("col"))
		var row: int = int(btn.get_meta("row"))
		var occ := _occupant_at(col, row)
		var col_label := "前" if col == 1 else "後"
		if occ == "":
			btn.text = "%s%d\n（空）" % [col_label, row + 1]
			_style_hover_button(btn, InkUI.EMPTY_CELL, InkUI.EMPTY_BORDER)
			InkUI.apply_button_font(btn, 11, InkUI.MUTED)
		else:
			var e2 := GameSession.find_roster(occ)
			var nm := str(e2.get("display_name", occ))
			var focus_mark := "◆" if occ == _depart_focus_id else ""
			btn.text = "%s%s\n%s%d" % [focus_mark, nm, col_label, row + 1]
			var bg := InkUI.DUOJI.lightened(0.4) if occ == _depart_focus_id else InkUI.ALLY_CELL
			var bd := InkUI.DUOJI if occ == _depart_focus_id else InkUI.ALLY_BORDER
			_style_hover_button(btn, bg, bd)
			InkUI.apply_button_font(btn, 11, InkUI.INK)


func _on_heal_pressed() -> void:
	if _selected_id == "":
		_set_detail_message("先點選重傷者。")
		return
	var r: Dictionary = GameSession.try_heal(_selected_id)
	_set_detail_message(str(r.get("msg", "")))
	_rebuild_panel()


func _fill_recruit_panel() -> void:
	var conf_cost := GameSession.recruit_confirm_cost()
	## 上方只留一句氛圍；規則不重覆貼在詳情
	_body.text = GameSession.recruit_rumor_blurb()
	var seek_cost := GameSession.next_recruit_seek_cost()
	var left := GameSession.recruit_seek_remaining()
	if seek_cost < 0 or left <= 0:
		var dead := Button.new()
		dead.text = "已無新人到訪"
		dead.disabled = true
		dead.tooltip_text = "須待下次探索歸來，棧口才會再動。"
		InkUI.apply_button_font(dead, 13, InkUI.MUTED)
		dead.add_theme_stylebox_override(
			"disabled",
			InkUI.button_style(InkUI.UTILITY_DISABLED, InkUI.UTILITY_DISABLED_BORDER)
		)
		_actions.add_child(dead)
	else:
		_add_action("求訪（%d 靈石·餘%d次）" % [seek_cost, left], _on_recruit_roll_pressed)
	var offers: Array = GameSession.recruit_offers
	if offers.is_empty():
		_set_detail_message("尚未有候選。探索回城會自動求訪一次；亦可手動求訪刷新。")
	else:
		_set_detail_message("選中左側候選後點「招入」。")
		var i := 0
		for e in offers:
			if not (e is Dictionary):
				continue
			var idx := i
			var btn := Button.new()
			var mark := "▶ " if idx == _recruit_pick_index else ""
			btn.text = "%s%s\n%s·%s" % [
				mark,
				str(e.get("display_name", "")),
				str(e.get("dao_path", "")),
				str(e.get("innate_dao_base", "")),
			]
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.custom_minimum_size = Vector2(0, 44)
			InkUI.apply_button_font(btn, 11)
			_style_hover_button(btn, InkUI.BG, InkUI.STROKE)
			btn.pressed.connect(func() -> void:
				_recruit_pick_index = idx
				_rebuild_panel()
				if _recruit_pick_index >= 0 and _recruit_pick_index < GameSession.recruit_offers.size():
					_show_roster_detail(GameSession.recruit_offers[_recruit_pick_index] as Dictionary)
			)
			_list.add_child(btn)
			i += 1
		if _recruit_pick_index >= 0:
			var hire_label := (
				"招入選中者（免費·隊伍未滿）" if conf_cost <= 0
				else "招入選中者（%d 靈石）" % conf_cost
			)
			_add_action(hire_label, _on_recruit_confirm_pressed, "duoji")
			if _recruit_pick_index < offers.size() and offers[_recruit_pick_index] is Dictionary:
				_show_roster_detail(offers[_recruit_pick_index] as Dictionary)
	_refresh_recruit_stock_bar()


func _refresh_recruit_stock_bar() -> void:
	if _recruit_stock_lbl == null:
		return
	_recruit_stock_lbl.text = "〔石〕%d　　〔言〕%s" % [
		GameSession.spirit_stones, GameSession.rumor_status_text(),
	]
	_recruit_stock_lbl.tooltip_text = GameSession.rumor_tier_tooltip()


func _on_recruit_roll_pressed() -> void:
	var r: Dictionary = GameSession.seek_recruit()
	_recruit_pick_index = -1
	_rebuild_panel()
	_set_detail_message(str(r.get("msg", "")))
	_refresh_meta()


func _on_recruit_confirm_pressed() -> void:
	var r: Dictionary = GameSession.confirm_recruit(_recruit_pick_index)
	_set_detail_message(str(r.get("msg", "")))
	## 連續招：索引對齊剩餘候選
	if GameSession.recruit_offers.is_empty():
		_recruit_pick_index = -1
	else:
		_recruit_pick_index = clampi(_recruit_pick_index, 0, GameSession.recruit_offers.size() - 1)
	_rebuild_panel()
	_refresh_meta()
	if _recruit_pick_index >= 0 and _recruit_pick_index < GameSession.recruit_offers.size():
		_show_roster_detail(GameSession.recruit_offers[_recruit_pick_index] as Dictionary)


func _on_depart_confirm() -> void:
	if _depart_selected.is_empty():
		_depart_hint.text = "至少選一人出征。"
		return
	# 補齊未落位者
	for id in _depart_selected:
		_auto_place(str(id))
	var placements: Dictionary = _depart_placements.duplicate(true)
	placements = _resolve_placements(placements)
	var names: PackedStringArray = PackedStringArray()
	for id in _depart_selected:
		var e: Dictionary = GameSession.find_roster(str(id))
		names.append(str(e.get("display_name", id)))
	var body := "出征名單：%s\n\n[color=#a84838]若隊伍在秘境中全滅，出征者將永久失踪，移出名冊，且流言加重。[/color]\n\n確認啟程？" % "、".join(names)
	_show_confirm(
		"depart",
		{"placements": placements},
		"最後確認 · 啟程",
		body,
		"確認啟程",
		"danger"
	)


func _resolve_placements(placements: Dictionary) -> Dictionary:
	var used: Dictionary = {}
	var slots: Array = [[1, 1], [1, 2], [0, 1], [0, 0], [0, 2], [1, 0]]
	var out := {}
	for id in placements.keys():
		var p: Dictionary = (placements[id] as Dictionary).duplicate()
		var key := "%d,%d" % [int(p.get("col", 0)), int(p.get("row", 0))]
		if used.has(key):
			for s in slots:
				var k2 := "%d,%d" % [s[0], s[1]]
				if not used.has(k2):
					p = {"col": s[0], "row": s[1]}
					key = k2
					break
		used[key] = true
		out[id] = p
	return out


func _clear_altar_body() -> void:
	if _altar_gate != null:
		for c in _altar_gate.get_children():
			c.queue_free()
	for c in _altar_tabs.get_children():
		c.queue_free()
	for c in _altar_body.get_children():
		c.queue_free()


func _make_altar_tab(label: String, mode: String, accent: Color, enabled: bool, tip: String) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 40)
	btn.disabled = not enabled
	btn.tooltip_text = tip if tip != "" else label
	InkUI.apply_button_font(btn, 15, InkUI.INK if enabled else InkUI.MUTED)
	var active := _altar_mode == mode and enabled
	var bg := accent.lightened(0.35 if active else 0.55)
	if not enabled:
		bg = InkUI.UTILITY_DISABLED
	var bd := accent if enabled else InkUI.UTILITY_DISABLED_BORDER
	if active:
		bd = accent.darkened(0.1)
	btn.add_theme_stylebox_override("normal", InkUI.button_style(bg, bd, 4))
	var disabled_s := InkUI.button_style(InkUI.UTILITY_DISABLED, InkUI.UTILITY_DISABLED_BORDER, 4)
	btn.add_theme_stylebox_override("disabled", disabled_s)
	if enabled:
		btn.pressed.connect(func() -> void:
			if _confirm_overlay != null:
				_confirm_overlay.visible = false
			_confirm_kind = ""
			_confirm_payload.clear()
			_selected_id = ""
			_gaiming_char = ""
			_gaiming_skill = ""
			_gaiming_tag = ""
			_gaiming_skill_name = ""
			_enter_altar_work(mode)
		)
	return btn


func _enter_altar_work(mode: String) -> void:
	## 殘頁跳窗：僅初次奪基／初次改命各一次
	if mode == "duoji" and _popup_duoji_prologue_if_needed():
		return
	if mode == "gaiming" and _popup_gaiming_prologue_if_needed():
		return
	_altar_phase = "work"
	_altar_mode = mode
	_rebuild_panel()


func _fill_altar_gate() -> void:
	var can_duoji := not GameSession.list_duoji_candidates().is_empty()
	var can_gaiming := GameSession.has_gaiming_ready()
	var head := Label.new()
	head.text = "逆命"
	InkUI.apply_label_font(head, 16, true, InkUI.DUOJI)
	_altar_gate.add_child(head)
	var blurb := Label.new()
	blurb.text = "擇一落筆。右欄《護道錄》獨立開卷——與改命無關。"
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(blurb, 12, false, InkUI.SECONDARY)
	_altar_gate.add_child(blurb)

	var duoji_card := _make_altar_gate_card(
		"奪基",
		"抽離傷魔之軀的天生道基，記入護道錄。",
		InkUI.DUOJI,
		can_duoji,
		"壇前暫無可錄之身。" if not can_duoji else "",
		func() -> void: _enter_altar_work("duoji")
	)
	_altar_gate.add_child(duoji_card)
	var gaiming_card := _make_altar_gate_card(
		"改命",
		"把錄上之道刻進尚存之人的技能。",
		InkUI.XINMO,
		can_gaiming,
		"卷上尚無可刻之道。" if not can_gaiming else "",
		func() -> void: _enter_altar_work("gaiming")
	)
	_altar_gate.add_child(gaiming_card)


func _make_altar_gate_card(
	title: String,
	desc: String,
	accent: Color,
	enabled: bool,
	disabled_tip: String,
	on_press: Callable
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(
			InkUI.PANEL if enabled else InkUI.LANDMARK_SOFT_BG,
			accent if enabled else InkUI.LANDMARK_SOFT_BORDER,
			6
		)
	)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 14)
	m.add_theme_constant_override("margin_top", 12)
	m.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	var t := Label.new()
	t.text = title
	InkUI.apply_label_font(t, 20, true, accent if enabled else InkUI.MUTED)
	v.add_child(t)
	var d := Label.new()
	d.text = desc if enabled else disabled_tip
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(d, 12, false, InkUI.SECONDARY if enabled else InkUI.MUTED)
	v.add_child(d)
	var btn := Button.new()
	btn.text = "入內" if enabled else "不可"
	btn.disabled = not enabled
	InkUI.apply_button_font(btn, 14, InkUI.INK if enabled else InkUI.MUTED)
	if enabled:
		btn.add_theme_stylebox_override(
			"normal", InkUI.button_style(accent.lightened(0.35), accent)
		)
		btn.pressed.connect(on_press)
	else:
		btn.add_theme_stylebox_override(
			"disabled",
			InkUI.button_style(InkUI.UTILITY_DISABLED, InkUI.UTILITY_DISABLED_BORDER)
		)
	v.add_child(btn)
	return panel


func _fill_altar() -> void:
	_clear_actions()
	for c in _list.get_children():
		c.queue_free()
	_clear_altar_body()

	var can_duoji := not GameSession.list_duoji_candidates().is_empty()
	var can_gaiming := GameSession.has_gaiming_ready()

	if _altar_phase == "gate":
		_altar_gate.visible = true
		_altar_work.visible = false
		_body.text = "壇前兩事：逆命落筆，或翻開護道錄。"
		_fill_altar_gate()
		_refresh_altar_side_panel()
		## 殘頁不在回壇前／開壇時自動跳；改為初次入奪基／改命
		return

	## work：只顯示當前儀式材料；不再放奪基／改命分頁
	_altar_gate.visible = false
	_altar_work.visible = true
	_altar_tabs.visible = false
	if _altar_mode == "duoji" and not can_duoji and can_gaiming:
		_altar_mode = "gaiming"
	elif _altar_mode == "gaiming" and not can_gaiming and can_duoji:
		_altar_mode = "duoji"

	var mode_title := Label.new()
	mode_title.text = "奪基" if _altar_mode == "duoji" else "改命"
	InkUI.apply_label_font(
		mode_title,
		18,
		true,
		InkUI.DUOJI if _altar_mode == "duoji" else InkUI.XINMO
	)
	_altar_tabs.add_child(mode_title)
	_altar_tabs.visible = true ## 僅作標題列，無雙按鈕

	_add_action("返回壇前", func() -> void:
		_altar_phase = "gate"
		_gaiming_char = ""
		_gaiming_skill = ""
		_gaiming_tag = ""
		_gaiming_skill_name = ""
		_rebuild_panel()
	)

	_body.text = (
		"奪基：點左側可錄之身。"
		if _altar_mode == "duoji"
		else "改命：點左側尚可行動者。"
	)
	_refresh_altar_side_panel()

	if _altar_mode == "duoji":
		if can_duoji:
			_fill_roster_list(GameSession.list_duoji_candidates())
			_refresh_altar_duoji_detail()
		else:
			_list.add_child(_make_disabled_note(
				"壇前空寂",
				"需有重傷或入魔歸來者，方可錄基。"
			))
			_altar_body.add_child(_make_rtl_block(
				"[color=%s]傷魔皆不在。護道錄仍攤著。[/color]" % InkUI.LOG_MUTED
			))
			_altar_body.add_child(_make_materials_reserve(
				"其他材料",
				PackedStringArray(["（暫無。日後可置祭品／殘器。）"])
			))
	else:
		if can_gaiming:
			_refresh_altar_gaiming_skills()
		else:
			_list.add_child(_make_disabled_note(
				"無可刻之道",
				"須先奪基，令道基入錄。"
			))
			_altar_body.add_child(_make_rtl_block(
				"[color=%s]卷上無基，改命無從下筆。[/color]" % InkUI.LOG_MUTED
			))
			_altar_body.add_child(_make_materials_reserve(
				"其他材料 · 道種",
				PackedStringArray(["庫中尚無可用道種。"])
			))


func _make_disabled_note(title: String, tip: String) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.disabled = true
	btn.tooltip_text = tip
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 48)
	InkUI.apply_button_font(btn, 13, InkUI.MUTED)
	btn.add_theme_stylebox_override(
		"disabled",
		InkUI.button_style(InkUI.UTILITY_DISABLED, InkUI.UTILITY_DISABLED_BORDER)
	)
	return btn


func _make_rtl_block(bbcode: String) -> RichTextLabel:
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InkUI.apply_richtext_font(rtl, 12, InkUI.INK)
	rtl.text = bbcode
	return rtl


func _make_section_title(text: String, color: Color = InkUI.INK) -> Label:
	var l := Label.new()
	l.text = text
	InkUI.apply_label_font(l, 14, true, color)
	return l


func _refresh_altar_duoji_detail() -> void:
	for c in _altar_body.get_children():
		c.queue_free()
	_altar_body.add_child(_make_rtl_block(
		(
			"[color=%s]左側是可錄之身。點名，護道錄會一頁一頁問你：是否抽離其道。\n"
			+ "右欄《護道錄》獨立開卷——新基會浮在其上。[/color]"
		) % InkUI.LOG_SECONDARY
	))
	_altar_body.add_child(_make_materials_reserve(
		"其他材料",
		PackedStringArray(["（暫無。日後可置祭品／殘器。）"])
	))


func _clamp_gaiming_seed_index() -> void:
	var n := GameSession.dao_seeds.size()
	if n <= 0:
		_gaiming_seed_index = 0
	elif _gaiming_seed_index < 0 or _gaiming_seed_index >= n:
		_gaiming_seed_index = 0


func _selected_seed_quality() -> String:
	_clamp_gaiming_seed_index()
	if GameSession.dao_seeds.is_empty():
		return ""
	return str((GameSession.dao_seeds[_gaiming_seed_index] as Dictionary).get("quality", ""))


func _seed_chip_label(seed: Dictionary, index: int = -1) -> String:
	var q := str(seed.get("quality", "？"))
	if index >= 0:
		return "%s" % q
	return q


func _build_seed_overlay() -> void:
	_seed_overlay = PanelContainer.new()
	_seed_overlay.visible = false
	_seed_overlay.z_index = 94
	_seed_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_seed_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_seed_overlay.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(0.1, 0.09, 0.08, 0.72), Color(0, 0, 0, 0), 0)
	)
	add_child(_seed_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_seed_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(420, 380)
	card.add_theme_stylebox_override("panel", InkUI.panel_style(InkUI.PANEL, InkUI.DUOJI, 6))
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	card.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	var title := Label.new()
	title.text = "道種匣"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InkUI.apply_label_font(title, 18, true, InkUI.DUOJI)
	head.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "關閉"
	InkUI.apply_button_font(close_btn, 12)
	close_btn.add_theme_stylebox_override(
		"normal", InkUI.button_style(InkUI.UTILITY_BTN, InkUI.UTILITY_BORDER)
	)
	close_btn.pressed.connect(func() -> void:
		if _seed_overlay != null:
			_seed_overlay.visible = false
	)
	head.add_child(close_btn)

	_seed_hint = Label.new()
	_seed_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(_seed_hint, 11, false, InkUI.MUTED)
	v.add_child(_seed_hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 260)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_seed_grid = GridContainer.new()
	_seed_grid.columns = SEED_INV_COLS
	_seed_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_grid.add_theme_constant_override("h_separation", 8)
	_seed_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_seed_grid)

	var foot := Label.new()
	foot.text = "道種只分品質；來源道基僅註記。改命刻哪基由護道錄決定。"
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	InkUI.apply_label_font(foot, 10, false, InkUI.MUTED)
	v.add_child(foot)


func _open_seed_picker() -> void:
	_refresh_seed_overlay_grid()
	if _seed_overlay != null:
		_seed_overlay.visible = true


func _refresh_seed_overlay_grid() -> void:
	if _seed_grid == null:
		return
	_clamp_gaiming_seed_index()
	while _seed_grid.get_child_count() > 0:
		var c: Node = _seed_grid.get_child(0)
		_seed_grid.remove_child(c)
		c.free()
	var stacks: Array = GameSession.seed_stacks()
	var selected_q := _selected_seed_quality()
	if _seed_hint != null:
		if stacks.is_empty():
			_seed_hint.text = "匣中空無一物。奪基或獻祭後，種才會落進來。"
		else:
			_seed_hint.text = (
				"點格選用一檔品質（堆疊顯示）。確認異化時耗用 1 枚。庫存共 %d。"
				% GameSession.dao_seeds.size()
			)
	var filled := 0
	for st in stacks:
		if not (st is Dictionary):
			continue
		var row: Dictionary = st
		var q := str(row.get("quality", "？"))
		var count := int(row.get("count", 0))
		var first_i := int(row.get("first_index", 0))
		var fbs: PackedStringArray = row.get("from_bases", PackedStringArray()) as PackedStringArray
		var cell := Button.new()
		cell.custom_minimum_size = Vector2(72, 72)
		cell.text = "%s\n×%d" % [q, count]
		cell.clip_text = true
		InkUI.apply_button_font(cell, 13, InkUI.INK)
		var selected := q == selected_q
		cell.add_theme_stylebox_override(
			"normal",
			InkUI.button_style(
				InkUI.DUOJI.lightened(0.42) if selected else InkUI.BG,
				InkUI.DUOJI if selected else InkUI.STROKE,
				4
			)
		)
		var tip := "品質「%s」×%d" % [q, count]
		if not fbs.is_empty():
			tip += "\n來源註記：%s" % "、".join(fbs)
		tip += "\n（改命道基另由護道錄選用）"
		cell.tooltip_text = tip
		var cap_i := first_i
		cell.pressed.connect(func() -> void:
			_gaiming_seed_index = cap_i
			if _seed_overlay != null:
				_seed_overlay.visible = false
			## 若在異化確認中選種，重刷確認內容
			if (
				_confirm_kind == "gaiming_skill"
				and _confirm_overlay != null
				and _confirm_overlay.visible
				and _gaiming_skill != ""
			):
				_open_gaiming_skill_confirm(_gaiming_skill, _gaiming_tag, _gaiming_skill_name)
			else:
				_refresh_altar_gaiming_skills()
		)
		_seed_grid.add_child(cell)
		filled += 1
	## 補空格，像物品欄
	var slot_total := maxi(SEED_INV_SLOTS, ceili(float(filled) / float(SEED_INV_COLS)) * SEED_INV_COLS)
	if slot_total < SEED_INV_COLS * 2:
		slot_total = SEED_INV_COLS * 2
	for _i in range(filled, slot_total):
		var empty := PanelContainer.new()
		empty.custom_minimum_size = Vector2(72, 72)
		empty.add_theme_stylebox_override(
			"panel",
			InkUI.panel_style(Color(InkUI.BG.r, InkUI.BG.g, InkUI.BG.b, 0.35), InkUI.STROKE, 4)
		)
		_seed_grid.add_child(empty)


func _make_gaiming_seed_summary() -> PanelContainer:
	## 主界面只顯示摘要；點開匣以物品欄選種
	_clamp_gaiming_seed_index()
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(Color(InkUI.BG.r, InkUI.BG.g, InkUI.BG.b, 0.5), InkUI.STROKE, 4)
	)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	m.add_child(v)
	var t := Label.new()
	t.text = "道種"
	InkUI.apply_label_font(t, 12, true, InkUI.SECONDARY)
	v.add_child(t)
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if GameSession.dao_seeds.is_empty():
		status.text = "匣中無種。"
		InkUI.apply_label_font(status, 11, false, InkUI.MUTED)
	else:
		status.text = "已選「%s」· 庫存 %d（僅品質檔，不按來源基拆種）" % [
			_selected_seed_quality(),
			GameSession.dao_seeds.size(),
		]
		InkUI.apply_label_font(status, 11, false, InkUI.INK)
	v.add_child(status)
	var open_btn := Button.new()
	open_btn.text = "開啟道種匣…"
	open_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InkUI.apply_button_font(open_btn, 13)
	open_btn.add_theme_stylebox_override(
		"normal", InkUI.button_style(InkUI.DUOJI.lightened(0.4), InkUI.DUOJI)
	)
	open_btn.disabled = GameSession.dao_seeds.is_empty()
	if open_btn.disabled:
		open_btn.add_theme_stylebox_override(
			"disabled",
			InkUI.button_style(InkUI.UTILITY_DISABLED, InkUI.UTILITY_DISABLED_BORDER)
		)
	else:
		open_btn.pressed.connect(_open_seed_picker)
	v.add_child(open_btn)
	return panel


func _style_hover_button(btn: Button, bg: Color, border: Color) -> void:
	## 與一般可點鈕一致：normal／hover／pressed
	btn.add_theme_stylebox_override("normal", InkUI.button_style(bg, border))
	btn.add_theme_stylebox_override(
		"hover", InkUI.button_style(bg.lightened(0.14), border.darkened(0.08))
	)
	btn.add_theme_stylebox_override(
		"pressed", InkUI.button_style(bg.darkened(0.06), border.darkened(0.12))
	)


func _make_gaiming_skill_row(
	sname: String,
	tag_label: String,
	sid: String,
	tag_key: String,
	alt: Dictionary
) -> Control:
	## 未異化：懸浮特效即表示可選（不加「可異化」字）；已異化：色碼詞條
	var already := not alt.is_empty()
	var cap_sid := sid
	var cap_tag := tag_key
	var cap_name := sname

	if not already:
		var btn := Button.new()
		btn.text = "%s〔%s〕" % [sname, tag_label]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 44)
		InkUI.apply_button_font(btn, 13, InkUI.INK)
		## 懸停特效加明顯：心魔色邊＋提亮底
		btn.add_theme_stylebox_override(
			"normal", InkUI.button_style(InkUI.BG, InkUI.STROKE, 4)
		)
		btn.add_theme_stylebox_override(
			"hover",
			InkUI.button_style(InkUI.XINMO.lightened(0.55), InkUI.XINMO, 4)
		)
		btn.add_theme_stylebox_override(
			"pressed",
			InkUI.button_style(InkUI.XINMO.lightened(0.4), InkUI.XINMO.darkened(0.1), 4)
		)
		btn.tooltip_text = "可異化 · 點選確認"
		btn.pressed.connect(func() -> void:
			_open_gaiming_skill_confirm(cap_sid, cap_tag, cap_name)
		)
		return btn

	var shell := PanelContainer.new()
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell.add_theme_stylebox_override(
		"panel",
		InkUI.panel_style(InkUI.XINMO.lightened(0.62), InkUI.XINMO, 4)
	)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 8)
	m.add_theme_constant_override("margin_right", 8)
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_bottom", 6)
	shell.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	m.add_child(v)

	var head := Button.new()
	head.text = "%s〔%s〕 · 已異化" % [sname, tag_label]
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InkUI.apply_button_font(head, 13, InkUI.XINMO)
	_style_hover_button(head, InkUI.XINMO.lightened(0.55), InkUI.XINMO)
	head.pressed.connect(func() -> void:
		_open_gaiming_skill_confirm(cap_sid, cap_tag, cap_name)
	)
	v.add_child(head)

	var dao_b := str(alt.get("dao_base", ""))
	var neg := str(alt.get("negative", ""))
	var pos := str(alt.get("positive", ""))
	var neg_n := str(GameSession.affix_info(neg).get("numbers", ""))
	var pos_n := str(GameSession.affix_info(pos).get("numbers", ""))
	var src_n := str(alt.get("source_name", ""))
	var legacy_line := (
		"[color=#%s]刻自·%s[/color]\n" % [InkUI.DUOJI.to_html(false), src_n]
		if src_n != ""
		else ""
	)
	var detail := RichTextLabel.new()
	detail.bbcode_enabled = true
	detail.fit_content = true
	detail.scroll_active = false
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InkUI.apply_richtext_font(detail, 11, InkUI.INK)
	detail.text = (
		"%s"
		+ "[color=%s]道基「%s」[/color]\n"
		+ "[color=%s][b]%s[/b] — %s[/color]\n"
		+ "[color=%s][b]%s[/b] — %s[/color]"
	) % [
		legacy_line,
		InkUI.LOG_MUTED, dao_b,
		InkUI.LOG_ENEMY, neg, neg_n,
		InkUI.LOG_ALLY, pos, pos_n,
	]
	v.add_child(detail)
	return shell


func _make_gaiming_confirm_seed_block() -> VBoxContainer:
	## 點技能後才選道種（品質影響日後可接詞條權重）
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var head := Label.new()
	head.text = "道種（確認時耗用）"
	InkUI.apply_label_font(head, 12, true, InkUI.SECONDARY)
	box.add_child(head)
	_clamp_gaiming_seed_index()
	if GameSession.dao_seeds.is_empty():
		var empty := Label.new()
		empty.text = "匣中無種，無法異化。確認鈕已鎖定。"
		InkUI.apply_label_font(empty, 11, false, InkUI.MUTED)
		box.add_child(empty)
		return box
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var status := Label.new()
	status.text = "已選「%s」· 庫存 %d" % [
		_selected_seed_quality(),
		GameSession.dao_seeds.size(),
	]
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	InkUI.apply_label_font(status, 11, false, InkUI.INK)
	row.add_child(status)
	var open_btn := Button.new()
	open_btn.text = "選道種…"
	InkUI.apply_button_font(open_btn, 12)
	open_btn.add_theme_stylebox_override(
		"normal", InkUI.button_style(InkUI.DUOJI.lightened(0.4), InkUI.DUOJI)
	)
	open_btn.pressed.connect(func() -> void:
		_open_seed_picker()
	)
	row.add_child(open_btn)
	if GameSession.spirit_stones < GameSession.GAIMING_STONE_COST:
		var stone_hint := Label.new()
		stone_hint.text = "靈石不足（需 %d，現有 %d）。" % [
			GameSession.GAIMING_STONE_COST, GameSession.spirit_stones,
		]
		InkUI.apply_label_font(stone_hint, 11, false, InkUI.SACRIFICE)
		box.add_child(stone_hint)
	return box


func _refresh_altar_gaiming_skills() -> void:
	for c in _altar_body.get_children():
		c.queue_free()
	for c in _list.get_children():
		c.queue_free()

	_ensure_gaiming_pick_base()
	var alive: Array = []
	for e0 in GameSession.roster:
		if e0 is Dictionary and GameSession.can_depart(e0):
			alive.append(e0)
	_fill_roster_list(alive)

	if _gaiming_char == "":
		## 標題已在外層「改命」；此處不重覆
		_altar_body.add_child(_make_rtl_block(
			"點左側尚可行動者——技能與已異化詞條會出現在此欄。\n現用道基：%s · 靈石 %d" % [
				_gaiming_pick_base if _gaiming_pick_base != "" else "—",
				GameSession.spirit_stones,
			]
		))
		return

	var e := GameSession.find_roster(_gaiming_char)
	var name_v := str(e.get("display_name", _gaiming_char))
	var alts: Dictionary = e.get("skill_alterations", {}) as Dictionary
	_altar_body.add_child(_make_section_title("已選 · %s" % name_v, InkUI.XINMO))
	_altar_body.add_child(_make_rtl_block(
		"[color=%s]點技能確認異化（道種於確認畫面選用）；已異化者顯示詞條。[/color]\n異化槽 %d/%d · 道基「%s」" % [
			InkUI.LOG_MUTED,
			alts.size(),
			ALTERATION_SLOTS_UI,
			_gaiming_pick_base if _gaiming_pick_base != "" else "—",
		]
	))

	var skill_box := VBoxContainer.new()
	skill_box.add_theme_constant_override("separation", 6)
	skill_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_altar_body.add_child(skill_box)

	var skills: Array = BattleState.skill_summaries_for_dao(str(e.get("dao_path", "")))
	for s in skills:
		if not (s is Dictionary):
			continue
		var sid := str(s.get("id", ""))
		var sname := str(s.get("name", sid))
		var tag_key := str(s.get("tag_key", "attack"))
		var tag_label := str(s.get("tag_label", ""))
		var alt: Dictionary = alts.get(sid, {}) as Dictionary
		skill_box.add_child(_make_gaiming_skill_row(sname, tag_label, sid, tag_key, alt))
