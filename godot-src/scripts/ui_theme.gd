class_name UITheme
extends RefCounted
## Colours, fonts and button styles, matching the browser version's paper-and-lacquer look.

const BG := Color("#efe8d8")
const CARD := Color("#fbf8f0")
const INK := Color("#2a2118")
const MUTE := Color("#6b5f50")
const LINE := Color("#d9ccb2")
const GOLD := Color("#9a7510")
const HP := Color("#3a8f5e")
const FOE := Color("#b3342b")
const BTN := Color("#7a1f1f")
const RIM := Color("#c9a227")
const LACQUER := Color("#a81d17")

const BODY_SIZE := 19
const MUTE_SIZE := 17

static var body: FontFile
static var bold: FontFile
static var title: FontFile

static func _font(path: String, fallbacks: Array) -> FontFile:
	var f: FontFile = load(path)
	f.fallbacks = fallbacks
	return f

static func build() -> Theme:
	var jp: FontFile = load("res://fonts/ShipporiMincho-Bold.ttf")
	# Cinzel carries the Latin text; Noto Serif fills symbols it lacks, Shippori the kanji
	var noto: FontFile = load("res://fonts/NotoSerif-400.ttf")
	var noto_b: FontFile = _font("res://fonts/NotoSerif-700.ttf", [jp])
	noto.fallbacks = [jp]
	body = _font("res://fonts/Cinzel-500.ttf", [noto, jp])
	bold = _font("res://fonts/Cinzel-700.ttf", [noto_b, jp])
	title = ResourceLoader.load("res://fonts/Cinzel-700.ttf", "", ResourceLoader.CACHE_MODE_IGNORE)
	title.fallbacks = [jp, noto_b]
	var t := Theme.new()
	t.default_font = body
	t.default_font_size = BODY_SIZE
	for ty in ["Label", "RichTextLabel", "Button", "LineEdit"]:
		t.set_color("font_color", ty, INK)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("normal_font", "RichTextLabel", body)
	t.set_font("bold_font", "RichTextLabel", bold)
	t.set_font_size("normal_font_size", "RichTextLabel", BODY_SIZE)
	t.set_font_size("bold_font_size", "RichTextLabel", BODY_SIZE)
	t.set_constant("line_separation", "RichTextLabel", 2)

	# headings
	t.set_type_variation("H1", "Label")
	t.set_font("font", "H1", title)
	t.set_font_size("font_size", "H1", 32)
	t.set_type_variation("H2", "Label")
	t.set_font("font", "H2", title)
	t.set_font_size("font_size", "H2", 21)
	t.set_type_variation("Kanji", "Label")
	t.set_font("font", "Kanji", title)
	t.set_font_size("font_size", "Kanji", 72)
	t.set_color("font_color", "Kanji", BTN)
	t.set_type_variation("Mute", "Label")
	t.set_color("font_color", "Mute", MUTE)
	t.set_font_size("font_size", "Mute", MUTE_SIZE)

	# buttons
	_btn(t, "Button", BTN, Color.WHITE, Color(0, 0, 0, 0))
	t.set_type_variation("AltButton", "Button")
	_btn(t, "AltButton", Color(0, 0, 0, 0), INK, LINE)
	t.set_type_variation("AltOn", "Button")
	_btn(t, "AltOn", Color(0.6, 0.46, 0.06, 0.08), INK, GOLD, 2)
	t.set_type_variation("Tab", "Button")
	_btn(t, "Tab", CARD, INK, LINE)
	t.set_font_size("font_size", "Tab", 17)
	t.set_type_variation("TabOn", "Button")
	_btn(t, "TabOn", BTN, Color.WHITE, BTN)
	t.set_font_size("font_size", "TabOn", 17)
	t.set_type_variation("BigButton", "Button")
	_btn(t, "BigButton", BTN, Color.WHITE, Color(0, 0, 0, 0), 0, 20)
	t.set_font_size("font_size", "BigButton", 23)

	var le := StyleBoxFlat.new()
	le.bg_color = Color(0, 0, 0, 0)
	le.border_color = LINE
	le.set_border_width_all(1)
	le.set_corner_radius_all(6)
	le.set_content_margin_all(8)
	t.set_stylebox("normal", "LineEdit", le)
	var lef := le.duplicate()
	lef.border_color = GOLD
	t.set_stylebox("focus", "LineEdit", lef)
	t.set_color("font_placeholder_color", "LineEdit", MUTE)
	t.set_color("caret_color", "LineEdit", INK)

	var sb := StyleBoxEmpty.new()
	t.set_stylebox("panel", "ScrollContainer", sb)
	var tip := StyleBoxFlat.new()
	tip.bg_color = CARD
	tip.border_color = GOLD
	tip.set_border_width_all(1)
	tip.set_corner_radius_all(8)
	tip.set_content_margin_all(10)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", INK)
	return t

static func _btn(t: Theme, ty: String, bg: Color, fc: Color, border: Color, bw := 1, pad := 8) -> void:
	var n := StyleBoxFlat.new()
	n.bg_color = bg
	n.border_color = border
	n.set_border_width_all(bw if border.a > 0 else 0)
	n.set_corner_radius_all(5)
	n.content_margin_left = 14
	n.content_margin_right = 14
	n.content_margin_top = pad
	n.content_margin_bottom = pad
	var h: StyleBoxFlat = n.duplicate()
	h.bg_color = bg.lightened(0.08) if bg.a > 0.5 else Color(GOLD, 0.08)
	var p: StyleBoxFlat = n.duplicate()
	p.bg_color = bg.darkened(0.12) if bg.a > 0.5 else Color(GOLD, 0.16)
	var d: StyleBoxFlat = n.duplicate()
	d.bg_color = Color(bg, bg.a * 0.4)
	d.border_color = Color(border, border.a * 0.4)
	var f: StyleBoxFlat = n.duplicate()
	f.border_color = RIM
	f.set_border_width_all(2)
	f.draw_center = false
	t.set_stylebox("normal", ty, n)
	t.set_stylebox("hover", ty, h)
	t.set_stylebox("pressed", ty, p)
	t.set_stylebox("disabled", ty, d)
	t.set_stylebox("focus", ty, f)
	t.set_color("font_color", ty, fc)
	t.set_color("font_hover_color", ty, fc)
	t.set_color("font_pressed_color", ty, fc)
	t.set_color("font_focus_color", ty, fc)
	t.set_color("font_hover_pressed_color", ty, fc)
	t.set_color("font_disabled_color", ty, Color(fc, 0.45))

static func card_style(bg := CARD, border := LINE) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	s.shadow_color = Color(0, 0, 0, 0.12)
	s.shadow_size = 2
	s.shadow_offset = Vector2(0, 1)
	return s
