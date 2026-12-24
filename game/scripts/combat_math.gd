class_name CombatMath
extends RefCounted
## 攻擊／治療／狀態結算。調參見 docs/COMBAT_MATH.md。

const ASSUMED_DEFENSE_FOR_MIN: int = 2
const TUNREN_XUEBU_K: float = 0.50
const TUNREN_XUEBU_CAP: float = 1.50


## UI 預覽：對方 0 防、不計暴擊；兩端相同則顯示單值。
static func estimate_damage_ui_preview(caster: Combatant, skill: SkillData) -> Vector2i:
	if caster == null or skill == null or skill.is_heal() or skill.is_buff():
		return Vector2i.ZERO
	var mult: float = skill.power_multiplier * caster.outgoing_damage_multiplier()
	var d: int = maxi(1, int(round(float(caster.effective_attack_power()) * mult)))
	return Vector2i(d, d)


## 鎖定目標時：用真實防禦、不計暴擊的絕對預估。
static func estimate_damage_ui_vs(
	caster: Combatant,
	defender: Combatant,
	skill: SkillData
) -> Vector2i:
	if caster == null or skill == null or skill.is_heal() or skill.is_buff():
		return Vector2i.ZERO
	if defender == null or not defender.is_alive():
		return estimate_damage_ui_preview(caster, skill)
	var mult: float = (
		skill.power_multiplier
		* caster.outgoing_damage_multiplier()
		* defender.incoming_damage_multiplier()
	)
	var def: int = defender.effective_defense()
	var d: int = maxi(1, int(round(float(maxi(0, caster.effective_attack_power() - def)) * mult)))
	return Vector2i(d, d)


static func roll_hit(
	rng: RandomNumberGenerator,
	defender: Combatant,
	extra_dodge: float = 0.0
) -> bool:
	var dodge: float = clampf(defender.dodge_chance + extra_dodge, 0.0, 0.95)
	return rng.randf() >= dodge


static func roll_crit(
	rng: RandomNumberGenerator,
	attacker: Combatant,
	karma: Dictionary = {}
) -> bool:
	var chance: float = attacker.crit_chance
	if attacker.is_ally():
		chance += float(karma.get("ally_crit_bonus", 0.0))
	else:
		chance += float(karma.get("enemy_crit_bonus", 0.0))
	return rng.randf() < clampf(chance, 0.0, 0.95)


static func base_damage(attacker: Combatant, defender: Combatant, mult: float = 1.0) -> int:
	var def: int = defender.effective_defense() if defender != null else 0
	return maxi(1, int(round(float(attacker.effective_attack_power() - def) * mult)))


static func estimate_damage_range(caster: Combatant, skill: SkillData) -> Vector2i:
	## 無指定目標時：僅作內部／測試用保守區間（UI 應改走相對表述）
	return estimate_damage_range_vs(caster, null, skill)


## 有目標時用真實防禦；無目標回傳基於假設防的區間（供測試）。
static func estimate_damage_range_vs(
	caster: Combatant,
	defender: Combatant,
	skill: SkillData
) -> Vector2i:
	if caster == null or skill == null or skill.is_heal() or skill.is_buff():
		return Vector2i.ZERO
	var mult: float = skill.power_multiplier * caster.outgoing_damage_multiplier()
	var def_for_min: int = ASSUMED_DEFENSE_FOR_MIN
	var def_for_max: int = 0
	if defender != null and defender.is_alive():
		def_for_min = defender.effective_defense()
		def_for_max = defender.effective_defense()
		mult *= defender.incoming_damage_multiplier()
	var atk: int = caster.effective_attack_power()
	var dmin: int = maxi(1, int(round(float(atk - def_for_min) * mult)))
	var dmax: int = maxi(1, int(round(
		float(maxi(0, atk - def_for_max)) * mult
		* (1.0 + caster.heart_demon_damage_bonus())
		* caster.crit_multiplier
	)))
	if dmax < dmin:
		dmax = dmin
	return Vector2i(dmin, dmax)


static func _as_skill(skill: Variant) -> SkillData:
	if skill is SkillData:
		return skill
	return null


## 施放時自傷（改命自損等）；寫入 result["self_hp_damage"]。
static func apply_self_hp_cost(caster: Combatant, skill: SkillData, result: Dictionary) -> void:
	if caster == null or skill == null or skill.self_hp_cost <= 0:
		return
	if not caster.is_alive():
		return
	var dealt: int = caster.apply_damage(skill.self_hp_cost, false)
	result["self_hp_damage"] = dealt
	result["attacker_hp_after"] = caster.hp


static func resolve_skill(
	rng: RandomNumberGenerator,
	caster: Combatant,
	target: Combatant,
	skill: Variant = null,
	karma: Dictionary = {}
) -> Dictionary:
	var sd: SkillData = _as_skill(skill)
	if sd != null and sd.is_heal():
		return resolve_heal(caster, target, sd)
	if sd != null and sd.is_buff():
		return resolve_buff(caster, target, sd)
	return resolve_attack(rng, caster, target, skill, karma)


static func resolve_buff(caster: Combatant, target: Combatant, skill: SkillData) -> Dictionary:
	var result: Dictionary = {
		"attacker_id": caster.id,
		"defender_id": target.id if target else caster.id,
		"skill_id": String(skill.skill_id) if skill else "",
		"skill_name": skill.skill_name if skill else "增益",
		"healed": 0,
		"damage_dealt": 0,
		"dodged": false,
		"crit": false,
		"support": true,
		"buff_fx": true,
		"log": "",
	}
	var buff_target: Combatant = target if target != null else caster
	if not caster.is_alive() or buff_target == null or not buff_target.is_alive():
		result["log"] = "%s 無法施術（單位已陣亡）。" % caster.display_name
		return result
	var parts: PackedStringArray = PackedStringArray()
	if skill.apply_taunt_turns > 0:
		buff_target.add_or_refresh_status(
			Combatant.STATUS_TAUNT, skill.apply_taunt_turns
		)
		parts.append("嘲諷%d回" % skill.apply_taunt_turns)
	if skill.apply_fortify_turns > 0:
		buff_target.add_or_refresh_status(
			Combatant.STATUS_FORTIFY, skill.apply_fortify_turns, 1, skill.fortify_defense
		)
		parts.append("防+%d（%d回）" % [skill.fortify_defense, skill.apply_fortify_turns])
	if skill.apply_focus_turns > 0:
		buff_target.add_or_refresh_status(
			Combatant.STATUS_FOCUS, skill.apply_focus_turns
		)
		parts.append("集氣%d回" % skill.apply_focus_turns)
	if skill.self_heart_demon > 0 and caster.uses_heart_demon():
		caster.add_heart_demon(skill.self_heart_demon)
		parts.append("心魔+%d" % skill.self_heart_demon)
	apply_self_hp_cost(caster, skill, result)
	if int(result.get("self_hp_damage", 0)) > 0:
		parts.append("自傷%d" % int(result["self_hp_damage"]))
	result["log"] = "%s 使出「%s」——%s（%s）" % [
		caster.display_name,
		skill.skill_name,
		buff_target.display_name,
		"、".join(parts) if not parts.is_empty() else "生效",
	]
	return result


static func resolve_heal(caster: Combatant, target: Combatant, skill: SkillData) -> Dictionary:
	var amount: int = skill.heal_amount if skill != null else 20
	if (
		skill != null
		and skill.xuebu_enabled
		and target != null
		and target.is_alive()
		and target.max_hp > 0
	):
		var missing_ratio: float = 1.0 - float(target.hp) / float(target.max_hp)
		var xmult: float = minf(
			TUNREN_XUEBU_CAP,
			1.0 + TUNREN_XUEBU_K * missing_ratio
		)
		amount = maxi(1, int(round(float(amount) * xmult)))
	var result: Dictionary = {
		"attacker_id": caster.id,
		"defender_id": target.id,
		"skill_id": String(skill.skill_id) if skill else "",
		"skill_name": skill.skill_name if skill else "治療",
		"healed": 0,
		"damage_dealt": 0,
		"dodged": false,
		"crit": false,
		"support": true,
		"heal_fx": true,
		"log": "",
	}
	if not caster.is_alive() or not target.is_alive():
		result["log"] = "%s 無法施術（單位已陣亡）。" % caster.display_name
		return result
	if target.turn_affliction == Combatant.AFFLICTION_FALSE_IMMORTAL:
		result["log"] = "%s 使出「%s」——%s 陷於偽仙自矜，拒受續命。" % [
			caster.display_name, result["skill_name"], target.display_name,
		]
		return result
	var overflow_ok: bool = skill != null and skill.overflow_to_shield
	var healed: int = target.heal(amount, false, overflow_ok)
	result["healed"] = healed
	if overflow_ok and target.shield_hp > 0:
		result["shield_hp"] = target.shield_hp
	if skill != null and skill.delayed_heal_ratio > 0.0:
		target.pending_heal += maxi(1, int(round(float(amount) * skill.delayed_heal_ratio)))
	var demon_txt: String = ""
	var demon_cut: int = 0
	if skill != null:
		demon_cut = skill.heal_heart_demon + skill.extra_heal_heart_demon
	if demon_cut > 0 and target.uses_heart_demon():
		var relieved: int = target.reduce_heart_demon(demon_cut)
		demon_txt = "，心魔−%d" % relieved
	caster.add_heart_demon(2)
	apply_self_hp_cost(caster, skill, result)
	var self_hurt := ""
	if int(result.get("self_hp_damage", 0)) > 0:
		self_hurt = "，自傷%d" % int(result["self_hp_damage"])
	result["log"] = "%s 使出「%s」為 %s 續 %d 點氣血（HP %d/%d）%s%s" % [
		caster.display_name,
		result["skill_name"],
		target.display_name,
		healed,
		target.hp,
		target.max_hp,
		demon_txt,
		self_hurt,
	]
	return result


static func resolve_attack(
	rng: RandomNumberGenerator,
	attacker: Combatant,
	defender: Combatant,
	skill: Variant = null,
	karma: Dictionary = {}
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
		"self_hp_damage": 0,
		"defender_hp_after": defender.hp,
		"attacker_hp_after": attacker.hp,
		"log": "",
	}

	if not attacker.is_alive() or not defender.is_alive():
		result["log"] = "%s 無法行動（單位已陣亡）。" % attacker.display_name
		return result

	## 施放即自傷（異化自損）；閃避前也結算
	if sd != null:
		apply_self_hp_cost(attacker, sd, result)

	var extra_dodge: float = sd.yanmu_dodge if sd != null else 0.0
	if not roll_hit(rng, defender, extra_dodge):
		result["dodged"] = true
		var self_tag := ""
		if int(result.get("self_hp_damage", 0)) > 0:
			self_tag = "（自傷%d）" % int(result["self_hp_damage"])
		result["log"] = "%s 使出「%s」攻擊 %s —— 被閃避！%s" % [
			attacker.display_name, skill_name, defender.display_name, self_tag,
		]
		result["attacker_hp_after"] = attacker.hp
		return result

	var raw: float = float(base_damage(attacker, defender, mult))
	raw *= 1.0 + attacker.heart_demon_damage_bonus()
	raw *= attacker.outgoing_damage_multiplier()
	raw *= defender.incoming_damage_multiplier()

	var is_crit: bool = roll_crit(rng, attacker, karma)
	result["crit"] = is_crit
	if is_crit:
		raw *= attacker.crit_multiplier

	var damage: int = maxi(1, int(round(raw)))
	if not attacker.is_ally():
		var emult: float = float(karma.get("enemy_damage_mult", 1.0))
		if emult != 1.0:
			damage = maxi(1, int(round(float(damage) * emult)))
	result["raw_damage"] = damage
	var dealt: int = defender.apply_damage(damage, true)
	result["damage_dealt"] = dealt
	result["defender_hp_after"] = defender.hp
	if sd != null and sd.lifesteal_ratio > 0.0 and dealt > 0 and attacker.is_alive():
		var steal: int = maxi(1, int(round(float(dealt) * sd.lifesteal_ratio)))
		var got: int = attacker.heal(steal, true, false)
		result["lifesteal"] = got

	var counter_dealt: int = 0
	if defender.has_status(Combatant.STATUS_COUNTERSHOCK) and attacker.is_alive():
		var reflect: int = maxi(1, int(round(float(defender.attack_power) * Combatant.COUNTERSHOCK_ATK_MULT)))
		counter_dealt = attacker.apply_damage(reflect, true)
		defender._remove_status(Combatant.STATUS_COUNTERSHOCK)
		result["countershock_damage"] = counter_dealt

	var status_bits: PackedStringArray = PackedStringArray()
	if sd != null:
		if sd.apply_vulnerable_turns > 0:
			defender.add_or_refresh_status(
				Combatant.STATUS_VULNERABLE, sd.apply_vulnerable_turns
			)
			status_bits.append("易傷")
		if sd.apply_poison_stacks > 0:
			defender.add_or_refresh_status(
				Combatant.STATUS_POISON, 99, sd.apply_poison_stacks
			)
			status_bits.append("毒+%d" % sd.apply_poison_stacks)
		if sd.apply_break_turns > 0:
			defender.add_or_refresh_status(
				Combatant.STATUS_BREAK, sd.apply_break_turns
			)
			status_bits.append("破勢")
		if sd.apply_armor_break_turns > 0 and sd.armor_break_defense > 0:
			## 破甲：以負值固防表示防禦暫降
			defender.add_or_refresh_status(
				Combatant.STATUS_FORTIFY,
				sd.apply_armor_break_turns,
				1,
				-sd.armor_break_defense
			)
			status_bits.append("破甲防−%d" % sd.armor_break_defense)
		if sd.apply_countershock_stacks > 0:
			attacker.add_or_refresh_status(
				Combatant.STATUS_COUNTERSHOCK, 99, sd.apply_countershock_stacks
			)
			status_bits.append("反震")

	var demon_gain: int = 0
	if attacker.uses_heart_demon():
		var base_gain: int = Combatant.ATTACK_HEART_DEMON_GAIN + maxi(0, attacker.extra_attack_heart_demon)
		attacker.add_heart_demon(base_gain)
		demon_gain = base_gain
		if sd != null and sd.self_heart_demon > 0:
			attacker.add_heart_demon(sd.self_heart_demon)
			demon_gain += sd.self_heart_demon
		result["heart_demon_gained"] = demon_gain
		var overload: int = attacker.heart_demon_overload_self_damage()
		if overload > 0:
			attacker.apply_damage(overload, false)
			result["overload_self_damage"] = overload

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
	var status_tag: String = ("；" + "、".join(status_bits)) if not status_bits.is_empty() else ""
	var self_demon_tag: String = ""
	if demon_gain > Combatant.ATTACK_HEART_DEMON_GAIN:
		self_demon_tag = "；自身心魔+%d" % demon_gain
	elif demon_gain > 0:
		self_demon_tag = ""
	var counter_tag: String = ""
	if counter_dealt > 0:
		counter_tag = "；反震 %d" % counter_dealt
	var self_hp_tag: String = ""
	if int(result.get("self_hp_damage", 0)) > 0:
		self_hp_tag = "；自傷%d" % int(result["self_hp_damage"])
	result["log"] = "%s 使出「%s」攻擊 %s %s造成 %d 傷害（剩餘 HP %d）%s%s%s%s%s%s" % [
		attacker.display_name,
		skill_name,
		defender.display_name,
		crit_tag,
		dealt,
		defender.hp,
		overload_tag,
		crit_demon_tag,
		status_tag,
		self_demon_tag,
		counter_tag,
		self_hp_tag,
	]
	result["attacker_hp_after"] = attacker.hp
	return result
