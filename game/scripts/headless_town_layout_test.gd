extends SceneTree
## 小鎮 UI 版面：改命點角色不得把左欄最小寬撐大、擠走右側。


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var gs: Node = root.get_node_or_null("GameSession")
	if gs == null:
		print("FAIL no_gamesession")
		quit(1)
		return
	gs.reset_new_game()
	gs.unlocked_dao_bases = [gs.DAO_BASE_RUIJIN]
	gs.seen_gaiming_prologue = true
	gs.seen_duoji_prologue = true

	var town: Control = load("res://scenes/town.tscn").instantiate()
	root.add_child(town)
	await process_frame
	await process_frame
	town.open_panel(town.PanelKind.ALTAR)
	await process_frame
	town._enter_altar_work("gaiming")
	await process_frame
	await process_frame

	var list_w0: float = town._list_scroll.size.x
	var list_min0: float = town._list_scroll.get_combined_minimum_size().x
	var hu_x0: float = town._hudaolu_panel.global_position.x
	var row_w0 := _first_row_width(town)
	if row_w0 < 120.0:
		print("FAIL gaiming_row_too_narrow w=%.1f" % row_w0)
		quit(1)
		return

	for i in range(4):
		var btn := _first_row_button(town)
		if btn == null:
			print("FAIL no_row")
			quit(1)
			return
		btn.emit_signal("pressed")
		await process_frame
		await process_frame

	var ok := (
		is_equal_approx(town._list_scroll.size.x, list_w0)
		and is_equal_approx(town._list_scroll.get_combined_minimum_size().x, list_min0)
		and is_equal_approx(town._hudaolu_panel.global_position.x, hu_x0)
		and is_equal_approx(_first_row_width(town), row_w0)
	)
	if ok:
		print("PASS gaiming_select_keeps_columns")
		print("ALL_TESTS_PASSED")
		quit(0)
	else:
		print("FAIL gaiming_select_keeps_columns list %.1f->%.1f min %.1f->%.1f hu %.1f->%.1f row %.1f->%.1f" % [
			list_w0, town._list_scroll.size.x,
			list_min0, town._list_scroll.get_combined_minimum_size().x,
			hu_x0, town._hudaolu_panel.global_position.x,
			row_w0, _first_row_width(town),
		])
		quit(1)


func _first_row_button(town: Control) -> Button:
	for c in town._list.get_children():
		if c is Button:
			return c as Button
	return null


func _first_row_width(town: Control) -> float:
	var btn := _first_row_button(town)
	return btn.size.x if btn != null else 0.0
