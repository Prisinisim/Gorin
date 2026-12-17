class_name ComboSlab
extends Control
## One legendary kago on the combinations page. Found: a slab lit in the colours of its two gods,
## with its name and rarity. Not found yet: a shaded grey stone with a question mark.

signal tapped

var lit := false
var c1 := Color.WHITE
var c2 := Color.WHITE
var seed_n := 0
var picked := false


func setup(found: bool, col_a: Color, col_b: Color, kj: String, title: String, rarity: String, rcol: Color, n: int) -> void:
	lit = found
	c1 = col_a
	c2 = col_b
	seed_n = n
	custom_minimum_size = Vector2(100, 108)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	if found:
		_text(v, kj, UITheme.title, 22, Color("#fff8e6"))
		var nl := _text(v, title, UITheme.bold, 14, Color.WHITE)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_text(v, rarity, UITheme.bold, 12, rcol.lightened(0.55))
	else:
		var q := _text(v, "?", UITheme.title, 46, Color("#3d3b37"))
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


func set_picked(on: bool) -> void:
	picked = on
	queue_redraw()


func _draw() -> void:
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
		for i in 26:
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
