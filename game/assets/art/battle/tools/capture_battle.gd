extends SceneTree
## One-shot: open battle.tscn, wait a few frames, save 1280x720 PNG, quit.

func _initialize() -> void:
	var err := change_scene_to_file("res://scenes/battle.tscn")
	if err != OK:
		push_error("failed to open battle.tscn")
		quit(1)
		return
	call_deferred("_capture_after_frames")


func _capture_after_frames() -> void:
	await process_frame
	await process_frame
	await process_frame
	await create_timer(0.8).timeout
	var img: Image = get_root().get_viewport().get_texture().get_image()
	var out_path := "res://assets/art/battle/preview/battle_capture.png"
	var abs_path := ProjectSettings.globalize_path(out_path)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var save_err := img.save_png(abs_path)
	if save_err != OK:
		push_error("save failed")
		quit(1)
		return
	print("CAPTURED ", abs_path, " ", img.get_width(), "x", img.get_height())
	quit(0)
