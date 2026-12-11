class_name EncounterData
extends RefCounted
## 單關遭遇：名稱、敵人清單、頭目標記。
## 難度基準：在「×0.25 縮尺」之上，僅保留約 40% 的加強幅度（回退加強的 60%）。
## 2026-12-09：全體敵再約 +10% 血／攻（輕微）。見 docs/COMBAT_MATH.md「遭遇難度基準」。

var id: String = ""
var title: String = ""
var intro: String = ""
var is_boss: bool = false
## 敵方 Combatant 工廠用的 Dictionary 列表（含 grid / stats / skills）。
var enemy_specs: Array = []


func _init(
	p_id: String = "",
	p_title: String = "",
	p_intro: String = "",
	p_boss: bool = false,
	p_enemies: Array = []
) -> void:
	id = p_id
	title = p_title
	intro = p_intro
	is_boss = p_boss
	enemy_specs = p_enemies


static func campaign() -> Array[EncounterData]:
	var list: Array[EncounterData] = []
	# 關1：一前一後，教射程
	list.append(EncounterData.new(
		"stage_1",
		"第一關 · 廢徑遭遇",
		"廢觀外徑。敵佔三欄：前排腐甲屍硬扛，末欄竄影窺藥——注意縱深欄距。",
		false,
		[
			{
				"id": "e1_tank", "name": "腐甲屍", "x": 2, "y": 1,
				"max_hp": 22, "attack_power": 4, "defense": 3,
				"dodge_chance": 0.03, "crit_chance": 0.09, "crit_multiplier": 1.42, "speed": 7,
				"skills": [
					SkillData.make_attack("slam", "腐錘", "鈍重近砸。", 1.07, 1, 1),
				],
			},
			{
				"id": "e1_flank", "name": "竄影", "x": 4, "y": 2,
				"max_hp": 12, "attack_power": 6, "defense": 0,
				"dodge_chance": 0.18, "crit_chance": 0.21, "crit_multiplier": 1.72, "speed": 16,
				"skills": [
					SkillData.make_attack("dart", "掠影刺", "可襲後排。", 0.97, 1, 4),
				],
			},
		]
	))
	# 關2：肉＋咒煙＋精英蓄力同排
	var elite_rift := SkillData.make_attack(
		"rift_blast", "裂陣轟",
		"蓄力後轟擊同排全體。", 1.19, 1, 4
	)
	elite_rift.target_type = SkillData.TargetType.ENEMY_ROW
	elite_rift.requires_windup = true
	elite_rift.exhaust_after = true
	elite_rift.exhaust_turns = 1
	var elite_basic := SkillData.make_attack(
		"rift_jab", "裂指", "蓄力前的試探。", 0.94, 1, 3
	)
	list.append(EncounterData.new(
		"stage_2",
		"第二關 · 禁地餘黨",
		"敵三欄：前守屍、中裂陣豪蓄力掃排、末欄咒煙——打斷或散開。",
		false,
		[
			{
				"id": "e2_tank", "name": "禁地守屍", "x": 2, "y": 0,
				"max_hp": 29, "attack_power": 6, "defense": 2,
				"dodge_chance": 0.04, "crit_chance": 0.11, "crit_multiplier": 1.47, "speed": 8,
				"skills": [
					SkillData.make_attack("slam", "搗脈", "近身猛砸。", 1.12, 1, 1),
				],
			},
			{
				"id": "e2_elite", "name": "裂陣豪", "x": 3, "y": 1,
				"max_hp": 26, "attack_power": 7, "defense": 1,
				"dodge_chance": 0.06, "crit_chance": 0.13, "crit_multiplier": 1.52, "speed": 11,
				"is_elite": true,
				"ai_profile": "elite_windup",
				"skills": [elite_basic, elite_rift],
			},
			{
				"id": "e2_back", "name": "咒煙散修", "x": 4, "y": 2,
				"max_hp": 17, "attack_power": 6, "defense": 0,
				"dodge_chance": 0.12, "crit_chance": 0.17, "crit_multiplier": 1.62, "speed": 14,
				"skills": _curse_skills(),
			},
		]
	))
	# 關3：頭目
	list.append(EncounterData.new(
		"stage_boss",
		"第三關 · 偽丹使",
		"頭目會點名心魔最重者。調息、站位、誰去扛——都是賭注。",
		true,
		[
			{
				"id": "boss_front", "name": "偽丹侍從", "x": 2, "y": 0,
				"max_hp": 22, "attack_power": 7, "defense": 1,
				"dodge_chance": 0.06, "crit_chance": 0.15, "crit_multiplier": 1.57, "speed": 12,
				"skills": [
					SkillData.make_attack("guard_cut", "護丹斬", "護衛近擊。", 1.12, 1, 2),
				],
			},
			{
				"id": "boss", "name": "偽丹使", "x": 4, "y": 1,
				"max_hp": 50, "attack_power": 9, "defense": 1,
				"dodge_chance": 0.08, "crit_chance": 0.19, "crit_multiplier": 1.77, "speed": 11,
				"ai_profile": "boss_heart_mark",
				"skills": [
					SkillData.make_attack("false_pill", "偽丹轟", "中距轟擊。", 1.22, 1, 3),
					SkillData.make_attack(
						"heart_mark", "點心魔",
						"點名心魔最重者（可及我方後排）。", 1.12, 1, 4
					),
				],
			},
		]
	))
	return list


static func _curse_skills() -> Array:
	var bolt := SkillData.make_attack("curse_bolt", "咒矢", "帶毒冷箭。", 0.97, 1, 4)
	bolt.apply_poison_stacks = 1
	var mark := SkillData.make_attack("curse_mark", "煙印", "上易傷。", 0.87, 1, 4)
	mark.apply_vulnerable_turns = 2
	return [bolt, mark]
