class_name Combatant
extends RefCounted
## 戰鬥單位：血量、心魔（我方）、專職道基、技能。

enum CombatSide { ALLY, ENEMY }

## 專職道基：獻祭儀軌／詞條來源。
const DAO_BODY := "体修"
const DAO_SWORD := "剑修"
const DAO_ALCHEMY := "药修"
const DAO_NONE := ""

const BREATHE_HEART_DEMON_RELIEF: int = 4
const BREATHE_WHEN_FULL_RELIEF: int = 2
const COLLAPSE_RELIEF: int = 8
## 前後移動（改欄）時心魔增量。
const MOVE_COLUMN_HEART_DEMON: int = 2

## —— 獻祭常數（見 docs/STYLE_CHECK.md）——
const RITE_BLOOD := "blood"
const RITE_DAO := "dao"
const SACRIFICE_SELF_DEMON_SPIKE: int = 8
const SACRIFICE_FORCE_OK_DEMON_SPIKE: int = 6
const SACRIFICE_FORCE_FAIL_ACTOR_DEMON: int = 8
const SACRIFICE_FORCE_FAIL_VICTIM_DEMON: int = 4
const SACRIFICE_FORCE_BASE: float = 0.40
const SACRIFICE_FORCE_ACTOR_WEIGHT: float = 0.30
const SACRIFICE_FORCE_VICTIM_WEIGHT: float = 0.20
const SACRIFICE_FORCE_ALCHEMY_PENALTY: float = 0.10
const SACRIFICE_FORCE_CHANCE_MIN: float = 0.15
const SACRIFICE_FORCE_CHANCE_MAX: float = 0.85
const ALCHEMY_END_TURN_REGEN: int = 8
const ALCHEMY_BLOOD_PILL_HEAL: int = 36
const ALCHEMY_BLOOD_BURST_HEAL: int = 14
## 敵方暴擊時，受傷我方心魔增量。
const ENEMY_CRIT_HEART_DEMON: int = 3
## 前線前推時全員心魔減量。
const FRONTIER_PUSH_HEART_RELIEF: int = 3

## —— 狀態調參（見 docs/COMBAT_MATH.md）——
const STATUS_VULNERABLE := "vulnerable"
const STATUS_TAUNT := "taunt"
const STATUS_FORTIFY := "fortify"
const STATUS_FOCUS := "focus"
const STATUS_POISON := "poison"
const VULNERABLE_DAMAGE_BONUS: float = 0.25
const FOCUS_DAMAGE_BONUS: float = 0.35
const POISON_DAMAGE_PER_STACK: int = 4
const TAUNT_AI_WEIGHT_MULT: float = 5.0

var id: String = ""
var display_name: String = ""
var side: CombatSide = CombatSide.ALLY
var grid_x: int = 0
var grid_y: int = 0
## 专职道基（体修／剑修／药修）；敌人可为空。
var dao_path: String = DAO_NONE
## 敵 AI 檔："" | "boss_heart_mark"
var ai_profile: String = ""

var max_hp: int = 100
var hp: int = 100
## 心魔：仅我方使用；敌人暂无槽。
var heart_demon: int = 0
var max_heart_demon: int = 20
var attack_power: int = 20
var defense: int = 5
var dodge_chance: float = 0.1
var crit_chance: float = 0.15
var crit_multiplier: float = 1.5
var speed: int = 10
var skills: Array[SkillData] = []
## 狀態：{id, turns, stacks, value}
var statuses: Array[Dictionary] = []


func _init(
	p_id: String = "",
	p_name: String = "",
	p_side: CombatSide = CombatSide.ALLY,
	p_x: int = 0,
	p_y: int = 0,
	stats: Dictionary = {}
) -> void:
	id = p_id
	display_name = p_name
	side = p_side
	grid_x = p_x
	grid_y = p_y
	if stats.has("max_hp"):
		max_hp = int(stats["max_hp"])
	if stats.has("hp"):
		hp = int(stats["hp"])
	else:
		hp = max_hp
	if stats.has("dao_path"):
		dao_path = str(stats["dao_path"])
	if stats.has("ai_profile"):
		ai_profile = str(stats["ai_profile"])
	if stats.has("heart_demon"):
		heart_demon = int(stats["heart_demon"])
	if stats.has("max_heart_demon"):
		max_heart_demon = int(stats["max_heart_demon"])
	elif not is_ally():
		max_heart_demon = 0
		heart_demon = 0
	if stats.has("attack_power"):
		attack_power = int(stats["attack_power"])
	if stats.has("defense"):
		defense = int(stats["defense"])
	if stats.has("dodge_chance"):
		dodge_chance = float(stats["dodge_chance"])
	if stats.has("crit_chance"):
		crit_chance = float(stats["crit_chance"])
	if stats.has("crit_multiplier"):
		crit_multiplier = float(stats["crit_multiplier"])
	if stats.has("speed"):
		speed = int(stats["speed"])
	if stats.has("skills"):
		_assign_skills(stats["skills"])
	if skills.is_empty():
		skills = [SkillData.make_attack("basic_strike", "普通攻擊", "對敵方單體造成攻擊傷害。")]


func _assign_skills(raw: Variant) -> void:
	skills.clear()
	if raw is Array:
		for item in raw:
			if item is SkillData:
				skills.append(item)


func is_heart_demon_full() -> bool:
	return uses_heart_demon() and heart_demon >= max_heart_demon


func is_alive() -> bool:
	return hp > 0


func is_ally() -> bool:
	return side == CombatSide.ALLY


func uses_heart_demon() -> bool:
	return is_ally() and max_heart_demon > 0


func apply_damage(amount: int) -> int:
	var dealt: int = clampi(amount, 0, hp)
	hp -= dealt
	return dealt


func heal(amount: int) -> int:
	var before: int = hp
	hp = mini(max_hp, hp + maxi(0, amount))
	return hp - before


func add_heart_demon(amount: int) -> void:
	if not uses_heart_demon():
		return
	heart_demon = clampi(heart_demon + amount, 0, max_heart_demon)


func reduce_heart_demon(amount: int) -> int:
	if not uses_heart_demon():
		return 0
	var before: int = heart_demon
	heart_demon = clampi(heart_demon - maxi(0, amount), 0, max_heart_demon)
	return before - heart_demon


## 调息：减心魔。滿條時減量較少。
func breathe() -> int:
	var amount: int = BREATHE_WHEN_FULL_RELIEF if is_heart_demon_full() else BREATHE_HEART_DEMON_RELIEF
	return reduce_heart_demon(amount)


## 走火後心魔回落。
func apply_collapse_relief() -> int:
	return reduce_heart_demon(COLLAPSE_RELIEF)


func first_attack_skill() -> SkillData:
	for s in skills:
		if s != null and not s.is_heal() and not s.is_buff():
			return s
	return first_skill()



func heart_demon_damage_bonus() -> float:
	if not uses_heart_demon() or max_heart_demon <= 0:
		return 0.0
	return 0.3 * (float(heart_demon) / float(max_heart_demon))


func heart_demon_overload_self_damage() -> int:
	if uses_heart_demon() and heart_demon >= max_heart_demon:
		return 3
	return 0


func get_skill(skill_id: String) -> SkillData:
	for s in skills:
		if String(s.skill_id) == skill_id:
			return s
	return null


func first_skill() -> SkillData:
	if skills.is_empty():
		return null
	return skills[0]


func has_status(status_id: String) -> bool:
	return get_status(status_id) != null


func get_status(status_id: String) -> Variant:
	for s in statuses:
		if str(s.get("id", "")) == status_id:
			return s
	return null


func get_status_stacks(status_id: String) -> int:
	var s: Variant = get_status(status_id)
	if s == null:
		return 0
	return int(s.get("stacks", 1))


func add_or_refresh_status(status_id: String, turns: int, stacks: int = 1, value: int = 0) -> void:
	var existing: Variant = get_status(status_id)
	if existing != null:
		var st: Dictionary = existing
		st["turns"] = maxi(int(st.get("turns", 0)), turns)
		if status_id == STATUS_POISON:
			st["stacks"] = int(st.get("stacks", 0)) + stacks
		else:
			st["stacks"] = maxi(int(st.get("stacks", 1)), stacks)
		if value != 0:
			st["value"] = value
		return
	statuses.append({
		"id": status_id,
		"turns": turns,
		"stacks": stacks,
		"value": value,
	})


func incoming_damage_multiplier() -> float:
	if has_status(STATUS_VULNERABLE):
		return 1.0 + VULNERABLE_DAMAGE_BONUS
	return 1.0


func outgoing_damage_multiplier() -> float:
	if has_status(STATUS_FOCUS):
		return 1.0 + FOCUS_DAMAGE_BONUS
	return 1.0


func effective_defense() -> int:
	var d: int = defense
	var fort: Variant = get_status(STATUS_FORTIFY)
	if fort != null:
		d += int(fort.get("value", 0))
	return d


## 回合開始：毒傷；回傳日誌片段。
func tick_status_start_of_turn() -> String:
	var poison: Variant = get_status(STATUS_POISON)
	if poison == null or not is_alive():
		return ""
	var stacks: int = int(poison.get("stacks", 0))
	if stacks <= 0:
		_remove_status(STATUS_POISON)
		return ""
	var dmg: int = POISON_DAMAGE_PER_STACK * stacks
	var dealt: int = apply_damage(dmg)
	poison["stacks"] = stacks - 1
	if int(poison["stacks"]) <= 0:
		_remove_status(STATUS_POISON)
	return "%s 毒發 %d 層，受傷 %d（HP %d/%d）。" % [
		display_name, stacks, dealt, hp, max_hp,
	]


## 自己行動結束：持續回合 −1（毒層數已在回合初處理）。
func tick_status_end_of_turn() -> void:
	var remain: Array[Dictionary] = []
	for s in statuses:
		var sid: String = str(s.get("id", ""))
		if sid == STATUS_POISON:
			if int(s.get("stacks", 0)) > 0:
				remain.append(s)
			continue
		var turns: int = int(s.get("turns", 0)) - 1
		if turns > 0:
			s["turns"] = turns
			remain.append(s)
	statuses = remain


func _remove_status(status_id: String) -> void:
	var remain: Array[Dictionary] = []
	for s in statuses:
		if str(s.get("id", "")) != status_id:
			remain.append(s)
	statuses = remain


func status_labels() -> Array[Dictionary]:
	## [{code, tip}, ...] 供 UI 角標
	var out: Array[Dictionary] = []
	for s in statuses:
		var sid: String = str(s.get("id", ""))
		match sid:
			STATUS_VULNERABLE:
				out.append({"code": "傷", "tip": "易傷：受到傷害+%d%%（剩%d回）" % [
					int(VULNERABLE_DAMAGE_BONUS * 100.0), int(s.get("turns", 0)),
				]})
			STATUS_TAUNT:
				out.append({"code": "嘲", "tip": "嘲諷：敵更易攻擊自己（剩%d回）" % int(s.get("turns", 0))})
			STATUS_FORTIFY:
				out.append({"code": "防", "tip": "固防：防禦+%d（剩%d回）" % [
					int(s.get("value", 0)), int(s.get("turns", 0)),
				]})
			STATUS_FOCUS:
				out.append({"code": "氣", "tip": "集氣：造成傷害+%d%%（剩%d回）" % [
					int(FOCUS_DAMAGE_BONUS * 100.0), int(s.get("turns", 0)),
				]})
			STATUS_POISON:
				out.append({"code": "毒", "tip": "中毒：%d 層，回合初每層 %d 傷" % [
					int(s.get("stacks", 0)), POISON_DAMAGE_PER_STACK,
				]})
	return out


func to_debug_dict() -> Dictionary:
	return {
		"id": id,
		"name": display_name,
		"dao": dao_path,
		"side": "ally" if is_ally() else "enemy",
		"pos": Vector2i(grid_x, grid_y),
		"hp": hp,
		"max_hp": max_hp,
		"heart_demon": heart_demon,
		"defense": defense,
		"dodge": dodge_chance,
		"crit": crit_chance,
		"speed": speed,
		"atk": attack_power,
		"alive": is_alive(),
	}
