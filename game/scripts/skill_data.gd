class_name SkillData
extends Resource
## 技能資料：效果 + 射程／排位／狀態附加（站位決策用）。

enum TargetType {
	ENEMY_SINGLE,
	ENEMY_ROW,
	ALLY_SINGLE,
	ALLY_COLUMN,
	SELF,
}

enum EffectKind {
	ATTACK,
	HEAL,
	BUFF,
}

## 改命用五類（DUOJI／PHASE 2）
enum SkillTag {
	ATTACK,
	DEFENSE,
	HEAL,
	WEAKEN,
	SUPPORT,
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
@export var skill_tag: SkillTag = SkillTag.ATTACK
@export var power_multiplier: float = 1.0
@export var heal_amount: int = 20
## 欄距：前排↔前排=1，前排↔後排=2，後排↔後排=3。
@export var range_min: int = 1
@export var range_max: int = 2
@export var row_rule: RowRule = RowRule.ANY

## —— 附加效果（見 docs/COMBAT_MATH.md）——
@export var self_heart_demon: int = 0
@export var heal_heart_demon: int = 0
@export var apply_vulnerable_turns: int = 0
@export var apply_taunt_turns: int = 0
@export var apply_fortify_turns: int = 0
@export var fortify_defense: int = 0
@export var apply_focus_turns: int = 0
@export var apply_poison_stacks: int = 0
@export var apply_break_turns: int = 0
@export var apply_countershock_stacks: int = 0
## 使用時先蓄力，下回合才結算。
@export var requires_windup: bool = false
## 結算後施加脫力（跳過下一次行動）。
@export var exhaust_after: bool = false
@export var exhaust_turns: int = 1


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
	s.skill_tag = SkillTag.ATTACK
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
	s.skill_tag = SkillTag.HEAL
	s.heal_amount = p_heal
	s.range_min = 0
	s.range_max = 99
	s.row_rule = RowRule.ANY
	return s


static func tag_key(tag: SkillTag) -> String:
	match tag:
		SkillTag.DEFENSE:
			return "defense"
		SkillTag.HEAL:
			return "heal"
		SkillTag.WEAKEN:
			return "weaken"
		SkillTag.SUPPORT:
			return "support"
		_:
			return "attack"


static func tag_label(tag: SkillTag) -> String:
	match tag:
		SkillTag.DEFENSE:
			return "防禦"
		SkillTag.HEAL:
			return "治療"
		SkillTag.WEAKEN:
			return "削弱"
		SkillTag.SUPPORT:
			return "輔助"
		_:
			return "攻擊"


static func make(p_id: String, p_name: String, p_desc: String) -> SkillData:
	return make_attack(p_id, p_name, p_desc, 1.0)


func needs_target() -> bool:
	return target_type != TargetType.SELF


func is_enemy_target() -> bool:
	return (
		target_type == TargetType.ENEMY_SINGLE
		or target_type == TargetType.ENEMY_ROW
	)


func is_ally_target() -> bool:
	return (
		target_type == TargetType.ALLY_SINGLE
		or target_type == TargetType.ALLY_COLUMN
		or target_type == TargetType.SELF
	)


func is_heal() -> bool:
	return effect_kind == EffectKind.HEAL


func is_buff() -> bool:
	return effect_kind == EffectKind.BUFF


func is_self_cast() -> bool:
	return target_type == TargetType.SELF


func get_full_description(caster: Combatant = null) -> String:
	var target_label: String
	match target_type:
		TargetType.ENEMY_SINGLE:
			target_label = "敵方單體"
		TargetType.ENEMY_ROW:
			target_label = "敵方同排全體"
		TargetType.ALLY_SINGLE:
			target_label = "我方單體（含自己）"
		TargetType.ALLY_COLUMN:
			target_label = "我方同欄全體"
		TargetType.SELF:
			target_label = "自身"
		_:
			target_label = "—"
	var effect_line: String
	if is_heal():
		effect_line = "治療 %d" % heal_amount
		if heal_heart_demon > 0:
			effect_line += " · 目標心魔−%d" % heal_heart_demon
	elif is_buff():
		effect_line = "增益／控場"
	else:
		if caster != null:
			var rng: Vector2i = CombatMath.estimate_damage_range(caster, self)
			effect_line = "傷害約 %d–%d · 欄距%d–%d" % [rng.x, rng.y, range_min, range_max]
		else:
			effect_line = "攻擊倍率×%.2f · 欄距%d–%d" % [power_multiplier, range_min, range_max]
	var extras: PackedStringArray = PackedStringArray()
	if self_heart_demon > 0:
		extras.append("自身心魔+%d" % self_heart_demon)
	if apply_vulnerable_turns > 0:
		extras.append("易傷%d回" % apply_vulnerable_turns)
	if apply_taunt_turns > 0:
		extras.append("嘲諷%d回" % apply_taunt_turns)
	if apply_fortify_turns > 0:
		extras.append("防+%d（%d回）" % [fortify_defense, apply_fortify_turns])
	if apply_focus_turns > 0:
		extras.append("集氣%d回" % apply_focus_turns)
	if apply_poison_stacks > 0:
		extras.append("上毒+%d層" % apply_poison_stacks)
	if apply_break_turns > 0:
		extras.append("破勢%d回" % apply_break_turns)
	if apply_countershock_stacks > 0:
		extras.append("反震×%d" % apply_countershock_stacks)
	if requires_windup:
		extras.append("需蓄力1回")
	if exhaust_after:
		extras.append("之後脫力%d回" % maxi(1, exhaust_turns))
	var extra_line: String = ("\n附加：" + "、".join(extras)) if not extras.is_empty() else ""
	var row_line: String = ""
	match row_rule:
		RowRule.SAME_ROW:
			row_line = "\n排位：需同排"
		RowRule.ADJACENT_ROW:
			row_line = "\n排位：同排或鄰排"
		_:
			row_line = ""
	return "目標：%s\n%s%s%s\n%s" % [target_label, effect_line, extra_line, row_line, description]
