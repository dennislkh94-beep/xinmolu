extends SceneTree
## 無畫面戰鬥邏輯測試

const PASS := "PASS"
const FAIL := "FAIL"
const BattlefieldLayoutScript := preload("res://scripts/battlefield_layout.gd")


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
	failures += _test_sacrifice_bound_package_and_once()
	failures += _test_force_sacrifice_chance_bounds()
	failures += _test_force_sacrifice_tiers()
	failures += _test_alchemy_bound_regen_and_pill()
	failures += _test_sacrifice_exclude_next_stage()
	failures += _test_sacrifice_cannot_target_self()
	failures += _test_voluntary_offer_gate_and_refuse()
	failures += _test_enemy_crit_adds_heart_demon()
	failures += _test_frontier_push_when_front_empty()
	failures += _test_battlefield_layout_no_overlap_after_push()
	failures += _test_battlefield_layout_three_rows_fit_target_height()
	failures += _test_combat_feedback_constants()
	failures += _test_default_party_positions()
	failures += _test_enemy_can_target_allies()
	failures += _test_enemy_ai_not_only_alchemy()
	failures += _test_party_skill_kits()
	failures += _test_status_vuln_focus_poison_taunt()
	failures += _test_damage_range_estimate()
	failures += _test_full_auto_skirmish()
	failures += _test_telemetry_disabled_under_headless_by_default()
	failures += _test_telemetry_write_smoke_when_enabled()
	failures += _test_grid_is_two_by_three_halves()
	failures += _test_karma_tiers_and_combat_mods()
	failures += _test_tunren_heal_and_yinxue()
	failures += _test_tunren_shixin_and_xuezhai()
	failures += _test_tunren_xuechang()
	failures += _test_houtu_nining_huceng_panjian()
	failures += _test_houtu_bengquan_and_yanmu()
	failures += _test_kugong_yingji_xumo_chengdi()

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
		"skills": [SkillData.make_attack("m", "近", "近戰", 1.0, 1)],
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
		"skills": [SkillData.make_attack("hit", "打", "打", 1.0, 3)],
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


func _test_sacrifice_bound_package_and_once() -> int:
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
	# 按鈕獻祭他人：體祭雙段
	var r: Dictionary = state.perform_sacrifice_success(sword, body, enemy, false)
	var ok_dead: bool = bool(r["ok"]) and (not body.is_alive()) and state.sacrifice_done
	var ok_ward: bool = sword.has_status(Combatant.STATUS_WARD)
	var ok_linger: bool = (
		sword.max_hp >= 85 + Combatant.SAC_BODY_LINGER_MAX_HP
		and sword.defense >= 3 + Combatant.SAC_BODY_LINGER_DEF
	)
	var ok_spike: bool = int(r.get("spike", -1)) == Combatant.SACRIFICE_FORCE_OK_DEMON_SPIKE
	var r2: Dictionary = state.perform_sacrifice_success(sword, sword, null, false)
	var ok_once: bool = not bool(r2["ok"])
	return _expect(ok_dead and ok_ward and ok_linger and ok_spike and ok_once, "sacrifice_bound_package_once")


func _test_force_sacrifice_tiers() -> int:
	var ok: bool = (
		BattleState.force_sacrifice_tier(0.80) == "極高"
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
	ok = ok and bool(self_p.get("valid", true)) == false and bool(force_p.get("valid", false)) == true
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


func _test_alchemy_bound_regen_and_pill() -> int:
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
	# 他人獻祭藥修 → 藥祭殘響
	var r: Dictionary = state.perform_sacrifice_success(body, alch, null, false)
	var ok_mods: bool = bool(r["ok"]) and state.end_turn_hp_regen == Combatant.SAC_ALCH_LINGER_REGEN \
		and state.blood_pill_charges == 1 \
		and is_equal_approx(state.spirit_stone_mult, Combatant.SAC_ALCH_SPIRIT_STONE_MULT)
	var ok_heal: bool = body.hp >= 80 + Combatant.SAC_ALCH_BURST_HEAL - 1
	state.turn_order.current = body
	var hp_before: int = body.hp
	state.finish_actor_turn()
	var ok_regen: bool = body.hp == hp_before + Combatant.SAC_ALCH_LINGER_REGEN
	var pill: Dictionary = state.use_blood_pill(body, body)
	var ok_pill: bool = bool(pill["ok"]) and state.blood_pill_charges == 0 \
		and int(pill["healed"]) > 0
	return _expect(ok_mods and ok_heal and ok_regen and ok_pill, "alchemy_bound_regen_pill")


func _test_sacrifice_cannot_target_self() -> int:
	var state := BattleState.new(4)
	var a := Combatant.new("a", "A", Combatant.CombatSide.ALLY, 0, 0, {
		"dao_path": Combatant.DAO_SWORD, "max_hp": 50, "attack_power": 10,
		"heart_demon": 0, "max_heart_demon": 100,
	})
	var b := Combatant.new("b", "B", Combatant.CombatSide.ALLY, 1, 0, {
		"dao_path": Combatant.DAO_BODY, "max_hp": 50, "attack_power": 10,
		"heart_demon": 0, "max_heart_demon": 100,
	})
	state.add_combatant(a)
	state.add_combatant(b)
	var r: Dictionary = state.perform_sacrifice_success(a, a, null, false)
	return _expect(not bool(r["ok"]), "sacrifice_cannot_target_self")


func _test_voluntary_offer_gate_and_refuse() -> int:
	## 僅自身殘血、隊友健康 → 不可觸發
	var state_solo := BattleState.new(7)
	state_solo.encounter_is_boss = true
	var solo_a := Combatant.new("sa", "殘", Combatant.CombatSide.ALLY, 0, 0, {
		"dao_path": Combatant.DAO_SWORD, "max_hp": 100, "hp": 20, "attack_power": 10,
		"heart_demon": 5, "max_heart_demon": 100, "speed": 12,
	})
	var solo_b := Combatant.new("sb", "健", Combatant.CombatSide.ALLY, 1, 0, {
		"dao_path": Combatant.DAO_BODY, "max_hp": 100, "hp": 100, "attack_power": 10,
		"heart_demon": 5, "max_heart_demon": 100, "speed": 10,
	})
	state_solo.add_combatant(solo_a)
	state_solo.add_combatant(solo_b)
	state_solo.add_combatant(Combatant.new("se", "E", Combatant.CombatSide.ENEMY, 2, 0, {
		"max_hp": 50, "speed": 1,
	}))
	var ok_block_solo: bool = not state_solo.can_trigger_voluntary_offer(solo_a)

	var state := BattleState.new(8)
	state.encounter_is_boss = true
	var a := Combatant.new("a", "A", Combatant.CombatSide.ALLY, 0, 0, {
		"dao_path": Combatant.DAO_SWORD, "max_hp": 100, "hp": 30, "attack_power": 10,
		"heart_demon": 10, "max_heart_demon": 100, "speed": 12,
	})
	var b := Combatant.new("b", "B", Combatant.CombatSide.ALLY, 1, 0, {
		"dao_path": Combatant.DAO_BODY, "max_hp": 100, "hp": 40, "attack_power": 10,
		"heart_demon": 20, "max_heart_demon": 100, "speed": 10,
	})
	var e := Combatant.new("e", "E", Combatant.CombatSide.ENEMY, 2, 0, {
		"max_hp": 50, "speed": 1,
	})
	state.add_combatant(a)
	state.add_combatant(b)
	state.add_combatant(e)
	var ok_gate: bool = state.can_trigger_voluntary_offer(a)
	var atk_before: int = b.attack_power
	var demon_before: int = b.heart_demon
	var rr: Dictionary = state.perform_voluntary_refuse(a)
	var ok_refuse: bool = (
		bool(rr["ok"])
		and state.voluntary_offer_used
		and b.attack_power == atk_before + Combatant.VOLUNTARY_REFUSE_ATK
		and b.heart_demon == maxi(0, demon_before - Combatant.VOLUNTARY_REFUSE_TEAM_DEMON)
		and not state.can_trigger_voluntary_offer(b)
	)
	# 接受路徑：重置趟旗測英勇帳
	var state2 := BattleState.new(9)
	state2.encounter_is_boss = true
	var s := Combatant.new("s", "劍", Combatant.CombatSide.ALLY, 0, 0, {
		"dao_path": Combatant.DAO_SWORD, "max_hp": 100, "hp": 20, "attack_power": 20,
		"heart_demon": 5, "max_heart_demon": 100,
	})
	var t := Combatant.new("t", "體", Combatant.CombatSide.ALLY, 1, 0, {
		"dao_path": Combatant.DAO_BODY, "max_hp": 100, "hp": 40, "attack_power": 10,
		"heart_demon": 8, "max_heart_demon": 100,
	})
	var foe := Combatant.new("f", "敵", Combatant.CombatSide.ENEMY, 2, 0, {
		"max_hp": 80, "defense": 0, "speed": 1,
	})
	state2.add_combatant(s)
	state2.add_combatant(t)
	state2.add_combatant(foe)
	var demon_t_before: int = t.heart_demon
	var atk_t_before: int = t.attack_power
	var acc: Dictionary = state2.perform_sacrifice_success(s, s, foe, true)
	var spike: int = int(acc.get("spike", 999))
	var ok_accept: bool = (
		bool(acc["ok"])
		and state2.voluntary_offer_used
		and (not s.is_alive())
		and spike == -Combatant.VOLUNTARY_ACCEPT_TEAM_DEMON
		and t.heart_demon == maxi(0, demon_t_before - Combatant.VOLUNTARY_ACCEPT_TEAM_DEMON)
		and t.attack_power == atk_t_before + Combatant.VOL_SWORD_LINGER_ATK
		and foe.hp < 80
	)
	## 溢價：自願劍殘響攻+2，高於按鈕獻祭攻+1
	var ok_premium: bool = Combatant.VOL_SWORD_LINGER_ATK > Combatant.SAC_SWORD_LINGER_ATK
	return _expect(
		ok_block_solo and ok_gate and ok_refuse and ok_accept and ok_premium,
		"voluntary_offer_gate_refuse"
	)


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


func _test_frontier_push_when_front_empty() -> int:
	var state := BattleState.new(4)
	var ally := Combatant.new("a", "A", Combatant.CombatSide.ALLY, 1, 0, {
		"max_hp": 80, "heart_demon": 9, "max_heart_demon": 20, "speed": 20, "attack_power": 10,
	})
	## 敵在欄 3：當下首列(2)空 → 可推；推後敵恰在新首列 → 同回合再推應失敗（每回合最多一欄／首列有人）
	var enemy := Combatant.new("e", "E", Combatant.CombatSide.ENEMY, 3, 0, {
		"max_hp": 40, "attack_power": 5, "defense": 0, "speed": 1, "dodge_chance": 0.0,
	})
	state.add_combatant(ally)
	state.add_combatant(enemy)
	state.begin_battle()
	var before_demon: int = ally.heart_demon
	var r: Dictionary = state.try_push_frontier()
	var ok_push: bool = bool(r.get("pushed", false)) and state.ally_max_x == 2 and state.enemy_min_x == 3
	var ok_relief: bool = ally.heart_demon == before_demon - Combatant.FRONTIER_PUSH_HEART_RELIEF
	var r2: Dictionary = state.try_push_frontier()
	var ok_block: bool = not bool(r2.get("pushed", false)) and state.has_living_enemy_on_front_column()
	## 首列空且敵在更後：可再推一欄（模擬下一回合末）
	enemy.grid_x = 4
	var r3: Dictionary = state.try_push_frontier()
	var ok_second: bool = bool(r3.get("pushed", false)) and state.enemy_min_x == 4
	return _expect(ok_push and ok_relief and ok_block and ok_second, "frontier_push_when_front_empty")


func _test_battlefield_layout_no_overlap_after_push() -> int:
	## 前推後（3+1）分隔線應右移；同行格不得水平重疊（否則空格蓋住角色）
	var ok: bool = true
	for split in [BattleState.ENEMY_MIN_X, BattleState.ENEMY_MIN_X + 1]:
		var layout: Dictionary = BattlefieldLayoutScript.compute(800.0, 280.0, split)
		var mid_x: float = float(layout.get("mid_x", 0.0))
		var pad_l: float = BattlefieldLayoutScript.PAD_LEFT
		var pad_r: float = BattlefieldLayoutScript.PAD_RIGHT
		var expect_mid: float = pad_l + (800.0 - pad_l - pad_r) * float(split) / float(BattleState.GRID_W)
		ok = ok and is_equal_approx(mid_x, expect_mid)
		ok = ok and int(layout.get("ally_cols", -1)) == split
		ok = ok and int(layout.get("enemy_cols", -1)) == BattleState.GRID_W - split
		var cells: Dictionary = layout.get("cells", {}) as Dictionary
		for y in range(BattleState.GRID_H):
			var row: Array[Rect2] = []
			for x in range(BattleState.GRID_W):
				row.append(cells[Vector2i(x, y)] as Rect2)
			row.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
			for i in range(row.size() - 1):
				var a: Rect2 = row[i]
				var b: Rect2 = row[i + 1]
				ok = ok and a.end.x <= b.position.x + 0.05
				ok = ok and a.size.x > 8.0 and b.size.x > 8.0
	## 目標戰場高度下亦不得水平重疊
	for split2 in [BattleState.ENEMY_MIN_X, BattleState.GRID_W - 1]:
		var layout2: Dictionary = BattlefieldLayoutScript.compute(1256.0, 430.0, split2)
		var cells2: Dictionary = layout2.get("cells", {}) as Dictionary
		for y2 in range(BattleState.GRID_H):
			var row2: Array[Rect2] = []
			for x2 in range(BattleState.GRID_W):
				row2.append(cells2[Vector2i(x2, y2)] as Rect2)
			row2.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)
			for i2 in range(row2.size() - 1):
				ok = ok and row2[i2].end.x <= row2[i2 + 1].position.x + 0.05
	return _expect(ok, "battlefield_layout_no_overlap_after_push")


func _test_battlefield_layout_three_rows_fit_target_height() -> int:
	## 1280×720 須先露出頂欄／底欄；戰場約 1256×430，三排格仍完整落在戰場內
	var bw: float = 1256.0
	var bh: float = 430.0
	var ok: bool = true
	for split in [BattleState.ENEMY_MIN_X, BattleState.ENEMY_MIN_X + 1, BattleState.GRID_W - 1]:
		var layout: Dictionary = BattlefieldLayoutScript.compute(bw, bh, split)
		var cells: Dictionary = layout.get("cells", {}) as Dictionary
		var front_h: float = 0.0
		var back_h: float = 999.0
		for y in range(BattleState.GRID_H):
			for x in range(BattleState.GRID_W):
				var r: Rect2 = cells[Vector2i(x, y)] as Rect2
				ok = ok and r.position.x >= BattlefieldLayoutScript.PAD_LEFT - 0.05 and r.position.y >= -0.05
				ok = ok and r.end.x <= bw - BattlefieldLayoutScript.PAD_RIGHT + 0.05 and r.end.y <= bh + 0.05
				ok = ok and r.size.x > 8.0 and r.size.y > 8.0
				if y == BattleState.GRID_H - 1:
					front_h = maxf(front_h, r.size.y)
				if y == 0:
					back_h = minf(back_h, r.size.y)
		ok = ok and front_h >= 120.0 and front_h <= 192.0
		ok = ok and back_h >= 110.0
	return _expect(ok, "battlefield_layout_three_rows_fit_target_height")


func _test_combat_feedback_constants() -> int:
	## 確保 v0 手感腳本可載入；shutdown 會把 time_scale 拉回 1
	var script: GDScript = load("res://scripts/combat_feedback.gd") as GDScript
	var ok: bool = script != null
	var consts: Dictionary = script.get_script_constant_map() if script else {}
	ok = ok and is_equal_approx(float(consts.get("CRIT_HIT_STOP_SEC", -1.0)), 0.018)
	ok = ok and float(consts.get("LUNGE_DIST", 0.0)) >= 28.0 \
		and float(consts.get("LUNGE_DIST", 0.0)) <= 40.0
	ok = ok and float(consts.get("SHAKE_STRENGTH", 0.0)) > 0.5 \
		and float(consts.get("SHAKE_STRENGTH", 0.0)) < 0.9
	var fx: Node = script.new() as Node
	ok = ok and fx != null
	Engine.time_scale = 0.5
	if fx.has_method("shutdown"):
		fx.call("shutdown")
	ok = ok and is_equal_approx(Engine.time_scale, 1.0)
	fx.free()
	return _expect(ok, "combat_feedback_constants")


func _test_default_party_positions() -> int:
	var allies: Array[Combatant] = BattleState.make_party_allies()
	var by_id: Dictionary = {}
	for a in allies:
		by_id[a.id] = a
	var ok: bool = (
		by_id["ally_sword"].grid_x == 1 and by_id["ally_sword"].grid_y == 0
		and by_id["ally_body"].grid_x == 1 and by_id["ally_body"].grid_y == 2
		and by_id["ally_alchemy"].grid_x == 0 and by_id["ally_alchemy"].grid_y == 0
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
		"skills": [SkillData.make_attack("slash", "撕", "撕", 1.0, 2)],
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
		"skills": [SkillData.make_attack("hit", "打", "打", 1.0, 2)],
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
	var poison_sk := SkillData.make_attack("toxin_needle", "試毒針", "毒", 0.85, 4)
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
	var skill := SkillData.make_attack("a", "A", "A", 1.0, 2)
	var rng: Vector2i = CombatMath.estimate_damage_range(caster, skill)
	var desc: String = skill.get_full_description(caster)
	## 無目標：0 防無暴擊絕對「傷害約 N」，不寫公式／敵防未知
	var ui_rng: Vector2i = CombatMath.estimate_damage_ui_preview(caster, skill)
	var ok: bool = rng.x >= 1 and rng.y >= rng.x \
		and ui_rng.x >= 1 and ("傷害約" in desc) \
		and not ("敵防未知" in desc) and not ("攻擊−敵防" in desc) \
		and not ("倍率" in desc)
	var foe := Combatant.new("f", "敵", Combatant.CombatSide.ENEMY, 3, 1, {
		"max_hp": 40, "attack_power": 5, "defense": 4,
	})
	var vs: Vector2i = CombatMath.estimate_damage_ui_vs(caster, foe, skill)
	var desc_vs: String = skill.get_full_description(caster, foe)
	ok = ok and vs.x >= 1 and ("對「敵」" in desc_vs) and ("傷害約" in desc_vs)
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


func _test_grid_is_two_by_three_halves() -> int:
	## 方案 B：我 2×3＋敵 3×3（總寬 5、高 3）
	var ok_size: bool = BattleState.GRID_W == 5 and BattleState.GRID_H == 3 \
		and BattleState.ALLY_MAX_X == 1 and BattleState.ENEMY_MIN_X == 2
	var state := BattleState.make_demo_battle(11)
	var by_id: Dictionary = {}
	for c in state.combatants:
		by_id[c.id] = c
	var ok_party: bool = (
		by_id.has("ally_sword") and by_id.has("ally_body") and by_id.has("ally_alchemy")
		and by_id["ally_body"].grid_y == 2
		and by_id["ally_body"].grid_y < BattleState.GRID_H
		and by_id["ally_sword"].grid_x <= BattleState.ALLY_MAX_X
	)
	var ok_enemy_in: bool = true
	for c in state.combatants:
		if c.grid_y < 0 or c.grid_y >= BattleState.GRID_H:
			ok_enemy_in = false
			break
		if not c.is_ally() and c.grid_x < BattleState.ENEMY_MIN_X:
			ok_enemy_in = false
			break
	return _expect(ok_size and ok_party and ok_enemy_in, "grid_2x3_plus_3x3")


func _test_karma_tiers_and_combat_mods() -> int:
	var ok_bounds: bool = (
		BattleState.karma_tier_from_value(0) == 0
		and BattleState.karma_tier_from_value(24) == 0
		and BattleState.karma_tier_from_value(25) == 1
		and BattleState.karma_tier_from_value(50) == 2
		and BattleState.karma_tier_from_value(75) == 3
		and BattleState.karma_tier_name(2) == "沉淪"
	)
	var state := BattleState.new(9)
	var a := Combatant.new("a", "甲", Combatant.CombatSide.ALLY, 0, 0, {
		"max_hp": 50, "heart_demon": 80, "max_heart_demon": 100,
		"crit_chance": 0.0, "attack_power": 10, "defense": 0,
	})
	var b := Combatant.new("b", "乙", Combatant.CombatSide.ALLY, 1, 0, {
		"max_hp": 50, "heart_demon": 80, "max_heart_demon": 100,
	})
	var e := Combatant.new("e", "敵", Combatant.CombatSide.ENEMY, 2, 0, {
		"max_hp": 100, "attack_power": 10, "defense": 0,
		"dodge_chance": 0.0, "crit_chance": 0.0, "crit_multiplier": 2.0,
	})
	state.add_combatant(a)
	state.add_combatant(b)
	state.add_combatant(e)
	state.lock_karma_tier(false)
	var ok_lock: bool = state.karma_value == 80 and state.karma_tier == 3
	var mods: Dictionary = state.karma_mods()
	var ok_mods: bool = (
		is_equal_approx(float(mods["ally_crit_bonus"]), 0.12)
		and is_equal_approx(float(mods["enemy_crit_bonus"]), BattleState.KARMA_ENEMY_CRIT_BONUS)
		and is_equal_approx(float(mods["enemy_damage_mult"]), BattleState.KARMA_ENEMY_DAMAGE_MULT)
		and is_equal_approx(state.karma_breathe_relief_mult(), BattleState.KARMA_BREATHE_RELIEF_MULT)
	)
	var relieved: int = a.breathe(state.karma_breathe_relief_mult())
	var expect_relief: int = maxi(
		1, int(floor(float(Combatant.BREATHE_HEART_DEMON_RELIEF) * BattleState.KARMA_BREATHE_RELIEF_MULT))
	)
	var ok_breathe: bool = relieved == expect_relief
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	e.hp = 100
	var r: Dictionary = CombatMath.resolve_attack(rng, e, a, null, state.karma_mods())
	var base_wo_karma: int = maxi(1, e.attack_power - a.defense)
	var expect_dmg: int = maxi(1, int(round(float(base_wo_karma) * BattleState.KARMA_ENEMY_DAMAGE_MULT)))
	var ok_enemy_dmg: bool = int(r["damage_dealt"]) == expect_dmg
	return _expect(
		ok_bounds and ok_lock and ok_mods and ok_breathe and ok_enemy_dmg,
		"karma_tiers_combat_mods"
	)


func _alter_skill(sk: SkillData, neg: String, pos: String) -> void:
	if sk.is_heal():
		sk.heal_amount = maxi(
			1, int(round(float(sk.heal_amount) * (1.0 + GameSession.GAIMING_EFFICACY_BONUS)))
		)
	elif not sk.is_buff():
		sk.power_multiplier += GameSession.GAIMING_EFFICACY_BONUS
	BattleState._apply_gaiming_to_skill(sk, {"negative": neg, "positive": pos})


func _test_tunren_heal_and_yinxue() -> int:
	var tun := Combatant.new("t", "吞", Combatant.CombatSide.ALLY, 1, 1, {
		"max_hp": 20, "hp": 10, "attack_power": 10, "defense": 0,
		"dodge_chance": 0.0, "crit_chance": 0.0, "heart_demon": 0,
		"heal_taken_mult": GameSession.TUNREN_HEAL_TAKEN_MULT,
		"skills": BattleState._sword_skills(),
	})
	var got: int = tun.heal(10)
	var ok_mult: bool = got == 8
	var sk: SkillData = tun.get_skill("smoke_pierce")
	_alter_skill(sk, "噬心", "飲血")
	var enemy := Combatant.new("e", "敵", Combatant.CombatSide.ENEMY, 2, 1, {
		"max_hp": 40, "attack_power": 1, "defense": 0, "dodge_chance": 0.0, "crit_chance": 0.0,
	})
	var state := BattleState.new(3)
	state.add_combatant(tun)
	state.add_combatant(enemy)
	tun.hp = 10
	var hp0: int = tun.hp
	state.perform_skill(tun, enemy, sk)
	var ok_steal: bool = tun.hp > hp0
	return _expect(ok_mult and ok_steal, "tunren_heal_and_yinxue")


func _test_tunren_shixin_and_xuezhai() -> int:
	var tun := Combatant.new("t", "吞", Combatant.CombatSide.ALLY, 1, 1, {
		"max_hp": 30, "attack_power": 12, "defense": 0,
		"dodge_chance": 0.0, "crit_chance": 0.0, "heart_demon": 0,
		"skills": BattleState._sword_skills(),
	})
	var mate := Combatant.new("m", "伴", Combatant.CombatSide.ALLY, 0, 1, {
		"max_hp": 20, "heart_demon": 10, "max_heart_demon": 100,
	})
	var enemy := Combatant.new("e", "敵", Combatant.CombatSide.ENEMY, 2, 1, {
		"max_hp": 8, "attack_power": 1, "defense": 0, "dodge_chance": 0.0, "crit_chance": 0.0,
	})
	var sk: SkillData = tun.get_skill("smoke_pierce")
	_alter_skill(sk, "噬心", "血債")
	var state := BattleState.new(7)
	state.add_combatant(tun)
	state.add_combatant(mate)
	state.add_combatant(enemy)
	var d0: int = mate.heart_demon
	state.perform_skill(tun, enemy, sk)
	var ok_xin: bool = mate.heart_demon == d0 + GameSession.TUNREN_SHIXIN_DEMON
	var stacks: int = tun.get_status_stacks(Combatant.STATUS_XUEZHAI)
	var ok_debt: bool = stacks >= GameSession.TUNREN_XUEZHAI_HIT_STACKS
	return _expect(ok_xin and ok_debt, "tunren_shixin_and_xuezhai")


func _test_tunren_xuechang() -> int:
	var body := Combatant.new("b", "體", Combatant.CombatSide.ALLY, 1, 1, {
		"max_hp": 40, "hp": 40, "defense": 0, "heart_demon": 0,
		"skills": BattleState._body_skills(),
	})
	var sk: SkillData = body.get_skill("bone_guard")
	_alter_skill(sk, "噬心", "血償")
	var state := BattleState.new(2)
	state.add_combatant(body)
	state.perform_skill(body, body, sk)
	var ok_flag: bool = body.has_status(Combatant.STATUS_XUECHANG)
	var dealt_now: int = body.apply_damage(10, true)
	var ok_defer: bool = dealt_now == 6 and body.blood_debt == 4
	var hp_before: int = body.hp
	var paid: int = body.settle_blood_debt()
	var ok_settle: bool = paid == 4 and body.hp == hp_before - 4 and body.blood_debt == 0
	return _expect(ok_flag and ok_defer and ok_settle, "tunren_xuechang")


func _test_houtu_nining_huceng_panjian() -> int:
	var body := Combatant.new("b", "體", Combatant.CombatSide.ALLY, 1, 1, {
		"max_hp": 30, "defense": 1, "speed": 10, "heart_demon": 0,
		"skills": BattleState._body_skills(),
	})
	var guard: SkillData = body.get_skill("bone_guard")
	_alter_skill(guard, "泥濘", "護層")
	var state := BattleState.new(4)
	state.add_combatant(body)
	state.perform_skill(body, body, guard)
	var ok_mud: bool = body.has_status(Combatant.STATUS_MUD) and body.effective_speed() == 9
	var ok_shield: bool = body.shield_hp >= 3
	var body2 := Combatant.new("b2", "體2", Combatant.CombatSide.ALLY, 1, 2, {
		"max_hp": 30, "defense": 0, "heart_demon": 0,
		"skills": BattleState._body_skills(),
	})
	var g2: SkillData = body2.get_skill("bone_guard")
	_alter_skill(g2, "泥濘", "磐減")
	var st2 := BattleState.new(5)
	st2.add_combatant(body2)
	st2.perform_skill(body2, body2, g2)
	body2.apply_damage(3, true)
	var fort: Variant = body2.get_status(Combatant.STATUS_FORTIFY)
	var ok_pj: bool = (
		body2.has_status(Combatant.STATUS_PANJIAN)
		and fort != null
		and int((fort as Dictionary).get("value", 0)) >= 2
	)
	return _expect(ok_mud and ok_shield and ok_pj, "houtu_nining_huceng_panjian")


func _test_houtu_bengquan_and_yanmu() -> int:
	var sword := Combatant.new("s", "劍", Combatant.CombatSide.ALLY, 0, 1, {
		"max_hp": 30, "attack_power": 10, "defense": 0,
		"dodge_chance": 0.0, "crit_chance": 0.0, "heart_demon": 0,
		"skills": BattleState._sword_skills(),
	})
	var sk: SkillData = sword.get_skill("smoke_pierce")
	_alter_skill(sk, "泥濘", "崩拳")
	var enemy := Combatant.new("e", "敵", Combatant.CombatSide.ENEMY, 2, 1, {
		"max_hp": 40, "defense": 0, "dodge_chance": 0.0, "crit_chance": 0.0,
	})
	var state := BattleState.new(9)
	state.add_combatant(sword)
	state.add_combatant(enemy)
	var ok_range: bool = sk.range_max == 3
	state.perform_skill(sword, enemy, sk)
	var ok_step: bool = sword.grid_x == 1
	var body := Combatant.new("b", "體", Combatant.CombatSide.ALLY, 1, 0, {
		"max_hp": 30, "attack_power": 8, "heart_demon": 0,
		"dodge_chance": 0.0, "crit_chance": 0.0,
		"skills": BattleState._body_skills(),
	})
	var punch: SkillData = body.get_skill("pulse_fist")
	_alter_skill(punch, "泥濘", "掩目")
	var ok_yan: bool = is_equal_approx(punch.yanmu_dodge, GameSession.HOUTU_YANMU_DODGE)
	var rng := RandomNumberGenerator.new()
	var saw_dodge := false
	var saw_plain_hit := false
	for i in range(24):
		rng.seed = i + 1
		if CombatMath.roll_hit(rng, enemy, 0.0):
			saw_plain_hit = true
		rng.seed = i + 1
		if not CombatMath.roll_hit(rng, enemy, 0.95):
			saw_dodge = true
	return _expect(ok_range and ok_step and ok_yan and saw_dodge and saw_plain_hit, "houtu_bengquan_and_yanmu")


func _test_kugong_yingji_xumo_chengdi() -> int:
	var alch := Combatant.new("a", "藥", Combatant.CombatSide.ALLY, 0, 1, {
		"max_hp": 22, "heart_demon": 4, "max_heart_demon": 100,
		"skills": BattleState._alchemy_skills(),
	})
	var tgt := Combatant.new("t", "傷", Combatant.CombatSide.ALLY, 0, 2, {
		"max_hp": 20, "hp": 18, "heart_demon": 20, "max_heart_demon": 100,
	})
	var heal: SkillData = alch.get_skill("life_dregs")
	_alter_skill(heal, "汞逆", "盈劑")
	var state := BattleState.new(6)
	state.add_combatant(alch)
	state.add_combatant(tgt)
	state.perform_skill(alch, tgt, heal)
	var ok_over: bool = tgt.hp == 20 and tgt.shield_hp > 0
	var ok_nini: bool = alch.heart_demon >= 4 + GameSession.KUGONG_NINI_DEMON
	var heal2: SkillData = SkillData.make_heal("life_dregs", "續命散", "測", 7)
	heal2.heal_heart_demon = 3
	_alter_skill(heal2, "汞逆", "續汞")
	tgt.hp = 10
	tgt.pending_heal = 0
	state.perform_skill(alch, tgt, heal2)
	var pending: int = tgt.pending_heal
	var ok_pend: bool = pending >= 1
	state._settle_turn_start_debts(tgt)
	var ok_xumo: bool = tgt.pending_heal == 0 and tgt.hp > 10
	var heal3: SkillData = SkillData.make_heal("life_dregs", "續命散", "測", 7)
	heal3.heal_heart_demon = 3
	_alter_skill(heal3, "汞逆", "澄滴")
	tgt.heart_demon = 20
	var d1: int = tgt.heart_demon
	state.perform_skill(alch, tgt, heal3)
	var ok_cheng: bool = tgt.heart_demon <= d1 - 3 - GameSession.KUGONG_CHENGDI_DEMON
	return _expect(ok_over and ok_nini and ok_pend and ok_xumo and ok_cheng, "kugong_yingji_xumo_chengdi")
