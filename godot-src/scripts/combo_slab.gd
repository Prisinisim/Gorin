class_name ComboSlab
extends Control
## One tile on the collection pages (kago combinations, kago, achievements, elements). Found: a
## slab lit in its colours, with its seal, name and a short line. Not found yet: a shaded grey
## stone with a question mark. Set compact before setup for the smaller tiles of a 4 or 5 wide grid.

signal tapped

var lit := false
var c1 := Color.WHITE
var c2 := Color.WHITE
var seed_n := 0
var picked := false
var compact := false
## the kago combinations are drawn as round temple talismans, with vines around the base
var talisman := false


func setup(found: bool, col_a: Color, col_b: Color, kj: String, title: String, rarity: String, rcol: Color, n: int) -> void:
	lit = found
	c1 = col_a
	c2 = col_b
	seed_n = n
	custom_minimum_size = Vector2(100, 148) if talisman else (Vector2(70, 82) if compact else Vector2(100, 108))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4 if compact else 6)
	if talisman:
		# keep the words inside the disc
		# the words keep inside the disc, however wide the slab grows
		var inset := func():
			var rad := minf(size.x / 2, size.y / 2) - 8
			v.offset_left = maxf(14, size.x / 2 - rad * 0.74)
			v.offset_right = -v.offset_left
		resized.connect(inset)
		v.offset_top = 22
		v.offset_bottom = -26
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	if found and talisman:
		# lit by the gods: each seal in its god's colour, the words glowing in their light
		var kh := HBoxContainer.new()
		kh.alignment = BoxContainer.ALIGNMENT_CENTER
		kh.add_theme_constant_override("separation", 2)
		kh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(kh)
		for i in kj.length():
			var gc := c1 if i == 0 else c2
			_glow(_text(kh, kj[i], UITheme.title, 24, gc.lightened(0.45)), gc)
		var mix := c1.lerp(c2, 0.5)
		var nl := _text(v, title, UITheme.bold, 13, mix.lightened(0.7))
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_fit_words(nl, 13)
		_glow(nl, mix)
		var rl := _text(v, rarity, UITheme.bold, 11, rcol.lightened(0.6))
		_glow(rl, rcol)
	elif found:
		_text(v, kj, UITheme.title, 18 if compact else 22, Color("#fff8e6"))
		var nl := _text(v, title, UITheme.bold, 12 if compact else 14, Color.WHITE)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_fit_words(nl, 12 if compact else 14)
		if rarity != "":
			var sl := _text(v, rarity, UITheme.bold, 10 if compact else 12, rcol.lightened(0.55))
			sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		var q := _text(v, "?", UITheme.title, 34 if compact else 46, Color("#3d3b37") if not talisman else Color("#2f2d29"))
		# a pale edge under the mark, as if it were carved into the stone
		q.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.22))
		q.add_theme_constant_override("shadow_offset_x", 1)
		q.add_theme_constant_override("shadow_offset_y", 2)
	gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			tapped.emit())


func _text(parent: Control, t: String, font: Font, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if lit:
		# a soft dark edge keeps the words readable on the brightest god colours
		l.add_theme_color_override("font_outline_color", Color(0.12, 0.05, 0.03, 0.85))
		l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## Shrinks a label's font until its longest word fits on one line, so no word breaks in the middle.
func _fit_words(l: Label, sz: int) -> void:
	var fit := func():
		var w := l.size.x - 6
		if w <= 6:
			return
		var f: Font = l.get_theme_font("font")
		var s := sz
		while s > 8:
			var ok := true
			for word in l.text.split(" "):
				if f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > w:
					ok = false
					break
			if ok:
				break
			s -= 1
		if l.get_theme_font_size("font_size") != s:
			l.add_theme_font_size_override("font_size", s)
	l.resized.connect(fit)


## A soft light of the god's colour around a word.
func _glow(l: Label, gc: Color) -> void:
	l.add_theme_color_override("font_outline_color", Color(gc.darkened(0.45), 0.9))
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_shadow_color", Color(gc, 0.55))
	l.add_theme_constant_override("shadow_outline_size", 10)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)


func set_picked(on: bool) -> void:
	picked = on
	queue_redraw()


func _draw() -> void:
	if talisman:
		_draw_talisman()
		return
	var r := Rect2(Vector2.ZERO, size)
	if lit:
		var a := c1.darkened(0.15)
		var b := c2.darkened(0.15)
		var pts := PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)])
		draw_polygon(pts, PackedColorArray([a, b, b.darkened(0.25), a.darkened(0.25)]))
		# a band of light across the top, like lacquer catching the sun
		draw_rect(Rect2(0, 0, size.x, size.y * 0.42), Color(1, 1, 1, 0.14))
		var rim := Color("#ffe2a0") if picked else Color("#c9a227")
		draw_rect(r.grow(-1.5), rim, false, 4.0 if picked else 2.5)
	else:
		var top := Color("#7b7770")
		var bot := Color("#55524c")
		var pts := PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)])
		draw_polygon(pts, PackedColorArray([top, top.darkened(0.05), bot, bot.lightened(0.04)]))
		# speckles and a crack or two, the same on every visit
		var rng := RandomNumberGenerator.new()
		rng.seed = 7919 * (seed_n + 1)
		for i in (18 if compact else 26):
			var p := Vector2(rng.randf_range(4, size.x - 4), rng.randf_range(4, size.y - 4))
			draw_circle(p, rng.randf_range(0.8, 2.0), Color(0, 0, 0, 0.13) if i % 2 else Color(1, 1, 1, 0.08))
		for c in 2:
			var p := Vector2(rng.randf_range(8, size.x - 8), rng.randf_range(6, size.y * 0.5))
			var line := PackedVector2Array([p])
			for s in 4:
				p += Vector2(rng.randf_range(-9, 9), rng.randf_range(7, 13))
				line.append(p)
			draw_polyline(line, Color(0.18, 0.17, 0.15, 0.45), 1.2)
		# shaded out: darker towards the edges, with a pale top edge and a deep lower edge
		draw_rect(r.grow(-4), Color(0, 0, 0, 0.10), false, 8.0)
		draw_line(Vector2(2, 1.5), Vector2(size.x - 2, 1.5), Color(1, 1, 1, 0.18), 2.0)
		draw_line(Vector2(2, size.y - 1.5), Vector2(size.x - 2, size.y - 1.5), Color(0, 0, 0, 0.35), 3.0)
		draw_rect(r.grow(-0.5), Color("#3e3b36"), false, 1.5)
		if picked:
			draw_rect(r.grow(-2), Color("#d8ccb4"), false, 3.0)


## An old talisman stone talisman: weathered and grey until found, then lit from above in its two
## gods' colours. Vines climb both sides of its base either way.
func _draw_talisman() -> void:
	var c := Vector2(size.x / 2, size.y / 2 - 2)
	var rad := minf(size.x / 2, size.y / 2) - 8
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (seed_n + 1)
	var n := 56
	if lit:
		# a halo of the gods' light behind the stone
		for i in 7:
			var hc := c1.lerp(c2, 0.5)
			draw_circle(c, rad + 12 - i * 1.6, Color(hc, 0.05 + i * 0.012))
	# the disc
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in n:
		var a := TAU * i / n
		var p := c + Vector2(cos(a), sin(a)) * rad
		pts.append(p)
		var lift := clampf((c.y - p.y) / rad, -1.0, 1.0)
		var col: Color
		if lit:
			col = c1.lerp(c2, (p.x - c.x + rad) / (2 * rad)).darkened(0.42)
		else:
			col = Color("#6e6a63")
		col = col.lightened(0.12 * lift) if lift > 0 else col.darkened(-0.22 * lift)
		cols.append(col)
	draw_polygon(pts, cols)
	# carved rings and weathering
	draw_arc(c, rad * 0.8, 0, TAU, n, Color(0, 0, 0, 0.28), 2.0)
	draw_arc(c + Vector2(0, 1), rad * 0.8, PI * 0.1, PI * 0.9, n, Color(1, 1, 1, 0.12), 1.2)
	for i in 22:
		var a := rng.randf() * TAU
		var p := c + Vector2(cos(a), sin(a)) * rad * sqrt(rng.randf()) * 0.95
		draw_circle(p, rng.randf_range(0.7, 1.8), Color(0, 0, 0, 0.14) if i % 2 else Color(1, 1, 1, 0.07))
	var ca := rng.randf() * TAU
	var cp := c + Vector2(cos(ca), sin(ca)) * rad * 0.95
	var crack := PackedVector2Array([cp])
	for s in 4:
		cp = cp.lerp(c, 0.18) + Vector2(rng.randf_range(-5, 5), rng.randf_range(-5, 5))
		crack.append(cp)
	draw_polyline(crack, Color(0.1, 0.09, 0.08, 0.45), 1.2)
	if not lit:
		# shaded out towards the rim
		draw_arc(c, rad - 5, 0, TAU, n, Color(0, 0, 0, 0.16), 10.0)
	else:
		# a shaft of light falling on the stone from above
		var top := Vector2(c.x, 0)
		var beam := PackedVector2Array([top + Vector2(-10, 0), top + Vector2(10, 0), c + Vector2(rad * 0.75, rad * 0.2), c + Vector2(-rad * 0.75, rad * 0.2)])
		var bc := c1.lerp(c2, 0.5).lightened(0.5)
		draw_polygon(beam, PackedColorArray([Color(bc, 0.28), Color(bc, 0.28), Color(bc, 0.0), Color(bc, 0.0)]))
		draw_arc(c, rad - 3, 0, TAU, n, Color(c1.lerp(c2, 0.5).lightened(0.3), 0.35), 3.0)
	# the rim
	draw_arc(c, rad, 0, TAU, n, Color("#2c241c"), 3.0)
	if picked:
		draw_arc(c, rad + 3, 0, TAU, n, Color("#ffe2a0") if lit else Color("#d8ccb4"), 3.0)
	# old vines climbing both sides of the base, with leaves
	for side: int in [-1, 1]:
		var reach := rng.randf_range(0.55, 0.85) * PI
		var vine := PackedVector2Array()
		var steps := 18
		for i in steps + 1:
			var t := float(i) / steps
			var a: float = PI / 2 - side * (0.15 + t * reach)
			var wob := sin(t * 11.0 + seed_n) * 2.5
			vine.append(c + Vector2(cos(a), sin(a)) * (rad + 1 + wob))
		draw_polyline(vine, Color("#2b4a22"), 2.6)
		draw_polyline(vine, Color("#4c7a34", 0.8), 1.2)
		for i in range(1, steps + 1, 2):
			var p := vine[i]
			var out := (p - c).normalized()
			var tang: Vector2 = Vector2(-out.y, out.x) * side
			var dir: Vector2 = (out * 0.8 + tang * (0.6 if i % 4 == 1 else -0.6)).normalized()
			var ln := rng.randf_range(5.0, 8.0) * (1.0 - float(i) / (steps + 4))
			var mid: Vector2 = p + dir * ln * 0.5
			var wd := Vector2(-dir.y, dir.x) * ln * 0.32
			var leaf := PackedVector2Array([p, mid + wd, p + dir * ln, mid - wd])
			draw_colored_polygon(leaf, Color("#3e6b2c") if i % 3 else Color("#5b8a3a"))
	# moss gathered at the foot
	for i in 7:
		var p := c + Vector2(rng.randf_range(-rad * 0.45, rad * 0.45), rad + rng.randf_range(-1, 3))
		draw_circle(p, rng.randf_range(1.5, 3.2), Color("#3d6129", 0.85))
