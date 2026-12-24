extends SceneTree
## 城鎮／GameSession 最小邏輯測試（PHASE 2）。


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	_ensure_session()
	var failed := 0
	failed += _expect("seed_roster", _test_seed_roster())
	failed += _expect("heal_costs_stones", _test_heal())
	failed += _expect("duoji_unlocks_innate", _test_duoji())
	failed += _expect("duoji_lengfeng_and_dup", _test_duoji_other_base())
	failed += _expect("memorial_and_named_legacy", _test_memorial_and_named_legacy())
	failed += _expect("gaiming_support_blocked", _test_gaiming_support_empty())
	failed += _expect("gaiming_attack_ok", _test_gaiming_attack())
	failed += _expect("gaiming_stub_base_blocked", _test_gaiming_stub_no_table())
	failed += _expect("dao_tables_tunren_houtu_kugong", _test_dao_tables_three())
	failed += _expect("innate_tunren_kugong", _test_innate_tunren_kugong())
	failed += _expect("gaiming_empty_pools_blocked", _test_gaiming_empty_pools())
	failed += _expect("gaiming_houtu_defense_ok", _test_gaiming_houtu_defense())
	failed += _expect("debug_altar_slice", _test_debug_altar_slice())
	failed += _expect("recruit_and_rumor", _test_recruit())
	failed += _expect("inbound_classify", _test_inbound())
	failed += _expect("inbound_cleared_possession_not_cave", _test_inbound_cleared_possession())
	failed += _expect("wipe_removes_party", _test_wipe_removes_party())
	failed += _expect("outbound_placements_items", _test_outbound_placements())
	failed += _expect("voluntary_no_rumor", _test_voluntary_no_rumor())
	failed += _expect("altar_catalog_and_diff", _test_altar_catalog_diff())
	failed += _expect("skill_summaries", _test_skill_summaries())
	failed += _expect("hub_panels_and_duoji_beats", _test_hub_panels_and_duoji_beats())
	failed += _expect("seed_stacks_by_quality", _test_seed_stacks_by_quality())
	failed += _expect("depart_select_deselect_remove", _test_depart_select_deselect_remove())
	if failed == 0:
		print("ALL_TESTS_PASSED")
		quit(0)
	else:
		print("FAILED_COUNT=%d" % failed)
		quit(1)


func _expect(name: String, ok: bool) -> int:
	if ok:
		print("PASS %s" % name)
		return 0
	print("FAIL %s" % name)
	return 1


func _ensure_session() -> void:
	if root.get_node_or_null("GameSession") != null:
		return
	var gs: Node = load("res://scripts/game_session.gd").new()
	gs.name = "GameSession"
	root.add_child(gs)


func _gs() -> Node:
	return root.get_node("GameSession")


func _test_seed_roster() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	if gs.roster.size() < 6 or gs.spirit_stones != 40:
		return false
	var sword: Dictionary = gs.find_roster("ally_sword")
	var frost: Dictionary = gs.find_roster("ally_sword_b")
	var wounded: Dictionary = gs.find_roster("ally_sword_wounded")
	return (
		str(sword.get("innate_dao_base", "")) == gs.DAO_BASE_RUIJIN
		and str(frost.get("innate_dao_base", "")) == gs.DAO_BASE_LENGFENG
		and int(sword.get("attack_power", 0)) >= 6 ## 銳金天生 +1 攻
		and bool(wounded.get("severely_wounded", false))
		and str(wounded.get("innate_dao_base", "")) == gs.DAO_BASE_RUIJIN
		and bool(wounded.get("is_anchor", false))
		and str(wounded.get("anchor_key", "")) == "duanjin"
		and gs.memorial.is_empty()
	)


func _test_heal() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	var e: Dictionary = gs.roster[0]
	e["severely_wounded"] = true
	e["hp"] = 0
	gs.roster[0] = e
	var before: int = gs.spirit_stones
	var r: Dictionary = gs.try_heal(str(e["id"]))
	if not bool(r.get("ok", false)):
		return false
	var after: Dictionary = gs.find_roster(str(e["id"]))
	return (
		gs.spirit_stones == before - gs.HEAL_COST_STONES
		and not bool(after.get("severely_wounded", true))
		and int(after.get("heart_demon", -1)) == int(e.get("heart_demon", -2))
		and int(after.get("hp", 0)) > 0
	)


func _test_duoji() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	var e: Dictionary = gs.find_roster("ally_sword")
	var vid := str(e["id"])
	var innate := str(e.get("innate_dao_base", ""))
	e["possessed_return"] = true
	gs.roster[gs.roster_index(vid)] = e
	var before_seeds: int = gs.dao_seeds.size()
	var r: Dictionary = gs.try_duoji(vid)
	if not bool(r.get("ok", false)):
		return false
	var mem: Dictionary = gs.find_memorial(vid)
	return (
		innate == gs.DAO_BASE_RUIJIN
		and str(r.get("dao_base", "")) == innate
		and bool(r.get("unlocked", false))
		and gs.is_dao_unlocked(innate)
		and gs.dao_seeds.size() == before_seeds + 1
		and gs.rumor >= 1
		and gs.find_roster(vid).is_empty()
		and str(mem.get("fate", "")) == "duoji"
		and str(mem.get("display_name", "")) == str(e.get("display_name", ""))
		and gs.duoji_count_total >= 1
		and not gs.heavy_blow_log.is_empty()
	)


func _test_duoji_other_base() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	## 霜棄天生冷鋒
	var frost: Dictionary = gs.find_roster("ally_sword_b")
	frost["severely_wounded"] = true
	gs.roster[gs.roster_index("ally_sword_b")] = frost
	var r1: Dictionary = gs.try_duoji("ally_sword_b")
	if not bool(r1.get("ok", false)):
		return false
	if not gs.is_dao_unlocked(gs.DAO_BASE_LENGFENG):
		return false
	if str(r1.get("quality", "")) != "劣": ## 僅重傷 → 劣
		return false
	## 再奪青煙銳金；然後重複奪第二個厚土驗證 duplicate 降檔
	var body: Dictionary = gs.find_roster("ally_body")
	body["severely_wounded"] = true
	gs.roster[gs.roster_index("ally_body")] = body
	var r2: Dictionary = gs.try_duoji("ally_body")
	if not bool(r2.get("ok", false)) or not gs.is_dao_unlocked(gs.DAO_BASE_HOUTU):
		return false
	var body2: Dictionary = gs.find_roster("ally_body_b")
	body2["severely_wounded"] = true
	gs.roster[gs.roster_index("ally_body_b")] = body2
	var r3: Dictionary = gs.try_duoji("ally_body_b")
	if not bool(r3.get("ok", false)):
		return false
	## 重傷本為劣，重複再降仍為劣；標記 duplicate
	return bool(r3.get("duplicate", false)) and str(r3.get("dao_base", "")) == gs.DAO_BASE_HOUTU


func _test_memorial_and_named_legacy() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	## 斷金錨點奪基 → 空位＋圖鑑來源
	var r: Dictionary = gs.try_duoji("ally_sword_wounded")
	if not bool(r.get("ok", false)):
		return false
	var mem: Dictionary = gs.find_memorial("ally_sword_wounded")
	if str(mem.get("fate", "")) != "duoji" or not bool(mem.get("is_anchor", false)):
		return false
	if gs.anchor_key_of(mem) != "duanjin":
		return false
	gs.spirit_stones = 100
	gs.dao_seeds = [{"quality": "常"}]
	var id := str(gs.find_roster("ally_sword").get("id", ""))
	var g: Dictionary = gs.try_gaiming(id, "smoke_pierce", "attack", gs.DAO_BASE_RUIJIN, 0)
	if not bool(g.get("ok", false)):
		return false
	var e: Dictionary = gs.find_roster(id)
	var alt: Dictionary = (e.get("skill_alterations", {}) as Dictionary).get("smoke_pierce", {}) as Dictionary
	return (
		str(g.get("source_name", "")) == "斷金"
		and str(alt.get("source_name", "")) == "斷金"
		and str(alt.get("source_id", "")) == "ally_sword_wounded"
	)


func _test_gaiming_support_empty() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	gs.unlocked_dao_bases = [gs.DAO_BASE_RUIJIN]
	var prev: Dictionary = gs.preview_gaiming("support")
	return bool(prev.get("empty_pool", false)) and not bool(prev.get("can_pay", true))


func _test_gaiming_attack() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	gs.unlocked_dao_bases = [gs.DAO_BASE_RUIJIN]
	gs.dao_base_unlock_log = [{
		"base": gs.DAO_BASE_RUIJIN,
		"from_name": "青煙",
		"from_id": "ally_sword",
		"duplicate": false,
	}]
	gs.spirit_stones = 100
	## 選索引 1（優），應留下劣
	gs.dao_seeds = [{"quality": "劣"}, {"quality": "優"}]
	var id := str(gs.roster[0]["id"])
	var r: Dictionary = gs.try_gaiming(id, "smoke_pierce", "attack", "", 1)
	if not bool(r.get("ok", false)):
		return false
	var e: Dictionary = gs.find_roster(id)
	var alts: Dictionary = e.get("skill_alterations", {}) as Dictionary
	var alt: Dictionary = alts.get("smoke_pierce", {}) as Dictionary
	return (
		alts.has("smoke_pierce")
		and gs.dao_seeds.size() == 1
		and str((gs.dao_seeds[0] as Dictionary).get("quality", "")) == "劣"
		and str(alt.get("dao_base", "")) == gs.DAO_BASE_RUIJIN
		and str(r.get("seed_quality", "")) == "優"
		and str(alt.get("source_name", "")) == "青煙"
	)


func _test_gaiming_stub_no_table() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	gs.unlocked_dao_bases = [gs.DAO_BASE_LENGFENG]
	gs.spirit_stones = 100
	gs.dao_seeds = [{"quality": "常"}]
	var id := str(gs.roster[0]["id"])
	var r: Dictionary = gs.try_gaiming(id, "smoke_pierce", "attack", gs.DAO_BASE_LENGFENG)
	return not bool(r.get("ok", true))


func _test_dao_tables_three() -> bool:
	var gs: Node = _gs()
	if not gs.has_gaiming_table(gs.DAO_BASE_TUNREN):
		return false
	if not gs.has_gaiming_table(gs.DAO_BASE_HOUTU):
		return false
	if not gs.has_gaiming_table(gs.DAO_BASE_KUGONG):
		return false
	if gs.has_gaiming_table(gs.DAO_BASE_LENGFENG):
		return false
	var tpos: Array = gs.gaiming_positives(gs.DAO_BASE_TUNREN, "attack")
	var hpos: Array = gs.gaiming_positives(gs.DAO_BASE_HOUTU, "defense")
	var kpos: Array = gs.gaiming_positives(gs.DAO_BASE_KUGONG, "heal")
	return (
		str(gs.gaiming_negative(gs.DAO_BASE_TUNREN)) == "噬心"
		and "飲血" in tpos
		and str(gs.gaiming_negative(gs.DAO_BASE_HOUTU)) == "泥濘"
		and "護層" in hpos
		and str(gs.gaiming_negative(gs.DAO_BASE_KUGONG)) == "汞逆"
		and "盈劑" in kpos
	)


func _test_innate_tunren_kugong() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	var tun: Dictionary = gs.find_roster("ally_sword_c")
	var kukui: Dictionary = gs.find_roster("ally_alchemy")
	return (
		str(tun.get("innate_dao_base", "")) == gs.DAO_BASE_TUNREN
		and int(tun.get("attack_power", 0)) == 5
		and is_equal_approx(float(tun.get("heal_taken_mult", 1.0)), gs.TUNREN_HEAL_TAKEN_MULT)
		and int(kukui.get("max_hp", 0)) == 21
		and int(kukui.get("heart_demon", -1)) == 8
	)


func _test_gaiming_empty_pools() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	gs.unlocked_dao_bases = [gs.DAO_BASE_TUNREN, gs.DAO_BASE_HOUTU, gs.DAO_BASE_KUGONG]
	gs.spirit_stones = 100
	gs.dao_seeds = [{"quality": "常"}, {"quality": "常"}, {"quality": "常"}]
	var r1: Dictionary = gs.try_gaiming("ally_sword", "sword_focus", "support", gs.DAO_BASE_TUNREN)
	var r2: Dictionary = gs.try_gaiming("ally_alchemy", "life_dregs", "heal", gs.DAO_BASE_HOUTU)
	var r3: Dictionary = gs.try_gaiming("ally_sword", "smoke_pierce", "attack", gs.DAO_BASE_KUGONG)
	return (
		not bool(r1.get("ok", true))
		and not bool(r2.get("ok", true))
		and not bool(r3.get("ok", true))
	)


func _test_gaiming_houtu_defense() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	gs.unlocked_dao_bases = [gs.DAO_BASE_HOUTU]
	gs.spirit_stones = 100
	gs.dao_seeds = [{"quality": "常"}]
	var r: Dictionary = gs.try_gaiming("ally_body", "bone_guard", "defense", gs.DAO_BASE_HOUTU, 0)
	if not bool(r.get("ok", false)):
		return false
	var e: Dictionary = gs.find_roster("ally_body")
	var alt: Dictionary = (e.get("skill_alterations", {}) as Dictionary).get("bone_guard", {}) as Dictionary
	var pos := str(alt.get("positive", ""))
	return str(alt.get("negative", "")) == "泥濘" and pos in ["磐減", "護層", "凝練"]


func _test_debug_altar_slice() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	var r: Dictionary = gs.debug_prepare_altar_slice()
	if not bool(r.get("ok", false)):
		return false
	if not (
		gs.is_dao_unlocked(gs.DAO_BASE_RUIJIN)
		and gs.is_dao_unlocked(gs.DAO_BASE_TUNREN)
		and gs.is_dao_unlocked(gs.DAO_BASE_HOUTU)
		and gs.is_dao_unlocked(gs.DAO_BASE_KUGONG)
	):
		return false
	if gs.spirit_stones < 99 or gs.dao_seeds.size() < 8:
		return false
	var tun: Dictionary = gs.find_roster("dbg_tunren")
	var hou: Dictionary = gs.find_roster("dbg_houtu")
	var ku: Dictionary = gs.find_roster("dbg_kugong")
	var g: Dictionary = gs.try_gaiming("ally_sword_c", "smoke_pierce", "attack", gs.DAO_BASE_TUNREN, 0)
	return (
		bool(tun.get("severely_wounded", false))
		and bool(hou.get("severely_wounded", false))
		and bool(ku.get("severely_wounded", false))
		and bool(g.get("ok", false))
	)


func _test_recruit() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	var n0: int = gs.roster.size()
	## 手動求訪：費用遞增，計入 seeks
	var cost0: int = gs.next_recruit_seek_cost()
	var stones0: int = gs.spirit_stones
	var rolled: Dictionary = gs.seek_recruit()
	if not bool(rolled.get("ok", false)):
		return false
	if gs.spirit_stones != stones0 - cost0 or gs.recruit_seeks_used != 1:
		return false
	if gs.recruit_offers.size() != gs.RECRUIT_OFFER_COUNT:
		return false
	## 儘量不同道基
	var bases: Dictionary = {}
	for e in gs.recruit_offers:
		bases[str(e.get("innate_dao_base", ""))] = true
	var pool_n: int = 0
	for _p in gs.DAO_POOLS.values():
		pool_n += (_p as Array).size()
	if bases.size() < mini(gs.RECRUIT_OFFER_COUNT, pool_n):
		return false
	var conf_cost: int = gs.recruit_confirm_cost()
	var stones1: int = gs.spirit_stones
	var left_before: int = gs.recruit_offers.size()
	var conf: Dictionary = gs.confirm_recruit(0)
	if not bool(conf.get("ok", false)):
		return false
	if gs.roster.size() != n0 + 1 or gs.spirit_stones != stones1 - conf_cost:
		return false
	## 連續招：招一人後其餘候選仍在
	if gs.recruit_offers.size() != left_before - 1:
		return false
	## 再求訪耗盡（補靈石；先清空候選以免干擾）
	gs.spirit_stones = 100
	gs.recruit_offers.clear()
	## seeks 已用 1；再兩次後耗盡
	if not bool(gs.seek_recruit().get("ok", false)):
		return false
	if not bool(gs.seek_recruit().get("ok", false)):
		return false
	var exhausted: Dictionary = gs.seek_recruit()
	if bool(exhausted.get("ok", true)) or not bool(exhausted.get("exhausted", false)):
		return false
	if not str(exhausted.get("msg", "")).contains("已無新人到訪"):
		return false
	## 回城自動求訪：重置次數並必出三人
	var auto_r: Dictionary = gs.auto_recruit_visit_after_return()
	if not bool(auto_r.get("ok", false)) or gs.recruit_seeks_used != 0:
		return false
	if gs.recruit_offers.size() != gs.RECRUIT_OFFER_COUNT:
		return false
	## 連續招兩人，第三人仍在
	gs.spirit_stones = 200
	if not bool(gs.confirm_recruit(0).get("ok", false)):
		return false
	if not bool(gs.confirm_recruit(0).get("ok", false)):
		return false
	if gs.recruit_offers.size() != 1:
		return false
	## 流言三級名
	if gs.rumor_tier_name() != "潮平":
		return false
	gs.rumor = 8
	var blocked: Dictionary = gs.seek_recruit()
	return not bool(blocked.get("ok", true)) and gs.rumor_tier_name() == "覆舟"


func _test_inbound() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	var ids: Array = ["ally_sword", "ally_body"]
	var pack: Dictionary = gs.pack_outbound(ids, {
		"ally_sword": {"col": 1, "row": 1},
		"ally_body": {"col": 1, "row": 2},
	})
	if not bool(pack.get("ok", false)):
		return false
	gs.write_inbound({
		"ally_sword": {
			"hp": 0, "max_hp": 21, "heart_demon": 40, "max_heart_demon": 100,
			"possessed": false, "ever_possessed_this_trip": true,
			"clarity_cleared_this_trip": false, "was_dead": true, "sacrificed": false,
			"attack_power": 5, "defense": 1, "speed": 16, "crit_chance": 0.28,
		},
		"ally_body": {
			"hp": 20, "max_hp": 30, "heart_demon": 10, "max_heart_demon": 100,
			"possessed": true, "ever_possessed_this_trip": true,
			"clarity_cleared_this_trip": false, "was_dead": false, "sacrificed": false,
			"attack_power": 5, "defense": 2, "speed": 10, "crit_chance": 0.1,
		},
		"__expedition__": {"spirit_stones": 12},
	}, "clear", 12)
	var r: Dictionary = gs.apply_inbound_and_clear_outbound()
	if not bool(r.get("ok", false)):
		return false
	var sword: Dictionary = gs.find_roster("ally_sword")
	var body: Dictionary = gs.find_roster("ally_body")
	## 劍：趟末仍倒→重傷；曾入魔但已非 possessed→不進鎮魔窟
	## 體：仍 possessed→鎮魔窟；站著→非重傷
	return (
		gs.spirit_stones == 40 + 12
		and bool(sword.get("severely_wounded", false))
		and not bool(sword.get("possessed_return", true))
		and bool(body.get("possessed_return", false))
		and not bool(body.get("severely_wounded", true))
	)


func _test_inbound_cleared_possession() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	gs.pack_outbound(["ally_sword"], {"ally_sword": {"col": 1, "row": 1}})
	gs.write_inbound({
		"ally_sword": {
			"hp": 15, "max_hp": 21, "heart_demon": 18, "max_heart_demon": 100,
			"possessed": false, "ever_possessed_this_trip": true,
			"clarity_cleared_this_trip": true, "was_dead": false, "sacrificed": false,
			"attack_power": 5, "defense": 1, "speed": 16, "crit_chance": 0.28,
		},
	}, "clear", 0)
	var r: Dictionary = gs.apply_inbound_and_clear_outbound()
	var e: Dictionary = gs.find_roster("ally_sword")
	return (
		bool(r.get("ok", false))
		and not bool(e.get("possessed_return", true))
		and not bool(e.get("severely_wounded", true))
		and str(r.get("msg", "")).contains("曾入魔")
	)


func _test_wipe_removes_party() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	var rumor0: int = gs.rumor
	var stones0: int = gs.spirit_stones
	gs.pack_outbound(
		["ally_sword", "ally_body"],
		{"ally_sword": {"col": 1, "row": 1}, "ally_body": {"col": 1, "row": 2}}
	)
	gs.write_inbound({
		"ally_sword": {
			"hp": 0, "max_hp": 21, "heart_demon": 40, "was_dead": true, "sacrificed": false,
			"possessed": false, "display_name": "青煙",
		},
		"ally_body": {
			"hp": 0, "max_hp": 30, "heart_demon": 10, "was_dead": true, "sacrificed": false,
			"possessed": false, "display_name": "墨淵",
		},
		"__expedition__": {"spirit_stones": 9},
	}, "fail", 9)
	var r: Dictionary = gs.apply_inbound_and_clear_outbound()
	return (
		bool(r.get("ok", false))
		and gs.find_roster("ally_sword").is_empty()
		and gs.find_roster("ally_body").is_empty()
		and gs.spirit_stones == stones0
		and gs.rumor == rumor0 + 1
		and not gs.find_roster("ally_alchemy").is_empty() ## 未出征者仍在
		and str(gs.find_memorial("ally_sword").get("fate", "")) == "wipe"
		and str(gs.find_memorial("ally_body").get("fate", "")) == "wipe"
	)


func _test_outbound_placements() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	var ok: Dictionary = gs.pack_outbound(
		["ally_sword", "ally_body"],
		{"ally_sword": {"col": 0, "row": 0}, "ally_body": {"col": 1, "row": 2}},
		[]
	)
	if not bool(ok.get("ok", false)):
		return false
	var members: Array = gs.outbound.get("members", []) as Array
	if members.size() != 2:
		return false
	var m0: Dictionary = members[0]
	var m1: Dictionary = members[1]
	var overlap: Dictionary = gs.pack_outbound(
		["ally_sword", "ally_body"],
		{"ally_sword": {"col": 1, "row": 1}, "ally_body": {"col": 1, "row": 1}},
		[]
	)
	return (
		int(m0.get("col", -1)) == 0
		and int(m1.get("col", -1)) == 1
		and gs.outbound.get("carried_items", null) is Array
		and (gs.outbound["carried_items"] as Array).is_empty()
		and not bool(overlap.get("ok", true))
	)


func _test_altar_catalog_diff() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	## 奪斷金 → 銳金入錄
	var r: Dictionary = gs.try_duoji("ally_sword_wounded")
	if not bool(r.get("ok", false)):
		return false
	if not gs.has_gaiming_ready():
		return false
	var cat: Dictionary = gs.describe_dao_base_entry(gs.DAO_BASE_RUIJIN)
	if str(cat.get("negative", "")) != "自損":
		return false
	var srcs: PackedStringArray = cat.get("sources", PackedStringArray()) as PackedStringArray
	if srcs.is_empty() or not str(srcs[0]).contains("斷金"):
		return false
	var prev: Dictionary = gs.preview_duoji_outcome("ally_sword")
	## 青煙未傷不可奪
	if bool(prev.get("ok", true)):
		return false
	var diff: Dictionary = gs.preview_skill_gaiming_diff("ally_sword", "smoke_pierce", "attack")
	if not bool(diff.get("ok", false)):
		return false
	if str(diff.get("skill_name", "")) != "殘影刺":
		return false
	var after: PackedStringArray = diff.get("after_lines", PackedStringArray()) as PackedStringArray
	var after_s := "\n".join(after)
	return after_s.contains("自損") and (
		after_s.contains("自傷") or after_s.contains("HP")
	) and not after_s.contains("smoke_pierce")


func _test_voluntary_no_rumor() -> bool:
	var gs: Node = _gs()
	gs.reset_new_game()
	var rumor0: int = gs.rumor
	gs.pack_outbound(["ally_alchemy"], {"ally_alchemy": {"col": 0, "row": 1}}, [])
	gs.write_inbound({
		"ally_alchemy": {
			"sacrificed": true,
			"voluntary": true,
			"display_name": "苦葵",
		},
	}, "clear", 0)
	var r: Dictionary = gs.apply_inbound_and_clear_outbound()
	return (
		bool(r.get("ok", false))
		and gs.rumor == rumor0
		and gs.find_roster("ally_alchemy").is_empty()
		and str(r.get("msg", "")).contains("無流言")
		and str(gs.find_memorial("ally_alchemy").get("fate", "")) == "voluntary"
	)


func _test_skill_summaries() -> bool:
	var sums: Array = BattleState.skill_summaries_for_dao(Combatant.DAO_SWORD)
	if sums.is_empty():
		return false
	var found_support := false
	for s in sums:
		if s is Dictionary and str(s.get("tag_key", "")) == "support":
			found_support = true
	return found_support


func _test_hub_panels_and_duoji_beats() -> bool:
	## smoke：祭壇首屏無材料列；入工作區後可奪基三拍
	var gs: Node = _gs()
	gs.reset_new_game()
	var hub: Node = load("res://scripts/town_hub.gd").new()
	root.add_child(hub)
	hub.open_panel(hub.PanelKind.ALTAR)
	var gate_ok: bool = str(hub._altar_phase) == "gate" and hub._list_scroll != null and not hub._list_scroll.visible
	## 跳過初次奪基殘頁，直接入工作區
	gs.seen_duoji_prologue = true
	if hub._lore_overlay != null:
		hub._lore_overlay.visible = false
	hub._enter_altar_work("duoji")
	var work_ok: bool = str(hub._altar_phase) == "work" and hub._list_scroll.visible
	## 開壇前不應自動跳殘頁
	var no_auto_lore: bool = hub._lore_overlay == null or not hub._lore_overlay.visible
	## 工作區不應再有奪基／改命雙鈕（標題列僅一子節點）
	var no_dual_tabs: bool = hub._altar_tabs != null and hub._altar_tabs.get_child_count() == 1
	var prev: Dictionary = gs.preview_duoji_outcome("ally_sword_wounded")
	if not bool(prev.get("ok", false)):
		hub.queue_free()
		return false
	hub._duoji_beat = 1
	hub._show_duoji_beat("ally_sword_wounded", prev)
	var beat1_ok := hub._confirm_ok_btn != null and str(hub._confirm_ok_btn.text) == "翻頁"
	hub._duoji_beat = 2
	hub._show_duoji_beat("ally_sword_wounded", prev)
	## 同頁累積：其人＋落墨兩段（標題+正文 ×2）
	var text_col: Node = null
	if hub._confirm_content != null and hub._confirm_content.get_child_count() > 0:
		var row: Node = hub._confirm_content.get_child(0)
		if row.get_child_count() > 0:
			text_col = row.get_child(0)
	var accum2_ok := text_col != null and text_col.get_child_count() >= 4
	hub._duoji_beat = 3
	hub._show_duoji_beat("ally_sword_wounded", prev)
	if hub._confirm_content != null and hub._confirm_content.get_child_count() > 0:
		var row3: Node = hub._confirm_content.get_child(0)
		if row3.get_child_count() > 0:
			text_col = row3.get_child(0)
	var accum3_ok := text_col != null and text_col.get_child_count() >= 6
	var ok_btn: Button = hub._confirm_ok_btn
	var ok_label_ok := ok_btn != null and str(ok_btn.text) == "奪其道基"
	var prose_ok := false
	if text_col != null:
		for c in text_col.get_children():
			if c is RichTextLabel and str((c as RichTextLabel).text).contains("魔窟救回"):
				prose_ok = true
				break
	if not (beat1_ok and accum2_ok and accum3_ok and prose_ok):
		hub.queue_free()
		return false
	hub._on_confirm_cancel()
	## 改命：點角直出技能、無選角確認窗
	gs.unlocked_dao_bases = [gs.DAO_BASE_RUIJIN]
	if gs.dao_seeds.is_empty():
		gs.dao_seeds.append({"quality": "常"})
	gs.seen_gaiming_prologue = true
	hub._enter_altar_work("gaiming")
	hub._select_entry("ally_sword")
	var gaiming_direct: bool = (
		str(hub._gaiming_char) == "ally_sword"
		and (hub._confirm_overlay == null or not hub._confirm_overlay.visible)
		and str(hub._altar_mode) == "gaiming"
	)
	## 道種改在技能確認畫面選；先開確認再開匣
	hub._open_gaiming_skill_confirm("smoke_pierce", "attack", "殘影刺")
	var confirm_ok: bool = hub._confirm_overlay != null and hub._confirm_overlay.visible
	hub._open_seed_picker()
	var seed_popup_ok: bool = hub._seed_overlay != null and hub._seed_overlay.visible
	## 殘頁匣只收真正殘頁；來源／改命完成不進匣
	hub._show_lore_popup("dao_銳金", "護道錄 · 銳金", "測試", Callable(), false)
	var frag_clean: bool = hub._lore_fragments.is_empty()
	hub.queue_free()
	return (
		gate_ok and work_ok and no_dual_tabs and ok_label_ok and no_auto_lore
		and prev.has("dao_base") and gaiming_direct and confirm_ok
		and seed_popup_ok and frag_clean
	)


func _test_seed_stacks_by_quality() -> bool:
	## 同品質堆疊；不同 from_base 不拆成新品類
	var gs: Node = _gs()
	gs.reset_new_game()
	gs.dao_seeds = [
		{"quality": "優", "from_base": "銳金"},
		{"quality": "常", "from_base": "冷鋒"},
		{"quality": "優", "from_base": "冷鋒"},
		{"quality": "劣", "from_base": "銳金"},
	]
	var stacks: Array = gs.seed_stacks()
	if stacks.size() != 3:
		return false
	var by_q: Dictionary = {}
	for s in stacks:
		by_q[str((s as Dictionary).get("quality", ""))] = s
	if not (by_q.has("優") and by_q.has("常") and by_q.has("劣")):
		return false
	if int((by_q["優"] as Dictionary).get("count", 0)) != 2:
		return false
	var idx := int(gs.first_seed_index_of_quality("優"))
	return idx == 0


func _test_depart_select_deselect_remove() -> bool:
	## 左鍵加入＋選取／再點反選；右鍵路徑＝_depart_remove
	var gs: Node = _gs()
	gs.reset_new_game()
	var hub: Node = load("res://scripts/town_hub.gd").new()
	root.add_child(hub)
	hub.open_panel(hub.PanelKind.DEPART)
	var layout_ok: bool = (
		hub._depart_board != null and hub._depart_board.visible
		and hub._detail_scroll != null and hub._detail_scroll.visible
		and hub._depart_confirm_btn != null
	)
	hub._on_depart_pick("ally_sword")
	var joined: bool = hub._depart_selected.has("ally_sword") and str(hub._depart_focus_id) == "ally_sword"
	hub._on_depart_pick("ally_sword")
	var deselected: bool = hub._depart_selected.has("ally_sword") and str(hub._depart_focus_id) == ""
	hub._on_depart_pick("ally_sword")
	hub._depart_remove("ally_sword")
	var removed: bool = not hub._depart_selected.has("ally_sword") and str(hub._depart_focus_id) == ""
	hub.queue_free()
	return layout_ok and joined and deselected and removed
