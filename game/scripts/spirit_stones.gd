class_name SpiritStones
extends RefCounted
## 靈石結算（COMBAT_MATH §12）。


static func stage_base(encounter_id: String) -> int:
	match encounter_id:
		"stage_1":
			return 6
		"stage_2":
			return 10
		"stage_boss":
			return 16
		_:
			return 6


static func compute_earned(enc: EncounterData, state: BattleState) -> int:
	if enc == null or state == null:
		return 0
	var earned: int = stage_base(enc.id)
	var elite_n: int = 0
	for spec in enc.enemy_specs:
		if spec is Dictionary and bool((spec as Dictionary).get("is_elite", false)):
			elite_n += 1
	earned += elite_n * 8
	if enc.is_boss:
		earned += 12
	var downed: int = 0
	for c in state.combatants:
		if c == null or not c.is_ally():
			continue
		if c.is_alive():
			continue
		if c.id == state.sacrificed_victim_id:
			continue
		downed += 1
	earned -= downed * 5
	earned = maxi(0, earned)
	if state.spirit_stone_mult < 1.0:
		earned = int(floor(float(earned) * state.spirit_stone_mult))
	return maxi(0, earned)


static func should_bank(winner: String) -> bool:
	return winner == "ally"
