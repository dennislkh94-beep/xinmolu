class_name SkillData
extends Resource
## 技能資料：效果 + 射程／排位（站位決策用）。

enum TargetType {
	ENEMY_SINGLE,
	ALLY_SINGLE,
}

enum EffectKind {
	ATTACK,
	HEAL,
}

enum RowRule {
	ANY,
	SAME_ROW,
	ADJACENT_ROW,
}

@export var skill_id: StringName = &"skill"
@export var skill_name: String = "技能"
@export_multiline var description: String = ""
@export var target_type: TargetType = TargetType.ENEMY_SINGLE
@export var effect_kind: EffectKind = EffectKind.ATTACK
@export var power_multiplier: float = 1.0
@export var heal_amount: int = 20
## 欄距：前排↔前排=1，前排↔後排=2，後排↔後排=3。
@export var range_min: int = 1
@export var range_max: int = 2
@export var row_rule: RowRule = RowRule.ANY


static func make_attack(
	p_id: String,
	p_name: String,
	p_desc: String,
	p_mult: float = 1.0,
	p_range_min: int = 1,
	p_range_max: int = 2,
	p_row: RowRule = RowRule.ANY
) -> SkillData:
	var s := SkillData.new()
	s.skill_id = StringName(p_id)
	s.skill_name = p_name
	s.description = p_desc
	s.target_type = TargetType.ENEMY_SINGLE
	s.effect_kind = EffectKind.ATTACK
	s.power_multiplier = p_mult
	s.range_min = p_range_min
	s.range_max = p_range_max
	s.row_rule = p_row
	return s


static func make_heal(
	p_id: String,
	p_name: String,
	p_desc: String,
	p_heal: int = 24
) -> SkillData:
	var s := SkillData.new()
	s.skill_id = StringName(p_id)
	s.skill_name = p_name
	s.description = p_desc
	s.target_type = TargetType.ALLY_SINGLE
	s.effect_kind = EffectKind.HEAL
	s.heal_amount = p_heal
	s.range_min = 0
	s.range_max = 99
	s.row_rule = RowRule.ANY
	return s


static func make(p_id: String, p_name: String, p_desc: String) -> SkillData:
	return make_attack(p_id, p_name, p_desc, 1.0)


func needs_target() -> bool:
	return true


func is_enemy_target() -> bool:
	return target_type == TargetType.ENEMY_SINGLE


func is_ally_target() -> bool:
	return target_type == TargetType.ALLY_SINGLE


func is_heal() -> bool:
	return effect_kind == EffectKind.HEAL


func get_full_description() -> String:
	var target_label: String = "敵方單體" if is_enemy_target() else "我方單體（含自己）"
	var effect_line: String
	if is_heal():
		effect_line = "效果：治療 %d" % heal_amount
	else:
		effect_line = "效果：攻擊×%.2f · 欄距%d–%d" % [power_multiplier, range_min, range_max]
	var row_line: String = ""
	match row_rule:
		RowRule.SAME_ROW:
			row_line = "\n排位：需同排"
		RowRule.ADJACENT_ROW:
			row_line = "\n排位：同排或鄰排"
		_:
			row_line = ""
	return "目標：%s\n%s%s\n%s" % [target_label, effect_line, row_line, description]
