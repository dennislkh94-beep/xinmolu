class_name Combatant
extends RefCounted
## 戰鬥單位：血量、心魔（我方）、專職道基、技能。

enum CombatSide { ALLY, ENEMY }

## 專職道基：獻祭儀軌／詞條來源。
const DAO_BODY := "体修"
const DAO_SWORD := "剑修"
const DAO_ALCHEMY := "药修"
const DAO_NONE := ""

## 調息減心魔（滿條時減量較少）。
const BREATHE_HEART_DEMON_RELIEF: int = 10
const BREATHE_WHEN_FULL_RELIEF: int = 6
const BREATHE_FORTIFY_TURNS: int = 1
const BREATHE_FORTIFY_DEFENSE: int = 2
## （舊走火回落；入魔規則下噬心不再自動大幅回落。）
const COLLAPSE_RELIEF: int = 8
## 前後移動（改欄）時心魔增量。
const MOVE_COLUMN_HEART_DEMON: int = 4
## 普攻命中心魔增量。
const ATTACK_HEART_DEMON_GAIN: int = 5

## —— 入魔（心魔≥100）——
const POSSESSION_THRESHOLD: int = 100
const POSSESSION_CLEAR_RATIO: float = 0.20
const POSSESSION_CLARITY_SET_TO: int = 20
const POSSESSION_ROLL_NONE: float = 0.30
const POSSESSION_ROLL_CLARITY: float = 0.10
## 其餘 0.60 抽五態之一
const AFFLICTION_NONE := "none"
const AFFLICTION_CLARITY := "clarity"
const AFFLICTION_DEVOUR := "噬心"
const AFFLICTION_RAGE := "狂煞"
const AFFLICTION_COWARD := "怯竅"
const AFFLICTION_FALSE_IMMORTAL := "偽仙自矜"
const AFFLICTION_DRAG := "同墮牽引"
const RAGE_OUTGOING_BONUS: float = 0.30
const RAGE_INCOMING_BONUS: float = 0.20
const DRAG_ALLY_HEART_DEMON: int = 4

## 戰死拖回下一場：低血＋重大減益（僅該場，見 apply_death_return_penalties）。
const DEATH_RETURN_HP_RATIO: float = 0.2
const DEATH_RETURN_ATK_MULT: float = 0.65
const DEATH_RETURN_DEF_DELTA: int = -1
const DEATH_RETURN_SPEED_DELTA: int = -5
const DEATH_RETURN_DODGE_MULT: float = 0.5
const DEATH_RETURN_CRIT_MULT: float = 0.5
const DEATH_RETURN_HEART_DEMON: int = 60

## —— 獻祭／自願殉隊（見 docs/style/COMBAT.md、COMBAT_MATH §6b–§6e）——
const RITE_BOUND := "bound"
## 相容舊測試／遙測字串
const RITE_BLOOD := "blood"
const RITE_DAO := "dao"
## 接受自願殉隊：生還者心魔固定減量（英勇帳；正數＝減心魔）
const VOLUNTARY_ACCEPT_TEAM_DEMON: int = 3
## 舊區間常數保留給相容測試／文案遷移（已廢隨機）
const SACRIFICE_SELF_WITNESS_DEMON_MIN: int = -3
const SACRIFICE_SELF_WITNESS_DEMON_MAX: int = -3
const SACRIFICE_SELF_DEMON_SPIKE: int = 0
const SACRIFICE_FORCE_OK_DEMON_SPIKE: int = 6
const SACRIFICE_FORCE_FAIL_ACTOR_DEMON: int = 8
const SACRIFICE_FORCE_FAIL_VICTIM_DEMON: int = 4
const SACRIFICE_FORCE_BASE: float = 0.40
const SACRIFICE_FORCE_ACTOR_WEIGHT: float = 0.30
const SACRIFICE_FORCE_VICTIM_WEIGHT: float = 0.20
const SACRIFICE_FORCE_ALCHEMY_PENALTY: float = 0.10
const SACRIFICE_FORCE_CHANCE_MIN: float = 0.15
const SACRIFICE_FORCE_CHANCE_MAX: float = 0.85
## 自願問詢門檻
const VOLUNTARY_HP_SELF_RATIO: float = 0.40
const VOLUNTARY_HP_PARTY_AVG_RATIO: float = 0.50
const VOLUNTARY_HEART_DEMON_MAX: int = 35
const VOLUNTARY_REFUSE_TEAM_DEMON: int = 2
const VOLUNTARY_REFUSE_OFFERER_DEMON: int = 3
const VOLUNTARY_REFUSE_ATK: int = 1
const VOLUNTARY_REFUSE_DEF: int = 1
## 2A 職業雙段（按鈕獻祭基準）
const SAC_SWORD_BURST_ATK_MULT: float = 2.4
const SAC_SWORD_LINGER_CRIT: float = 0.08
const SAC_SWORD_LINGER_ATK: int = 1
const SAC_SWORD_EXTRA_DEMON_GAIN: int = 2
const SAC_BODY_WARD_FLAT: int = 2
const SAC_BODY_WARD_TURNS: int = 2
const SAC_BODY_LINGER_MAX_HP: int = 4
const SAC_BODY_LINGER_DEF: int = 1
const SAC_BODY_LINGER_SPEED: int = -2
const SAC_ALCH_BURST_HEAL: int = 12
const SAC_ALCH_LINGER_REGEN: int = 2
const SAC_ALCH_SPIRIT_STONE_MULT: float = 0.8
## B1 自願溢價（僅接受自願殉隊；按鈕獻祭仍用上表）
const VOL_SWORD_BURST_ATK_MULT: float = 3.2
const VOL_SWORD_LINGER_CRIT: float = 0.12
const VOL_SWORD_LINGER_ATK: int = 2
const VOL_SWORD_EXTRA_DEMON_GAIN: int = 2
const VOL_BODY_WARD_FLAT: int = 3
const VOL_BODY_WARD_TURNS: int = 3
const VOL_BODY_LINGER_MAX_HP: int = 8
const VOL_BODY_LINGER_DEF: int = 2
const VOL_BODY_LINGER_SPEED: int = -2
const VOL_ALCH_BURST_HEAL: int = 18
const VOL_ALCH_LINGER_REGEN: int = 4
const VOL_ALCH_SPIRIT_STONE_MULT: float = 0.8
const ALCHEMY_END_TURN_REGEN: int = 2
const ALCHEMY_BLOOD_PILL_HEAL: int = 9
const ALCHEMY_BLOOD_BURST_HEAL: int = 4
## 敵方暴擊時，受傷我方心魔增量。
const ENEMY_CRIT_HEART_DEMON: int = 6
## 前線前推時全員心魔減量。
const FRONTIER_PUSH_HEART_RELIEF: int = 3

## —— 狀態調參（見 docs/COMBAT_MATH.md）——
const STATUS_VULNERABLE := "vulnerable"
const STATUS_TAUNT := "taunt"
const STATUS_FORTIFY := "fortify"
const STATUS_FOCUS := "focus"
const STATUS_POISON := "poison"
const STATUS_BREAK := "break"
const STATUS_COUNTERSHOCK := "countershock"
const STATUS_WINDUP := "windup"
const STATUS_EXHAUST := "exhaust"
const STATUS_WARD := "ward"
const STATUS_MUD := "mud"
const STATUS_PANJIAN := "panjian"
const STATUS_XUEZHAI := "xuezhai"
const STATUS_XUECHANG := "xuechang"
## 改命調參（與 COMBAT_MATH／GameSession 同值；class_name 不引用 autoload）
const TUNREN_HEAL_TAKEN_MULT: float = 0.85
const TUNREN_XUECHANG_RATIO: float = 0.40
const TUNREN_XUEZHAI_ATK_PER: int = 1
const TUNREN_XUEZHAI_CAP: int = 3
const TUNREN_XUEZHAI_TURNS: int = 2
const HOUTU_NINING_SPEED: int = 1
const HOUTU_PANJIAN_CAP: int = 3
const HOUTU_PANJIAN_TURNS: int = 4
const KUGONG_YINGJI_TURNS: int = 2
## 調息守勢（與技能固防分開顯示）
const STATUS_GUARD := "guard"
const VULNERABLE_DAMAGE_BONUS: float = 0.25
const FOCUS_DAMAGE_BONUS: float = 0.28
const BREAK_OUTGOING_PENALTY: float = 0.25
const COUNTERSHOCK_ATK_MULT: float = 0.4
const POISON_DAMAGE_PER_STACK: int = 1
const TAUNT_AI_WEIGHT_MULT: float = 5.0

var id: String = ""
var display_name: String = ""
var side: CombatSide = CombatSide.ALLY
var grid_x: int = 0
var grid_y: int = 0
## 专职道基（体修／剑修／药修）；敌人可为空。
var dao_path: String = DAO_NONE
## 敵 AI 檔："" | "boss_heart_mark" | "elite_windup"
var ai_profile: String = ""
## 精英標記（名稱前綴／UI）。
var is_elite: bool = false
## 蓄力待發：{skill_id, target_id}；空則無。
var windup_pending: Dictionary = {}

var max_hp: int = 100
var hp: int = 100
## 心魔：仅我方使用；敌人暂无槽。上限預設 100；≥100 入魔。
var heart_demon: int = 0
var max_heart_demon: int = 100
## 是否處於入魔負面狀態（非單回合抽取）。
var possessed: bool = false
## 本趟秘境曾入魔／曾澄明解除（結算三態用）。
var ever_possessed_this_trip: bool = false
var clarity_cleared_this_trip: bool = false
## 本回合入魔抽取結果（回合結束清空）。
var turn_affliction: String = ""
var attack_power: int = 20
var defense: int = 5
var dodge_chance: float = 0.1
var crit_chance: float = 0.15
var crit_multiplier: float = 1.5
var speed: int = 10
var skills: Array[SkillData] = []
## 狀態：{id, turns, stacks, value}
var statuses: Array[Dictionary] = []
## 劍祭殘響：攻擊命中額外心魔
var extra_attack_heart_demon: int = 0
## 吞刃體質：戰鬥內受療乘區（預設 1）
var heal_taken_mult: float = 1.0
## 護層／泥牆／盈劑：獨立於 HP 的盾
var shield_hp: int = 0
var shield_turns: int = 0
## 血償債務（下次行動開始結算）
var blood_debt: int = 0
var settling_blood_debt: bool = false
## 續汞：下次行動開始的殘療
var pending_heal: int = 0


func _init(
	p_id: String = "",
	p_name: String = "",
	p_side: CombatSide = CombatSide.ALLY,
	p_x: int = 0,
	p_y: int = 0,
	stats: Dictionary = {}
) -> void:
	id = p_id
	display_name = p_name
	side = p_side
	grid_x = p_x
	grid_y = p_y
	if stats.has("max_hp"):
		max_hp = int(stats["max_hp"])
	if stats.has("hp"):
		hp = int(stats["hp"])
	else:
		hp = max_hp
	if stats.has("dao_path"):
		dao_path = str(stats["dao_path"])
	if stats.has("ai_profile"):
		ai_profile = str(stats["ai_profile"])
	if stats.has("is_elite"):
		is_elite = bool(stats["is_elite"])
	elif ai_profile.begins_with("elite"):
		is_elite = true
	if stats.has("heart_demon"):
		heart_demon = int(stats["heart_demon"])
	if stats.has("max_heart_demon"):
		max_heart_demon = int(stats["max_heart_demon"])
	elif not is_ally():
		max_heart_demon = 0
		heart_demon = 0
	if stats.has("attack_power"):
		attack_power = int(stats["attack_power"])
	if stats.has("defense"):
		defense = int(stats["defense"])
	if stats.has("dodge_chance"):
		dodge_chance = float(stats["dodge_chance"])
	if stats.has("crit_chance"):
		crit_chance = float(stats["crit_chance"])
	if stats.has("crit_multiplier"):
		crit_multiplier = float(stats["crit_multiplier"])
	if stats.has("speed"):
		speed = int(stats["speed"])
	if stats.has("heal_taken_mult"):
		heal_taken_mult = float(stats["heal_taken_mult"])
	if stats.has("skills"):
		_assign_skills(stats["skills"])
	if skills.is_empty():
		skills = [SkillData.make_attack("basic_strike", "普通攻擊", "一記無巧的擊打。")]


func _assign_skills(raw: Variant) -> void:
	skills.clear()
	if raw is Array:
		for item in raw:
			if item is SkillData:
				skills.append(item)


func is_heart_demon_full() -> bool:
	return uses_heart_demon() and heart_demon >= max_heart_demon


func possession_clear_threshold() -> int:
	return int(ceil(float(maxi(max_heart_demon, 1)) * POSSESSION_CLEAR_RATIO))


func is_alive() -> bool:
	return hp > 0


func is_ally() -> bool:
	return side == CombatSide.ALLY


func uses_heart_demon() -> bool:
	return is_ally() and max_heart_demon > 0


func apply_damage(amount: int, from_hit: bool = false) -> int:
	var raw: int = maxi(0, amount)
	if has_status(STATUS_WARD):
		var ward: Variant = get_status(STATUS_WARD)
		var flat: int = int(ward.get("value", SAC_BODY_WARD_FLAT)) if ward != null else SAC_BODY_WARD_FLAT
		raw = maxi(0, raw - flat)
	if shield_hp > 0 and raw > 0:
		var absorbed: int = mini(shield_hp, raw)
		shield_hp -= absorbed
		raw -= absorbed
		if shield_hp <= 0:
			shield_turns = 0
	if (
		not settling_blood_debt
		and has_status(STATUS_XUECHANG)
		and raw > 0
	):
		var deferred: int = int(floor(float(raw) * TUNREN_XUECHANG_RATIO))
		deferred = clampi(deferred, 0, raw)
		blood_debt += deferred
		raw -= deferred
	var dealt: int = clampi(raw, 0, hp)
	hp -= dealt
	if from_hit and (dealt > 0 or amount > 0):
		_try_panjian_on_hit()
	return dealt


func heal(amount: int, bypass_taken_mult: bool = false, allow_overflow_shield: bool = false) -> int:
	if turn_affliction == AFFLICTION_FALSE_IMMORTAL:
		return 0
	var qty: int = maxi(0, amount)
	if qty <= 0:
		return 0
	if not bypass_taken_mult and heal_taken_mult < 0.999:
		qty = maxi(1, int(floor(float(qty) * heal_taken_mult)))
	var missing: int = maxi(0, max_hp - hp)
	var applied: int = mini(missing, qty)
	hp += applied
	var overflow: int = qty - applied
	if allow_overflow_shield and overflow > 0:
		add_shield(overflow, KUGONG_YINGJI_TURNS)
	return applied


func add_shield(amount: int, turns: int) -> void:
	if amount <= 0:
		return
	shield_hp += amount
	shield_turns = maxi(shield_turns, maxi(1, turns))


func settle_blood_debt() -> int:
	if blood_debt <= 0:
		_remove_status(STATUS_XUECHANG)
		return 0
	var debt: int = blood_debt
	blood_debt = 0
	settling_blood_debt = true
	var dealt: int = apply_damage(debt, false)
	settling_blood_debt = false
	_remove_status(STATUS_XUECHANG)
	return dealt


func effective_speed() -> int:
	var s: int = speed
	if has_status(STATUS_MUD):
		s -= HOUTU_NINING_SPEED
	return maxi(1, s)


func effective_attack_power() -> int:
	var atk: int = attack_power
	var debt: Variant = get_status(STATUS_XUEZHAI)
	if debt != null:
		atk += int(debt.get("stacks", 0)) * TUNREN_XUEZHAI_ATK_PER
	return maxi(1, atk)


func add_xuezhai_stacks(gain: int) -> void:
	if gain <= 0:
		return
	var existing: Variant = get_status(STATUS_XUEZHAI)
	if existing != null:
		var st: Dictionary = existing
		st["stacks"] = mini(
			TUNREN_XUEZHAI_CAP,
			int(st.get("stacks", 0)) + gain
		)
		st["turns"] = TUNREN_XUEZHAI_TURNS
		return
	add_or_refresh_status(
		STATUS_XUEZHAI,
		TUNREN_XUEZHAI_TURNS,
		mini(TUNREN_XUEZHAI_CAP, gain)
	)


func _try_panjian_on_hit() -> void:
	if not has_status(STATUS_PANJIAN):
		return
	var fort: Variant = get_status(STATUS_FORTIFY)
	if fort != null:
		var st: Dictionary = fort
		st["value"] = mini(HOUTU_PANJIAN_CAP, int(st.get("value", 0)) + 1)
		st["turns"] = maxi(int(st.get("turns", 0)), HOUTU_PANJIAN_TURNS)
		return
	add_or_refresh_status(
		STATUS_FORTIFY, HOUTU_PANJIAN_TURNS, 1, 1
	)


func add_heart_demon(amount: int) -> void:
	if not uses_heart_demon():
		return
	heart_demon = clampi(heart_demon + amount, 0, max_heart_demon)
	try_enter_possession()


func reduce_heart_demon(amount: int) -> int:
	if not uses_heart_demon():
		return 0
	var before: int = heart_demon
	heart_demon = clampi(heart_demon - maxi(0, amount), 0, max_heart_demon)
	try_clear_possession_by_threshold()
	return before - heart_demon


## 调息：减心魔。滿條時減量較少。`relief_mult`＜1 時為共業亂魔懲罰。
func breathe(relief_mult: float = 1.0) -> int:
	var amount: int = BREATHE_WHEN_FULL_RELIEF if is_heart_demon_full() else BREATHE_HEART_DEMON_RELIEF
	if relief_mult < 1.0:
		amount = maxi(1, int(floor(float(amount) * relief_mult))) if amount > 0 else 0
	return reduce_heart_demon(amount)


## 舊走火回落 API（保留給測試／相容）。
func apply_collapse_relief() -> int:
	return reduce_heart_demon(COLLAPSE_RELIEF)


func try_enter_possession() -> bool:
	if not uses_heart_demon() or possessed:
		return false
	if heart_demon >= POSSESSION_THRESHOLD:
		possessed = true
		ever_possessed_this_trip = true
		return true
	return false


## 心魔降至上限的 20%（預設 ≤20）時解除入魔。
func try_clear_possession_by_threshold() -> bool:
	if not possessed:
		return false
	if heart_demon <= possession_clear_threshold():
		possessed = false
		turn_affliction = ""
		return true
	return false


func apply_clarity_dao_heart() -> void:
	if possessed:
		clarity_cleared_this_trip = true
	heart_demon = mini(POSSESSION_CLARITY_SET_TO, max_heart_demon)
	possessed = false
	turn_affliction = ""


func clear_turn_affliction() -> void:
	turn_affliction = ""


func has_turn_affliction(id: String) -> bool:
	return turn_affliction == id


## 戰死後下一場上場：約二成血＋攻防敏會心大減、心魔偏高。
func apply_death_return_penalties() -> void:
	hp = maxi(1, int(floor(float(max_hp) * DEATH_RETURN_HP_RATIO)))
	attack_power = maxi(1, int(round(float(attack_power) * DEATH_RETURN_ATK_MULT)))
	defense = maxi(0, defense + DEATH_RETURN_DEF_DELTA)
	speed = maxi(1, speed + DEATH_RETURN_SPEED_DELTA)
	dodge_chance = clampf(dodge_chance * DEATH_RETURN_DODGE_MULT, 0.0, 1.0)
	crit_chance = clampf(crit_chance * DEATH_RETURN_CRIT_MULT, 0.0, 1.0)
	if uses_heart_demon():
		heart_demon = clampi(
			maxi(heart_demon, DEATH_RETURN_HEART_DEMON),
			0,
			max_heart_demon
		)


func first_attack_skill() -> SkillData:
	for s in skills:
		if s != null and not s.is_heal() and not s.is_buff():
			return s
	return first_skill()



func heart_demon_damage_bonus() -> float:
	if not uses_heart_demon() or max_heart_demon <= 0:
		return 0.0
	## 滿條約 +22%（原 30%）；避免問心斬＋集氣＋會心疊到接近頭目半血
	return 0.22 * (float(heart_demon) / float(max_heart_demon))


func heart_demon_overload_self_damage() -> int:
	if uses_heart_demon() and heart_demon >= max_heart_demon:
		return 3
	return 0


func get_skill(skill_id: String) -> SkillData:
	for s in skills:
		if String(s.skill_id) == skill_id:
			return s
	return null


func first_skill() -> SkillData:
	if skills.is_empty():
		return null
	return skills[0]


func has_status(status_id: String) -> bool:
	return get_status(status_id) != null


func get_status(status_id: String) -> Variant:
	for s in statuses:
		if str(s.get("id", "")) == status_id:
			return s
	return null


func get_status_stacks(status_id: String) -> int:
	var s: Variant = get_status(status_id)
	if s == null:
		return 0
	return int(s.get("stacks", 1))


func add_or_refresh_status(status_id: String, turns: int, stacks: int = 1, value: int = 0) -> void:
	var existing: Variant = get_status(status_id)
	if existing != null:
		var st: Dictionary = existing
		st["turns"] = maxi(int(st.get("turns", 0)), turns)
		if status_id == STATUS_POISON:
			st["stacks"] = int(st.get("stacks", 0)) + stacks
		else:
			st["stacks"] = maxi(int(st.get("stacks", 1)), stacks)
		if value != 0:
			st["value"] = value
		return
	statuses.append({
		"id": status_id,
		"turns": turns,
		"stacks": stacks,
		"value": value,
	})


func incoming_damage_multiplier() -> float:
	var m: float = 1.0
	if has_status(STATUS_VULNERABLE):
		m += VULNERABLE_DAMAGE_BONUS
	if turn_affliction == AFFLICTION_RAGE:
		m += RAGE_INCOMING_BONUS
	return m


func outgoing_damage_multiplier() -> float:
	var m: float = 1.0
	if has_status(STATUS_FOCUS):
		m += FOCUS_DAMAGE_BONUS
	if has_status(STATUS_BREAK):
		m -= BREAK_OUTGOING_PENALTY
	if turn_affliction == AFFLICTION_RAGE:
		m += RAGE_OUTGOING_BONUS
	return maxf(0.1, m)


func is_exhausted() -> bool:
	return has_status(STATUS_EXHAUST)


func has_windup_pending() -> bool:
	return not windup_pending.is_empty() and str(windup_pending.get("skill_id", "")) != ""


func effective_defense() -> int:
	var d: int = defense
	var fort: Variant = get_status(STATUS_FORTIFY)
	if fort != null:
		d += int(fort.get("value", 0))
	var guard: Variant = get_status(STATUS_GUARD)
	if guard != null:
		d += int(guard.get("value", 0))
	return d


## 最近一次持續傷害（供 UI 飄字）；讀後可清。
var last_dot_event: Dictionary = {}


## 回合開始：毒傷；回傳日誌片段。
func tick_status_start_of_turn() -> String:
	last_dot_event = {}
	var poison: Variant = get_status(STATUS_POISON)
	if poison == null or not is_alive():
		return ""
	var stacks: int = int(poison.get("stacks", 0))
	if stacks <= 0:
		_remove_status(STATUS_POISON)
		return ""
	var dmg: int = POISON_DAMAGE_PER_STACK * stacks
	var dealt: int = apply_damage(dmg, false)
	poison["stacks"] = stacks - 1
	if int(poison["stacks"]) <= 0:
		_remove_status(STATUS_POISON)
	last_dot_event = {
		"kind": "poison",
		"damage": dealt,
		"stacks": stacks,
	}
	return "%s 毒發 %d 層，受傷 %d（HP %d/%d）。" % [
		display_name, stacks, dealt, hp, max_hp,
	]


## 自己行動結束：持續回合 −1（毒層數已在回合初處理）。
func tick_status_end_of_turn() -> void:
	var remain: Array[Dictionary] = []
	for s in statuses:
		var sid: String = str(s.get("id", ""))
		if sid == STATUS_POISON:
			if int(s.get("stacks", 0)) > 0:
				remain.append(s)
			continue
		## 血償在下次行動開始結算，不在回合末扣回合
		if sid == STATUS_XUECHANG:
			remain.append(s)
			continue
		var turns: int = int(s.get("turns", 0)) - 1
		if turns > 0:
			s["turns"] = turns
			remain.append(s)
	statuses = remain
	if shield_turns > 0:
		shield_turns -= 1
		if shield_turns <= 0:
			shield_hp = 0
			shield_turns = 0


func _remove_status(status_id: String) -> void:
	var remain: Array[Dictionary] = []
	for s in statuses:
		if str(s.get("id", "")) != status_id:
			remain.append(s)
	statuses = remain


func status_labels() -> Array[Dictionary]:
	## [{code, tip}, ...] 供 UI 角標
	var out: Array[Dictionary] = []
	for s in statuses:
		var sid: String = str(s.get("id", ""))
		match sid:
			STATUS_VULNERABLE:
				out.append({"code": "傷", "tip": "易傷：受到傷害+%d%%（剩%d回）" % [
					int(VULNERABLE_DAMAGE_BONUS * 100.0), int(s.get("turns", 0)),
				]})
			STATUS_TAUNT:
				out.append({"code": "嘲", "tip": "嘲諷：敵更易攻擊自己（剩%d回）" % int(s.get("turns", 0))})
			STATUS_FORTIFY:
				var fv: int = int(s.get("value", 0))
				if fv < 0:
					out.append({"code": "甲", "tip": "破甲：防禦%d（剩%d回）" % [
						fv, int(s.get("turns", 0)),
					]})
				else:
					out.append({"code": "防", "tip": "固防：防禦+%d（剩%d回）" % [
						fv, int(s.get("turns", 0)),
					]})
			STATUS_GUARD:
				out.append({"code": "守", "tip": "守勢：防禦+%d（剩%d回；調息）" % [
					int(s.get("value", BREATHE_FORTIFY_DEFENSE)), int(s.get("turns", 0)),
				]})
			STATUS_FOCUS:
				out.append({"code": "氣", "tip": "集氣：造成傷害+%d%%（剩%d回）" % [
					int(FOCUS_DAMAGE_BONUS * 100.0), int(s.get("turns", 0)),
				]})
			STATUS_POISON:
				out.append({"code": "毒", "tip": "中毒：%d 層，回合初每層 %d 傷" % [
					int(s.get("stacks", 0)), POISON_DAMAGE_PER_STACK,
				]})
			STATUS_BREAK:
				out.append({"code": "破", "tip": "破勢：造成傷害−%d%%（剩%d回）" % [
					int(BREAK_OUTGOING_PENALTY * 100.0), int(s.get("turns", 0)),
				]})
			STATUS_COUNTERSHOCK:
				out.append({"code": "震", "tip": "反震：下次受擊反彈攻擊×%.0f%%" % [
					COUNTERSHOCK_ATK_MULT * 100.0,
				]})
			STATUS_WINDUP:
				out.append({"code": "蓄", "tip": _windup_tip()})
			STATUS_EXHAUST:
				out.append({"code": "脫", "tip": "脫力：本動無法行動（剩%d回）" % int(s.get("turns", 0))})
			STATUS_WARD:
				out.append({"code": "衛", "tip": "減傷盾：受擊−%d（剩%d回）" % [
					int(s.get("value", SAC_BODY_WARD_FLAT)), int(s.get("turns", 0)),
				]})
			STATUS_MUD:
				out.append({"code": "泥", "tip": "泥濘：速度−%d（剩%d回）" % [
					HOUTU_NINING_SPEED, int(s.get("turns", 0)),
				]})
			STATUS_PANJIAN:
				out.append({"code": "磐", "tip": "磐減：受擊疊固防，上限%d（剩%d回）" % [
					HOUTU_PANJIAN_CAP, int(s.get("turns", 0)),
				]})
			STATUS_XUEZHAI:
				out.append({"code": "債", "tip": "血債：攻+%d（%d層，剩%d回）" % [
					int(s.get("stacks", 0)) * TUNREN_XUEZHAI_ATK_PER,
					int(s.get("stacks", 0)),
					int(s.get("turns", 0)),
				]})
			STATUS_XUECHANG:
				out.append({"code": "償", "tip": "血償：債務%d，下次行動開始結算" % blood_debt})
	if shield_hp > 0:
		out.append({"code": "盾", "tip": "護層：剩餘%d（剩%d回）" % [shield_hp, shield_turns]})
	if has_windup_pending() and not has_status(STATUS_WINDUP):
		out.append({"code": "蓄", "tip": _windup_tip()})
	return out


func _windup_tip() -> String:
	if not has_windup_pending():
		return "蓄力：下回合強技釋放"
	var sid: String = str(windup_pending.get("skill_id", ""))
	var tname: String = str(windup_pending.get("target_name", ""))
	if tname == "":
		tname = str(windup_pending.get("target_id", ""))
	var sk: SkillData = get_skill(sid)
	var skn: String = sk.skill_name if sk != null else sid
	if tname == "":
		return "蓄力「%s」：下回合釋放" % skn
	return "蓄力「%s」→%s" % [skn, tname]


func to_debug_dict() -> Dictionary:
	return {
		"id": id,
		"name": display_name,
		"dao": dao_path,
		"side": "ally" if is_ally() else "enemy",
		"pos": Vector2i(grid_x, grid_y),
		"hp": hp,
		"max_hp": max_hp,
		"heart_demon": heart_demon,
		"defense": defense,
		"dodge": dodge_chance,
		"crit": crit_chance,
		"speed": speed,
		"atk": attack_power,
		"alive": is_alive(),
	}
