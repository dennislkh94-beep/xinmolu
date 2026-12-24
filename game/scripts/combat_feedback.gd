extends Node
## 戰鬥 v0 手感：攻擊拉出／受擊／閃避／擊殺；回復／輔助另套柔抬動畫。不改數值模擬。

const TRAUMA_DECAY := 1.35
const MAX_OFFSET := Vector2(7.0, 5.0)
const MAX_ROLL := 0.035
## 弱偏中預設；可日後接設定
const SHAKE_STRENGTH := 0.72
const CRIT_HIT_STOP_SEC := 0.018
const CRIT_HIT_STOP_SCALE := 0.12
const LUNGE_DIST := 34.0
const HIT_KNOCK := 10.0
const DODGE_SHIFT := 12.0
## 受擊演出時長（須 ≥ unit_view.play_hit_react）
const HIT_REACT_SEC := 0.22
const DEATH_POP_SEC := 0.22


var shake_host: Control = null
var enabled: bool = true
var trauma: float = 0.0
var _shake_t: float = 0.0
var _hit_stop_id: int = 0
var _base_pos: Vector2 = Vector2.ZERO
var _base_rot: float = 0.0
var _host_ready: bool = false


func setup(host: Control) -> void:
	shake_host = host
	if shake_host:
		_base_pos = shake_host.position
		_base_rot = shake_host.rotation
		_host_ready = true


func _process(dt: float) -> void:
	if not enabled or shake_host == null or not _host_ready:
		return
	if trauma <= 0.0:
		return
	var real_dt: float = dt / maxf(Engine.time_scale, 0.0001)
	trauma = maxf(trauma - TRAUMA_DECAY * real_dt, 0.0)
	var shake: float = trauma * trauma * SHAKE_STRENGTH
	_shake_t += real_dt * 28.0
	shake_host.position = _base_pos + Vector2(
		MAX_OFFSET.x * shake * sin(_shake_t * 1.7),
		MAX_OFFSET.y * shake * sin(_shake_t * 2.3)
	)
	shake_host.rotation = _base_rot + MAX_ROLL * shake * sin(_shake_t * 1.1)
	if trauma <= 0.0:
		shake_host.position = _base_pos
		shake_host.rotation = _base_rot


func add_trauma(amount: float) -> void:
	if not enabled:
		return
	trauma = clampf(trauma + amount, 0.0, 1.0)


func hit_stop_crit() -> void:
	if not enabled or not is_inside_tree():
		return
	_hit_stop_id += 1
	var my_id: int = _hit_stop_id
	Engine.time_scale = CRIT_HIT_STOP_SCALE
	await get_tree().create_timer(CRIT_HIT_STOP_SEC, true, false, true).timeout
	if my_id == _hit_stop_id:
		Engine.time_scale = 1.0


func spawn_ink_burst(at_global: Vector2, col: Color, count: int = 7) -> void:
	_spawn_specks(at_global, col, count, false)


## 回復／輔助：墨點上飄
func spawn_ink_rise(at_global: Vector2, col: Color, count: int = 6) -> void:
	_spawn_specks(at_global, col, count, true)


func _spawn_specks(at_global: Vector2, col: Color, count: int, rise: bool) -> void:
	if not enabled or shake_host == null:
		return
	var parent: Node = shake_host.get_parent()
	if parent == null:
		parent = shake_host
	for i in range(count):
		var speck := ColorRect.new()
		speck.color = col
		speck.size = Vector2(3, 3) if not rise else Vector2(2, 4)
		speck.mouse_filter = Control.MOUSE_FILTER_IGNORE
		speck.z_index = 40
		parent.add_child(speck)
		var local: Vector2 = (parent as CanvasItem).get_global_transform_with_canvas().affine_inverse() * at_global
		speck.position = local
		var dest: Vector2
		if rise:
			dest = speck.position + Vector2(randf_range(-10.0, 10.0), randf_range(-36.0, -18.0))
		else:
			var ang: float = randf() * TAU
			var dist: float = randf_range(18.0, 42.0)
			dest = speck.position + Vector2(cos(ang), sin(ang)) * dist
		var tw := speck.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_property(speck, "position", dest, 0.32 if rise else 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(speck, "modulate:a", 0.0, 0.32 if rise else 0.28)
		tw.tween_callback(speck.queue_free)


func _is_support_result(result: Dictionary) -> bool:
	if bool(result.get("support", false)) or bool(result.get("heal_fx", false)) \
			or bool(result.get("buff_fx", false)):
		return true
	var healed: int = int(result.get("healed", 0)) + int(result.get("healed_total", 0))
	return healed > 0 and int(result.get("damage_dealt", 0)) <= 0


func _hit_cells_from_result(primary: Control, result: Dictionary) -> Array[Control]:
	## 主目標＋hits[]／軍勢追擊（由 controller 預填 hit_cells 更準；此處保底）
	var out: Array[Control] = []
	if result.has("hit_cells") and result["hit_cells"] is Array:
		for c in result["hit_cells"] as Array:
			if c is Control and not out.has(c):
				out.append(c as Control)
		return out
	if primary != null:
		out.append(primary)
	return out


## 依技能結果播演出；呼叫端應 await，再 _refresh。
func play_skill_result(attacker_cell: Control, target_cell: Control, result: Dictionary) -> void:
	if not enabled or result.is_empty():
		return
	if bool(result.get("windup", false)):
		return

	## 回復／輔助：柔抬施術＋受術脈衝（不用攻擊拉出／受擊）
	if _is_support_result(result):
		await _play_support(attacker_cell, target_cell, result)
		return

	var dodged: bool = bool(result.get("dodged", false))
	var dmg: int = int(result.get("damage_dealt", 0))
	var is_crit: bool = bool(result.get("crit", false))
	var killed: bool = bool(result.get("target_killed", false)) \
		or bool(result.get("killed", false))
	if not killed and target_cell != null and target_cell.has_method("is_combatant_dead_visual"):
		killed = bool(target_cell.call("is_combatant_dead_visual"))

	var hit_cells: Array[Control] = _hit_cells_from_result(target_cell, result)
	## 列傷／多段：任一 hit 有傷即播受擊
	var any_hit_dmg: bool = dmg > 0
	if result.has("hits") and result["hits"] is Array:
		for h in result["hits"] as Array:
			if h is Dictionary and int((h as Dictionary).get("damage_dealt", 0)) > 0:
				any_hit_dmg = true
				break
	if result.has("junshi_followup") and result["junshi_followup"] is Dictionary:
		if int((result["junshi_followup"] as Dictionary).get("damage_dealt", 0)) > 0:
			any_hit_dmg = true

	var dir := Vector2.RIGHT
	var aim: Control = target_cell if target_cell != null else (hit_cells[0] if not hit_cells.is_empty() else null)
	if attacker_cell != null and aim != null:
		dir = (aim.global_position - attacker_cell.global_position).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector2.RIGHT if attacker_cell.global_position.x < aim.global_position.x else Vector2.LEFT

	## 攻擊：閃出前移＋攻擊幀＋殘影，再命中，再閃回
	var struck: bool = attacker_cell != null and (any_hit_dmg or dodged)
	if struck and attacker_cell.has_method("play_strike_out"):
		await attacker_cell.play_strike_out(dir * LUNGE_DIST)
	elif struck and attacker_cell.has_method("play_lunge"):
		attacker_cell.call("play_lunge", dir * LUNGE_DIST)

	if dodged:
		add_trauma(0.08)
		if target_cell != null and target_cell.has_method("play_dodge"):
			target_cell.call("play_dodge", dir)
		await get_tree().create_timer(0.18, true, false, true).timeout
		if struck and attacker_cell != null and attacker_cell.has_method("play_strike_back"):
			await attacker_cell.play_strike_back()
		elif attacker_cell != null and attacker_cell.has_method("reset_fx_pose"):
			attacker_cell.call("reset_fx_pose")
		## 閃避不硬 reset 受擊格，避免掐掉閃避 tween
		return

	if any_hit_dmg:
		var trauma_amt: float = 0.38 if is_crit else 0.28
		if killed:
			trauma_amt = 0.52 if is_crit else 0.42
		add_trauma(trauma_amt)
		for cell in hit_cells:
			if cell == null:
				continue
			if cell.has_method("play_hit_react"):
				cell.call("play_hit_react", dir * HIT_KNOCK, is_crit or killed)
			var burst_col: Color = InkUI.FLOAT_CRIT if is_crit else InkUI.FLOAT_DMG
			spawn_ink_burst(cell.get_global_rect().get_center(), burst_col, 10 if is_crit else 6)
		if is_crit:
			await hit_stop_crit()
		## 等受擊 tween 跑完再播死亡／收勢（先前 0.14s 會掐掉回彈）
		await get_tree().create_timer(HIT_REACT_SEC, true, false, true).timeout
		if killed:
			for cell in hit_cells:
				if cell != null and cell.has_method("is_combatant_dead_visual") \
						and bool(cell.call("is_combatant_dead_visual")) \
						and cell.has_method("play_death_pop"):
					cell.call("play_death_pop")
			await get_tree().create_timer(DEATH_POP_SEC, true, false, true).timeout
		if struck and attacker_cell != null and attacker_cell.has_method("play_strike_back"):
			await attacker_cell.play_strike_back()
		## 不呼叫 reset_fx_pose 於受擊格：避免把未完成的受擊瞬間「彈回」看起來像沒播
		return

	if struck and attacker_cell != null and attacker_cell.has_method("play_strike_back"):
		await attacker_cell.play_strike_back()
	await get_tree().create_timer(0.08, true, false, true).timeout


func _play_support(caster_cell: Control, target_cell: Control, result: Dictionary) -> void:
	var is_heal: bool = bool(result.get("heal_fx", false)) \
		or int(result.get("healed", 0)) > 0 \
		or int(result.get("healed_total", 0)) > 0
	var recv: Control = target_cell if target_cell != null else caster_cell
	var same_cell: bool = recv != null and recv == caster_cell
	if same_cell:
		## 自療／調息／自助：只播受術柔脈，不疊攻擊感
		if recv != null and recv.has_method("show_idle_pose"):
			recv.call("show_idle_pose")
		if recv != null and recv.has_method("play_receive_support"):
			recv.call("play_receive_support", is_heal)
	else:
		if caster_cell != null and caster_cell.has_method("show_idle_pose"):
			caster_cell.call("show_idle_pose")
		if caster_cell != null and caster_cell.has_method("play_cast_support"):
			caster_cell.call("play_cast_support")
		if recv != null and recv.has_method("play_receive_support"):
			recv.call("play_receive_support", is_heal)
	if recv != null:
		var col: Color = InkUI.FLOAT_HEAL if is_heal else InkUI.FLOAT_DODGE
		spawn_ink_rise(recv.get_global_rect().get_center(), col, 7 if is_heal else 5)
	## 幾乎無震，避免像挨打
	add_trauma(0.04)
	await get_tree().create_timer(0.28, true, false, true).timeout


func play_breathe(actor_cell: Control) -> void:
	if not enabled or actor_cell == null:
		return
	await _play_support(actor_cell, actor_cell, {"support": true, "heal_fx": true, "healed": 1})


func _reset_cell_fx(cell: Control) -> void:
	if cell != null and cell.has_method("reset_fx_pose"):
		cell.call("reset_fx_pose")


func clear_shake() -> void:
	trauma = 0.0
	_shake_t = 0.0
	if shake_host != null and _host_ready:
		shake_host.position = _base_pos
		shake_host.rotation = _base_rot


func shutdown() -> void:
	Engine.time_scale = 1.0
	clear_shake()
