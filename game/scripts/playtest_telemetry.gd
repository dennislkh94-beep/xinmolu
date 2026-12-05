extends Node
## 本地試玩 JSONL。僅記錄已承諾抉擇；headless 預設關閉。
## 見 docs/PLAYTEST_ANALYTICS.md

const SCHEMA: int = 1
const DEFAULT_PATH: String = "user://playtest_events.jsonl"

## 設為 false 可完全關閉寫入（測試／除錯）。
var enabled: bool = true
var file_path: String = DEFAULT_PATH
## first | familiar | unspecified
var familiarity: String = "unspecified"
var build: String = "dev"

var session_id: String = ""
var run_id: String = ""
var stage_id: String = ""


func _ready() -> void:
	if _is_headless_env():
		enabled = false
	session_id = _new_id("sess")


func _is_headless_env() -> bool:
	if OS.has_feature("headless"):
		return true
	if DisplayServer.get_name() == "headless":
		return true
	for arg in OS.get_cmdline_args():
		if str(arg) == "--headless":
			return true
	return false


func absolute_path() -> String:
	return ProjectSettings.globalize_path(file_path)


func begin_run() -> void:
	run_id = _new_id("run")
	stage_id = ""
	emit_event("run_start", {
		"familiarity": familiarity,
		"build": build,
	})


func end_run(outcome: String, stages_cleared: int, sacrifice_used: bool) -> void:
	if run_id == "":
		return
	emit_event("run_end", {
		"outcome": outcome,
		"stages_cleared": stages_cleared,
		"sacrifice_used": sacrifice_used,
	})
	run_id = ""
	stage_id = ""


func has_active_run() -> bool:
	return run_id != ""


func emit_event(event: String, payload: Dictionary = {}) -> void:
	if not enabled:
		return
	var row: Dictionary = {
		"ts": Time.get_datetime_string_from_system(true, true),
		"schema": SCHEMA,
		"session_id": session_id,
		"run_id": run_id,
		"stage_id": stage_id,
		"build": build,
		"event": event,
	}
	for key in payload.keys():
		row[key] = payload[key]
	var line: String = JSON.stringify(row)
	var f := FileAccess.open(file_path, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(file_path, FileAccess.WRITE)
	if f == null:
		push_warning("PlaytestTelemetry: cannot open %s (%s)" % [
			file_path, error_string(FileAccess.get_open_error()),
		])
		return
	f.seek_end()
	f.store_line(line)
	f.close()


func _new_id(prefix: String) -> String:
	return "%s_%d_%d" % [prefix, Time.get_unix_time_from_system(), randi() % 100000]
