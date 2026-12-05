class_name CombatMath
extends RefCounted
## 攻擊／治療結算。僅我方累積心魔。


static func roll_hit(rng: RandomNumberGenerator, defender: Combatant) -> bool:
	return rng.randf() >= defender.dodge_chance


static func roll_crit(rng: RandomNumberGenerator, attacker: Combatant) -> bool:
	return rng.randf() < attacker.crit_chance


static func base_damage(attacker: Combatant, defender: Combatant, mult: float = 1.0) -> int:
	return maxi(1, int(round(float(attacker.attack_power - defender.defense) * mult)))


static func _as_skill(skill: Variant) -> SkillData:
	if skill is SkillData:
		return skill
	return null


static func resolve_skill(
	rng: RandomNumberGenerator,
	caster: Combatant,
	target: Combatant,
	skill: Variant = null
) -> Dictionary:
	var sd: SkillData = _as_skill(skill)
	if sd != null and sd.is_heal():
		return resolve_heal(caster, target, sd)
	return resolve_attack(rng, caster, target, skill)


static func resolve_heal(caster: Combatant, target: Combatant, skill: SkillData) -> Dictionary:
	var amount: int = skill.heal_amount if skill != null else 20
	var result: Dictionary = {
		"attacker_id": caster.id,
		"defender_id": target.id,
		"skill_id": String(skill.skill_id) if skill else "",
		"skill_name": skill.skill_name if skill else "治療",
		"healed": 0,
		"damage_dealt": 0,
		"dodged": false,
		"crit": false,
		"log": "",
	}
	if not caster.is_alive() or not target.is_alive():
		result["log"] = "%s 無法施術（單位已陣亡）。" % caster.display_name
		return result
	var healed: int = target.heal(amount)
	result["healed"] = healed
	# 施術仍可能逼出心魔（我方）
	caster.add_heart_demon(1)
	result["log"] = "%s 使出「%s」為 %s 續 %d 點氣血（HP %d/%d）" % [
		caster.display_name,
		result["skill_name"],
		target.display_name,
		healed,
		target.hp,
		target.max_hp,
	]
	return result


static func resolve_attack(
	rng: RandomNumberGenerator,
	attacker: Combatant,
	defender: Combatant,
	skill: Variant = null
) -> Dictionary:
	var sd: SkillData = _as_skill(skill)
	var skill_name: String = sd.skill_name if sd != null else "攻擊"
	var skill_id: String = String(sd.skill_id) if sd != null else ""
	var mult: float = sd.power_multiplier if sd != null else 1.0

	var result: Dictionary = {
		"attacker_id": attacker.id,
		"defender_id": defender.id,
		"skill_id": skill_id,
		"skill_name": skill_name,
		"dodged": false,
		"crit": false,
		"raw_damage": 0,
		"damage_dealt": 0,
		"healed": 0,
		"heart_demon_gained": 0,
		"overload_self_damage": 0,
		"defender_hp_after": defender.hp,
		"attacker_hp_after": attacker.hp,
		"log": "",
	}

	if not attacker.is_alive() or not defender.is_alive():
		result["log"] = "%s 無法行動（單位已陣亡）。" % attacker.display_name
		return result

	if not roll_hit(rng, defender):
		result["dodged"] = true
		result["log"] = "%s 使出「%s」攻擊 %s —— 被閃避！" % [
			attacker.display_name, skill_name, defender.display_name,
		]
		return result

	var raw: float = float(base_damage(attacker, defender, mult))
	raw *= 1.0 + attacker.heart_demon_damage_bonus()

	var is_crit: bool = roll_crit(rng, attacker)
	result["crit"] = is_crit
	if is_crit:
		raw *= attacker.crit_multiplier

	var damage: int = maxi(1, int(round(raw)))
	result["raw_damage"] = damage
	var dealt: int = defender.apply_damage(damage)
	result["damage_dealt"] = dealt
	result["defender_hp_after"] = defender.hp

	if attacker.uses_heart_demon():
		attacker.add_heart_demon(2)
		result["heart_demon_gained"] = 2
		var overload: int = attacker.heart_demon_overload_self_damage()
		if overload > 0:
			attacker.apply_damage(overload)
			result["overload_self_damage"] = overload

	# 敵方暴擊：傷口灌魔——受傷我方心魔上升
	var crit_demon: int = 0
	if is_crit and not attacker.is_ally() and defender.uses_heart_demon():
		defender.add_heart_demon(Combatant.ENEMY_CRIT_HEART_DEMON)
		crit_demon = Combatant.ENEMY_CRIT_HEART_DEMON
	result["crit_heart_demon"] = crit_demon
	result["attacker_hp_after"] = attacker.hp

	var crit_tag: String = "【會心】" if is_crit else ""
	var overload_tag: String = ""
	if int(result["overload_self_damage"]) > 0:
		overload_tag = "（心魔反噬 %d）" % int(result["overload_self_damage"])
	var crit_demon_tag: String = ""
	if crit_demon > 0:
		crit_demon_tag = "；傷口灌魔 心魔+%d（現 %d/%d）" % [
			crit_demon, defender.heart_demon, defender.max_heart_demon,
		]
	result["log"] = "%s 使出「%s」攻擊 %s %s造成 %d 傷害（剩餘 HP %d）%s%s" % [
		attacker.display_name,
		skill_name,
		defender.display_name,
		crit_tag,
		dealt,
		defender.hp,
		overload_tag,
		crit_demon_tag,
	]
	return result
