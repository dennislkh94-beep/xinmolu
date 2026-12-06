extends SceneTree
## 無畫面戰鬥邏輯測試

const PASS := "PASS"
const FAIL := "FAIL"


func _init() -> void:
	var failures: int = 0
	failures += _test_attributes_present()
	failures += _test_grid_sides()
	failures += _test_dodge_and_damage()
	failures += _test_enemy_no_heart_demon()
	failures += _test_breathe_reduces_demon()
	failures += _test_death_return_penalties()
	failures += _test_move_adjacent_and_column_demon()
	failures += _test_heal_skill()
	failures += _test_range_melee_vs_backline()
	failures += _test_collapse_can_hit_ally()
	failures += _test_possession_clarity_and_threshold()
	failures += _test_possession_roll_chances_sum()
	failures += _test_battle_end_when_side_wiped()
	failures += _test_campaign_has_three_stages()
	failures += _test_speed_initiative_order()
	failures += _test_sacrifice_self_blood_and_once()
	failures += _test_force_sacrifice_chance_bounds()
	failures += _test_force_sacrifice_tiers()
	failures += _test_alchemy_dao_regen_and_pill()
	failures += _test_sacrifice_exclude_next_stage()
	failures += _test_enemy_crit_adds_heart_demon()
	failures += _test_frontier_push_after_empty_round()
	failures += _test_default_party_positions()
	failures += _test_enemy_can_target_allies()
	failures += _test_enemy_ai_not_only_alchemy()
	failures += _test_party_skill_kits()
	failures += _test_status_vuln_focus_poison_taunt()
	failures += _test_damage_range_estimate()
	failures += _test_full_auto_skirmish()
	failures += _test_telemetry_disabled_under_headless_by_default()
	failures += _test_telemetry_write_smoke_when_enabled()

	if failures == 0:
		print("ALL_TESTS_PASSED")
		quit(0)
	else:
		print("TESTS_FAILED count=%d" % failures)
		quit(1)


func _expect(cond: bool, name: String) -> int:
	if cond:
		print("%s %s" % [PASS, name])
		return 0
	print("%s %s" % [FAIL, name])
	return 1


func _test_attributes_present() -> int:
	var c := Combatant.new("t", "測", Combatant.CombatSide.ALLY, 0, 0, {
		"max_hp": 50, "heart_demon": 3, "defense": 4, "speed": 13,
		"dao_path": Combatant.DAO_BODY,
		"skills": [SkillData.make_attack("t_skill", "測技", "測試")],
	})
	return _expect(c.uses_heart_demon() and c.dao_path == Combatant.DAO_BODY, "attributes_readable")


func _test_grid_sides() -> int:
	var state := BattleState.new(1)
	var ally_ok: bool = state.add_combatant(Combatant.new("a", "A", Combatant.CombatSide.ALLY, 1, 0, {"max_hp": 10}))
	var ally_bad: bool = not state.add_combatant(Combatant.new("a2", "A2", Combatant.CombatSide.ALLY, 3, 0, {"max_hp": 10}))
	var enemy_ok: bool = state.add_combatant(Combatant.new("e", "E", Combatant.CombatSide.ENEMY, 2, 0, {"max_hp": 10}))
	var enemy_bad: bool = not state.add_combatant(Combatant.new("e2", "E2", Combatant.CombatSide.ENEMY, 0, 1, {"max_hp": 10}))
	return _expect(ally_ok and ally_bad and enemy_ok and enemy_bad, "grid_side_slots")


func _test_dodge_and_damage() -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var atk := Combatant.new("a", "攻", Combatant.CombatSide.ALLY, 0, 0, {
		"max_hp": 100, "attack_power": 30, "defense": 0,
		"dodge_chance": 0.0, "crit_chance": 0.0, "crit_multiplier": 2.0, "heart_demon": 0,
	})
	var def := Combatant.new("d", "守", Combatant.CombatSide.ENEMY, 2, 0, {
		"max_hp": 100, "attack_power": 10, "defense": 10,
		"dodge_chance": 0.0, "crit_chance": 0.0, "crit_multiplier": 1.5,
	})
	var skill := SkillData.make_attack("t", "試擊", "測試", 1.0)
	var r: Dictionary = CombatMath.resolve_attack(rng, atk, def, skill)
	var dmg_ok: bool = (
		int(r["damage_dealt"]) == 20
		and atk.heart_demon == Combatant.ATTACK_HEART_DEMON_GAIN
	)
	def.dodge_chance = 1.0
	def.hp = 100
	var r2: Dictionary = CombatMath.resolve_attack(rng, atk, def, skill)
	var dodge_ok: bool = bool(r2["dodged"])
	return _expect(dmg_ok and dodge_ok, "dodge_damage_crit")


func _test_enemy_no_heart_demon() -> int:
	var e := Combatant.new("e", "敵", Combatant.CombatSide.ENEMY, 2, 0, {"max_hp": 50, "attack_power": 10})
	e.add_heart_demon(5)
	return _expect((not e.uses_heart_demon()) and e.heart_demon == 0, "enemy_no_heart_demon")


func _test_breathe_reduces_demon() -> int:
	var a := Combatant.new("a", "我", Combatant.CombatSide.ALLY, 0, 0, {
		"max_hp": 50, "heart_demon": 10, "max_heart_demon": 20,
	})
	var relieved: int = a.breathe()
	var expect_hp_demon: int = 10 - Combatant.BREATHE_HEART_DEMON_RELIEF
	var ok_normal: bool = (
		relieved == Combatant.BREATHE_HEART_DEMON_RELIEF
		and a.heart_demon == expect_hp_demon
	)
	a.heart_demon = 20
	var r2: int = a.breathe()
	var ok_full: bool = r2 == Combatant.BREATHE_WHEN_FULL_RELIEF
	return _expect(ok_normal and ok_full, "breathe_reduces_demon")


func _test_death_return_penalties() -> int:
	var c := Combatant.new("a", "我", Combatant.CombatSide.ALLY, 0, 0, {
		"max_hp": 100, "attack_power": 20, "defense": 8,
		"dodge_chance": 0.2, "crit_chance": 0.2, "speed": 14,
		"heart_demon": 0, "max_heart_demon": 100,
	})
	c.hp = 0
	c.apply_death_return_penalties()
	var ok_hp: bool = c.hp == int(floor(100.0 * Combatant.DEATH_RETURN_HP_RATIO))
	var ok_atk: bool = c.attack_power == int(round(20.0 * Combatant.DEATH_RETURN_ATK_MULT))
	var ok_def: bool = c.defense == maxi(0, 8 + Combatant.DEATH_RETURN_DEF_DELTA)
	var ok_spd: bool = c.speed == maxi(1, 14 + Combatant.DEATH_RETURN_SPEED_DELTA)
	var ok_demon: bool = c.heart_demon == Combatant.DEATH_RETURN_HEART_DEMON
	return _expect(
		ok_hp and ok_atk and ok_def and ok_spd and ok_demon,
		"death_return_penalties"
	)


func _test_move_adjacent_and_column_demon() -> int:
	var state := BattleState.new(3)
	var a := Combatant.new("a", "我", Combatant.CombatSide.ALLY, 0, 0, {
		"max_hp": 50, "heart_demon": 0, "max_heart_demon": 20,
	})
	state.add_combatant(a)
	# 同行前壓：改欄，心魔+2
	var r1: Dictionary = state.perform_move(a, 1, 0)
	var ok_front: bool = bool(r1["ok"]) and a.grid_x == 1 and a.grid_y == 0 \
		and int(r1["heart_demon_gained"]) == Combatant.MOVE_COLUMN_HEART_DEMON \
		and a.heart_demon == Combatant.MOVE_COLUMN_HEART_DEMON
	# 同欄換行：無心魔增量
	var demon_before: int = a.heart_demon
	var r2: Dictionary = state.perform_move(a, 1, 1)
	var ok_row: bool = bool(r2["ok"]) and a.grid_y == 1 and a.heart_demon == demon_before \
		and int(r2["heart_demon_gained"]) == 0
	# 不可越半場／不可跳兩格
	var r3: Dictionary = state.perform_move(a, 2, 1)
	var r4: Dictionary = state.perform_move(a, 1, 3)
	var ok_deny: bool = (not bool(r3["ok"])) and (not bool(r4["ok"])) and a.grid_x == 1 and a.grid_y == 1
	return _expect(ok_front and ok_row and ok_deny, "move_adjacent_column_demon")


func _test_heal_skill() -> int:
	var healer := Combatant.new("h", "藥", Combatant.CombatSide.ALLY, 0, 0, {"max_hp": 80, "hp": 40})
	var skill := SkillData.make_heal("heal", "續命散", "測", 25)
	var r: Dictionary = CombatMath.resolve_heal(healer, healer, skill)
	return _expect(int(r["healed"]) == 25 and healer.hp == 65, "heal_skill")


func _test_range_melee_vs_backline() -> int:
	var state := BattleState.new(1)
	var body := Combatant.new("b", "体", Combatant.CombatSide.ALLY, 1, 1, {
		"max_hp": 50, "attack_power": 20,
		"skills": [SkillData.make_attack("m", "近", "近戰", 1.0, 1, 1)],
	})
	var front := Combatant.new("f", "前", Combatant.CombatSide.ENEMY, 2, 1, {"max_hp": 40})
	var back := Combatant.new("k", "後", Combatant.CombatSide.ENEMY, 3, 1, {"max_hp": 40})
	state.add_combatant(body)
	state.add_combatant(front)
	state.add_combatant(back)
	var skill: SkillData = body.first_attack_skill()
	var ok_front: bool = Targeting.can_target(skill, body, front)
	var ok_back: bool = not Targeting.can_target(skill, body, back)
	return _expect(ok_front and ok_back, "range_melee_vs_backline")


func _test_collapse_can_hit_ally() -> int:
	var state := BattleState.new(3)
	var a := Combatant.new("a", "狂", Combatant.CombatSide.ALLY, 0, 0, {
		"max_hp": 80, "attack_power": 30, "defense": 0,
		"dodge_chance": 0.0, "crit_chance": 0.0,
		"heart_demon": 100, "max_heart_demon": 100, "speed": 20,
		"skills": [SkillData.make_attack("hit", "打", "打", 1.0, 1, 3)],
	})
	var b := Combatant.new("b", "友", Combatant.CombatSide.ALLY, 1, 0, {
		"max_hp": 80, "attack_power": 10, "defense": 0, "speed": 5,
		"max_heart_demon": 100,
	})
	var e := Combatant.new("e", "敵", Combatant.CombatSide.ENEMY, 2, 0, {
		"max_hp": 200, "attack_power": 1, "defense": 0, "speed": 1,
	})
	state.add_combatant(a)
	state.add_combatant(b)
	state.add_combatant(e)
	state.begin_battle()
	while state.current_actor() != null and state.current_actor().id != "a" and not state.is_ended():
		state.finish_actor_turn()
	var before_b: int = b.hp
	var before_e: int = e.hp
	var r: Dictionary = state.try_collapse_act(a)
	var hit_someone: bool = (b.hp < before_b) or (e.hp < before_e)
	return _expect(not r.is_empty() and hit_someone and a.possessed, "collapse_can_hit_ally")


func _test_possession_clarity_and_threshold() -> int:
	var c := Combatant.new("a", "我", Combatant.CombatSide.ALLY, 0, 0, {
		"max_hp": 50, "heart_demon": 100, "max_heart_demon": 100,
	})
	c.try_enter_possession()
	var ok_enter: bool = c.possessed
	c.apply_clarity_dao_heart()
	var ok_clarity: bool = (not c.possessed) and c.heart_demon == Combatant.POSSESSION_CLARITY_SET_TO
	c.heart_demon = 100
	c.try_enter_possession()
	c.reduce_heart_demon(80)
	var ok_thresh: bool = (not c.possessed) and c.heart_demon == 20
	return _expect(ok_enter and ok_clarity and ok_thresh, "possession_clarity_threshold")


func _test_possession_roll_chances_sum() -> int:
	var s: float = Combatant.POSSESSION_ROLL_NONE + Combatant.POSSESSION_ROLL_CLARITY
	return _expect(is_equal_approx(s, 0.40), "possession_roll_chance_sum")


func _test_battle_end_when_side_wiped() -> int:
	var state := BattleState.new(2)
	var ally := Combatant.new("a", "A", Combatant.CombatSide.ALLY, 0, 0, {
		"max_hp": 10, "attack_power": 50, "defense": 0, "dodge_chance": 0.0, "crit_chance": 0.0, "speed": 10,
	})
	var enemy := Combatant.new("e", "E", Combatant.CombatSide.ENEMY, 3, 0, {
		"max_hp": 5, "attack_power": 1, "defense": 0, "dodge_chance": 0.0, "speed": 5,
	})
	state.add_combatant(ally)
	state.add_combatant(enemy)
	state.begin_battle()
	state.perform_skill(ally, enemy, ally.first_skill())
	return _expect(state.is_ended() and state.winner == "ally", "battle_end_wipe")


func _test_campaign_has_three_stages() -> int:
	var c: Array[EncounterData] = EncounterData.campaign()
	var ok: bool = c.size() == 3 and c[2].is_boss
	return _expect(ok, "campaign_three_stages")


func _test_speed_initiative_order() -> int:
	var state := BattleState.make_demo_battle(42)
	# 關1：青煙16 → 饑餓影奴13 → 苦葵12 → 棄徒殘影11 → 墨淵10
	var first: Combatant = state.current_actor()
	return _expect(first != null and first.id == "ally_sword", "speed_initiative_order")


func _test_sacrifice_self_blood_and_once() -> int:
	var state := BattleState.new(11)
	var body := Combatant.new("ally_body", "墨淵", Combatant.CombatSide.ALLY, 0, 1, {
		"dao_path": Combatant.DAO_BODY, "max_hp": 120, "attack_power": 20, "defense": 8,
		"heart_demon": 0, "max_heart_demon": 20, "speed": 10,
	})
	var sword := Combatant.new("ally_sword", "青煙", Combatant.CombatSide.ALLY, 1, 0, {
		"dao_path": Combatant.DAO_SWORD, "max_hp": 85, "attack_power": 18, "defense": 3,
		"heart_demon": 4, "max_heart_demon": 20, "speed": 16,
	})
	var enemy := Combatant.new("e", "敵", Combatant.CombatSide.ENEMY, 2, 0, {
		"max_hp": 200, "defense": 5, "speed": 1,
	})
	state.add_combatant(body)
	state.add_combatant(sword)
	state.add_combatant(enemy)
	state.begin_battle()
	var before_hp: int = enemy.hp
	var r: Dictionary = state.perform_sacrifice_success(
		body, body, Combatant.RITE_BLOOD, enemy, true
	)
	var expected_raw: int = int(floor(120.0 * 0.55)) + 20
	var expected_dmg: int = maxi(1, expected_raw - 5)
	var ok_dmg: bool = bool(r["ok"]) and enemy.hp == before_hp - expected_dmg
	var ok_dead: bool = not body.is_alive() and state.sacrifice_done
	var spike_delta: int = int(r.get("spike", 999))
	var ok_spike: bool = (
		spike_delta >= Combatant.SACRIFICE_SELF_WITNESS_DEMON_MIN
		and spike_delta <= Combatant.SACRIFICE_SELF_WITNESS_DEMON_MAX
		and sword.heart_demon == clampi(4 + spike_delta, 0, sword.max_heart_demon)
	)
	var r2: Dictionary = state.perform_sacrifice_success(
		sword, sword, Combatant.RITE_DAO, null, true
	)
	var ok_once: bool = not bool(r2["ok"])
	return _expect(ok_dmg and ok_dead and ok_spike and ok_once, "sacrifice_self_blood_once")


func _test_force_sacrifice_tiers() -> int:
	var ok: bool = (
		BattleState.force_sacrifice_tier(1.0) == "必定成功"
		and BattleState.force_sacrifice_tier(0.80) == "極高"
		and BattleState.force_sacrifice_tier(0.65) == "高"
		and BattleState.force_sacrifice_tier(0.50) == "中"
		and BattleState.force_sacrifice_tier(0.35) == "低"
		and BattleState.force_sacrifice_tier(0.20) == "極低"
	)
	var state := BattleState.new(3)
	var actor := Combatant.new("a", "A", Combatant.CombatSide.ALLY, 1, 0, {
		"max_hp": 50, "heart_demon": 10, "max_heart_demon": 20,
	})
	var victim := Combatant.new("v", "V", Combatant.CombatSide.ALLY, 0, 1, {
		"max_hp": 50, "heart_demon": 0, "max_heart_demon": 20,
	})
	state.add_combatant(actor)
	state.add_combatant(victim)
	var self_p: Dictionary = state.sacrifice_success_preview(actor, actor)
	var force_p: Dictionary = state.sacrifice_success_preview(actor, victim)
	ok = ok and str(self_p.get("tier", "")) == "必定成功" and str(force_p.get("tier", "")) != ""
	return _expect(ok, "force_sacrifice_tiers")


func _test_force_sacrifice_chance_bounds() -> int:
	var state := BattleState.new(2)
	var actor := Combatant.new("a", "A", Combatant.CombatSide.ALLY, 0, 0, {
		"max_hp": 50, "heart_demon": 0, "max_heart_demon": 20,
	})
	var victim := Combatant.new("v", "V", Combatant.CombatSide.ALLY, 1, 0, {
		"dao_path": Combatant.DAO_ALCHEMY, "max_hp": 50, "heart_demon": 0, "max_heart_demon": 20,
	})
	state.add_combatant(actor)
	state.add_combatant(victim)
	var low: float = state.force_sacrifice_chance(actor, victim)
	# 0.40 + 0 - 0.10 = 0.30
	var ok_low: bool = is_equal_approx(low, 0.30)
	actor.heart_demon = 20
	victim.heart_demon = 10
	var high: float = state.force_sacrifice_chance(actor, victim)
	# 0.40 + 0.30 + 0.10 - 0.10 = 0.70
	var ok_high: bool = is_equal_approx(high, 0.70)
	actor.heart_demon = 20
	victim.dao_path = Combatant.DAO_SWORD
	victim.heart_demon = 20
	var capped: float = state.force_sacrifice_chance(actor, victim)
	# 0.40+0.30+0.20 = 0.90 → clamp 0.85
	var ok_cap: bool = is_equal_approx(capped, Combatant.SACRIFICE_FORCE_CHANCE_MAX)
	return _expect(ok_low and ok_high and ok_cap, "force_sacrifice_chance_bounds")


func _test_alchemy_dao_regen_and_pill() -> int:
	var state := BattleState.new(5)
	var alch := Combatant.new("ally_alchemy", "苦葵", Combatant.CombatSide.ALLY, 1, 2, {
		"dao_path": Combatant.DAO_ALCHEMY, "max_hp": 90, "attack_power": 14, "defense": 4,
		"heart_demon": 2, "max_heart_demon": 20, "speed": 12,
	})
	var body := Combatant.new("ally_body", "墨淵", Combatant.CombatSide.ALLY, 0, 1, {
		"dao_path": Combatant.DAO_BODY, "max_hp": 120, "hp": 80, "attack_power": 20,
		"heart_demon": 0, "max_heart_demon": 20, "speed": 10,
	})
	var enemy := Combatant.new("e", "敵", Combatant.CombatSide.ENEMY, 2, 0, {
		"max_hp": 80, "defense": 2, "speed": 1,
	})
	state.add_combatant(alch)
	state.add_combatant(body)
	state.add_combatant(enemy)
	state.begin_battle()
	var r: Dictionary = state.perform_sacrifice_success(
		alch, alch, Combatant.RITE_DAO, null, true
	)
	var ok_mods: bool = bool(r["ok"]) and state.end_turn_hp_regen == Combatant.ALCHEMY_END_TURN_REGEN \
		and state.blood_pill_charges == 1
	# 模擬墨淵回合結束觸發回流
	state.turn_order.current = body
	var hp_before: int = body.hp
	state.finish_actor_turn()
	# finish 可能進入敵回合等；至少回流應已執行
	var ok_regen: bool = body.hp == hp_before + Combatant.ALCHEMY_END_TURN_REGEN
	var pill: Dictionary = state.use_blood_pill(body, body)
	var ok_pill: bool = bool(pill["ok"]) and state.blood_pill_charges == 0 \
		and int(pill["healed"]) > 0
	return _expect(ok_mods and ok_regen and ok_pill, "alchemy_dao_regen_pill")


func _test_sacrifice_exclude_next_stage() -> int:
	var encs: Array[EncounterData] = EncounterData.campaign()
	var exclude: Array = ["ally_alchemy"]
	var state := BattleState.make_battle_from_encounter(encs[1], 7, exclude)
	var has_alch: bool = false
	var ally_count: int = 0
	for c in state.combatants:
		if c.is_ally():
			ally_count += 1
			if c.id == "ally_alchemy":
				has_alch = true
	return _expect((not has_alch) and ally_count == 2, "sacrifice_exclude_next_stage")


func _test_enemy_crit_adds_heart_demon() -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var enemy := Combatant.new("e", "敵", Combatant.CombatSide.ENEMY, 2, 0, {
		"max_hp": 50, "attack_power": 30, "defense": 0,
		"crit_chance": 1.0, "crit_multiplier": 1.5, "dodge_chance": 0.0,
	})
	var ally := Combatant.new("a", "我", Combatant.CombatSide.ALLY, 1, 0, {
		"max_hp": 100, "defense": 0, "heart_demon": 2, "max_heart_demon": 20,
		"dodge_chance": 0.0,
	})
	var skill := SkillData.make_attack("hit", "打", "打", 1.0)
	var r: Dictionary = CombatMath.resolve_attack(rng, enemy, ally, skill)
	var ok: bool = bool(r["crit"]) and ally.heart_demon == 2 + Combatant.ENEMY_CRIT_HEART_DEMON \
		and int(r.get("crit_heart_demon", 0)) == Combatant.ENEMY_CRIT_HEART_DEMON
	return _expect(ok, "enemy_crit_adds_heart_demon")


func _test_frontier_push_after_empty_round() -> int:
	var state := BattleState.new(4)
	var ally := Combatant.new("a", "A", Combatant.CombatSide.ALLY, 1, 0, {
		"max_hp": 80, "heart_demon": 9, "max_heart_demon": 20, "speed": 20, "attack_power": 10,
	})
	# 敵只在後欄，最左敵欄(2)整回合空
	var enemy := Combatant.new("e", "E", Combatant.CombatSide.ENEMY, 3, 0, {
		"max_hp": 40, "attack_power": 5, "defense": 0, "speed": 1, "dodge_chance": 0.0,
	})
	state.add_combatant(ally)
	state.add_combatant(enemy)
	state.begin_battle()
	state._front_col_had_enemy_this_round = false
	var before_demon: int = ally.heart_demon
	var r: Dictionary = state.try_push_frontier()
	var ok_push: bool = bool(r.get("pushed", false)) and state.ally_max_x == 2 and state.enemy_min_x == 3
	var ok_relief: bool = ally.heart_demon == before_demon - Combatant.FRONTIER_PUSH_HEART_RELIEF
	# 若前線曾有敵，不可再推
	state._front_col_had_enemy_this_round = true
	var r2: Dictionary = state.try_push_frontier()
	var ok_block: bool = not bool(r2.get("pushed", false))
	return _expect(ok_push and ok_relief and ok_block, "frontier_push_empty_round")


func _test_default_party_positions() -> int:
	var allies: Array[Combatant] = BattleState.make_party_allies()
	var by_id: Dictionary = {}
	for a in allies:
		by_id[a.id] = a
	var ok: bool = (
		by_id["ally_sword"].grid_x == 1 and by_id["ally_sword"].grid_y == 1
		and by_id["ally_body"].grid_x == 1 and by_id["ally_body"].grid_y == 2
		and by_id["ally_alchemy"].grid_x == 0 and by_id["ally_alchemy"].grid_y == 1
	)
	return _expect(ok, "default_party_positions")


func _test_enemy_can_target_allies() -> int:
	var state := BattleState.new(8)
	var ally := Combatant.new("a", "我", Combatant.CombatSide.ALLY, 1, 1, {
		"max_hp": 100, "defense": 0, "speed": 5,
	})
	var enemy := Combatant.new("e", "敵", Combatant.CombatSide.ENEMY, 2, 1, {
		"max_hp": 50, "attack_power": 20, "defense": 0, "speed": 15,
		"dodge_chance": 0.0, "crit_chance": 0.0,
		"skills": [SkillData.make_attack("slash", "撕", "撕", 1.0, 1, 2)],
	})
	state.add_combatant(ally)
	state.add_combatant(enemy)
	state.begin_battle()
	while state.current_actor() != null and state.current_actor().id != "e" and not state.is_ended():
		state.finish_actor_turn()
	var before: int = ally.hp
	var r: Dictionary = state.enemy_ai_act()
	var ok: bool = not r.is_empty() and ally.hp < before
	return _expect(ok, "enemy_can_target_allies")


func _test_enemy_ai_not_only_alchemy() -> int:
	var state := BattleState.new(42)
	var body := Combatant.new("b", "墨淵", Combatant.CombatSide.ALLY, 1, 0, {
		"dao_path": Combatant.DAO_BODY, "max_hp": 100, "defense": 2, "speed": 5,
	})
	var sword := Combatant.new("s", "青煙", Combatant.CombatSide.ALLY, 1, 1, {
		"dao_path": Combatant.DAO_SWORD, "max_hp": 100, "defense": 2, "speed": 5,
	})
	var alch := Combatant.new("p", "苦葵", Combatant.CombatSide.ALLY, 1, 2, {
		"dao_path": Combatant.DAO_ALCHEMY, "max_hp": 100, "defense": 2, "speed": 5,
	})
	var enemy := Combatant.new("e", "敵", Combatant.CombatSide.ENEMY, 2, 1, {
		"max_hp": 200, "attack_power": 10, "defense": 0, "speed": 20,
		"dodge_chance": 0.0, "crit_chance": 0.0,
		"skills": [SkillData.make_attack("hit", "打", "打", 1.0, 1, 2)],
	})
	state.add_combatant(body)
	state.add_combatant(sword)
	state.add_combatant(alch)
	state.add_combatant(enemy)
	var hits: Dictionary = {"b": 0, "s": 0, "p": 0}
	for i in range(60):
		body.hp = 100
		sword.hp = 100
		alch.hp = 100
		var choice: Dictionary = state._pick_enemy_action(enemy)
		if choice.is_empty():
			continue
		var tid: String = (choice["target"] as Combatant).id
		if hits.has(tid):
			hits[tid] = int(hits[tid]) + 1
	var spread: int = 0
	for k in hits.keys():
		if int(hits[k]) > 0:
			spread += 1
	# 加權隨機下，60 次應打到至少兩種目標，且藥修不應獨佔絕大多數
	var ok: bool = spread >= 2 and int(hits["p"]) < 50
	return _expect(ok, "enemy_ai_not_only_alchemy")


func _test_party_skill_kits() -> int:
	var allies: Array[Combatant] = BattleState.make_party_allies()
	var by_id: Dictionary = {}
	for a in allies:
		by_id[a.id] = a
	var sw: Combatant = by_id["ally_sword"]
	var bd: Combatant = by_id["ally_body"]
	var al: Combatant = by_id["ally_alchemy"]
	var ok: bool = (
		sw.skills.size() == 3
		and String(sw.skills[1].skill_id) == "ask_blade"
		and sw.skills[1].self_heart_demon == 6
		and sw.skills[2].is_self_cast()
		and sw.skills[2].apply_focus_turns == 3
		and bd.skills.size() == 3
		and bd.skills[0].apply_vulnerable_turns == 2
		and bd.skills[1].apply_taunt_turns == 2
		and bd.skills[1].apply_fortify_turns == 2
		and bd.skills[2].apply_break_turns == 2
		and bd.skills[2].apply_countershock_stacks == 1
		and al.skills.size() == 3
		and al.skills[0].heal_heart_demon == 3
		and al.skills[1].target_type == SkillData.TargetType.ALLY_COLUMN
		and al.skills[2].apply_poison_stacks == 2
	)
	return _expect(ok, "party_skill_kits")


func _test_status_vuln_focus_poison_taunt() -> int:
	var state := BattleState.new(11)
	var sword := Combatant.new("s", "劍", Combatant.CombatSide.ALLY, 1, 1, {
		"max_hp": 80, "attack_power": 20, "defense": 0, "speed": 20,
		"dodge_chance": 0.0, "crit_chance": 0.0, "heart_demon": 0,
		"skills": BattleState._sword_skills(),
	})
	var body := Combatant.new("b", "體", Combatant.CombatSide.ALLY, 1, 2, {
		"max_hp": 100, "attack_power": 18, "defense": 4, "speed": 10,
		"dodge_chance": 0.0, "crit_chance": 0.0, "heart_demon": 0,
		"skills": BattleState._body_skills(),
	})
	var enemy := Combatant.new("e", "敵", Combatant.CombatSide.ENEMY, 2, 1, {
		"max_hp": 120, "attack_power": 10, "defense": 2, "speed": 5,
		"dodge_chance": 0.0, "crit_chance": 0.0,
	})
	state.add_combatant(sword)
	state.add_combatant(body)
	state.add_combatant(enemy)
	state.begin_battle()
	# 劍：凝鋒
	var focus_sk: SkillData = sword.get_skill("sword_focus")
	state.perform_skill(sword, sword, focus_sk)
	var ok_focus: bool = sword.has_status(Combatant.STATUS_FOCUS)
	# 體：鎮脈拳上易傷
	var punch: SkillData = body.get_skill("pulse_fist")
	state.perform_skill(body, enemy, punch)
	var ok_vuln: bool = enemy.has_status(Combatant.STATUS_VULNERABLE)
	# 體：嘲諷固防
	var guard: SkillData = body.get_skill("bone_guard")
	state.perform_skill(body, body, guard)
	var ok_taunt: bool = body.has_status(Combatant.STATUS_TAUNT) and body.has_status(Combatant.STATUS_FORTIFY)
	# 藥毒：用臨時技能
	var poison_sk := SkillData.make_attack("toxin_needle", "試毒針", "毒", 0.85, 1, 3)
	poison_sk.apply_poison_stacks = 2
	state.perform_skill(sword, enemy, poison_sk)
	var ok_poison: bool = enemy.has_status(Combatant.STATUS_POISON) \
		and enemy.get_status_stacks(Combatant.STATUS_POISON) >= 2
	return _expect(ok_focus and ok_vuln and ok_taunt and ok_poison, "status_vuln_focus_poison_taunt")


func _test_damage_range_estimate() -> int:
	var caster := Combatant.new("c", "C", Combatant.CombatSide.ALLY, 1, 1, {
		"max_hp": 80, "attack_power": 18, "defense": 0, "heart_demon": 0,
		"crit_multiplier": 2.0,
	})
	var skill := SkillData.make_attack("a", "A", "A", 1.0, 1, 2)
	var rng: Vector2i = CombatMath.estimate_damage_range(caster, skill)
	var desc: String = skill.get_full_description(caster)
	var ok: bool = rng.x >= 1 and rng.y >= rng.x and ("傷害約" in desc) and not ("倍率" in desc)
	return _expect(ok, "damage_range_estimate")


func _test_full_auto_skirmish() -> int:
	var state := BattleState.make_demo_battle(99)
	var safety: int = 0
	while not state.is_ended() and safety < 160:
		safety += 1
		var actor: Combatant = state.current_actor()
		if actor == null:
			break
		if actor.is_ally():
			if actor.is_heart_demon_full():
				state.try_collapse_act(actor)
			else:
				var skill: SkillData = actor.first_attack_skill()
				var targets: Array[Combatant] = Targeting.valid_targets(state, actor, skill)
				if targets.is_empty():
					state.perform_breathe(actor)
				else:
					state.perform_skill(actor, targets[0], skill)
		else:
			state.enemy_ai_act()
		if state.is_ended():
			break
		state.finish_actor_turn()

	var ok: bool = state.is_ended() and state.winner in ["ally", "enemy", "draw"]
	print("skirmish_winner=%s rounds~=%d" % [state.winner, state.round_index])
	return _expect(ok, "full_auto_skirmish")


func _new_telemetry_instance() -> Node:
	## --script 的 _init 時 Autoload 可能尚未掛上；直接實例化腳本驗證行為。
	var script: Script = load("res://scripts/playtest_telemetry.gd") as Script
	var telem: Node = script.new() as Node
	telem.call("_ready")
	return telem


func _test_telemetry_disabled_under_headless_by_default() -> int:
	## --headless 時 _ready 應關閉寫入，避免污染試玩檔。
	var telem: Node = _new_telemetry_instance()
	var ok: bool = bool(telem.get("enabled")) == false
	telem.free()
	return _expect(ok, "telemetry_disabled_headless")


func _test_telemetry_write_smoke_when_enabled() -> int:
	var telem: Node = _new_telemetry_instance()
	var smoke_name: String = "playtest_telemetry_smoke.jsonl"
	var smoke_path: String = "user://%s" % smoke_name
	telem.set("enabled", true)
	telem.set("file_path", smoke_path)
	telem.set("run_id", "")
	var dir := DirAccess.open("user://")
	if dir != null and dir.file_exists(smoke_name):
		dir.remove(smoke_name)

	telem.call("begin_run")
	telem.set("stage_id", "stage_1")
	telem.call("emit_event", "action_breathe", {
		"actor_id": "t", "relieved": 1, "heart_demon": 0,
	})
	telem.call("end_run", "clear", 3, false)

	var ok_file: bool = FileAccess.file_exists(smoke_path)
	var ok_content: bool = false
	if ok_file:
		var f := FileAccess.open(smoke_path, FileAccess.READ)
		var text: String = f.get_as_text()
		f.close()
		ok_content = (
			text.contains("run_start")
			and text.contains("action_breathe")
			and text.contains("run_end")
		)

	if dir != null and dir.file_exists(smoke_name):
		dir.remove(smoke_name)
	telem.free()
	return _expect(ok_file and ok_content, "telemetry_write_smoke")
