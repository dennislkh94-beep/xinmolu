class_name Targeting
extends RefCounted
## 站位／射程合法性：欄距 + 排位規則。


## 左右半場欄距：前排↔前排=1，前排↔後排=2，後排↔後排=3。
static func column_span(a: Combatant, b: Combatant) -> int:
	return absi(a.grid_x - b.grid_x)


static func row_ok(skill: SkillData, caster: Combatant, target: Combatant) -> bool:
	var dy: int = absi(caster.grid_y - target.grid_y)
	match skill.row_rule:
		SkillData.RowRule.SAME_ROW:
			return dy == 0
		SkillData.RowRule.ADJACENT_ROW:
			return dy <= 1
		_:
			return true


static func range_ok(skill: SkillData, caster: Combatant, target: Combatant) -> bool:
	if skill == null:
		return false
	if skill.is_heal() or skill.is_ally_target():
		return true
	var span: int = column_span(caster, target)
	return span >= skill.range_min and span <= skill.range_max


static func can_target(skill: SkillData, caster: Combatant, target: Combatant) -> bool:
	if skill == null or caster == null or target == null:
		return false
	if not caster.is_alive() or not target.is_alive():
		return false
	if skill.is_enemy_target() and target.is_ally():
		return false
	if skill.is_ally_target() and not target.is_ally():
		return false
	if not range_ok(skill, caster, target):
		return false
	if not row_ok(skill, caster, target):
		return false
	return true


static func valid_targets(
	state: BattleState,
	caster: Combatant,
	skill: SkillData
) -> Array[Combatant]:
	var out: Array[Combatant] = []
	if caster == null or skill == null:
		return out
	var pool: Array[Combatant]
	if skill.is_ally_target():
		pool = state.living(Combatant.CombatSide.ALLY)
	else:
		pool = state.living(Combatant.CombatSide.ENEMY)
	for t in pool:
		if can_target(skill, caster, t):
			out.append(t)
	return out


static func deny_reason(skill: SkillData, caster: Combatant, target: Combatant) -> String:
	if skill == null or target == null:
		return "無效目標"
	if skill.is_enemy_target() and target.is_ally():
		return "需選敵方"
	if skill.is_ally_target() and not target.is_ally():
		return "需選我方"
	if not range_ok(skill, caster, target):
		return "射程不足（欄距%d，需%d–%d）" % [
			column_span(caster, target), skill.range_min, skill.range_max,
		]
	if not row_ok(skill, caster, target):
		return "排位不合"
	return ""
