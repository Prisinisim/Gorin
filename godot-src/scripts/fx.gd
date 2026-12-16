class_name FX
extends RefCounted
## Small drawn pieces: health bars, slashes, sparks, damage numbers, the chest and the temple decorations.

## A rounded bar that slides to its new value.
class Bar extends Control:
	var value := 1.0
	var shown := 1.0
	var color := Color("#3a8f5e")
	var back := Color("#d9ccb2")
	func _init(v := 1.0, c := Color("#3a8f5e")) -> void:
		value = clampf(v, 0, 1)
		shown = value
		color = c
		custom_minimum_size = Vector2(40, 10)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_value(v: float) -> void:
		value = clampf(v, 0, 1)
		var tw := create_tween()
		tw.tween_property(self, "shown", value, 0.35)
		tw.parallel().tween_callback(queue_redraw).set_delay(0.0)
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(_sb(back), r)
		if shown > 0.001:
			draw_style_box(_sb(color), Rect2(Vector2.ZERO, Vector2(maxf(size.y, size.x * shown), size.y)))
	func _sb(c: Color) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.set_corner_radius_all(int(size.y / 2))
		return s

## A row of cartoon hearts for health. Each heart fills in quarters, like an old adventure game:
## the more you level, the more hearts you get, and they beat when you're nearly out.
class Hearts extends Control:
	var n := 3
	var value := 1.0
	var shown := 1.0
	var hs := 24.0
	var t := 0.0
	const FILL := Color("#e2394b")
	const FILL_HI := Color("#ff7d86")
	const EMPTY := Color("#5b3a35")
	const INK := Color("#2b1714")
	static var _shape := PackedVector2Array()
	func _init(v := 1.0, count := 3, heart := 24.0) -> void:
		value = clampf(v, 0, 1)
		shown = value
		n = maxi(1, count)
		hs = heart
		custom_minimum_size = Vector2(n * (hs + 3) + 2, hs + 4)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _shape.is_empty():
			_shape = _heart()
	## A chubby cartoon heart in a unit box: two round lobes that meet in a shallow dip and
	## run straight down to a softly rounded point.
	static func _heart() -> PackedVector2Array:
		var r := 0.27
		var cl := Vector2(0.29, 0.37)
		var cr := Vector2(0.71, 0.37)
		var tip := Vector2(0.5, 0.92)
		var dip := 0.37 - sqrt(r * r - 0.21 * 0.21)
		var a_dip := atan2(dip - cl.y, 0.5 - cl.x)
		# where the straight side leaves the left lobe on its way to the tip
		var to_t := tip - cl
		var out := PackedVector2Array()
		var a0 := to_t.angle() + acos(r / to_t.length())
		var a1 := a_dip + TAU
		for i in 25:
			var a := lerpf(a0, a1, i / 24.0)
			out.append(cl + Vector2(cos(a), sin(a)) * r)
		for i in range(1, 25):
			var p: Vector2 = out[24 - i]
			out.append(Vector2(1.0 - p.x, p.y))
		# round off the point
		var n := out.size()
		var last: Vector2 = out[n - 1]
		out.append(tip.lerp(last, 0.12) + Vector2(0, -0.005))
		out.append(tip + Vector2(0.018, -0.01))
		out.append(tip)
		out.append(tip + Vector2(-0.018, -0.01))
		out.append(tip.lerp(out[0], 0.12) + Vector2(0, -0.005))
		return out
	func set_value(v: float) -> void:
		value = clampf(v, 0, 1)
		create_tween().tween_property(self, "shown", value, 0.35)
	func _process(d: float) -> void:
		t += d
		queue_redraw()
	func _poly(o: Vector2, k: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		for q in _shape:
			out.append(o + q * k)
		return out
	func _draw() -> void:
		# whole quarters of health, so a heart is never shown full while it is not
		var quarters := ceili(shown * n * 4 - 0.001) if shown > 0 else 0
		var low := shown <= 0.25 and shown > 0
		for i in n:
			var k := hs
			var o := Vector2(1 + i * (hs + 3), 2)
			var fq := clampi(quarters - i * 4, 0, 4)
			# the last heart with health in it beats when you're low
			if low and fq > 0 and quarters - i * 4 <= 4:
				var b := 1.0 + 0.12 * maxf(0.0, sin(t * 7.0))
				o -= Vector2(hs, hs) * (b - 1.0) / 2.0
				k *= b
			var h := _poly(o, k)
			# soft shadow, empty heart, then the filled quarters
			draw_colored_polygon(_poly(o + Vector2(0, 2), k), Color(0, 0, 0, 0.18))
			draw_colored_polygon(h, EMPTY)
			if fq > 0:
				var c := o + Vector2(0.5, 0.5) * k
				var big := k * 2.0
				# quarters fill bottom-left, top-left, top-right, bottom-right
				var rects := [Rect2(c.x - big, c.y, big, big), Rect2(c.x - big, c.y - big, big, big), Rect2(c.x, c.y - big, big, big), Rect2(c.x, c.y, big, big)]
				for j in fq:
					var r: Rect2 = rects[j]
					var box := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
					for piece in Geometry2D.intersect_polygons(h, box):
						draw_colored_polygon(piece, FILL)
				# a lighter cheek and a little white shine on the left lobe
				if fq >= 2:
					draw_circle(o + Vector2(0.3, 0.34) * k, k * 0.14, FILL_HI)
					draw_circle(o + Vector2(0.25, 0.29) * k, k * 0.07, Color(1, 1, 1, 0.95))
			var line := h.duplicate()
			line.append(h[0])
			draw_polyline(line, INK, maxf(1.5, k / 14.0), true)

## A sword trail that sweeps across a fighter.
class Slash extends Control:
	var c := Color.WHITE
	var prog := 0.0
	var alpha := 1.0
	var big := false
	func _draw() -> void:
		var L := size.x * (1.5 if big else 1.3) * prog
		var h := 10.0 if big else 6.0
		var x0 := size.x * (-0.25 if big else -0.15)
		var y := size.y * 0.4
		var cols := [Color(c, 0), c, Color.WHITE, c, Color(c, 0)]
		for i in 4:
			var a := x0 + L * i / 4.0
			var b := x0 + L * (i + 1) / 4.0
			var ca: Color = cols[i]
			var cb: Color = cols[i + 1]
			ca.a *= alpha
			cb.a *= alpha
			var th := h * (0.5 if i == 0 or i == 3 else 1.0)
			draw_polygon(PackedVector2Array([Vector2(a, y - th / 2), Vector2(b, y - th / 2), Vector2(b, y + th / 2), Vector2(a, y + th / 2)]), PackedColorArray([ca, cb, cb, ca]))
		draw_line(Vector2(x0, y), Vector2(x0 + L, y), Color(c, 0.25 * alpha), h * 3)
	func _set_p(v: float) -> void:
		prog = v
		queue_redraw()
	func _set_a(v: float) -> void:
		alpha = v
		queue_redraw()

static func slash(host: Control, c: Color, ang: float, big := false) -> void:
	var s := Slash.new()
	s.c = c
	s.big = big
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(s)
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.size = host.size
	s.pivot_offset = host.size / 2
	s.rotation = deg_to_rad(ang)
	s.z_index = 4
	var tw := s.create_tween()
	tw.tween_method(s._set_p, 0.0, 1.0, 0.16)
	tw.tween_method(s._set_a, 1.0, 0.0, 0.29)
	tw.tween_callback(s.queue_free)

## A cherry blossom that drifts down from the top of the screen each time a dojo training finishes. One node for the whole screen.
class DojoRain extends Control:
	var parts: Array = []
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)
	func drop() -> void:
		if parts.size() > 24:
			parts.pop_front()
		var vy := randf_range(85, 115)
		var inv := get_global_transform().affine_inverse()
		var vr := get_viewport_rect()
		var tl: Vector2 = inv * vr.position
		var sz: Vector2 = vr.size
		parts.append({"p": tl + Vector2(randf_range(sz.x * 0.08, sz.x * 0.92), -24.0), "vy": vy,
			"t": 0.0, "life": (sz.y + 60.0) / vy, "sway": randf_range(1.1, 1.7), "amp": randf_range(28, 46),
			"ph": randf() * TAU, "spin": randf_range(-1.4, 1.4), "r": randf_range(16, 21),
			"c": [Color("#ffc4d6"), Color("#ffb3c9"), Color("#fdd5e1"), Color("#f7a8c0")].pick_random()})
		set_process(true)
	func _process(d: float) -> void:
		var keep: Array = []
		for p in parts:
			p["t"] += d
			if p["t"] >= p["life"]:
				continue
			p["p"].y += p["vy"] * d
			keep.append(p)
		parts = keep
		queue_redraw()
		if parts.is_empty():
			set_process(false)
	func _draw() -> void:
		for p in parts:
			var t: float = p["t"]
			var a := clampf(t / 0.4, 0, 1) * clampf((p["life"] - t) / 0.6, 0, 1)
			var pos: Vector2 = p["p"] + Vector2(sin(t * p["sway"] + p["ph"]) * p["amp"], 0)
			var ang: float = t * p["spin"] + sin(t * p["sway"] * 1.3 + p["ph"]) * 0.5
			# tilt as it flutters, so it reads as a flower turning in the air
			var tilt := 0.65 + 0.35 * absf(cos(t * p["sway"] * 0.9 + p["ph"]))
			draw_set_transform(pos, ang, Vector2(1.0, tilt))
			var r: float = p["r"]
			var c: Color = p["c"]
			c.a = a
			var edge := Color(c.darkened(0.18), a)
			for i in 5:
				var th := -PI / 2 + i * TAU / 5.0
				var dir := Vector2(cos(th), sin(th))
				var side := Vector2(-dir.y, dir.x)
				var pts := PackedVector2Array()
				# petal: rounded body with the small notch at its tip that sakura petals have
				for k in 9:
					var u := float(k) / 8.0
					var w := sin(u * PI) * r * 0.42 * (1.0 if u < 0.9 else 0.8)
					pts.append(dir * (r * 0.15 + u * r * 0.85) + side * w)
				pts.append(dir * r * 0.88)
				for k in range(8, -1, -1):
					var u := float(k) / 8.0
					var w := sin(u * PI) * r * 0.42 * (1.0 if u < 0.9 else 0.8)
					pts.append(dir * (r * 0.15 + u * r * 0.85) - side * w)
				draw_colored_polygon(pts, c)
				draw_polyline(pts, edge, 1.0, true)
			draw_circle(Vector2.ZERO, r * 0.22, Color(0.93, 0.45, 0.55, a))
			for i in 5:
				var th := -PI / 2 + PI / 5.0 + i * TAU / 5.0
				draw_circle(Vector2(cos(th), sin(th)) * r * 0.34, r * 0.07, Color(0.95, 0.78, 0.3, a))
			draw_set_transform(Vector2.ZERO)

static func dojo_rain(host: Control) -> void:
	var rain: DojoRain = host.get_node_or_null("dojo_rain")
	if rain == null:
		rain = DojoRain.new()
		rain.name = "dojo_rain"
		rain.z_index = 40
		host.add_child(rain)
		rain.set_anchors_preset(Control.PRESET_FULL_RECT)
	rain.drop()

## A soft round glow drawn as faint rings: brightest in the middle, fading to nothing at the edge.
class Glow extends Control:
	var color := Color(1, 0.7, 0.3)
	var peak := 0.42
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := minf(size.x, size.y) / 2
		var n := 56
		for i in n:
			var k := 1.0 - float(i) / n
			# each ring adds a little, so the middle builds up to the peak
			draw_circle(size / 2, r * k, Color(color, peak / n * 1.6 * (1.0 - k * 0.35)))

## Sparks flying out from the middle of a node.
class Burst extends Control:
	var parts: Array = []
	var t := 0.0
	func _process(d: float) -> void:
		t += d
		if t > 0.95:
			queue_free()
		queue_redraw()
	func _draw() -> void:
		var k := clampf(t / 0.9, 0, 1)
		var e := 1.0 - pow(1.0 - k, 3)
		for p in parts:
			var pos: Vector2 = size / 2 + p["v"] * e
			var r := 4.0 * (1.0 - 0.8 * e)
			draw_circle(pos, r * 2.2, Color(p["c"], 0.25 * (1 - k)))
			draw_circle(pos, r, Color(p["c"], 1 - k))

## Visual settings from the menu (kept in G.M, on unless turned off).
static func on(key: String) -> bool:
	return int(G.M.get(key, 1)) == 1

static func burst(host: Control, c: Color, n: int) -> void:
	if not on("vsp"):
		return
	var b := Burst.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in n:
		var a := randf() * TAU
		var d := 50 + randf() * 100
		b.parts.append({"v": Vector2(cos(a), sin(a)) * d, "c": c})
	host.add_child(b)
	b.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.size = host.size
	b.z_index = 5

## A damage number that floats up and fades.
static func num(host: Control, t: String, c: Color, big := false) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_font_size_override("font_size", 34 if big else 24)
	l.add_theme_font_override("font", UITheme.bold)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 6
	host.add_child(l)
	l.reset_size()
	l.position = Vector2(host.size.x / 2 - l.size.x / 2, host.size.y * 0.18)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 56, 0.9).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.9)
	tw.tween_callback(l.queue_free)

## A coloured flash over a node.
static func flash(host: Control, c: Color, dur := 0.5) -> void:
	if not on("vfl"):
		return
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.z_index = 7
	host.add_child(r)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.size = host.size
	var tw := r.create_tween()
	tw.tween_property(r, "modulate:a", 0.0, dur)
	tw.tween_callback(r.queue_free)

## Shakes a node about its place.
static func quake(n: Control) -> void:
	if not on("vsh"):
		return
	var p := n.position
	var tw := n.create_tween()
	for o in [Vector2(-7, 3), Vector2(7, -3), Vector2(-4, 2), Vector2(3, -1), Vector2.ZERO]:
		tw.tween_property(n, "position", p + o, 0.06)

## The treasure chest (120 x 100 drawing units), with a lid that swings open.
## A lacquered treasure box (in the style of a karabitsu): black-lacquer body in the chest's colour,
## gold corner fittings, a round crest plate tied with a red cord, and a lid that lifts away.
class Chest extends Control:
	var a := Color("#b87333")   # main lacquer colour
	var d := Color("#7a4a22")   # deep shade
	var lid := 0.0       # 0 shut, 1 open
	var glow := 0.0      # light spilling out of the open box
	func _draw() -> void:
		var k := size.x / 120.0
		var base := Vector2(0, size.y - 100 * k)
		draw_set_transform(base, 0, Vector2(k, k))
		var gold := Color("#e9c46a")
		var gold_d := Color("#a8842a")
		var ink := Color("#160b09")
		var body_top := a.lerp(Color.WHITE, 0.12)
		var body_bot := d.lerp(ink, 0.35)
		# shadow and legs
		_ellipse(Vector2(60, 95), 52, 6, Color(0, 0, 0, 0.35))
		for x in [20.0, 92.0]:
			draw_colored_polygon(PackedVector2Array([Vector2(x, 84), Vector2(x + 8, 84), Vector2(x + 7, 94), Vector2(x + 1, 94)]), ink)
			draw_rect(Rect2(x, 90, 8, 2), gold_d)
		# body with a lacquer sheen
		var bp := PackedVector2Array([Vector2(12, 50), Vector2(108, 50), Vector2(106, 88), Vector2(14, 88)])
		draw_polygon(bp, PackedColorArray([body_top, body_top, body_bot, body_bot]))
		draw_polygon(PackedVector2Array([Vector2(18, 52), Vector2(40, 52), Vector2(30, 86), Vector2(22, 86)]), PackedColorArray([Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.08)]))
		# maki-e waves in faint gold
		for row in 2:
			for i in 6 - row:
				var c := Vector2(22 + i * 16 + row * 8, 80 - row * 7)
				draw_arc(c, 6, PI, TAU, 10, Color(gold, 0.22), 1.0, true)
		# gold bands and corner fittings
		draw_rect(Rect2(12, 50, 96, 3), gold)
		draw_rect(Rect2(14, 85, 92, 3), gold_d)
		for cx in [12.0, 98.0]:
			draw_rect(Rect2(cx, 50, 10, 4), gold)
			draw_rect(Rect2(cx + (0.0 if cx < 50 else 6.0), 50, 4, 12), gold)
			draw_rect(Rect2(cx + (2.0 if cx < 50 else 0.0), 78, 8, 10), gold_d)
		# open-box light
		if lid > 0.02:
			var ga := clampf(lid * 1.4, 0, 1) * (0.7 + 0.3 * glow)
			draw_polygon(PackedVector2Array([Vector2(16, 49), Vector2(104, 49), Vector2(98, 44), Vector2(22, 44)]), PackedColorArray([Color(1, 0.95, 0.7, ga), Color(1, 0.95, 0.7, ga), Color(1, 1, 0.9, ga), Color(1, 1, 0.9, ga)]))
			draw_polygon(PackedVector2Array([Vector2(24, 46), Vector2(96, 46), Vector2(110, -40), Vector2(10, -40)]), PackedColorArray([Color(1, 0.93, 0.6, 0.45 * ga), Color(1, 0.93, 0.6, 0.45 * ga), Color(1, 0.93, 0.6, 0.0), Color(1, 0.93, 0.6, 0.0)]))
		# crest plate with a red cord and tassel
		draw_line(Vector2(60, 46), Vector2(60, 62), Color("#b3261e"), 3)
		_crest(Vector2(60, 64), 9, gold, gold_d, ink)
		var cord := Color("#c0392b")
		draw_polyline(PackedVector2Array([Vector2(56, 70), Vector2(52, 76), Vector2(54, 80)]), cord, 2, true)
		draw_polyline(PackedVector2Array([Vector2(64, 70), Vector2(68, 77), Vector2(66, 81)]), cord, 2, true)
		draw_colored_polygon(PackedVector2Array([Vector2(52, 80), Vector2(56, 80), Vector2(57, 88), Vector2(51, 88)]), cord)
		draw_colored_polygon(PackedVector2Array([Vector2(64, 81), Vector2(68, 81), Vector2(69, 89), Vector2(63, 89)]), cord)
		# lid: lifts and tips back as it opens
		var up := -26.0 * lid
		var squash := 1.0 - 0.55 * lid
		var t := Transform2D(0.0, Vector2(k, k), 0.0, base) * Transform2D(0.0, Vector2(0, 50 + up)) * Transform2D(0.0, Vector2(1.0, squash), 0.0, Vector2.ZERO) * Transform2D(0.0, Vector2(0, -50))
		draw_set_transform_matrix(t)
		var lp := PackedVector2Array([Vector2(8, 50), Vector2(8, 38)])
		lp.append_array(P.quad(Vector2(8, 38), Vector2(10, 28), Vector2(24, 27), 6))
		lp.append_array(P.quad(Vector2(96, 27), Vector2(110, 28), Vector2(112, 38), 6))
		lp.append(Vector2(112, 50))
		var lc := PackedColorArray()
		for q in lp:
			lc.append(body_top.lerp(Color.WHITE, 0.1) if q.y < 34 else d)
		draw_polygon(lp, lc)
		draw_rect(Rect2(8, 47, 104, 3), gold)
		draw_rect(Rect2(14, 30, 92, 2), Color(gold, 0.85))
		for cx in [8.0, 100.0]:
			draw_rect(Rect2(cx, 30, 12, 4), gold)
			draw_rect(Rect2(cx + (0.0 if cx < 50 else 8.0), 30, 4, 18), gold)
		# small kamon on the lid
		draw_circle(Vector2(60, 39), 5, Color(gold, 0.9))
		draw_circle(Vector2(60, 39), 3.2, d)
		for i in 3:
			var ang := TAU * i / 3.0 - PI / 2
			draw_circle(Vector2(60, 39) + Vector2(cos(ang), sin(ang)) * 1.6, 1.1, gold)
	func _crest(c: Vector2, r: float, g: Color, gd: Color, ink: Color) -> void:
		draw_circle(c, r + 1.5, gd)
		draw_circle(c, r, g)
		draw_circle(c, r * 0.62, ink)
		# three-comma crest (mitsudomoe), simplified
		for i in 3:
			var ang := TAU * i / 3.0 + glow * 0.0
			var p := c + Vector2(cos(ang), sin(ang)) * r * 0.3
			draw_circle(p, r * 0.22, g)
			draw_arc(p, r * 0.32, ang + 0.6, ang + 2.2, 6, g, 1.4, true)
	func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 24:
			var t := TAU * i / 24.0
			pts.append(c + Vector2(cos(t) * rx, sin(t) * ry))
		draw_colored_polygon(pts, col)
	func set_lid(v: float) -> void:
		lid = v
		queue_redraw()
	func set_glow(v: float) -> void:
		glow = v
		queue_redraw()

## One slot-machine reel: item names whirl down past a window until stop_on() lands it on the prize.
class Reel extends Control:
	## One slot-machine reel. Item names (in their rarity colours) whirl past; stop_on() then slows it
	## like a prize wheel, each name crawling by a little slower, until it settles on the prize.
	signal landed
	signal tick           # a new name passed the window (for the clicking sound)
	var pool := []        # [text, colour] pairs to whirl through
	var la: Label
	var lb: Label
	var fsz := 13
	var running := false  # set true when the chest opens
	var speed := 15.0     # names per second while spinning freely
	var pos := 0.0        # how far the reel has turned, in names
	var cards := {}       # name index -> [text, colour]
	var fin := []
	var stage := 0        # 0 spinning, 1 slowing toward the prize, 3 landed
	var p0 := 0.0
	var dist := 0.0
	var dur := 2.0
	var t := 0.0
	var vel := 0.0
	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		la = _mk()
		lb = _mk()
	func _mk() -> Label:
		var l := Label.new()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_font_override("font", UITheme.bold)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		l.add_theme_constant_override("outline_size", 3)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		return l
	func _ready() -> void:
		for l in [la, lb]:
			l.add_theme_font_size_override("font_size", fsz)
		la.text = "?"
		la.add_theme_color_override("font_color", Color("#c9a227"))
		la.add_theme_font_size_override("font_size", 30)
		la.size = size
		resized.connect(func():
			if not running or stage >= 3:
				la.size = size
				lb.size = size)
		lb.text = ""
	func _card(k: int) -> Array:
		if not cards.has(k):
			if stage >= 1 and k == int(p0 + dist + 0.5) and not fin.is_empty():
				cards[k] = fin
			else:
				cards[k] = pool.pick_random() if not pool.is_empty() else ["", Color.WHITE]
		return cards[k]
	func _show(l: Label, c: Array) -> void:
		l.text = str(c[0])
		l.add_theme_color_override("font_color", c[1])
	## Start slowing down; the prize arrives after `secs` seconds of easing.
	func stop_on(text: String, c: Color, secs := 2.0) -> void:
		if stage != 0:
			return
		fin = [text, c]
		stage = 1
		p0 = pos
		# ease-out cubic starts at 3 * dist / dur names per second: match the current speed
		dist = maxf(3.0, round(speed * secs / 3.0 + fmod(pos, 1.0)) - fmod(pos, 1.0))
		dur = 3.0 * dist / speed
		t = 0.0
		var k := int(p0 + dist + 0.5)
		cards[k] = fin
	func now() -> void:
		## Lands at once (for Skip).
		if stage >= 3:
			return
		fin = fin if not fin.is_empty() else ["", Color.WHITE]
		_show(la, fin)
		la.add_theme_font_size_override("font_size", fsz)
		stage = 3
		_lay(0.0, 1.0)
		landed.emit()
	func _process(delta: float) -> void:
		if stage >= 3 or size.y <= 0 or not running:
			return
		if la.text == "?":
			la.add_theme_font_size_override("font_size", fsz)
		var before := int(floor(pos))
		var a := 0.65
		if stage == 0:
			pos += speed * delta
		else:
			t = minf(dur, t + delta)
			var u := t / dur
			pos = p0 + dist * (1.0 - pow(1.0 - u, 3.0))
			a = lerpf(1.0, 0.65, clampf(pow(1.0 - u, 2.0) * 3.0, 0.0, 1.0))
		if int(floor(pos)) != before:
			tick.emit()
		var k := int(floor(pos))
		var f := pos - k
		if stage == 1 and t >= dur:
			stage = 3
			_show(la, fin)
			_lay(0.0, 1.0)
			var tw := create_tween()
			la.position.y = 8
			tw.tween_property(la, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			landed.emit()
			return
		_show(la, _card(k))
		_show(lb, _card(k + 1))
		_lay(f * size.y, a)
	func _lay(off: float, a: float) -> void:
		for l in [la, lb]:
			l.size = size
			l.modulate.a = a
		la.position = Vector2(0, off)
		lb.position = Vector2(0, off - size.y)

## A soft round glow (for the chest aura).
static func glow_texture(c: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, c)
	g.set_color(1, Color(c, 0))
	g.set_offset(1, 0.65)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 256
	t.height = 256
	return t

## The temple roof edge and red lantern at the top of the page.
## The round lacquer menu button in the top corner: three gold bars in a gold ring.
class MenuIcon extends Button:
	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(58, 58)
		size = Vector2(58, 58)
		tooltip_text = "Menu"
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		var c := size / 2
		var r := minf(size.x, size.y) / 2 - 2
		var down := is_pressed() or button_pressed
		draw_circle(c + Vector2(0, 3), r, Color(0, 0, 0, 0.3))
		draw_circle(c, r, Color("#5a0f0c") if down else (Color("#8a1a14") if is_hovered() else Color("#7a1512")))
		draw_arc(c, r - 1.5, 0, TAU, 48, Color("#c9a227"), 3.0, true)
		draw_arc(c, r - 6, 0, TAU, 48, Color("#c9a227", 0.35), 1.0, true)
		for i in 3:
			var y := c.y + (i - 1) * 9.0
			draw_line(Vector2(c.x - 12, y), Vector2(c.x + 12, y), Color("#f3d77a"), 3.2, true)

class Header extends Control:
	func _draw() -> void:
		var w := size.x
		var k := w / 800.0
		var dark := Color("#1c1210")
		var gold := Color("#c9a227")
		var red := Color("#7a1512")
		var roof := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, 22)])
		roof.append_array(P.quad(Vector2(w, 22), Vector2(w - 10 * k, 30), Vector2(w - 20 * k, 34), 6))
		roof.append(Vector2(20 * k, 34))
		roof.append_array(P.quad(Vector2(20 * k, 34), Vector2(10 * k, 30), Vector2(0, 22), 6))
		draw_colored_polygon(roof, dark)
		draw_rect(Rect2(0, 30, w, 5), gold)
		draw_rect(Rect2(0, 35, w, 11), red)
		draw_line(Vector2(0, 40), Vector2(w, 40), Color(gold, 0.6), 1)
		# lantern (84 x 130 units) hanging in the middle
		var lx := w / 2 - 42
		var ly := 30.0
		draw_set_transform(Vector2(lx, ly + 6), 0, Vector2.ONE)
		draw_rect(Rect2(36, 0, 12, 14), Color(0, 0, 0, 0.0))
		draw_set_transform(Vector2(lx, ly), 0, Vector2.ONE)
		draw_rect(Rect2(36, 0, 12, 14), dark)
		draw_rect(Rect2(18, 12, 48, 9), dark)
		var body := PackedVector2Array()
		body.append_array(P.quad(Vector2(14, 22), Vector2(42, 12), Vector2(70, 22), 8))
		body.append_array(P.quad(Vector2(70, 22), Vector2(82, 66), Vector2(70, 108), 10))
		body.append_array(P.quad(Vector2(70, 108), Vector2(42, 118), Vector2(14, 108), 8))
		body.append_array(P.quad(Vector2(14, 108), Vector2(2, 66), Vector2(14, 22), 10))
		draw_colored_polygon(body, Color("#d42a1e"))
		for row in [[22, 12, 22], [40, 30, 40], [66, 56, 66], [92, 82, 92], [108, 98, 108]]:
			var xs := 14.0 if row[0] in [22, 108] else (12.0 if row[0] in [40, 92] else 10.0)
			draw_polyline(P.quad(Vector2(xs, row[0]), Vector2(42, row[1]), Vector2(84 - xs, row[2]), 10), red, 1.3, true)
		draw_rect(Rect2(18, 104, 48, 12), dark)
		draw_rect(Rect2(38, 116, 8, 14), gold)
		var f: Font = UITheme.title
		for i in 2:
			var ch: String = ["雷", "門"][i]
			var sz := 20
			var ws := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz)
			draw_string(f, Vector2(42 - ws.x / 2, 46 + 28 * i), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, dark)

## A side pagoda silhouette (150 x 300 units).
class Pagoda extends Control:
	func _draw() -> void:
		var k := size.y / 300.0
		draw_set_transform(Vector2.ZERO, 0, Vector2(k, k))
		var dk := Color("#1c1210")
		var r1 := Color("#8d1a14")
		var r2 := Color("#a81d17")
		var gold := Color("#c9a227")
		draw_rect(Rect2(72, 0, 6, 40), dk)
		draw_colored_polygon(PackedVector2Array([Vector2(75, 36), Vector2(45, 60), Vector2(105, 60)]), dk)
		draw_colored_polygon(PackedVector2Array([Vector2(75, 60), Vector2(41, 68), Vector2(109, 68)]), dk)
		draw_colored_polygon(PackedVector2Array([Vector2(30, 68), Vector2(120, 68), Vector2(132, 82), Vector2(18, 82)]), dk)
		draw_rect(Rect2(42, 82, 66, 26), r1)
		draw_colored_polygon(PackedVector2Array([Vector2(26, 108), Vector2(124, 108), Vector2(138, 124), Vector2(12, 124)]), dk)
		draw_rect(Rect2(38, 124, 74, 28), r2)
		draw_colored_polygon(PackedVector2Array([Vector2(20, 152), Vector2(130, 152), Vector2(146, 170), Vector2(4, 170)]), dk)
		draw_rect(Rect2(34, 170, 82, 30), r1)
		draw_colored_polygon(PackedVector2Array([Vector2(14, 200), Vector2(136, 200), Vector2(150, 220), Vector2(0, 220)]), dk)
		draw_rect(Rect2(28, 220, 94, 80), r2)
		draw_colored_polygon(PackedVector2Array([Vector2(8, 220), Vector2(142, 220), Vector2(150, 232), Vector2(0, 232)]), dk)
		for rc in [Rect2(50, 90, 8, 12), Rect2(92, 90, 8, 12), Rect2(46, 132, 8, 14), Rect2(96, 132, 8, 14), Rect2(66, 260, 18, 40)]:
			draw_rect(rc, gold)

## Painted trimmings for a paper card: a gold inner frame with corner brackets, a sprig of pine or
## bamboo tucked over one top corner and cherry blossoms or maple leaves at the bottom corner on the
## same side. Cards take turns, left then right, so neighbours' trimmings never meet in the gap.
## Shapes are drawn in corner space: +x runs into the card, -x and -y stick out past its edge.
class Deco extends Control:
	var kind := 0          # 0 pine + blossoms (left), 1 bamboo + maple (right), 2 pine + maple (left), 3 bamboo + blossoms (right)
	var ml := 14.0
	var mt := 12.0
	const S := 1.45
	const LEAF := Color("#5a8a3c")
	const LEAF_D := Color("#355a26")
	const LEAF_L := Color("#8fbf5e")
	const BARK := Color("#6b4423")
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		var sb = get_parent().get_theme_stylebox("panel")
		if sb:
			ml = sb.content_margin_left
			mt = sb.content_margin_top
		get_parent().resized.connect(queue_redraw)
	func _draw() -> void:
		var r := Rect2(-ml, -mt, size.x + ml * 2, size.y + mt * 2)
		# inner frame and corner brackets, like a mounted scroll
		draw_rect(r.grow(-4), Color(UITheme.RIM, 0.28), false, 1.0)
		var b := Color(UITheme.RIM, 0.7)
		for cx in [0, 1]:
			for cy in [0, 1]:
				var p := Vector2(r.position.x + 7 + cx * (r.size.x - 14), r.position.y + 7 + cy * (r.size.y - 14))
				var dx: float = 10.0 * (1 - 2 * cx)
				var dy: float = 10.0 * (1 - 2 * cy)
				draw_polyline(PackedVector2Array([p + Vector2(dx, 0), p, p + Vector2(0, dy)]), b, 1.6)
		var right := kind % 2 == 1
		var fx := -1.0 if right else 1.0
		var x := r.end.x if right else r.position.x
		draw_set_transform(Vector2(x, r.position.y), 0.0, Vector2(fx * S, S))
		if kind == 0 or kind == 2:
			_pine()
		else:
			_bamboo()
		draw_set_transform(Vector2(x, r.end.y), 0.0, Vector2(fx * S, -S))
		if kind == 0 or kind == 3:
			_blossoms()
		else:
			_maple()
		draw_set_transform(Vector2.ZERO)
	# a stylised pine bough: a twig with rounded fans of needles, as on folding screens
	func _pine() -> void:
		draw_polyline(PackedVector2Array([Vector2(36, -5), Vector2(20, -4), Vector2(6, -1), Vector2(-2, 8), Vector2(-4, 20)]), BARK, 2.4, true)
		for c in [[Vector2(-3, 17), 7.0], [Vector2(33, -8), 7.0], [Vector2(18, -9), 9.0], [Vector2(3, -2), 10.5]]:
			_fan(c[0], c[1])
	func _fan(c: Vector2, rad: float) -> void:
		var pts := PackedVector2Array()
		for i in 13:
			var a := PI + PI * i / 12.0
			pts.append(c + Vector2(cos(a) * rad, sin(a) * rad * 0.8))
		pts.append(c + Vector2(rad * 0.7, rad * 0.18))
		pts.append(c + Vector2(-rad * 0.7, rad * 0.18))
		draw_colored_polygon(pts, LEAF)
		for i in 7:
			var a := PI + PI * (i + 0.5) / 7.0
			draw_line(c + Vector2(0, rad * 0.1), c + Vector2(cos(a) * rad * 0.92, sin(a) * rad * 0.74), LEAF_D, 0.8, true)
		var hi := PackedVector2Array()
		for i in 7:
			var a := PI * 1.2 + PI * 0.6 * i / 6.0
			hi.append(c + Vector2(cos(a) * rad * 0.8, sin(a) * rad * 0.64))
		draw_polyline(hi, LEAF_L, 1.1, true)
		pts.append(pts[0])
		draw_polyline(pts, LEAF_D, 0.9, true)
	# bamboo: a short stalk with a node and a spray of slim leaves
	func _bamboo() -> void:
		draw_line(Vector2(-12, 10), Vector2(-1, -15), Color("#7aa04a"), 3.2, true)
		draw_line(Vector2(-10, 3), Vector2(-6, 2), Color("#4e6e2c"), 1.6, true)
		for l in [[Vector2(-3, -9), -2.1, 18.0], [Vector2(-3, -9), -1.55, 26.0], [Vector2(-3, -9), -1.0, 27.0], [Vector2(-3, -9), -0.45, 22.0], [Vector2(-8, 1), -2.6, 12.0]]:
			var a: float = l[1]
			_leaf(l[0], Vector2(cos(a), sin(a)), l[2], 4.0, LEAF if l[2] > 20.0 else LEAF_L.darkened(0.1))
	func _leaf(base: Vector2, d: Vector2, ln: float, w: float, col: Color) -> void:
		var n := Vector2(-d.y, d.x)
		var pts := PackedVector2Array()
		for i in 9:
			var t := i / 8.0
			pts.append(base + d * ln * t + n * sin(t * PI) * w * (1.0 - t * 0.35))
		for i in range(7, 0, -1):
			var t := i / 8.0
			pts.append(base + d * ln * t - n * sin(t * PI) * w * 0.8 * (1.0 - t * 0.35))
		draw_colored_polygon(pts, col)
		draw_line(base, base + d * ln * 0.9, col.darkened(0.3), 0.8, true)
	func _blossoms() -> void:
		draw_polyline(PackedVector2Array([Vector2(30, -3), Vector2(16, -4), Vector2(4, -1), Vector2(-5, 6)]), BARK, 1.8, true)
		for f in [[Vector2(4, -3), 6.5], [Vector2(19, -6), 5.0], [Vector2(-5, 7), 4.5]]:
			_flower(f[0], f[1])
		draw_circle(Vector2(31, -4), 2.0, Color("#e98ea4"))
		draw_circle(Vector2(26, -8), 1.6, Color("#f2a9bb"))
	func _flower(c: Vector2, s: float) -> void:
		for i in 5:
			var a := -PI / 2 + TAU * i / 5.0
			draw_circle(c + Vector2(cos(a), sin(a)) * s * 0.62, s * 0.5, Color("#f7c4cf"))
		for i in 5:
			var a := -PI / 2 + TAU * i / 5.0
			draw_circle(c + Vector2(cos(a), sin(a)) * s * 0.74, s * 0.22, Color(1, 1, 1, 0.55))
		draw_circle(c, s * 0.28, Color("#d9557a"))
	func _maple() -> void:
		draw_polyline(PackedVector2Array([Vector2(28, -2), Vector2(14, -3), Vector2(2, 0)]), BARK, 1.6, true)
		for f in [[Vector2(3, -2), 7.5, 0.3, "#c8442f"], [Vector2(17, -7), 6.0, -0.5, "#e07b2a"], [Vector2(-5, 7), 5.5, 0.9, "#b8322a"]]:
			_momiji(f[0], f[1], f[2], Color(f[3]))
	func _momiji(c: Vector2, s: float, rot: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 14:
			var a := rot - PI / 2 + TAU * i / 14.0
			var rr := s if i % 2 == 0 else s * 0.42
			if i == 7:
				rr = s * 0.3
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, col)
		draw_line(c, c + Vector2(cos(rot + PI / 2), sin(rot + PI / 2)) * s * 0.9, col.darkened(0.35), 1.0, true)

## A round family crest (mon) in a rarity colour with a kanji in the middle, for gear.
class Mon extends Control:
	var k := "刀"
	var c := Color.WHITE
	func _init() -> void:
		custom_minimum_size = Vector2(38, 38)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var ctr := Vector2(19, 19)
		draw_circle(ctr + Vector2(0, 1.5), 18, Color(0, 0, 0, 0.15))
		draw_circle(ctr, 18, c.darkened(0.25))
		draw_circle(ctr, 15.5, c)
		draw_arc(ctr, 13, 0, TAU, 40, Color(1, 1, 1, 0.45), 1.2, true)
		var f: Font = UITheme.title
		var fs := 19
		var w := f.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(ctr.x - w / 2, ctr.y + fs * 0.36), k, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#fffaf0"))

## Three torn claw marks across the ambush band, like a blade raked through it.
class Claw extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		for i in 3:
			var x0 := w * (0.52 + 0.09 * i)
			var a := Vector2(x0, h * 0.08)
			var b := Vector2(x0 + w * 0.12, h * 0.94)
			var dir := (b - a).normalized()
			var nrm := Vector2(-dir.y, dir.x)
			var pts := PackedVector2Array()
			var segs := 10
			for k in segs + 1:
				var u := float(k) / segs
				var wdt := 5.0 * sin(PI * u)
				pts.append(a.lerp(b, u) + nrm * wdt)
			for k in range(segs, -1, -1):
				var u := float(k) / segs
				var wdt := 5.0 * sin(PI * u)
				pts.append(a.lerp(b, u) - nrm * wdt * 0.3)
			draw_colored_polygon(pts, Color(0.12, 0.0, 0.0, 0.45))
			draw_polyline(PackedVector2Array([a + nrm * 2, b + nrm * 2]), Color(1, 0.55, 0.45, 0.18), 1.5)
