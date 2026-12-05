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
		if s != null and not s.is_heal():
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
