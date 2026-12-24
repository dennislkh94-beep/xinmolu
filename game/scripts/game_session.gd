extends Node
## 城鎮↔戰鬥共享信封（PHASE 2）。小鎮擁有；戰鬥只讀写出征／回程欄位。

const DAO_BASE_RUIJIN := "銳金"
const DAO_BASE_LENGFENG := "冷鋒" ## 劍修池 stub（圖鑑可解鎖；改命表未開）
const DAO_BASE_TUNREN := "吞刃"
const DAO_BASE_HOUTU := "厚土"
const DAO_BASE_KUGONG := "苦汞"

const HEAL_COST_STONES := 8
const HEAL_HP_RATIO := 0.55
const RECRUIT_BASE_COST := 12
const RECRUIT_OFFER_COUNT := 3 ## 求訪一次抽出的候選人數
## 每趟探索週期內，手動求訪最多三次（費用遞增）；回城自動求訪另計且免費
const RECRUIT_SEEK_MAX := 3
const RECRUIT_SEEK_COSTS: Array[int] = [6, 12, 18]
const DEPART_MAX_MEMBERS := 4 ## 出征／戰鬥我方上限（戰場我方 2×3）
const GAIMING_STONE_COST := 15
const GAIMING_SEED_COST := 1
## 銳金改命「自損」：施放時自傷 HP（非心魔）；略降代價
const RUIJIN_SELF_HP_COST := 2
## 任意道基改命：異化技效能小幅加強
const GAIMING_EFFICACY_BONUS := 0.08
## 凝練：額外效能
const NINGLIAN_EFFICACY_BONUS := 0.15
## 軍勢：施放基礎機率；擊殺額外機率
const JUNSHI_CAST_CHANCE := 0.20
const JUNSHI_KILL_BONUS := 0.30

## 吞刃（見 COMBAT_MATH）
const TUNREN_HEAL_TAKEN_MULT := 0.85
const TUNREN_SHIXIN_DEMON := 1
const TUNREN_YINXUE_RATIO := 0.20
const TUNREN_XUEZHAI_ATK_PER := 1
const TUNREN_XUEZHAI_CAP := 3
const TUNREN_XUEZHAI_TURNS := 2
const TUNREN_XUEZHAI_HIT_STACKS := 1
const TUNREN_XUEZHAI_KILL_STACKS := 2
const TUNREN_XUECHANG_RATIO := 0.40
const TUNREN_XUEBU_K := 0.50
const TUNREN_XUEBU_CAP := 1.50
const TUNREN_XUEYIN_TURNS := 2

## 厚土
const HOUTU_NINING_SPEED := 1
const HOUTU_NINING_TURNS := 2
const HOUTU_BENGQUAN_RANGE := 1
const HOUTU_PANJIAN_CAP := 3
const HOUTU_PANJIAN_TURNS := 4
const HOUTU_HUCENG_RATIO := 0.10
const HOUTU_HUCENG_TURNS := 2
const HOUTU_YANMU_DODGE := 0.15
const HOUTU_NIQIANG_RATIO := 0.06
const HOUTU_NIQIANG_TURNS := 2

## 苦汞
const KUGONG_NINI_DEMON := 1
const KUGONG_YINGJI_TURNS := 2
const KUGONG_XUMO_RATIO := 0.45
const KUGONG_CHENGDI_DEMON := 3
const KUGONG_ZHIDU_STACKS := 1
const KUGONG_XINIAN_DEMON := 2
const KUGONG_FENJI_CHANCE := 0.50

## 銳金改命（技能層）。天生體質被動見 apply_innate_passive。
const RUIJIN_NEGATIVE := "自損"
const RUIJIN_POSITIVES := {
	"attack": ["破甲", "軍勢", "凝練"],
	"defense": ["荊棘"],
	"heal": ["割脈"],
	"weaken": ["破甲"],
	"support": [],
}
const TUNREN_NEGATIVE := "噬心"
const TUNREN_POSITIVES := {
	"attack": ["飲血", "血債", "凝練"],
	"defense": ["血償"],
	"heal": ["血哺"],
	"weaken": ["血印"],
	"support": [],
}
const HOUTU_NEGATIVE := "泥濘"
const HOUTU_POSITIVES := {
	"attack": ["崩拳"],
	"defense": ["磐減", "護層", "凝練"],
	"heal": [],
	"weaken": ["掩目"],
	"support": ["泥牆"],
}
const KUGONG_NEGATIVE := "汞逆"
const KUGONG_POSITIVES := {
	"attack": [],
	"defense": [],
	"heal": ["盈劑", "續汞", "澄滴", "凝練"],
	"weaken": ["滯毒"],
	"support": ["洗念", "分劑"],
}

## 詞條說明（負面先讀）；數值為 P2 可讀預覽／戰鬥已接線者
const AFFIX_INFO := {
	"自損": {
		"kind": "neg",
		"summary": "施放該異化技能時，對自身造成少量傷害（與技能原有心魔代價並存、可疊加）",
		"numbers": "自身HP−%d／次施放" % RUIJIN_SELF_HP_COST,
		"flavor": "銳金入體，鋒芒回噬。每動一刀，先割自己一寸皮肉。",
	},
	"破甲": {
		"kind": "pos",
		"summary": "命中時削減目標防禦",
		"numbers": "目標防禦−1（2回合）",
		"flavor": "金氣如錐，專尋甲縫。被點中處，護體一時鬆散難合。",
	},
	"軍勢": {
		"kind": "pos",
		"summary": "施放時有機率再攻另一敵；擊殺時機率更高",
		"numbers": "施放%d%%；擊殺再＋%d%%（合計%d%%）追擊另一目標" % [
			int(JUNSHI_CAST_CHANCE * 100.0),
			int(JUNSHI_KILL_BONUS * 100.0),
			int((JUNSHI_CAST_CHANCE + JUNSHI_KILL_BONUS) * 100.0),
		],
		"flavor": "殺意未歇，刃勢已轉。血氣一開，旁敵亦難置身事外。",
	},
	"凝練": {
		"kind": "pos",
		"summary": "泛用強化傷害（疊在道基效能之上）",
		"numbers": "傷害倍率+%.2f" % NINGLIAN_EFFICACY_BONUS,
		"flavor": "雜念削盡，只留一縷銳意。出手更重，也更難收。",
	},
	"荊棘": {
		"kind": "pos",
		"summary": "受傷時反震敵人",
		"numbers": "受擊反傷≈攻擊力×0.30",
		"flavor": "以傷養鋒。誰先碰這層金芒，誰先被倒刺咬一口。",
	},
	"割脈": {
		"kind": "pos",
		"summary": "治療帶攻性副作用：目標獲「銳利」",
		"numbers": "目標攻擊+2（2回合）",
		"flavor": "不以温養，而以刀勢疏通。癒合處帶著殺氣，像剛開過的刃口。",
	},
	"噬心": {
		"kind": "neg",
		"summary": "異化技命中敵方時，撕開一名其他隊友的心防",
		"numbers": "隨機其他存活隊友心魔+%d" % TUNREN_SHIXIN_DEMON,
		"flavor": "刀認得血。血不一定是敵人的。",
	},
	"飲血": {
		"kind": "pos",
		"summary": "造成傷害的一部分回到自身氣血（不受吞刃受療懲罰）",
		"numbers": "傷害×%.0f%% 回血" % (TUNREN_YINXUE_RATIO * 100.0),
		"flavor": "刃口一熱，缺的那截從傷口補回來。",
	},
	"血債": {
		"kind": "pos",
		"summary": "攻擊後疊加短時攻勢；擊殺疊得更快",
		"numbers": "命中+%d層／擊殺+%d層；每層攻+%d；上限%d；%d回" % [
			TUNREN_XUEZHAI_HIT_STACKS, TUNREN_XUEZHAI_KILL_STACKS,
			TUNREN_XUEZHAI_ATK_PER, TUNREN_XUEZHAI_CAP, TUNREN_XUEZHAI_TURNS,
		],
		"flavor": "欠下的血要一刀一刀討回來。",
	},
	"血償": {
		"kind": "pos",
		"summary": "施放防技後，部分傷害延到下次自己行動開始才結算",
		"numbers": "受傷%d%%延遲；可致死" % int(TUNREN_XUECHANG_RATIO * 100.0),
		"flavor": "這一刀先記帳。帳在你睜眼時才討。",
	},
	"血哺": {
		"kind": "pos",
		"summary": "目標傷得越重，這口藥越濃；不加心魔",
		"numbers": "治療×(1+%.2f×已損％)，上限×%.2f" % [TUNREN_XUEBU_K, TUNREN_XUEBU_CAP],
		"flavor": "缺肉之處，藥才肯往裏鑽。",
	},
	"血印": {
		"kind": "pos",
		"summary": "命中留下易傷血印",
		"numbers": "易傷%d回" % TUNREN_XUEYIN_TURNS,
		"flavor": "印在肉上，下一刀更好找。",
	},
	"泥濘": {
		"kind": "neg",
		"summary": "施放該異化技能後，自身腳步發沉",
		"numbers": "速度−%d（%d回合）" % [HOUTU_NINING_SPEED, HOUTU_NINING_TURNS],
		"flavor": "土黏住靴底。扛得住，也走不快。",
	},
	"崩拳": {
		"kind": "pos",
		"summary": "不加傷；打得更遠，前方有空位則踏前一步",
		"numbers": "距離+%d；空位前移1格" % HOUTU_BENGQUAN_RANGE,
		"flavor": "拳未到，人已壓進一寸。",
	},
	"磐減": {
		"kind": "pos",
		"summary": "挨打時把痛疊成固防，有上限",
		"numbers": "受擊固防+1，上限%d，%d回" % [HOUTU_PANJIAN_CAP, HOUTU_PANJIAN_TURNS],
		"flavor": "打在土上的力，沉進骨頭裏。",
	},
	"護層": {
		"kind": "pos",
		"summary": "施放後給自己一層薄土盾",
		"numbers": "最大生命%d%%，%d回" % [int(HOUTU_HUCENG_RATIO * 100.0), HOUTU_HUCENG_TURNS],
		"flavor": "先讓土替你挨一下。",
	},
	"掩目": {
		"kind": "pos",
		"summary": "這一擊揚起的土讓目標更好閃開——僅該次檢定",
		"numbers": "該次閃避+%d%%" % int(HOUTU_YANMU_DODGE * 100.0),
		"flavor": "土進了眼。你這一拳，他側得更快。",
	},
	"泥牆": {
		"kind": "pos",
		"summary": "給一名友軍糊上更薄的土盾",
		"numbers": "目標最大生命%d%%，%d回" % [int(HOUTU_NIQIANG_RATIO * 100.0), HOUTU_NIQIANG_TURNS],
		"flavor": "牆是濕的，擋得了一陣。",
	},
	"汞逆": {
		"kind": "neg",
		"summary": "異化技後，洗不淨的汞倒灌回自己心口",
		"numbers": "自己心魔+%d" % KUGONG_NINI_DEMON,
		"flavor": "藥洗過念，渣仍沉在施術者身上。",
	},
	"盈劑": {
		"kind": "pos",
		"summary": "治療可溢出上限，溢出轉為短暫護層",
		"numbers": "溢額＝盾，%d回" % KUGONG_YINGJI_TURNS,
		"flavor": "藥滿則溢，結成一層苦殼。",
	},
	"續汞": {
		"kind": "pos",
		"summary": "目標下次行動開始，再吃一口低效殘藥",
		"numbers": "主療%d%%" % int(KUGONG_XUMO_RATIO * 100.0),
		"flavor": "汞未退盡，下一息還在燒。",
	},
	"澄滴": {
		"kind": "pos",
		"summary": "治療時額外澄一點心魔",
		"numbers": "目標心魔−%d" % KUGONG_CHENGDI_DEMON,
		"flavor": "苦裏帶一滴清。",
	},
	"滯毒": {
		"kind": "pos",
		"summary": "命中留下薄毒",
		"numbers": "毒+%d層" % KUGONG_ZHIDU_STACKS,
		"flavor": "針過處，滯而不散。",
	},
	"洗念": {
		"kind": "pos",
		"summary": "輔技洗去目標少許心魔",
		"numbers": "目標心魔−%d" % KUGONG_XINIAN_DEMON,
		"flavor": "不是治傷，是把妄念按回去。",
	},
	"分劑": {
		"kind": "pos",
		"summary": "有機會把藥力分到同欄另一友，效力減半",
		"numbers": "%d%%擴散，弱化複本" % int(KUGONG_FENJI_CHANCE * 100.0),
		"flavor": "一劑掰開，兩人各吞半口。",
	},
}

const TAG_LABELS := {
	"attack": "攻擊",
	"defense": "防禦",
	"heal": "治療",
	"weaken": "削弱",
	"support": "輔助",
}

## 祭壇詞條欄短標（攻→輔）
const TAG_SHORT := {
	"attack": "攻",
	"defense": "防",
	"heal": "治",
	"weaken": "弱",
	"support": "輔",
}

## 職業 → 天生道基池（均勻抽 1）
const DAO_POOLS := {
	Combatant.DAO_SWORD: [DAO_BASE_RUIJIN, DAO_BASE_LENGFENG, DAO_BASE_TUNREN],
	Combatant.DAO_BODY: [DAO_BASE_HOUTU],
	Combatant.DAO_ALCHEMY: [DAO_BASE_KUGONG],
}

var spirit_stones: int = 40
var dao_seeds: Array = [] ## [{quality: "常"|"劣"|"優"}]
var unlocked_dao_bases: Array = [] ## String ids
## [{base, from_name, from_id, duplicate}]
var dao_base_unlock_log: Array = []
var rumor: int = 0
var expedition_index: int = 0
var last_return_summary: String = ""

## roster entries: Dictionary（見 _seed_roster）
var roster: Array = []
## 紀念空位：奪基／殉隊／失踪後可見、不可編隊
## [{id, display_name, innate_dao_base, dao_path, expeditions, battles, fate, echo, is_anchor, anchor_key, origin_line}]
var memorial: Array = []
## [{kind, name, id, expedition_index, detail…}] 供日後章閘／殘頁
var heavy_blow_log: Array = []
## 本周目奪基成功次數（章硬閘預留；切片無章狀態時只累加）
var duoji_count_total: int = 0
## 祭壇殘頁：僅初次奪基／初次改命各跳一次（跨開關面板保留）
var seen_duoji_prologue: bool = false
var seen_gaiming_prologue: bool = false

## outbound: { member_ids: PackedStringArray, placements: {id: {col,row}} }
var outbound: Dictionary = {}
## inbound: party_carry 相容（含 __expedition__）＋ outcome
var inbound: Dictionary = {}

var _recruit_serial: int = 0
## 招賢棧待選：[{entry_preview fields…}]；確認前不進名冊、不扣費
var recruit_offers: Array = []
var recruit_seeks_used: int = 0 ## 本趟探索週期內已手動求訪次數（0..RECRUIT_SEEK_MAX）


func _ready() -> void:
	if roster.is_empty():
		reset_new_game()


## 編輯器／debug F5 用：跳過出征負傷，直接備妥改命圖鑑與資源。正式包無效。
func debug_prepare_altar_slice() -> Dictionary:
	if not OS.is_debug_build():
		return {"ok": false, "msg": "僅 debug 可用。"}
	var bases: PackedStringArray = PackedStringArray([
		DAO_BASE_RUIJIN, DAO_BASE_TUNREN, DAO_BASE_HOUTU, DAO_BASE_KUGONG,
	])
	for b in bases:
		if not unlocked_dao_bases.has(b):
			unlocked_dao_bases.append(b)
	spirit_stones = maxi(spirit_stones, 99)
	while dao_seeds.size() < 8:
		dao_seeds.append({"quality": "常", "from_base": "試玩"})
	_debug_ensure_wounded_material("dbg_tunren", "試刃", Combatant.DAO_SWORD, DAO_BASE_TUNREN)
	_debug_ensure_wounded_material("dbg_houtu", "試土", Combatant.DAO_BODY, DAO_BASE_HOUTU)
	_debug_ensure_wounded_material("dbg_kugong", "試汞", Combatant.DAO_ALCHEMY, DAO_BASE_KUGONG)
	return {
		"ok": true,
		"msg": "試玩捷徑：已解鎖銳金／吞刃／厚土／苦汞，並備妥靈石、道種與奪基材料。",
	}


func _debug_ensure_wounded_material(
	p_id: String,
	p_name: String,
	dao: String,
	base: String
) -> void:
	if roster_index(p_id) >= 0:
		var existing: Dictionary = find_roster(p_id)
		existing["severely_wounded"] = true
		existing["hp"] = 0
		roster[roster_index(p_id)] = existing
		return
	var e := _make_entry(
		p_id, p_name, dao, 0, 0,
		20, 4, 1, 0.15, 0.15, 1.6, 12, 20, base
	)
	e["severely_wounded"] = true
	e["hp"] = 0
	e["origin_line"] = "試玩材料。非正式名冊。"
	roster.append(e)


func reset_new_game() -> void:
	spirit_stones = 40
	dao_seeds = [{"quality": "常"}]
	unlocked_dao_bases = []
	dao_base_unlock_log = []
	rumor = 0
	expedition_index = 0
	recruit_offers = []
	recruit_seeks_used = 0
	last_return_summary = ""
	memorial.clear()
	heavy_blow_log.clear()
	duoji_count_total = 0
	seen_duoji_prologue = false
	seen_gaiming_prologue = false
	outbound.clear()
	inbound.clear()
	_recruit_serial = 0
	roster = _seed_roster()


func _seed_roster() -> Array:
	## 開局 stub：含可出戰三人＋一名重傷銳金劍修（奪基／藥廬測試）
	var qing := _make_entry(
		"ally_sword", "青煙", Combatant.DAO_SWORD, 1, 0,
		21, 5, 1, 0.22, 0.28, 1.85, 16, 18, DAO_BASE_RUIJIN
	)
	var wounded_rui := _make_entry(
		"ally_sword_wounded", "斷金", Combatant.DAO_SWORD, 0, 0,
		20, 5, 1, 0.2, 0.26, 2.0, 14, 72, DAO_BASE_RUIJIN
	)
	wounded_rui["severely_wounded"] = true
	wounded_rui["hp"] = 0
	wounded_rui["heart_demon"] = 88
	wounded_rui["plot_key"] = "duanjin"
	wounded_rui["is_anchor"] = true
	wounded_rui["anchor_key"] = "duanjin"
	wounded_rui["origin_line"] = "魔窟救回，與棄徒同住於鎮。"
	wounded_rui["expeditions"] = 0
	wounded_rui["battles"] = 1
	qing["origin_line"] = "棄徒。與你同鎮。"
	qing["expeditions"] = 0
	qing["battles"] = 0
	var moyuan := _make_entry(
		"ally_body", "墨淵", Combatant.DAO_BODY, 1, 2,
		30, 5, 2, 0.08, 0.1, 1.6, 10, 0, DAO_BASE_HOUTU
	)
	moyuan["origin_line"] = "體修棄子。少言。"
	var kukui := _make_entry(
		"ally_alchemy", "苦葵", Combatant.DAO_ALCHEMY, 0, 0,
		22, 4, 1, 0.12, 0.12, 1.5, 12, 10, DAO_BASE_KUGONG
	)
	kukui["origin_line"] = "藥修流浪至此。"
	var shuangqi := _make_entry(
		"ally_sword_b", "霜棄", Combatant.DAO_SWORD, 0, 0,
		20, 5, 1, 0.2, 0.26, 1.85, 15, 8, DAO_BASE_LENGFENG
	)
	shuangqi["origin_line"] = "劍修寄居。冷鋒在身。"
	var liebei := _make_entry(
		"ally_body_b", "裂碑", Combatant.DAO_BODY, 0, 2,
		28, 4, 2, 0.06, 0.08, 1.55, 9, 5, DAO_BASE_HOUTU
	)
	liebei["origin_line"] = "斷碑旁收留的寄居者。"
	var tun := _make_entry(
		"ally_sword_c", "吞鋒", Combatant.DAO_SWORD, 0, 2,
		20, 4, 1, 0.2, 0.24, 1.8, 14, 12, DAO_BASE_TUNREN
	)
	tun["origin_line"] = "劍修棄徒。刃口常帶自己人的味道。"
	return [qing, moyuan, kukui, shuangqi, liebei, wounded_rui, tun]


func dao_pool_for_path(dao_path: String) -> Array:
	return DAO_POOLS.get(dao_path, [DAO_BASE_RUIJIN]) as Array


func roll_innate_dao_base(dao_path: String) -> String:
	var pool: Array = dao_pool_for_path(dao_path)
	if pool.is_empty():
		return DAO_BASE_RUIJIN
	return str(pool[randi() % pool.size()])


func has_gaiming_table(dao_base: String) -> bool:
	return (
		dao_base == DAO_BASE_RUIJIN
		or dao_base == DAO_BASE_TUNREN
		or dao_base == DAO_BASE_HOUTU
		or dao_base == DAO_BASE_KUGONG
	)


func gaiming_negative(dao_base: String) -> String:
	match dao_base:
		DAO_BASE_RUIJIN:
			return RUIJIN_NEGATIVE
		DAO_BASE_TUNREN:
			return TUNREN_NEGATIVE
		DAO_BASE_HOUTU:
			return HOUTU_NEGATIVE
		DAO_BASE_KUGONG:
			return KUGONG_NEGATIVE
		_:
			return ""


func gaiming_positives(dao_base: String, tag_key: String) -> Array:
	match dao_base:
		DAO_BASE_RUIJIN:
			return RUIJIN_POSITIVES.get(tag_key, []) as Array
		DAO_BASE_TUNREN:
			return TUNREN_POSITIVES.get(tag_key, []) as Array
		DAO_BASE_HOUTU:
			return HOUTU_POSITIVES.get(tag_key, []) as Array
		DAO_BASE_KUGONG:
			return KUGONG_POSITIVES.get(tag_key, []) as Array
		_:
			return []


## 天生體質微調（DUOJI §2.2）；成長偏置未做升級前不生效。
func apply_innate_passive(entry: Dictionary) -> Dictionary:
	var base := str(entry.get("innate_dao_base", ""))
	match base:
		DAO_BASE_RUIJIN:
			entry["attack_power"] = int(entry.get("attack_power", 1)) + 1
			entry["max_hp"] = maxi(1, int(entry.get("max_hp", 1)) - 2)
			entry["hp"] = mini(int(entry.get("hp", entry["max_hp"])), int(entry["max_hp"]))
		DAO_BASE_LENGFENG:
			entry["crit_chance"] = clampf(float(entry.get("crit_chance", 0.1)) + 0.03, 0.0, 0.95)
			entry["max_hp"] = maxi(1, int(entry.get("max_hp", 1)) - 1)
			entry["hp"] = mini(int(entry.get("hp", entry["max_hp"])), int(entry["max_hp"]))
		DAO_BASE_TUNREN:
			entry["attack_power"] = int(entry.get("attack_power", 1)) + 1
			entry["heal_taken_mult"] = TUNREN_HEAL_TAKEN_MULT
		DAO_BASE_HOUTU:
			entry["max_hp"] = int(entry.get("max_hp", 1)) + 2
			entry["hp"] = int(entry["max_hp"])
			entry["speed"] = maxi(1, int(entry.get("speed", 10)) - 1)
		DAO_BASE_KUGONG:
			entry["heart_demon"] = maxi(0, int(entry.get("heart_demon", 0)) - 2)
			entry["max_hp"] = maxi(1, int(entry.get("max_hp", 1)) - 1)
			entry["hp"] = mini(int(entry.get("hp", entry["max_hp"])), int(entry["max_hp"]))
	return entry


## 名冊著色用：道基對基礎屬性的加減（鍵＝面板欄位名）。
func innate_passive_deltas(base: String) -> Dictionary:
	match base:
		DAO_BASE_RUIJIN:
			return {"attack_power": 1, "max_hp": -2}
		DAO_BASE_LENGFENG:
			return {"crit_chance": 0.03, "max_hp": -1}
		DAO_BASE_TUNREN:
			return {"attack_power": 1, "heal_taken_mult": TUNREN_HEAL_TAKEN_MULT}
		DAO_BASE_HOUTU:
			return {"max_hp": 2, "speed": -1}
		DAO_BASE_KUGONG:
			return {"heart_demon": -2, "max_hp": -1}
		_:
			return {}


func dao_path_of_base(base: String) -> String:
	for path in DAO_POOLS.keys():
		var pool: Array = DAO_POOLS[path] as Array
		if base in pool:
			return str(path)
	return ""


## 名冊／招賢用：天生道基被動說明（體質層，非改命詞條）
## growth＝升級偏置文案（數字未開表前只寫方向；見 GROWTH §2.2）
func innate_passive_info(base: String) -> Dictionary:
	match base:
		DAO_BASE_RUIJIN:
			return {
				"title": "銳金·鋒利體",
				"summary": "攻勢略銳，體魄略薄。",
				"numbers": "攻擊+1 · 最大生命−2",
				"growth": "成長偏置：攻略↑ · 生命略↓（升級表未開）",
			}
		DAO_BASE_LENGFENG:
			return {
				"title": "冷鋒·薄命",
				"summary": "殺機更準，血氣更薄。",
				"numbers": "會心+3% · 最大生命−1",
				"growth": "成長偏置：會心略↑ · 生命略↓（升級表未開）",
			}
		DAO_BASE_TUNREN:
			return {
				"title": "吞刃·噬血",
				"summary": "刀認血路；受療差，靠飲血續命。",
				"numbers": "攻擊+1 · 戰鬥內受療×%.2f" % TUNREN_HEAL_TAKEN_MULT,
				"growth": "成長偏置：攻略↑ · 受療略↓（升級表未開）",
			}
		DAO_BASE_HOUTU:
			return {
				"title": "厚土·沉根",
				"summary": "根深難撼，身形偏沉。",
				"numbers": "最大生命+2 · 速度−1",
				"growth": "成長偏置：生命略↑ · 速度略↓（升級表未開）",
			}
		DAO_BASE_KUGONG:
			return {
				"title": "苦汞·清心",
				"summary": "藥氣洗念，心魔略減。",
				"numbers": "心魔−2（生成時） · 最大生命−1",
				"growth": "成長偏置：心魔抗性略穩 · 生命略↓（升級表未開）",
			}
		_:
			return {
				"title": "未知道基",
				"summary": "此基尚未記述。",
				"numbers": "—",
				"growth": "成長偏置：—",
			}


func _make_entry(
	p_id: String,
	p_name: String,
	dao: String,
	col: int,
	row: int,
	max_hp: int,
	atk: int,
	defense: int,
	dodge: float,
	crit: float,
	crit_m: float,
	speed: int,
	xinmo: int,
	innate_dao_base: String = ""
) -> Dictionary:
	var innate := innate_dao_base
	if innate == "":
		innate = roll_innate_dao_base(dao)
	var entry := {
		"id": p_id,
		"display_name": p_name,
		"dao_path": dao,
		"innate_dao_base": innate,
		"col": col,
		"row": row,
		"max_hp": max_hp,
		"hp": max_hp,
		"heart_demon": xinmo,
		"max_heart_demon": 100,
		"attack_power": atk,
		"defense": defense,
		"dodge_chance": dodge,
		"crit_chance": crit,
		"crit_multiplier": crit_m,
		"speed": speed,
		"heal_taken_mult": 1.0,
		"severely_wounded": false,
		"possessed_return": false,
		"skill_alterations": {}, ## skill_id -> {dao_base, negative, positive, source_name, source_id}
		"expeditions": 0,
		"battles": 0,
		"origin": "",
		"origin_line": "",
		"plot_key": "",
		"is_anchor": false,
		"anchor_key": "",
	}
	return apply_innate_passive(entry)


func is_anchor_entry(e: Dictionary) -> bool:
	return bool(e.get("is_anchor", false)) or str(e.get("anchor_key", "")) != ""


func anchor_key_of(e: Dictionary) -> String:
	var k := str(e.get("anchor_key", ""))
	if k != "":
		return k
	if str(e.get("plot_key", "")) != "":
		return str(e.get("plot_key", ""))
	return ""


## 圖鑑某基最近一次奪基來源名（改命具名遺產）
func source_for_dao_base(dao_base: String) -> Dictionary:
	var found := {}
	for row_v in dao_base_unlock_log:
		if not (row_v is Dictionary):
			continue
		var row: Dictionary = row_v
		if str(row.get("base", "")) == dao_base:
			found = row
	return found


func _memorial_echo_for_fate(fate: String, name_s: String) -> String:
	match fate:
		"duoji":
			return "鎮上私語：%s 已不在寄居之列。" % name_s
		"voluntary":
			return "有人說 %s 是自己走的。" % name_s
		"sacrifice":
			return "有人不敢提 %s 的名字。" % name_s
		"wipe":
			return "秘境之後，再沒人見過 %s。" % name_s
		_:
			return "%s 的名字留在空位上。" % name_s


func push_memorial_from_entry(e: Dictionary, fate: String, echo: String = "") -> void:
	var name_s := str(e.get("display_name", e.get("id", "?")))
	var item := {
		"id": str(e.get("id", "")),
		"display_name": name_s,
		"innate_dao_base": str(e.get("innate_dao_base", "")),
		"dao_path": str(e.get("dao_path", "")),
		"expeditions": int(e.get("expeditions", 0)),
		"battles": int(e.get("battles", 0)),
		"fate": fate,
		"echo": echo if echo != "" else _memorial_echo_for_fate(fate, name_s),
		"is_anchor": is_anchor_entry(e),
		"anchor_key": anchor_key_of(e),
		"origin_line": str(e.get("origin_line", e.get("origin", ""))),
	}
	memorial.append(item)


func push_memorial_from_snap(snap: Dictionary, fate: String) -> void:
	push_memorial_from_entry(snap, fate)


func log_heavy_blow(kind: String, name_s: String, id_s: String, detail: Dictionary = {}) -> void:
	var row := {
		"kind": kind,
		"name": name_s,
		"id": id_s,
		"expedition_index": expedition_index,
	}
	for k in detail:
		row[k] = detail[k]
	heavy_blow_log.append(row)


func fate_label(fate: String) -> String:
	match fate:
		"duoji":
			return "奪基"
		"voluntary":
			return "自願殉隊"
		"sacrifice":
			return "獻祭"
		"wipe":
			return "失踪"
		_:
			return fate


func find_memorial(id: String) -> Dictionary:
	for e in memorial:
		if e is Dictionary and str(e.get("id", "")) == id:
			return e
	return {}


func find_roster(id: String) -> Dictionary:
	for e in roster:
		if e is Dictionary and str(e.get("id", "")) == id:
			return e
	return {}


func roster_index(id: String) -> int:
	for i in roster.size():
		var e: Variant = roster[i]
		if e is Dictionary and str(e.get("id", "")) == id:
			return i
	return -1


func is_dao_unlocked(base_id: String) -> bool:
	return unlocked_dao_bases.has(base_id)


func can_depart(member: Dictionary) -> bool:
	if member.is_empty():
		return false
	if bool(member.get("severely_wounded", false)):
		return false
	if bool(member.get("possessed_return", false)):
		return false
	return int(member.get("hp", 0)) > 0


func list_departable() -> Array:
	var out: Array = []
	for e in roster:
		if e is Dictionary and can_depart(e):
			out.append(e)
	return out


func list_wounded() -> Array:
	var out: Array = []
	for e in roster:
		if e is Dictionary and bool(e.get("severely_wounded", false)):
			out.append(e)
	return out


func list_possessed_return() -> Array:
	var out: Array = []
	for e in roster:
		if e is Dictionary and bool(e.get("possessed_return", false)):
			out.append(e)
	return out


func list_duoji_candidates() -> Array:
	var out: Array = []
	for e in roster:
		if e is Dictionary and (
			bool(e.get("severely_wounded", false))
			or bool(e.get("possessed_return", false))
		):
			out.append(e)
	return out


func heal_cost() -> int:
	return HEAL_COST_STONES


func try_heal(id: String) -> Dictionary:
	var idx := roster_index(id)
	if idx < 0:
		return {"ok": false, "msg": "名冊無此人。"}
	var e: Dictionary = roster[idx]
	if not bool(e.get("severely_wounded", false)):
		return {"ok": false, "msg": "並非重傷，藥廬無須動手。"}
	var cost := heal_cost()
	if spirit_stones < cost:
		return {"ok": false, "msg": "靈石不足（需 %d）。" % cost}
	spirit_stones -= cost
	e["severely_wounded"] = false
	var max_hp: int = int(e.get("max_hp", 1))
	e["hp"] = maxi(1, int(ceil(float(max_hp) * HEAL_HP_RATIO)))
	# 心魔不清零
	roster[idx] = e
	return {"ok": true, "msg": "%s 勉力接骨。傷好了，心魔仍在。" % str(e.get("display_name", ""))}


func recruit_cost() -> int:
	return RECRUIT_BASE_COST + rumor * 3


## 名冊不足四人時招入免費，避免全滅後卡死。
func recruit_confirm_cost() -> int:
	if roster.size() < DEPART_MAX_MEMBERS:
		return 0
	return recruit_cost()


func can_recruit() -> bool:
	if rumor >= 8:
		return false
	var cost := recruit_confirm_cost()
	return cost <= 0 or spirit_stones >= cost


func clear_recruit_offers() -> void:
	recruit_offers = []


## 流言三級（顯示名）；門檻與招入封鎖仍用數值
func rumor_tier() -> int:
	if rumor >= 6:
		return 2
	if rumor >= 3:
		return 1
	return 0


func rumor_tier_name() -> String:
	match rumor_tier():
		2:
			return "覆舟"
		1:
			return "浪涌"
		_:
			return "潮平"


func rumor_tier_tooltip() -> String:
	return (
		"流言反映鎮上對棄徒／秘境的忌諱。\n"
		+ "· 潮平（0–2）：招入價近乎底價。\n"
		+ "· 浪涌（3–5）：招入價隨流言抬升。\n"
		+ "· 覆舟（6+）：價更高；達 8 時無人再願入棧。\n"
		+ "奪基、強逼獻祭、全滅等會推高流言。"
	)


func rumor_status_text() -> String:
	return "%d — %s" % [rumor, rumor_tier_name()]


## 招賢棧氛圍旁白（只作上方一句，勿再貼到詳情）
func recruit_rumor_blurb() -> String:
	match rumor_tier():
		2:
			if rumor >= 8:
				return "流言漫過屋簷。門栓生鏽，再無願入棧者——"
			return "鎮口像被水淹過。散修只遠遠看一眼棧匾，便繞道走了。"
		1:
			return "風聲咬人：秘境裡去的人，回來的總少幾個。求訪仍有人應，卻不肯久留。"
		_:
			return "鎮口還算平靜。偶有散修路過，求一口熱粥，也願聽一聽秘境的價。"


func _recruit_name_pool(dao: String) -> Array:
	match dao:
		Combatant.DAO_BODY:
			return ["沉石", "鐵棄", "殘碑", "裂岡"]
		Combatant.DAO_ALCHEMY:
			return ["苦藤", "灰丹", "薄霧", "汞棄"]
		_:
			return ["斷柳", "冷砂", "夜刃", "霜棄"]


func _all_innate_pairs() -> Array:
	## [{dao_path, innate_dao_base}, …] 由職業池展開
	var out: Array = []
	for dao_path in DAO_POOLS.keys():
		for base in DAO_POOLS[dao_path]:
			out.append({"dao_path": str(dao_path), "innate_dao_base": str(base)})
	return out


func _make_recruit_candidate(dao: String, innate: String) -> Dictionary:
	_recruit_serial += 1
	var names: Array = _recruit_name_pool(dao)
	var nm: String = str(names[(_recruit_serial - 1) % names.size()])
	var stats := _default_stats_for_dao(dao)
	var entry := _make_entry(
		"recruit_%d" % _recruit_serial,
		nm,
		dao,
		0,
		0,
		int(stats["max_hp"]),
		int(stats["attack_power"]),
		int(stats["defense"]),
		float(stats["dodge_chance"]),
		float(stats["crit_chance"]),
		float(stats["crit_multiplier"]),
		int(stats["speed"]),
		int(stats["heart_demon"]),
		innate
	)
	entry["origin"] = "recruit"
	entry["origin_line"] = "求訪那日進棧，簽下名冊。"
	entry["expeditions"] = 0
	entry["battles"] = 0
	return entry


## 抽池；不扣費、不計入手動求訪次數。
func _roll_recruit_pool() -> Dictionary:
	if rumor >= 8:
		return {"ok": false, "msg": "流言太重，無人願來。", "offers": []}
	var pairs: Array = _all_innate_pairs()
	pairs.shuffle()
	## 先盡量各抽不同道基；池不夠再允許重複基
	var chosen_bases: Dictionary = {}
	var picked: Array = []
	for p in pairs:
		if picked.size() >= RECRUIT_OFFER_COUNT:
			break
		var base := str(p["innate_dao_base"])
		if chosen_bases.has(base):
			continue
		chosen_bases[base] = true
		picked.append(p)
	var guard := 0
	while picked.size() < RECRUIT_OFFER_COUNT and guard < 24:
		guard += 1
		var p2: Dictionary = pairs[randi() % pairs.size()] if not pairs.is_empty() else {
			"dao_path": Combatant.DAO_SWORD, "innate_dao_base": DAO_BASE_RUIJIN,
		}
		picked.append(p2)
	recruit_offers = []
	for p3 in picked:
		recruit_offers.append(
			_make_recruit_candidate(str(p3["dao_path"]), str(p3["innate_dao_base"]))
		)
	var bits: PackedStringArray = PackedStringArray()
	for e in recruit_offers:
		bits.append(
			"%s（%s·%s）" % [
				str(e.get("display_name", "")),
				str(e.get("dao_path", "")),
				str(e.get("innate_dao_base", "")),
			]
		)
	var conf_cost := recruit_confirm_cost()
	var cost_note := "招入免費（隊伍未滿四人）" if conf_cost <= 0 else "招入耗靈石 %d" % conf_cost
	return {
		"ok": true,
		## 短訊：不含氛圍旁白（旁白只在招賢棧上方）
		"msg": "來了 %d 人待命：%s。%s。" % [
			recruit_offers.size(), "、".join(bits), cost_note,
		],
		"offers": recruit_offers.duplicate(true),
	}


func next_recruit_seek_cost() -> int:
	if recruit_seeks_used >= RECRUIT_SEEK_MAX:
		return -1
	var idx := clampi(recruit_seeks_used, 0, RECRUIT_SEEK_COSTS.size() - 1)
	return int(RECRUIT_SEEK_COSTS[idx])


func recruit_seek_remaining() -> int:
	return maxi(0, RECRUIT_SEEK_MAX - recruit_seeks_used)


## 手動求訪（＝刷新候選）：本趟最多三次，費用 6／12／18。
func seek_recruit() -> Dictionary:
	if rumor >= 8:
		return {"ok": false, "msg": "流言太重，無人願來。", "offers": []}
	if recruit_seeks_used >= RECRUIT_SEEK_MAX:
		return {
			"ok": false,
			"msg": "已無新人到訪。須待下次探索歸來，棧口才會再動。",
			"offers": recruit_offers.duplicate(true),
			"exhausted": true,
		}
	var cost := next_recruit_seek_cost()
	if cost < 0:
		return {
			"ok": false,
			"msg": "已無新人到訪。須待下次探索歸來，棧口才會再動。",
			"offers": recruit_offers.duplicate(true),
			"exhausted": true,
		}
	if cost > 0 and spirit_stones < cost:
		return {
			"ok": false,
			"msg": "靈石不足（求訪需 %d）。" % cost,
			"offers": recruit_offers.duplicate(true),
		}
	if cost > 0:
		spirit_stones -= cost
	var rolled: Dictionary = _roll_recruit_pool()
	if not bool(rolled.get("ok", false)):
		if cost > 0:
			spirit_stones += cost
		return rolled
	recruit_seeks_used += 1
	rolled["msg"] = "耗靈石 %d 求訪。\n%s" % [cost, str(rolled.get("msg", ""))]
	rolled["seek_cost"] = cost
	rolled["seeks_used"] = recruit_seeks_used
	rolled["seeks_left"] = recruit_seek_remaining()
	return rolled


## 相容舊呼叫：手動求訪
func roll_recruit_offers() -> Dictionary:
	return seek_recruit()


## 舊刷新入口併入求訪
func refresh_recruit_offers() -> Dictionary:
	return seek_recruit()


## 探索回城：重置手動次數，並免費自動求訪一次（必出三人）。
func auto_recruit_visit_after_return() -> Dictionary:
	recruit_seeks_used = 0
	var rolled: Dictionary = _roll_recruit_pool()
	if bool(rolled.get("ok", false)):
		rolled["msg"] = "回城自動求訪。\n%s" % str(rolled.get("msg", ""))
		rolled["auto"] = true
	return rolled


## 確認招入：扣費寫入名冊；其餘候選保留（可連續招）。
func confirm_recruit(offer_index: int) -> Dictionary:
	if rumor >= 8:
		return {"ok": false, "msg": "流言太重，無人願來。"}
	if offer_index < 0 or offer_index >= recruit_offers.size():
		return {"ok": false, "msg": "請先求訪並選擇一位候選。"}
	var cost := recruit_confirm_cost()
	if cost > 0 and spirit_stones < cost:
		return {"ok": false, "msg": "靈石不足（需 %d）。" % cost}
	var entry: Dictionary = (recruit_offers[offer_index] as Dictionary).duplicate(true)
	if cost > 0:
		spirit_stones -= cost
	roster.append(entry)
	recruit_offers.remove_at(offer_index)
	var innate := str(entry.get("innate_dao_base", ""))
	var nm := str(entry.get("display_name", ""))
	var dao := str(entry.get("dao_path", ""))
	var remain := recruit_offers.size()
	var cost_msg := "未耗靈石（隊伍未滿四人）。" if cost <= 0 else "耗靈石 %d。" % cost
	var remain_msg := "棧中尚餘 %d 人可招。" % remain if remain > 0 else "本批候選已盡。"
	return {
		"ok": true,
		"msg": "招得散修「%s」（%s·天生%s）。%s%s" % [nm, dao, innate, cost_msg, remain_msg],
		"entry": entry,
		"remaining": remain,
	}


## 相容舊測試／快捷：求訪後自動招入第一人（仍走選人規則）。
func try_recruit() -> Dictionary:
	var rolled: Dictionary = roll_recruit_offers()
	if not bool(rolled.get("ok", false)):
		return rolled
	return confirm_recruit(0)


func _default_stats_for_dao(dao: String) -> Dictionary:
	match dao:
		Combatant.DAO_BODY:
			return {
				"max_hp": 28, "attack_power": 4, "defense": 2,
				"dodge_chance": 0.07, "crit_chance": 0.09, "crit_multiplier": 1.55,
				"speed": 9, "heart_demon": 6,
			}
		Combatant.DAO_ALCHEMY:
			return {
				"max_hp": 20, "attack_power": 4, "defense": 1,
				"dodge_chance": 0.11, "crit_chance": 0.11, "crit_multiplier": 1.5,
				"speed": 11, "heart_demon": 12,
			}
		_:
			return {
				"max_hp": 20, "attack_power": 5, "defense": 1,
				"dodge_chance": 0.2, "crit_chance": 0.25, "crit_multiplier": 2.0,
				"speed": 14, "heart_demon": 10,
			}


func pack_outbound(
	member_ids: Array,
	placements: Dictionary,
	carried_items: Array = []
) -> Dictionary:
	if member_ids.is_empty():
		return {"ok": false, "msg": "至少選一人出征。"}
	if member_ids.size() > DEPART_MAX_MEMBERS:
		return {"ok": false, "msg": "出征至多 %d 人。" % DEPART_MAX_MEMBERS}
	var members: Array = []
	var used_slots: Dictionary = {}
	for mid in member_ids:
		var e := find_roster(str(mid))
		if e.is_empty():
			return {"ok": false, "msg": "名冊缺席：%s" % str(mid)}
		if not can_depart(e):
			return {"ok": false, "msg": "%s 不可出征。" % str(e.get("display_name", mid))}
		var place: Dictionary = placements.get(str(mid), {}) as Dictionary
		var col := int(place.get("col", e.get("col", 0)))
		var row := int(place.get("row", e.get("row", 0)))
		if col < 0 or col > 1 or row < 0 or row > 2:
			return {"ok": false, "msg": "站位超出我方半場。"}
		var slot_key := "%d,%d" % [col, row]
		if used_slots.has(slot_key):
			return {"ok": false, "msg": "站位重疊，請重新安排。"}
		used_slots[slot_key] = true
		var packed: Dictionary = e.duplicate(true)
		packed["col"] = col
		packed["row"] = row
		members.append(packed)
	outbound = {
		"member_ids": member_ids.duplicate(),
		"members": members,
		"carried_items": carried_items.duplicate(),
		"expedition_index": expedition_index,
	}
	inbound.clear()
	return {"ok": true, "msg": "已編隊，啟程。"}


func begin_expedition_scene() -> void:
	get_tree().change_scene_to_file("res://scenes/battle.tscn")


func has_outbound() -> bool:
	return not outbound.is_empty() and outbound.get("members", []) is Array and not (outbound["members"] as Array).is_empty()


## 戰鬥結束後寫入；outcome: "clear" | "fail"
func write_inbound(party_carry: Dictionary, outcome: String, spirit_stones_run: int) -> void:
	inbound = {
		"party_carry": party_carry.duplicate(true),
		"outcome": outcome,
		"spirit_stones_run": spirit_stones_run,
	}


func apply_inbound_and_clear_outbound() -> Dictionary:
	if inbound.is_empty():
		return {"ok": false, "msg": "無回程資料。"}
	var carry: Dictionary = inbound.get("party_carry", {}) as Dictionary
	var outcome: String = str(inbound.get("outcome", "fail"))
	var stones_run: int = int(inbound.get("spirit_stones_run", 0))
	var lines: PackedStringArray = PackedStringArray()

	if outcome == "clear" and stones_run > 0:
		spirit_stones += stones_run
		lines.append("入帳靈石 +%d（庫存 %d）。" % [stones_run, spirit_stones])
	elif outcome != "clear":
		lines.append("此趟失手，靈石未入帳。")

	var departed_ids: Array = outbound.get("member_ids", []) as Array

	## 全滅／敗歸：出征者移出名冊（不進藥廬）；一次流言回聲
	if outcome != "clear":
		var lost_names: PackedStringArray = PackedStringArray()
		## 先處理本趟已獻祭（名冊可能已在，或僅在 carry）
		for mid_v in departed_ids:
			var mid := str(mid_v)
			var snap: Variant = carry.get(mid, null)
			var idx := roster_index(mid)
			if snap is Dictionary and bool((snap as Dictionary).get("sacrificed", false)):
				var name_s := str((snap as Dictionary).get("display_name", mid))
				var voluntary := bool((snap as Dictionary).get("voluntary", false))
				var fate_s := "voluntary" if voluntary else "sacrifice"
				var mem_src: Dictionary = snap as Dictionary
				if idx >= 0:
					mem_src = roster[idx]
					roster.remove_at(idx)
				push_memorial_from_entry(mem_src, fate_s)
				if voluntary:
					log_heavy_blow("voluntary", name_s, mid, {"arc": true})
					lost_names.append("%s（自願殉隊）" % name_s)
				else:
					log_heavy_blow("sacrifice", name_s, mid, {})
					lost_names.append("%s（獻祭）" % name_s)
				continue
			if idx < 0:
				continue
			var e_lost: Dictionary = roster[idx]
			lost_names.append(str(e_lost.get("display_name", mid)))
			push_memorial_from_entry(e_lost, "wipe")
			log_heavy_blow("wipe", str(e_lost.get("display_name", mid)), mid, {})
			roster.remove_at(idx)
		if not lost_names.is_empty():
			rumor += 1
			lines.append("秘境全滅。失踪／敗亡：%s。" % "、".join(lost_names))
			lines.append("鎮上私語四起：這批棄子再沒回來。流言 +1（現 %d）。" % rumor)
		else:
			lines.append("秘境失手，無人可歸。")
		expedition_index += 1
		outbound.clear()
		inbound.clear()
		var visit_fail: Dictionary = auto_recruit_visit_after_return()
		if bool(visit_fail.get("ok", false)) and not bool(visit_fail.get("skipped", false)):
			lines.append("回城自動求訪：%s" % str(visit_fail.get("msg", "")).split("\n")[0])
		elif not bool(visit_fail.get("ok", true)):
			lines.append("回城求訪無果：%s" % str(visit_fail.get("msg", "")))
		last_return_summary = "\n".join(lines)
		return {"ok": true, "msg": last_return_summary, "lines": lines, "outcome": "fail"}

	## 通關歸來
	for mid_v in departed_ids:
		var mid := str(mid_v)
		var snap: Variant = carry.get(mid, null)
		var idx := roster_index(mid)
		if idx < 0:
			continue
		if snap == null or not (snap is Dictionary):
			## 通關卻無快照：保守視為生還、不強制重傷
			lines.append("%s：歸途記錄缺失，暫作尚可行動。" % str(roster[idx].get("display_name", mid)))
			continue
		var s: Dictionary = snap
		if bool(s.get("sacrificed", false)):
			var name_s := str(s.get("display_name", mid))
			var voluntary := bool(s.get("voluntary", false))
			var fate_s := "voluntary" if voluntary else "sacrifice"
			var e_sac: Dictionary = roster[idx]
			push_memorial_from_entry(e_sac, fate_s)
			roster.remove_at(idx)
			if voluntary:
				log_heavy_blow("voluntary", name_s, mid, {"arc": true})
				lines.append("%s 自願殉隊，移出名冊（無流言）。" % name_s)
			else:
				rumor += 1
				log_heavy_blow("sacrifice", name_s, mid, {})
				lines.append("%s 被獻祭，移出名冊。流言 +1（現 %d）。" % [name_s, rumor])
			continue
		var e: Dictionary = roster[idx]
		e["hp"] = int(s.get("hp", e.get("hp", 0)))
		e["max_hp"] = int(s.get("max_hp", e.get("max_hp", 1)))
		e["heart_demon"] = int(s.get("heart_demon", e.get("heart_demon", 0)))
		e["max_heart_demon"] = int(s.get("max_heart_demon", e.get("max_heart_demon", 100)))
		e["attack_power"] = int(s.get("attack_power", e.get("attack_power", 1)))
		e["defense"] = int(s.get("defense", e.get("defense", 0)))
		e["speed"] = int(s.get("speed", e.get("speed", 10)))
		e["crit_chance"] = float(s.get("crit_chance", e.get("crit_chance", 0.1)))
		## 重傷＝趟末仍倒（非「曾倒下」）
		var still_down := bool(s.get("was_dead", false)) or int(e.get("hp", 0)) <= 0
		e["severely_wounded"] = still_down
		if still_down:
			e["hp"] = 0
		## 鎮魔窟＝當下仍入魔（曾入魔已壓下者不進窟）
		e["possessed_return"] = bool(s.get("possessed", false))
		## 落墨用：通關生還計一次出征／一場
		e["expeditions"] = int(e.get("expeditions", 0)) + 1
		e["battles"] = int(e.get("battles", 0)) + 1
		roster[idx] = e
		var tags: PackedStringArray = PackedStringArray()
		if e["severely_wounded"]:
			tags.append("重傷→藥廬")
		if e["possessed_return"]:
			tags.append("入魔歸來→鎮魔窟")
		if tags.is_empty():
			tags.append("尚可行動")
		## 可讀：曾入魔但已壓下
		if bool(s.get("ever_possessed_this_trip", false)) and not e["possessed_return"]:
			tags.append("本趟曾入魔（已壓下）")
		lines.append("%s：%s。" % [str(e.get("display_name", mid)), "、".join(tags)])

	expedition_index += 1
	outbound.clear()
	inbound.clear()
	var visit_ok: Dictionary = auto_recruit_visit_after_return()
	if bool(visit_ok.get("ok", false)) and not bool(visit_ok.get("skipped", false)):
		lines.append("回城自動求訪：%s" % str(visit_ok.get("msg", "")).split("\n")[0])
	elif not bool(visit_ok.get("ok", true)):
		lines.append("回城求訪無果：%s" % str(visit_ok.get("msg", "")))
	last_return_summary = "\n".join(lines)
	return {"ok": true, "msg": last_return_summary, "lines": lines, "outcome": "clear"}


func _seed_quality_rank(q: String) -> int:
	match q:
		"優":
			return 2
		"常":
			return 1
		_:
			return 0


func _seed_quality_from_rank(r: int) -> String:
	match clampi(r, 0, 2):
		2:
			return "優"
		1:
			return "常"
		_:
			return "劣"


func try_duoji(victim_id: String) -> Dictionary:
	var idx := roster_index(victim_id)
	if idx < 0:
		return {"ok": false, "msg": "找不到材料。"}
	var e: Dictionary = roster[idx]
	if not (
		bool(e.get("severely_wounded", false))
		or bool(e.get("possessed_return", false))
	):
		return {"ok": false, "msg": "須是重傷或入魔歸來者。"}
	var name_v := str(e.get("display_name", victim_id))
	var innate := str(e.get("innate_dao_base", ""))
	if innate == "":
		innate = roll_innate_dao_base(str(e.get("dao_path", Combatant.DAO_SWORD)))
	push_memorial_from_entry(e, "duoji")
	roster.remove_at(idx)
	rumor += 1
	duoji_count_total += 1
	var quality := "常"
	if bool(e.get("possessed_return", false)) and bool(e.get("severely_wounded", false)):
		quality = "優"
	elif bool(e.get("possessed_return", false)):
		quality = "常"
	else:
		quality = "劣"
	var unlocked_now := false
	var duplicate := is_dao_unlocked(innate)
	if duplicate:
		## 重複基：道種品質降一檔（DUOJI §3.2／§3.3）
		quality = _seed_quality_from_rank(_seed_quality_rank(quality) - 1)
	else:
		unlocked_dao_bases.append(innate)
		unlocked_now = true
	dao_seeds.append({"quality": quality, "from_base": innate})
	dao_base_unlock_log.append({
		"base": innate,
		"from_name": name_v,
		"from_id": victim_id,
		"duplicate": duplicate,
	})
	log_heavy_blow("duoji", name_v, victim_id, {
		"dao_base": innate,
		"duplicate": duplicate,
		"unlocked": unlocked_now,
	})
	var msg := "奪基·%s（天生「%s」）。得道種（%s）。流言 +1（現 %d）。" % [
		name_v, innate, quality, rumor,
	]
	if unlocked_now:
		msg += " 道基「%s」入圖鑑。" % innate
	else:
		msg += " 「%s」已解鎖，僅收道種（品質較差）。" % innate
	msg += "\n鎮上有人私語：又少了一個寄居的。名冊留空位。"
	return {
		"ok": true,
		"msg": msg,
		"quality": quality,
		"unlocked": unlocked_now,
		"dao_base": innate,
		"duplicate": duplicate,
		"from_name": name_v,
	}


func affix_info(name: String) -> Dictionary:
	return AFFIX_INFO.get(name, {
		"kind": "pos",
		"summary": name,
		"numbers": "（數值未表）",
		"flavor": "",
	}) as Dictionary


func tag_label_of(tag_key: String) -> String:
	return str(TAG_LABELS.get(tag_key, tag_key))


func tag_short_of(tag_key: String) -> String:
	return str(TAG_SHORT.get(tag_key, tag_key))


func affix_tooltip(name: String) -> String:
	var info := affix_info(name)
	var bits: PackedStringArray = PackedStringArray()
	var summary := str(info.get("summary", ""))
	var numbers := str(info.get("numbers", ""))
	var flavor := str(info.get("flavor", ""))
	if summary != "":
		bits.append(summary)
	if numbers != "":
		bits.append("數值：%s" % numbers)
	if flavor != "":
		bits.append(flavor)
	if bits.is_empty():
		return name
	return "\n".join(bits)


## 道基圖鑑條目：負面優先＋各技能類正面池
func describe_dao_base_entry(base: String) -> Dictionary:
	var neg := gaiming_negative(base)
	var by_tag: Dictionary = {}
	for tk in ["attack", "defense", "heal", "weaken", "support"]:
		by_tag[tk] = gaiming_positives(base, tk)
	var sources: PackedStringArray = PackedStringArray()
	for row in dao_base_unlock_log:
		if row is Dictionary and str(row.get("base", "")) == base:
			var nm := str(row.get("from_name", "?"))
			if bool(row.get("duplicate", false)):
				sources.append("%s（重複）" % nm)
			else:
				sources.append(nm)
	return {
		"base": base,
		"unlocked": is_dao_unlocked(base),
		"table_ready": has_gaiming_table(base),
		"negative": neg,
		"negative_info": affix_info(neg) if neg != "" else {},
		"positives_by_tag": by_tag,
		"sources": sources,
	}


func catalog_dao_bases_bbcode() -> String:
	if unlocked_dao_bases.is_empty():
		return "[color=%s]尚未錄入任何道基。須先在「奪基」耗材料角色解鎖。[/color]" % InkUI.LOG_MUTED
	var lines: PackedStringArray = PackedStringArray()
	for b in unlocked_dao_bases:
		var d: Dictionary = describe_dao_base_entry(str(b))
		lines.append(format_dao_base_block(d))
	return "\n\n".join(lines)


func format_dao_base_block(d: Dictionary) -> String:
	## 正／負僅用色碼（敵紅／盟友青），不寫「正面／反面」分類字
	var base := str(d.get("base", ""))
	var srcs: PackedStringArray = d.get("sources", PackedStringArray()) as PackedStringArray
	var src_s := "、".join(srcs) if not srcs.is_empty() else "（來源未記）"
	var neg := str(d.get("negative", ""))
	var ni: Dictionary = d.get("negative_info", {}) as Dictionary
	var lines: PackedStringArray = PackedStringArray()
	lines.append("[b]已錄道基 · %s[/b]" % base)
	lines.append("奪自 · %s" % src_s)
	if not bool(d.get("table_ready", false)):
		lines.append("[color=%s]異化表未開放（僅圖鑑登錄）。[/color]" % InkUI.LOG_MUTED)
		return "\n".join(lines)
	lines.append(
		"[color=%s][b]%s[/b][/color] — %s（%s）· 必帶" % [
			InkUI.LOG_ENEMY,
			neg,
			str(ni.get("summary", "")),
			str(ni.get("numbers", "")),
		]
	)
	lines.append("各技能類可解鎖詞條（各抽一）：")
	var by_tag: Dictionary = d.get("positives_by_tag", {}) as Dictionary
	for tk in ["attack", "defense", "heal", "weaken", "support"]:
		var pool: Array = by_tag.get(tk, []) as Array
		var label := tag_label_of(tk)
		if pool.is_empty():
			lines.append("· %s：[color=%s]—[/color]" % [label, InkUI.LOG_MUTED])
		else:
			var bits: PackedStringArray = PackedStringArray()
			for p in pool:
				var pi: Dictionary = affix_info(str(p))
				bits.append(
					"[color=%s]%s[/color]（%s）" % [
						InkUI.LOG_ALLY, str(p), str(pi.get("numbers", "")),
					]
				)
			lines.append("· %s：%s" % [label, "、".join(bits)])
	return "\n".join(lines)


func preview_duoji_outcome(victim_id: String) -> Dictionary:
	var e := find_roster(victim_id)
	if e.is_empty():
		return {"ok": false, "msg": "找不到材料。"}
	if not (
		bool(e.get("severely_wounded", false))
		or bool(e.get("possessed_return", false))
	):
		return {"ok": false, "msg": "須是重傷或入魔歸來者。"}
	var innate := str(e.get("innate_dao_base", ""))
	if innate == "":
		innate = roll_innate_dao_base(str(e.get("dao_path", "")))
	var duplicate := is_dao_unlocked(innate)
	var quality := "劣"
	if bool(e.get("possessed_return", false)) and bool(e.get("severely_wounded", false)):
		quality = "優"
	elif bool(e.get("possessed_return", false)):
		quality = "常"
	if duplicate:
		quality = _seed_quality_from_rank(_seed_quality_rank(quality) - 1)
	return {
		"ok": true,
		"name": str(e.get("display_name", victim_id)),
		"dao_base": innate,
		"duplicate": duplicate,
		"quality": quality,
		"lose": ["永久失去角色「%s」" % str(e.get("display_name", "")), "流言 +1"],
		"gain_unlock": not duplicate,
		"gain_seed": true,
		"catalog": describe_dao_base_entry(innate),
	}


func has_gaiming_ready() -> bool:
	return default_gaiming_dao_base() != ""


func skill_display_name(dao_path: String, skill_id: String) -> String:
	for s in BattleState.skill_summaries_for_dao(dao_path):
		if s is Dictionary and str(s.get("id", "")) == skill_id:
			return str(s.get("name", skill_id))
	return skill_id


func find_skill_data(dao_path: String, skill_id: String) -> SkillData:
	for s in BattleState.skills_for_dao(dao_path):
		if s is SkillData and String((s as SkillData).skill_id) == skill_id:
			return s as SkillData
	return null


## 異化前後對照（付費前預覽；正面多候選時右側列各抽中效果）
func preview_skill_gaiming_diff(
	char_id: String,
	skill_id: String,
	tag_key: String,
	dao_base: String = ""
) -> Dictionary:
	var e := find_roster(char_id)
	if e.is_empty():
		return {"ok": false, "msg": "名冊無此人。"}
	var base := dao_base if dao_base != "" else default_gaiming_dao_base()
	var sk := find_skill_data(str(e.get("dao_path", "")), skill_id)
	if sk == null:
		return {"ok": false, "msg": "找不到技能。"}
	var prev := preview_gaiming(tag_key, base)
	var before_lines: PackedStringArray = PackedStringArray()
	before_lines.append("技能：%s" % sk.skill_name)
	before_lines.append("類別：%s" % tag_label_of(tag_key))
	var power_line := ""
	if sk.is_heal():
		power_line = "治療量：%d" % sk.heal_amount
		before_lines.append(power_line)
	elif sk.is_buff():
		power_line = "效果：增益／控場"
		before_lines.append(power_line)
	else:
		power_line = "傷害倍率：×%.2f" % sk.power_multiplier
		before_lines.append(power_line)
	before_lines.append("自身心魔代價：%d" % sk.self_heart_demon)
	before_lines.append("說明：%s" % sk.description)
	var before_fields := {
		"skill_name": sk.skill_name,
		"tag_label": tag_label_of(tag_key),
		"power_line": power_line,
		"heart_demon": sk.self_heart_demon,
		"description": sk.description,
		"power_multiplier": sk.power_multiplier,
		"is_heal": sk.is_heal(),
		"is_buff": sk.is_buff(),
	}
	var stone_cost := int(prev.get("stone_cost", GAIMING_STONE_COST))
	var seed_cost := int(prev.get("seed_cost", GAIMING_SEED_COST))
	var alts: Dictionary = e.get("skill_alterations", {}) as Dictionary
	if alts.has(skill_id):
		var a: Dictionary = alts[skill_id]
		var after_done: PackedStringArray = PackedStringArray()
		after_done.append("已異化（不可再改）")
		after_done.append("道基：%s" % str(a.get("dao_base", "")))
		var neg_n := str(a.get("negative", ""))
		var pos_n := str(a.get("positive", ""))
		after_done.append("反面：%s — %s" % [neg_n, str(affix_info(neg_n).get("numbers", ""))])
		after_done.append("正面：%s — %s" % [pos_n, str(affix_info(pos_n).get("numbers", ""))])
		if neg_n == "自損":
			after_done.append(
				"施放自傷：HP−%d（技能心魔代價仍為 %d，可並存）" % [
					RUIJIN_SELF_HP_COST, sk.self_heart_demon,
				]
			)
		else:
			after_done.append("自身心魔代價：%d" % sk.self_heart_demon)
		return {
			"ok": true,
			"skill_name": sk.skill_name,
			"already": true,
			"before_lines": before_lines,
			"after_lines": after_done,
			"before_fields": before_fields,
			"dao_base": str(a.get("dao_base", base)),
			"negative": neg_n,
			"negative_chance": 1.0,
			"positives": [{"name": pos_n, "chance": 1.0}],
			"stone_cost": stone_cost,
			"seed_cost": seed_cost,
			"prev": prev,
		}
	var after_lines: PackedStringArray = PackedStringArray()
	after_lines.append("異化後（付費確認）")
	after_lines.append("道基：%s" % str(prev.get("dao_base", base)))
	var neg := str(prev.get("negative", ""))
	var ni := affix_info(neg)
	after_lines.append("[反面必帶] %s" % neg)
	after_lines.append("  %s" % str(ni.get("summary", "")))
	after_lines.append("  數值：%s" % str(ni.get("numbers", "")))
	if neg == "自損":
		after_lines.append(
			"  自傷 HP−%d（原心魔代價 %d 保留，兩者疊加）" % [
				RUIJIN_SELF_HP_COST, sk.self_heart_demon,
			]
		)
	## 任意道基：效能小幅加強
	if not sk.is_heal() and not sk.is_buff():
		after_lines.append(
			"  道基效能：×%.2f → ×%.2f（＋%.2f）" % [
				sk.power_multiplier,
				sk.power_multiplier + GAIMING_EFFICACY_BONUS,
				GAIMING_EFFICACY_BONUS,
			]
		)
	elif sk.is_heal():
		after_lines.append(
			"  道基效能：治療 %d → 約 %d（＋%.0f%%）" % [
				sk.heal_amount,
				maxi(1, int(round(float(sk.heal_amount) * (1.0 + GAIMING_EFFICACY_BONUS)))),
				GAIMING_EFFICACY_BONUS * 100.0,
			]
		)
	after_lines.append("[正面｜自下列機率抽一]")
	var pool: Array = prev.get("positives", []) as Array
	var positive_entries: Array = []
	var chance := 0.0 if pool.is_empty() else 1.0 / float(pool.size())
	if pool.is_empty():
		after_lines.append("  （此類不可異化）")
	else:
		for p in pool:
			var pi := affix_info(str(p))
			after_lines.append("  · %s：%s" % [str(p), str(pi.get("numbers", ""))])
			positive_entries.append({"name": str(p), "chance": chance})
			if str(p) == "凝練":
				if sk.is_heal():
					var heal0: int = maxi(
						1, int(round(float(sk.heal_amount) * (1.0 + GAIMING_EFFICACY_BONUS)))
					)
					after_lines.append(
						"    治療 %d → 約 %d（含道基＋凝練）" % [
							sk.heal_amount,
							maxi(1, int(round(float(heal0) * (1.0 + NINGLIAN_EFFICACY_BONUS)))),
						]
					)
				elif not sk.is_buff():
					var base_m: float = sk.power_multiplier + GAIMING_EFFICACY_BONUS
					after_lines.append(
						"    倍率 ×%.2f → ×%.2f（含道基＋凝練）" % [
							sk.power_multiplier, base_m + NINGLIAN_EFFICACY_BONUS,
						]
					)
	after_lines.append("費用：靈石 %d＋道種 %d（不可撤銷）" % [stone_cost, seed_cost])
	return {
		"ok": true,
		"skill_name": sk.skill_name,
		"already": false,
		"before_lines": before_lines,
		"after_lines": after_lines,
		"before_fields": before_fields,
		"dao_base": str(prev.get("dao_base", base)),
		"negative": neg,
		"negative_chance": 1.0,
		"positives": positive_entries,
		"stone_cost": stone_cost,
		"seed_cost": seed_cost,
		"prev": prev,
	}


func ruijin_positives_for_tag(tag_key: String) -> Array:
	return gaiming_positives(DAO_BASE_RUIJIN, tag_key)


func default_gaiming_dao_base() -> String:
	## 優先銳金；否則取第一個已解鎖且有表者
	if is_dao_unlocked(DAO_BASE_RUIJIN) and has_gaiming_table(DAO_BASE_RUIJIN):
		return DAO_BASE_RUIJIN
	for b in unlocked_dao_bases:
		if has_gaiming_table(str(b)):
			return str(b)
	return ""


func can_gaiming_pay(dao_base: String = "") -> bool:
	var base := dao_base if dao_base != "" else default_gaiming_dao_base()
	if base == "" or not is_dao_unlocked(base) or not has_gaiming_table(base):
		return false
	if spirit_stones < GAIMING_STONE_COST:
		return false
	return dao_seeds.size() >= GAIMING_SEED_COST


## 道種只按品質堆疊展示；from_base 不拆 SKU
func seed_stacks() -> Array:
	var order: PackedStringArray = PackedStringArray(["優", "常", "劣"])
	var by_q: Dictionary = {}
	for i in range(dao_seeds.size()):
		var seed: Dictionary = dao_seeds[i] as Dictionary
		var q := str(seed.get("quality", "劣"))
		if not by_q.has(q):
			by_q[q] = {
				"quality": q,
				"count": 0,
				"first_index": i,
				"from_bases": PackedStringArray(),
			}
		var row: Dictionary = by_q[q]
		row["count"] = int(row["count"]) + 1
		var fb := str(seed.get("from_base", ""))
		var fbs: PackedStringArray = row["from_bases"] as PackedStringArray
		if fb != "" and not fbs.has(fb):
			fbs.append(fb)
			row["from_bases"] = fbs
		by_q[q] = row
	var out: Array = []
	for q in order:
		if by_q.has(q):
			out.append(by_q[q])
	for q in by_q.keys():
		if not order.has(str(q)):
			out.append(by_q[q])
	return out


func first_seed_index_of_quality(quality: String) -> int:
	for i in range(dao_seeds.size()):
		if str((dao_seeds[i] as Dictionary).get("quality", "")) == quality:
			return i
	return -1


func preview_gaiming(skill_tag_key: String, dao_base: String = "") -> Dictionary:
	var base := dao_base if dao_base != "" else default_gaiming_dao_base()
	if base == "":
		base = DAO_BASE_RUIJIN ## 預覽占位：尚未解鎖時仍顯示銳金表結構
	var pool: Array = gaiming_positives(base, skill_tag_key)
	var neg := gaiming_negative(base)
	var unlocked := is_dao_unlocked(base)
	var table_ok := has_gaiming_table(base)
	var empty := pool.is_empty() or not table_ok
	return {
		"dao_base": base,
		"negative": neg if neg != "" else "（此基改命表未開）",
		"positives": pool,
		"can_pay": can_gaiming_pay(base) and not empty,
		"empty_pool": empty,
		"unlocked": unlocked,
		"table_ready": table_ok,
		"stone_cost": GAIMING_STONE_COST,
		"seed_cost": GAIMING_SEED_COST,
	}


func try_gaiming(
	char_id: String,
	skill_id: String,
	skill_tag_key: String,
	dao_base: String = "",
	seed_index: int = 0
) -> Dictionary:
	var base := dao_base if dao_base != "" else default_gaiming_dao_base()
	if base == "":
		return {"ok": false, "msg": "圖鑑無可用道基（須先奪基解鎖）。"}
	if not has_gaiming_table(base):
		return {"ok": false, "msg": "「%s」已入圖鑑，改命異化尚未開放。" % base}
	var prev := preview_gaiming(skill_tag_key, base)
	if bool(prev.get("empty_pool", false)):
		return {"ok": false, "msg": "此道基無法異化該類技能。"}
	if not can_gaiming_pay(base):
		return {"ok": false, "msg": "靈石或道種不足，或尚未解鎖「%s」。" % base}
	if seed_index < 0 or seed_index >= dao_seeds.size():
		return {"ok": false, "msg": "請選一枚道種。"}
	var idx := roster_index(char_id)
	if idx < 0:
		return {"ok": false, "msg": "名冊無此人。"}
	var e: Dictionary = roster[idx]
	if bool(e.get("severely_wounded", false)) or bool(e.get("possessed_return", false)):
		return {"ok": false, "msg": "傷魔未清，不可改命。"}
	var alts: Dictionary = e.get("skill_alterations", {}) as Dictionary
	if alts.has(skill_id):
		return {"ok": false, "msg": "該技能已異化，不可再改（P2）。"}
	var used_seed: Dictionary = dao_seeds[seed_index] as Dictionary
	spirit_stones -= GAIMING_STONE_COST
	dao_seeds.remove_at(seed_index)
	var pool: Array = prev["positives"] as Array
	var pick: String = str(pool[randi() % pool.size()])
	var neg := str(prev.get("negative", ""))
	var src := source_for_dao_base(base)
	var src_name := str(src.get("from_name", ""))
	var src_id := str(src.get("from_id", ""))
	alts[skill_id] = {
		"dao_base": base,
		"negative": neg,
		"positive": pick,
		"seed_quality": str(used_seed.get("quality", "")),
		"source_name": src_name,
		"source_id": src_id,
	}
	e["skill_alterations"] = alts
	roster[idx] = e
	var sk_name := skill_display_name(str(e.get("dao_path", "")), skill_id)
	var legacy := ("刻自·%s" % src_name) if src_name != "" else "刻自·（佚名）"
	return {
		"ok": true,
		"msg": "改命完成：%s ←「%s」· %s＋%s（%s；不可撤銷）。" % [
			sk_name, base, neg, pick, legacy,
		],
		"positive": pick,
		"negative": neg,
		"dao_base": base,
		"skill_name": sk_name,
		"seed_quality": str(used_seed.get("quality", "")),
		"source_name": src_name,
		"source_id": src_id,
	}


func unlocked_dao_summary() -> String:
	if unlocked_dao_bases.is_empty():
		return "無"
	var bits: PackedStringArray = PackedStringArray()
	for b in unlocked_dao_bases:
		bits.append(str(b))
	return "、".join(bits)


func status_line() -> String:
	return "靈石 %d · 道種 %d · 流言 %s · 圖鑑〔%s〕" % [
		spirit_stones,
		dao_seeds.size(),
		rumor_status_text(),
		unlocked_dao_summary(),
	]
