class_name BattleState
extends RefCounted
## 4×4 戰場：射程站位、速度序、心魔走火、敵 AI 評分、勝負判定。

const GRID_W: int = 4
const GRID_H: int = 4
const ALLY_MAX_X: int = 1
const ENEMY_MIN_X: int = 2

var combatants: Array[Combatant] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var round_index: int = 1
var turn_order: TurnOrder = TurnOrder.new()
var phase_machine: BattlePhase = BattlePhase.new()
var winner: String = ""
var log_lines: PackedStringArray = PackedStringArray()
var encounter_id: String = ""
var encounter_title: String = ""
var encounter_is_boss: bool = false

## 動態半場界線（可因敵前線整回合空置而前推）。
var ally_max_x: int = ALLY_MAX_X
var enemy_min_x: int = ENEMY_MIN_X
## 本大回合敵「最左列」是否曾有敵人（有則不可前推）。
var _front_col_had_enemy_this_round: bool = false

## 探險級獻祭殘響（由 Controller 帶入／寫回）。
var sacrifice_done: bool = false
var end_turn_hp_regen: int = 0
var blood_pill_charges: int = 0
## 本場成功獻祭的受害者 id（空＝無）。
var sacrificed_victim_id: String = ""
var sacrificed_rite: String = ""
var sacrificed_dao: String = ""
## UI 飄字：持續傷害等（{unit_id, kind, damage, stacks}）
var pending_float: Dictionary = {}

var turn_index: int:
	get:
		return round_index

var initiative_order: Array[Combatant]:
	get:
		return turn_order.round_order

var active_side: String:
	get:
		if phase_machine.is_terminal():
			return "ended"
		var actor: Combatant = current_actor()
		if actor == null:
			return "playing"
		return "ally" if actor.is_ally() else "enemy"


func _init(p_seed: int = 0) -> void:
	if p_seed != 0:
		rng.seed = p_seed
	else:
		rng.randomize()


func add_combatant(c: Combatant) -> bool:
	if not _is_valid_slot(c):
		push_warning("Invalid slot for %s at (%d,%d)" % [c.id, c.grid_x, c.grid_y])
		return false
	if get_at(c.grid_x, c.grid_y) != null:
		push_warning("Slot occupied at (%d,%d)" % [c.grid_x, c.grid_y])
		return false
	combatants.append(c)
	return true


func _is_valid_slot(c: Combatant) -> bool:
	if c.grid_x < 0 or c.grid_x >= GRID_W or c.grid_y < 0 or c.grid_y >= GRID_H:
		return false
	if c.is_ally():
		return c.grid_x <= ally_max_x
	return c.grid_x >= enemy_min_x


func has_living_enemy_on_front_column() -> bool:
	for c in living(Combatant.CombatSide.ENEMY):
		if c.grid_x == enemy_min_x:
			return true
	return false


func _mark_front_column_presence() -> void:
	if has_living_enemy_on_front_column():
		_front_col_had_enemy_this_round = true


## 敵最左列整回合空置 → 我方界線前推一列，全員心魔減量。最多推到敵僅餘一欄。
func try_push_frontier() -> Dictionary:
	var result: Dictionary = {"pushed": false, "log": ""}
	if _front_col_had_enemy_this_round:
		return result
	if has_living_enemy_on_front_column():
		return result
	if enemy_min_x >= GRID_W - 1:
		return result
	ally_max_x += 1
	enemy_min_x += 1
	var relieved_names: PackedStringArray = PackedStringArray()
	for c in living(Combatant.CombatSide.ALLY):
		var got: int = c.reduce_heart_demon(Combatant.FRONTIER_PUSH_HEART_RELIEF)
		if got > 0:
			relieved_names.append("%s-%d" % [c.display_name, got])
	result["pushed"] = true
	result["ally_max_x"] = ally_max_x
	result["enemy_min_x"] = enemy_min_x
	var relief_txt: String = "、".join(relieved_names) if not relieved_names.is_empty() else "無心魔可消"
	result["log"] = "敵前線空置一整回——我方界線前推至欄%d（敵起欄%d）。心魔消退：%s。" % [
		ally_max_x, enemy_min_x, relief_txt,
	]
	append_log(str(result["log"]))
	return result


func get_at(x: int, y: int) -> Combatant:
	for c in combatants:
		if c.grid_x == x and c.grid_y == y:
			return c
	return null


func get_by_id(unit_id: String) -> Combatant:
	for c in combatants:
		if c.id == unit_id:
			return c
	return null


func living(p_side: Combatant.CombatSide) -> Array[Combatant]:
	var out: Array[Combatant] = []
	for c in combatants:
		if c.side == p_side and c.is_alive():
			out.append(c)
	return out


func all_living() -> Array[Combatant]:
	var out: Array[Combatant] = []
	for c in combatants:
		if c.is_alive():
			out.append(c)
	return out


func append_log(line: String) -> void:
	log_lines.append(line)


func phase() -> BattlePhase.Phase:
	return phase_machine.current


func is_ended() -> bool:
	return phase_machine.is_terminal()


func current_actor() -> Combatant:
	if is_ended():
		return null
	var c: Combatant = turn_order.current
	if c != null and c.is_alive():
		return c
	return null


func check_battle_end() -> bool:
	var allies_alive: bool = not living(Combatant.CombatSide.ALLY).is_empty()
	var enemies_alive: bool = not living(Combatant.CombatSide.ENEMY).is_empty()
	if not allies_alive and not enemies_alive:
		winner = "draw"
		append_log("雙方同歸於盡。")
		phase_machine.change(BattlePhase.Phase.DRAW)
		return true
	if not allies_alive:
		winner = "enemy"
		append_log("我方全滅——戰鬥失敗。")
		phase_machine.change(BattlePhase.Phase.DEFEAT)
		return true
	if not enemies_alive:
		winner = "ally"
		append_log("敵方盡滅——戰鬥勝利。")
		phase_machine.change(BattlePhase.Phase.VICTORY)
		return true
	return false


func begin_battle() -> void:
	phase_machine.change(BattlePhase.Phase.ROUND_START)
	_enter_round_start()


func begin_round() -> void:
	_enter_round_start()


func _enter_round_start() -> void:
	if is_ended():
		return
	phase_machine.change(BattlePhase.Phase.ROUND_START)
	_front_col_had_enemy_this_round = has_living_enemy_on_front_column()
	turn_order.build_queue(all_living())
	append_log("--- 第 %d 回合 · 速度序：%s ---" % [round_index, turn_order.order_label(false)])
	_enter_turn_start()


func _enter_turn_start() -> void:
	if is_ended():
		return
	phase_machine.change(BattlePhase.Phase.TURN_START)
	_mark_front_column_presence()
	var actor: Combatant = turn_order.pop_next()
	if actor == null:
		_enter_round_end()
		return
	pending_float = {}
	var poison_log: String = actor.tick_status_start_of_turn()
	if poison_log != "":
		append_log(poison_log)
		if not actor.last_dot_event.is_empty():
			pending_float = {
				"unit_id": actor.id,
				"kind": str(actor.last_dot_event.get("kind", "poison")),
				"damage": int(actor.last_dot_event.get("damage", 0)),
				"stacks": int(actor.last_dot_event.get("stacks", 0)),
			}
		if check_battle_end():
			return
		if not actor.is_alive():
			append_log("%s 毒盡身亡。" % actor.display_name)
			finish_actor_turn()
			return
	if actor.is_exhausted():
		append_log("%s 脫力，無法行動。" % actor.display_name)
		if actor.is_ally():
			phase_machine.change(BattlePhase.Phase.PLAYER_TURN)
		else:
			phase_machine.change(BattlePhase.Phase.ENEMY_TURN)
		finish_actor_turn()
		return
	if actor.has_windup_pending():
		append_log("%s 蓄力已成——強技釋放！" % actor.display_name)
		_resolve_windup(actor)
		if check_battle_end():
			return
		finish_actor_turn()
		return
	append_log("輪到：%s（速%d）" % [actor.display_name, actor.speed])
	if actor.is_ally():
		phase_machine.change(BattlePhase.Phase.PLAYER_TURN)
	else:
		phase_machine.change(BattlePhase.Phase.ENEMY_TURN)


func _enter_round_end() -> void:
	if is_ended():
		return
	phase_machine.change(BattlePhase.Phase.ROUND_END)
	_mark_front_column_presence()
	try_push_frontier()
	append_log("--- 第 %d 回合結束 ---" % round_index)
	round_index += 1
	_enter_round_start()


func finish_actor_turn() -> void:
	if is_ended():
		return
	var ending: Combatant = turn_order.current
	if ending != null and ending.is_alive() and ending.is_ally() and end_turn_hp_regen > 0:
		var healed: int = ending.heal(end_turn_hp_regen)
		if healed > 0:
			append_log("%s 殘藥回流，回復 %d（HP %d/%d）。" % [
				ending.display_name, healed, ending.hp, ending.max_hp,
			])
	if ending != null:
		ending.tick_status_end_of_turn()
		ending.clear_turn_affliction()
		ending.try_clear_possession_by_threshold()
	_mark_front_column_presence()
	phase_machine.change(BattlePhase.Phase.TURN_END)
	if check_battle_end():
		return
	if turn_order.has_next():
		_enter_turn_start()
	else:
		_enter_round_end()


func advance_actor() -> void:
	finish_actor_turn()


func advance_turn() -> void:
	finish_actor_turn()


func perform_attack(attacker: Combatant, defender: Combatant, skill: Variant = null) -> Dictionary:
	return perform_skill(attacker, defender, skill)


func perform_skill(
	caster: Combatant,
	target: Combatant,
	skill: Variant = null,
	resolve_windup: bool = false
) -> Dictionary:
	var sd: SkillData = null
	if skill is SkillData:
		sd = skill
	if sd != null and sd.requires_windup and not resolve_windup:
		return _begin_windup(caster, target, sd)
	if sd != null and sd.target_type == SkillData.TargetType.ALLY_COLUMN and sd.is_heal():
		var result: Dictionary = _perform_column_heal(caster, target, sd)
		_mark_front_column_presence()
		check_battle_end()
		return result
	if sd != null and sd.target_type == SkillData.TargetType.ENEMY_ROW:
		var row_r: Dictionary = _perform_row_attack(caster, target, sd)
		_after_skill_side_effects(caster, sd)
		_mark_front_column_presence()
		check_battle_end()
		return row_r
	if sd != null and sd.is_self_cast():
		target = caster
	var result2: Dictionary = CombatMath.resolve_skill(rng, caster, target, skill)
	append_log(str(result2.get("log", "")))
	_after_skill_side_effects(caster, sd)
	_mark_front_column_presence()
	check_battle_end()
	return result2


func _begin_windup(caster: Combatant, target: Combatant, skill: SkillData) -> Dictionary:
	var tid: String = target.id if target != null else ""
	caster.windup_pending = {
		"skill_id": String(skill.skill_id),
		"target_id": tid,
	}
	caster.add_or_refresh_status(Combatant.STATUS_WINDUP, 2)
	var result: Dictionary = {
		"ok": true,
		"windup": true,
		"attacker_id": caster.id,
		"defender_id": tid,
		"skill_id": String(skill.skill_id),
		"skill_name": skill.skill_name,
		"damage_dealt": 0,
		"healed": 0,
		"log": "%s 開始蓄力「%s」——下回合釋放。" % [caster.display_name, skill.skill_name],
	}
	append_log(str(result["log"]))
	return result


func _resolve_windup(actor: Combatant) -> Dictionary:
	var pending: Dictionary = actor.windup_pending.duplicate(true)
	actor.windup_pending = {}
	actor._remove_status(Combatant.STATUS_WINDUP)
	var sid: String = str(pending.get("skill_id", ""))
	var tid: String = str(pending.get("target_id", ""))
	var skill: SkillData = actor.get_skill(sid)
	if skill == null:
		append_log("%s 蓄力落空（技能消失）。" % actor.display_name)
		return {}
	var target: Combatant = get_by_id(tid)
	if target == null or not target.is_alive():
		# 同排技改打同排任一存活；單體則取消
		if skill.target_type == SkillData.TargetType.ENEMY_ROW:
			var row: Array[Combatant] = Targeting.row_opponents(self, actor)
			target = row[0] if not row.is_empty() else null
		else:
			var any_t: Array[Combatant] = Targeting.valid_targets(self, actor, skill)
			target = any_t[0] if not any_t.is_empty() else null
	if target == null:
		append_log("%s 蓄力落空（無目標）。" % actor.display_name)
		return {}
	return perform_skill(actor, target, skill, true)


func _after_skill_side_effects(caster: Combatant, sd: SkillData) -> void:
	if caster == null or sd == null:
		return
	if sd.exhaust_after:
		caster.add_or_refresh_status(Combatant.STATUS_EXHAUST, maxi(1, sd.exhaust_turns))
		append_log("%s 脫力（下動無法行動）。" % caster.display_name)


func _perform_row_attack(caster: Combatant, _anchor: Combatant, skill: SkillData) -> Dictionary:
	var result: Dictionary = {
		"ok": true,
		"damage_dealt": 0,
		"attacker_id": caster.id,
		"skill_id": String(skill.skill_id),
		"skill_name": skill.skill_name,
		"log": "",
		"hits": [],
	}
	var foes: Array[Combatant] = Targeting.row_opponents(self, caster)
	if foes.is_empty():
		result["ok"] = false
		result["log"] = "%s「%s」同排無敵。" % [caster.display_name, skill.skill_name]
		append_log(str(result["log"]))
		return result
	var bits: PackedStringArray = PackedStringArray()
	var total: int = 0
	var any_crit: bool = false
	for f in foes:
		var one: Dictionary = CombatMath.resolve_attack(rng, caster, f, skill)
		# 群體只讓第一段吃心魔增量；後續清零重複加魔——簡化：只對第一目標走完整 resolve，其餘手動傷
		total += int(one.get("damage_dealt", 0))
		if bool(one.get("crit", false)):
			any_crit = true
		bits.append("%s-%d" % [f.display_name, int(one.get("damage_dealt", 0))])
		(result["hits"] as Array).append(one)
	result["damage_dealt"] = total
	result["crit"] = any_crit
	result["log"] = "%s 使出「%s」掃同排：%s。" % [
		caster.display_name, skill.skill_name, "，".join(bits),
	]
	append_log(str(result["log"]))
	return result


func _perform_column_heal(caster: Combatant, anchor: Combatant, skill: SkillData) -> Dictionary:
	var result: Dictionary = {
		"ok": true, "healed_total": 0, "log": "",
	}
	if caster == null or not caster.is_alive() or anchor == null or not anchor.is_alive():
		result["ok"] = false
		result["log"] = "同欄治療無效。"
		append_log(str(result["log"]))
		return result
	var mates: Array[Combatant] = Targeting.column_allies(self, anchor)
	var bits: PackedStringArray = PackedStringArray()
	var total: int = 0
	var amount: int = skill.heal_amount
	for m in mates:
		var h: int = m.heal(amount)
		total += h
		bits.append("%s+%d" % [m.display_name, h])
	caster.add_heart_demon(1)
	result["healed_total"] = total
	result["log"] = "%s 使出「%s」覆同欄：%s。" % [
		caster.display_name, skill.skill_name, "，".join(bits),
	]
	append_log(str(result["log"]))
	return result


## 正交相鄰一格、本方半場、格上空或僅屍位。前後改欄加心魔。
func can_move_to(actor: Combatant, to_x: int, to_y: int) -> bool:
	if actor == null or not actor.is_alive():
		return false
	var dx: int = absi(to_x - actor.grid_x)
	var dy: int = absi(to_y - actor.grid_y)
	if dx + dy != 1:
		return false
	if to_y < 0 or to_y >= GRID_H or to_x < 0 or to_x >= GRID_W:
		return false
	if actor.is_ally():
		if to_x > ally_max_x:
			return false
	else:
		if to_x < enemy_min_x:
			return false
	var occ: Combatant = get_at(to_x, to_y)
	if occ != null and occ.is_alive():
		return false
	return true


func list_move_cells(actor: Combatant) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if actor == null:
		return out
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	]
	for d in dirs:
		var p := Vector2i(actor.grid_x + d.x, actor.grid_y + d.y)
		if can_move_to(actor, p.x, p.y):
			out.append(p)
	return out


func perform_move(actor: Combatant, to_x: int, to_y: int) -> Dictionary:
	var result: Dictionary = {
		"ok": false,
		"from": Vector2i(actor.grid_x, actor.grid_y) if actor else Vector2i.ZERO,
		"to": Vector2i(to_x, to_y),
		"heart_demon_gained": 0,
		"log": "",
	}
	if not can_move_to(actor, to_x, to_y):
		result["log"] = "%s 無法移動至 (%d,%d)。" % [actor.display_name, to_x, to_y]
		append_log(str(result["log"]))
		return result
	var from_x: int = actor.grid_x
	var from_y: int = actor.grid_y
	var column_changed: bool = to_x != from_x
	actor.grid_x = to_x
	actor.grid_y = to_y
	var gained: int = 0
	if column_changed and actor.uses_heart_demon():
		actor.add_heart_demon(Combatant.MOVE_COLUMN_HEART_DEMON)
		gained = Combatant.MOVE_COLUMN_HEART_DEMON
	result["ok"] = true
	result["heart_demon_gained"] = gained
	var dir_word: String = "橫移"
	if column_changed:
		if actor.is_ally():
			dir_word = "前壓" if to_x > from_x else "後退"
		else:
			dir_word = "前壓" if to_x < from_x else "後退"
	if gained > 0:
		result["log"] = "%s %s至 (%d,%d)，心魔+%d（現 %d/%d）。" % [
			actor.display_name, dir_word, to_x, to_y, gained, actor.heart_demon, actor.max_heart_demon,
		]
	else:
		result["log"] = "%s %s至 (%d,%d)。" % [actor.display_name, dir_word, to_x, to_y]
	append_log(str(result["log"]))
	_mark_front_column_presence()
	return result


func heart_demon_ratio(c: Combatant) -> float:
	if c == null or not c.uses_heart_demon() or c.max_heart_demon <= 0:
		return 0.0
	return clampf(float(c.heart_demon) / float(c.max_heart_demon), 0.0, 1.0)


func can_start_sacrifice(actor: Combatant) -> bool:
	if sacrifice_done or sacrificed_victim_id != "":
		return false
	if actor == null or not actor.is_alive() or not actor.is_ally():
		return false
	return living(Combatant.CombatSide.ALLY).size() >= 1


func force_sacrifice_chance(actor: Combatant, victim: Combatant) -> float:
	var p: float = Combatant.SACRIFICE_FORCE_BASE
	p += Combatant.SACRIFICE_FORCE_ACTOR_WEIGHT * heart_demon_ratio(actor)
	p += Combatant.SACRIFICE_FORCE_VICTIM_WEIGHT * heart_demon_ratio(victim)
	if victim != null and victim.dao_path == Combatant.DAO_ALCHEMY:
		p -= Combatant.SACRIFICE_FORCE_ALCHEMY_PENALTY
	return clampf(p, Combatant.SACRIFICE_FORCE_CHANCE_MIN, Combatant.SACRIFICE_FORCE_CHANCE_MAX)


## 獻祭選角懸停用：自願＝必定成功；強逼依機率落六檔之一。
func sacrifice_success_preview(actor: Combatant, victim: Combatant) -> Dictionary:
	if actor == null or victim == null:
		return {"chance": 0.0, "tier": "極低", "is_self": false, "label": ""}
	if victim == actor:
		return {
			"chance": 1.0,
			"tier": "必定成功",
			"is_self": true,
			"label": "成功率 100%% · 英勇犧牲（隊友心魔 %s～+%s）" % [
				str(Combatant.SACRIFICE_SELF_WITNESS_DEMON_MIN),
				str(Combatant.SACRIFICE_SELF_WITNESS_DEMON_MAX),
			],
		}
	var chance: float = force_sacrifice_chance(actor, victim)
	var tier: String = force_sacrifice_tier(chance)
	return {
		"chance": chance,
		"tier": tier,
		"is_self": false,
		"label": "成功率約 %.0f%% · %s" % [chance * 100.0, tier],
	}


static func force_sacrifice_tier(chance: float) -> String:
	## 六檔：極低／低／中／高／極高／必定成功（必定僅自願）
	if chance >= 0.999:
		return "必定成功"
	if chance >= 0.72:
		return "極高"
	if chance >= 0.58:
		return "高"
	if chance >= 0.42:
		return "中"
	if chance >= 0.28:
		return "低"
	return "極低"


func roll_force_sacrifice(actor: Combatant, victim: Combatant) -> Dictionary:
	var chance: float = force_sacrifice_chance(actor, victim)
	var roll: float = rng.randf()
	var ok: bool = roll < chance
	return {
		"ok": ok,
		"chance": chance,
		"roll": roll,
		"log": "強逼擲骰：%.0f%%（擲 %.2f）→ %s" % [
			chance * 100.0, roll, "成功" if ok else "失敗",
		],
	}


## 強逼失敗：心魔債＋反噬，不死亡儀軌。
func perform_force_sacrifice_fail(actor: Combatant, victim: Combatant) -> Dictionary:
	var result: Dictionary = {"ok": false, "failed": true, "log": ""}
	if actor == null or victim == null:
		result["log"] = "強逼獻祭無效。"
		append_log(str(result["log"]))
		return result
	actor.add_heart_demon(Combatant.SACRIFICE_FORCE_FAIL_ACTOR_DEMON)
	victim.add_heart_demon(Combatant.SACRIFICE_FORCE_FAIL_VICTIM_DEMON)
	var backlash: int = maxi(6, int(floor(float(actor.max_hp) * 0.08)))
	var dealt: int = actor.apply_damage(backlash)
	result["backlash"] = dealt
	result["log"] = "強逼獻祭失敗——反噬。%s 心魔+%d、受傷 %d；%s 心魔+%d。" % [
		actor.display_name, Combatant.SACRIFICE_FORCE_FAIL_ACTOR_DEMON, dealt,
		victim.display_name, Combatant.SACRIFICE_FORCE_FAIL_VICTIM_DEMON,
	]
	append_log(str(result["log"]))
	check_battle_end()
	return result


func blood_rite_needs_enemy_target(victim: Combatant) -> bool:
	if victim == null:
		return false
	return victim.dao_path != Combatant.DAO_ALCHEMY


func describe_rite(victim: Combatant, rite: String) -> String:
	if victim == null:
		return ""
	match victim.dao_path:
		Combatant.DAO_BODY:
			if rite == Combatant.RITE_BLOOD:
				return "血祭「沉骨為彈」：對敵單體高傷（無視閃避）。"
			return "道基「鐵骸餘蔭」：生還者防+3、最大生命+20。"
		Combatant.DAO_SWORD:
			if rite == Combatant.RITE_BLOOD:
				return "血祭「問心絕影」：對敵單體必中高傷。"
			return "道基「殘鋒分刃」：生還者會心+12%、速+2、攻+3。"
		Combatant.DAO_ALCHEMY:
			if rite == Combatant.RITE_BLOOD:
				return "血祭「焚藥蝕陣」：傷全體敵並治療生還者。"
			return "道基「殘藥回流」：回合末回%d；每場一次血餘丹（治%d）。失去續命散以此代償。" % [
				Combatant.ALCHEMY_END_TURN_REGEN, Combatant.ALCHEMY_BLOOD_PILL_HEAL,
			]
		_:
			if rite == Combatant.RITE_BLOOD:
				return "血祭：對敵單體造成傷害。"
			return "道基：微幅強化生還者。"


## 成功獻祭。blood 且非药修時需 enemy_target；药修血祭可 null。
func perform_sacrifice_success(
	actor: Combatant,
	victim: Combatant,
	rite: String,
	enemy_target: Combatant = null,
	is_self: bool = true
) -> Dictionary:
	var result: Dictionary = {
		"ok": false,
		"rite": rite,
		"victim_id": victim.id if victim else "",
		"mods": [],
		"log": "",
	}
	if not can_start_sacrifice(actor):
		result["log"] = "本趟已獻祭過，或無法發起。"
		append_log(str(result["log"]))
		return result
	if victim == null or not victim.is_alive() or not victim.is_ally():
		result["log"] = "獻祭目標無效。"
		append_log(str(result["log"]))
		return result
	if rite != Combatant.RITE_BLOOD and rite != Combatant.RITE_DAO:
		result["log"] = "未知儀軌。"
		append_log(str(result["log"]))
		return result
	if rite == Combatant.RITE_BLOOD and blood_rite_needs_enemy_target(victim):
		if enemy_target == null or not enemy_target.is_alive() or enemy_target.is_ally():
			result["log"] = "血祭需要敵方目標。"
			append_log(str(result["log"]))
			return result

	var mode_word: String = "自願" if is_self else "強逼"
	append_log("【獻祭·%s】以 %s（%s）為牲，行%s。" % [
		mode_word, victim.display_name, victim.dao_path,
		"血祭" if rite == Combatant.RITE_BLOOD else "道基",
	])

	var effect_log: String = ""
	var mods: Array = []
	if rite == Combatant.RITE_BLOOD:
		effect_log = _apply_blood_rite(victim, enemy_target)
	else:
		var dao_result: Dictionary = _apply_dao_rite(victim)
		effect_log = str(dao_result.get("log", ""))
		mods = dao_result.get("mods", []) as Array

	# 心魔反應（受害者即將退場，不計）。自願＝英勇犧牲，隊友心魔隨機區間（可為負）。
	var spikes: Array = []
	for c in living(Combatant.CombatSide.ALLY):
		if c == victim:
			continue
		var delta: int = (
			rng.randi_range(
				Combatant.SACRIFICE_SELF_WITNESS_DEMON_MIN,
				Combatant.SACRIFICE_SELF_WITNESS_DEMON_MAX
			) if is_self
			else Combatant.SACRIFICE_FORCE_OK_DEMON_SPIKE
		)
		spikes.append({"id": c.id, "delta": delta})
		if delta >= 0:
			c.add_heart_demon(delta)
			if is_self:
				append_log("%s 目送英勇犧牲，心魔+%d（現 %d/%d）。" % [
					c.display_name, delta, c.heart_demon, c.max_heart_demon,
				])
			else:
				append_log("%s 目睹強逼獻祭，心魔+%d（現 %d/%d）。" % [
					c.display_name, delta, c.heart_demon, c.max_heart_demon,
				])
		else:
			c.reduce_heart_demon(-delta)
			append_log("%s 為犧牲所振，心魔%d（現 %d/%d）。" % [
				c.display_name, delta, c.heart_demon, c.max_heart_demon,
			])

	victim.hp = 0
	sacrifice_done = true
	sacrificed_victim_id = victim.id
	sacrificed_rite = rite
	sacrificed_dao = victim.dao_path
	result["ok"] = true
	result["mods"] = mods
	result["spike"] = spikes[0]["delta"] if not spikes.is_empty() else 0
	result["spikes"] = spikes
	result["log"] = "%s 已為牲退場。%s" % [victim.display_name, effect_log]
	append_log(str(result["log"]))
	check_battle_end()
	return result


func _apply_blood_rite(victim: Combatant, enemy_target: Combatant) -> String:
	match victim.dao_path:
		Combatant.DAO_BODY:
			var raw: int = int(floor(float(victim.max_hp) * 0.55)) + victim.attack_power
			var dmg: int = _deal_blood_damage(enemy_target, raw)
			return "沉骨為彈擊中 %s，造成 %d 傷。" % [enemy_target.display_name, dmg]
		Combatant.DAO_SWORD:
			var raw_s: int = int(floor(float(victim.attack_power) * 3.5 + 10.0))
			var dmg_s: int = _deal_blood_damage(enemy_target, raw_s)
			return "問心絕影貫穿 %s，造成 %d 傷（必中）。" % [enemy_target.display_name, dmg_s]
		Combatant.DAO_ALCHEMY:
			var raw_a: int = int(floor(float(victim.attack_power) * 1.2 + 5.0))
			var parts: PackedStringArray = PackedStringArray()
			for e in living(Combatant.CombatSide.ENEMY):
				var d: int = _deal_blood_damage(e, raw_a)
				parts.append("%s-%d" % [e.display_name, d])
			for a in living(Combatant.CombatSide.ALLY):
				if a == victim:
					continue
				var h: int = a.heal(Combatant.ALCHEMY_BLOOD_BURST_HEAL)
				parts.append("%s+血%d" % [a.display_name, h])
			return "焚藥蝕陣：" + "，".join(parts) + "。"
		_:
			var raw_d: int = victim.attack_power * 2
			var dmg_d: int = _deal_blood_damage(enemy_target, raw_d)
			return "血祭擊中 %s，%d 傷。" % [enemy_target.display_name, dmg_d]


func _deal_blood_damage(target: Combatant, raw: int) -> int:
	if target == null or not target.is_alive():
		return 0
	var dmg: int = maxi(1, raw - target.defense)
	return target.apply_damage(dmg)


func _apply_dao_rite(victim: Combatant) -> Dictionary:
	var mods: Array = []
	var log: String = ""
	match victim.dao_path:
		Combatant.DAO_BODY:
			mods.append({"id": "body_shade", "defense": 1, "max_hp": 5})
			_buff_survivors_body(1, 5, victim)
			log = "鐵骸餘蔭附體：生還者防+1、最大生命+5。"
		Combatant.DAO_SWORD:
			mods.append({"id": "sword_edge", "crit_chance": 0.12, "speed": 2, "attack_power": 1})
			_buff_survivors_sword(0.12, 2, 1, victim)
			log = "殘鋒分刃：生還者會心+12%、速+2、攻+1。"
		Combatant.DAO_ALCHEMY:
			mods.append({
				"id": "alchemy_dregs",
				"end_turn_regen": Combatant.ALCHEMY_END_TURN_REGEN,
				"blood_pill_charges_per_battle": 1,
			})
			end_turn_hp_regen = Combatant.ALCHEMY_END_TURN_REGEN
			blood_pill_charges = 1
			log = "殘藥回流：失去續命散，改以回合末回%d、每場血餘丹（治%d）代償。" % [
				Combatant.ALCHEMY_END_TURN_REGEN, Combatant.ALCHEMY_BLOOD_PILL_HEAL,
			]
		_:
			mods.append({"id": "generic", "attack_power": 1})
			for c in living(Combatant.CombatSide.ALLY):
				if c != victim:
					c.attack_power += 1
			log = "殘道餘息：生還者攻+1。"
	return {"mods": mods, "log": log}


func _buff_survivors_body(def_add: int, hp_add: int, exclude: Combatant = null) -> void:
	for c in living(Combatant.CombatSide.ALLY):
		if c == exclude:
			continue
		c.defense += def_add
		c.max_hp += hp_add
		c.hp = mini(c.max_hp, c.hp + hp_add)


func _buff_survivors_sword(crit_add: float, spd_add: int, atk_add: int, exclude: Combatant = null) -> void:
	for c in living(Combatant.CombatSide.ALLY):
		if c == exclude:
			continue
		c.crit_chance = clampf(c.crit_chance + crit_add, 0.0, 0.95)
		c.speed += spd_add
		c.attack_power += atk_add


func apply_expedition_mod_dict(mod: Dictionary) -> void:
	var id: String = str(mod.get("id", ""))
	match id:
		"body_shade":
			_buff_survivors_body(int(mod.get("defense", 3)), int(mod.get("max_hp", 20)))
		"sword_edge":
			_buff_survivors_sword(
				float(mod.get("crit_chance", 0.12)),
				int(mod.get("speed", 2)),
				int(mod.get("attack_power", 3))
			)
		"alchemy_dregs":
			end_turn_hp_regen = int(mod.get("end_turn_regen", Combatant.ALCHEMY_END_TURN_REGEN))
			blood_pill_charges = int(mod.get("blood_pill_charges_per_battle", 1))
		"generic":
			for c in living(Combatant.CombatSide.ALLY):
				c.attack_power += int(mod.get("attack_power", 2))


func use_blood_pill(caster: Combatant, target: Combatant) -> Dictionary:
	var result: Dictionary = {"ok": false, "healed": 0, "log": ""}
	if blood_pill_charges <= 0:
		result["log"] = "本場血餘丹已用盡。"
		append_log(str(result["log"]))
		return result
	if caster == null or not caster.is_alive() or not caster.is_ally():
		result["log"] = "無法使用血餘丹。"
		append_log(str(result["log"]))
		return result
	if target == null or not target.is_alive() or not target.is_ally():
		result["log"] = "血餘丹需選定存活我方。"
		append_log(str(result["log"]))
		return result
	blood_pill_charges -= 1
	var healed: int = target.heal(Combatant.ALCHEMY_BLOOD_PILL_HEAL)
	result["ok"] = true
	result["healed"] = healed
	result["log"] = "%s 服下血餘丹，為 %s 續 %d（HP %d/%d）。餘次 %d。" % [
		caster.display_name, target.display_name, healed, target.hp, target.max_hp, blood_pill_charges,
	]
	append_log(str(result["log"]))
	return result


func perform_breathe(actor: Combatant) -> Dictionary:
	var was_full: bool = actor.is_heart_demon_full()
	var was_possessed: bool = actor.possessed
	var relieved: int = actor.breathe()
	actor.add_or_refresh_status(
		Combatant.STATUS_FORTIFY,
		Combatant.BREATHE_FORTIFY_TURNS,
		1,
		Combatant.BREATHE_FORTIFY_DEFENSE
	)
	var result: Dictionary = {
		"actor_id": actor.id,
		"relieved": relieved,
		"heart_demon": actor.heart_demon,
		"fortify": Combatant.BREATHE_FORTIFY_DEFENSE,
		"log": "%s 調息，心魔消退 %d，並得短暫守勢（防+%d）（現 %d/%d）。" % [
			actor.display_name, relieved, Combatant.BREATHE_FORTIFY_DEFENSE,
			actor.heart_demon, actor.max_heart_demon,
		],
	}
	if was_full:
		result["log"] = "%s 強行調息，心魔消退 %d，守勢防+%d（現 %d/%d）。" % [
			actor.display_name, relieved, Combatant.BREATHE_FORTIFY_DEFENSE,
			actor.heart_demon, actor.max_heart_demon,
		]
	if not actor.uses_heart_demon():
		result["log"] = "%s 調息片刻，守勢防+%d。" % [
			actor.display_name, Combatant.BREATHE_FORTIFY_DEFENSE,
		]
	append_log(str(result["log"]))
	if was_possessed and not actor.possessed:
		append_log("【澄醒】%s 心魔降至閾內，入魔暫解。" % actor.display_name)
	return result


## 入魔者回合開始：抽 none / 澄明 / 五態之一。
func roll_possession_turn(actor: Combatant) -> Dictionary:
	var result: Dictionary = {
		"ok": false,
		"affliction": "",
		"forced_end": false,
		"log": "",
	}
	if actor == null or not actor.is_alive() or not actor.uses_heart_demon():
		return result
	actor.try_enter_possession()
	if not actor.possessed:
		return result

	result["ok"] = true
	var roll: float = rng.randf()
	var affliction: String = Combatant.AFFLICTION_NONE
	if roll < Combatant.POSSESSION_ROLL_NONE:
		affliction = Combatant.AFFLICTION_NONE
	elif roll < Combatant.POSSESSION_ROLL_NONE + Combatant.POSSESSION_ROLL_CLARITY:
		affliction = Combatant.AFFLICTION_CLARITY
	else:
		var pool: Array[String] = [
			Combatant.AFFLICTION_DEVOUR,
			Combatant.AFFLICTION_RAGE,
			Combatant.AFFLICTION_COWARD,
			Combatant.AFFLICTION_FALSE_IMMORTAL,
			Combatant.AFFLICTION_DRAG,
		]
		affliction = pool[rng.randi() % pool.size()]

	actor.turn_affliction = affliction
	result["affliction"] = affliction

	match affliction:
		Combatant.AFFLICTION_NONE:
			result["log"] = "【入魔】%s 本動心魔沉寂——尚可自持。" % actor.display_name
			append_log(str(result["log"]))
		Combatant.AFFLICTION_CLARITY:
			actor.apply_clarity_dao_heart()
			result["log"] = "【澄明道心】%s 一念破魔，心魔落至 %d，入魔解除。" % [
				actor.display_name, actor.heart_demon,
			]
			append_log(str(result["log"]))
		Combatant.AFFLICTION_DEVOUR:
			result["log"] = "【噬心】%s 心魔張口，敵我不分。" % actor.display_name
			append_log(str(result["log"]))
			var atk: Dictionary = _possession_forced_attack(actor)
			result["forced_end"] = true
			result["attack"] = atk
		Combatant.AFFLICTION_RAGE:
			result["log"] = "【狂煞】%s 殺意成潮（本動傷害↑、受傷↑）。" % actor.display_name
			append_log(str(result["log"]))
		Combatant.AFFLICTION_COWARD:
			result["log"] = "【怯竅】%s 道心潰散，本動無法出手。" % actor.display_name
			append_log(str(result["log"]))
			result["forced_end"] = true
		Combatant.AFFLICTION_FALSE_IMMORTAL:
			result["log"] = "【偽仙自矜】%s 拒受續命，唯餘自矜一擊。" % actor.display_name
			append_log(str(result["log"]))
		Combatant.AFFLICTION_DRAG:
			result["log"] = "【同墮牽引】%s 要把同伴拖下水。" % actor.display_name
			append_log(str(result["log"]))
			for c in living(Combatant.CombatSide.ALLY):
				if c == actor:
					continue
				c.add_heart_demon(Combatant.DRAG_ALLY_HEART_DEMON)
				append_log("%s 受牽引，心魔+%d（現 %d/%d）。" % [
					c.display_name, Combatant.DRAG_ALLY_HEART_DEMON,
					c.heart_demon, c.max_heart_demon,
				])
		_:
			pass
	return result


func _possession_forced_attack(actor: Combatant) -> Dictionary:
	var empty: Dictionary = {}
	var skill: SkillData = actor.first_attack_skill()
	if skill == null:
		return empty
	var candidates: Array[Combatant] = []
	for c in all_living():
		if c != actor:
			candidates.append(c)
	if candidates.is_empty():
		return empty
	var target: Combatant = candidates[rng.randi() % candidates.size()]
	append_log("%s 對 %s 強制出手！" % [actor.display_name, target.display_name])
	return perform_skill(actor, target, skill)


## 相容舊測試名稱：滿心魔時改走入魔噬心強制攻擊（不再大幅回落）。
func try_collapse_act(actor: Combatant) -> Dictionary:
	if actor == null or not actor.is_alive():
		return {}
	actor.heart_demon = maxi(actor.heart_demon, Combatant.POSSESSION_THRESHOLD)
	actor.try_enter_possession()
	actor.turn_affliction = Combatant.AFFLICTION_DEVOUR
	var atk: Dictionary = _possession_forced_attack(actor)
	atk["collapsed"] = not atk.is_empty()
	return atk


func enemy_ai_act() -> Dictionary:
	var attacker: Combatant = current_actor()
	if attacker == null or attacker.is_ally():
		return {}
	var choice: Dictionary = _pick_enemy_action(attacker)
	if choice.is_empty():
		# 射程內無人：對最近我方硬打（以命換距／撲擊）
		choice = _pick_enemy_fallback_melee(attacker)
	if choice.is_empty():
		append_log("%s 找不到可攻擊目標，空過。" % attacker.display_name)
		return {}
	return perform_skill(attacker, choice["target"], choice["skill"])


func _pick_enemy_action(attacker: Combatant) -> Dictionary:
	## 暗黑地牢式：評分只作權重，再加權隨機，避免永遠點同一人。
	var options: Array[Dictionary] = []
	for skill in attacker.skills:
		if skill == null or skill.is_heal():
			continue
		var targets: Array[Combatant] = Targeting.valid_targets(self, attacker, skill)
		for t in targets:
			var score: float = _score_enemy_target(attacker, t, skill)
			var weight: float = maxf(2.0, score + 12.0 + rng.randf() * 18.0)
			options.append({"target": t, "skill": skill, "weight": weight})
	return _weighted_pick_action(options)


## 無合法射程目標時：對我方加權隨機撲擊（偏近欄）。
func _pick_enemy_fallback_melee(attacker: Combatant) -> Dictionary:
	var skill: SkillData = attacker.first_attack_skill()
	if skill == null:
		return {}
	var options: Array[Dictionary] = []
	for t in living(Combatant.CombatSide.ALLY):
		var span: int = Targeting.column_span(attacker, t)
		var weight: float = 24.0 / float(maxi(1, span)) + rng.randf() * 10.0
		options.append({"target": t, "skill": skill, "weight": weight})
	var pick: Dictionary = _weighted_pick_action(options)
	if pick.is_empty():
		return {}
	append_log("%s 撲出射程，強襲 %s！" % [
		attacker.display_name, (pick["target"] as Combatant).display_name,
	])
	return pick


func _weighted_pick_action(options: Array[Dictionary]) -> Dictionary:
	if options.is_empty():
		return {}
	var total: float = 0.0
	for opt in options:
		total += float(opt.get("weight", 1.0))
	if total <= 0.0:
		return options[rng.randi() % options.size()]
	var roll: float = rng.randf() * total
	var acc: float = 0.0
	for opt in options:
		acc += float(opt.get("weight", 1.0))
		if roll <= acc:
			return {"target": opt["target"], "skill": opt["skill"]}
	var last: Dictionary = options[options.size() - 1]
	return {"target": last["target"], "skill": last["skill"]}


func _score_enemy_target(attacker: Combatant, target: Combatant, skill: SkillData) -> float:
	var score: float = 8.0
	# 殘血略優先，但權重壓低以免鎖定一人
	var hp_ratio: float = float(target.hp) / float(maxi(1, target.max_hp))
	score += (1.0 - hp_ratio) * 18.0
	score += float(6 - mini(6, target.effective_defense()))
	# 職業偏好輕微（不再狂點藥修）
	if target.dao_path == Combatant.DAO_ALCHEMY:
		score += 3.0
	elif target.dao_path == Combatant.DAO_SWORD:
		score += 2.0
	elif target.dao_path == Combatant.DAO_BODY:
		score += 1.0
	if target.grid_y == attacker.grid_y:
		score += 3.0
	if skill.power_multiplier >= 1.1 and hp_ratio > 0.55:
		score += 4.0
	# 嘲諷：大幅提高被選權重（暗黑地牢式吸刀）
	if target.has_status(Combatant.STATUS_TAUNT):
		score *= Combatant.TAUNT_AI_WEIGHT_MULT
	if attacker.ai_profile == "boss_heart_mark":
		if String(skill.skill_id) == "heart_mark":
			score += float(target.heart_demon) * 4.0
			if target.grid_x <= ally_max_x and target.grid_x == 0:
				score += 2.0
		else:
			score += 1.0
	if attacker.ai_profile == "elite_windup" and skill.requires_windup:
		score += 28.0
		var row_n: int = 0
		for a in living(Combatant.CombatSide.ALLY):
			if a.grid_y == attacker.grid_y:
				row_n += 1
		score += float(row_n) * 8.0
	return score


static func _spawn_from_spec(spec: Dictionary, side: Combatant.CombatSide) -> Combatant:
	var x: int = int(spec.get("x", 0))
	var y: int = int(spec.get("y", 0))
	var stats: Dictionary = spec.duplicate(true)
	stats.erase("id")
	stats.erase("name")
	stats.erase("x")
	stats.erase("y")
	return Combatant.new(
		str(spec.get("id", "unit")),
		str(spec.get("name", "無名")),
		side,
		x,
		y,
		stats
	)


static func make_party_allies() -> Array[Combatant]:
	var allies: Array[Combatant] = []
	# 站位（1-index 欄*排 → 0-index）：劍 2*2、體 2*3、藥 1*2
	allies.append(Combatant.new(
		"ally_sword", "青煙", Combatant.CombatSide.ALLY, 1, 1,
		{
			"dao_path": Combatant.DAO_SWORD,
			"max_hp": 21, "attack_power": 5, "defense": 1,
			"dodge_chance": 0.22, "crit_chance": 0.28, "crit_multiplier": 2.1,
			"heart_demon": 18, "max_heart_demon": 100, "speed": 16,
			"skills": _sword_skills(),
		}
	))
	allies.append(Combatant.new(
		"ally_body", "墨淵", Combatant.CombatSide.ALLY, 1, 2,
		{
			"dao_path": Combatant.DAO_BODY,
			"max_hp": 30, "attack_power": 5, "defense": 2,
			"dodge_chance": 0.08, "crit_chance": 0.1, "crit_multiplier": 1.6,
			"heart_demon": 0, "max_heart_demon": 100, "speed": 10,
			"skills": _body_skills(),
		}
	))
	allies.append(Combatant.new(
		"ally_alchemy", "苦葵", Combatant.CombatSide.ALLY, 0, 1,
		{
			"dao_path": Combatant.DAO_ALCHEMY,
			"max_hp": 22, "attack_power": 4, "defense": 1,
			"dodge_chance": 0.12, "crit_chance": 0.12, "crit_multiplier": 1.5,
			"heart_demon": 10, "max_heart_demon": 100, "speed": 12,
			"skills": _alchemy_skills(),
		}
	))
	return allies


static func _sword_skills() -> Array:
	var basic := SkillData.make_attack(
		"smoke_pierce", "殘影刺",
		"穩妥中距一擊。", 1.0, 1, 2
	)
	var heavy := SkillData.make_attack(
		"ask_blade", "問心斬",
		"強力一擊，逼出自身心魔。", 1.35, 1, 2
	)
	heavy.self_heart_demon = 6
	var focus := SkillData.new()
	focus.skill_id = &"sword_focus"
	focus.skill_name = "凝鋒"
	focus.description = "集氣：數回合內輸出提升。"
	focus.target_type = SkillData.TargetType.SELF
	focus.effect_kind = SkillData.EffectKind.BUFF
	focus.apply_focus_turns = 3
	focus.range_min = 0
	focus.range_max = 0
	return [basic, heavy, focus]


static func _body_skills() -> Array:
	var mark := SkillData.make_attack(
		"pulse_fist", "鎮脈拳",
		"近戰一擊並施加易傷。", 1.0, 1, 1
	)
	mark.apply_vulnerable_turns = 2
	var taunt := SkillData.new()
	taunt.skill_id = &"bone_guard"
	taunt.skill_name = "沉骨守"
	taunt.description = "嘲諷敵人並短暫提高自身防禦。"
	taunt.target_type = SkillData.TargetType.SELF
	taunt.effect_kind = SkillData.EffectKind.BUFF
	taunt.apply_taunt_turns = 2
	taunt.apply_fortify_turns = 2
	taunt.fortify_defense = 1
	taunt.range_min = 0
	taunt.range_max = 0
	var smash := SkillData.make_attack(
		"earth_rift", "裂地撼",
		"近戰破勢，並給自己反震。", 0.9, 1, 1
	)
	smash.apply_break_turns = 2
	smash.apply_countershock_stacks = 1
	return [mark, taunt, smash]


static func _alchemy_skills() -> Array:
	var heal := SkillData.make_heal(
		"life_dregs", "續命散",
		"單體治療，並壓下少許心魔。", 7
	)
	heal.heal_heart_demon = 3
	var col := SkillData.make_heal(
		"mist_salve", "霧療散",
		"治療同欄全體（量較小）。", 3
	)
	col.target_type = SkillData.TargetType.ALLY_COLUMN
	var poison := SkillData.make_attack(
		"toxin_needle", "試毒針",
		"遠距帶毒，可疊層。", 0.85, 1, 3
	)
	poison.apply_poison_stacks = 2
	return [heal, col, poison]


static func make_battle_from_encounter(
	enc: EncounterData,
	p_seed: int = 42,
	exclude_ally_ids: Array = []
) -> BattleState:
	var state := BattleState.new(p_seed)
	state.encounter_id = enc.id
	state.encounter_title = enc.title
	state.encounter_is_boss = enc.is_boss
	var exclude: Dictionary = {}
	for eid in exclude_ally_ids:
		exclude[str(eid)] = true
	for ally in make_party_allies():
		if exclude.has(ally.id):
			continue
		state.add_combatant(ally)
	for spec in enc.enemy_specs:
		state.add_combatant(_spawn_from_spec(spec, Combatant.CombatSide.ENEMY))
	state.append_log("%s" % enc.title)
	state.append_log(enc.intro)
	state.append_log("射程生效：体修近戰／剑修中距／药修可遠。心魔過百入魔。可獻祭——每趟一次。")
	state.begin_battle()
	return state


## 相容舊測試／快速開第一關。
static func make_demo_battle(p_seed: int = 42) -> BattleState:
	var campaign: Array[EncounterData] = EncounterData.campaign()
	return make_battle_from_encounter(campaign[0], p_seed)
