extends Control
## Gorin: every screen of the game. Each screen is rebuilt from the game state, like the browser version.

var app: VBoxContainer
var scroll: ScrollContainer
var column: Control
var paper: Panel
var pag_l: Control
var pag_r: Control
var tab := "q"
var busy := false
var _no_perk := false
const DOJO_TAPS := 5
var _dojo_taps := 0
var _dj_buy := 1
var auto_tag := ""   # auto fight: the kind of rival ("Easy", "Fair" or "Hard") fought each stage, or "" when off
var _auto_gen := 0
var spd := 1
var gold_rt: RichTextLabel = null
var cost_buttons: Array = []
var _acc := 0.0
var _tk := 0
var _test = null
var pin_view = null   # the shrine preview, pinned to the top while customising
var pin_ph: Control = null

const COL_W := 560.0

func _ready() -> void:
	randomize()
	# Text is drawn without mipmaps: the project's mipmapped default suits the painted art,
	# but on scaled screens (a computer above all) it blurs letters unevenly.
	get_tree().node_added.connect(_sharp_text)
	theme = UITheme.build()
	_build_frame()
	G.load_game()
	StageFX.apply_fps()
	spd = int(G.M.get("spd", 1))
	if G.S != null and str(G.S.get("inf", "")) != "":
		# the page closed or crashed mid-duel: nothing of the duel was saved, so it starts over
		# against the same rival, with your health as it was before the first blow
		var fn: String = G.S["inf"]
		G.S["inf"] = ""
		G.S["ts"] = Time.get_unix_time_from_system()
		G.save()
		var ri := -1
		var R = G.S.get("riv")
		if R is Array:
			for j in R.size():
				if str(R[j].get("n", "")) == fn:
					ri = j
		ui("The game closed mid-duel, so your duel with %s starts again." % fn)
		if ri >= 0:
			_restart_duel.call_deferred(ri)
	elif G.S != null:
		var dt := minf(Time.get_unix_time_from_system() - float(G.S["ts"]), 7200.0)
		var g := G.gps() * dt
		var away := ""
		if dt > 60 and g >= 1:
			G.S["gold"] += g
			away = "While you were away, your dojo earned %s gold." % G.fmt(g)
		G.S["ts"] = Time.get_unix_time_from_system()
		ui(away)
	else:
		if G.fresh and not "--sim" in OS.get_cmdline_user_args():
			G.guide_start()
		hall()
		if G.fresh and not "--selftest" in OS.get_cmdline_user_args() and not "--sim" in OS.get_cmdline_user_args():
			menu("intro")
	if OS.get_cmdline_user_args().is_empty():
		_visit.call_deferred()
	if "--sim" in OS.get_cmdline_user_args() and ResourceLoader.exists("res://tests/sim.gd"):
		load("res://tests/sim.gd").new().run(self)
		return
	if "--stageshots" in OS.get_cmdline_user_args() and ResourceLoader.exists("res://tests/stage_shots.gd"):
		_test = load("res://tests/stage_shots.gd").new()
		if "--real" in OS.get_cmdline_user_args():
			_test.run_real(self)
		elif "--guide" in OS.get_cmdline_user_args():
			_test.run_guide(self)
		elif "--store" in OS.get_cmdline_user_args():
			_test.run_store(self, "--clip" in OS.get_cmdline_user_args())
		else:
			_test.run(self)
		return
	if "--selftest" in OS.get_cmdline_user_args() and ResourceLoader.exists("res://tests/selftest.gd"):
		_test = load("res://tests/selftest.gd").new()
		_test.run(self)

func _restart_duel(i: int) -> void:
	var ov := get_node_or_null("ambush_popup")
	if ov:
		ov.queue_free()
		ov.name = "ambush_popup_gone"
	fight(i)

func _process(delta: float) -> void:
	_fling(delta)
	_pin()
	_acc += delta
	if _acc >= 1.0:
		_acc = 0.0
		if G.S != null:
			G.idle_tick()
			upd()
			_tk += 1
			if _tk % 5 == 0:
				G.save()

# ---------- touch scrolling ----------
# A drag anywhere scrolls the page, even when it starts on a button, and a quick
# swipe keeps gliding. A button the drag started on is let go, so it doesn't fire.
var _t_id := -1
var _t_start := Vector2.ZERO
var _t_drag := false
var _t_vel := 0.0
var _t_pos := 0.0
var _t_last := 0

func _input(e: InputEvent) -> void:
	if get_node_or_null("menu") != null:
		# the menu is open: the page behind it stays still
		_t_id = -1
		_t_drag = false
		return
	if e is InputEventMouseButton and e.pressed and scroll != null and (e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		if get_node_or_null("word") == null:
			_t_vel = 0.0
			scroll.scroll_vertical += int(70 * maxf(1.0, e.factor) * (-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1))
			_t_pos = float(scroll.scroll_vertical)
		return
	if e is InputEventPanGesture and scroll != null:
		scroll.scroll_vertical += int(e.delta.y * 18)
		_t_pos = float(scroll.scroll_vertical)
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			# a first finger going down means every earlier one is up, even if the browser lost
			# that touch's end (a system swipe, the address bar sliding), so never stay stuck on it
			if e.index == 0 and _t_id != -1:
				_t_id = -1
				_t_drag = false
			if _t_id == -1:
				_t_id = e.index
				_t_start = e.position
				_t_drag = false
				_t_vel = 0.0
				_t_pos = float(scroll.scroll_vertical) if scroll else 0.0
				_t_last = Time.get_ticks_msec()
		elif e.index == _t_id:
			_t_id = -1
			if _t_drag:
				_t_drag = false
				if Time.get_ticks_msec() - _t_last > 90:
					_t_vel = 0.0
				get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag and e.index == _t_id and scroll != null:
		if not _t_drag and absf(e.position.y - _t_start.y) > 12.0 and absf(e.position.y - _t_start.y) > absf(e.position.x - _t_start.x):
			_t_drag = true
			_t_pos = float(scroll.scroll_vertical)
			_let_go_of_button.call_deferred()
		if _t_drag:
			var now := Time.get_ticks_msec()
			var dt := maxf(0.001, (now - _t_last) / 1000.0)
			_t_last = now
			_t_pos -= e.relative.y
			scroll.scroll_vertical = int(_t_pos)
			_t_vel = lerpf(_t_vel, -e.relative.y / dt, 0.4)
			get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and _t_drag:
		# the browser also sends the drag as mouse moves; the page has already scrolled
		get_viewport().set_input_as_handled()

## Lets go of whatever the finger pressed, away from it, so no button fires once the page scrolls.
func _let_go_of_button() -> void:
	var r := InputEventMouseButton.new()
	r.button_index = MOUSE_BUTTON_LEFT
	r.pressed = false
	r.position = Vector2(-4000, -4000)
	r.global_position = r.position
	Input.parse_input_event(r)

## Puts the page back where it was after a screen is redrawn in place.
func _hold_scroll(sv: int) -> void:
	_t_vel = 0.0
	for k in 3:
		scroll.scroll_vertical = sv
		_t_pos = float(sv)
		await get_tree().process_frame
	scroll.scroll_vertical = sv
	_t_pos = float(sv)

func _fling(delta: float) -> void:
	if _t_id != -1 or absf(_t_vel) < 30.0 or scroll == null:
		if _t_id == -1:
			_t_vel = 0.0
		return
	_t_pos = clampf(_t_pos + _t_vel * delta, 0.0, float(scroll.get_v_scroll_bar().max_value))
	scroll.scroll_vertical = int(_t_pos)
	_t_vel *= pow(0.04, delta)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		G.save()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		# the browser took the touch away; start fresh with the next one
		_t_id = -1
		_t_drag = false
		_t_vel = 0.0

# ---------------- page frame ----------------
func _sharp_text(n: Node) -> void:
	if n is Label or n is LinkButton or n is RichTextLabel or n is Button or n is LineEdit or n is TextEdit:
		n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _build_frame() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = load("res://art/seigaiha.png")
	bg.stretch_mode = TextureRect.STRETCH_TILE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.scale = Vector2(0.5, 0.5)
	bg.name = "bg"
	add_child(bg)
	var vg := TextureRect.new()
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	gr.colors = PackedColorArray([Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), Color(0, 0, 0, 0.35)])
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	vg.texture = gt
	vg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vg.stretch_mode = TextureRect.STRETCH_SCALE
	vg.set_anchors_preset(Control.PRESET_FULL_RECT)
	vg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vg)
	for side in [0, 1]:
		var pil := ColorRect.new()
		pil.color = Color("#24100f")
		pil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pil.anchor_top = 0
		pil.anchor_bottom = 1
		pil.anchor_left = side
		pil.anchor_right = side
		pil.offset_left = -22 if side else 0
		pil.offset_right = 0 if side else 22
		add_child(pil)
		var rim := ColorRect.new()
		rim.color = UITheme.RIM
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rim.anchor_bottom = 1
		rim.anchor_left = side
		rim.anchor_right = side
		rim.offset_left = -25 if side else 22
		rim.offset_right = -22 if side else 25
		add_child(rim)
	pag_l = FX.Pagoda.new()
	pag_r = FX.Pagoda.new()
	for p in [pag_l, pag_r]:
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.modulate.a = 0.9
		add_child(p)
	column = Control.new()
	add_child(column)
	paper = Panel.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = UITheme.BG
	ps.border_color = UITheme.RIM
	ps.border_width_left = 3
	ps.border_width_right = 3
	ps.shadow_color = Color(0, 0, 0, 0.45)
	ps.shadow_size = 30
	paper.add_theme_stylebox_override("panel", ps)
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(paper)
	scroll = ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# the page's own touch-drag would fight ours on phones (it grabs drags that start on text),
	# so the container takes no pointer input; _input scrolls it for touches, the wheel and trackpads
	scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(scroll)
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 0)
	scroll.add_child(root)
	var hd := FX.Header.new()
	hd.custom_minimum_size = Vector2(0, 166)
	hd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hd)
	# the menu button sits in the top right corner of the header, under the roof
	var mb := FX.MenuIcon.new()
	mb.name = "menu_button"
	mb.anchor_left = 1
	mb.anchor_right = 1
	mb.offset_left = -84
	mb.offset_right = -26
	mb.offset_top = 58
	mb.offset_bottom = 116
	mb.pressed.connect(func(): menu())
	hd.add_child(mb)
	var mt := Label.new()
	mt.text = "Menu"
	mt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mt.add_theme_font_override("font", UITheme.bold)
	mt.add_theme_font_size_override("font_size", 14)
	mt.add_theme_color_override("font_color", Color("#7a1512"))
	mt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mt.anchor_left = 1
	mt.anchor_right = 1
	mt.offset_left = -94
	mt.offset_right = -16
	mt.offset_top = 118
	mt.offset_bottom = 138
	hd.add_child(mt)
	var mg := MarginContainer.new()
	for k in ["margin_left", "margin_right"]:
		mg.add_theme_constant_override(k, 20)
	mg.add_theme_constant_override("margin_bottom", 28)
	root.add_child(mg)
	app = VBoxContainer.new()
	app.add_theme_constant_override("separation", 22)
	mg.add_child(app)
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	var bgn: Control = get_node("bg")
	bgn.position = Vector2.ZERO
	bgn.size = size * 2.0
	var w := minf(size.x, COL_W)
	column.position = Vector2((size.x - w) / 2.0, 0)
	column.size = Vector2(w, size.y)
	var show := size.x > COL_W + 340
	for p in [pag_l, pag_r]:
		p.visible = show
		p.size = Vector2(150, 300)
		p.position.y = size.y - 300
	pag_l.position.x = 30
	pag_r.position.x = size.x - 30
	pag_r.scale = Vector2(-1, 1)

# ---------------- building blocks ----------------
## Jumps to the top when a new screen opens (not when a screen only refreshes).
func to_top() -> void:
	scroll.scroll_vertical = 0
	scroll.set_deferred("scroll_vertical", 0)

func clear(top := false) -> void:
	for pn in ["ambush_popup", "kago_popup"]:
		var amp := get_node_or_null(pn)
		if amp:
			amp.queue_free()
			amp.name = pn + "_gone"
	gold_rt = null
	_deco_n = 0
	cost_buttons.clear()
	for c in app.get_children():
		app.remove_child(c)
		c.queue_free()
	if pin_view != null:
		pin_view.queue_free()
		pin_view = null
		pin_ph = null
	if top:
		to_top()

var _deco_n := 0
func card(parent: Control = null, style: StyleBox = null) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style if style else UITheme.card_style())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	(parent if parent else app).add_child(p)
	if style == null and parent == null:
		# a sprig of pine or bamboo and some blossoms or maple leaves, varied from card to card
		var dc := FX.Deco.new()
		dc.kind = _deco_n % 4
		_deco_n += 1
		p.add_child(dc)
	return v

func lbl(parent: Control, t: String, variation := "", center := false) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_OFF if variation == "Kanji" else TextServer.AUTOWRAP_WORD_SMART
	if variation != "":
		l.theme_type_variation = variation
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l

func rt(parent: Control, t: String, sz := 0, center := false) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	if sz:
		r.add_theme_font_size_override("normal_font_size", sz)
		r.add_theme_font_size_override("bold_font_size", sz)
	r.text = ("[center]%s[/center]" % t) if center else t
	if "[url=w:" in t:
		r.meta_clicked.connect(_word)
	parent.add_child(r)
	return r

## Shows what a tapped game word means, in a small card over the screen. Tap anywhere to close.
func _word(meta) -> void:
	var k := str(meta)
	if not k.begins_with("w:") or not D.WD.has(k.substr(2)):
		return
	var e: Array = D.WD[k.substr(2)]
	var old := get_node_or_null("word")
	if old:
		old.free()
	var shade := Control.new()
	shade.name = "word"
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.05, 0.04, 0.94)
	sb.border_color = Color("#e9c46a")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 12
	box.add_theme_stylebox_override("panel", sb)
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1
	box.anchor_bottom = 1
	box.offset_left = -min(240.0, size.x * 0.45)
	box.offset_right = min(240.0, size.x * 0.45)
	box.offset_top = -30
	box.offset_bottom = -30
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(box)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v)
	var a := Label.new()
	a.text = str(e[0])
	a.add_theme_font_override("font", UITheme.bold)
	a.add_theme_font_size_override("font_size", 18)
	a.add_theme_color_override("font_color", Color("#ffd166"))
	var b := Label.new()
	b.text = str(e[1])
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", Color("#fff7e6"))
	for l in [a, b]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	var t0 := Time.get_ticks_msec()
	shade.gui_input.connect(func(ev: InputEvent):
		if Time.get_ticks_msec() - t0 > 200 and ((ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed)):
			shade.queue_free())

func mute(t: String) -> String:
	return "[color=#6b5f50][font_size=%d]%s[/font_size][/color]" % [UITheme.MUTE_SIZE, t]

func btn(parent: Control, t: String, cb: Callable, variation := "", disabled := false, cost: float = -1) -> Button:
	var b := Button.new()
	b.text = t
	if variation != "":
		b.theme_type_variation = variation
	b.disabled = disabled
	b.pressed.connect(cb)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(b)
	if cost >= 0:
		cost_buttons.append([b, cost])
	return b

func hrow(parent: Control, sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	parent.add_child(h)
	return h

func flow(parent: Control) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	parent.add_child(f)
	return f

func line(parent: Control) -> void:
	var r := ColorRect.new()
	r.color = UITheme.LINE
	r.custom_minimum_size = Vector2(0, 1)
	parent.add_child(r)

func centered(parent: Control, c: Control) -> void:
	var cc := CenterContainer.new()
	cc.add_child(c)
	parent.add_child(cc)

func hex(c: String) -> Color:
	return Color.html(c)

func upd() -> void:
	if G.S == null:
		return
	if is_instance_valid(gold_rt):
		gold_rt.text = "[right]Gold [b]%s[/b] %s[/right]" % [G.fg(G.S["gold"]), mute("+" + G.f1(G.gps()) + "/s")]
	for bc in cost_buttons:
		if is_instance_valid(bc[0]):
			bc[0].disabled = G.S["gold"] < bc[1]

# ---------------- main game screen ----------------
func ui(msg := "") -> void:
	var S = G.S
	A.music("calm")
	if S == null:
		hall()
		return
	if S["pend"] > 0 and not _no_perk:
		perk_pick(msg)
		return
	var st := G.stats()
	S["hp"] = mini(S["hp"], st["hp"])
	clear()
	var topc := card()
	var top := hrow(topc)
	var tl := lbl(top, G.st_txt(), "H2")
	tl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tl.autowrap_mode = TextServer.AUTOWRAP_OFF
	# your lives as hearts (one life a run), with the run's mode beside it when it has one
	var lv := HBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(lv)
	var lives := FX.Hearts.new(1.0, G.lives(), 24.0)
	lives.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv.add_child(lives)
	var mode := "Daily shrine" if str(S.get("daily", "")) != "" else ("Heat %d" % G.heat_of(S.get("cu")) if G.heat_of(S.get("cu")) else "")
	if mode != "":
		lbl(lv, mode, "Mute").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold_rt = rt(top, "")
	gold_rt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# health as a green bar
	var hr := hrow(topc, 10)
	var hb := FX.Bar.new(float(S["hp"]) / st["hp"], UITheme.HP)
	hb.custom_minimum_size.y = 14
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hr.add_child(hb)
	lbl(hr, "%d / %d" % [S["hp"], st["hp"]], "Mute").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tabs := hrow(app, 4)
	for t in [["q", "Quest"], ["d", "Dojo"], ["s", "Shop"], ["r", "Retainers"], ["g", "Gear"], ["h", "Hero"]]:
		var key: String = t[0]
		var b := btn(tabs, t[1], func(): tab = key; ui(); to_top(), "TabOn" if tab == key else "Tab")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if msg != "":
		rt(card(), msg)
	match tab:
		"q": tab_q()
		"d": tab_d()
		"s": tab_s()
		"r": ret_card()
		"g": tab_g()
		"h": tab_h()
	upd()
	G.save()

## A note from the old monk, shown once on a first climb when something first matters.
## "Understood" puts it away for good; "No more guidance" turns every note off (the Menu turns them back on).
func guide(id: String, kanji: String, text: String, parent: Control = null) -> bool:
	if not G.guide_new(id):
		return false
	var c := card(parent, UITheme.card_style(Color("#f6eedb"), Color("#a8863f")))
	c.get_parent().name = "guide_" + id
	var h := hrow(c, 12)
	var kj := lbl(h, kanji, "Kanji")
	kj.add_theme_font_size_override("font_size", 40)
	kj.add_theme_color_override("font_color", Color("#8b2a24"))
	kj.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	kj.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var t := rt(h, "[b]The monk's guidance[/b]\n" + text)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var r := hrow(c, 8)
	r.alignment = BoxContainer.ALIGNMENT_END
	var pc := c.get_parent()
	btn(r, "No more guidance", func():
		G.M["tut"]["off"] = true
		G.save()
		pc.queue_free(), "AltButton").name = "guide_off"
	btn(r, "Understood", func():
		G.guide_seen(id)
		pc.queue_free(), "AltButton").name = "guide_ok"
	return true

func portrait(parent: Control, w: float, is_bust := true) -> RealView:
	var S = G.S
	var v := RealView.make(S["lk"], S["cls"], w, is_bust)
	parent.add_child(v)
	return v

func tab_q() -> void:
	var S = G.S
	var st := G.stats()
	if S["riv"] == null:
		S["riv"] = G.new_riv()
	var R: Array = S["riv"]
	var amb: bool = int(R[0].get("amb", 0)) == 1
	var p: float = (0.2 if S["asc"] >= 4 else 0.3)
	_guide_q(R, amb, st)
	var c := card()
	var h := hrow(c, 14)
	var pv := portrait(h, 70)
	pv.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)
	rt(info, "[font=res://fonts/ShipporiMincho-Bold.ttf][b]%s[/b][/font] %s" % [G.esc(S["name"]), mute("%s · %s · Level %d" % [D.CL[S["cls"]]["n"], G.rk(), S["lvl"]])])
	info.add_child(FX.Bar.new(float(S["hp"]) / st["hp"], UITheme.HP))
	lbl(info, "Health %d / %d" % [S["hp"], st["hp"]], "Mute")
	info.add_child(FX.Bar.new(minf(1.0, float(S["xp"]) / G.need()), UITheme.GOLD))
	lbl(info, "XP %d / %d" % [S["xp"], G.need()], "Mute")
	if auto_tag != "":
		var ac := card()
		var ar := hrow(ac)
		var at := rt(ar, "[b]Auto fight is on[/b]\n" + mute("Fighting %s rivals each stage. Warlords and ambushes are fought too. It rests when you are hurt and stops if your health runs low." % auto_tag.to_lower()))
		at.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn(ar, "Stop", func():
			auto_tag = ""
			_auto_gen += 1
			ui("Auto fight is off."), "AltButton").name = "auto_stop"
	var rr := hrow(c)
	var no_rest := G.cu("rest") > 0
	lbl(rr, "No Sleep curse: you can’t rest this run." if no_rest else "One rest is allowed between battles.", "Mute")
	btn(rr, "Rest (+%d%%)" % roundi(p * 100) if S["rest"] and not no_rest else "Rest (used)" if not no_rest else "No rest", func():
		var m: int = st["hp"]
		S["hp"] = mini(m, S["hp"] + ceili(m * p))
		S["rest"] = 0
		G.guide_seen("rest")
		if G.pk("meditate"):
			S["calm"] = 1
		ui("You rest and recover some health." + (" Your breath is calm for the next duel." if G.pk("meditate") else "")), "", no_rest or not (S["rest"] and S["hp"] < st["hp"] and not amb))
	if str(S.get("ev", "")) != "" and D.EV.has(S["ev"]):
		ev_card()
		return
	S["ev"] = ""
	var oc := card(null, _amb_style()) if amb else card()
	if amb:
		amb_banner(oc, D.AMB[S["st"] % D.AMB.size()])
		lbl(oc, "No choosing this time. They strike first, but the reward is half again as big.", "Mute")
		if not int(R[0].get("seen", 0)):
			R[0]["seen"] = 1
			G.save()
			if auto_tag == "":
				ambush_popup.call_deferred()
	else:
		if S["st"] % D.BE == 0:
			sect(oc, "Boss duel", "将", "A warlord bars the road. Win and the way ahead opens.")
		else:
			sect(oc, "Choose your opponent", "戦", "Stronger rivals pay more gold and XP.")
	if R.size() > 1:
		rival_columns(oc, R)
		road_row(oc, R, amb)
		auto_row(oc)
		_auto_next.call_deferred()
		return
	for i in R.size():
		var f: Dictionary = R[i]
		line(oc)
		var row := hrow(oc, 10)
		var fv := foe_fig(f, 70.0 if f["b"] else 56.0, not f["b"])
		fv.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(fv)
		var elv := maxi(1, roundi(f["s"] * 1.1 * f["v"]))
		var fname: String = (" · " + D.FTR[f["fid"]]["n"]) if D.FTR.has(str(f.get("fid", ""))) else ""
		var ttl: String = ("\n[i][color=#8b2a24]%s[/color][/i]" % f["ti"]) if f.get("ti", "") != "" else ""
		var t := "[b]%s[/b] %s%s\n[color=#8b2a24][b]%sLevel %d[/b][/color]\n%s" % [f["n"], mute("(%s%s) · %s" % [D.CL[f["cls"]]["n"], fname, f["tag"]]), ttl, "BOSS · " if f["b"] else "", elv,
			mute("Health %d%s · Power %d\nReward %s gold, %s XP%s" % [f["hp"], " (bribed)" if int(f.get("br", 0)) else "", G.pw(f["hp"], f["atk"], f["def"]), G.fmt(G.rg(f)), G.fmt(G.rx(f)), ("\n" + G.tr_txt(f)) if f["tr"].size() else ""])]
		rt(row, t)
		var idx: int = i
		var bc := VBoxContainer.new()
		bc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bc)
		btn(bc, "Defend yourself" if amb else "Fight", func(): fight(idx))
		if amb and not int(f.get("br", 0)):
			var bco := G.bcost(f)
			btn(bc, "Bribe · %s" % G.fmt(bco), func():
				var m := G.bribe(idx)
				if m != "":
					ui(m), "AltButton", S["gold"] < bco, bco)
	road_row(oc, R, amb)
	_auto_next.call_deferred()

## The first-climb note for the road, if one fits right now (one at a time, most urgent first).
func _guide_q(R: Array, amb: bool, st: Dictionary) -> void:
	var S = G.S
	if not G.guide_on() or auto_tag != "":
		return
	var notes := [
		["pick", int(S["wins"]) == 0 and not amb and R.size() > 1, "戦", "Each stage, choose one of three rivals. [b]Easy[/b] is safest; [b]Hard[/b] pays more gold and XP. Read their weak and strong points first.\nThe duel plays out on its own: health, attack, defence and critical chance decide it. You have one life, so a lost duel ends the climb."],
		["rest", S["rest"] and float(S["hp"]) < 0.6 * st["hp"] and G.cu("rest") == 0 and not amb, "癒", "You are wounded. You may [b]rest[/b] once between duels to recover health. A rest is worth most before a hard duel."],
		["boss", int(S["st"]) % D.BE == 0 and not amb, "将", "A warlord bars the road every seventh stage. Warlords hit harder than any rival so far. Rest and heal before you face one."],
		["dojo_n", int(S["wins"]) >= 1 and G.dmax(0) > 0, "道", "Your gold can hire students in the [b]Dojo[/b] tab. Students earn gold for you every second, even while you are away."],
		["shop_n", not G.lockd(0) and S["gold"] >= G.cprice(0), "宝", "You can afford a treasure chest. Open the [b]Shop[/b] tab to buy one, then wear what you find in [b]Gear[/b]."],
		["auto", int(S["wins"]) >= 3 and R.size() > 1, "旅", "When the road feels familiar, [b]Auto fight[/b] below can take the duels for you while you train and shop."],
	]
	for n in notes:
		if n[1] and G.guide_new(n[0]):
			guide(n[0], n[2], n[3])
			return

var oc_pulse: StyleBoxFlat = null

## An ambush card: blood-red frame with a pulsing glow, on a paper tinted red.
func _amb_style() -> StyleBoxFlat:
	var s := UITheme.card_style(Color("#f8e6e0"), Color("#a81d17"))
	s.set_border_width_all(3)
	s.border_width_left = 8
	s.shadow_color = Color(0.75, 0.05, 0.05, 0.45)
	s.shadow_size = 10
	oc_pulse = s
	return s

## The dark red band across the top of an ambush card, with claw marks and the kanji 襲 (attack).
func amb_banner(oc: VBoxContainer, line: String) -> void:
	var bp := PanelContainer.new()
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color("#6e0f0c")
	bs.border_color = Color("#2a0504")
	bs.set_border_width_all(2)
	bs.set_corner_radius_all(8)
	bs.content_margin_left = 14
	bs.content_margin_right = 12
	bs.content_margin_top = 8
	bs.content_margin_bottom = 8
	bp.add_theme_stylebox_override("panel", bs)
	oc.add_child(bp)
	var cl := FX.Claw.new()
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bp.add_child(cl)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 10)
	bp.add_child(hh)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(tv)
	var t := lbl(tv, "AMBUSH!", "H2")
	t.add_theme_color_override("font_color", Color("#fff1e6"))
	t.add_theme_font_size_override("font_size", 30)
	var d := lbl(tv, line, "Mute")
	d.add_theme_color_override("font_color", Color("#f3c9bd"))
	var kj := lbl(hh, "襲", "Kanji")
	kj.add_theme_font_size_override("font_size", 58)
	kj.add_theme_color_override("font_color", Color("#ffd9cc"))
	kj.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# the frame breathes red while the ambush waits
	if oc_pulse:
		var tw := oc.create_tween().set_loops()
		tw.tween_property(oc_pulse, "shadow_size", 18, 0.7).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(oc_pulse, "border_color", Color("#e0332a"), 0.7)
		tw.tween_property(oc_pulse, "shadow_size", 8, 0.7).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(oc_pulse, "border_color", Color("#a81d17"), 0.7)

## An ambush bursts onto the screen: a red flash, a blade cuts across, 襲 slams down and the page shakes.
## It clears by itself after a moment, or at a tap.
func ambush_popup() -> void:
	var vs := get_viewport_rect().size
	var ov := Control.new()
	ov.name = "ambush_popup"
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 50
	ov.position = Vector2.ZERO
	ov.size = vs
	add_child(ov)
	var wash := ColorRect.new()
	wash.color = Color(0.9, 0.05, 0.03) if FX.on("vfl") else Color(0.32, 0.02, 0.02)
	wash.size = vs
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(wash)
	var vig := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	var gr := Gradient.new()
	gr.set_color(0, Color(0.25, 0.0, 0.0, 0.55))
	gr.set_color(1, Color(0.18, 0.0, 0.0, 0.97))
	gt.gradient = gr
	vig.texture = gt
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.size = vs
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig.modulate.a = 0.0
	ov.add_child(vig)
	var mid := Control.new()
	mid.size = vs
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(mid)
	var kj := Label.new()
	kj.text = "襲"
	kj.theme_type_variation = "Kanji"
	kj.add_theme_font_size_override("font_size", 220)
	kj.add_theme_color_override("font_color", Color("#fff4ec"))
	kj.add_theme_color_override("font_outline_color", Color("#5a0503"))
	kj.add_theme_constant_override("outline_size", 18)
	kj.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(kj)
	kj.reset_size()
	kj.position = Vector2(vs.x / 2 - kj.size.x / 2, vs.y * 0.36 - kj.size.y / 2)
	kj.pivot_offset = kj.size / 2
	kj.scale = Vector2(3.2, 3.2)
	kj.modulate.a = 0.0
	var wd := Label.new()
	wd.text = "AMBUSH!"
	wd.add_theme_font_override("font", UITheme.bold)
	wd.add_theme_font_size_override("font_size", 64)
	wd.add_theme_color_override("font_color", Color("#ffe1d6"))
	wd.add_theme_color_override("font_outline_color", Color("#3a0302"))
	wd.add_theme_constant_override("outline_size", 12)
	wd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(wd)
	wd.reset_size()
	var wy := vs.y * 0.36 + kj.size.y / 2 + 4
	wd.position = Vector2(-wd.size.x, wy)
	var sub := Label.new()
	sub.text = "They strike first!"
	sub.add_theme_font_override("font", UITheme.bold)
	sub.add_theme_font_size_override("font_size", 26)
	sub.add_theme_color_override("font_color", Color("#f3c9bd"))
	sub.add_theme_color_override("font_outline_color", Color("#3a0302"))
	sub.add_theme_constant_override("outline_size", 8)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(sub)
	sub.reset_size()
	sub.position = Vector2(vs.x / 2 - sub.size.x / 2, wy + wd.size.y + 2)
	sub.modulate.a = 0.0
	A.play("ambush")
	# 1: the screen flashes blood red, then darkens at the edges
	var t1 := ov.create_tween()
	t1.tween_property(wash, "modulate:a", 0.15, 0.35).from(0.85)
	t1.parallel().tween_property(vig, "modulate:a", 1.0, 0.2)
	# 2: two blades cut across
	FX.slash(mid, Color("#ff3b2f"), -24, true)
	var t0 := mid.create_tween()
	t0.tween_interval(0.12)
	t0.tween_callback(func(): FX.slash(mid, Color("#ffd0c4"), 22, true))
	# 3: the kanji slams down, the page shakes, the words slide in
	var t2 := kj.create_tween()
	t2.tween_interval(0.18)
	t2.tween_property(kj, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	t2.parallel().tween_property(kj, "modulate:a", 1.0, 0.12)
	t2.tween_callback(func():
		FX.burst(mid, Color("#ff5a3a"), 30)
		FX.flash(ov, Color(1, 0.85, 0.8, 0.55), 0.25)
		FX.quake(column)
		FX.quake(kj))
	var t3 := wd.create_tween()
	t3.tween_interval(0.4)
	t3.tween_property(wd, "position:x", vs.x / 2 - wd.size.x / 2, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t3.tween_property(sub, "modulate:a", 1.0, 0.2)
	var gone := [false]
	var close := func():
		if gone[0] or not is_instance_valid(ov):
			return
		gone[0] = true
		var tc := ov.create_tween()
		tc.tween_property(ov, "modulate:a", 0.0, 0.3)
		tc.tween_callback(ov.queue_free)
	ov.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			if ov.modulate.a > 0.0 and t3.is_running() == false:
				close.call())
	var tk := ov.create_tween()
	tk.tween_interval(1.9)
	tk.tween_callback(close)

## The rivals side by side, each with its details stacked underneath, so the choice fits one screen.
func rival_columns(oc: VBoxContainer, R: Array) -> void:
	line(oc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	oc.add_child(row)
	for i in R.size():
		var f: Dictionary = R[i]
		if i:
			row.add_child(VSeparator.new())
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		row.add_child(col)
		centered(col, foe_fig(f, 72.0, false))
		var elv := maxi(1, roundi(f["s"] * 1.1 * f["v"]))
		var fname: String = D.FTR[f["fid"]]["n"] if D.FTR.has(str(f.get("fid", ""))) else D.CL[f["cls"]]["n"]
		var t := "[center][b]%s[/b]\n%s\n[color=#8b2a24][b]Level %d[/b][/color][/center]\n%s" % [f["n"], mute(fname + " · " + f["tag"]), elv,
			mute("Health %d\nPower %d\nReward %s gold\n%s XP%s" % [f["hp"], G.pw(f["hp"], f["atk"], f["def"]), G.fmt(G.rg(f)), G.fmt(G.rx(f)), ("\n" + G.tr_txt(f)) if f["tr"].size() else ""])]
		var r := rt(col, t, 15)
		r.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var idx: int = i
		var b := btn(col, "Fight", func(): fight(idx))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

## Auto fight: choose the kind of rival, and every stage that kind is fought for you.
func auto_row(oc: VBoxContainer) -> void:
	line(oc)
	lbl(oc, "Auto fight: choose a kind of rival and the climb plays itself, fighting that kind every stage." if auto_tag == "" else "Auto fight: tap another kind to switch.", "Mute")
	var fl := hrow(oc, 6)
	for t in ["Easy", "Fair", "Hard"]:
		var tg: String = t
		var b := btn(fl, "Auto · " + t, func():
			auto_tag = tg
			_auto_gen += 1
			ui(), "AltOn" if auto_tag == t else "AltButton")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.name = "auto_" + t.to_lower()

## The next auto fight: rests if hurt, waits for any pop-up, then fights the chosen kind of rival.
## Stops at a road event (yours to answer) or when your health runs low.
func _auto_next() -> void:
	if auto_tag == "" or busy or G.S == null or tab != "q":
		return
	var S = G.S
	if str(S.get("ev", "")) != "" or not (S["riv"] is Array):
		return
	var R: Array = S["riv"]
	var gen := _auto_gen
	await get_tree().create_timer(0.9 / maxi(1, spd)).timeout
	for i in 120:
		if not (get_node_or_null("ambush_popup") or get_node_or_null("menu") or get_node_or_null("kago_popup") or get_node_or_null("tiles")):
			break
		await get_tree().create_timer(0.5).timeout
	if gen != _auto_gen or auto_tag == "" or busy or G.S == null or tab != "q" or G.S["riv"] != R or str(G.S.get("ev", "")) != "":
		return
	var st := G.stats()
	var amb: bool = int(R[0].get("amb", 0)) == 1
	if S["hp"] < st["hp"] * 0.6 and S["rest"] and not G.cu("rest") and not amb:
		var p: float = (0.2 if S["asc"] >= 4 else 0.3)
		S["hp"] = mini(st["hp"], S["hp"] + ceili(st["hp"] * p))
		S["rest"] = 0
		if G.pk("meditate"):
			S["calm"] = 1
		G.save()
	if S["hp"] < st["hp"] * 0.35:
		auto_tag = ""
		ui("[b]Auto fight stopped.[/b] Your health is low. Heal in the Shop, then start it again.")
		return
	var idx := 0
	for i in R.size():
		if str(R[i].get("tag", "")) == auto_tag:
			idx = i
	fight(idx)

## Bribes, scouts and paying off an ambush.
func road_row(oc: VBoxContainer, R: Array, amb: bool) -> void:
	var S = G.S
	var f: Dictionary = R[0]
	if amb:
		lbl(oc, "A bribe to one of the ambushers weakens their leader: they start with 30% less health.", "Mute")
		line(oc)
		var r := hrow(oc)
		lbl(r, "Or pay them to let you pass. You skip the fight and get no reward.", "Mute")
		var pc := G.pcost(f)
		btn(r, "Pay them off · %s" % G.fmt(pc), func():
			var m := G.pay_off()
			if m != "":
				ui(m), "AltButton", S["gold"] < pc, pc)
		return
	if f["b"]:
		return
	line(oc)
	var r2 := hrow(oc)
	lbl(r2, "Don’t like these rivals? Scouts will find you three others.", "Mute")
	var sc := G.scost()
	btn(r2, "Send scouts · %s" % G.fmt(sc), func():
		var m := G.scout()
		if m != "":
			ui(m), "AltButton", S["gold"] < sc, sc)

## Retainers: hire up to two followers for this run and train them.
func ret_card() -> void:
	var S = G.S
	var c := card()
	var n := G.rt_n()
	sect(c, "Retainers", "従", "Up to %d followers travel with you this run%s. Train them with gold, up to level %d." % [G.RTMAX, (" (%d hired)" % n) if n else "", G.RTLV])
	for k in D.RTK:
		var L := G.rt_l(k)
		var R: Dictionary = D.RT[k]
		var r := hrow(c)
		var used := " · used this run" if (k == "kag" and L > 0 and int(S.get("kgu", 0))) else ""
		rt(r, "[b]%s %s[/b] · %s%s%s\n%s" % [R["k"], R["n"], R["r"], (" · Lv %d" % L) if L else "", used, mute(G.rt_desc(k, maxi(1, L)))])
		var bx := VBoxContainer.new()
		bx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(bx)
		if L > 0:
			if L >= G.RTLV:
				btn(bx, "Fully trained", func(): pass, "", true)
			else:
				var tc := G.rt_train(k)
				btn(bx, "Train · %s gold" % G.fmt(tc), func():
					var m := G.train(k)
					if m != "":
						ui(m), "", S["gold"] < tc, tc)
			var db := btn(bx, "Dismiss", func(): pass, "AltButton")
			db.pressed.connect(func():
				if db.text == "Dismiss":
					db.text = "Tap again to dismiss"
				else:
					ui(G.dismiss(k)))
		else:
			var hc := G.rt_hire()
			btn(bx, "Hire · %s gold" % G.fmt(hc), func():
				var m := G.hire(k)
				if m != "":
					ui(m), "", S["gold"] < hc or n >= G.RTMAX, hc if n < G.RTMAX else -1)

func temple_card() -> void:
	var S = G.S
	var c := card()
	sect(c, "Mountain temple", "寺", "Make an offering and the monks bank Honour for you at once, so you keep it even if you fall. Each offering this run costs more than the last.")
	var r := hrow(c)
	var tp := int(S.get("tp", 0))
	rt(r, "Offering\n" + mute(("Made %d this run · +%d Honour" % [tp, int(S.get("tph", 0))]) if tp else "None made this run"))
	var tc := G.tcost_t()
	btn(r, "+%d Honour · %s gold" % [G.t_hon(), G.fmt(tc)], func():
		var m := G.offer()
		if m != "":
			ui(m), "", S["gold"] < tc, tc)

func ev_card() -> void:
	var S = G.S
	var E: Dictionary = D.EV[S["ev"]]
	var c := card()
	sect(c, E["t"], E["k"], E["d"], "")
	if S["ev"] == "merchant":
		item_box(c, G.mi_get(), true)
	var fl := flow(c)
	for i in E["o"].size():
		var cost := G.ev_cost(S["ev"], i)
		var idx: int = i
		btn(fl, E["o"][i] + ((" · %s gold" % G.fmt(cost)) if cost else ""), func():
			var m := G.ev_pick(idx)
			if m != "":
				ui(m)
				to_top(), "" if i == 0 else "AltButton", cost > S["gold"], cost if cost > 0 else -1)

func tab_d() -> void:
	var S = G.S
	G.guide_seen("dojo_n")
	guide("dojo", "道", "Tap [b]Train[/b] for a little gold, but your real income is students. Hire the first one below and level them up. They keep earning while you fight and while you are away.")
	var c := card()
	sect(c, "Dojo", "道", "Tap five times to finish a training and earn gold. Your students earn while you fight.")
	# five taps make one training; the button shows how far along you are
	var tl := func(): return "Train · %s+%s gold" % [("%d / %d · " % [_dojo_taps, DOJO_TAPS]) if _dojo_taps else "", G.f2(G.tap_gold())]
	var tbh := []
	var tb := btn(c, tl.call(), func():
		_dojo_taps += 1
		if _dojo_taps >= DOJO_TAPS:
			_dojo_taps = 0
			S["gold"] += G.tap_gold()
			A.play("coin", 1.18, 2.0)
			FX.dojo_rain(self)
		else:
			A.play("coin", 0.9 + 0.04 * _dojo_taps, -5.0)
		if tbh.size() and is_instance_valid(tbh[0]):
			tbh[0].text = tl.call()
		upd(), "BigButton")
	tbh.append(tb)
	tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.button_down.connect(func(): tb.scale = Vector2(0.97, 0.97))
	tb.button_up.connect(func(): tb.scale = Vector2.ONE)
	tb.resized.connect(func(): tb.pivot_offset = tb.size / 2)
	lbl(c, "Training pays only a trickle. The real income comes from your students. Each level costs 7% more than the last, and a student's income doubles at levels 10, 25, 50, 75, 100, 125, 150 and 175, then grows four times over every 25 levels from 200. Levelling a cheaper student is often worth more than the newest one. Your dojo keeps earning while you are away (up to 2 hours). Your students and focus stay after a fall and start over when you move up an ascension.", "Mute", true)
	var u := card()
	sect(u, "Dojo upgrades", "鍛", "Sharpen your focus and take on students.")
	var r := hrow(u)
	rt(r, "[b]Sharper Focus[/b] %s\n%s" % [mute("lvl %d" % S["tl"]), mute("Next level: %s → %s gold per training. Each level adds 0.5 base gold, your gold bonuses multiply it%s." % [G.f2(G.tap_gold()), G.f2(G.tap_at(int(S["tl"]) + 1)), "" if (int(S["tl"]) + 1) % 5 else ", and this level doubles it"])])
	btn(r, "%s gold" % G.fmt(G.tcost()), func():
		if S["gold"] >= G.tcost():
			S["gold"] -= G.tcost()
			S["tl"] += 1
			ui(), "", S["gold"] < G.tcost(), G.tcost())
	# buy one level at a time, or 10, 25 or 100 at once
	line(u)
	var br := hrow(u)
	lbl(br, "Buy", "Mute").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for k in [1, 10, 25, 100]:
		var kk: int = k
		var bb := btn(br, "×%d" % k, func():
			_dj_buy = kk
			ui(), "" if _dj_buy == k else "AltButton")
		bb.name = "djbuy_%d" % k
	var shown := 0
	for i in D.DB.size():
		var b: Array = D.DB[i]
		var n := G.djn(i)
		# a student shows once the one before it has been hired
		if i > 0 and G.djn(i - 1) == 0 and n == 0:
			if shown <= i:
				line(u)
				lbl(u, "Hire a %s to meet the next student." % D.DB[i - 1][0], "Mute")
			break
		shown += 1
		var x: float = G.dmul(n)
		var nm := G.dnext(n)
		var each: float = b[2] * x
		line(u)
		var rw := hrow(u)
		rt(rw, "[b]%s[/b] %s\n%s" % [b[0], mute("lvl %d%s" % [n, (" · ×%s" % G.fmt(x)) if x > 1 else ""]), mute("%s gold/s%s%s" % [G.f2(b[2] * n * x), (" · +%s per level" % G.f2(each)) if n else " · %s at level 1" % G.f2(b[2]), (" · ×%d at %d" % [10 if nm % 1000 == 0 else (4 if nm >= 200 else 2), nm]) if nm > 0 else ""])])
		var idx: int = i
		var k: int = _dj_buy
		var cst: float = G.dcost(i, k)
		var hb := btn(rw, "%s · %s gold" % [("+%d" % k) if k > 1 else ("Hire" if n == 0 else "+1"), G.fmt(cst)], func():
			var cc: float = G.dcost(idx, k)
			if S["gold"] >= cc:
				S["gold"] -= cc
				G.dj_add(idx, k)
				A.play("coin", 1.0, -6.0)
				ui(), "", S["gold"] < cst, cst)
		hb.name = "dj_%d" % i
	lbl(u, "Income: %s gold per second." % G.f1(G.gps()), "Mute")

func tip_text(c: Dictionary) -> String:
	var S = G.S
	var out := ""
	for r in 6:
		var p: int = c["w"][r]
		if not p:
			continue
		var w: float = D.RMU[r] * (4 + 1.8 * S["lvl"])
		var d: float = D.RMU[r] * (1.5 + 0.8 * S["lvl"])
		var h: float = D.RMU[r] * (8 + 3.5 * S["lvl"])
		var kd: float = D.RMU[r] * (1 + 0.5 * S["lvl"])
		var kh: float = D.RMU[r] * (5 + 2 * S["lvl"])
		var na := G.ab_n("o", r)
		out += "[b]%s[/b]\nWeapons: %d–%d attack%s\nArmour: %d–%d defence, %d–%d health\nHelmets: %d–%d defence, %d–%d health\nCharms: %d %s\n" % [G.col("%s · %d%%" % [D.RN[r], p], D.RC[r]), roundi(w * 0.8), roundi(w * 1.25), (", %d ability" % (2 if r >= 4 else 1)) if r >= 2 else "", roundi(d * 0.8), roundi(d * 1.25), roundi(h * 0.8), roundi(h * 1.25), roundi(kd * 0.8), roundi(kd * 1.25), roundi(kh * 0.8), roundi(kh * 1.25), na, "abilities" if na > 1 else "ability"]
	return out + mute("Each rarity has 5 designs of every kind of gear. Every item rolls its own stats.")

func tab_s() -> void:
	var S = G.S
	G.guide_seen("shop_n")
	guide("shop", "宝", "A chest holds four items for your weapon, armour, helmet and charm. After you open one, the [b]Gear[/b] tab shows what you carry. The Healer restores all your health when a rest is not enough.")
	var st := G.stats()
	var hc := G.hcost()
	var c := card()
	sect(c, "Healer", "癒", "Restores all your health. The price rises as you progress.")
	var r := hrow(c)
	rt(r, "[b]Full heal[/b]\n" + mute("Health %d / %d" % [S["hp"], st["hp"]]))
	btn(r, "Heal · %s gold" % G.fmt(hc), func():
		S["gold"] -= hc
		S["hp"] = st["hp"]
		ui("You are fully healed."), "", S["gold"] < hc or S["hp"] >= st["hp"], hc if S["hp"] < st["hp"] else -1)
	var cc := card()
	sect(cc, "Treasure chests", "宝", "Each chest holds 4 randomly rolled items: a weapon or armour, a helmet or charm, and two of any kind. Tap Odds to see what a chest can hold. Prices rise as you progress. Buy 5, 10 or 25 at once to see the best 5 items.")
	for i in D.CH.size():
		line(cc)
		var rw := hrow(cc)
		rt(rw, "[b]%s %s[/b]" % [D.CH[i]["k"], D.CH[i]["n"]]).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var tip := rt(cc, tip_text(D.CH[i]), 16)
		tip.visible = false
		btn(rw, "Odds", func(): tip.visible = not tip.visible, "AltButton")
		var lk := G.lockd(i)
		if lk:
			btn(rw, "Unlocks at stage %d" % D.CH[i]["u"], func(): pass, "", true, 1 << 60)
		else:
			buy_row(cc, i)
	temple_card()

const SLOT_K := {"w": "刀", "a": "鎧", "k": "兜", "o": "守"}
## One piece of gear: a tag tinted with its rarity colour and a round crest (mon) with its slot's kanji.
func item_box(parent: Control, it: Dictionary, cmp := false, empty := "") -> HBoxContainer:
	var rc: Color = UITheme.LINE if empty != "" else hex(D.RC[it["r"]])
	var s := StyleBoxFlat.new()
	s.bg_color = UITheme.CARD.lerp(rc, 0.07) if empty == "" else UITheme.BG
	s.border_color = Color(rc, 0.75)
	s.set_border_width_all(1)
	s.border_width_left = 5
	s.set_corner_radius_all(9)
	s.content_margin_left = 8
	s.content_margin_right = 10
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	s.shadow_color = Color(rc, 0.18) if empty == "" else Color(0, 0, 0, 0)
	s.shadow_size = 3
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", s)
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 9)
	p.add_child(h)
	var mon := FX.Mon.new()
	mon.k = SLOT_K.get(str(it.get("s", "w")), "刀")
	mon.c = rc if empty == "" else Color("#b9ab92")
	mon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(mon)
	if empty != "":
		rt(h, mute(empty))
	else:
		rt(h, G.it_text(it, cmp))
	return h

var gf := "all"
func tab_g() -> void:
	var S = G.S
	if S["inv"].size() > 0:
		guide("gear", "具", "Wear the stronger item in each slot. [b]Forging[/b] makes an item stronger for good, and you can sell what you do not need.")
	var c := card()
	sect(c, "Equipped", "具", "Forging adds 10% to an item for good. Reforging rerolls its stats and abilities, and you choose which version to keep.")
	for s in D.SLOTS:
		lbl(c, D.SN[s], "Mute")
		var it = S.get(s)
		if not (it is Dictionary):
			item_box(c, {"r": 0, "n": "", "s": s, "q": 0, "l": 0, "ab": []}, false, "Empty. %s come from chests." % ("Helmets" if s == "k" else "Charms"))
			continue
		var h := item_box(c, it)
		var bv := VBoxContainer.new()
		h.add_child(bv)
		var slot: String = s
		var mx: bool = int(it.get("f", 0)) >= G.fmax(it)
		var fc := G.fcost(it)
		var rc := G.rcost(it)
		if mx:
			btn(bv, "Fully forged", func(): pass, "AltButton", true)
		else:
			btn(bv, "Forge +%d · %s" % [int(it.get("f", 0)) + 1, G.fmt(fc)], func():
				var m := G.forge(slot)
				if m != "":
					ui(m), "", S["gold"] < fc, fc)
		btn(bv, "Reforge · %s" % G.fmt(rc), func(): reforge_screen(slot), "AltButton", S["gold"] < rc, rc)
	var inv: Array = S["inv"].filter(func(i): return gf == "all" or i["s"] == gf)
	inv.sort_custom(func(x, y):
		if x["r"] != y["r"]:
			return x["r"] > y["r"]
		return G.ipw(x) > G.ipw(y))
	var ic := card()
	sect(ic, "Inventory (%d)" % S["inv"].size(), "蔵", "Tap an underlined word to see what it does.")
	var hr := flow(ic)
	btn(hr, "Equip best", func():
		var n := G.equip_best()
		ui(("Equipped your best gear in %d slot%s." % [n, "" if n == 1 else "s"]) if n else "You already wear your best gear."))
	btn(hr, "Sell weaker", func():
		var r := G.sell_weaker()
		ui(("Sold %d weaker item%s for %s gold." % [r[0], "" if r[0] == 1 else "s", G.fmt(r[1])]) if r[0] else "Nothing weaker than what you wear."), "AltButton")
	btn(hr, "Sell Common & Uncommon", func():
		var lo: Array = S["inv"].filter(func(i): return i["r"] <= 1)
		for it in lo:
			S["gold"] += G.sell_v(it)
		S["inv"] = S["inv"].filter(func(i): return i["r"] > 1)
		ui(("Sold %d items." % lo.size()) if lo.size() else ""), "AltButton")
	var fl := flow(ic)
	for pr in [["all", "All"], ["w", "Weapons"], ["a", "Armour"], ["k", "Helmets"], ["o", "Charms"]]:
		var k: String = pr[0]
		var n: int = S["inv"].filter(func(i): return k == "all" or i["s"] == k).size()
		btn(fl, "%s %d" % [pr[1], n], func():
			gf = k
			ui(), "" if gf == k else "AltButton")
	lbl(ic, "Numbers in brackets compare with what you are wearing.", "Mute")
	if inv.is_empty():
		lbl(ic, "Nothing here yet. Open chests in the Shop.", "Mute")
	for it in inv:
		var h := item_box(ic, it, true)
		var bv := VBoxContainer.new()
		h.add_child(bv)
		var item: Dictionary = it
		btn(bv, "Equip", func():
			var cur = S.get(item["s"])
			G.keep_hp(func():
				S["inv"] = S["inv"].filter(func(i): return i["id"] != item["id"])
				if cur is Dictionary:
					S["inv"].append(cur)
				S[item["s"]] = item)
			ui())
		btn(bv, "Sell %d" % G.sell_v(it), func():
			S["gold"] += G.sell_v(item)
			S["inv"] = S["inv"].filter(func(i): return i["id"] != item["id"])
			ui(), "AltButton")

func reforge_screen(slot: String) -> void:
	var S = G.S
	var old: Dictionary = S[slot]
	var nw := G.reforge(slot)
	if nw.is_empty():
		return
	clear(true)
	hero_title(app, "鍛", "Reforged")
	lbl(app, "The smith hands you both versions. Keep one; the other goes back into the fire.", "Mute", true)
	var c := card()
	lbl(c, "Before", "Mute")
	item_box(c, old)
	lbl(c, "After", "Mute")
	item_box(c, nw, true)
	var r := hrow(app)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	btn(r, "Keep the new one", func():
		G.keep_hp(func(): S[slot] = nw)
		G.save()
		ui("You keep the reforged %s." % nw["n"]))
	btn(r, "Keep the old one", func():
		G.save()
		ui("You keep your old %s." % old["n"]), "AltButton")

func tab_h() -> void:
	var S = G.S
	var st := G.stats()
	var c: Dictionary = D.CL[S["cls"]]
	var hc := card()
	centered(hc, RealView.make(S["lk"], S["cls"], 120, false))
	lbl(hc, S["name"], "H2", true)
	lbl(hc, "%s %s · %s · Level %d" % [S["g"], c["n"], G.rk(), S["lvl"]], "Mute", true)
	lbl(hc, c["d"], "Mute", true)
	var cz := Button.new()
	cz.text = "Customize"
	cz.theme_type_variation = "AltButton"
	cz.pressed.connect(customize_screen)
	centered(hc, cz)
	var ac := card()
	sect(ac, "Attributes", "力")
	var gr := GridContainer.new()
	gr.columns = 2
	gr.add_theme_constant_override("h_separation", 16)
	ac.add_child(gr)
	for pr in [["Health", "%d / %d" % [S["hp"], st["hp"]]], ["Attack", str(st["atk"])], ["Defence", str(st["def"])], ["Critical chance", "%d%%" % roundi(st["crit"] * 100)],
			["Lifesteal", "%d%%" % roundi(st["leech"] * 100)], ["Armour piercing", "%d%%" % roundi(st["pierce"] * 100)], ["Evasion", "%d%%" % roundi(st["dodge"] * 100)],
			["Healing after a win", "%d%%" % roundi(G.ab_s("mend") * 100)], ["XP bonus", "+%d%%" % roundi(G.ab_s("wis") * 100)], ["Gold bonus", "%+d%%" % roundi((G.gold_mult() - 1) * 100)],
			["Power rating", str(G.pw(st["hp"], st["atk"], st["def"]))], ["Experience", "%d / %d" % [S["xp"], G.need()]]]:
		lbl(gr, pr[0])
		var v := Label.new()
		v.text = pr[1]
		v.add_theme_font_override("font", UITheme.bold)
		gr.add_child(v)
	perk_cards()
	var rc := card()
	sect(rc, "This run", "旅", "Wins %d · Defeats %d · Ascension %d · Honour banked %d%s" % [S["wins"], S["losses"], S["asc"], G.M["honor"], G.lp_txt()])

func perk_cards() -> void:
	var own := false
	for k in D.PK:
		if G.pk(k):
			own = true
	var c := card()
	sect(c, "Kago", "加護", "Blessings from the gods, earned as you level up. Each kago grows %d%% stronger for every other kago you carry from its god, and %d%% for every legendary its god is part of." % [roundi(D.KIN * 100), roundi(D.KINL * 100)])
	if not own:
		lbl(c, "None yet. Level up to receive your first.", "Mute")
	else:
		for g in D.GOD:
			var ks := D.PK.keys().filter(func(k): return D.PK[k]["g"] == g)
			if not ks.any(func(k): return G.pk(k) > 0):
				continue
			var t := "[b]%s[/b] %s" % [G.col(D.GOD[g]["n"], D.GOD[g]["c"]), mute(D.GOD[g]["t"])]
			var kb := 0.0
			for k in ks:
				if G.pk(k):
					kb = G.kin(k)
			t += "\n" + ("[b]Kindred · each %s kago is %d%% stronger[/b]" % [D.GOD[g]["n"], roundi((kb - 1.0) * 100)] if kb > 1.0 else mute("Carry a second kago of %s and each grows %d%% stronger" % [D.GOD[g]["n"], roundi(D.KIN * 100)]))
			if D.GODL.has(g):
				t += "\n[i]%s[/i]" % mute(D.GODL[g])
			for k in ks:
				var r := G.pk(k)
				var ln: Array = G.links(k)
				var kt := "%s%s%s — %s" % ["● " if r else "○ ", D.PK[k]["n"], (" " + D.RO[r] + ((" / " + D.RO[D.PK[k]["m"]]) if D.PK[k]["m"] > 1 else "")) if r else "", D.PK[k]["d"]]
				# kago joined to another in a legendary glow gold, so the pairs stand out
				t += "\n" + ("[color=#ffe9a8][b]%s[/b][/color] [color=#ffd977]· linked: %s[/color]" % [kt, ", ".join(ln)] if ln.size() else mute(kt))
			rt(c, t)
	var lc := card()
	sect(lc, "Legendary kago", "伝", "Take both kago a legendary needs and it can appear in your kago choices.")
	for k in D.LEGD:
		var L: Dictionary = D.LEGD[k]
		var st := "Owned" if G.pk(k) else ("Ready: can appear in your next kago choice" if L["req"].all(func(r): return G.pk(r) > 0) else "Locked")
		var needs := []
		for r in L["req"]:
			needs.append(("● " if G.pk(r) else "○ ") + D.PK[r]["n"])
		var lit: bool = st != "Locked"
		rt(lc, "[b]%s[/b] %s\n%s\n%s" % [G.col(L["n"], "#ffe9a8") if lit else L["n"], mute(D.GOD[L["g"][0]]["n"] + " + " + D.GOD[L["g"][1]]["n"]), mute(L["d"]), ("[color=#ffd977]Needs %s · [b]%s[/b][/color]" % [" and ".join(needs), st]) if lit else mute("Needs " + " and ".join(needs) + " · [b]" + st + "[/b]")])

func perk_pick(msg: String) -> void:
	var S = G.S
	var av = S.get("off")
	var ok: bool = av is Array and av.size() > 0 and av.all(func(k): return D.PK.has(k) or D.LEGD.has(k))
	if not ok:
		S["off"] = G.offers()
		G.save()
		av = S["off"]
	if av.is_empty():
		S["pend"] = 0
		ui(msg)
		return
	# the road (with the victory message) stays behind the glowing offer
	_no_perk = true
	ui(msg)
	_no_perk = false
	var head := "Level %d · %s" % [S["lvl"], ("%d picks left" % S["pend"]) if S["pend"] > 1 else "choose one kago"]
	kago_popup(av, func(key: String):
		var pc: float = float(S["hp"]) / G.stats()["hp"]
		S["off"] = null
		S["pk"][key] = G.pk(key) + 1
		S["hp"] = maxi(1, roundi(pc * G.stats()["hp"]))
		S["pend"] -= 1
		G.save()
		ui(msg)
		to_top(), "The gods grant a blessing", head, false)

# ---------------- customising ----------------
func customize_screen() -> void:
	clear(true)
	lbl(app, "Customize", "H1")
	var pv := shrine(G.S["lk"], G.S["cls"])
	var c := card()
	cust_ui(c, G.S["lk"], func():
		G.M["lk"] = G.S["lk"].duplicate()
		G.save(), G.S["cls"], pv, str(G.S.get("g", "")))
	var b := btn(app, "Done", func(): ui(); to_top())
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

## Adds the shrine preview at this point in the screen; it stays pinned to the top as you scroll.
func shrine(l: Dictionary, cls: String) -> ShrineView:
	pin_ph = Control.new()
	pin_ph.name = "pv"
	pin_ph.custom_minimum_size = Vector2(0, ShrineView.H)
	pin_ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	app.add_child(pin_ph)
	var v := ShrineView.make(l, cls)
	v.name = "shrine"
	column.add_child(v)
	# taps on the preview stop here, so they can't press options scrolled under it; the wheel still scrolls
	v.mouse_filter = Control.MOUSE_FILTER_STOP
	v.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			scroll.scroll_vertical += int(60 * e.factor if e.factor > 0 else 60) * (1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))
	pin_view = v
	_pin()
	return v

func _pin() -> void:
	if pin_view == null or pin_ph == null:
		return
	var o: Vector2 = pin_ph.global_position - column.global_position
	pin_view.position = Vector2(o.x, maxf(0.0, o.y))
	pin_view.size = Vector2(pin_ph.size.x, ShrineView.H)

func cust_ui(el: VBoxContainer, l: Dictionary, cb: Callable, cls: String, pv = null, gen := "") -> void:
	for ch in el.get_children():
		el.remove_child(ch)
		ch.queue_free()
	var redo := func(): cust_ui(el, l, cb, cls, pv, gen); if cb.is_valid(): cb.call()
	if pv != null:
		pv.set_look(l, cls)
	else:
		centered(el, RealView.make(l, cls if cls != "" else "ronin", 110, false))
	lbl(el, "Quick looks", "Mute")
	var pf := flow(el)
	for p in D.PRE:
		var pre: Dictionary = p
		btn(pf, p["n"], func():
			for k in pre:
				if k != "n":
					l[k] = pre[k]
			redo.call(), "AltButton")
	var toggles := func(title: String, k: String, names: Array, lux := false):
		lbl(el, title, "Mute")
		var f := flow(el)
		for i in names.size():
			var u = null
			if lux and i > 0:
				for x in D.UL:
					if x["k"] == k and x["v"] == i:
						u = x
			var locked := not G.ulk(u)
			var t: String = names[i]
			if locked:
				t += " (" + (("Lv %d" % u["lv"]) if u.has("lv") else ("Ascension %d" % u["asc"])) + ")"
			var v := i
			btn(f, t, func(): l[k] = v; redo.call(), "AltOn" if int(l.get(k, 0)) == i else "AltButton", locked)
	var swatches := func(title: String, k: String, arr: Array):
		lbl(el, title, "Mute")
		var f := flow(el)
		for cv in arr:
			var b := Button.new()
			b.custom_minimum_size = Vector2(32, 32)
			b.tooltip_text = cv
			var s := StyleBoxFlat.new()
			s.bg_color = hex(cv)
			s.set_corner_radius_all(16)
			var on: bool = str(l.get(k, "")) == cv
			s.border_color = UITheme.GOLD if on else UITheme.LINE
			s.set_border_width_all(3 if on else 2)
			for st in ["normal", "hover", "pressed", "focus"]:
				b.add_theme_stylebox_override(st, s)
			var val: String = cv
			b.pressed.connect(func(): l[k] = val; redo.call())
			f.add_child(b)
	toggles.call("Outfit", "o", ["Class default", "Ronin cloak", "Bushi plate", "Merchant robe"])
	swatches.call("Armour colour", "a", D.ARM)
	swatches.call("Trim colour", "c", D.ACC)
	swatches.call("Skin", "s", D.SKIN)
	toggles.call("Headgear", "h", ["Lacquered hat", "Iron war hat", "Horned war hat", "Straw hat"])
	toggles.call("Hair", "x", ["Short", "Long"])
	if gen != "Woman":
		toggles.call("Facial hair", "fh", ["None", "Stubble", "Moustache", "Goatee", "Full beard", "Long beard", "Grey long beard"])
	if gen != "Man":
		toggles.call("Makeup", "mk", ["None", "Red lips", "Rosy cheeks", "Lips and cheeks", "White powder and red lips"])
	toggles.call("Face mask", "m", ["Off", "On"])
	if int(l.get("m", 0)) and gen != "Man":
		lbl(el, "Makeup is hidden while the face mask is on.", "Mute")
	rt(el, "[b]Earned luxuries[/b] " + mute("(unlocked by levels and ascensions)"))
	toggles.call("Mantle", "mt", ["Off", "On"], true)
	toggles.call("Helmet crest", "cr", ["None", "Gold crescent", "Dragon crest"], true)
	toggles.call("Back swords", "bs", ["Off", "Twin swords"], true)
	toggles.call("Armour finish", "fn", ["Standard", "Gilded", "Obsidian"], true)
	toggles.call("Red sun halo", "sun", ["Off", "On"], true)
	toggles.call("Spirit aura", "au", ["Off", "On"], true)

# ---------------- hall, new run ----------------
## The game's logo: the gorinto (five-ring stone pagoda) over a red sun, the name and 五輪.
func logo_title(parent: Control, on_dark := false) -> void:
	var tr := TextureRect.new()
	tr.texture = load("res://art/gorin_logo.png")
	tr.custom_minimum_size = Vector2(150, 150)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(tr)
	var tl := lbl(parent, "Gorin", "H1", true)
	tl.add_theme_font_size_override("font_size", 44)
	var kj := lbl(parent, "五輪 · the five rings", "Mute", true)
	if on_dark:
		tl.add_theme_color_override("font_color", Color("#fff1d6"))
		kj.add_theme_color_override("font_color", Color("#e9c46a"))

func hero_title(parent: Control, kanji: String, title: String) -> void:
	lbl(parent, kanji, "Kanji", true)
	lbl(parent, title, "H1", true)

## A card's heading in the one shared style: a bold title (and an optional line under it) on the left,
## a large lacquer-red kanji seal on the right. Returns the title column so callers can add to it.
func sect(parent: Control, title: String, kanji: String, desc := "", desc_style := "Mute") -> VBoxContainer:
	var hh := hrow(parent)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(tv)
	lbl(tv, title, "H2")
	if desc != "":
		lbl(tv, desc, desc_style)
	var kj := lbl(hh, kanji, "Kanji")
	kj.add_theme_font_size_override("font_size", 48 if kanji.length() < 2 else 36)
	kj.size_flags_horizontal = Control.SIZE_SHRINK_END
	kj.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	kj.modulate.a = 0.85
	return tv

var _hall_goq = null
func hall(msg := "", keep := false) -> void:
	var M := G.M
	A.music("calm")
	var a := int(M["asc"])
	# spending Honor or picking an ascension redraws the hall where it was, with the same words
	var sv := scroll.scroll_vertical
	clear(not keep)
	if not keep or _hall_goq == null:
		_hall_goq = G.pick(D.GOQ)
	logo_title(app)
	lbl(app, "Climb %d stages and defeat five warlords to become Shogun. You have one life: fall once and the run ends, but your Honour lasts." % D.NS, "Mute", true)
	if msg != "":
		rt(card(), msg)
	big_go(app, _hall_goq, ("Begin a new run · best stage %d" % M["best"]) if int(M["best"]) else "Begin your first run", create_screen)
	var hr := flow(app)
	hr.alignment = FlowContainer.ALIGNMENT_CENTER
	for o in [["Daily shrine", daily_screen], ["Achievements", collections_screen], ["How to play", func(): menu("howto")], ["Save slot %d" % (G.slot + 1), func(): menu("saves")]]:
		var b := btn(hr, o[0], o[1], "AltButton")
		b.name = o[0].split(" ")[0].to_lower()
	if int(M["best"]) > 0 and int(M["honor"]) >= 5:
		guide("legacy", "誉", "You have Honour to spend. Choose a lasting upgrade in the [b]Hall of Legacy[/b] below, then begin a new run.")
	var c := card()
	var ht := sect(c, "Hall of Legacy", "誉", "Best stage: %d. Honour permanently strengthens every future run." % M["best"])
	rt(ht, "Honour [b]%d[/b]" % M["honor"])
	for g in D.LG:
		var r := G.lg(g["k"])
		var cost := 5 * (r + 1)
		line(c)
		var rw := hrow(c)
		rt(rw, "[b]%s[/b] %s\n%s" % [g["n"], mute("%d/%d" % [r, g["m"]]), mute(g["d"])])
		var key: String = g["k"]
		var mx: int = g["m"]
		btn(rw, "Max" if r >= mx else "%d Honour" % cost, func():
			if M["honor"] >= cost and G.lg(key) < mx:
				M["honor"] -= cost
				M["leg"][key] = G.lg(key) + 1
				G.save()
				A.play("coin")
				hall(msg, true), "", r >= mx or M["honor"] < cost)
	var ac := card()
	sect(ac, "Ascension", "昇", "Beat the final boss to unlock a harder ascension. Higher ascensions earn more Honour.")
	var f := flow(ac)
	for i in int(M["ascMax"]) + 1:
		var v := i
		btn(f, str(i), func(): M["asc"] = v; G.save(); hall(msg, true), "AltOn" if i == a else "AltButton")
	var mods := []
	for i in a:
		mods.append("• A%d: %s" % [i + 1, D.ASC[i]])
	lbl(ac, "\n".join(mods) if mods.size() else "• No modifiers", "Mute")
	curse_card(msg)
	if keep:
		_hold_scroll(sv)

func create_screen(daily := false) -> void:
	clear(true)
	# The last samurai you played is remembered, so a new run or ascension starts with the same character.
	var me: Dictionary = G.M.get("me") if G.M.get("me") is Dictionary else {}
	if me.is_empty() and G.S is Dictionary and G.S.has("cls"):
		me = {"name": G.S.get("name", ""), "g": G.S.get("g", "Woman"), "cls": G.S["cls"]}
	var g := [str(me.get("g", "Woman"))]
	var cls := [str(me.get("cls", "ronin"))]
	if not D.CL.has(cls[0]):
		cls[0] = "ronin"
	var lk: Dictionary = {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "x": 1, "m": 0}
	if G.M.get("lk") is Dictionary:
		for k in G.M["lk"]:
			lk[k] = G.M["lk"][k]
	if me.is_empty():
		lk["h"] = 0
	lbl(app, "Your samurai" if not me.is_empty() else "Create your samurai", "H1", true)
	if daily:
		lbl(app, "Daily shrine · %s. Everyone meets the same rivals and kago today, with no ascension or curses. You get one climb a day." % G.today(), "Mute", true)
		_privacy_card(app)
	elif not me.is_empty():
		lbl(app, "Your last samurai is ready. Change anything you like.", "Mute", true)
	if guide("create", "名", "Name your samurai, then choose a gender, a type and a look. Each type fights in its own way, and you can change all of it before any run."):
		pass
	elif me.is_empty() or int(G.M["best"]) == 0:
		# a new samurai gets the offer to learn the game first
		var tc := card()
		var tr := hrow(tc, 10)
		var tl := lbl(tr, "New to the climb? A short guide shows how it works.", "Mute")
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var hb := btn(tr, "How to play", func(): menu("howto"), "AltButton")
		hb.name = "howto"
	var pv := shrine(lk, cls[0])
	var nc := card()
	sect(nc, "Name", "名")
	var nm := LineEdit.new()
	nm.max_length = 14
	nm.placeholder_text = "Your name"
	nm.text = str(me.get("name", "")) if str(me.get("name", "")) != "Nameless" else ""
	nc.add_child(nm)
	_phone_text(nm, "Your samurai's name")
	var gc := card()
	sect(gc, "Gender", "性")
	var gr := hrow(gc)
	var cc := card()
	sect(cc, "Samurai type", "型")
	var cr := VBoxContainer.new()
	cc.add_child(cr)
	var ap := card()
	sect(ap, "Appearance", "装")
	var cu := VBoxContainer.new()
	cu.add_theme_constant_override("separation", 6)
	ap.add_child(cu)
	var refresh_cu := func(): cust_ui(cu, lk, Callable(), cls[0], pv, g[0])
	var gbtns := []
	for v in ["Woman", "Man"]:
		var val: String = v
		var b := btn(gr, v, func():
			g[0] = val
			lk["x"] = 1 if val == "Woman" else 0
			lk[("fh" if val == "Woman" else "mk")] = 0
			for x in gbtns:
				x.theme_type_variation = "AltOn" if x.text == val else "AltButton"
			refresh_cu.call(), "AltOn" if v == g[0] else "AltButton")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gbtns.append(b)
	var cbtns := []
	for k in D.CL:
		var key: String = k
		var b := btn(cr, "%s\n%s" % [D.CL[k]["n"], D.CL[k]["d"]], func():
			cls[0] = key
			lk["h"] = {"ronin": 0, "bushi": 1, "merchant": 3}[key]
			for x in cbtns:
				x.theme_type_variation = "AltOn" if x.get_meta("k") == key else "AltButton"
			refresh_cu.call(), "AltOn" if k == cls[0] else "AltButton")
		b.set_meta("k", key)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cbtns.append(b)
	refresh_cu.call()
	var go := btn(app, "Begin the climb", func():
		var n := nm.text.strip_edges()
		legend_screen(n if n != "" else "Nameless", g[0], cls[0], lk, daily))
	go.name = "go"
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func legend_screen(nm: String, g: String, cls: String, lk: Dictionary, daily := false) -> void:
	# each run the gods offer three legendary kago, drawn at random and in a random order;
	# they rise in a glowing pop-up over the creation screen, and the one chosen starts the climb.
	# Some start locked behind achievements. The daily shrine offers everyone the same three.
	var offer: Array = []
	for k in D.LEGD:
		if G.leg_ok(k) or daily:
			offer.append(k)
	if daily:
		seed(hash(G.today() + ":start"))
	offer.shuffle()
	if daily:
		randomize()
	offer = offer.slice(0, 3)
	kago_popup(offer, func(key: String):
		G.new_run(nm, g, cls, lk, [key], daily)
		tab = "q"
		ui()
		to_top())

## Each god's mark, drawn in the glowing kago pop-up.
const GOD_KJ := {"hach": "戦", "rai": "雷", "fuj": "風", "sus": "嵐", "ama": "日", "tsu": "月", "ina": "稲",
	"mag": "毒", "sui": "水", "kag": "火", "oya": "山"}

## A dark, glowing pop-up with three legendary kago stacked as shining panels; tapping one picks it.
func kago_popup(offer: Array, on_pick: Callable, title := "The gods offer a blessing", sub := "Choose one kago to carry up the mountain", start := true) -> void:
	var old := get_node_or_null("kago_popup")
	if old:
		old.queue_free()
		old.name = "kago_popup_gone"
	var vs := get_viewport_rect().size
	var ov := Control.new()
	ov.name = "kago_popup"
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 50
	ov.size = vs
	add_child(ov)
	var dark := ColorRect.new()
	dark.color = Color(0.05, 0.02, 0.02, 0.93)
	dark.size = vs
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(dark)
	# a warm glow behind the offer, breathing slowly (drawn as soft rings, no texture, so every graphics card shows it the same)
	var glow := FX.Glow.new()
	glow.color = Color(1.0, 0.68, 0.28)
	var gd := minf(minf(vs.x, vs.y) * 1.25, 1400.0)
	glow.size = Vector2(gd, gd)
	glow.position = Vector2(vs.x / 2, vs.y * 0.5) - glow.size / 2
	glow.pivot_offset = glow.size / 2
	ov.add_child(glow)
	var gl := glow.create_tween().set_loops()
	gl.tween_property(glow, "scale", Vector2(1.12, 1.12), 1.6).set_trans(Tween.TRANS_SINE)
	gl.tween_property(glow, "scale", Vector2.ONE, 1.6).set_trans(Tween.TRANS_SINE)
	var w := minf(vs.x - 28, COL_W - 28)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.custom_minimum_size.x = w
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(box)
	var kj := Label.new()
	kj.text = "加護"
	kj.theme_type_variation = "Kanji"
	kj.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kj.add_theme_font_size_override("font_size", 88)
	kj.add_theme_color_override("font_color", Color("#ffe2a0"))
	kj.add_theme_color_override("font_outline_color", Color(0.85, 0.45, 0.1, 0.55))
	kj.add_theme_constant_override("outline_size", 22)
	box.add_child(kj)
	for t in [[title, 30, Color("#fff1d6")], [sub, 18, Color("#d9bf98")]]:
		var l := Label.new()
		l.text = t[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_override("font", UITheme.bold)
		l.add_theme_font_size_override("font_size", t[1])
		l.add_theme_color_override("font_color", t[2])
		box.add_child(l)
	# the monk's word on kago, once on a first climb
	var gid := "kago_start" if start else "kago"
	if G.guide_new(gid):
		G.guide_seen(gid)
		var gl2 := Label.new()
		gl2.text = ("A kago is a blessing of the gods that changes how you fight. A legendary kago joins two gods; choose the one that speaks to you to begin." if start
			else "Each level, the gods offer kago. Kago from the same god grow stronger together, so build around one or two gods. The right pair of gods opens a legendary kago.")
		gl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gl2.add_theme_font_size_override("font_size", 16)
		gl2.add_theme_color_override("font_color", Color("#f3e6c8"))
		gl2.name = "guide_" + gid
		box.add_child(gl2)
	var picked := [false]
	var panels := []
	for k in offer:
		# a legendary kago (two gods, gold edge) or a plain one (one god, its rank)
		var is_l: bool = D.LEGD.has(k)
		var L: Dictionary = D.LEGD[k] if is_l else D.PK[k]
		var gs: Array = L["g"] if is_l else [L["g"]]
		var gc := Color(D.GOD[gs[0]]["c"])
		# a plain kago that would complete a legendary with one you carry glows brighter and breathes
		var link: bool = not is_l and G.opens(k).size() > 0
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#1d1210").lerp(gc, 0.12).lerp(Color("#ffd977"), 0.1 if link else 0.0)
		sb.border_color = Color("#ffd977") if is_l else (Color("#ffeeb0") if link else gc.lightened(0.25))
		sb.set_border_width_all(5 if link else (4 if is_l else 3))
		sb.set_corner_radius_all(12)
		sb.shadow_color = Color(1.0, 0.86, 0.45, 0.85) if link else Color(gc.lightened(0.2), 0.75)
		sb.shadow_size = 22 if link else 14
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 12
		sb.content_margin_bottom = 12
		var pn := PanelContainer.new()
		pn.add_theme_stylebox_override("panel", sb)
		pn.mouse_filter = Control.MOUSE_FILTER_STOP
		box.add_child(pn)
		if link:
			var pt := pn.create_tween().set_loops()
			pt.tween_method(func(v: float): sb.shadow_size = roundi(v), 16.0, 34.0, 1.3).set_trans(Tween.TRANS_SINE)
			pt.tween_method(func(v: float): sb.shadow_size = roundi(v), 34.0, 16.0, 1.3).set_trans(Tween.TRANS_SINE)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pn.add_child(h)
		# the gods' marks, one over the other
		var mk := VBoxContainer.new()
		mk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mk.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(mk)
		for gg in gs:
			var ml := Label.new()
			ml.text = GOD_KJ.get(gg, "神")
			ml.theme_type_variation = "Kanji"
			ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ml.add_theme_font_size_override("font_size", 40)
			ml.add_theme_color_override("font_color", Color(D.GOD[gg]["c"]).lightened(0.35))
			ml.add_theme_color_override("font_outline_color", Color(D.GOD[gg]["c"], 0.5))
			ml.add_theme_constant_override("outline_size", 12)
			ml.custom_minimum_size.x = 56
			mk.add_child(ml)
			# a small gold mark under the god's sign when you already carry their kago
			var gn := G.god_n(gg)
			if gn > 0:
				var bl := Label.new()
				bl.text = "held ×%d" % gn
				bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				bl.add_theme_font_override("font", UITheme.bold)
				bl.add_theme_font_size_override("font_size", 15)
				bl.add_theme_color_override("font_color", Color("#ffd977"))
				mk.add_child(bl)
		var gods := []
		for gg in gs:
			var gn := G.god_n(gg)
			gods.append("[color=%s]%s[/color]%s" % [Color(D.GOD[gg]["c"]).lightened(0.3).to_html(false), D.GOD[gg]["n"],
				(" [color=#ffd977]· you carry %d[/color]" % gn) if gn > 0 else ""])
		var foot := ""
		if is_l:
			var reqs := []
			for r in L["req"]:
				reqs.append(D.PK[r]["n"])
			if start:
				foot = "\n[color=#b9a688][i]Also starts you with %s.[/i][/color]" % " and ".join(reqs)
			foot += "\n[color=#ffd977][i]Your %s and %s kago each grow %d%% stronger.[/i][/color]" % [D.GOD[gs[0]]["n"], D.GOD[gs[1]]["n"], roundi(D.KINL * 100)]
		else:
			var kb := G.kin(k)
			var gnk := G.god_n(gs[0]) - (1 if G.pk(k) else 0)
			if kb > 1.0:
				foot += "\n[color=#ffd977][i]Kindred: %d%% stronger from the other %s blessings you carry.[/i][/color]" % [roundi((kb - 1.0) * 100), D.GOD[gs[0]]["n"]]
			if not G.pk(k) and gnk > 0:
				foot += "\n[color=#ffd977][i]Your %d %s kago each grow %d%% stronger.[/i][/color]" % [gnk, D.GOD[gs[0]]["n"], roundi(D.KIN * 100)]
			for ln in G.opens(k):
				foot += "\n[color=#ffd977][b]Opens a legendary: %s[/b][/color]" % ln
		if not is_l:
			var rk := G.pk(k)
			var gline: String = D.GOD[gs[0]]["t"]
			if L["m"] > 1:
				gline += " · " + ((D.RAR[rk - 1] + " → " + D.RAR[mini(rk, 4)]) if rk else "New")
			gods.append("[color=#b9a688]%s[/color]" % gline)
		var tx := RichTextLabel.new()
		tx.bbcode_enabled = true
		tx.fit_content = true
		tx.scroll_active = false
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# a fixed width from the start, so the text never wraps letter by letter before the layout settles
		tx.custom_minimum_size.x = w - 28 - 56 - 14 - (8 if is_l else 6)
		tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tx.add_theme_font_override("bold_font", UITheme.bold)
		tx.add_theme_font_size_override("normal_font_size", 17)
		tx.add_theme_font_size_override("bold_font_size", 24)
		tx.add_theme_color_override("default_color", Color("#f3e6cf"))
		var gl_txt: String = " + ".join(gods) if is_l else gods[0] + " · " + gods[1]
		tx.text = "%s[b][color=#ffd977]%s[/color][/b]\n%s\n%s%s" % ["" if start else ("[color=#ffd977][b]LEGENDARY[/b][/color]\n" if is_l else ""), L["n"], gl_txt, L["d"], foot]
		h.add_child(tx)
		panels.append(pn)
		var key: String = k
		pn.gui_input.connect(func(e):
			var down: bool = (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed) or (e is InputEventScreenTouch and e.pressed)
			if not down or picked[0] or ov.modulate.a < 0.99:
				return
			picked[0] = true
			A.play("kago", 1.0, -2.0)
			FX.flash(pn, Color(1, 0.95, 0.8, 0.8), 0.35)
			FX.burst(pn, gc.lightened(0.3), 24)
			var tc := ov.create_tween()
			tc.tween_property(pn, "scale", Vector2(1.04, 1.04), 0.15)
			for q in panels:
				if q != pn:
					tc.parallel().tween_property(q, "modulate:a", 0.0, 0.3)
			tc.tween_interval(0.45)
			tc.tween_property(ov, "modulate:a", 0.0, 0.3)
			tc.tween_callback(func():
				ov.queue_free()
				ov.name = "kago_popup_gone"
				on_pick.call(key)))
	# lay the offer out in the middle of the screen, shrinking it on a short screen.
	# Wait until the boxes stop changing size: on some computers the text takes a few frames to settle,
	# and measuring too early made the whole offer tiny and piled up at the top.
	var fit := func():
		if not is_instance_valid(ov):
			return
		var v2 := get_viewport_rect().size
		ov.size = v2
		dark.size = v2
		glow.position = Vector2(v2.x / 2, v2.y * 0.5) - glow.size / 2
		box.reset_size()
		var bs := box.size
		var sc := minf(1.0, (v2.y - 40) / maxf(bs.y, 1.0))
		box.scale = Vector2(sc, sc)
		box.position = Vector2((v2.x - bs.x * sc) / 2, maxf(20, (v2.y - bs.y * sc) / 2))
	var last := Vector2(-1, -1)
	var steady := 0
	for _f in 30:
		await get_tree().process_frame
		if not is_instance_valid(ov):
			return
		box.reset_size()
		if box.size.is_equal_approx(last):
			steady += 1
			if steady >= 2:
				break
		else:
			steady = 0
		last = box.size
	fit.call()
	var refit := func():
		if is_instance_valid(ov):
			box.queue_sort()
			fit.call()
	get_viewport().size_changed.connect(refit, CONNECT_DEFERRED)
	ov.tree_exiting.connect(func(): get_viewport().size_changed.disconnect(refit))
	for i in panels.size():
		var pn: Control = panels[i]
		pn.pivot_offset = pn.size / 2
		var y0 := pn.position.y
		pn.position.y = y0 + 60
		var tw := pn.create_tween()
		tw.tween_interval(0.25 + 0.14 * i)
		tw.tween_property(pn, "position:y", y0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		# once in place, let the column settle every box exactly where it belongs
		tw.tween_callback(func():
			if is_instance_valid(box):
				box.queue_sort())
		# the edges keep shining while the choice waits
		var sb2: StyleBoxFlat = pn.get_theme_stylebox("panel")
		var pul := pn.create_tween().set_loops()
		pul.tween_property(sb2, "shadow_size", 26, 0.9).set_trans(Tween.TRANS_SINE)
		pul.tween_property(sb2, "shadow_size", 12, 0.9).set_trans(Tween.TRANS_SINE)
	# measure and place the offer again once everything has slid in, in case the text settled late
	# (timers that live on the pop-up, so they go away with it)
	for t in [1.2, 2.5]:
		var tm := Timer.new()
		tm.one_shot = true
		tm.wait_time = t
		tm.autostart = true
		tm.timeout.connect(refit)
		ov.add_child(tm)
	A.play("kago")

# ---------------- chests ----------------
func buy(ci: int, n := 1) -> void:
	var S = G.S
	var p := G.cprice(ci) * n
	if S["gold"] < p or G.lockd(ci):
		return
	S["gold"] -= p
	var got := []
	for i in n:
		got.append_array(G.roll_chest(ci))
	# Fox Tithe: now and then the fox slips the gold for a chest back
	var back := 0
	if G.pk("tithe"):
		for i in n:
			if randf() < minf(0.5, 0.08 * G.pe("tithe")):
				back += G.cprice(ci)
	S["gold"] += back
	G.save()
	var tmsg := ("The fox slips back the gold for %s: %s gold returned." % ["a chest" if back == G.cprice(ci) else "some chests", G.fmt(back)]) if back > 0 else ""
	open_chest(ci, got, func(): ui(tmsg), n)

## Buttons to buy 1, 5, 10 or 25 of a chest. Several cost the same per chest as one.
func buy_row(parent: Control, ci: int, alt := false) -> void:
	var S = G.S
	var lk := G.lockd(ci)
	var fl := flow(parent)
	for n in [1, 5, 10, 25]:
		var cnt: int = n
		var p := G.cprice(ci) * cnt
		var t := ("%s gold" % G.fmt(p)) if cnt == 1 else ("×%d · %s" % [cnt, G.fmt(p)])
		var b := btn(fl, t, func(): buy(ci, cnt), "AltButton" if (alt or cnt > 1) else "", S["gold"] < p or lk, -1 if lk else p)
		if alt:
			b.add_theme_color_override("font_color", Color("#f3e6c8"))

var chest_tapped := false
var _qk := 1.0

func _sl(ms: float) -> void:
	var t := 0.0
	while _qk > 0 and t < ms * _qk:
		await get_tree().create_timer(0.04).timeout
		t += 40.0

## Sorts rolled items best first: rarity, then strength.
func _best_first(got: Array) -> Array:
	var o := got.duplicate()
	o.sort_custom(func(x, y):
		if x["r"] != y["r"]:
			return x["r"] > y["r"]
		return G.ipw(x["it"]) > G.ipw(y["it"]))
	return o

func open_chest(ci: int, got: Array, done: Callable, n := 1) -> void:
	var c: Dictionary = D.CH[ci]
	var best := 0
	for g in got:
		best = maxi(best, g["r"])
	var colr := hex(D.RC[best])
	var show: Array = got if n == 1 else _best_first(got).slice(0, 4)
	_qk = 1.0
	chest_tapped = false
	clear(true)
	lbl(app, c["n"] if n == 1 else "%d × %s" % [n, c["n"]], "H1")
	var box_style := UITheme.card_style(Color("#1d0b09"), UITheme.RIM)
	var v := card(null, box_style)
	# a square stage: the chest glows in the middle, and its four prizes wait in the four corners,
	# each in its own square
	var stg := Control.new()
	stg.custom_minimum_size = Vector2(0, 360)
	stg.name = "chest_stage"
	stg.clip_contents = true
	stg.mouse_filter = Control.MOUSE_FILTER_STOP
	stg.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	v.add_child(stg)
	var aura := TextureRect.new()
	aura.texture = FX.glow_texture(colr)
	aura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	aura.size = Vector2(320, 320)
	aura.modulate.a = 0.55
	aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stg.add_child(aura)
	var rays := TextureRect.new()
	rays.texture = load("res://art/rays.png")
	rays.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rays.size = Vector2(460, 460)
	rays.pivot_offset = Vector2(230, 230)
	rays.modulate = Color(colr, 0.0)
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stg.add_child(rays)
	var ch := FX.Chest.new()
	ch.a = hex(D.CC[ci])
	ch.d = hex(D.CD[ci])
	ch.size = Vector2(190, 158)
	ch.pivot_offset = Vector2(95, 120)
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stg.add_child(ch)
	var pool := []
	for x in D.POOL:
		pool.append([x["n"], hex(D.RC[x["r"]])])
	var rl := []
	for i in show.size():
		var s := StyleBoxFlat.new()
		s.bg_color = Color("#2b1712")
		s.border_color = Color("#c9a227")
		s.set_border_width_all(2)
		s.set_corner_radius_all(8)
		s.set_content_margin_all(4)
		s.shadow_color = Color(0, 0, 0, 0.5)
		s.shadow_size = 6
		var pnl := PanelContainer.new()
		pnl.add_theme_stylebox_override("panel", s)
		pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pnl.visible = false
		var rv := FX.Reel.new()
		rv.pool = pool
		rv.fsz = 13
		pnl.add_child(rv)
		stg.add_child(pnl)
		rl.append({"p": pnl, "rv": rv, "s": s, "out": false})
	var mid := [Vector2.ZERO]
	var place := func():
		var W := stg.size.x
		var H := minf(W, 520.0)
		stg.custom_minimum_size.y = H
		var cx := W / 2
		var cy := H / 2
		mid[0] = Vector2(cx, cy)
		ch.position = Vector2(cx - 95, cy - 88)
		aura.position = Vector2(cx - 160, cy - 160)
		rays.position = Vector2(cx - 230, cy - 230)
		var sq := floorf(minf(W, H) * 0.31)
		for i in rl.size():
			var pn: Control = rl[i]["p"]
			pn.size = Vector2(sq, sq)
			pn.pivot_offset = pn.size / 2
			var home := Vector2(6 if i % 2 == 0 else W - sq - 6, 6 if i < 2 else H - sq - 6)
			pn.set_meta("home", home)
			if rl[i]["out"]:
				pn.position = home
	stg.resized.connect(place)
	place.call()
	var stl := lbl(v, "Tap the chest to open it" if n == 1 else "Tap to open all %d chests" % n, "Mute", true)
	stl.add_theme_color_override("font_color", Color("#e8d6b0"))
	var res := HFlowContainer.new()
	res.alignment = FlowContainer.ALIGNMENT_CENTER
	res.add_theme_constant_override("h_separation", 8)
	res.add_theme_constant_override("v_separation", 8)
	v.add_child(res)
	var sk := btn(res, "Skip", func(): _qk = 0.0, "AltButton")
	sk.visible = false
	sk.add_theme_color_override("font_color", Color("#f3e6c8"))
	# waiting for the one tap
	var pulse := ch.create_tween().set_loops()
	pulse.tween_property(ch, "scale", Vector2(1.05, 1.05), 0.5).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(ch, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
	var breathe := aura.create_tween().set_loops()
	breathe.tween_property(aura, "modulate:a", 0.85, 0.9).set_trans(Tween.TRANS_SINE)
	breathe.tween_property(aura, "modulate:a", 0.5, 0.9).set_trans(Tween.TRANS_SINE)
	# a phone tap arrives twice (a touch and a copied mouse click), so a second tap only counts
	# as "stop the reels" once the first one is well past
	var tap_at := [0]
	stg.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			var now := Time.get_ticks_msec()
			if chest_tapped:
				if now - tap_at[0] > 700:
					_qk = 0.0
				return
			chest_tapped = true
			tap_at[0] = now)
	while not chest_tapped:
		await get_tree().process_frame
		if not is_instance_valid(ch):
			return
	pulse.kill()
	breathe.kill()
	sk.visible = true
	stl.text = "Tap again to spin them faster"
	# a quick rattle, then the lid flies open
	var sh := ch.create_tween()
	for i in 3:
		sh.tween_property(ch, "rotation", deg_to_rad(-4), 0.04)
		sh.tween_property(ch, "rotation", deg_to_rad(4), 0.04)
	sh.tween_property(ch, "rotation", 0.0, 0.03)
	await _sl(250)
	if not is_instance_valid(ch):
		return
	ch.rotation = 0
	ch.scale = Vector2.ONE
	var lt := ch.create_tween()
	lt.tween_method(ch.set_lid, 0.0, 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	lt.parallel().tween_method(ch.set_glow, 0.0, 1.0, 0.5)
	aura.create_tween().tween_property(aura, "modulate:a", 0.75, 0.5)
	rays.create_tween().tween_property(rays, "modulate:a", 0.8, 0.5)
	var spin := rays.create_tween().set_loops()
	spin.tween_property(rays, "rotation", TAU, 7.0).from(0.0)
	FX.flash(v.get_parent(), Color(1, 1, 1, 0.9), 0.45)
	FX.burst(stg, colr, 26)
	if best >= 4:
		FX.burst(stg, Color("#ffd166"), 24)
	A.play("open")
	for i in rl.size():
		var r: Dictionary = rl[i]
		var pn: Control = r["p"]
		var home: Vector2 = pn.get_meta("home")
		r["out"] = true
		pn.visible = true
		if _qk <= 0.0:
			pn.position = home
			continue
		pn.position = mid[0] - pn.size / 2
		pn.scale = Vector2(0.2, 0.2)
		var ot := pn.create_tween().set_parallel()
		ot.tween_property(pn, "position", home, 0.38).set_delay(0.07 * i).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		ot.tween_property(pn, "scale", Vector2.ONE, 0.38).set_delay(0.07 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# a moment with a question mark over each, then they spin
	await _sl(800)
	if not is_instance_valid(v):
		return
	for r in rl:
		r["p"].position = r["p"].get_meta("home")
		r["p"].scale = Vector2.ONE
	var left := [rl.size()]
	for i in rl.size():
		var g: Dictionary = show[i]
		var r: Dictionary = rl[i]
		var it: Dictionary = g["it"]
		var k := hex(D.RC[g["r"]])
		r["txt"] = ("%s\n%s\n%s" % [it["n"], D.RN[g["r"]], G.reel_txt(it)]) if n == 1 else ("%s\n%s" % [it["n"], D.RN[g["r"]]])
		r["k"] = k
		r["rv"].tick.connect(func(): A.play("tick", randf_range(0.94, 1.06), 0.0, 0.045))
		r["rv"].landed.connect(func():
			left[0] -= 1
			if not is_instance_valid(r["p"]):
				return
			r["s"].border_color = k
			r["s"].shadow_color = Color(k, 0.7)
			r["s"].shadow_size = 8
			var pn: Control = r["p"]
			pn.pivot_offset = pn.size / 2
			var pt := pn.create_tween()
			# the landed prize pops out (bigger than before, same timing), drawn over its neighbours
			pn.z_index = 1
			pt.tween_property(pn, "scale", Vector2(1.2, 1.2), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			pt.tween_property(pn, "scale", Vector2.ONE, 0.12)
			pt.tween_callback(func(): pn.z_index = 0)
			FX.burst(pn, k, 8 + g["r"] * 5)
			if _qk > 0.0:
				A.play("land%d" % g["r"])
				if g["r"] >= 4:
					FX.flash(v.get_parent(), Color(1, 1, 1, 0.85), 0.4))
		r["rv"].running = true
	# every name whirls past for a moment, then the reels slow one after another, left to right,
	# like a prize wheel clicking to a stop
	await _sl(900)
	for i in rl.size():
		if not is_instance_valid(v):
			return
		var r: Dictionary = rl[i]
		if _qk <= 0.0:
			break
		r["rv"].stop_on(r["txt"], r["k"], 2.2 if i == rl.size() - 1 else 1.7)
		await _sl(420)
	if not is_instance_valid(v):
		return
	if _qk <= 0.0:
		for r in rl:
			r["rv"].stop_on(r["txt"], r["k"])
			r["rv"].now()
		A.play("land%d" % best)
	while left[0] > 0 and _qk > 0.0:
		await get_tree().process_frame
		if not is_instance_valid(v):
			return
	for r in rl:
		r["rv"].now()
	stl.text = "Legendary pull!" if best >= 4 else ("Rare find!" if best >= 2 else "Chest opened.")
	if is_instance_valid(sk):
		sk.queue_free()
	if n > 1:
		var sc := card()
		lbl(sc, "Top %d of %d items" % [show.size(), got.size()], "H2")
		var cnt := [0, 0, 0, 0, 0, 0]
		for g in got:
			cnt[g["r"]] += 1
		var parts := []
		for r in range(5, -1, -1):
			if cnt[r]:
				parts.append(G.col("%d %s" % [cnt[r], D.RN[r]], D.RC[r]))
		rt(sc, "From %d chests: %s. Everything is in your Gear bag." % [n, ", ".join(parts)], 16)
		for g in show:
			item_box(sc, g["it"], true)
	var again := card()
	var cl := btn(again, "Collect", done)
	cl.name = "collect"
	cl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if not G.lockd(ci) and G.S["gold"] >= G.cprice(ci):
		lbl(again, "Open more %s" % c["n"], "Mute")
		buy_row(again, ci)

# ---------------- fights ----------------
class StageBox extends Control:
	var bg: TextureRect
	var fm: Control
	var ff: Control
	var figm: Control
	var figf: Control
	var vm: RealView
	var vf  # a RealView
	var base := {}
	var realm := 2
	var lift := 0.0          # the fighters stand a little higher on wet ground, to leave room for their reflections
	var rain: ColorRect
	var rain_tw: Tween
	var rain_mat: ShaderMaterial
	var rain_back: ColorRect
	var breath: StageFX.Breath
	func _init() -> void:
		clip_contents = true
		bg = TextureRect.new()
		bg.texture = load("res://art/battle.jpg")
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)
		fm = Control.new()
		ff = Control.new()
		figm = Control.new()
		figf = Control.new()
		fm.add_child(figm)
		ff.add_child(figf)
		add_child(fm)
		add_child(ff)
		for c in [fm, ff, figm, figf]:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(_lay)
	func setup(me_look, me_cls, foe_view: Control) -> void:
		vm = RealView.make(me_look, me_cls, 100, false, "", false, true)
		vm.glow = StageFX.kago_light()
		vf = foe_view
		figm.add_child(vm)
		figf.add_child(vf)
	## The hour and weather of a realm (StageFX.REALMS).
	func dress(r: int) -> void:
		realm = r
		bg.material = StageFX.sky_material(r)
		var R: Dictionary = StageFX.REALMS[r]
		if R.get("rain", false):
			lift = 0.11
			# the wet ground behind the fighters, then their reflections and the falling rain in front
			rain_back = ColorRect.new()
			rain_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rain_back.material = StageFX.rain_material(r, bg.texture)
			rain_back.material.set_shader_parameter("part", 1)
			add_child(rain_back)
			move_child(rain_back, bg.get_index() + 1)
			rain = ColorRect.new()
			rain.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rain_mat = StageFX.rain_material(r, bg.texture)
			rain_mat.set_shader_parameter("part", 2)
			rain.material = rain_mat
			add_child(rain)
			# the puddles fill as the duel goes on
			var mats: Array = [rain_mat, rain_back.material]
			for mm in mats:
				mm.set_shader_parameter("fill", 0.55)
			rain_tw = rain.create_tween()
			rain_tw.tween_method(func(v):
				for mm in mats:
					mm.set_shader_parameter("fill", v), 0.55, 1.0, 20.0)
		if R.get("night", false):
			breath = StageFX.Breath.new()
			breath.mouth = mouth
			add_child(breath)
		_lay()
	## Where a fighter's mouth is (0 you, 1 the rival), for their breath on cold nights.
	func mouth(i: int) -> Vector2:
		var v = vm if i == 0 else vf
		var fig: Control = figm if i == 0 else figf
		if v == null or not is_instance_valid(v) or fig.rotation != 0.0:
			return Vector2.INF
		var lp := Vector2.INF
		if v is RealView:
			lp = v.mouth_point()
		elif v is SamuraiView:
			var fr: Array = P.face.get(v.anim, [])
			var k := clampi(v.frame, 0, maxi(0, fr.size() - 1))
			if k < fr.size() and fr[k] is Dictionary:
				var F: Dictionary = fr[k]
				lp = v.frame_xform() * Vector2(float(F["c"][0]) + float(F["d"]), float(F["c"][1]) - 3.0)
			else:
				lp = Vector2(v.size.x * (0.6 if i == 0 else 0.4), v.size.y * 0.25)
		else:
			lp = Vector2(v.size.x * (0.6 if i == 0 else 0.4), v.size.y * 0.27)
		return (get_global_transform().affine_inverse() * v.get_global_transform()) * lp
	func _lay() -> void:
		custom_minimum_size.y = size.x * 11.0 / 16.0
		bg.size = size
		var ax := size.x * 0.03
		var aw := size.x * 0.94
		var ay := size.y * (0.08 - lift)
		var ah := size.y * 0.88
		var cw := aw / 2.0
		for i in 2:
			var f: Control = [fm, ff][i]
			var fig: Control = [figm, figf][i]
			var v: Control = [vm, vf][i]
			f.position = Vector2(ax + cw * i, ay)
			f.size = Vector2(cw, ah)
			base[f] = f.position
			var w := cw * 0.64
			var h := w * 1.57
			fig.size = Vector2(w, h)
			fig.position = Vector2((cw - w) / 2.0, ah - h)
			fig.pivot_offset = Vector2(w * 0.5, h * 0.95)
			base[fig] = fig.position
			if v:
				v.custom_minimum_size = Vector2(w, h)
				v.size = Vector2(w, h)
				v.position = Vector2.ZERO
		for o in [rain, rain_back, breath]:
			if o:
				o.position = Vector2.ZERO
				o.size = size
		if rain_mat and size.y > 0:
			var a := size.x / size.y
			var fx := minf(1.0, a / (1280.0 / 720.0))
			for mm in [rain_mat, rain_back.material]:
				mm.set_shader_parameter("aspect", a)
				mm.set_shader_parameter("sky_map", Vector2((1.0 - fx) / 2.0, fx))
				mm.set_shader_parameter("feet", (ay + ah) / size.y)

func nap(ms: float) -> void:
	await get_tree().create_timer(ms / 1000.0 / spd).timeout

var fight_log: Label
var fight_stage: StageBox

func fight(i: int) -> void:
	if busy:
		return
	var S = G.S
	var f: Dictionary = S["riv"][i].duplicate(true)
	f["used"] = 0
	S["inf"] = f["n"]
	G.guide_seen("pick")
	# a new realm: the page you are on peels away to show it
	var rl := StageFX.realm_of(int(S["st"]))
	var page: Texture2D = null
	if int(S.get("rl", -1)) >= 0 and int(S.get("rl", -1)) != rl:
		page = StageFX.grab(self)
	S["rl"] = rl
	G.save()
	busy = true
	A.music("battle")
	if f["b"]:
		A.play("gong")
	spd = int(G.M.get("spd", 1))
	var st := G.stats()
	var me := G.duel_me(st)
	var fo := {"hp": f["hp"], "max": f["hp"]}
	var opening: Array = G.duel_open(f, me, fo, st)
	var tm: float = 0.88 if G.pk("orochi") else 1.0
	var turn := [0]
	clear(true)
	var top := hrow(card())
	lbl(top, "Stage %d · %s%s" % [S["st"], StageFX.realm_name(rl), " · Boss" if f["b"] else (" · Ambush" if f.get("amb", 0) else "")], "H2")
	var sp := btn(top, "Speed ×%d" % spd, func(): pass, "AltButton")
	sp.pressed.connect(func():
		spd = 1 if spd >= 3 else spd + 1
		G.M["spd"] = spd
		G.save()
		sp.text = "Speed ×%d" % spd)
	if auto_tag != "":
		var ab := btn(top, "Stop auto", func(): pass, "AltButton")
		ab.pressed.connect(func():
			auto_tag = ""
			_auto_gen += 1
			ab.text = "Auto off"
			ab.disabled = true)
	var sframe := PanelContainer.new()
	var sfs := StyleBoxFlat.new()
	sfs.bg_color = Color("#3a0d0a")
	sfs.border_color = UITheme.RIM
	sfs.set_border_width_all(3)
	sfs.set_corner_radius_all(8)
	sfs.shadow_color = Color(0, 0, 0, 0.35)
	sfs.shadow_size = 6
	sframe.add_theme_stylebox_override("panel", sfs)
	app.add_child(sframe)
	var stage := StageBox.new()
	stage.setup(S["lk"], S["cls"], foe_fig(f, 100, false, true, true))
	sframe.add_child(stage)
	stage.dress(rl)
	fight_stage = stage
	var ic := card()
	var ar := hrow(ic, 12)
	var cm := VBoxContainer.new()
	var cf := VBoxContainer.new()
	for x in [cm, cf]:
		x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ar.add_child(x)
	rt(cm, "[b]%s[/b]" % G.esc(S["name"]))
	var hm := lbl(cm, "%d / %d" % [me["hp"], me["max"]], "Mute")
	var bm := FX.Bar.new(float(me["hp"]) / me["max"], UITheme.HP)
	cm.add_child(bm)

	var sm := rt(cm, "", 15)
	rt(cf, "[b]%s[/b]" % f["n"])
	var hf := lbl(cf, "%d / %d" % [fo["hp"], fo["max"]], "Mute")
	var bf := FX.Bar.new(1.0, UITheme.FOE)
	cf.add_child(bf)
	var sf := rt(cf, "", 15)
	if f.get("amb", 0):
		sfs.border_color = Color("#c0241b")
	var lg := lbl(ic, (("Ambush! Your shinobi saw it coming." if G.rt_l("shi") > 0 else "Ambush! %s strikes first." % f["n"])) if f.get("amb", 0) else ("Steel is drawn. " + " ".join(opening) if opening.size() else "Steel is drawn."), "Mute")
	lg.custom_minimum_size.y = 48
	fight_log = lg
	await get_tree().process_frame
	await get_tree().process_frame
	if page:
		StageFX.peel(self, page, rl, stage)
		await nap(900)
	var note := func(t: String): lg.text = t
	if f.get("amb", 0):
		# the ambushers burst out: a red flash over the stage and a jolt
		A.play("ambush")
		FX.flash(stage, Color(0.85, 0.05, 0.03, 0.6), 0.7)
		FX.quake(sframe)
	var bars := func():
		bm.set_value(float(me["hp"]) / me["max"])
		bf.set_value(float(fo["hp"]) / fo["max"])
		hm.text = "%d / %d" % [me["hp"], me["max"]]
		hf.text = "%d / %d" % [fo["hp"], fo["max"]]
		# the elements at work: shields and stone on you, poison and fire on the foe
		var a := []
		if me["sh"] > 0:
			a.append(G.col("Water shield %d" % me["sh"], D.GOD["sui"]["c"]))
		if me["stone"] > 0:
			a.append(G.col("Stone ×%d" % me["stone"], D.GOD["oya"]["c"]))
		if me["gust"] > 0:
			a.append(G.col("Gust", D.GOD["fuj"]["c"]))
		if me["stag"] > 0:
			a.append(G.col("Iron Body holds %d" % me["stag"], D.GOD["sus"]["c"]))
		if me["shd"] > 0:
			a.append(G.col("In shadow", D.GOD["tsu"]["c"]))
		sm.text = " · ".join(a)
		var b := []
		if int(f.get("pz", 0)) > 0:
			b.append(G.col("Poison ×%d" % f["pz"], D.GOD["mag"]["c"]))
		if int(f.get("bn", 0)) > 0:
			b.append(G.col("Burning", D.GOD["kag"]["c"]))
		if int(f.get("stun", 0)) > 0:
			b.append(G.col("Off balance", D.GOD["sui"]["c"]))
		if f.get("blind", 0):
			b.append(G.col("Blinded", D.GOD["kag"]["c"]))
		if float(f.get("crk", 0.0)) > 0:
			b.append(G.col("Armour −%d%%" % roundi(100 * float(f["crk"])), D.GOD["hach"]["c"]))
		sf.text = " · ".join(b)
	bars.call()
	var bd = boss_d(f)
	if bd:
		note.call("%s, %s." % [f["n"], f["ti"]])
		await talk(stage, f, bd["intro"])
		note.call("Steel is drawn.")
	if G.rt_l("yar") > 0:
		await nap(350)
		var j := maxi(1, roundi(st["atk"] * G.rt_v("yar") * (2 if f["b"] else 1)))
		if f["b"]:
			j = mini(j, ceili(fo["max"] * 0.3))
		fo["hp"] = maxi(0, fo["hp"] - j)
		FX.num(stage.ff, "−" + str(j), Color.WHITE)
		_shake_fighter(stage.ff)
		stage.vf.play("hurt")
		bars.call()
		note.call("Your spearman opens with a thrust for %d." % j)
		await nap(450)
	var guard := 0
	while me["hp"] > 0 and fo["hp"] > 0 and guard < 300:
		guard += 1
		await _hit((turn[0] + (1 if (f.get("amb", 0) and G.rt_l("shi") == 0) or G.cu("first") else 0)) % 2 == 0, f, st, me, fo, tm, turn, note, bars)
		turn[0] += 1
	# bank the result the moment the duel is decided, so a page that reloads or crashes
	# during the closing animation keeps the win
	var won_msg := ""
	if me["hp"] > 0:
		f["_low"] = me["low"] or me["hp"] < me["max"] * 0.5
		won_msg = G.win_fight(me["hp"], f, st)
	if bd:
		await talk(stage, f, [bd["lose"] if me["hp"] > 0 else bd["win"]])
	await nap(300)
	A.play("win" if me["hp"] > 0 else "lose")
	if me["hp"] > 0:
		# a pixel rival plays its own death; a painted one topples over
		if stage.vf is SpriteView or stage.vf is RealView:
			stage.vf.play("dead")
		else:
			_down(stage.ff, stage.figf, 1)
		StageFX.ink(stage.ff, Color.WHITE, false, true, true, StageFX.forge_level())
		_hop(stage.figm)
		FX.burst(stage.fm, Color("#ffd166"), 20)
	else:
		if stage.vm is RealView:
			stage.vm.play("dead")
		else:
			_down(stage.fm, stage.figm, -1)
		FX.flash(stage, Color(0.47, 0, 0, 0.5))
	await get_tree().create_timer(1.2).timeout
	busy = false
	end_fight(me["hp"] > 0, me, f, st, won_msg)

func _hit(is_me: bool, f: Dictionary, st: Dictionary, me: Dictionary, fo: Dictionary, tm: float, turn: Array, note: Callable, bars: Callable) -> void:
	var stage := fight_stage
	var att: Control = stage.fm if is_me else stage.ff
	var el: Control = stage.ff if is_me else stage.fm
	var tgt: Dictionary = fo if is_me else me
	var d := 0
	var crit := false
	var tag := ""
	var pk := func(k): return G.pk(k)
	var pe := func(k): return G.pe(k)
	if is_me:
		var sg := G.my_turn_start(me)
		if sg > 0:
			FX.num(stage.fm, "−" + str(sg), Color("#c9a27a"))
			bars.call()
	if is_me and pk.call("tide") and me["hp"] < me["max"]:
		var hl := G.heal(me, fo, f, ceili(me["max"] * (0.02 * pe.call("tide") * (2 if pk.call("moontide") else 1) + (0.01 * int(f.get("pz", 0)) if pk.call("miresong") else 0.0))))
		FX.num(stage.fm, "+" + str(hl), Color("#8fd3ff"))
		bars.call()
	if is_me:
		var ms: Array = G.my_strike(f, me, st, fo, turn[0] == 0)
		d = ms[0]
		crit = ms[1]
		tag += ms[2]
	else:
		# poison and fire eat at the foe before it moves
		var dt: Array = G.dot_tick(f, me, st, fo)
		var dn := ""
		if dt[0] > 0:
			FX.num(stage.ff, "−" + str(dt[0]), Color("#c6e05a"))
			dn = "poison"
		if dt[1] > 0:
			FX.burst(stage.ff, Color("#ff7a2a"), 10)
			FX.num(stage.ff, "−" + str(dt[1]), Color("#ffb070"))
			dn = "flames" if dn == "" else "poison and flames"
		if dt[2] > 0:
			FX.burst(stage.ff, Color("#ffb070"), 16)
			FX.num(stage.ff, "−" + str(dt[2]), Color("#ffd166"))
			note.call("The fire dies and its embers burst for %d." % dt[2])
			dn = "embers" if dn == "" else dn + " and embers"
		if dt[0] + dt[1] + dt[2] > 0:
			bars.call()
			if fo["hp"] <= 0:
				note.call("%s falls to the %s." % [f["n"], dn])
				await nap(450)
				return
			await nap(220)
		if int(f.get("stun", 0)) > 0:
			f["stun"] = 0
			_anim_fig(stage.figf, "stum")
			note.call("%s %s." % [f["n"], f.get("stx", "is pulled off balance by the undertow and loses the attack")])
			f.erase("stx")
			bars.call()
			await nap(600)
			return
		if f.get("ps", 0) and fo["hp"] > 0:
			var p := maxi(1, ceili(fo["max"] * 0.03))
			fo["hp"] = maxi(0, fo["hp"] - p)
			FX.num(stage.ff, "−" + str(p), Color("#9af0b4"))
			bars.call()
			if fo["hp"] <= 0:
				note.call(f["n"] + " falls to the poison.")
				await nap(450)
				return
		if f["b"] and not f.get("en", 0) and fo["hp"] < fo["max"] * 0.5:
			f["en"] = 1
			f["atk"] = roundi(f["atk"] * 1.25)
			note.call(f["n"] + " enrages!")
			FX.flash(stage, Color(1, 0.16, 0.08, 0.35))
			FX.burst(stage.ff, Color("#ff5a3a"), 18)
			await nap(600)
			if boss_d(f):
				await talk(stage, f, [boss_d(f)["rage"]])
		if f["tr"].has("clumsy") and randf() < 0.2:
			_anim_fig(stage.figf, "stum")
			FX.num(stage.ff, "Miss", Color.WHITE)
			note.call(f["n"] + " stumbles and misses!")
			await nap(500)
			return
		if pk.call("blackwind") and int(f.get("pz", 0)) > 0 and randf() < 0.08:
			_anim_fig(stage.figf, "stum")
			FX.num(stage.ff, "Miss", Color.WHITE)
			note.call("%s chokes on the black wind and misses." % f["n"])
			await nap(500)
			return
		if f.get("blind", 0):
			f["blind"] = 0
			_anim_fig(stage.figf, "stum")
			FX.num(stage.ff, "Miss", Color.WHITE)
			note.call("%s swings blind through the smoke and misses." % f["n"])
			await nap(500)
			return
		if G.rt_l("soh") > 0 and randf() < G.rt_v("soh"):
			stage.vm.play("block")
			FX.num(stage.fm, "Blocked", Color("#bfefff"))
			note.call("Your warrior monk turns aside %s’s strike!" % f["n"])
			await nap(600)
			return
		var fr: Array = G.foe_raw(f, me, st, tm)
		d = fr[0]
		crit = fr[1]
		var dg := G.foe_dodge(me, st, d)
		if dg != "":
			var t: String = {"shade": "You melt into the moon’s shadow and %s’s strike finds nothing!", "wind": "The wind carries you clear of %s’s strike!"}.get(dg, "You dodge %s’s strike!") % f["n"]
			t += G.on_dodge(f, me, st, fo)
			_anim_fig(stage.figm, "dodge")
			stage.vm.play("block")
			FX.num(stage.fm, "Dodged", Color("#bfefff"))
			A.play("swish", randf_range(0.9, 1.1))
			if pk.call("tempest") or pk.call("swallow"):
				FX.slash(stage.ff, Color("#fff27a") if pk.call("tempest") else Color("#9ff5e4"), 90, true)
			if pk.call("tempest"):
				FX.flash(stage, Color(1, 0.98, 0.67, 0.6))
			bars.call()
			note.call(t)
			await nap(700)
			return
		var gd: Array = G.foe_guard(f, me, st, fo, d)
		d = gd[0]
		tag += gd[1]
	# the strike
	var bx: Vector2 = stage.base.get(att, att.position)
	var lw := att.size.x * 0.32 * (1 if is_me else -1)
	var lu := att.create_tween()
	lu.tween_property(att, "position:x", bx.x + lw, 0.16).set_ease(Tween.EASE_OUT)
	(stage.vm if is_me else stage.vf).play("attack%d" % G.rnd(1, 3))
	await nap(180)
	var back := att.create_tween()
	back.tween_property(att, "position:x", bx.x, 0.16)
	tgt["hp"] = maxi(0, tgt["hp"] - d)
	if is_me and tgt["hp"] <= 0 and f["tr"].has("standfast") and not f["used"]:
		f["used"] = 1
		tgt["hp"] = 1
	if not is_me and tgt["hp"] <= 0 and pk.call("second") and not me["used"]:
		me["used"] = 1
		tgt["hp"] = ceili(me["max"] * 0.4) if pk.call("moonveil") else 1
		tag += " Undying Spirit!"
		if pk.call("bloodmoon"):
			me["bm"] = 1
			tag += " The blood moon rises!"
	if not is_me and tgt["hp"] <= 0 and G.rt_l("kag") > 0 and not int(G.S.get("kgu", 0)):
		G.S["kgu"] = 1
		tgt["hp"] = ceili(me["max"] * G.rt_v("kag"))
		tag += " Your kagemusha takes the blow!"
	if not is_me:
		me["rage"] = 1
	if not is_me and f["tr"].has("regen"):
		fo["hp"] = mini(fo["max"], fo["hp"] + ceili(fo["max"] * 0.03))
	if is_me and fo["hp"] > 0 and f["tr"].has("counter") and randf() < 0.25:
		me["hp"] = maxi(0, me["hp"] - maxi(1, roundi(f["atk"] / 2.0)))
		if me["hp"] > 0 and me["hp"] < me["max"] * 0.5:
			me["low"] = 1
	if not is_me and me["hp"] > 0 and pk.call("kaeshi") and randf() < 0.2 * pe.call("kaeshi") + (0.2 if pk.call("orochi") else 0.0):
		fo["hp"] = maxi(0, fo["hp"] - maxi(1, roundi(st["atk"] / 2.0)))
	if is_me:
		tag += G.after_me(f, me, st, fo, d, crit)
	if not is_me and pk.call("molt") and not me["molt"] and me["hp"] > 0 and me["hp"] < me["max"] * 0.3:
		me["molt"] = 1
		me["hp"] = mini(me["max"], me["hp"] + ceili(me["max"] * 0.15 * pe.call("molt")))
		tag += " You shed your skin and heal!"
	if is_me and fo["hp"] > 0 and G.rt_l("wak") > 0:
		var w := maxi(1, roundi(st["atk"] * G.rt_v("wak") * (1 + minf(0.1, 0.005 * G.S["wins"]))))
		fo["hp"] = maxi(0, fo["hp"] - w)
		tag += " Your squire adds %d." % w
	if is_me and fo["hp"] > 0 and G.rt_l("shi") > 0 and not f.get("ps", 0) and randf() < G.rt_v("shiP"):
		f["ps"] = 1
		tag += " Poisoned!"
	# the elements: Magatsuhi's poison, Kagutsuchi's fire, Suijin's undertow, Fujin's gale
	if is_me and fo["hp"] > 0:
		if pk.call("plague") or (pk.call("venom") and randf() < 0.15 * pe.call("venom")):
			var cap := G.pz_cap()
			if int(f.get("pz", 0)) < cap:
				f["pz"] = int(f.get("pz", 0)) + 1
				tag += " Poison ×%d!" % f["pz"]
				FX.burst(el, Color("#b6d23a"), 8)
		if (pk.call("ember") and randf() < 0.15 * pe.call("ember")) or (crit and pk.call("pyre")):
			if G.ignite(f, me, 3):
				tag += " Ablaze!"
				if f.get("blind", 0):
					tag += " Smoke fills the air."
		if pk.call("under") and not int(f.get("stun", 0)) and randf() < (0.15 * pe.call("under") + (0.02 * me["stone"] if pk.call("riverstone") else 0.0)) * (2 if pk.call("seaserpent") else 1):
			f["stun"] = 1
			f.erase("stx")
			tag += " Undertow!"
			if pk.call("current"):
				var cw := maxi(1, roundi(st["atk"] * 0.3 * pe.call("current")))
				fo["hp"] = maxi(0, fo["hp"] - cw)
				tag += " The current strikes for %d." % cw
		if pk.call("gale") and randf() < 0.15 * pe.call("gale") * (2 if pk.call("cyclone") else 1):
			var gl := maxi(1, roundi(d * 0.5))
			if f["b"]:
				gl = mini(gl, ceili(fo["max"] * 0.15))
			fo["hp"] = maxi(0, fo["hp"] - gl)
			tag += " Gale Blade for %d!" % gl
	if not is_me and d > 0 and me["hp"] > 0 and pk.call("mountain") and fo["hp"] > 0:
		var rf := maxi(1, roundi(d * 0.2))
		fo["hp"] = maxi(0, fo["hp"] - rf)
		tag += " The mountain sends back %d." % rf
	if not is_me and pk.call("moontide") and not me["moon"] and me["hp"] > 0 and me["hp"] < me["max"] * 0.3:
		me["moon"] = 1
		me["sh"] += ceili(me["max"] * 0.25)
		tag += " The moon tide rises!"
	if not is_me:
		tag += G.after_foe(f, me, st, fo)
	A.play("crit" if crit else ("hit" if is_me else "hurt"), randf_range(0.93, 1.07))
	var hv: Control = stage.vf if is_me else stage.vm
	hv.modulate = Color(1.5, 0.55, 0.45)
	if hv.has_method("play"):
		hv.play("hurt")
	var sc: Color = (hex(["#cfd8e3", "#8fd3ff", "#9af0b4", "#ffd166"][G.wr_of()]) if is_me else Color("#ff5a4a"))
	StageFX.ink(el, sc, not is_me, crit, is_me, StageFX.forge_level())
	if crit:
		StageFX.seal(stage, el)
	FX.burst(el, Color("#ffd166") if crit else (Color.WHITE if is_me else Color("#ff8a7a")), 16 if crit else 8)
	FX.num(el, ("CRIT −" if crit else "−") + str(d) if d > 0 else "Held", Color("#ffd166") if crit else Color.WHITE, crit)
	if tag.contains("Ablaze"):
		FX.burst(el, Color("#ff7a2a"), 14)
	if tag.contains("Undertow") or tag.contains("moon tide"):
		FX.flash(stage, Color(0.45, 0.75, 1.0, 0.35))
	if tag.contains("Gale"):
		FX.slash(el, Color("#9ff5e4"), 152 if is_me else 28)
	_shake_fighter(el)
	if crit:
		FX.quake(stage.get_parent())
	if tag.contains("Lightning"):
		FX.flash(stage, Color(1, 0.98, 0.67, 0.6))
	bars.call()
	note.call("%s strikes for %d%s%s" % [G.S["name"] if is_me else f["n"], d, " — a critical hit!" if crit else ".", tag])
	await nap(450)
	if is_instance_valid(hv):
		hv.modulate = Color.WHITE

func _shake_fighter(el: Control) -> void:
	var fig: Control = el.get_child(0)
	var b: Vector2 = fight_stage.base.get(fig, fig.position)
	var tw := fig.create_tween()
	tw.tween_property(fig, "position:x", b.x - 6, 0.075)
	tw.tween_property(fig, "position:x", b.x + 6, 0.15)
	tw.tween_property(fig, "position:x", b.x, 0.075)

func _anim_fig(fig: Control, kind: String) -> void:
	var b: Vector2 = fight_stage.base.get(fig, fig.position)
	var tw := fig.create_tween()
	if kind == "dodge":
		tw.tween_property(fig, "position", b + Vector2(-0.22 * fig.size.x, -0.06 * fig.size.y), 0.21)
		tw.tween_property(fig, "position", b, 0.21)
	else:
		tw.tween_property(fig, "position:x", b.x - 0.12 * fig.size.x, 0.21)
		tw.parallel().tween_property(fig, "rotation", deg_to_rad(14), 0.21)
		tw.tween_property(fig, "position:x", b.x, 0.21)
		tw.parallel().tween_property(fig, "rotation", 0.0, 0.21)

func _down(_f: Control, fig: Control, dir: int) -> void:
	var b: Vector2 = fight_stage.base.get(fig, fig.position)
	var tw := fig.create_tween()
	tw.tween_property(fig, "position:x", b.x + dir * 0.04 * fig.size.x, 0.16)
	tw.tween_property(fig, "position", b + Vector2(dir * 0.18 * fig.size.x, 0.04 * fig.size.y), 0.94).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(fig, "rotation", deg_to_rad(82 * dir), 0.94).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(fig, "scale", Vector2(0.85, 0.85), 0.94)
	tw.parallel().tween_property(fig, "modulate", Color(0.5, 0.5, 0.5), 0.94)

func _hop(fig: Control) -> void:
	var b: Vector2 = fight_stage.base.get(fig, fig.position)
	var tw := fig.create_tween()
	tw.tween_property(fig, "position:y", b.y - 0.08 * fig.size.y, 0.27)
	tw.tween_property(fig, "position:y", b.y, 0.28)

func end_fight(won: bool, me: Dictionary, f: Dictionary, st: Dictionary, msg := "") -> void:
	var S = G.S
	S["rest"] = 1
	S["inf"] = ""
	if not won:
		S["losses"] += 1
		end_run(false, "", f)
		return
	if msg == "":
		msg = G.win_fight(me["hp"], f, st)
	var fin := func():
		if G.S["st"] > D.NS and not G.S.get("clear", 0):
			shogun_choice(msg)
		else:
			ui(msg)
			to_top()
	if f["b"]:
		msg += "\nThe warlord’s treasure is yours."
		var t := mini(4, int(f["s"] / D.BE))
		var got := G.roll_chest(t)
		G.save()
		open_chest(t, got, fin)
	else:
		fin.call()

## After the last warlord falls: take the victory now, or keep climbing past the map.
## The victory counts either way; the endless climb only adds Honour and a record.
func shogun_choice(msg: String) -> void:
	A.music("calm")
	clear(true)
	hero_title(app, "将軍", "You are Shogun")
	var c := card()
	rt(c, msg)
	rt(c, "The seat is yours. Above the clouds the road goes on, and the warlords you cut down rise again, stronger each time.\n\nKeep climbing for more Honour and an endless record, or take your victory now. The victory counts either way.")
	if int(G.M["deep"]):
		lbl(c, "Your endless record: stage %d" % G.M["deep"], "Mute")
	big_go(app, ["天道", "Keep climbing"], "The endless climb · stage %d and beyond" % G.S["st"], func():
		G.S["clear"] = 1
		G.save()
		ui("You climb on, past the edge of the map.")
		to_top(), "endless")
	var tb := btn(app, "Take the victory", func(): end_run(true, msg), "AltButton")
	tb.name = "victory"
	tb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

# ---------------- end of a run ----------------
func end_run(v: bool, msg: String, foe = null) -> void:
	auto_tag = ""
	_auto_gen += 1
	var r := G.end_run(v)
	if not G.daily_pending().is_empty():
		_daily_post(func(_ok): pass)
	A.music("calm")
	clear(true)
	if v or foe == null:
		hero_title(app, "将軍" if v else "敗", "You are Shogun" if v else "Your run has ended")
		var c := card()
		if msg != "":
			rt(c, msg)
		lbl(c, "Reached stage %d · %d wins · %d defeats · %s gold won in duels" % [r["st"], r["wins"], r["losses"], G.fmt(r["gd"])], "Mute")
		rt(c, "[b]+%d Honour[/b] %s" % [r["h"], mute("(total %d)" % G.M["honor"])])
		if r["ex"] != "":
			rt(c, r["ex"])
		if int(r.get("heat", 0)):
			lbl(c, "Heat %d: +%d%% Honour from curses" % [r["heat"], r["heat"] * 10], "Mute")
		if int(r.get("ring", -1)) >= 0:
			ring_card(int(r["ring"]), true)
		if v:
			big_go(app, ["再戦", "Climb the mountain again"], "Begin a new run · harder ascensions wait in the Hall", create_screen, "again")
		else:
			big_go(app, ["七転八起", "Fall seven times, rise eight"], "Begin a new run", create_screen, "again")
		hall_link(app)
		credits(app)
		return
	var fled: bool = foe.get("fled", false)
	# the fallen samurai
	var box := Control.new()
	box.custom_minimum_size = Vector2(300, 250)
	box.clip_contents = true
	centered(app, box)
	var fig := RealView.make(r["lk"], r["cls"], 150, false)
	box.add_child(fig)
	fig.position = Vector2(45, 250 - 150 * 1.57)
	fig.pivot_offset = Vector2(75, 150 * 1.57)
	fig.custom_minimum_size.x = 440
	fig.size = fig.custom_minimum_size
	fig.position.x = -210
	var tw := fig.create_tween()
	tw.tween_interval(0.3)
	tw.tween_property(fig, "modulate", Color(1.8, 1.8, 1.8), 0.15)
	tw.tween_callback(fig.play.bind("dead"))
	tw.tween_property(fig, "modulate", Color(0.8, 0.8, 0.8), 0.5)
	tw.tween_property(fig, "modulate", Color(0.5, 0.5, 0.5, 0.9), 1.2)
	var sl := FX.Slash.new()
	sl.c = Color.WHITE
	sl.big = true
	sl.size = Vector2(240, 250)
	sl.position = Vector2(0, -15)
	sl.pivot_offset = Vector2(0, 100)
	sl.rotation = deg_to_rad(-28)
	box.add_child(sl)
	var stw := sl.create_tween()
	stw.tween_interval(0.26)
	stw.tween_method(sl._set_p, 0.0, 1.0, 0.18)
	stw.tween_interval(0.55)
	stw.tween_method(sl._set_a, 1.0, 0.0, 1.2)
	var txt := VBoxContainer.new()
	txt.add_theme_constant_override("separation", 8)
	txt.modulate.a = 0.0
	app.add_child(txt)
	lbl(txt, "敗", "Kanji", true)
	lbl(txt, "%s has fallen" % r["name"], "H1", true)
	lbl(txt, "You fled the duel. A samurai does not run." if fled else "Slain by a better shogun.", "", true)
	lbl(txt, ("%s stood unbroken." % foe["n"]) if fled else ("%s cut you down." % foe["n"]), "Mute", true)
	if not fled and boss_d(foe):
		rt(txt, "[i][color=#8b2a24]“%s”[/color][/i]" % boss_d(foe)["win"], 0, true)
	var lg := lbl(txt, "Try again to become a legend.", "H2", true)
	lg.add_theme_color_override("font_color", Color("#8b2a24"))
	rt(txt, "[i]%s[/i]" % mute(D.SAYINGS.pick_random()), 0, true)
	var c2 := card(txt)
	rt(c2, mute("%d wins · reached stage %d · [b]+%d Honour[/b] (total %d)" % [r["wins"], r["st"], r["h"], G.M["honor"]]), 0, true)
	if r["ex"] != "":
		rt(c2, r["ex"], 0, true)
	guide("fall", "誉", "Every climb ends in a fall at first, and that is the way. The [b]Honour[/b] you earned stays. Spend it in the [b]Hall of Legacy[/b] on lasting upgrades, and each new climb starts stronger.", txt)
	big_go(txt, ["七転八起", "Fall seven times, rise eight"], "Rise again · begin a new run", create_screen, "again")
	hall_link(txt)
	credits(txt)
	var ttw := txt.create_tween()
	ttw.tween_interval(1.8)
	ttw.tween_property(txt, "modulate:a", 1.0, 1.0)

# ---------------- big start button, credits, boss dialogue ----------------
const GO_SHADER := """
shader_type canvas_item;
uniform vec2 sz = vec2(354.0, 124.0);
uniform float r = 13.0;
void fragment() {
	vec2 p = UV * sz;
	vec2 q = abs(p - sz * 0.5) - (sz * 0.5 - vec2(r));
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
	float a = clamp(0.5 - d, 0.0, 1.0);
	float t = length((UV - vec2(0.5, 0.0)) / vec2(1.2, 1.4));
	vec3 c1 = vec3(0.878, 0.267, 0.227);
	vec3 c2 = vec3(0.639, 0.149, 0.165);
	vec3 c3 = vec3(0.369, 0.059, 0.071);
	vec3 col = t < 0.48 ? mix(c1, c2, t / 0.48) : mix(c2, c3, clamp((t - 0.48) / 0.52, 0.0, 1.0));
	float ph = mod(TIME, 2.8) / 2.8;
	float x = UV.x + (0.5 - UV.y) * 0.36 * sz.y / sz.x;
	float band = max(0.0, 1.0 - abs(x - (-0.4 + ph * 1.8)) / 0.2);
	col = mix(col, vec3(1.0), 0.45 * band);
	COLOR = vec4(col, a);
}
"""
var _go_shader: Shader

## The big start button: a kanji, a call to battle and a small line under it. It glows, shines
## and has cherry petals drifting past, so starting another run is hard to resist.
func big_go(parent: Control, q: Array, sub: String, cb: Callable, nm := "go") -> Button:
	var wrap := Control.new()
	wrap.custom_minimum_size = Vector2(0, 164)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(wrap)
	var petals := []
	for i in 7:
		var pt := Panel.new()
		var ps := StyleBoxFlat.new()
		ps.bg_color = Color("#f6b6c8")
		ps.corner_radius_top_left = 5
		ps.corner_radius_bottom_right = 5
		pt.add_theme_stylebox_override("panel", ps)
		pt.size = Vector2(10, 7)
		pt.pivot_offset = Vector2(5, 3.5)
		pt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pt.modulate.a = 0.0
		wrap.add_child(pt)
		petals.append(pt)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(cc)
	var b := Button.new()
	b.name = nm
	b.tooltip_text = q[1]
	b.custom_minimum_size = Vector2(384, 136)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#a3262a")
	sb.border_color = Color("#e9c46a")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.shadow_color = Color(0.64, 0.15, 0.16, 0.5)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 6)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# every big start button opens with the call to the mountain
	b.pressed.connect(func(): A.play("start"); cb.call())
	cc.add_child(b)
	var face := ColorRect.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.offset_left = 3
	face.offset_top = 3
	face.offset_right = -3
	face.offset_bottom = -3
	if _go_shader == null:
		_go_shader = Shader.new()
		_go_shader.code = GO_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _go_shader
	face.material = mat
	face.resized.connect(func(): mat.set_shader_parameter("sz", face.size))
	b.add_child(face)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	for part in [[q[0], 44, Color("#ffd166")], [q[1], 23, Color("#fff7e6")], [sub.to_upper(), 12, Color(1, 0.97, 0.9, 0.85)]]:
		var l := Label.new()
		l.text = part[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_OFF if part[1] > 12 else TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", part[1])
		l.add_theme_color_override("font_color", part[2])
		if part[1] > 12:
			l.add_theme_font_override("font", UITheme.title)
		v.add_child(l)
	# the glow pulses and the button breathes
	b.resized.connect(func(): b.pivot_offset = b.size / 2.0)
	var tw := b.create_tween().set_loops()
	tw.tween_property(sb, "shadow_size", 22, 0.9).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(b, "scale", Vector2(1.025, 1.025), 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(sb, "shadow_size", 8, 0.9).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(b, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE)
	# cherry petals
	var xs := [0.08, 0.22, 0.38, 0.55, 0.70, 0.84, 0.94]
	var delays := [0.0, 1.6, 3.1, 0.8, 2.4, 4.0, 1.2]
	for i in 7:
		var pt: Panel = petals[i]
		var pw := pt.create_tween().set_loops()
		pw.tween_interval(delays[i])
		pw.tween_callback(func():
			pt.position = Vector2(wrap.size.x * xs[i], -6)
			pt.rotation = 0.0)
		pw.tween_property(pt, "modulate:a", 0.9, 0.5)
		pw.parallel().tween_property(pt, "position", Vector2(-30, 136), 5.0).as_relative()
		pw.parallel().tween_property(pt, "rotation", deg_to_rad(260), 5.0)
		pw.parallel().tween_property(pt, "modulate:a", 0.0, 1.5).set_delay(3.5)
	return b

## Credits for the art, with links (shown when a run is won or lost).
## One of the five elements: its seal, its name and the monk's lesson. The fifth is the ending.
func ring_card(i: int, fresh: bool, parent: Control = null) -> void:
	var gd: Dictionary = D.GODAI[i]
	var c := card(parent)
	var kj := lbl(c, gd["kj"], "Kanji", true)
	kj.add_theme_font_size_override("font_size", 64)
	kj.add_theme_color_override("font_color", Color("#a3201c"))
	lbl(c, gd["t"], "H1", true)
	if fresh:
		lbl(c, ("The five elements are one" if i == D.GODAI.size() - 1 else "Element mastered · %d of %d" % [i + 1, D.GODAI.size()]), "Mute", true)
	rt(c, gd["s"])
	rt(c, "[center][color=#a3201c][b]%s badge[/b][/color] %s[/center]" % [gd["n"], mute("· " + gd["b"] + " in every run from now on")])
	if gd.has("after"):
		rt(c, mute(gd["after"]))
	if fresh:
		FX.flash(c, Color(1, 0.95, 0.8, 0.6), 0.8)

func credits(parent: Control) -> RichTextLabel:
	var r := rt(parent, "[font_size=15][color=#6b5f50]%s %s[/color][/font_size]" % [D.CREDITS, D.COPY], 0, true)
	r.meta_underlined = true
	r.meta_clicked.connect(func(m): OS.shell_open(str(m)))
	return r

## "Return to the Hall" under the big button.
func hall_link(parent: Control) -> Button:
	var b := btn(parent, "Return to the Hall", func(): hall(), "AltButton")
	b.name = "hall"
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return b

## The rival's figure: a realistic samurai. Ordinary rivals get a look from their kind and name
## (ashigaru in lacquered hats, archers in straw hats, banner captains in horned helmets and mantles);
## spirit rivals wear the crow tengu, tengu or fox mask.
func foe_fig(f: Dictionary, w: float, is_bust := false, flipped := true, stage := false) -> Control:
	var fid := str(f.get("fid", ""))
	if fid != "" and D.FTR.has(fid):
		var l := rival_look(f)
		if fid in ["kar", "yam", "kit"]:
			var y := RealView.make_yokai({"kar": "karasu", "yam": "tengu", "kit": "kitsune"}[fid], l, w, flipped, stage)
			y.bust = is_bust
			if is_bust:
				y.custom_minimum_size = Vector2(w, w * 100.0 / 84.0)
			return y
		return RealView.make(l, "ronin", w, is_bust, "foe", flipped, stage)
	return RealView.make(f["lk"], f["cls"], w, is_bust, "boss" if f["b"] else "foe", flipped, stage)

## A rival's look, the same every time for the same rival.
func rival_look(f: Dictionary) -> Dictionary:
	var fid := str(f.get("fid", "sam"))
	var rg := RandomNumberGenerator.new()
	rg.seed = hash(str(f.get("n", "")) + fid)
	var base := Color(0.62, 0.16, 0.17)
	var a := base
	a.h = fposmod(base.h + float(f.get("hu", 0)) / 360.0, 1.0)
	var l := {"a": "#" + a.to_html(false), "c": D.ACC[rg.randi() % D.ACC.size()], "s": D.SKIN[rg.randi() % D.SKIN.size()], "x": rg.randi() % 2, "m": 0, "fh": [0, 0, 1, 2, 3, 4][rg.randi() % 6]}
	match fid:
		"sam":
			l["h"] = 0
		"arc":
			l["h"] = 3
		"cmd":
			l["h"] = 2
			l["mt"] = 1
			l["m"] = rg.randi() % 2
		_:
			l["h"] = 1
	return l

## A warlord's lines, or null for a normal rival.
func boss_d(f) -> Variant:
	if f is Dictionary and f.get("b", false) and f.has("bi"):
		return D.BOSSD[clampi(int(f["bi"]), 0, D.BOSSD.size() - 1)]
	return null

## Boss dialogue: a speech box over the battle scene. A tap moves on, and each line also
## moves on by itself. A line starting with "@" is spoken by the player.
func talk(stage: Control, f: Dictionary, lines: Array) -> void:
	if lines.is_empty() or not is_instance_valid(stage):
		return
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.03, 0.03, 0.86)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 6
	box.add_theme_stylebox_override("panel", sb)
	box.anchor_left = 0.04
	box.anchor_right = 0.96
	box.anchor_top = 0.95
	box.anchor_bottom = 0.95
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v)
	var nm := Label.new()
	nm.add_theme_font_override("font", UITheme.bold)
	nm.add_theme_font_size_override("font_size", 17)
	var tx := Label.new()
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tx.add_theme_font_override("font", UITheme.title)
	tx.add_theme_font_size_override("font_size", 19)
	tx.add_theme_color_override("font_color", Color("#fff7e6"))
	var tp := Label.new()
	tp.text = "Tap to continue"
	tp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tp.add_theme_font_size_override("font_size", 13)
	tp.add_theme_color_override("font_color", Color(1, 0.97, 0.9, 0.6))
	for l in [nm, tx, tp]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	stage.add_child(box)
	box.name = "talk"
	var tapped := [false]
	var on_tap := func(e: InputEvent):
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			tapped[0] = true
	box.gui_input.connect(on_tap)
	stage.gui_input.connect(on_tap)
	for line_t in lines:
		var me: bool = str(line_t).begins_with("@")
		var t: String = str(line_t).substr(1) if me else str(line_t)
		var c := Color("#8fd3ff") if me else Color("#ffd166")
		nm.text = str(G.S["name"]) if me else str(f["n"])
		nm.add_theme_color_override("font_color", c)
		sb.border_color = c if me else Color("#e9c46a")
		tx.text = t
		# Boss lines wait for a tap, whatever the battle speed or autoplay.
		# A short guard stops one tap from skipping two lines.
		var t0 := Time.get_ticks_msec()
		tapped[0] = false
		while true:
			await get_tree().process_frame
			if not is_instance_valid(box):
				return
			var age := Time.get_ticks_msec() - t0
			if age < 350:
				tapped[0] = false
			elif tapped[0] or (_test != null and age > 1300):
				break
	if stage.gui_input.is_connected(on_tap):
		stage.gui_input.disconnect(on_tap)
	box.queue_free()

## On a phone in a browser, Godot can't open the on-screen keyboard reliably, so a tap
## on the box opens the browser's own text box instead and copies the answer in.
func _phone_text(le: LineEdit, ask: String) -> void:
	if not OS.has_feature("web") or not DisplayServer.is_touchscreen_available():
		return
	le.editable = false
	le.mouse_filter = Control.MOUSE_FILTER_STOP
	le.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if _t_drag or not Rect2(Vector2.ZERO, le.size).has_point(e.position):
				return
			var js := "(function(){var v = window.prompt(%s, %s); return v === null ? null : String(v);})()" % [JSON.stringify(ask), JSON.stringify(le.text)]
			var v = JavaScriptBridge.eval(js, true)
			if v is String:
				le.text = v.strip_edges().left(le.max_length)
				le.text_changed.emit(le.text)
			le.accept_event())

# ---------------- the menu: settings, the run, credits ----------------
const GAME_BY := "Prisinisim"

## Opens the menu over the page. page is "main" or "credits".
func menu(page := "main", arg := 0) -> void:
	var old := get_node_or_null("menu")
	if old:
		old.queue_free()
		old.name = "menu_gone"
	var vs := get_viewport_rect().size
	var ov := Control.new()
	ov.name = "menu"
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 60
	ov.size = vs
	add_child(ov)
	var dark := ColorRect.new()
	# nearly opaque, so the page behind doesn't show through as a faded second layer of text
	dark.color = Color(0.05, 0.02, 0.02, 0.96)
	dark.size = vs
	dark.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.add_child(dark)
	var close := func():
		if is_instance_valid(ov):
			G.save()
			ov.queue_free()
			ov.name = "menu_gone"
	# a tap on the dark around the menu closes it
	dark.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			close.call())
	var w := minf(vs.x - 28, COL_W - 28)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.custom_minimum_size.x = w
	ov.add_child(box)
	match page:
		"credits": _menu_credits(box)
		"license": _menu_license(box, w)
		"intro": _menu_intro(box)
		"howto": _menu_howto(box, arg)
		"privacy": _menu_privacy(box)
		"home": _menu_home(box)
		"saves": _menu_saves(box, close)
		"backup": _menu_backup(box, close, w)
		_: _menu_main(box, close)
	var row := hrow(box, 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var alts := []
	var shut := "Close"
	match page:
		"credits":
			alts.append(btn(row, "Back", func(): menu("main"), "AltButton"))
			alts.append(btn(row, "Engine licence", func(): menu("license"), "AltButton"))
		"license":
			alts.append(btn(row, "Back", func(): menu("credits"), "AltButton"))
		"privacy", "home":
			alts.append(btn(row, "Back", func(): menu("main"), "AltButton"))
		"intro":
			alts.append(btn(row, "How to play", func(): menu("howto"), "AltButton"))
			btn(row, "Begin", close).name = "learn"
			shut = ""
		"howto":
			alts.append(btn(row, "Back", func(): menu("howto", arg - 1), "AltButton", arg <= 0))
			if arg < D.HOWTO.size() - 1:
				btn(row, "Next", func(): menu("howto", arg + 1)).name = "next"
				alts.append(btn(row, "Skip", close, "AltButton"))
				shut = ""
			else:
				shut = "Done"
		"saves", "backup":
			alts.append(btn(row, "Back", func(): menu("main"), "AltButton"))
		_:
			alts.append(btn(row, "Credits", func(): menu("credits"), "AltButton"))
	for ab in alts:
		# light words, to read on the dark backdrop
		ab.add_theme_color_override("font_color", Color("#f3e6c8"))
		ab.add_theme_color_override("font_hover_color", Color("#ffffff"))
		ab.add_theme_color_override("font_pressed_color", Color("#ffe2a0"))
		ab.add_theme_color_override("font_disabled_color", Color("#f3e6c8", 0.35))
	if shut != "":
		btn(row, shut, close).name = "close"
	# place it in the middle once its size has settled, shrinking it on a short screen
	var fit := func():
		if not is_instance_valid(ov):
			return
		var v2 := get_viewport_rect().size
		ov.size = v2
		dark.size = v2
		box.reset_size()
		var bs := box.size
		var sc := minf(1.0, (v2.y - 32) / maxf(bs.y, 1.0))
		box.scale = Vector2(sc, sc)
		box.position = Vector2((v2.x - bs.x * sc) / 2, maxf(16, (v2.y - bs.y * sc) / 2))
	# text that sits straight in a card gets the card's full inner width from the start, so it
	# wraps once at its real width and the card is tall enough for every line
	for p in box.get_children():
		if p is PanelContainer and p.get_child_count() and p.get_child(0) is VBoxContainer:
			for r in p.get_child(0).get_children():
				if r is RichTextLabel:
					r.custom_minimum_size.x = w - 28
	# never cut off the bottom of a line of text
	for r in box.find_children("*", "RichTextLabel", true, false):
		r.clip_contents = false
	box.modulate.a = 0.0
	var last := Vector2(-1, -1)
	var steady := 0
	for _f in 30:
		await get_tree().process_frame
		if not is_instance_valid(ov):
			return
		box.reset_size()
		if box.size.is_equal_approx(last):
			steady += 1
			if steady >= 2:
				break
		else:
			steady = 0
		last = box.size
	fit.call()
	box.modulate.a = 1.0
	# fit again once the text has laid out at its final size
	for _f in 3:
		await get_tree().process_frame
		if not is_instance_valid(ov):
			return
	fit.call()
	var refit := func():
		if is_instance_valid(ov):
			fit.call()
	get_viewport().size_changed.connect(refit, CONNECT_DEFERRED)
	ov.tree_exiting.connect(func(): get_viewport().size_changed.disconnect(refit))

## An on/off switch row: the label on the left, the switch on the right.
func _menu_switch(parent: Control, title: String, desc: String, is_on: Callable, flip: Callable) -> void:
	var r := hrow(parent, 10)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	r.add_child(tv)
	lbl(tv, title)
	if desc != "":
		lbl(tv, desc, "Mute")
	var b := btn(r, "", func(): pass)
	b.custom_minimum_size.x = 76
	var paint := func():
		var o: bool = is_on.call()
		b.text = "On" if o else "Off"
		b.theme_type_variation = "AltOn" if o else "AltButton"
	paint.call()
	b.pressed.connect(func():
		flip.call()
		paint.call())

## Graphics: Full shows everything; Calm runs at 30 frames a second without reflections,
## heat shimmer or long light shafts, so a phone stays smooth and cool.
func _menu_gfx(parent: Control) -> void:
	var r := hrow(parent, 10)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	r.add_child(tv)
	lbl(tv, "Graphics")
	var d := lbl(tv, "", "Mute")
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bc := btn(r, "Calm", func(): pass)
	var bf := btn(r, "Full", func(): pass)
	for b in [bc, bf]:
		b.custom_minimum_size.x = 76
	var paint := func():
		var c := StageFX.calm()
		bc.theme_type_variation = "AltOn" if c else "AltButton"
		bf.theme_type_variation = "AltButton" if c else "AltOn"
		d.text = "Lighter on the phone: smooth, cool and easy on the battery." if c else "Rain reflections, heat shimmer and every light shaft."
	paint.call()
	bc.pressed.connect(func():
		StageFX.set_calm(true)
		G.save()
		paint.call())
	bf.pressed.connect(func():
		StageFX.set_calm(false)
		G.save()
		paint.call())

## A volume slider row, 0 to 100.
func _menu_slider(parent: Control, title: String, v: float, on_change: Callable) -> HSlider:
	var r := hrow(parent, 10)
	var l := lbl(r, title, "Mute")
	l.custom_minimum_size.x = 70
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sl := HSlider.new()
	sl.min_value = 0
	sl.max_value = 100
	sl.step = 5
	sl.value = roundf(v * 100)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.custom_minimum_size.y = 36
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#d8c7a6")
	track.set_corner_radius_all(4)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#7a1512")
	fill.set_corner_radius_all(4)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	sl.add_theme_stylebox_override("slider", track)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	var knob := _knob_texture()
	sl.add_theme_icon_override("grabber", knob)
	sl.add_theme_icon_override("grabber_highlight", knob)
	r.add_child(sl)
	var pc := lbl(r, "%d%%" % int(sl.value), "Mute")
	pc.custom_minimum_size.x = 48
	pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.value_changed.connect(func(x):
		pc.text = "%d%%" % int(x)
		on_change.call(x / 100.0))
	return sl

var _knob: ImageTexture = null
func _knob_texture() -> ImageTexture:
	if _knob:
		return _knob
	var n := 26
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n / 2.0 - 0.5, n / 2.0 - 0.5)
	for y in n:
		for x in n:
			var d := Vector2(x, y).distance_to(c)
			var a := clampf(n / 2.0 - 0.5 - d, 0.0, 1.0)
			var col := Color("#c9a227") if d > n / 2.0 - 4.0 else Color("#7a1512")
			img.set_pixel(x, y, Color(col, a))
	_knob = ImageTexture.create_from_image(img)
	return _knob

func _menu_main(box: VBoxContainer, close: Callable) -> void:
	var kj := lbl(box, "品書", "Kanji", true)
	kj.add_theme_font_size_override("font_size", 56)
	kj.add_theme_color_override("font_color", Color("#ffe2a0"))
	var tl := lbl(box, "Menu", "H1", true)
	tl.add_theme_color_override("font_color", Color("#fff1d6"))
	# sound
	var sc := card(box)
	sect(sc, "Sound", "音", "Music and sound effects, all made for this game.")
	_menu_switch(sc, "Music", "", A.mus_on, func(): A.set_music(not A.mus_on()))
	_menu_slider(sc, "Volume", A.mvol(), A.set_mvol)
	line(sc)
	_menu_switch(sc, "Sound effects", "", A.sfx_on, func(): A.set_sfx(not A.sfx_on()))
	_menu_slider(sc, "Volume", A.svol(), func(x):
		A.set_svol(x)
		A.play("click", 1.0, 0.0, 0.08))
	# visuals
	var vc := card(box)
	sect(vc, "Visuals", "彩", "Turn off effects you find too busy.")
	_menu_gfx(vc)
	line(vc)
	for o in [["vfl", "Screen flashes", "Bright flashes on big hits and rare finds"], ["vsh", "Screen shake", "The fight shakes on heavy blows"], ["vsp", "Sparks", "Bursts of sparks on hits, chests and picks"]]:
		var key: String = o[0]
		_menu_switch(vc, o[1], o[2], func(): return FX.on(key), func():
			G.M[key] = 0 if FX.on(key) else 1
			G.save())
	# the game: guide, saves, collections
	var gc := card(box)
	sect(gc, "Game", "遊", "Save slot %d. Your progress saves by itself." % (G.slot + 1))
	_menu_switch(gc, "The monk's guidance", "Short notes that teach each part of the climb when it first matters", G.guide_on, func():
		if G.guide_on():
			G.M["tut"]["off"] = true
		else:
			G.M["tut"] = {}
		G.save())
	_menu_switch(gc, "Count my visits", "Once a day, tell the counter this save played, so the maker can see how many players come back. Read the privacy note for what it sends.", func(): return not G.M.get("novisit", false), func():
		G.M["novisit"] = not G.M.get("novisit", false)
		G.save())
	_menu_unlocks(gc)
	var gf := flow(gc)
	btn(gf, "Achievements and unlocks", func():
		close.call()
		collections_screen(), "AltButton", busy).name = "achievements"
	btn(gf, "How to play", func(): menu("howto"), "AltButton")
	btn(gf, "Save slots", func(): menu("saves"), "AltButton").name = "saves"
	btn(gf, "Backup code", func(): menu("backup"), "AltButton").name = "backup"
	btn(gf, "Privacy", func(): menu("privacy"), "AltButton").name = "privacy"
	if not _from_home_screen():
		btn(gf, "Add to home screen", func(): menu("home"), "AltButton").name = "home"
	# the run
	if G.S != null:
		var rc := card(box)
		sect(rc, "This run", "旅", "%s. Ending the run keeps the Honour you have banked." % G.st_txt())
		var eb := btn(rc, "End this run", func(): pass, "AltButton", busy)
		eb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if busy:
			lbl(rc, "Finish this duel first.", "Mute")
		eb.pressed.connect(func():
			if eb.has_meta("c"):
				close.call()
				end_run(false, "You retired from the path.")
			else:
				eb.set_meta("c", 1)
				eb.text = "Tap again to end this run")

# What this save has earned and what is still locked, shown under the save slot in the menu.
func _menu_unlocks(parent: VBoxContainer) -> void:
	var M := G.M
	G.sync_col()
	var cp: Dictionary = M["col"]["pk"]
	var found := 0
	for k in cp:
		if D.PK.has(k) or D.LEGD.has(k):
			found += 1
	var nxt := []
	for k in D.LOCK:
		if not G.leg_ok(k):
			nxt.append(k)
	var combos := 0
	for k in D.LEGD:
		if cp.has(k):
			combos += 1
	var rows := [["Achievements", M["ach"].size(), D.ACH.size(), UITheme.GOLD, "ach"],
		["Kago combinations found", combos, D.LEGD.size(), Color("#a3201c"), "combos"],
		["Kago found", found - combos, D.PK.size(), UITheme.HP, "kago"],
		["Elements mastered", int(M.get("godai", 0)), D.GODAI.size(), Color("#4a6f8a"), "godai"]]
	for r in rows:
		var rw := hrow(parent)
		# each name is a link that pops up its collection as slabs
		var l := LinkButton.new()
		l.text = r[0]
		l.name = "link_" + r[4]
		# our own underline: the built-in hairline vanishes at some heights on big screens
		l.underline = LinkButton.UNDERLINE_MODE_NEVER
		l.draw.connect(func():
			var f: Font = l.get_theme_font("font")
			var fs := l.get_theme_font_size("font_size")
			var w := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var y := roundf((l.size.y + f.get_height(fs)) / 2.0 - f.get_descent(fs) + 2.0)
			var c := Color("#7d1713") if l.button_pressed else (Color("#d1322b") if l.is_hovered() else Color("#a3201c"))
			l.draw_rect(Rect2(0, y, roundf(w), 2), c))
		l.add_theme_font_override("font", UITheme.bold)
		l.add_theme_font_size_override("font_size", rw.get_theme_font_size("font_size", "Label"))
		l.add_theme_color_override("font_color", Color("#a3201c"))
		l.add_theme_color_override("font_hover_color", Color("#d1322b"))
		l.add_theme_color_override("font_pressed_color", Color("#7d1713"))
		l.add_theme_color_override("font_focus_color", Color("#a3201c"))
		l.size_flags_horizontal = Control.SIZE_EXPAND
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var pg: String = r[4]
		l.pressed.connect(func():
			A.play("click", 1.0, 0.0, 0.08)
			tiles(pg))
		rw.add_child(l)
		var v := lbl(rw, "%d / %d" % [r[1], r[2]])
		v.add_theme_font_override("font", UITheme.bold)
		v.size_flags_horizontal = Control.SIZE_SHRINK_END
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v.autowrap_mode = TextServer.AUTOWRAP_OFF
		var bar := FX.Bar.new(float(r[1]) / maxf(1.0, float(r[2])), r[3])
		bar.custom_minimum_size = Vector2(40, 8)
		parent.add_child(bar)
	if nxt.size():
		var k: String = nxt[0]
		rt(parent, "%s %s" % [mute("Next combination to unseal:"), mute(D.ACH[D.LOCK[k]]["d"])])
	else:
		rt(parent, mute("Every kago combination is unsealed."))
	line(parent)


## The pop-ups opened from the links under Game in the menu: one collection each, shown as slabs
## like the kago combinations, with seal, title and kanji at the top.
const TILE_PAGES := {"combos": ["合", "Kago combinations"], "ach": ["功", "Achievements"], "kago": ["巻", "Kago"], "godai": ["輪", "The five elements"]}
const GODAI_C := ["#8d6a3f", "#2b8fd0", "#e2531c", "#2fb5a0", "#6f8fd8"]

## A square pop-up over whatever is on screen, for one collection. The red button in its top
## right corner, or a tap on the dark around it, closes it and leaves what was beneath.
func tiles(page: String) -> void:
	var old := get_node_or_null("tiles")
	if old:
		old.queue_free()
		old.name = "tiles_gone"
	var vs := get_viewport_rect().size
	var ov := Control.new()
	ov.name = "tiles"
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 70
	ov.size = vs
	add_child(ov)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.01, 0.72)
	dim.size = vs
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.add_child(dim)
	var shut := func():
		if is_instance_valid(ov):
			ov.queue_free()
			ov.name = "tiles_gone"
	dim.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			shut.call())
	var w := minf(vs.x - 28, COL_W - 28)
	var pn := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#1c1310")
	sb.border_color = Color("#c9a227")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 14
	pn.add_theme_stylebox_override("panel", sb)
	pn.custom_minimum_size = Vector2(w, w)
	ov.add_child(pn)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pn.add_child(v)
	# heading: seal and title, with the red close button in the top right corner
	var hd := hrow(v, 10)
	var kj := lbl(hd, TILE_PAGES[page][0], "Kanji")
	kj.add_theme_font_size_override("font_size", 30)
	kj.add_theme_color_override("font_color", Color("#ffe2a0"))
	kj.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	kj.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tl := lbl(hd, TILE_PAGES[page][1], "H1")
	tl.add_theme_color_override("font_color", Color("#fff1d6"))
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var x := Button.new()
	x.name = "x"
	x.text = "×"
	x.tooltip_text = "Close"
	x.custom_minimum_size = Vector2(44, 44)
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	x.focus_mode = Control.FOCUS_NONE
	for st in [["normal", "#a3201c"], ["hover", "#c22a22"], ["pressed", "#7d1713"]]:
		var xs := StyleBoxFlat.new()
		xs.bg_color = Color(st[1])
		xs.border_color = Color("#ffe2a0")
		xs.set_border_width_all(1)
		xs.set_corner_radius_all(8)
		x.add_theme_stylebox_override(st[0], xs)
	x.add_theme_font_override("font", UITheme.bold)
	x.add_theme_font_size_override("font_size", 28)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		x.add_theme_color_override(c, Color.WHITE)
	x.pressed.connect(func():
		A.play("click", 1.0, 0.0, 0.08)
		shut.call())
	hd.add_child(x)
	var iw := w - 28
	match page:
		"ach": _tiles_ach(v, iw)
		"kago": _tiles_kago(v, iw)
		"godai": _tiles_godai(v, iw)
		_: _tiles_combos(v, iw)
	for r in pn.find_children("*", "RichTextLabel", true, false):
		r.clip_contents = false
	# centre it once its size has settled, shrinking it on a short screen
	var fit := func():
		if not is_instance_valid(ov):
			return
		var v2 := get_viewport_rect().size
		ov.size = v2
		dim.size = v2
		pn.reset_size()
		var bs := pn.size
		var sc := minf(1.0, minf((v2.y - 32) / maxf(bs.y, 1.0), (v2.x - 16) / maxf(bs.x, 1.0)))
		pn.scale = Vector2(sc, sc)
		pn.position = Vector2((v2.x - bs.x * sc) / 2, maxf(16, (v2.y - bs.y * sc) / 2))
	pn.modulate.a = 0.0
	var last := Vector2(-1, -1)
	var steady := 0
	for _f in 30:
		await get_tree().process_frame
		if not is_instance_valid(ov):
			return
		pn.reset_size()
		if pn.size.is_equal_approx(last):
			steady += 1
			if steady >= 2:
				break
		else:
			steady = 0
		last = pn.size
	fit.call()
	pn.modulate.a = 1.0
	for _f in 3:
		await get_tree().process_frame
		if not is_instance_valid(ov):
			return
	fit.call()

## A line under the heading, light on the dark panel.
func _tile_sub(v: VBoxContainer, iw: float, t: String) -> void:
	var sub := lbl(v, t, "Mute")
	sub.add_theme_color_override("font_color", Color("#d8ccb4"))
	sub.custom_minimum_size.x = iw

## Slabs in a grid with a card under them; tapping a slab shows its words in the card. Each item:
## {k, lit, c1, c2, kj, n, sub, sc, info}. Opens on the first lit one.
func _tile_grid(v: VBoxContainer, iw: float, cols: int, items: Array, empty: String, talisman := false) -> void:
	var gr := GridContainer.new()
	gr.columns = cols
	gr.add_theme_constant_override("h_separation", 6 if cols > 3 else 8)
	gr.add_theme_constant_override("v_separation", 6 if cols > 3 else 8)
	v.add_child(gr)
	var dc := card(v)
	var info := rt(dc, "")
	info.custom_minimum_size = Vector2(iw - 28, 120 if cols > 3 else 150)
	var slabs := []
	var pick := func(i: int):
		for j in slabs.size():
			slabs[j].set_picked(j == i)
		info.text = items[i]["info"]
	var first := -1
	for i in items.size():
		var it: Dictionary = items[i]
		var sl := ComboSlab.new()
		sl.compact = cols > 3
		sl.talisman = talisman
		sl.setup(it["lit"], it["c1"], it["c2"], it["kj"], it["n"], it["sub"], it["sc"], i)
		sl.name = "slab_" + it["k"]
		sl.tapped.connect(func():
			A.play("click", 1.0, 0.0, 0.08)
			pick.call(i))
		gr.add_child(sl)
		slabs.append(sl)
		if first < 0 and it["lit"]:
			first = i
	if first >= 0:
		pick.call(first)
	else:
		info.text = mute(empty)

## How rare a kago combination is: open ones are Rare, and the harder the achievement that
## unseals one, the rarer it is.
func combo_rarity(k: String) -> int:
	match str(D.LOCK.get(k, "")):
		"":
			return 2
		"boss1", "kago20":
			return 3
		"boss3", "clear":
			return 4
	return 5

func _combo_text(k: String) -> String:
	var L: Dictionary = D.LEGD[k]
	var ga: Dictionary = D.GOD[L["g"][0]]
	var gb: Dictionary = D.GOD[L["g"][1]]
	var r := combo_rarity(k)
	var t := "[b]%s[/b]  [color=%s][b]%s[/b][/color]\n" % [L["n"], D.RC[r], D.RN[r]]
	t += "[color=%s][b]%s[/b][/color] and [color=%s][b]%s[/b][/color]\n" % [Color(ga["c"]).darkened(0.2).to_html(false), ga["n"], Color(gb["c"]).darkened(0.2).to_html(false), gb["n"]]
	t += "%s\n" % L["d"]
	t += mute("Born from %s and %s. It can turn up once you carry both%s." % [D.PK[L["req"][0]]["n"], D.PK[L["req"][1]]["n"], (", once unsealed by %s" % D.ACH[D.LOCK[k]]["n"]) if D.LOCK.has(k) else ""])
	return t

## The kago combinations: legendary kago born when two gods' blessings meet. Found ones glow in
## both gods' colours; the rest wait as question marks on grey stone.
func _tiles_combos(v: VBoxContainer, iw: float) -> void:
	var cp: Dictionary = G.M["col"]["pk"]
	var n := 0
	var items := []
	for k in D.LEGD:
		var L: Dictionary = D.LEGD[k]
		var r := combo_rarity(k)
		var info := ""
		if cp.has(k):
			n += 1
			info = _combo_text(k)
		elif not G.leg_ok(k):
			info = "[b]Undiscovered[/b]\n%s" % mute("Sealed. %s Then carry the right kago from two gods to find it." % D.ACH[D.LOCK[k]]["d"])
		else:
			info = "[b]Undiscovered[/b]\n%s" % mute("Carry the right kago from two gods in one run and this blessing may be offered to you.")
		items.append({"k": k, "lit": cp.has(k), "c1": Color(D.GOD[L["g"][0]]["c"]), "c2": Color(D.GOD[L["g"][1]]["c"]),
			"kj": GOD_KJ.get(L["g"][0], "") + GOD_KJ.get(L["g"][1], ""), "n": L["n"], "sub": D.RN[r], "sc": Color(D.RC[r]), "info": info})
	_tile_sub(v, iw, "%d of %d found. When you carry the right kago from two gods, their blessings can join." % [n, D.LEGD.size()])
	_tile_grid(v, iw, 3, items, "No combinations found yet. Tap a stone to learn how to find it.", true)

## Achievements: earned ones lit in lacquer and gold with the 済 seal and their Honour.
func _tiles_ach(v: VBoxContainer, iw: float) -> void:
	var ach: Dictionary = G.M["ach"]
	var items := []
	for id in D.ACH:
		var a: Dictionary = D.ACH[id]
		var done: bool = ach.has(id)
		var opens := ""
		for k in D.LOCK:
			if D.LOCK[k] == id:
				opens = "\n" + mute("Unseals the kago combination %s." % D.LEGD[k]["n"])
		var info := "[b]%s[/b]  [color=#9a7a12][b]+%d Honour[/b][/color]\n%s\n%s%s" % [a["n"], a["h"], a["d"], mute("Earned." if done else "Not earned yet."), opens]
		items.append({"k": id, "lit": done, "c1": Color("#a3201c"), "c2": Color("#c9a227"), "kj": "済", "n": a["n"],
			"sub": "+%d Honour" % a["h"], "sc": Color("#c9a227"), "info": info})
	_tile_sub(v, iw, "%d of %d earned. Each pays Honour once, and some unseal kago combinations." % [ach.size(), D.ACH.size()])
	_tile_grid(v, iw, 4, items, "No achievements yet. Tap a stone to see what it asks of you.")

## Kago: each found blessing lit in its god's colour, in order of the gods.
func _tiles_kago(v: VBoxContainer, iw: float) -> void:
	var cp: Dictionary = G.M["col"]["pk"]
	var n := 0
	var items := []
	for g in D.GOD:
		var gd: Dictionary = D.GOD[g]
		var gc := Color(gd["c"])
		for k in D.PK:
			var P: Dictionary = D.PK[k]
			if P["g"] != g:
				continue
			var have := cp.has(k)
			var god := "[color=%s][b]%s[/b][/color], god of %s" % [gc.darkened(0.2).to_html(false), gd["n"], str(gd["t"]).to_lower()]
			var info := ""
			if have:
				n += 1
				info = "[b]%s[/b]\n%s\n%s\n%s" % [P["n"], god, P["d"], mute("Can rise to rank %s in one run." % D.RO[P["m"]]) if int(P["m"]) > 1 else mute("A single rank.")]
			else:
				info = "[b]Undiscovered[/b]\nA blessing of %s.\n%s" % [god, mute("Take it when %s offers it on the climb to add it to your scroll." % gd["n"])]
			items.append({"k": k, "lit": have, "c1": gc.lightened(0.12), "c2": gc.darkened(0.12), "kj": GOD_KJ.get(g, ""), "n": P["n"],
				"sub": gd["n"], "sc": gc, "info": info})
	_tile_sub(v, iw, "%d of %d found. Every god offers a few blessings on the climb." % [n, D.PK.size()])
	_tile_grid(v, iw, 6, items, "No kago found yet. Tap a stone to see whose blessing it is.")

## The five elements: one mastered for each clear at a higher ascension, lit in its own colour.
func _tiles_godai(v: VBoxContainer, iw: float) -> void:
	var gd := int(G.M.get("godai", 0))
	var items := []
	for i in D.GODAI.size():
		var e: Dictionary = D.GODAI[i]
		var c := Color(GODAI_C[i])
		var info := "[b]%s %s[/b]  [color=%s][b]%s[/b][/color]\n" % [e["kj"], e["t"], c.darkened(0.25).to_html(false), e["b"]]
		if i < gd:
			info += mute("Mastered. Its bonus is part of every run. Read its lesson again under Achievements and unlocks.")
		elif i == gd:
			info += mute("Next: clear the climb at ascension %d or higher." % i if i > 0 else "Next: clear the climb.")
		else:
			info += mute("Master the elements before it first.")
		items.append({"k": e["k"], "lit": i < gd, "c1": c.lightened(0.15), "c2": c.darkened(0.15), "kj": e["kj"], "n": e["n"],
			"sub": e["b"], "sc": c, "info": info})
	_tile_sub(v, iw, "%d of %d mastered. Clear the climb to master Earth, then one more element for each clear at a higher ascension." % [gd, D.GODAI.size()])
	_tile_grid(v, iw, 3, items, "No elements mastered yet. Tap a stone to see how to earn it.", true)


func _menu_credits(box: VBoxContainer) -> void:
	var kj := lbl(box, "謝辞", "Kanji", true)
	kj.add_theme_font_size_override("font_size", 56)
	kj.add_theme_color_override("font_color", Color("#ffe2a0"))
	var tl := lbl(box, "Credits", "H1", true)
	tl.add_theme_color_override("font_color", Color("#fff1d6"))
	var c := card(box)
	var t := "[center][font_size=26][b]Gorin[/b][/font_size]\nA game by [b]%s[/b]\n%s[/center]\n\n" % [GAME_BY, D.COPY]
	t += "[b]Helper[/b]\nTheSmallNut\n\n"
	t += "[b]Samurai character art[/b]\n“Samurai Character” by [url=https://bytebox.itch.io/samurai-character]ByteBox[/url]\n\n"
	t += "[b]Rival and yokai art[/b]\n“Free Samurai Pixel Art Sprite Sheets” and “Free Yokai Pixel Art Character Sprites” by [url=https://craftpix.net/]CraftPix.net[/url]\n\n"
	t += "[b]Music and sound[/b]\nOriginal music and sound effects made for Gorin\n\n"
	t += "[b]Fonts[/b]\nCinzel, © The Cinzel Project Authors, Shippori Mincho, © The Shippori Mincho Project Authors, and Noto Serif, © The Noto Project Authors, all under the SIL Open Font License 1.1\n\n"
	t += "[b]Engine[/b]\nMade with [url=https://godotengine.org]Godot Engine[/url]"
	t += "\n\n[b]Copyright[/b]\nGorin, its code, design, story, writing, music and sound are © 2026 Prisinisim. All rights reserved. The art, fonts and engine named above belong to their makers and are used under their own licences."
	var r := rt(c, t)
	r.meta_underlined = true
	r.meta_clicked.connect(func(m): OS.shell_open(str(m)))

## The licence notice Godot Engine asks every game made with it to include.
func _menu_license(box: VBoxContainer, w: float) -> void:
	var tl := lbl(box, "Engine licence", "H1", true)
	tl.add_theme_color_override("font_color", Color("#fff1d6"))
	var lc := card(box)
	var lic := "This game uses Godot Engine, available under the following license:\n\nCopyright (c) 2014-present Godot Engine contributors. Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.\n\nPermission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.\n\nPortions of this software are copyright © The FreeType Project (www.freetype.org). All rights reserved."
	var lr := rt(lc, "[font_size=13][color=#6b5f50]%s[/color][/font_size]" % lic)
	lr.custom_minimum_size.x = w - 40


# ---------------- intro and how to play ----------------
func _menu_title(box: VBoxContainer, kanji: String, title: String) -> void:
	var kj := lbl(box, kanji, "Kanji", true)
	kj.add_theme_font_size_override("font_size", 56)
	kj.add_theme_color_override("font_color", Color("#ffe2a0"))
	var tl := lbl(box, title, "H1", true)
	tl.add_theme_color_override("font_color", Color("#fff1d6"))

func _menu_privacy(box: VBoxContainer) -> void:
	_menu_title(box, "守", "Privacy")
	var c := card(box)
	rt(c, D.PRIVACY)

func _menu_home(box: VBoxContainer) -> void:
	_menu_title(box, "門", "Add to home screen")
	var c := card(box)
	rt(c, D.HOME)

func _menu_intro(box: VBoxContainer) -> void:
	logo_title(box, true)
	var c := card(box)
	rt(c, D.INTRO)
	if G.guide_on():
		lbl(c, "The monk will guide you as you climb, one thing at a time. You can turn his guidance off in the Menu.", "Mute")

func _menu_howto(box: VBoxContainer, i: int) -> void:
	i = clampi(i, 0, D.HOWTO.size() - 1)
	var pg: Array = D.HOWTO[i]
	_menu_title(box, pg[0], pg[1])
	var c := card(box)
	rt(c, pg[2])
	var dots := lbl(box, " ".join(range(D.HOWTO.size()).map(func(j): return "●" if j == i else "○")), "", true)
	dots.add_theme_color_override("font_color", Color("#ffe2a0"))

# ---------------- save slots and backup codes ----------------
## After changing slot or loading a backup: show that save's run or its Hall.
func _after_switch(msg := "") -> void:
	spd = int(G.M.get("spd", 1))
	tab = "q"
	if G.S != null:
		G.S["ts"] = Time.get_unix_time_from_system()
		ui(msg)
	else:
		if G.fresh:
			G.guide_start()
		hall(msg)
	to_top()
	if G.fresh:
		menu("intro")

func _menu_saves(box: VBoxContainer, close: Callable) -> void:
	_menu_title(box, "記録", "Save slots")
	lbl(box, "Up to three samurai, each with their own Honour, runs and collections.", "Mute", true).add_theme_color_override("font_color", Color("#e8d9b8"))
	if busy:
		lbl(box, "Finish this duel before changing slot.", "Mute", true).add_theme_color_override("font_color", Color("#ffe2a0"))
	for i in G.SLOTS_N:
		var si := i
		var info := G.slot_info(i)
		var c := card(box)
		var r := hrow(c, 10)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 0)
		r.add_child(tv)
		lbl(tv, "Slot %d%s" % [i + 1, " · playing now" if i == G.slot else ""], "H2")
		if info.is_empty():
			lbl(tv, "Empty", "Mute")
		else:
			var bits := ["%s" % info["name"], "best stage %d" % info["best"], "%d Honour" % info["honor"]]
			if info["deep"]:
				bits.append("endless %d" % info["deep"])
			lbl(tv, " · ".join(bits), "Mute").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl(tv, ("Run in progress: stage %d" % info["st"]) if info["st"] else "No run in progress", "Mute")
		var bx := VBoxContainer.new()
		bx.add_theme_constant_override("separation", 6)
		r.add_child(bx)
		if i != G.slot:
			btn(bx, "Play" if not info.is_empty() else "Start", func():
				close.call()
				G.switch_slot(si)
				_after_switch("Save slot %d." % (si + 1)), "", busy).name = "slot%d" % (i + 1)
		if not info.is_empty():
			var db := btn(bx, "Delete", func(): pass, "AltButton", busy)
			db.name = "del%d" % (i + 1)
			db.pressed.connect(func():
				if db.has_meta("c"):
					G.delete_slot(si)
					if si == G.slot:
						close.call()
						_after_switch()
					else:
						menu("saves")
				else:
					db.set_meta("c", 1)
					db.text = "Tap again to delete")

func _menu_backup(box: VBoxContainer, close: Callable, w: float) -> void:
	_menu_title(box, "控", "Backup code")
	var c := card(box)
	rt(c, "Your backup code holds everything in save slot %d. Keep it somewhere safe, like a note or an email to yourself. Paste it into Gorin on another phone or browser to carry on there." % (G.slot + 1))
	var code := G.export_code()
	var out := LineEdit.new()
	out.text = code
	out.editable = false
	out.custom_minimum_size.x = w - 60
	c.add_child(out)
	var cr := hrow(c, 8)
	var note := lbl(c, "", "Mute")
	btn(cr, "Copy code", func():
		DisplayServer.clipboard_set(code)
		if OS.has_feature("web"):
			JavaScriptBridge.eval("try{navigator.clipboard.writeText(%s)}catch(e){}" % JSON.stringify(code), true)
		note.text = "Copied. If pasting doesn't work, use Show code and copy it from there."
		A.play("click")).name = "copy"
	if OS.has_feature("web"):
		btn(cr, "Show code", func():
			JavaScriptBridge.eval("window.prompt('Your Gorin backup code. Select it all and copy it.', %s)" % JSON.stringify(code), true), "AltButton")
	var lc := card(box)
	sect(lc, "Load a backup", "読", "This replaces save slot %d with the save in the code." % (G.slot + 1))
	var inp := LineEdit.new()
	inp.max_length = 200000
	inp.placeholder_text = "Paste a backup code here"
	inp.custom_minimum_size.x = w - 60
	inp.name = "code_in"
	lc.add_child(inp)
	_phone_text(inp, "Paste your Gorin backup code")
	var err := lbl(lc, "", "Mute")
	err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var lb := btn(lc, "Load into this slot", func(): pass, "", busy)
	lb.name = "load"
	lb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lb.pressed.connect(func():
		if inp.text.strip_edges() == "":
			err.text = "Paste a backup code first."
			return
		if not lb.has_meta("c"):
			lb.set_meta("c", 1)
			lb.text = "Tap again to replace slot %d" % (G.slot + 1)
			return
		var e := G.import_code(inp.text)
		if e != "":
			err.text = e
			lb.remove_meta("c")
			lb.text = "Load into this slot"
			return
		close.call()
		_after_switch("Backup loaded into save slot %d." % (G.slot + 1)))

# ---------------- curses (in the Hall) ----------------
func curse_card(msg: String) -> void:
	var M := G.M
	var cc := card()
	if not G.curses_open():
		sect(cc, "Curses", "呪", "The endgame. Clear the climb at every ascension, up to Ascension 7, to open curses. Each curse makes the climb harder and adds heat, and every heat adds Honour.")
		return
	var h := G.heat_of(M["cu"])
	var hm := G.heat_max()
	sect(cc, "Curses", "呪", "Choose curses for your next run. Each curse adds heat by how hard it made thousands of simulated climbs, so the cruelest curses are worth the most. Every heat adds 5%% Honour. Every curse at full rank is heat %d. Highest heat cleared: %d." % [hm, M["heatMax"]])
	rt(cc, "Heat [b]%d[/b] of %d · +%d%% Honour" % [h, hm, h * 5])
	for k in D.CU:
		var cd: Dictionary = D.CU[k]
		var key: String = k
		var r := int(M["cu"].get(k, 0))
		var mx: int = cd["m"]
		var hs: Array = cd["h"]
		line(cc)
		var rw := hrow(cc, 6)
		var d: String = cd["d"] % (cd["per"] * maxi(1, r)) if cd["per"] else cd["d"]
		var now_h := G.heat_of({key: r})
		var heat_t := ("heat %d" % now_h) if r > 0 else ""
		if r < mx:
			heat_t += (" · " if heat_t != "" else "") + "next rank +%d heat" % int(hs[r])
		var tx := rt(rw, "[b]%s %s[/b] %s\n%s\n%s" % [cd["k"], cd["n"], mute("%d/%d" % [r, mx]), mute(d), "[color=#8b2a24]%s[/color]" % heat_t])
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var setr := func(v: int):
			if v <= 0:
				M["cu"].erase(key)
			else:
				M["cu"][key] = v
			G.save()
			A.play("click")
			hall(msg, true)
		var mb := btn(rw, "−", func(): setr.call(r - 1), "AltButton", r <= 0)
		mb.custom_minimum_size.x = 48
		var pb := btn(rw, "+", func(): setr.call(r + 1), "AltOn" if r > 0 else "AltButton", r >= mx)
		pb.custom_minimum_size.x = 48
		pb.name = "cu_" + key

# ---------------- daily shrine ----------------
func daily_screen() -> void:
	A.music("calm")
	clear(true)
	hero_title(app, "神社", "Daily shrine")
	lbl(app, "One climb a day, the same for everyone: the same rivals, road events and kago at every stage. No ascension and no curses. Your score is the stages you clear times 100, plus your level.", "Mute", true)
	var c := card()
	var dk := G.today()
	sect(c, "Today", "今日", "%s (the shrine turns over at midnight UTC)" % dk)
	if G.daily_done():
		var e: Dictionary = G.M["daily"][dk]
		rt(c, "You climbed today's shrine: [b]%d points[/b] · %d stages · level %d. Come back tomorrow for a new climb." % [e["score"], e["st"], e["lvl"]])
	elif G.S != null:
		lbl(c, "Finish or end the run you're on to visit the shrine.", "Mute")
		btn(c, "Back to your run", func(): ui(), "AltButton").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	else:
		big_go(app, ["神社", "Climb today's shrine"], "One climb · everyone gets the same", func(): create_screen(true), "daily")
	# the two shared boards, filled in when the scores arrive
	var boards := []
	for b in [["Today's board", "番", "The best climbs today, from every player."], ["All-time board", "極", "The best shrine climbs on any day."]]:
		var bc := card()
		sect(bc, b[0], b[1], b[2])
		var body := VBoxContainer.new()
		body.add_theme_constant_override("separation", 2)
		bc.add_child(body)
		boards.append(body)
	# your own best five, kept in this save slot
	var hc := card()
	sect(hc, "Your top 5", "己", "Your best shrine climbs in this save slot.")
	var ks: Array = G.M["daily"].keys()
	ks.sort_custom(func(a, b): return int(G.M["daily"][a]["score"]) > int(G.M["daily"][b]["score"]) or (int(G.M["daily"][a]["score"]) == int(G.M["daily"][b]["score"]) and a > b))
	if ks.is_empty():
		lbl(hc, "No shrine climbs yet.", "Mute")
	for i in mini(5, ks.size()):
		var e: Dictionary = G.M["daily"][ks[i]]
		rt(hc, "%d.  [b]%d[/b] %s" % [i + 1, e["score"], mute("· %s · %d stages · level %d" % [ks[i], e["st"], e["lvl"]])])
	_privacy_card(app)
	var rb := btn(app, "Refresh the boards", func(): pass, "AltButton")
	rb.name = "refresh"
	rb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hall_link(app)
	var load_boards := func():
		for body in boards:
			for ch in body.get_children():
				ch.queue_free()
			lbl(body, "Loading…" if Online.on() else "The online boards aren't connected yet. Your scores are saved and will go up once they are.", "Mute")
		_daily_post(func(_ok):
			var q := "select=name,score,stages,lvl,day,player&order=score.desc,created_at.asc&limit=10"
			for k in 2:
				var body: VBoxContainer = boards[k]
				Online.fetch(self, ("day=eq.%s&" % dk if k == 0 else "") + q, func(rows):
					if not is_instance_valid(body):
						return
					_fill_board(body, rows, k == 1)))
	rb.pressed.connect(load_boards)
	load_boards.call()

## The return counter: once a UTC day, tells the counter this save played today (random ID,
## today, and the day the save began), unless Menu > Count my visits is off.
func _visit() -> void:
	if G.M.get("novisit", false) or not Online.on():
		return
	if str(G.M.get("fd", "")) == "":
		G.M["fd"] = G.today()
		G.save()
	var day := G.today()
	if str(G.M.get("vday", "")) == day:
		return
	Online.visit(self, {"player": G.M["pid"], "day": day, "first_day": G.M["fd"]}, func(ok):
		if ok:
			G.M["vday"] = day
			G.save())

## True when the game runs as an app from the home screen rather than in a browser tab.
func _from_home_screen() -> bool:
	if OS.get_name() != "Web":
		return false
	return bool(JavaScriptBridge.eval("(window.matchMedia && window.matchMedia('(display-mode: standalone)').matches) || window.navigator.standalone === true", true))

## A short word on what a shrine score shares, with the full note one tap away.
func _privacy_card(parent: Control) -> void:
	var c := card(parent, UITheme.card_style(Color("#f6eedb"), Color("#a8863f")))
	c.get_parent().name = "privacy_note"
	rt(c, "[b]Your score is public.[/b] " + mute("When your shrine climb ends, your samurai's name, score, stages, level, the date and a random ID for this save go up to the shared boards. The privacy note says everything Gorin sends."))
	var b := btn(c, "Read the privacy note", func(): menu("privacy"), "AltButton")
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.name = "privacy"

## Sends the day's score that is waiting, if any, then calls done(true when nothing waits).
func _daily_post(done: Callable) -> void:
	var row := G.daily_pending()
	if row.is_empty() or not Online.on():
		done.call(row.is_empty())
		return
	Online.post(self, row, func(ok):
		if ok and G.daily_pending().get("day") == row["day"]:
			G.M.erase("dpost")
			G.save()
		done.call(ok))

func _fill_board(body: VBoxContainer, rows, all_time: bool) -> void:
	for ch in body.get_children():
		ch.queue_free()
	if not Online.on():
		lbl(body, "The online boards aren't connected yet. Your scores are saved and will go up once they are.", "Mute")
		return
	if rows == null:
		lbl(body, "Couldn't reach the board. Check your connection and refresh.", "Mute")
		return
	if rows.is_empty():
		lbl(body, "No scores yet. Be the first." if not all_time else "No scores yet.", "Mute")
		return
	var pid := str(G.M.get("pid", ""))
	for i in rows.size():
		var r: Dictionary = rows[i]
		var me := str(r.get("player", "")) == pid
		var nm := G.esc(str(r.get("name", "?")).left(14))
		var extra := "· %d stages · level %d" % [int(r.get("stages", 0)), int(r.get("lvl", 1))]
		if all_time:
			extra += " · %s" % str(r.get("day", ""))
		var t := "%d.  [b]%d[/b]  %s %s" % [i + 1, int(r.get("score", 0)), ("[color=#8b2a24][b]%s (you)[/b][/color]" % nm) if me else nm, mute(extra)]
		rt(body, t)

# ---------------- collections ----------------
func collections_screen() -> void:
	A.music("calm")
	clear(true)
	var M := G.M
	G.sync_col()
	var cp: Dictionary = M["col"]["pk"]
	hero_title(app, "蔵", "Achievements and unlocks")
	var total := D.PK.size() + D.LEGD.size()
	var found := 0
	for k in cp:
		if D.PK.has(k) or D.LEGD.has(k):
			found += 1
	lbl(app, "Kago %d / %d · Achievements %d / %d" % [found, total, M["ach"].size(), D.ACH.size()], "Mute", true)
	var back := func():
		if G.S != null:
			ui()
		else:
			hall()
		to_top()
	var bb := btn(app, "Back", back, "AltButton")
	bb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# records
	var rc := card()
	sect(rc, "Records", "録")
	var gr := GridContainer.new()
	gr.columns = 2
	gr.add_theme_constant_override("h_separation", 16)
	rc.add_child(gr)
	for pr in [["Best stage", str(M["best"])], ["Endless record", str(M["deep"]) if int(M["deep"]) else "None yet"], ["Highest ascension", str(M["ascMax"])], ["Highest heat cleared", str(M["heatMax"])],
			["Runs", str(G.tot("runs"))], ["Duels won", str(G.tot("duels"))], ["Warlords defeated", str(G.tot("bosses"))], ["Ambushes won", str(G.tot("amb"))]]:
		lbl(gr, pr[0])
		var v := Label.new()
		v.text = pr[1]
		v.add_theme_font_override("font", UITheme.bold)
		gr.add_child(v)
	# the five elements
	var ec := card()
	var gd := int(M.get("godai", 0))
	sect(ec, "The five elements", "輪", "Clear the climb to master Earth, then one more element for each clear at a higher ascension. Each element is a badge that makes every later run stronger.")
	var seals := ""
	for i in D.GODAI.size():
		seals += ("[color=#a3201c]%s[/color] " if i < gd else "[color=#d8ccb4]%s[/color] ") % D.GODAI[i]["kj"]
	rt(ec, "[center][font_size=40]%s[/font_size][/center]" % seals.strip_edges())
	for i in D.GODAI.size():
		var e: Dictionary = D.GODAI[i]
		if i < gd:
			btn(ec, "%s  %s · %s · read again" % [e["kj"], e["t"], e["b"]], func():
				clear(true)
				ring_card(i, false)
				var bk := btn(app, "Back", collections_screen, "AltButton")
				bk.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				to_top(), "AltButton")
		else:
			lbl(ec, ("未  %s · %s · next: clear the climb at ascension %d or higher" % [e["n"], e["b"], i]) if i == gd else "未  %s · %s" % [e["n"], e["b"]], "Mute")
	# achievements
	var ac := card()
	sect(ac, "Achievements", "功", "Each pays Honour once. Some open new legendary kago for the start of a run.")
	for id in D.ACH:
		var a: Dictionary = D.ACH[id]
		var done: bool = M["ach"].has(id)
		var extra := ""
		for k in D.LOCK:
			if D.LOCK[k] == id:
				extra = " · opens %s" % D.LEGD[k]["n"]
		rt(ac, "%s [b]%s[/b] %s\n%s" % ["[color=#a3201c][b]済[/b][/color]" if done else "[color=#b9ab92]未[/color]", a["n"], mute("+%d Honour%s" % [a["h"], extra]), mute(a["d"])])
	# kago scroll
	var kc := card()
	sect(kc, "Kago scroll", "巻", "Every blessing you have found. Unfound kago stay hidden.")
	for g in D.GOD:
		var names := []
		for k in D.PK:
			if D.PK[k]["g"] == g:
				names.append(D.PK[k]["n"] if cp.has(k) else "???")
		rt(kc, "[color=%s][b]%s %s[/b][/color] %s\n%s" % [D.GOD[g]["c"], GOD_KJ.get(g, ""), D.GOD[g]["n"], mute("· " + D.GOD[g]["t"]), " · ".join(names)])
	line(kc)
	var cb := btn(kc, "See the kago combinations", func(): tiles("combos"), "AltButton")
	cb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	# armoury
	var gc := card()
	sect(gc, "Armoury", "武", "The rarest item you have found for each slot.")
	for s in D.SLOTS:
		var r := int(M["col"]["gear"].get(s, -1))
		rt(gc, "[b]%s[/b] %s" % [D.SN[s], mute(D.RN[r] if r >= 0 else "Nothing yet")])
	# bestiary
	var fc := card()
	sect(fc, "Rivals defeated", "敵")
	var fo: Dictionary = M["col"]["foe"]
	var rv := []
	for k in D.FTR:
		rv.append(D.FTR[k]["n"] if fo.has(k) else "???")
	rt(fc, " · ".join(rv))
	var bo := []
	for i in D.BOSS.size():
		bo.append(D.BOSS[i] if fo.has("b%d" % i) else "???")
	rt(fc, mute("Warlords: ") + " · ".join(bo))
	var bb2 := btn(app, "Back", back, "AltButton")
	bb2.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
