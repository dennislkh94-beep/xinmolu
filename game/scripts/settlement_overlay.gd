extends PanelContainer
## 關結算／秘境完成（docs/style/EXPEDITION.md）。

signal confirmed

var _mode: String = "stage_win"
var _title: Label
var _body: RichTextLabel
var _confirm: Button


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 80
	add_theme_stylebox_override("panel", InkUI.panel_style(Color(0.12, 0.11, 0.1, 0.72), Color(0, 0, 0, 0)))

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 360)
	card.add_theme_stylebox_override("panel", InkUI.panel_style(InkUI.PANEL, InkUI.STROKE, 6))
	center.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	_title = Label.new()
	InkUI.apply_label_font(_title, 20, true, InkUI.INK)
	vbox.add_child(_title)

	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = false
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.custom_minimum_size = Vector2(0, 240)
	_body.scroll_active = true
	InkUI.apply_richtext_font(_body, 13, InkUI.INK)
	vbox.add_child(_body)

	_confirm = Button.new()
	_confirm.text = "確認"
	_confirm.custom_minimum_size = Vector2(120, 36)
	InkUI.apply_button_font(_confirm, 14)
	var bs := InkUI.button_style(InkUI.DUOJI.lightened(0.35), InkUI.DUOJI)
	_confirm.add_theme_stylebox_override("normal", bs)
	var hov := bs.duplicate()
	hov.bg_color = bs.bg_color.lightened(0.08)
	_confirm.add_theme_stylebox_override("hover", hov)
	_confirm.pressed.connect(_on_confirm)
	vbox.add_child(_confirm)


func _on_confirm() -> void:
	visible = false
	confirmed.emit()


func show_settlement(payload: Dictionary) -> void:
	_mode = str(payload.get("mode", "stage_win"))
	match _mode:
		"stage_win":
			_title.text = "關結算 · 勝"
			_confirm.text = "確認 · 下一關"
		"stage_fail":
			_title.text = "關結算 · 敗"
			_confirm.text = "確認"
		"expedition_clear":
			_title.text = "秘境完成"
			_confirm.text = "返回"
		"final_merge":
			_title.text = "頭目已斬 · 秘境完成"
			_confirm.text = "返回"
		_:
			_title.text = "結算"
			_confirm.text = "確認"
	_body.clear()
	_body.append_text(str(payload.get("bbcode", "")))
	visible = true
	move_to_front()
