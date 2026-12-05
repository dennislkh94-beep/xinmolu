class_name EncounterData
extends RefCounted
## 單關遭遇：名稱、敵人清單、頭目標記。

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
	# 關1：廢徑遭遇——前排雜兵，教近戰射程
	list.append(EncounterData.new(
		"stage_1",
		"第一關 · 廢徑遭遇",
		"廢觀外徑，兩名棄徒殘影擋路。近戰夠不著後排——若它們站前排。",
		false,
		[
			{
				"id": "e1_front", "name": "棄徒殘影", "x": 2, "y": 1,
				"max_hp": 55, "attack_power": 19, "defense": 2,
				"dodge_chance": 0.05, "crit_chance": 0.12, "crit_multiplier": 1.5, "speed": 11,
				"skills": [
					SkillData.make_attack("slash", "撕扯", "近撲撕咬。", 1.0, 1, 2),
				],
			},
			{
				"id": "e1_front2", "name": "饑餓影奴", "x": 2, "y": 2,
				"max_hp": 50, "attack_power": 21, "defense": 2,
				"dodge_chance": 0.08, "crit_chance": 0.14, "crit_multiplier": 1.55, "speed": 13,
				"skills": [
					SkillData.make_attack("bite", "噬咬", "撲咬氣血。", 1.05, 1, 2),
				],
			},
		]
	))
	# 關2：禁地餘黨——前後排＋速度壓迫
	list.append(EncounterData.new(
		"stage_2",
		"第二關 · 禁地餘黨",
		"前排硬抗，後排放冷箭。注意速度序——誰先動手清威脅。",
		false,
		[
			{
				"id": "e2_tank", "name": "禁地守屍", "x": 2, "y": 1,
				"max_hp": 95, "attack_power": 22, "defense": 7,
				"dodge_chance": 0.04, "crit_chance": 0.1, "crit_multiplier": 1.45, "speed": 8,
				"skills": [
					SkillData.make_attack("slam", "搗脈", "近身猛砸。", 1.15, 1, 2),
				],
			},
			{
				"id": "e2_back", "name": "冷箭僞修", "x": 3, "y": 2,
				"max_hp": 60, "attack_power": 24, "defense": 2,
				"dodge_chance": 0.12, "crit_chance": 0.2, "crit_multiplier": 1.85, "speed": 15,
				"skills": [
					SkillData.make_attack("bolt", "陰矢", "可襲後排。", 1.05, 1, 3),
					SkillData.make_attack("heavy_bolt", "穿影矢", "加重一箭。", 1.25, 1, 3),
				],
			},
		]
	))
	# 關3：頭目——偽丹使
	list.append(EncounterData.new(
		"stage_boss",
		"第三關 · 偽丹使",
		"頭目會點名心魔最重者。調息、站位、誰去扛——都是賭注。",
		true,
		[
			{
				"id": "boss_front", "name": "偽丹侍從", "x": 2, "y": 0,
				"max_hp": 70, "attack_power": 23, "defense": 4,
				"dodge_chance": 0.06, "crit_chance": 0.14, "crit_multiplier": 1.55, "speed": 12,
				"skills": [
					SkillData.make_attack("guard_cut", "護丹斬", "護衛近擊。", 1.1, 1, 2),
				],
			},
			{
				"id": "boss", "name": "偽丹使", "x": 3, "y": 1,
				"max_hp": 160, "attack_power": 28, "defense": 5,
				"dodge_chance": 0.08, "crit_chance": 0.18, "crit_multiplier": 1.75, "speed": 11,
				"ai_profile": "boss_heart_mark",
				"skills": [
					SkillData.make_attack("false_pill", "偽丹轟", "近中距轟擊。", 1.2, 1, 2),
					SkillData.make_attack(
						"heart_mark", "點心魔",
						"點名心魔最重者（可及後排）。", 1.1, 1, 3
					),
				],
			},
		]
	))
	return list
