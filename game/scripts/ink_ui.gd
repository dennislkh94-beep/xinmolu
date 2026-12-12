class_name InkUI
extends Object
## 方案 A「冷宣紙·青墨」色票與 F1 字體（docs/style/PRESENTATION.md）。

const BG := Color("E6E1D6")
const PANEL := Color("F0EBE3")
const INK := Color("2C2F33")
const SECONDARY := Color("4A5E62")
const STROKE := Color("9AA3A0")
const MUTED := Color("6E736F")

const XINMO := Color("6B4E6E")
const KARMA := Color("A85A52")
const SACRIFICE := Color("8B3E32")
const DUOJI := Color("3D6B5C")

## 敵我半場：提高可辨度（仍克制）
const ALLY_CELL := Color("C5D8DC")
const ALLY_BORDER := Color("3A6A72")
const ENEMY_CELL_BASE := Color("E8D0C8")
const ENEMY_BORDER := Color("A85A52")
const EMPTY_CELL := Color("DDD8CF")
const EMPTY_BORDER := Color("A8A098")

const HP_FILL := Color("2A4A3A")
const HP_TRACK := Color("B8C0B4")
const HP_TEXT := Color("F7F3EA")
const XINMO_TRACK := Color("D4CCD6")
const XINMO_HIGH := Color("8A4A7A")
const XINMO_POSSESSED := Color("9B3D6E")

## 可選目標／飄字
const TARGET_BORDER := Color("C45A2A")
const TARGET_GLOW := Color("E8A878")
const FLOAT_DMG := Color("7A2E24")
const FLOAT_CRIT := Color("A03A28")
const FLOAT_HEAL := Color("2F5A4A")
const FLOAT_XINMO := Color("5A3A5C")
const FLOAT_DODGE := Color("3A5A62")
const FLOAT_OUTLINE := Color("F5F0EA")

## 行動鈕：移動／調息用青墨低飽和（勿用中性灰，易被看成 disabled）
const UTILITY_BTN := Color("B8C6C2")
const UTILITY_BORDER := Color("4A5E62")
const UTILITY_BTN_TEXT := Color("2C2F33")
## disabled 才用淡灰
const UTILITY_DISABLED := Color("D8D4CC")
const UTILITY_DISABLED_BORDER := Color("B0AAA0")
const SACRIFICE_BTN := Color("9A3A30")
const SACRIFICE_BTN_BORDER := Color("5A2018")
const SACRIFICE_BTN_TEXT := Color("F5EDE8")

const DIVIDER := Color("6A4038")

## 城鎮地標／奪基確認層（僅 hub；禁止套到戰鬥獻祭鈕／格子）
const LANDMARK_AFTERMATH_BADGE := Color("A85A52")
const LANDMARK_SOFT_BG := Color("E0DBD2")
const LANDMARK_SOFT_BORDER := Color("B8B2A8")
const LANDMARK_BAND_LABEL := Color("4A5E62")
## 建議最小尺寸：祭壇主視覺 ≈1.5–2× 日常格
const LANDMARK_MIN_DAILY := Vector2(128, 148)
const LANDMARK_MIN_AFTERMATH := Vector2(136, 156)
const LANDMARK_MIN_ALTAR := Vector2(220, 210)
const LANDMARK_MIN_DEPART := Vector2(168, 168)

const LOG_ALLY := "#2A5A52"
const LOG_ENEMY := "#8B3E32"
const LOG_MUTED := "#6E736F"
const LOG_INK := "#2C2F33"
const LOG_SECONDARY := "#4A5E62"
const LOG_XINMO := "#6B4E6E"

const FONT_SANS_PATH := "res://fonts/NotoSansTC-Regular.ttf"
const FONT_SERIF_PATH := "res://fonts/NotoSerifTC-Regular.ttf"

static var _sans: Font = null
static var _serif: Font = null


static func sans() -> Font:
	if _sans == null:
		_sans = load(FONT_SANS_PATH) as Font
	return _sans


static func serif() -> Font:
	if _serif == null:
		_serif = load(FONT_SERIF_PATH) as Font
	return _serif


static func karma_fill(tier: int) -> Color:
	match clampi(tier, 0, 3):
		1:
			return Color("B8895C").lightened(0.05)
		2:
			return KARMA
		3:
			return KARMA.darkened(0.18)
		_:
			return STROKE.darkened(0.15)


static func apply_label_font(label: Control, size: int, use_serif: bool = false, color: Color = INK) -> void:
	var font: Font = serif() if use_serif else sans()
	if font:
		label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)


static func apply_richtext_font(rtl: RichTextLabel, size: int, color: Color = INK) -> void:
	var font: Font = sans()
	if font:
		rtl.add_theme_font_override("normal_font", font)
		rtl.add_theme_font_override("bold_font", font)
	rtl.add_theme_font_size_override("normal_font_size", size)
	rtl.add_theme_color_override("default_color", color)


static func apply_button_font(btn: Button, size: int = 13, color: Color = INK) -> void:
	var font: Font = sans()
	if font:
		btn.add_theme_font_override("font", font)
	btn.add_theme_font_size_override("font_size", size)
	btn.add_theme_color_override("font_color", color)
	btn.add_theme_color_override("font_hover_color", color)
	btn.add_theme_color_override("font_pressed_color", color)
	btn.add_theme_color_override("font_disabled_color", MUTED)


static func panel_style(bg: Color = PANEL, border: Color = STROKE, radius: int = 4) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_border_width_all(1)
	style.border_color = border
	style.set_corner_radius_all(radius)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


static func button_style(bg: Color, border: Color = STROKE, radius: int = 4) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_border_width_all(1)
	style.border_color = border
	style.set_corner_radius_all(radius)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style
