class_name BattleState
extends RefCounted
## 2×3＋3×3 戰場：左我方 2 欄、右敵方 3 欄（總寬 5、高 3）；射程站位、速度序、心魔走火、共業、敵 AI、勝負判定。

const GRID_W: int = 5
const GRID_H: int = 3
const ALLY_MAX_X: int = 1
const ENEMY_MIN_X: int = 2 ## 敵佔欄 2–4；出征／戰鬥上限 4 人（見 GameSession）

## 共業（見 docs/COMBAT_MATH.md §11）
const KARMA_ALLY_CRIT_PER_TIER: float = 0.04
const KARMA_ENEMY_CRIT_BONUS: float = 0.03
const KARMA_ENEMY_DAMAGE_MULT: float = 1.06
const KARMA_BREATHE_RELIEF_MULT: float = 0.6
const KARMA_TIER_TRANSITION_SEC: float = 0.4
const KARMA_TIER_NAMES: PackedStringArray = ["清平", "動搖", "沉淪", "亂魔"]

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

## 動態半場界線（回合末：敵當下首列無人則前推一欄）。
var ally_max_x: int = ALLY_MAX_X
var enemy_min_x: int = ENEMY_MIN_X

## 探險級獻祭殘響（由 Controller 帶入／寫回）。
var sacrifice_done: bool = false
var end_turn_hp_regen: int = 0
var blood_pill_charges: int = 0
## 本場成功獻祭的受害者 id（空＝無）。
var sacrificed_victim_id: String = ""
var sacrificed_rite: String = ""
var sacrificed_dao: String = ""
## 本趟自願殉隊問詢是否已用過（接或拒）。
var voluntary_offer_used: bool = false
## 本場已問過自願的角色 id。
var voluntary_asked_ids: Dictionary = {}
## 藥祭殘響：靈石結算倍率（1＝無懲罰）。
var spirit_stone_mult: float = 1.0
## UI 飄字：持續傷害等（{unit_id, kind, damage, stacks}）
var pending_float: Dictionary = {}

## 共業：顯示用即時平均；檔位／戰鬥修正僅回合末（與開場）鎖定。
var karma_value: int = 0
var karma_tier: int = 0
var karma_prev_tier: int = 0
var karma_tier_just_changed: bool = false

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


## 回合末：敵當下首列無人 → 界線前推一欄（每回合最多一次呼叫＝最多一欄）；全員心魔減量。最多推到敵僅餘一欄。
func try_push_frontier() -> Dictionary:
	var result: Dictionary = {"pushed": false, "log": ""}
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
	result["log"] = "敵前線清空——我方界線前推至欄%d（敵起欄%d）。心魔消退：%s。" % [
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
	lock_karma_tier(true)
	phase_machine.change(BattlePhase.Phase.ROUND_START)
	_enter_round_start()


func begin_round() -> void:
	_enter_round_start()


func compute_karma_value() -> int:
	var living_allies: Array[Combatant] = living(Combatant.CombatSide.ALLY)
	if living_allies.is_empty():
		return karma_value
	var sum: int = 0
	for c in living_allies:
		sum += c.heart_demon
	return int(round(float(sum) / float(living_allies.size())))


func refresh_karma_preview() -> int:
	karma_value = compute_karma_value()
	return karma_value


static func karma_tier_from_value(value: int) -> int:
	var v: int = clampi(value, 0, 100)
	if v <= 24:
		return 0
	if v <= 49:
		return 1
	if v <= 74:
		return 2
	return 3


static func karma_tier_name(tier: int) -> String:
	var t: int = clampi(tier, 0, KARMA_TIER_NAMES.size() - 1)
	return str(KARMA_TIER_NAMES[t])


func lock_karma_tier(announce: bool = true) -> void:
	refresh_karma_preview()
	var new_tier: int = karma_tier_from_value(karma_value)
	karma_tier_just_changed = new_tier != karma_tier
	karma_prev_tier = karma_tier
	karma_tier = new_tier
	if announce:
		append_log("共業 %d · %s" % [karma_value, karma_tier_name(karma_tier)])


func karma_mods() -> Dictionary:
	return {
		"ally_crit_bonus": float(karma_tier) * KARMA_ALLY_CRIT_PER_TIER,
		"enemy_crit_bonus": KARMA_ENEMY_CRIT_BONUS if karma_tier >= 1 else 0.0,
		"enemy_damage_mult": KARMA_ENEMY_DAMAGE_MULT if karma_tier >= 2 else 1.0,
	}


func karma_breathe_relief_mult() -> float:
	return KARMA_BREATHE_RELIEF_MULT if karma_tier >= 3 else 1.0


func possessed_ally_count() -> int:
	var n: int = 0
	for c in living(Combatant.CombatSide.ALLY):
		if c.possessed:
			n += 1
	return n


func _enter_round_start() -> void:
	if is_ended():
		return
	phase_machine.change(BattlePhase.Phase.ROUND_START)
	turn_order.build_queue(all_living())
	append_log("--- 第 %d 回合 · 速度序：%s ---" % [round_index, turn_order.order_label(false)])
	_enter_turn_start()


func _enter_turn_start() -> void:
	if is_ended():
		return
	phase_machine.change(BattlePhase.Phase.TURN_START)
	var actor: Combatant = turn_order.pop_next()
	if actor == null:
		_enter_round_end()
		return
	pending_float = {}
	_settle_turn_start_debts(actor)
	if check_battle_end():
		return
	if not actor.is_alive():
		append_log("%s 血償討命。" % actor.display_name)
		finish_actor_turn()
		return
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
	append_log("輪到：%s（速%d）" % [actor.display_name, actor.effective_speed()])
	if actor.is_ally():
		phase_machine.change(BattlePhase.Phase.PLAYER_TURN)
	else:
		phase_machine.change(BattlePhase.Phase.ENEMY_TURN)


func _enter_round_end() -> void:
	if is_ended():
		return
	phase_machine.change(BattlePhase.Phase.ROUND_END)
	try_push_frontier()
	lock_karma_tier(true)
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
		_after_gaiming_cast(caster, target, sd, result)
		check_battle_end()
		return result
	if sd != null and sd.target_type == SkillData.TargetType.ENEMY_ROW:
		var row_r: Dictionary = _perform_row_attack(caster, target, sd)
		_after_skill_side_effects(caster, sd)
		_after_gaiming_cast(caster, target, sd, row_r)
		check_battle_end()
		return row_r
	if sd != null and sd.is_self_cast():
		target = caster
	var result2: Dictionary = CombatMath.resolve_skill(rng, caster, target, skill, karma_mods())
	append_log(str(result2.get("log", "")))
	_try_junshi_followup(caster, target, sd, result2)
	_after_skill_side_effects(caster, sd)
	_after_gaiming_cast(caster, target, sd, result2)
	check_battle_end()
	return result2


## 軍勢：施放 20%；若本次擊殺再＋30%，對另一存活敵追擊同技一刀。
func _try_junshi_followup(
	caster: Combatant,
	primary: Combatant,
	sd: SkillData,
	result: Dictionary
) -> void:
	if caster == null or not caster.is_alive() or sd == null or not sd.junshi_enabled:
		return
	if sd.is_heal() or sd.is_buff() or sd.is_self_cast():
		return
	var killed := false
	if primary != null and not primary.is_alive():
		killed = true
	elif int(result.get("damage_dealt", 0)) > 0 and primary != null and primary.hp <= 0:
		killed = true
	var chance: float = GameSession.JUNSHI_CAST_CHANCE
	if killed:
		chance += GameSession.JUNSHI_KILL_BONUS
	if rng.randf() >= chance:
		return
	var foes: Array[Combatant] = []
	for c in living(Combatant.CombatSide.ENEMY if caster.is_ally() else Combatant.CombatSide.ALLY):
		if primary != null and c.id == primary.id:
			continue
		if Targeting.can_target(sd, caster, c):
			foes.append(c)
	if foes.is_empty():
		## 射程外：仍允許對任一存活敵硬追（軍勢不講禮）
		for c in living(Combatant.CombatSide.ENEMY if caster.is_ally() else Combatant.CombatSide.ALLY):
			if primary != null and c.id == primary.id:
				continue
			foes.append(c)
	if foes.is_empty():
		return
	var next: Combatant = foes[rng.randi() % foes.size()]
	## 追擊不再付自傷／心魔代價（已在首段施放結算）
	var follow_sk: SkillData = sd.duplicate(true) as SkillData
	if follow_sk != null:
		follow_sk.self_hp_cost = 0
		follow_sk.self_heart_demon = 0
		follow_sk.junshi_enabled = false
	var follow: Dictionary = CombatMath.resolve_attack(
		rng, caster, next, follow_sk if follow_sk else sd, karma_mods()
	)
	follow["junshi"] = true
	result["junshi_followup"] = follow
	result["junshi_target_id"] = next.id
	append_log("〔軍勢〕%s 刃勢未收，再襲 %s！" % [caster.display_name, next.display_name])
	append_log(str(follow.get("log", "")))
	if int(result.get("damage_dealt", 0)) >= 0:
		result["damage_dealt"] = int(result.get("damage_dealt", 0)) + int(follow.get("damage_dealt", 0))
	if bool(follow.get("crit", false)):
		result["crit"] = true


func _begin_windup(caster: Combatant, target: Combatant, skill: SkillData) -> Dictionary:
	var tid: String = target.id if target != null else ""
	caster.windup_pending = {
		"skill_id": String(skill.skill_id),
		"target_id": tid,
		"target_name": target.display_name if target != null else "",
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


func _settle_turn_start_debts(actor: Combatant) -> void:
	if actor == null or not actor.is_alive():
		return
	if actor.pending_heal > 0:
		var want: int = actor.pending_heal
		actor.pending_heal = 0
		var got: int = actor.heal(want)
		if got > 0:
			append_log("〔續汞〕%s 殘藥再癒 %d（HP %d/%d）。" % [
				actor.display_name, got, actor.hp, actor.max_hp,
			])
	if actor.has_status(Combatant.STATUS_XUECHANG) or actor.blood_debt > 0:
		var paid: int = actor.settle_blood_debt()
		if paid > 0:
			append_log("〔血償〕%s 結算延遲傷 %d（HP %d/%d）。" % [
				actor.display_name, paid, actor.hp, actor.max_hp,
			])


func _after_gaiming_cast(
	caster: Combatant,
	target: Combatant,
	sd: SkillData,
	result: Dictionary
) -> void:
	if caster == null or sd == null:
		return
	var hit_enemy: bool = (
		sd.is_enemy_target()
		and not bool(result.get("dodged", false))
		and (
			int(result.get("damage_dealt", 0)) > 0
			or int(result.get("healed_total", -1)) < 0
		)
	)
	if sd.is_enemy_target() and not bool(result.get("dodged", false)):
		if result.has("hits"):
			hit_enemy = false
			for h in result.get("hits", []):
				if h is Dictionary and not bool((h as Dictionary).get("dodged", false)):
					hit_enemy = true
					break
		else:
			hit_enemy = true
	## 負面
	if sd.alter_negative == "噬心" and hit_enemy:
		_trigger_shixin(caster)
	if sd.alter_negative == "泥濘" and caster.is_alive():
		caster.add_or_refresh_status(
			Combatant.STATUS_MUD, GameSession.HOUTU_NINING_TURNS, 1, -GameSession.HOUTU_NINING_SPEED
		)
		append_log("〔泥濘〕%s 腳步發沉（速−%d，%d回）。" % [
			caster.display_name, GameSession.HOUTU_NINING_SPEED, GameSession.HOUTU_NINING_TURNS,
		])
	if sd.alter_negative == "汞逆" and caster.is_alive() and caster.uses_heart_demon():
		caster.add_heart_demon(GameSession.KUGONG_NINI_DEMON)
		append_log("〔汞逆〕%s 心魔+%d（現 %d/%d）。" % [
			caster.display_name, GameSession.KUGONG_NINI_DEMON,
			caster.heart_demon, caster.max_heart_demon,
		])
	## 正面（施放後）
	if sd.xuezhai_on_hit and hit_enemy and caster.is_alive():
		var gain: int = GameSession.TUNREN_XUEZHAI_HIT_STACKS
		var killed: bool = target != null and not target.is_alive()
		if result.has("hits"):
			killed = false
			for h2 in result.get("hits", []):
				if h2 is Dictionary:
					var hid: String = str((h2 as Dictionary).get("defender_id", ""))
					var foe: Combatant = get_by_id(hid)
					if foe != null and not foe.is_alive():
						killed = true
						break
		if killed:
			gain += GameSession.TUNREN_XUEZHAI_KILL_STACKS
		caster.add_xuezhai_stacks(gain)
		append_log("〔血債〕%s 疊至 %d 層。" % [
			caster.display_name, caster.get_status_stacks(Combatant.STATUS_XUEZHAI),
		])
	if sd.xuechang_on_cast and caster.is_alive():
		caster.add_or_refresh_status(Combatant.STATUS_XUECHANG, 99)
		append_log("〔血償〕%s 開始記帳。" % caster.display_name)
	if sd.panjian_on_cast and caster.is_alive():
		caster.add_or_refresh_status(
			Combatant.STATUS_PANJIAN, GameSession.HOUTU_PANJIAN_TURNS
		)
		append_log("〔磐減〕%s 沉土待打。" % caster.display_name)
	if sd.self_shield_ratio > 0.0 and caster.is_alive():
		var sh: int = maxi(1, int(round(float(caster.max_hp) * sd.self_shield_ratio)))
		caster.add_shield(sh, maxi(1, sd.self_shield_turns))
		append_log("〔護層〕%s 得盾 %d。" % [caster.display_name, sh])
	if sd.ally_shield_ratio > 0.0:
		var ward_t: Combatant = target if target != null else caster
		if ward_t != null and ward_t.is_alive() and ward_t.is_ally() == caster.is_ally():
			var ash: int = maxi(1, int(round(float(ward_t.max_hp) * sd.ally_shield_ratio)))
			ward_t.add_shield(ash, maxi(1, sd.ally_shield_turns))
			append_log("〔泥牆〕%s 得薄盾 %d。" % [ward_t.display_name, ash])
	if sd.xinian_demon > 0:
		var nt: Combatant = target if target != null else caster
		if nt != null and nt.uses_heart_demon():
			var rel: int = nt.reduce_heart_demon(sd.xinian_demon)
			if rel > 0:
				append_log("〔洗念〕%s 心魔−%d。" % [nt.display_name, rel])
	if sd.fenji_enabled:
		_try_fenji(caster, target, sd)
	if sd.bengquan_step and caster.is_alive():
		_try_bengquan_step(caster)
	if int(result.get("lifesteal", 0)) > 0:
		append_log("〔飲血〕%s 回血 %d。" % [caster.display_name, int(result["lifesteal"])])


func _trigger_shixin(caster: Combatant) -> void:
	var others: Array[Combatant] = []
	for c in living(caster.side):
		if c != caster and c.uses_heart_demon():
			others.append(c)
	if others.is_empty():
		return
	var victim: Combatant = others[rng.randi() % others.size()]
	victim.add_heart_demon(GameSession.TUNREN_SHIXIN_DEMON)
	append_log("〔噬心〕%s 的刀氣撕到 %s，心魔+%d（現 %d/%d）。" % [
		caster.display_name, victim.display_name, GameSession.TUNREN_SHIXIN_DEMON,
		victim.heart_demon, victim.max_heart_demon,
	])


func _try_bengquan_step(caster: Combatant) -> void:
	var nx: int = caster.grid_x + (1 if caster.is_ally() else -1)
	var ny: int = caster.grid_y
	if not can_move_to(caster, nx, ny):
		return
	caster.grid_x = nx
	caster.grid_y = ny
	append_log("〔崩拳〕%s 踏前至 (%d,%d)。" % [caster.display_name, nx, ny])


func _try_fenji(caster: Combatant, target: Combatant, sd: SkillData) -> void:
	if rng.randf() >= GameSession.KUGONG_FENJI_CHANCE:
		return
	var anchor: Combatant = target if target != null else caster
	if anchor == null:
		return
	var mates: Array[Combatant] = []
	for c in living(caster.side):
		if c != anchor and c.grid_x == anchor.grid_x:
			mates.append(c)
	if mates.is_empty():
		return
	var other: Combatant = mates[rng.randi() % mates.size()]
	if sd.xinian_demon > 0 and other.uses_heart_demon():
		var half: int = maxi(1, int(sd.xinian_demon / 2))
		var rel: int = other.reduce_heart_demon(half)
		append_log("〔分劑〕藥力濺到 %s，心魔−%d。" % [other.display_name, rel])
		return
	if sd.is_heal():
		var half_h: int = maxi(1, int(round(float(sd.heal_amount) * 0.5)))
		var got: int = other.heal(half_h)
		append_log("〔分劑〕殘藥濺到 %s，回復 %d。" % [other.display_name, got])
		return
	if sd.apply_focus_turns > 0:
		other.add_or_refresh_status(Combatant.STATUS_FOCUS, 1)
		append_log("〔分劑〕殘意濺到 %s，集氣1回。" % other.display_name)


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
		var one: Dictionary = CombatMath.resolve_attack(rng, caster, f, skill, karma_mods())
		# 群體只讓第一段吃心魔增量；後續清零重複加魔——簡化：只對第一目標走完整 resolve，其餘手動傷
		total += int(one.get("damage_dealt", 0))
		if bool(one.get("crit", false)):
			any_crit = true
		bits.append("%s-%d" % [f.display_name, int(one.get("damage_dealt", 0))])
		(result["hits"] as Array).append(one)
	result["damage_dealt"] = total
	result["crit"] = any_crit
	CombatMath.apply_self_hp_cost(caster, skill, result)
	result["log"] = "%s 使出「%s」掃同排：%s。" % [
		caster.display_name, skill.skill_name, "，".join(bits),
	]
	if int(result.get("self_hp_damage", 0)) > 0:
		result["log"] = str(result["log"]) + "自傷%d。" % int(result["self_hp_damage"])
	append_log(str(result["log"]))
	return result


func _perform_column_heal(caster: Combatant, anchor: Combatant, skill: SkillData) -> Dictionary:
	var result: Dictionary = {
		"ok": true,
		"healed_total": 0,
		"support": true,
		"heal_fx": true,
		"log": "",
	}
	if caster == null or not caster.is_alive() or anchor == null or not anchor.is_alive():
		result["ok"] = false
		result["log"] = "同欄治療無效。"
		append_log(str(result["log"]))
		return result
	var mates: Array[Combatant] = Targeting.column_allies(self, anchor)
	var bits: PackedStringArray = PackedStringArray()
	var total: int = 0
	for m in mates:
		var amount: int = skill.heal_amount
		if skill.xuebu_enabled and m.max_hp > 0:
			var missing_ratio: float = 1.0 - float(m.hp) / float(m.max_hp)
			var xmult: float = minf(
				GameSession.TUNREN_XUEBU_CAP,
				1.0 + GameSession.TUNREN_XUEBU_K * missing_ratio
			)
			amount = maxi(1, int(round(float(amount) * xmult)))
		var h: int = m.heal(amount, false, skill.overflow_to_shield)
		if skill.delayed_heal_ratio > 0.0:
			m.pending_heal += maxi(1, int(round(float(amount) * skill.delayed_heal_ratio)))
		var demon_cut: int = skill.heal_heart_demon + skill.extra_heal_heart_demon
		if demon_cut > 0 and m.uses_heart_demon():
			m.reduce_heart_demon(demon_cut)
		total += h
		bits.append("%s+%d" % [m.display_name, h])
	caster.add_heart_demon(1)
	result["healed_total"] = total
	CombatMath.apply_self_hp_cost(caster, skill, result)
	result["log"] = "%s 使出「%s」覆同欄：%s。" % [
		caster.display_name, skill.skill_name, "，".join(bits),
	]
	if int(result.get("self_hp_damage", 0)) > 0:
		result["log"] = str(result["log"]) + "自傷%d。" % int(result["self_hp_damage"])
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
	# 按鈕獻祭必須有其他隊友可牲
	var others: int = 0
	for c in living(Combatant.CombatSide.ALLY):
		if c != actor:
			others += 1
	return others >= 1


func force_sacrifice_chance(actor: Combatant, victim: Combatant) -> float:
	var p: float = Combatant.SACRIFICE_FORCE_BASE
	p += Combatant.SACRIFICE_FORCE_ACTOR_WEIGHT * heart_demon_ratio(actor)
	p += Combatant.SACRIFICE_FORCE_VICTIM_WEIGHT * heart_demon_ratio(victim)
	if victim != null and victim.dao_path == Combatant.DAO_ALCHEMY:
		p -= Combatant.SACRIFICE_FORCE_ALCHEMY_PENALTY
	return clampf(p, Combatant.SACRIFICE_FORCE_CHANCE_MIN, Combatant.SACRIFICE_FORCE_CHANCE_MAX)


## 獻祭選角懸停：僅對他人；不可點自身。
func sacrifice_success_preview(actor: Combatant, victim: Combatant) -> Dictionary:
	if actor == null or victim == null:
		return {"chance": 0.0, "tier": "極低", "is_self": false, "label": "", "valid": false}
	if victim == actor:
		return {
			"chance": 0.0,
			"tier": "不可",
			"is_self": true,
			"valid": false,
			"label": "不可獻祭自身——自願殉隊由條件觸發",
		}
	var chance: float = force_sacrifice_chance(actor, victim)
	var tier: String = force_sacrifice_tier(chance)
	return {
		"chance": chance,
		"tier": tier,
		"is_self": false,
		"valid": true,
		"label": "成功率約 %.0f%% · %s · %s（成功：本趟退場，回城移出名冊）" % [
			chance * 100.0, tier, describe_bound_package(victim, false),
		],
	}


static func force_sacrifice_tier(chance: float) -> String:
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
		"log": "獻祭擲骰：%.0f%%（擲 %.2f）→ %s" % [
			chance * 100.0, roll, "成功" if ok else "失敗",
		],
	}


func perform_force_sacrifice_fail(actor: Combatant, victim: Combatant) -> Dictionary:
	var result: Dictionary = {"ok": false, "failed": true, "log": ""}
	if actor == null or victim == null:
		result["log"] = "獻祭無效。"
		append_log(str(result["log"]))
		return result
	actor.add_heart_demon(Combatant.SACRIFICE_FORCE_FAIL_ACTOR_DEMON)
	victim.add_heart_demon(Combatant.SACRIFICE_FORCE_FAIL_VICTIM_DEMON)
	var backlash: int = maxi(6, int(floor(float(actor.max_hp) * 0.08)))
	var dealt: int = actor.apply_damage(backlash)
	result["backlash"] = dealt
	result["log"] = "獻祭失敗——反噬。%s 心魔+%d、受傷 %d；%s 心魔+%d。" % [
		actor.display_name, Combatant.SACRIFICE_FORCE_FAIL_ACTOR_DEMON, dealt,
		victim.display_name, Combatant.SACRIFICE_FORCE_FAIL_VICTIM_DEMON,
	]
	append_log(str(result["log"]))
	check_battle_end()
	return result


func describe_bound_package(victim: Combatant, is_voluntary: bool = false) -> String:
	if victim == null:
		return ""
	var lines: PackedStringArray = describe_bound_package_lines(victim, is_voluntary)
	return "；".join(lines)


func describe_bound_package_lines(victim: Combatant, is_voluntary: bool = false) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if victim == null:
		return out
	match victim.dao_path:
		Combatant.DAO_SWORD:
			if is_voluntary:
				out.append("爆發：對敵重擊≈攻×%.1f" % Combatant.VOL_SWORD_BURST_ATK_MULT)
				out.append("殘響至探索結束：會心+%.0f%%、攻+%d" % [
					Combatant.VOL_SWORD_LINGER_CRIT * 100.0, Combatant.VOL_SWORD_LINGER_ATK,
				])
				out.append("不潔：攻擊灌魔+%d" % Combatant.VOL_SWORD_EXTRA_DEMON_GAIN)
			else:
				out.append("爆發：對敵重擊≈攻×%.1f" % Combatant.SAC_SWORD_BURST_ATK_MULT)
				out.append("殘響至探索結束：會心+%.0f%%、攻+%d" % [
					Combatant.SAC_SWORD_LINGER_CRIT * 100.0, Combatant.SAC_SWORD_LINGER_ATK,
				])
				out.append("不潔：攻擊灌魔+%d" % Combatant.SAC_SWORD_EXTRA_DEMON_GAIN)
		Combatant.DAO_BODY:
			if is_voluntary:
				out.append("爆發：隊盾受擊−%d（%d回）" % [
					Combatant.VOL_BODY_WARD_FLAT, Combatant.VOL_BODY_WARD_TURNS,
				])
				out.append("殘響至探索結束：命+%d、防+%d" % [
					Combatant.VOL_BODY_LINGER_MAX_HP, Combatant.VOL_BODY_LINGER_DEF,
				])
				out.append("不潔：速%d" % Combatant.VOL_BODY_LINGER_SPEED)
			else:
				out.append("爆發：隊盾受擊−%d（%d回）" % [
					Combatant.SAC_BODY_WARD_FLAT, Combatant.SAC_BODY_WARD_TURNS,
				])
				out.append("殘響至探索結束：命+%d、防+%d" % [
					Combatant.SAC_BODY_LINGER_MAX_HP, Combatant.SAC_BODY_LINGER_DEF,
				])
				out.append("不潔：速%d" % Combatant.SAC_BODY_LINGER_SPEED)
		Combatant.DAO_ALCHEMY:
			if is_voluntary:
				out.append("爆發：全體治療≈%d並清一層毒" % Combatant.VOL_ALCH_BURST_HEAL)
				out.append("殘響至探索結束：每回合回流+%d、血餘丹+1／場" % Combatant.VOL_ALCH_LINGER_REGEN)
				out.append("不潔：本趟靈石×%.0f%%" % (Combatant.VOL_ALCH_SPIRIT_STONE_MULT * 100.0))
			else:
				out.append("爆發：全體治療≈%d並清一層毒" % Combatant.SAC_ALCH_BURST_HEAL)
				out.append("殘響至探索結束：每回合回流+%d、血餘丹+1／場" % Combatant.SAC_ALCH_LINGER_REGEN)
				out.append("不潔：本趟靈石×%.0f%%" % (Combatant.SAC_ALCH_SPIRIT_STONE_MULT * 100.0))
		_:
			out.append("殘道雙段效果")
	return out


func is_elite_or_boss_fight() -> bool:
	if encounter_is_boss:
		return true
	for c in combatants:
		if not c.is_ally() and c.is_alive() and c.is_elite:
			return true
	return false


func can_trigger_voluntary_offer(actor: Combatant) -> bool:
	if voluntary_offer_used or sacrifice_done or sacrificed_victim_id != "":
		return false
	if actor == null or not actor.is_alive() or not actor.is_ally():
		return false
	if actor.possessed:
		return false
	if voluntary_asked_ids.has(actor.id):
		return false
	if not is_elite_or_boss_fight():
		return false
	if actor.max_hp <= 0:
		return false
	var self_low: bool = float(actor.hp) / float(actor.max_hp) <= Combatant.VOLUNTARY_HP_SELF_RATIO
	var living_allies: Array[Combatant] = living(Combatant.CombatSide.ALLY)
	if living_allies.size() < 2:
		return false
	var hp_sum: int = 0
	var max_sum: int = 0
	for c in living_allies:
		hp_sum += c.hp
		max_sum += c.max_hp
	## 必須自身危急且全隊平均也低下；僅自己殘血、隊友健康時不觸發
	var party_low: bool = max_sum > 0 and float(hp_sum) / float(max_sum) <= Combatant.VOLUNTARY_HP_PARTY_AVG_RATIO
	if not self_low or not party_low:
		return false
	if actor.heart_demon > Combatant.VOLUNTARY_HEART_DEMON_MAX:
		return false
	return true


func mark_voluntary_offer_consumed(actor: Combatant) -> void:
	voluntary_offer_used = true
	if actor != null:
		voluntary_asked_ids[actor.id] = true


func perform_voluntary_refuse(offerer: Combatant) -> Dictionary:
	var result: Dictionary = {"ok": false, "log": ""}
	if offerer == null or not offerer.is_alive():
		result["log"] = "問詢無效。"
		append_log(str(result["log"]))
		return result
	mark_voluntary_offer_consumed(offerer)
	for c in living(Combatant.CombatSide.ALLY):
		c.reduce_heart_demon(Combatant.VOLUNTARY_REFUSE_TEAM_DEMON)
		c.attack_power += Combatant.VOLUNTARY_REFUSE_ATK
		c.defense += Combatant.VOLUNTARY_REFUSE_DEF
	offerer.add_heart_demon(Combatant.VOLUNTARY_REFUSE_OFFERER_DEMON)
	result["ok"] = true
	result["log"] = "拒了 %s 的殉隊——眾人暫同心（攻防+1，本場），心魔略緩；%s 眼神一寒。" % [
		offerer.display_name, offerer.display_name,
	]
	append_log(str(result["log"]))
	return result


## 成功獻祭或接受自願殉隊。職業綁定雙段；is_voluntary＝英勇心魔帳。
func perform_sacrifice_success(
	actor: Combatant,
	victim: Combatant,
	enemy_target: Combatant = null,
	is_voluntary: bool = false
) -> Dictionary:
	var result: Dictionary = {
		"ok": false,
		"rite": Combatant.RITE_BOUND,
		"victim_id": victim.id if victim else "",
		"mods": [],
		"log": "",
		"voluntary": is_voluntary,
	}
	if not is_voluntary and not can_start_sacrifice(actor):
		result["log"] = "本趟已獻祭過，或無法發起。"
		append_log(str(result["log"]))
		return result
	if is_voluntary and (sacrifice_done or sacrificed_victim_id != ""):
		result["log"] = "本趟已有人退場為牲。"
		append_log(str(result["log"]))
		return result
	if victim == null or not victim.is_alive() or not victim.is_ally():
		result["log"] = "獻祭目標無效。"
		append_log(str(result["log"]))
		return result
	if not is_voluntary and victim == actor:
		result["log"] = "不可獻祭自身。"
		append_log(str(result["log"]))
		return result

	var mode_word: String = "殉隊" if is_voluntary else "獻祭"
	append_log("【%s】以 %s（%s）為牲——%s。" % [
		mode_word, victim.display_name, victim.dao_path,
		describe_bound_package(victim, is_voluntary),
	])

	var target: Combatant = enemy_target
	if victim.dao_path == Combatant.DAO_SWORD and (target == null or not target.is_alive() or target.is_ally()):
		target = _highest_hp_enemy()
	var pkg: Dictionary = _apply_bound_package(victim, target, is_voluntary)
	var effect_log: String = str(pkg.get("log", ""))
	var mods: Array = pkg.get("mods", []) as Array

	var spikes: Array = []
	for c in living(Combatant.CombatSide.ALLY):
		if c == victim:
			continue
		if is_voluntary:
			var relief: int = Combatant.VOLUNTARY_ACCEPT_TEAM_DEMON
			c.reduce_heart_demon(relief)
			spikes.append({"id": c.id, "delta": -relief})
			append_log("%s 為犧牲所振，心魔−%d（現 %d/%d）。" % [
				c.display_name, relief, c.heart_demon, c.max_heart_demon,
			])
		else:
			var delta: int = Combatant.SACRIFICE_FORCE_OK_DEMON_SPIKE
			c.add_heart_demon(delta)
			spikes.append({"id": c.id, "delta": delta})
			append_log("%s 目睹獻祭，心魔+%d（現 %d/%d）。" % [
				c.display_name, delta, c.heart_demon, c.max_heart_demon,
			])

	victim.hp = 0
	sacrifice_done = true
	sacrificed_victim_id = victim.id
	sacrificed_rite = Combatant.RITE_BOUND
	sacrificed_dao = victim.dao_path
	if is_voluntary:
		mark_voluntary_offer_consumed(victim)
	result["ok"] = true
	result["mods"] = mods
	result["spike"] = spikes[0]["delta"] if not spikes.is_empty() else 0
	result["spikes"] = spikes
	result["log"] = "%s 已退場（本趟不再歸隊；回城移出名冊）。%s" % [
		victim.display_name, effect_log,
	]
	append_log(str(result["log"]))
	check_battle_end()
	return result


func _highest_hp_enemy() -> Combatant:
	var best: Combatant = null
	for e in living(Combatant.CombatSide.ENEMY):
		if best == null or e.hp > best.hp:
			best = e
	return best


func _deal_burst_damage(target: Combatant, raw: int) -> int:
	if target == null or not target.is_alive():
		return 0
	var dmg: int = maxi(1, raw - target.defense)
	return target.apply_damage(dmg)


func _apply_bound_package(
	victim: Combatant,
	enemy_target: Combatant,
	is_voluntary: bool = false
) -> Dictionary:
	var mods: Array = []
	var log: String = ""
	match victim.dao_path:
		Combatant.DAO_SWORD:
			var mult: float = (
				Combatant.VOL_SWORD_BURST_ATK_MULT if is_voluntary
				else Combatant.SAC_SWORD_BURST_ATK_MULT
			)
			var linger_crit: float = (
				Combatant.VOL_SWORD_LINGER_CRIT if is_voluntary
				else Combatant.SAC_SWORD_LINGER_CRIT
			)
			var linger_atk: int = (
				Combatant.VOL_SWORD_LINGER_ATK if is_voluntary
				else Combatant.SAC_SWORD_LINGER_ATK
			)
			var extra_demon: int = (
				Combatant.VOL_SWORD_EXTRA_DEMON_GAIN if is_voluntary
				else Combatant.SAC_SWORD_EXTRA_DEMON_GAIN
			)
			var raw_s: int = int(round(float(victim.attack_power) * mult))
			var dmg_s: int = 0
			var tname: String = "虛空"
			if enemy_target != null and enemy_target.is_alive():
				dmg_s = _deal_burst_damage(enemy_target, raw_s)
				tname = enemy_target.display_name
			mods.append({
				"id": "sword_echo",
				"crit_chance": linger_crit,
				"attack_power": linger_atk,
				"extra_attack_heart_demon": extra_demon,
			})
			_buff_survivors_sword_echo(linger_crit, linger_atk, extra_demon, victim)
			log = "劍祭爆發擊中 %s（%d）；殘響：會心+%.0f%%、攻+%d，攻擊灌魔+%d。" % [
				tname, dmg_s, linger_crit * 100.0, linger_atk, extra_demon,
			]
		Combatant.DAO_BODY:
			var ward_flat: int = (
				Combatant.VOL_BODY_WARD_FLAT if is_voluntary else Combatant.SAC_BODY_WARD_FLAT
			)
			var ward_turns: int = (
				Combatant.VOL_BODY_WARD_TURNS if is_voluntary else Combatant.SAC_BODY_WARD_TURNS
			)
			var linger_hp: int = (
				Combatant.VOL_BODY_LINGER_MAX_HP if is_voluntary
				else Combatant.SAC_BODY_LINGER_MAX_HP
			)
			var linger_def: int = (
				Combatant.VOL_BODY_LINGER_DEF if is_voluntary else Combatant.SAC_BODY_LINGER_DEF
			)
			var linger_spd: int = (
				Combatant.VOL_BODY_LINGER_SPEED if is_voluntary
				else Combatant.SAC_BODY_LINGER_SPEED
			)
			for a in living(Combatant.CombatSide.ALLY):
				if a == victim:
					continue
				a.add_or_refresh_status(Combatant.STATUS_WARD, ward_turns, 1, ward_flat)
			mods.append({
				"id": "body_echo",
				"max_hp": linger_hp,
				"defense": linger_def,
				"speed": linger_spd,
			})
			_buff_survivors_body_echo(linger_def, linger_hp, linger_spd, victim)
			log = "體祭：隊獲減傷盾（−%d／%d回）；殘響：命+%d、防+%d、速%d。" % [
				ward_flat, ward_turns, linger_hp, linger_def, linger_spd,
			]
		Combatant.DAO_ALCHEMY:
			var burst_heal: int = (
				Combatant.VOL_ALCH_BURST_HEAL if is_voluntary else Combatant.SAC_ALCH_BURST_HEAL
			)
			var linger_regen: int = (
				Combatant.VOL_ALCH_LINGER_REGEN if is_voluntary
				else Combatant.SAC_ALCH_LINGER_REGEN
			)
			var stone_mult: float = (
				Combatant.VOL_ALCH_SPIRIT_STONE_MULT if is_voluntary
				else Combatant.SAC_ALCH_SPIRIT_STONE_MULT
			)
			var parts: PackedStringArray = PackedStringArray()
			for a in living(Combatant.CombatSide.ALLY):
				if a == victim:
					continue
				var h: int = a.heal(burst_heal)
				_clear_one_poison_stack(a)
				parts.append("%s+血%d" % [a.display_name, h])
			mods.append({
				"id": "alchemy_echo",
				"end_turn_regen": linger_regen,
				"blood_pill_charges_per_battle": 1,
				"spirit_stone_mult": stone_mult,
			})
			end_turn_hp_regen = linger_regen
			blood_pill_charges = 1
			spirit_stone_mult = stone_mult
			log = "藥祭：" + "，".join(parts) + "；殘響回流+%d／血餘丹，靈石×%.0f%%。" % [
				linger_regen, stone_mult * 100.0,
			]
		_:
			mods.append({"id": "generic", "attack_power": 1})
			for c in living(Combatant.CombatSide.ALLY):
				if c != victim:
					c.attack_power += 1
			log = "殘道餘息：生還者攻+1。"
	return {"mods": mods, "log": log}


func _clear_one_poison_stack(c: Combatant) -> void:
	if c == null or not c.has_status(Combatant.STATUS_POISON):
		return
	var st: Variant = c.get_status(Combatant.STATUS_POISON)
	if st == null:
		return
	var stacks: int = int(st.get("stacks", 0)) - 1
	if stacks <= 0:
		c._remove_status(Combatant.STATUS_POISON)
	else:
		(st as Dictionary)["stacks"] = stacks


func _buff_survivors_body_echo(def_add: int, hp_add: int, spd_add: int, exclude: Combatant = null) -> void:
	for c in living(Combatant.CombatSide.ALLY):
		if c == exclude:
			continue
		c.defense += def_add
		c.max_hp += hp_add
		c.hp = mini(c.max_hp, c.hp + hp_add)
		c.speed = maxi(1, c.speed + spd_add)


func _buff_survivors_sword_echo(crit_add: float, atk_add: int, extra_demon: int, exclude: Combatant = null) -> void:
	for c in living(Combatant.CombatSide.ALLY):
		if c == exclude:
			continue
		c.crit_chance = clampf(c.crit_chance + crit_add, 0.0, 0.95)
		c.attack_power += atk_add
		c.extra_attack_heart_demon += extra_demon


func apply_expedition_mod_dict(mod: Dictionary) -> void:
	var id: String = str(mod.get("id", ""))
	match id:
		"body_echo", "body_shade":
			_buff_survivors_body_echo(
				int(mod.get("defense", Combatant.SAC_BODY_LINGER_DEF)),
				int(mod.get("max_hp", Combatant.SAC_BODY_LINGER_MAX_HP)),
				int(mod.get("speed", Combatant.SAC_BODY_LINGER_SPEED)),
				null
			)
		"sword_echo", "sword_edge":
			_buff_survivors_sword_echo(
				float(mod.get("crit_chance", Combatant.SAC_SWORD_LINGER_CRIT)),
				int(mod.get("attack_power", Combatant.SAC_SWORD_LINGER_ATK)),
				int(mod.get("extra_attack_heart_demon", Combatant.SAC_SWORD_EXTRA_DEMON_GAIN)),
				null
			)
		"alchemy_echo", "alchemy_dregs":
			end_turn_hp_regen = int(mod.get("end_turn_regen", Combatant.SAC_ALCH_LINGER_REGEN))
			blood_pill_charges = int(mod.get("blood_pill_charges_per_battle", 1))
			spirit_stone_mult = float(mod.get("spirit_stone_mult", Combatant.SAC_ALCH_SPIRIT_STONE_MULT))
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
	var breathe_mult: float = karma_breathe_relief_mult()
	var relieved: int = actor.breathe(breathe_mult)
	actor.add_or_refresh_status(
		Combatant.STATUS_GUARD,
		Combatant.BREATHE_FORTIFY_TURNS,
		1,
		Combatant.BREATHE_FORTIFY_DEFENSE
	)
	var karma_note: String = "（亂魔·調息遲滯）" if breathe_mult < 1.0 else ""
	var result: Dictionary = {
		"actor_id": actor.id,
		"relieved": relieved,
		"heart_demon": actor.heart_demon,
		"fortify": Combatant.BREATHE_FORTIFY_DEFENSE,
		"log": "%s 調息，心魔消退 %d%s，並得短暫守勢（防+%d）（現 %d/%d）。" % [
			actor.display_name, relieved, karma_note, Combatant.BREATHE_FORTIFY_DEFENSE,
			actor.heart_demon, actor.max_heart_demon,
		],
	}
	if was_full:
		result["log"] = "%s 強行調息，心魔消退 %d%s，守勢防+%d（現 %d/%d）。" % [
			actor.display_name, relieved, karma_note, Combatant.BREATHE_FORTIFY_DEFENSE,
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


## 精英／頭目意向預覽（不消耗 RNG）；{skill, target, skill_name, target_name, windup}
func preview_enemy_intent(attacker: Combatant) -> Dictionary:
	if attacker == null or not attacker.is_alive() or attacker.is_ally():
		return {}
	if not _is_telegraph_enemy(attacker):
		return {}
	if attacker.has_windup_pending():
		var sid: String = str(attacker.windup_pending.get("skill_id", ""))
		var tid: String = str(attacker.windup_pending.get("target_id", ""))
		var sk: SkillData = attacker.get_skill(sid)
		var tgt: Combatant = get_by_id(tid)
		return {
			"windup": true,
			"skill": sk,
			"target": tgt,
			"skill_name": sk.skill_name if sk != null else sid,
			"target_name": tgt.display_name if tgt != null else "？",
		}
	var saved: int = rng.state
	var choice: Dictionary = _pick_enemy_action(attacker)
	if choice.is_empty():
		choice = _pick_enemy_fallback_melee(attacker)
	rng.state = saved
	if choice.is_empty():
		return {}
	var skill: SkillData = choice.get("skill") as SkillData
	var target: Combatant = choice.get("target") as Combatant
	return {
		"windup": false,
		"skill": skill,
		"target": target,
		"skill_name": skill.skill_name if skill != null else "？",
		"target_name": target.display_name if target != null else "？",
	}


static func _is_telegraph_enemy(c: Combatant) -> bool:
	if c == null or c.is_ally():
		return false
	if c.is_elite:
		return true
	var profile: String = str(c.ai_profile)
	return profile.begins_with("boss") or profile.begins_with("elite")


func intent_line_for(attacker: Combatant) -> String:
	var intent: Dictionary = preview_enemy_intent(attacker)
	if intent.is_empty():
		return ""
	var verb: String = "蓄" if bool(intent.get("windup", false)) else "欲"
	return "%s「%s」→%s" % [
		verb, str(intent.get("skill_name", "？")), str(intent.get("target_name", "？")),
	]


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
	# 站位（0-index；我方半場 2×3）：劍 前上、體 前下、藥 後上。上排先佔滿。
	allies.append(Combatant.new(
		"ally_sword", "青煙", Combatant.CombatSide.ALLY, 1, 0,
		{
			"dao_path": Combatant.DAO_SWORD,
			"max_hp": 21, "attack_power": 5, "defense": 1,
			"dodge_chance": 0.22, "crit_chance": 0.28, "crit_multiplier": 1.85,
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
		"ally_alchemy", "苦葵", Combatant.CombatSide.ALLY, 0, 0,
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
		"影未到，鋒已過中線。", 1.0, 2
	)
	var heavy := SkillData.make_attack(
		"ask_blade", "問心斬",
		"一刀問心，心魔先答。", 1.25, 2
	)
	heavy.self_heart_demon = 6
	var focus := SkillData.new()
	focus.skill_id = &"sword_focus"
	focus.skill_name = "凝鋒"
	focus.description = "劍意收回刃裏，待下一息。"
	focus.target_type = SkillData.TargetType.SELF
	focus.effect_kind = SkillData.EffectKind.BUFF
	focus.skill_tag = SkillData.SkillTag.SUPPORT
	focus.apply_focus_turns = 3
	focus.range_min = 0
	focus.range_max = 0
	return [basic, heavy, focus]


static func _body_skills() -> Array:
	var mark := SkillData.make_attack(
		"pulse_fist", "鎮脈拳",
		"拳落脈門，力氣散開難聚。", 1.0, 1
	)
	mark.apply_vulnerable_turns = 2
	mark.skill_tag = SkillData.SkillTag.WEAKEN
	var taunt := SkillData.new()
	taunt.skill_id = &"bone_guard"
	taunt.skill_name = "沉骨守"
	taunt.description = "骨沉入地，逼人先打自己。"
	taunt.target_type = SkillData.TargetType.SELF
	taunt.effect_kind = SkillData.EffectKind.BUFF
	taunt.skill_tag = SkillData.SkillTag.DEFENSE
	taunt.apply_taunt_turns = 2
	taunt.apply_fortify_turns = 2
	taunt.fortify_defense = 1
	taunt.range_min = 0
	taunt.range_max = 0
	var smash := SkillData.make_attack(
		"earth_rift", "裂地撼",
		"地脈一震，勢破而力仍反噬。", 0.9, 1
	)
	smash.apply_break_turns = 2
	smash.apply_countershock_stacks = 1
	smash.skill_tag = SkillData.SkillTag.WEAKEN
	return [mark, taunt, smash]


static func _alchemy_skills() -> Array:
	var heal := SkillData.make_heal(
		"life_dregs", "續命散",
		"苦藥壓命，順便壓一點心火。", 7
	)
	heal.heal_heart_demon = 3
	var col := SkillData.make_heal(
		"mist_salve", "霧療散",
		"霧過同列，傷只退半寸。", 3
	)
	col.target_type = SkillData.TargetType.ALLY_COLUMN
	var poison := SkillData.make_attack(
		"toxin_needle", "試毒針",
		"遠針帶毒，一層一層往裏鑽。", 0.85, 4
	)
	poison.apply_poison_stacks = 2
	poison.skill_tag = SkillData.SkillTag.WEAKEN
	return [heal, col, poison]


static func skills_for_dao(dao_path: String) -> Array:
	match dao_path:
		Combatant.DAO_BODY:
			return _body_skills()
		Combatant.DAO_ALCHEMY:
			return _alchemy_skills()
		_:
			return _sword_skills()


## 給城鎮改命 UI：[{id,name,tag_key,tag_label}]
static func skill_summaries_for_dao(dao_path: String) -> Array:
	var out: Array = []
	for s in skills_for_dao(dao_path):
		if s is SkillData:
			var sk: SkillData = s
			out.append({
				"id": String(sk.skill_id),
				"name": sk.skill_name,
				"tag_key": SkillData.tag_key(sk.skill_tag),
				"tag_label": SkillData.tag_label(sk.skill_tag),
			})
	return out


static func _apply_gaiming_to_skill(sk: SkillData, a: Dictionary) -> void:
	if sk == null:
		return
	sk.alter_negative = str(a.get("negative", ""))
	sk.alter_positive = str(a.get("positive", ""))
	if sk.alter_negative == "自損":
		sk.self_hp_cost += GameSession.RUIJIN_SELF_HP_COST
	match sk.alter_positive:
		"凝練":
			if sk.is_heal():
				sk.heal_amount = maxi(
					1,
					int(round(float(sk.heal_amount) * (1.0 + GameSession.NINGLIAN_EFFICACY_BONUS)))
				)
			elif not sk.is_buff():
				sk.power_multiplier += GameSession.NINGLIAN_EFFICACY_BONUS
		"軍勢":
			sk.junshi_enabled = true
		"破甲":
			sk.apply_armor_break_turns = maxi(sk.apply_armor_break_turns, 2)
			sk.armor_break_defense = maxi(sk.armor_break_defense, 1)
		"荊棘":
			sk.apply_countershock_stacks = maxi(sk.apply_countershock_stacks, 1)
		"割脈":
			sk.apply_focus_turns = maxi(sk.apply_focus_turns, 2)
		"飲血":
			sk.lifesteal_ratio = GameSession.TUNREN_YINXUE_RATIO
		"血債":
			sk.xuezhai_on_hit = true
		"血償":
			sk.xuechang_on_cast = true
		"血哺":
			sk.xuebu_enabled = true
		"血印":
			sk.apply_vulnerable_turns = maxi(sk.apply_vulnerable_turns, GameSession.TUNREN_XUEYIN_TURNS)
		"崩拳":
			sk.range_max += GameSession.HOUTU_BENGQUAN_RANGE
			sk.bengquan_step = true
		"磐減":
			sk.panjian_on_cast = true
		"護層":
			sk.self_shield_ratio = GameSession.HOUTU_HUCENG_RATIO
			sk.self_shield_turns = GameSession.HOUTU_HUCENG_TURNS
		"掩目":
			sk.yanmu_dodge = GameSession.HOUTU_YANMU_DODGE
		"泥牆":
			sk.ally_shield_ratio = GameSession.HOUTU_NIQIANG_RATIO
			sk.ally_shield_turns = GameSession.HOUTU_NIQIANG_TURNS
		"盈劑":
			sk.overflow_to_shield = true
		"續汞":
			sk.delayed_heal_ratio = GameSession.KUGONG_XUMO_RATIO
		"澄滴":
			sk.extra_heal_heart_demon += GameSession.KUGONG_CHENGDI_DEMON
		"滯毒":
			sk.apply_poison_stacks += GameSession.KUGONG_ZHIDU_STACKS
		"洗念":
			sk.xinian_demon = GameSession.KUGONG_XINIAN_DEMON
		"分劑":
			sk.fenji_enabled = true


static func make_ally_from_roster_entry(entry: Dictionary) -> Combatant:
	var dao := str(entry.get("dao_path", Combatant.DAO_SWORD))
	var skills: Array = skills_for_dao(dao)
	var alts: Dictionary = entry.get("skill_alterations", {}) as Dictionary
	for sk in skills:
		if sk is SkillData:
			var sid := String((sk as SkillData).skill_id)
			if alts.has(sid):
				var a: Dictionary = alts[sid]
				var note := "〔%s·%s/%s〕" % [
					str(a.get("dao_base", "")),
					str(a.get("negative", "")),
					str(a.get("positive", "")),
				]
				(sk as SkillData).description = str((sk as SkillData).description) + note
				# 任意道基改命：效能小幅加強
				if not (sk as SkillData).is_heal() and not (sk as SkillData).is_buff():
					(sk as SkillData).power_multiplier += GameSession.GAIMING_EFFICACY_BONUS
				elif (sk as SkillData).is_heal():
					(sk as SkillData).heal_amount = maxi(
						1,
						int(round(float((sk as SkillData).heal_amount) * (1.0 + GameSession.GAIMING_EFFICACY_BONUS)))
					)
				# 自損＝施放自傷 HP；心魔詞條若有則與技能原代價疊加（+=），不取高
				_apply_gaiming_to_skill(sk as SkillData, a)
				var hd_add: int = int(a.get("self_heart_demon_add", 0))
				if hd_add > 0:
					(sk as SkillData).self_heart_demon += hd_add
	var c := Combatant.new(
		str(entry.get("id", "ally")),
		str(entry.get("display_name", "棄徒")),
		Combatant.CombatSide.ALLY,
		int(entry.get("col", 0)),
		int(entry.get("row", 1)),
		{
			"dao_path": dao,
			"max_hp": int(entry.get("max_hp", 20)),
			"hp": int(entry.get("hp", entry.get("max_hp", 20))),
			"attack_power": int(entry.get("attack_power", 4)),
			"defense": int(entry.get("defense", 1)),
			"dodge_chance": float(entry.get("dodge_chance", 0.1)),
			"crit_chance": float(entry.get("crit_chance", 0.1)),
			"crit_multiplier": float(entry.get("crit_multiplier", 1.5)),
			"heart_demon": int(entry.get("heart_demon", 0)),
			"max_heart_demon": int(entry.get("max_heart_demon", 100)),
			"speed": int(entry.get("speed", 10)),
			"heal_taken_mult": float(entry.get("heal_taken_mult", 1.0)),
			"skills": skills,
		}
	)
	return c


static func make_battle_from_encounter(
	enc: EncounterData,
	p_seed: int = 42,
	exclude_ally_ids: Array = [],
	roster_members: Array = []
) -> BattleState:
	var state := BattleState.new(p_seed)
	state.encounter_id = enc.id
	state.encounter_title = enc.title
	state.encounter_is_boss = enc.is_boss
	var exclude: Dictionary = {}
	for eid in exclude_ally_ids:
		exclude[str(eid)] = true
	var allies: Array[Combatant] = []
	if roster_members.is_empty():
		allies = make_party_allies()
	else:
		for entry in roster_members:
			if entry is Dictionary:
				allies.append(make_ally_from_roster_entry(entry as Dictionary))
	for ally in allies:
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
