class_name StageFX
extends RefCounted
## The look of the duel stage: one day across a run (dawn in the first realm, morning rain,
## sunset over the fire realm, dusk on the wind and moonlight in the void), sun shafts and dust,
## rain with puddles, braziers and heat shimmer, cold breath, ink strokes on every swing, a seal
## on critical hits, kago light on the armour, and the page peeling away between realms.
## "gfx" in G.M picks Full or Calm graphics: Calm runs at 30 frames a second and skips the costly
## parts (reflections, shimmer, long shafts), so phones stay smooth and cool.

const SKY := preload("res://shaders/stage_sky.gdshader")
const RAIN := preload("res://shaders/stage_rain.gdshader")
const PEEL := preload("res://shaders/stage_peel.gdshader")

## The five realms of seven stages each follow the five rings, and the day moves on with them.
const REALMS := [
	{"k": "地", "n": "Dawn", "lo": Color(0.10, 0.09, 0.17), "mid": Color(0.80, 0.52, 0.55), "hi": Color(1.0, 0.95, 0.84), "mix": 0.92, "gam": 1.0,
		"rays": 0.55, "rc": Color(1.0, 0.86, 0.72), "dust": 1.0, "mist": 0.55, "mc": Color(0.98, 0.86, 0.86)},
	{"k": "水", "n": "Morning rain", "lo": Color(0.06, 0.08, 0.11), "mid": Color(0.36, 0.43, 0.49), "hi": Color(0.80, 0.85, 0.88), "mix": 0.96, "gam": 0.8,
		"rays": 0.0, "rc": Color(0.8, 0.85, 0.9), "dust": 0.0, "mist": 0.45, "mc": Color(0.62, 0.68, 0.73), "rain": true},
	{"k": "火", "n": "Sunset", "lo": Color(0, 0, 0), "mid": Color(0.5, 0.5, 0.5), "hi": Color(1, 1, 1), "mix": 0.0, "gam": 1.0,
		"rays": 0.42, "rc": Color(1.0, 0.7, 0.42), "dust": 0.7, "mist": 0.0, "mc": Color(1, 1, 1), "fire": true},
	{"k": "風", "n": "Dusk", "lo": Color(0.07, 0.06, 0.13), "mid": Color(0.37, 0.30, 0.52), "hi": Color(1.0, 0.74, 0.52), "mix": 0.9, "gam": 1.3,
		"rays": 0.3, "rc": Color(1.0, 0.74, 0.58), "dust": 1.0, "mist": 0.22, "mc": Color(0.55, 0.46, 0.66)},
	{"k": "空", "n": "Moonlight", "lo": Color(0.02, 0.025, 0.05), "mid": Color(0.10, 0.14, 0.27), "hi": Color(0.66, 0.75, 0.95), "mix": 1.0, "gam": 2.2,
		"rays": 0.22, "rc": Color(0.72, 0.8, 1.0), "dust": 0.5, "mist": 0.25, "mc": Color(0.35, 0.42, 0.6), "night": true},
]

static func calm() -> bool:
	return str(G.M.get("gfx", "full")) == "calm"

static func set_calm(on: bool) -> void:
	G.M["gfx"] = "calm" if on else "full"
	apply_fps()

## Calm graphics hold the game to 30 frames a second.
static func apply_fps() -> void:
	Engine.max_fps = 30 if calm() else 0

static func realm_of(st: int) -> int:
	return clampi(int((st - 1) / D.BE), 0, 4)

static func realm_name(r: int) -> String:
	return REALMS[clampi(r, 0, 4)]["n"]

static func _v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

static func _grade_into(m: ShaderMaterial, R: Dictionary) -> void:
	m.set_shader_parameter("g_lo", _v3(R["lo"]))
	m.set_shader_parameter("g_mid", _v3(R["mid"]))
	m.set_shader_parameter("g_hi", _v3(R["hi"]))
	m.set_shader_parameter("g_mix", R["mix"])
	m.set_shader_parameter("g_gamma", R["gam"])

## The backdrop's material for a realm.
static func sky_material(r: int) -> ShaderMaterial:
	var R: Dictionary = REALMS[clampi(r, 0, 4)]
	var m := ShaderMaterial.new()
	m.shader = SKY
	_grade_into(m, R)
	m.set_shader_parameter("rays", R["rays"])
	m.set_shader_parameter("ray_col", _v3(R["rc"]))
	m.set_shader_parameter("samples", 8 if calm() else 20)
	m.set_shader_parameter("dust", R["dust"])
	m.set_shader_parameter("mist", R["mist"])
	m.set_shader_parameter("mist_col", _v3(R["mc"]))
	m.set_shader_parameter("night", 1.0 if R.get("night", false) else 0.0)
	m.set_shader_parameter("fire", 1.0 if R.get("fire", false) else 0.0)
	m.set_shader_parameter("shimmer", 0.0 if calm() else 1.0)
	return m

static var _rain_full: Shader
## The rain layer for the water realm. Full graphics add the fighters' reflections.
static func rain_material(r: int, sky: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if calm():
		m.shader = RAIN
	else:
		if _rain_full == null:
			_rain_full = Shader.new()
			_rain_full.code = RAIN.code.replace("//@REFLECT", "#define REFLECT")
		m.shader = _rain_full
	_grade_into(m, REALMS[clampi(r, 0, 4)])
	m.set_shader_parameter("sky", sky)
	m.set_shader_parameter("layers", 2 if calm() else 3)
	m.set_shader_parameter("ring_cells", 0 if calm() else 1)
	return m

## Kago light: the colours of the two gods you carry most, and how strongly they shine.
static func kago_light() -> Array:
	if G.S == null:
		return []
	var n := {}
	var total := 0
	for g in D.GOD:
		var k: int = G.god_n(g)
		if k > 0:
			n[g] = k
			total += k
	if total == 0:
		return []
	var gs := n.keys()
	gs.sort_custom(func(a, b): return n[a] > n[b])
	var c1 := Color(D.GOD[gs[0]]["c"])
	var c2 := Color(D.GOD[gs[1]]["c"]) if gs.size() > 1 else c1
	return [c1, c2, minf(0.6, 0.2 + 0.035 * total)]

## The forge level of the blade you carry.
static func forge_level() -> int:
	if G.S == null or not (G.S.get("w") is Dictionary):
		return 0
	return int(G.S["w"].get("f", 0))

# ---------------------------------------------------------------- ink on every swing
## A brush stroke across the one who is struck. It sweeps on in a blink, dries and fades.
## A player's stroke carries a steel glint that grows with the forge, and from +3 the wavy
## temper line (hamon) of a folded blade.
class InkStroke extends Control:
	var edge := Color.WHITE
	var steel := false
	var forge := 0
	var big := false
	var mirror := false
	var prog := 0.0
	var alpha := 1.0
	var seed_i := 0
	var _pts: PackedVector2Array
	var _nrm: PackedVector2Array
	var _wd: PackedFloat32Array
	const N := 30
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func build() -> void:
		var w := size.x
		var h := size.y
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_i
		var a := Vector2(0.02 * w, (0.22 + rng.randf() * 0.1) * h)
		var b := Vector2(0.98 * w, (0.56 + rng.randf() * 0.12) * h)
		var c := Vector2(0.58 * w, (0.06 + rng.randf() * 0.08) * h)
		if mirror:
			a.x = w - a.x
			b.x = w - b.x
			c.x = w - c.x
		var W := w * (0.1 if big else 0.07)
		_pts = PackedVector2Array()
		_nrm = PackedVector2Array()
		_wd = PackedFloat32Array()
		for i in N + 1:
			var t := float(i) / N
			var p := a.lerp(c, t).lerp(c.lerp(b, t), t)
			_pts.append(p)
			# the brush presses in fast and lifts off slowly
			var prof := pow(sin(PI * pow(t, 0.62)), 0.7)
			_wd.append(W * prof * (0.86 + 0.28 * rng.randf()))
		for i in N + 1:
			var d := _pts[mini(i + 1, N)] - _pts[maxi(i - 1, 0)]
			_nrm.append(Vector2(-d.y, d.x).normalized())
	func _band(t0: float, t1: float, k: float, off := 0.0) -> PackedVector2Array:
		var top := PackedVector2Array()
		var bot := PackedVector2Array()
		var i0 := int(floor(t0 * N))
		var i1 := int(ceil(t1 * N))
		for i in range(i0, i1 + 1):
			var hw := _wd[i] * 0.5 * k
			var p := _pts[i] + _nrm[i] * off * _wd[i]
			top.append(p + _nrm[i] * hw)
			bot.append(p - _nrm[i] * hw)
		bot.reverse()
		top.append_array(bot)
		return top
	func _line(t0: float, t1: float, off: float, wave := 0.0, ph := 0.0) -> PackedVector2Array:
		var out := PackedVector2Array()
		var i0 := int(floor(t0 * N))
		var i1 := int(ceil(t1 * N))
		for i in range(i0, i1 + 1):
			var o := off + wave * sin(float(i) * 1.9 + ph)
			out.append(_pts[i] + _nrm[i] * o * _wd[i])
		return out
	## Fills a band as a strip of quads: a tight curve can fold the band's inner edge,
	## which one polygon can't take.
	func _fill(band: PackedVector2Array, col: Color) -> void:
		var n := band.size() / 2
		var cs := PackedColorArray([col, col, col, col])
		for i in n - 1:
			draw_primitive(PackedVector2Array([band[i], band[i + 1], band[2 * n - 2 - i], band[2 * n - 1 - i]]), cs, PackedVector2Array())
	func _draw() -> void:
		if _pts.is_empty() or alpha <= 0.0:
			return
		var head := clampf(prog, 0.0, 1.0)
		if head < 0.05:
			return
		var ink := Color(0.07, 0.05, 0.07, 0.92 * alpha) if steel else Color(0.24, 0.03, 0.03, 0.9 * alpha)
		# a soft coloured glow under the ink
		var glow := _band(0.0, head, 1.9)
		if glow.size() >= 4:
			_fill(glow, Color(edge, 0.26 * alpha))
		# the wet body of the stroke, then a dry-brush tail of single bristles
		var body := _band(0.0, minf(head, 0.74), 1.0)
		if body.size() >= 4:
			_fill(body, ink)
		if head > 0.5:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_i + 7
			for k in 7:
				var off := -0.42 + 0.84 * k / 6.0
				var t_end := minf(head, 0.8 + 0.2 * rng.randf())
				var t0 := 0.55
				while t0 < t_end:
					var t1 := minf(t_end, t0 + 0.06 + 0.12 * rng.randf())
					var seg := _line(t0, t1, off)
					if seg.size() >= 2:
						draw_polyline(seg, ink, maxf(1.0, _wd[int(t0 * N)] * 0.12), true)
					t0 = t1 + 0.02 + 0.05 * rng.randf()
		if steel:
			# the blade's edge catches the light: brighter with each forge level
			var sh := clampf(0.18 + 0.11 * forge, 0.0, 0.95) * alpha
			var el := _line(0.04, minf(head, 0.86), 0.42)
			if el.size() >= 2:
				draw_polyline(el, Color(0.92, 0.96, 1.0, sh), 1.4 + 0.3 * forge, true)
			if forge >= 3:
				# the temper line: a misty wave along the steel
				var hm := _line(0.08, minf(head, 0.78), 0.14, 0.1, float(seed_i % 7))
				if hm.size() >= 2:
					draw_polyline(hm, Color(0.86, 0.9, 0.98, (0.22 + 0.06 * forge) * alpha), 1.2 + 0.25 * forge, true)
			# a glint that runs with the tip, then flares as the stroke lands
			var gi := clampi(int(head * N), 0, N)
			var gp := _pts[gi] + _nrm[gi] * _wd[gi] * 0.42
			var gr := (4.0 + 1.6 * forge) * (1.0 if prog < 1.0 else 1.0 + (1.0 - alpha) * 0.6)
			var gc := Color(1, 1, 1, clampf(0.35 + 0.09 * forge, 0.0, 1.0) * alpha)
			draw_line(gp - Vector2(gr, 0), gp + Vector2(gr, 0), gc, 1.6, true)
			draw_line(gp - Vector2(0, gr), gp + Vector2(0, gr), gc, 1.6, true)
			draw_circle(gp, 1.5 + 0.25 * forge, gc)
		if big and head > 0.7:
			# ink thrown off the brush
			var rng2 := RandomNumberGenerator.new()
			rng2.seed = seed_i + 31
			for k in 9:
				var t := 0.5 + 0.5 * rng2.randf()
				var i := int(t * N)
				var p := _pts[i] + _nrm[i] * _wd[i] * (rng2.randf() * 2.4 - 1.2) + Vector2(rng2.randf() - 0.5, rng2.randf() - 0.5) * 14.0
				draw_circle(p, 1.2 + 2.6 * rng2.randf(), ink)
	func _set_p(v: float) -> void:
		prog = v
		queue_redraw()
	func _set_a(v: float) -> void:
		alpha = v
		queue_redraw()

## A stroke across host (the frame of the one who is struck). mirror makes it sweep right to left.
static func ink(host: Control, edge: Color, mirror: bool, big := false, steel := false, forge := 0) -> void:
	var s := InkStroke.new()
	s.edge = edge
	s.big = big
	s.mirror = mirror
	s.steel = steel
	s.forge = forge
	s.seed_i = randi()
	host.add_child(s)
	s.position = Vector2.ZERO
	s.size = host.size
	s.z_index = 4
	s.build()
	var tw := s.create_tween()
	tw.tween_method(s._set_p, 0.0, 1.0, 0.13).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.16)
	tw.tween_method(s._set_a, 1.0, 0.0, 0.6).set_ease(Tween.EASE_IN)
	tw.tween_callback(s.queue_free)

# ---------------------------------------------------------------- the seal on critical hits
## A vermilion hanko with 極, stamped over the one who is struck.
class Seal extends Control:
	var specks: Array = []
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in 26:
			specks.append([Vector2(randf(), randf()), 0.6 + randf() * 1.8, randf()])
	func _draw() -> void:
		var s := size.x
		var red := Color(0.76, 0.14, 0.11, 0.94)
		var paper := Color(0.96, 0.9, 0.8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		# a square with softly worn corners and edges
		var pts := PackedVector2Array()
		var corners := [Vector2(0, 0), Vector2(s, 0), Vector2(s, s), Vector2(0, s)]
		for k in 4:
			var p0: Vector2 = corners[k]
			var p1: Vector2 = corners[(k + 1) % 4]
			for i in 10:
				var t := float(i) / 10
				var p := p0.lerp(p1, t)
				var inward := (Vector2(s, s) / 2 - p).normalized()
				var r := 0.0
				if i == 0:
					r = s * 0.035
				p += inward * (r + rng.randf() * s * 0.012)
				pts.append(p)
		draw_colored_polygon(pts, red)
		# an inner border cut into the stone
		var b := s * 0.075
		draw_rect(Rect2(b, b, s - 2 * b, s - 2 * b), paper, false, maxf(2.0, s * 0.03))
		var f: Font = UITheme.bold
		var fs := int(s * 0.62)
		var ts := f.get_string_size("極", HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(f, Vector2((s - ts.x) / 2, s * 0.5 + fs * 0.36), "極", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, paper)
		# where the ink didn't take
		for sp in specks:
			draw_circle(sp[0] * s, sp[1] * s / 120.0 * 2.0, Color(paper, 0.35 + 0.4 * sp[2]))

static func seal(stage: Control, over: Control) -> void:
	var sl := Seal.new()
	var s := stage.size.x * 0.2
	sl.size = Vector2(s, s)
	sl.pivot_offset = Vector2(s, s) / 2
	var c := over.position + over.size * Vector2(0.5, 0.3)
	sl.position = c - Vector2(s, s) / 2
	sl.rotation = deg_to_rad(-7.0 + randf() * 4.0)
	sl.z_index = 8
	sl.scale = Vector2(1.6, 1.6)
	sl.modulate.a = 0.0
	stage.add_child(sl)
	var tw := sl.create_tween()
	tw.tween_property(sl, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(sl, "modulate:a", 1.0, 0.06)
	tw.tween_interval(0.42)
	tw.tween_property(sl, "modulate:a", 0.0, 0.55)
	tw.parallel().tween_property(sl, "scale", Vector2(1.05, 1.05), 0.55)
	tw.tween_callback(sl.queue_free)

# ---------------------------------------------------------------- cold breath on void nights
## A small white breath from each fighter in turn, drifting forward and up into the night.
class Breath extends Control:
	var mouth: Callable   # (i) -> Vector2 in this box, or Vector2.INF
	var puffs: Array = []
	var _t := 0.0
	var _who := 0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		_t += delta
		if _t > 1.1:
			_t = randf() * 0.3
			var p: Vector2 = mouth.call(_who)
			if p != Vector2.INF:
				var dir := 1.0 if _who == 0 else -1.0
				puffs.append({"p": p, "v": Vector2(dir * size.x * 0.035, -size.y * 0.02), "age": 0.0, "life": 1.9, "s": randf()})
			_who = 1 - _who
		for q in puffs:
			q["age"] += delta
			q["p"] += q["v"] * delta
			q["v"] *= 0.985
		puffs = puffs.filter(func(q): return q["age"] < q["life"])
		queue_redraw()
	func _draw() -> void:
		var u := size.x / 500.0
		for q in puffs:
			var k: float = q["age"] / q["life"]
			var a := (1.0 - k) * minf(1.0, k * 6.0)
			for j in 4:
				var off := Vector2(cos(j * 2.1 + q["s"] * 6.0), sin(j * 1.7 + q["s"] * 6.0)) * (2.0 + 9.0 * k) * u
				draw_circle(q["p"] + off, (3.0 + 12.0 * k) * u * (1.0 - j * 0.15), Color(0.9, 0.94, 1.0, 0.22 * a))

# ---------------------------------------------------------------- the page peels between realms
## Takes a picture of the screen as it is now, to peel away once the next realm is drawn.
static func grab(n: Node) -> Texture2D:
	var img := n.get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)

## The old page curls up from the bottom corner and lifts away, with a soft rustle of paper,
## and the new realm's name shows on the stage beneath.
static func peel(n: Node, tex: Texture2D, r: int, stage: Control) -> void:
	if tex == null:
		return
	var cl := CanvasLayer.new()
	cl.layer = 90
	n.add_child(cl)
	var cr := ColorRect.new()
	cr.mouse_filter = Control.MOUSE_FILTER_STOP
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = PEEL
	m.set_shader_parameter("page", tex)
	m.set_shader_parameter("p", 0.0)
	cr.material = m
	cl.add_child(cr)
	var vs := n.get_viewport().get_visible_rect().size
	m.set_shader_parameter("aspect", vs.x / maxf(1.0, vs.y))
	A.play("peel")
	var tw := cr.create_tween()
	tw.tween_interval(0.08)
	tw.tween_method(func(v): m.set_shader_parameter("p", v), 0.0, 1.0, 1.15 if not calm() else 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(cl.queue_free)
	if stage and is_instance_valid(stage):
		var R: Dictionary = REALMS[clampi(r, 0, 4)]
		var lb := Label.new()
		lb.text = "%s  %s" % [R["k"], R["n"]]
		lb.add_theme_font_override("font", UITheme.bold)
		lb.add_theme_font_size_override("font_size", 30)
		lb.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
		lb.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.06, 0.8))
		lb.add_theme_constant_override("outline_size", 8)
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.z_index = 9
		lb.modulate.a = 0.0
		stage.add_child(lb)
		lb.reset_size()
		lb.position = Vector2((stage.size.x - lb.size.x) / 2, stage.size.y * 0.12)
		var t2 := lb.create_tween()
		t2.tween_interval(0.7)
		t2.tween_property(lb, "modulate:a", 1.0, 0.5)
		t2.tween_interval(1.3)
		t2.tween_property(lb, "modulate:a", 0.0, 0.8)
		t2.tween_callback(lb.queue_free)
