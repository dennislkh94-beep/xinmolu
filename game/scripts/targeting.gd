class_name Targeting
extends RefCounted
## 站位／射程合法性：欄距 + 排位規則。


## 欄距＝|Δx|。我 2 欄＋敵 3 欄時，前排↔敵最前＝1，我後排↔敵最後可達 4。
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
	if skill.is_heal() or skill.is_ally_target() or skill.is_buff():
		return true
	var span: int = column_span(caster, target)
	return span >= skill.range_min and span <= skill.range_max


static func can_target(skill: SkillData, caster: Combatant, target: Combatant) -> bool:
	if skill == null or caster == null or target == null:
		return false
	if not caster.is_alive() or not target.is_alive():
		return false
	if skill.is_self_cast():
		return target == caster
	if skill.is_enemy_target() and target.side == caster.side:
		return false
	if skill.is_ally_target() and target.side != caster.side:
		return false
	if skill.target_type == SkillData.TargetType.ENEMY_ROW:
		if target.grid_y != caster.grid_y:
			return false
	if not range_ok(skill, caster, target):
		return false
	if not row_ok(skill, caster, target):
		return false
	return true


static func opposing_side(caster: Combatant) -> Combatant.CombatSide:
	return Combatant.CombatSide.ENEMY if caster.is_ally() else Combatant.CombatSide.ALLY


static func valid_targets(
	state: BattleState,
	caster: Combatant,
	skill: SkillData
) -> Array[Combatant]:
	var out: Array[Combatant] = []
	if caster == null or skill == null:
		return out
	if skill.is_self_cast():
		if caster.is_alive():
			out.append(caster)
		return out
	var pool: Array[Combatant]
	if skill.is_ally_target():
		pool = state.living(caster.side)
	else:
		pool = state.living(opposing_side(caster))
	for t in pool:
		if can_target(skill, caster, t):
			out.append(t)
	return out


static func column_allies(state: BattleState, ally: Combatant) -> Array[Combatant]:
	var out: Array[Combatant] = []
	if ally == null:
		return out
	for c in state.living(ally.side):
		if c.grid_x == ally.grid_x:
			out.append(c)
	return out


static func row_opponents(state: BattleState, caster: Combatant) -> Array[Combatant]:
	var out: Array[Combatant] = []
	if caster == null:
		return out
	for c in state.living(opposing_side(caster)):
		if c.grid_y == caster.grid_y:
			out.append(c)
	return out


static func deny_reason(skill: SkillData, caster: Combatant, target: Combatant) -> String:
	if skill == null or target == null or caster == null:
		return "無效目標"
	if skill.is_self_cast() and target != caster:
		return "僅能對自身"
	if skill.is_enemy_target() and target.side == caster.side:
		return "需選對方單位"
	if skill.is_ally_target() and target.side != caster.side:
		return "需選己方"
	if not range_ok(skill, caster, target):
		return "射程不足（欄距%d，需%d–%d）" % [
			column_span(caster, target), skill.range_min, skill.range_max,
		]
	if not row_ok(skill, caster, target):
		return "排位不合"
	return ""
