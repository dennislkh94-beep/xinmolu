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
## 欄距＝|Δx|。range_max＝最遠可及；range_min 保留欄位但規則上不設最短距離（視為 0）。
@export var range_min: int = 0
@export var range_max: int = 2
@export var row_rule: RowRule = RowRule.ANY

## —— 附加效果（見 docs/COMBAT_MATH.md）——
@export var self_heart_demon: int = 0
## 施放時自傷 HP（改命「自損」等）；與 self_heart_demon 分開，可並存。
@export var self_hp_cost: int = 0
@export var heal_heart_demon: int = 0
## 改命正面：軍勢（施放機率追擊；擊殺再加機率）
@export var junshi_enabled: bool = false
## 改命正面：破甲（命中時目標防禦暫降）
@export var apply_armor_break_turns: int = 0
@export var armor_break_defense: int = 0
@export var apply_vulnerable_turns: int = 0
@export var apply_taunt_turns: int = 0
@export var apply_fortify_turns: int = 0
@export var fortify_defense: int = 0
@export var apply_focus_turns: int = 0
@export var apply_poison_stacks: int = 0
@export var apply_break_turns: int = 0
@export var apply_countershock_stacks: int = 0
## 改命詞條（由 roster 異化寫入；結算讀取）
@export var alter_negative: String = ""
@export var alter_positive: String = ""
@export var lifesteal_ratio: float = 0.0
@export var xuebu_enabled: bool = false
@export var overflow_to_shield: bool = false
@export var delayed_heal_ratio: float = 0.0
@export var extra_heal_heart_demon: int = 0
@export var yanmu_dodge: float = 0.0
@export var bengquan_step: bool = false
@export var panjian_on_cast: bool = false
@export var self_shield_ratio: float = 0.0
@export var self_shield_turns: int = 0
@export var ally_shield_ratio: float = 0.0
@export var ally_shield_turns: int = 0
@export var xuechang_on_cast: bool = false
@export var xuezhai_on_hit: bool = false
@export var xinian_demon: int = 0
@export var fenji_enabled: bool = false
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
	s.range_min = 0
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


func range_reach_label() -> String:
	## 戰鬥詳述用語；標籤列短寫見 distance_bracket_token
	if is_self_cast() or (range_max <= 0 and not is_heal() and not is_ally_target()):
		return "僅自身"
	if is_heal() or is_ally_target() or range_max >= 99:
		return "距離不限"
	return "距離至多%d" % range_max


func target_type_label() -> String:
	match target_type:
		TargetType.ENEMY_SINGLE:
			return "敵方單體"
		TargetType.ENEMY_ROW:
			return "敵方同排全體"
		TargetType.ALLY_SINGLE:
			return "我方單體（含自己）"
		TargetType.ALLY_COLUMN:
			return "我方同欄全體"
		TargetType.SELF:
			return "自身"
		_:
			return "—"


## 施放距離：`距離2`／`距離不限`／`僅自身`。
func distance_bracket_token() -> String:
	if is_self_cast():
		return "僅自身"
	if range_max <= 0 and not is_heal() and not is_ally_target():
		return "僅自身"
	if is_heal() or is_ally_target() or range_max >= 99:
		return "距離不限"
	return "距離%d" % range_max


## `[技能]．[目標]．[施放距離]`——不加效能欄；距離只在此出現一次。
func ui_bracket_line(tag_label: String) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var tag_s := tag_label.strip_edges()
	if tag_s != "":
		parts.append("[%s]" % tag_s)
	parts.append("[%s]" % target_type_label())
	parts.append("[%s]" % distance_bracket_token())
	return "．".join(parts)


## 詞條懸停：含實際影響數值；數字後綴本身不加底線。
static func fx_tip(key: String) -> String:
	match key:
		"易傷":
			return "易傷：目標受到傷害＋%d%%。" % int(Combatant.VULNERABLE_DAMAGE_BONUS * 100.0)
		"破勢":
			return "破勢：目標造成傷害−%d%%。" % int(Combatant.BREAK_OUTGOING_PENALTY * 100.0)
		"集氣":
			return "集氣：自身造成傷害＋%d%%。" % int(Combatant.FOCUS_DAMAGE_BONUS * 100.0)
		"上毒":
			return "中毒：回合初每層造成 %d 傷害。" % Combatant.POISON_DAMAGE_PER_STACK
		"破甲":
			return "破甲：暫時降低目標防禦。"
		"嘲諷":
			return "嘲諷：敵方更傾向攻擊帶有此效果者。"
		"脫力":
			return "脫力：暫時無法行動。"
		"自傷":
			return "自傷：施放時損耗自身氣血。"
		"反震":
			return "反震：下次受擊反彈攻擊×%.0f%%。" % (Combatant.COUNTERSHOCK_ATK_MULT * 100.0)
		"固防":
			return "固防：暫時提高防禦。"
		"守勢":
			return "守勢：調息後短暫提高防禦（防＋%d，%d 回）。" % [
				Combatant.BREATHE_FORTIFY_DEFENSE, Combatant.BREATHE_FORTIFY_TURNS,
			]
		"軍勢":
			return "軍勢：施放時有機率再攻另一敵；擊殺時機率更高。"
		"蓄力":
			return "蓄力：下回合才釋放強技。"
		"心魔":
			return "施放時增加自身心魔。"
		_:
			return key


## 相容舊名
static func negative_fx_tip(key: String) -> String:
	return fx_tip(key)


func collect_extra_effects() -> Array:
	## [{key, word, suffix, hover}] word 可底線懸停；suffix（如 2回／+2層）不加
	var out: Array = []
	if self_heart_demon > 0:
		out.append({
			"key": "心魔",
			"word": "自身心魔",
			"suffix": "+%d" % self_heart_demon,
			"hover": true,
		})
	if self_hp_cost > 0:
		out.append({
			"key": "自傷",
			"word": "自傷",
			"suffix": "%d" % self_hp_cost,
			"hover": true,
		})
	if junshi_enabled:
		out.append({"key": "軍勢", "word": "軍勢追擊", "suffix": "", "hover": true})
	if apply_vulnerable_turns > 0:
		out.append({
			"key": "易傷",
			"word": "易傷",
			"suffix": "%d回" % apply_vulnerable_turns,
			"hover": true,
		})
	if apply_taunt_turns > 0:
		out.append({
			"key": "嘲諷",
			"word": "嘲諷",
			"suffix": "%d回" % apply_taunt_turns,
			"hover": true,
		})
	if apply_fortify_turns > 0:
		out.append({
			"key": "固防",
			"word": "固防",
			"suffix": "防+%d（%d回）" % [fortify_defense, apply_fortify_turns],
			"hover": true,
		})
	if apply_focus_turns > 0:
		out.append({
			"key": "集氣",
			"word": "集氣",
			"suffix": "%d回" % apply_focus_turns,
			"hover": true,
		})
	if apply_poison_stacks > 0:
		out.append({
			"key": "上毒",
			"word": "上毒",
			"suffix": "+%d層" % apply_poison_stacks,
			"hover": true,
		})
	if apply_break_turns > 0:
		out.append({
			"key": "破勢",
			"word": "破勢",
			"suffix": "%d回" % apply_break_turns,
			"hover": true,
		})
	if apply_armor_break_turns > 0:
		out.append({
			"key": "破甲",
			"word": "破甲",
			"suffix": "防−%d（%d回）" % [armor_break_defense, apply_armor_break_turns],
			"hover": true,
		})
	if apply_countershock_stacks > 0:
		out.append({
			"key": "反震",
			"word": "反震",
			"suffix": "×%d" % apply_countershock_stacks,
			"hover": true,
		})
	if alter_negative != "":
		out.append({"key": alter_negative, "word": alter_negative, "suffix": "", "hover": true})
	if alter_positive != "":
		out.append({"key": alter_positive, "word": alter_positive, "suffix": "", "hover": true})
	if requires_windup:
		out.append({"key": "蓄力", "word": "需蓄力", "suffix": "1回", "hover": true})
	if exhaust_after:
		out.append({
			"key": "脫力",
			"word": "之後脫力",
			"suffix": "%d回" % maxi(1, exhaust_turns),
			"hover": true,
		})
	return out


func _row_rule_line() -> String:
	match row_rule:
		RowRule.SAME_ROW:
			return "排位：需同排"
		RowRule.ADJACENT_ROW:
			return "排位：同排或鄰排"
		_:
			return ""


func get_effect_line(caster: Combatant = null, defender: Combatant = null) -> String:
	if is_heal():
		var heal_line := "療傷約 %d" % heal_amount
		if heal_heart_demon > 0:
			heal_line += " · 心魔−%d" % heal_heart_demon
		return heal_line
	if is_buff():
		return "護持／控場"
	return _damage_preview_line(caster, defender)


func get_mechanics_description(
	caster: Combatant = null,
	defender: Combatant = null,
	include_target: bool = true,
	include_reach: bool = true
) -> String:
	var effect_line := get_effect_line(caster, defender)
	if include_reach:
		var reach := range_reach_label()
		if reach != "" and reach != "僅自身":
			effect_line += " · %s" % reach
	var extras: PackedStringArray = PackedStringArray()
	for fx in collect_extra_effects():
		if fx is Dictionary:
			var d: Dictionary = fx
			extras.append("%s%s" % [str(d.get("word", "")), str(d.get("suffix", ""))])
	var extra_line: String = ("\n附加：" + "、".join(extras)) if not extras.is_empty() else ""
	var row_line := _row_rule_line()
	if row_line != "":
		row_line = "\n" + row_line
	if include_target:
		return "目標：%s\n%s%s%s" % [target_type_label(), effect_line, extra_line, row_line]
	return "%s%s%s" % [effect_line, extra_line, row_line]


## 名冊詳情：僅詞幹底線＋url；數字後綴不加底線／不懸停。
func get_mechanics_bbcode(
	caster: Combatant = null,
	defender: Combatant = null,
	include_target: bool = false,
	include_reach: bool = false
) -> String:
	var effect_line := get_effect_line(caster, defender)
	if include_reach:
		var reach := range_reach_label()
		if reach != "" and reach != "僅自身":
			effect_line += " · %s" % reach
	var bits: PackedStringArray = PackedStringArray()
	for fx_v in collect_extra_effects():
		if not (fx_v is Dictionary):
			continue
		var fx: Dictionary = fx_v
		var word := str(fx.get("word", ""))
		var suffix := str(fx.get("suffix", ""))
		var key := str(fx.get("key", word))
		if bool(fx.get("hover", false)) and word != "":
			bits.append("[url=%s][u]%s[/u][/url]%s" % [key, word, suffix])
		else:
			bits.append("%s%s" % [word, suffix])
	var extra_line: String = ("\n附加：" + "、".join(bits)) if not bits.is_empty() else ""
	var row_line := _row_rule_line()
	if row_line != "":
		row_line = "\n" + row_line
	if include_target:
		return "目標：%s\n%s%s%s" % [target_type_label(), effect_line, extra_line, row_line]
	return "%s%s%s" % [effect_line, extra_line, row_line]


## 傷害預覽：0 防＋不暴擊絕對值；鎖定目標則用其防禦、仍不計暴擊。不寫公式。
func _damage_preview_line(caster: Combatant, defender: Combatant) -> String:
	if caster == null:
		return "傷害約 —"
	var rng: Vector2i
	if defender != null and defender.is_alive():
		rng = CombatMath.estimate_damage_ui_vs(caster, defender, self)
		if rng.x == rng.y:
			return "對「%s」傷害約 %d" % [defender.display_name, rng.x]
		return "對「%s」傷害約 %d–%d" % [defender.display_name, rng.x, rng.y]
	rng = CombatMath.estimate_damage_ui_preview(caster, self)
	if rng.x == rng.y:
		return "傷害約 %d" % rng.x
	return "傷害約 %d–%d" % [rng.x, rng.y]


func get_full_description(caster: Combatant = null, defender: Combatant = null) -> String:
	var mech := get_mechanics_description(caster, defender)
	var flavor := description.strip_edges()
	if flavor == "":
		return mech
	return "%s\n%s" % [mech, flavor]


## 戰鬥技能欄：詞條底線＋url，供 RichTextLabel 懸停解釋。
func get_full_description_bbcode(caster: Combatant = null, defender: Combatant = null) -> String:
	var mech := get_mechanics_bbcode(caster, defender, true, true)
	var flavor := description.strip_edges()
	if flavor == "":
		return mech
	return "%s\n%s" % [mech, flavor]
