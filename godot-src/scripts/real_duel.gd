class_name RealDuel
extends Control
## A test duel with the realistic samurai (his ask, Dec 23): a look at the new figures in the game
## before they replace the painted ones. It stands apart from the run: nothing in it is saved.
## Opened from Menu > Visuals. Frames are in art/real/, rendered from the realistic models
## (you: p_<pose>, the rival: r_<pose>; poses chudan guard, jodan raised, strike, gedan follow-through).

const POSES := ["chudan", "jodan", "strike", "gedan"]
const REALM_KANJI := ["地", "水", "火", "風", "空"]

var m                      # main.gd
var realm := 0
var stage: Control
var bg: TextureRect
var rains: Array = []
var feet_y := 0.95
var figs: Array = []       # [you, rival] TextureRects
var tex: Array = [{}, {}]  # pose -> Texture2D
var hp := [100.0, 100.0]
var bars: Array = []
var busy := false
var over := false
var t := 0.0
var home: Array = [Vector2.ZERO, Vector2.ZERO]
var hit_btn: Button
var note: Label

func _init(main) -> void:
	m = main
	name = "real_duel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 70

func _ready() -> void:
	var vs := get_viewport_rect().size
	size = vs
	for i in 2:
		for p in POSES:
			tex[i][p] = load("res://art/real/%s_%s.webp" % ["p" if i == 0 else "r", p])
	var dark := ColorRect.new()
	dark.color = Color(0.06, 0.03, 0.03, 1.0)
	dark.size = vs
	add_child(dark)
	# everything sits on one paper card, like the rest of the game
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UITheme.card_style())
	pc.position = Vector2(vs.x * 0.03, vs.y * 0.04)
	pc.size = Vector2(vs.x * 0.94, 0)
	add_child(pc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	pc.add_child(col)
	var cw := vs.x * 0.94 - 32.0
	var title: Label = m.lbl(col, "Test duel", "H2", true)
	note = m.lbl(col, "A first look at the realistic samurai. Nothing here touches your run.", "Mute", true)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# health
	var hr := HBoxContainer.new()
	hr.add_theme_constant_override("separation", 14)
	col.add_child(hr)
	for i in 2:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hr.add_child(v)
		var n: Label = m.lbl(v, "You" if i == 0 else "Rival", "", false)
		if i == 1:
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var b := ProgressBar.new()
		b.max_value = 100
		b.value = 100
		b.show_percentage = false
		b.custom_minimum_size.y = 12
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("#4caf50")
		fill.set_corner_radius_all(3)
		var back := StyleBoxFlat.new()
		back.bg_color = Color(0.2, 0.1, 0.08)
		back.set_corner_radius_all(3)
		b.add_theme_stylebox_override("fill", fill)
		b.add_theme_stylebox_override("background", back)
		if i == 1:
			b.fill_mode = ProgressBar.FILL_END_TO_BEGIN
		v.add_child(b)
		bars.append(b)
	# the stage
	stage = Control.new()
	stage.clip_contents = true
	stage.custom_minimum_size = Vector2(cw, cw * 11.0 / 16.0)
	col.add_child(stage)
	bg = TextureRect.new()
	bg.texture = load("res://art/battle.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.size = stage.custom_minimum_size
	stage.add_child(bg)
	for i in 2:
		var f := TextureRect.new()
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		f.texture = tex[i]["chudan"]
		stage.add_child(f)
		figs.append(f)
	_lay()
	# realm picker: see the figures under each time of day
	var rr := HBoxContainer.new()
	rr.alignment = BoxContainer.ALIGNMENT_CENTER
	rr.add_theme_constant_override("separation", 8)
	col.add_child(rr)
	var rbtns: Array = []
	for r in 5:
		var b: Button = m.btn(rr, REALM_KANJI[r], func(): pass, "AltButton")
		b.custom_minimum_size = Vector2(52, 44)
		rbtns.append(b)
		b.pressed.connect(func():
			_dress(r)
			for k in 5:
				rbtns[k].theme_type_variation = "AltOn" if k == r else "AltButton")
	rbtns[0].theme_type_variation = "AltOn"
	var tip: Label = m.lbl(col, "Tap a kanji to change the time of day, from dawn to moonlight.", "Mute", true)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var br := HBoxContainer.new()
	br.alignment = BoxContainer.ALIGNMENT_CENTER
	br.add_theme_constant_override("separation", 12)
	col.add_child(br)
	hit_btn = m.btn(br, "Strike", func(): _turn())
	hit_btn.custom_minimum_size = Vector2(150, 52)
	var back: Button = m.btn(br, "Back to the game", func(): queue_free(), "AltButton")
	back.custom_minimum_size = Vector2(150, 52)
	_dress(0)

func _lay() -> void:
	var s: Vector2 = stage.custom_minimum_size
	var h := s.y * 1.05
	var w := h * 640.0 / 576.0
	# where the feet stand in each frame (you face right, the rival left), and the ground line
	var fx := [0.405, 0.59]
	var at := [0.29, 0.71]
	var gy := s.y * 0.95 - h * 0.962
	home[0] = Vector2(s.x * at[0] - w * fx[0], gy)
	home[1] = Vector2(s.x * at[1] - w * fx[1], gy)
	for i in 2:
		figs[i].size = Vector2(w, h)
		figs[i].position = home[i]
		figs[i].pivot_offset = Vector2(w * fx[i], h * 0.962)

func _dress(r: int) -> void:
	realm = r
	bg.material = StageFX.sky_material(r)
	for rr in rains:
		rr.queue_free()
	rains.clear()
	if StageFX.REALMS[r].get("rain", false):
		# wet ground behind the fighters, then their reflections and the falling rain in front
		for part in [1, 2]:
			var rn := ColorRect.new()
			rn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rn.size = stage.custom_minimum_size
			var rm := StageFX.rain_material(r, bg.texture)
			rm.set_shader_parameter("part", part)
			rm.set_shader_parameter("fill", 0.8)
			var a := rn.size.x / rn.size.y
			var tw := 1280.0 / 720.0
			rm.set_shader_parameter("aspect", a)
			rm.set_shader_parameter("sky_map", Vector2((1.0 - a / tw) * 0.5, a / tw))
			rm.set_shader_parameter("feet", feet_y)
			rn.material = rm
			stage.add_child(rn)
			if part == 1:
				stage.move_child(rn, bg.get_index() + 1)
			rains.append(rn)
	# the figures are lit for daylight: dim and cool them at dusk and at night so they sit in the scene
	var tint: Color = [Color(1, 0.97, 0.95), Color(0.86, 0.9, 0.96), Color(1, 0.86, 0.74), Color(0.9, 0.84, 0.94), Color(0.6, 0.66, 0.86)][r]
	for f in figs:
		f.self_modulate = tint

func _process(d: float) -> void:
	t += d
	if over:
		return
	# breathing in guard
	for i in 2:
		var f: TextureRect = figs[i]
		if f.texture == tex[i]["chudan"] and not busy:
			f.scale = Vector2(1.0, 1.0 + 0.006 * sin(t * 2.2 + i * 1.3))

func _turn() -> void:
	if busy or over:
		return
	busy = true
	hit_btn.disabled = true
	await _attack(0)
	if not over:
		await m.nap(420)
		await _attack(1)
	busy = false
	if not over:
		hit_btn.disabled = false

func _pose(i: int, p: String) -> void:
	figs[i].texture = tex[i][p]

func _attack(i: int) -> void:
	var o := 1 - i
	var f: TextureRect = figs[i]
	var dir := 1.0 if i == 0 else -1.0
	var reach := stage.custom_minimum_size.x * 0.1
	f.scale = Vector2.ONE
	_pose(i, "jodan")
	A.play("swish", 0.9 + randf() * 0.2)
	await m.nap(260)
	var tw := f.create_tween()
	tw.tween_property(f, "position:x", home[i].x + dir * reach, 0.08).set_ease(Tween.EASE_OUT)
	await m.nap(40)
	_pose(i, "strike")
	await m.nap(50)
	var crit := randf() < 0.25
	var dmg := (18.0 + randf() * 10.0) * (1.8 if crit else 1.0)
	StageFX.ink(figs[o], Color("#ffd166") if i == 0 else Color("#ff5a4a"), i == 1, crit, i == 0, 4 if i == 0 else 0)
	if crit:
		StageFX.seal(stage, figs[o])
		A.play("crit")
	else:
		A.play("hit")
	_pose(i, "gedan")
	hp[o] = maxf(0.0, hp[o] - dmg)
	var bt: Tween = bars[o].create_tween()
	bt.tween_property(bars[o], "value", hp[o], 0.3)
	await _hurt(o, hp[o] <= 0.0)
	await m.nap(220)
	var tb := f.create_tween()
	tb.tween_property(f, "position:x", home[i].x, 0.25).set_ease(Tween.EASE_IN_OUT)
	await m.nap(120)
	_pose(i, "chudan")
	await m.nap(130)

func _hurt(i: int, dead: bool) -> void:
	var f: TextureRect = figs[i]
	var away := -1.0 if i == 0 else 1.0
	f.modulate = Color(1.6, 0.8, 0.75)
	var tw := f.create_tween()
	tw.tween_property(f, "rotation", deg_to_rad(7.0) * away, 0.08)
	tw.parallel().tween_property(f, "position:x", home[i].x + away * stage.custom_minimum_size.x * 0.03, 0.08)
	tw.tween_property(f, "modulate", Color.WHITE, 0.18)
	if not dead:
		A.play("hurt")
		tw.tween_property(f, "rotation", 0.0, 0.22)
		tw.parallel().tween_property(f, "position:x", home[i].x, 0.22)
		await tw.finished
		return
	# the last blow: the fighter sinks to one knee and falls back
	over = true
	A.play("win" if i == 1 else "lose")
	tw.tween_property(f, "rotation", deg_to_rad(78.0) * away, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(f, "position:y", home[i].y + f.size.y * 0.08, 0.7)
	tw.tween_property(f, "modulate:a", 0.55, 0.6)
	await tw.finished
	note.text = "Victory. Tap Again for another duel." if i == 1 else "Defeated. Tap Again for another duel."
	hit_btn.text = "Again"
	hit_btn.disabled = false
	for c in hit_btn.pressed.get_connections():
		hit_btn.pressed.disconnect(c["callable"])
	hit_btn.pressed.connect(_again)

func _again() -> void:
	for i in 2:
		hp[i] = 100.0
		bars[i].value = 100.0
		figs[i].rotation = 0.0
		figs[i].modulate = Color.WHITE
		figs[i].position = home[i]
		_pose(i, "chudan")
	over = false
	note.text = "A first look at the realistic samurai. Nothing here touches your run."
	hit_btn.text = "Strike"
	for c in hit_btn.pressed.get_connections():
		hit_btn.pressed.disconnect(c["callable"])
	hit_btn.pressed.connect(_turn)
