extends RefCounted
## Pictures of the duel stage in each realm, for checking the look by eye.
## Start with:  godot --path . --rendering-driver opengl3 -- --stageshots   (pictures in /tmp/stage/)

var m
var out = "/tmp/stage/"

func shot(name: String) -> void:
	await m.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = m.get_viewport().get_texture().get_image()
	img.save_png(out + name + ".png")
	print("SHOT ", name)

func wait(s: float) -> void:
	await m.get_tree().create_timer(s).timeout

## A duel stage for a realm, built the way fight() builds it, with no duel running.
func stage(st: int, calm := false) -> Control:
	seed(st * 31 + 7)
	G.M["gfx"] = "calm" if calm else "full"
	StageFX.apply_fps()
	G.new_run("Kenji", "Man", "ronin", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[1], "h": 3, "x": 0, "m": 0}, [])
	G.S["w"] = G.gen(4, "w", 40)
	G.S["w"]["f"] = 6
	for k in ["tide", "mist", "under", "ember", "blaze"]:
		G.S["pk"][k] = 1
	G.S["st"] = st
	G.S["riv"] = null
	m.tab = "q"
	m.ui()
	var f: Dictionary = G.S["riv"][0]
	m.clear(true)
	m.lbl(m.card(), "Stage %d · %s" % [st, StageFX.realm_name(StageFX.realm_of(st))], "H2")
	var sframe := PanelContainer.new()
	m.app.add_child(sframe)
	var s = m.StageBox.new()
	s.setup(G.S["lk"], G.S["cls"], m.foe_fig(f, 100, false, true, true))
	sframe.add_child(s)
	s.dress(StageFX.realm_of(st))
	m.fight_stage = s
	return s

func run(main) -> void:
	Online.url = ""
	Online.key = ""
	m = main
	DirAccess.make_dir_recursive_absolute(out)
	G.M = {"honor": 40, "best": 0, "leg": {}, "asc": 0, "ascMax": 1, "maxLvl": 1, "spd": 1}
	G._after_load()
	var names := ["dawn", "rain", "sunset", "dusk", "moon"]
	for r in 5:
		var s = stage(1 + 7 * r)
		await wait(1.2)
		if r == 1:
			s.rain_tw.kill()
			s.rain_mat.set_shader_parameter("fill", 0.9)
		await shot("%d_%s" % [r, names[r]])
		s.vm.play("attack1")
		StageFX.ink(s.ff, Color("#ffd166"), false, true, true, 6)
		StageFX.seal(s, s.ff)
		await wait(0.16)
		await shot("%d_%s_crit" % [r, names[r]])
		StageFX.ink(s.fm, Color("#ff5a4a"), true, false, false)
		await wait(0.2)
		await shot("%d_%s_foe" % [r, names[r]])
		if r == 4:
			print("MOUTH ", s.mouth(0), " ", s.mouth(1), " size ", s.size)
			await wait(1.0)
			await shot("4_moon_breath")
	var s2 = stage(9, true)
	await wait(1.2)
	s2.rain_tw.kill()
	s2.rain_mat.set_shader_parameter("fill", 0.9)
	await shot("1_rain_calm")
	# the page peeling into the fire realm
	m.tab = "q"
	m.ui()
	await wait(0.5)
	var page := StageFX.grab(m)
	var s3 = stage(15)
	await wait(0.1)
	StageFX.peel(m, page, 2, s3)
	await wait(0.4)
	await shot("peel_a")
	await wait(0.3)
	await shot("peel_b")
	await wait(0.3)
	await shot("peel_c")
	await wait(1.2)
	await shot("peel_d")
	m.menu("main")
	await wait(0.4)
	await shot("menu")
	print("STAGESHOTS DONE")
	m.get_tree().quit()

## The realistic samurai: many looks side by side, then every move on the duel stage.
func run_real(main) -> void:
	Online.url = ""
	Online.key = ""
	m = main
	DirAccess.make_dir_recursive_absolute(out)
	G.M = {"honor": 40, "best": 0, "leg": {}, "asc": 0, "ascMax": 1, "maxLvl": 1, "spd": 1}
	G._after_load()
	G.new_run("Kenji", "Man", "ronin", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[1], "h": 3, "x": 0, "m": 0}, [])
	m.tab = "q"
	m.ui()
	await wait(0.6)
	await shot("real_hall")
	var looks := [
		{"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "fh": 2},
		{"a": D.ARM[1], "c": D.ACC[1], "s": D.SKIN[1], "h": 1, "cr": 1, "fh": 4},
		{"a": D.ARM[2], "c": D.ACC[3], "s": D.SKIN[2], "h": 2, "cr": 2, "mt": 1, "fn": 1},
		{"a": D.ARM[3], "c": D.ACC[4], "s": D.SKIN[0], "h": 3, "x": 1, "fh": 6, "bs": 1},
		{"a": D.ARM[4], "c": D.ACC[2], "s": D.SKIN[1], "h": 2, "m": 1, "fn": 2, "sun": 1},
		{"a": D.ARM[5], "c": D.ACC[5], "s": D.SKIN[0], "h": 0, "mk": 4, "o": 3, "au": 1},
		{"a": D.ARM[0], "c": D.ACC[6], "s": D.SKIN[1], "h": 1, "fh": 1, "o": 2},
		{"a": D.ARM[2], "c": D.ACC[7], "s": D.SKIN[0], "h": 3, "x": 0, "mk": 3},
	]
	var page := Panel.new()
	page.size = Vector2(540, 960)
	m.add_child(page)
	var i := 0
	for l in looks:
		var v := RealView.make(l, "ronin", 110, false)
		v.position = Vector2(15 + (i % 4) * 130, 20 + int(i / 4) * 200)
		v.size = v.custom_minimum_size
		page.add_child(v)
		i += 1
	var kinds := ["sam", "arc", "cmd", "kar", "yam", "kit"]
	for k in kinds.size():
		var f := {"fid": kinds[k], "n": "Rival %d" % k, "hu": D.FHUE[k], "b": 0}
		var v: Control = m.foe_fig(f, 80, false, true, false)
		v.position = Vector2(10 + k * 88, 450)
		v.size = v.custom_minimum_size
		page.add_child(v)
	for k in 3:
		var bv := RealView.make(looks[k], "ronin", 70, true)
		bv.position = Vector2(30 + k * 100, 640)
		bv.size = bv.custom_minimum_size
		page.add_child(bv)
	var boss := RealView.make({"a": "#5a1a1a", "c": "#d9b24c", "s": D.SKIN[1], "h": 2, "cr": 2, "m": 1, "mt": 1}, "bushi", 100, false, "boss")
	boss.position = Vector2(360, 620)
	boss.size = boss.custom_minimum_size
	page.add_child(boss)
	await wait(0.8)
	await shot("real_looks")
	page.queue_free()
	# every move on the duel stage
	var s = load("res://scripts/main.gd").StageBox.new()
	var holder := Panel.new()
	holder.size = Vector2(540, 960)
	m.add_child(holder)
	var cc := VBoxContainer.new()
	cc.size = Vector2(540, 400)
	cc.position = Vector2(0, 200)
	holder.add_child(cc)
	cc.add_child(s)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.setup({"a": D.ARM[1], "c": D.ACC[1], "s": D.SKIN[1], "h": 1, "cr": 1, "fh": 4, "mt": 1}, "ronin", m.foe_fig({"fid": "kit", "n": "Kohaku", "hu": 0, "b": 0}, 100, false, true, true))
	s.dress(0)
	await wait(0.5)
	for a in ["attack1", "attack2", "attack3", "block", "hurt"]:
		s.vm.play(a)
		s.vf.play(["attack2", "attack1", "block", "attack3", "hurt"][["attack1", "attack2", "attack3", "block", "hurt"].find(a)])
		for k in 4:
			await wait(0.17)
			await shot("real_%s_%d" % [a, k])
	G.M["spd"] = 3
	s.vm.play("attack1")
	await wait(0.1)
	await shot("real_fast")
	G.M["spd"] = 1
	s.vf.play("dead")
	for k in 4:
		await wait(0.3)
		await shot("real_dead_%d" % k)
	print("REALSHOTS DONE")
	m.get_tree().quit()

## Store pictures: a few real moments of a climb at 1080x1920.  -- --stageshots --store
## Run with --resolution 1080x1920. With --clip it plays the same moments slowly, for a
## clip recorded with Godot's --write-movie.
func run_store(main, clip := false) -> void:
	m = main
	Online.url = ""
	Online.key = ""
	G.nosave = true
	DirAccess.make_dir_recursive_absolute(out)
	var pause := 2.6 if clip else 0.6
	G.M = {"honor": 40, "best": 12, "leg": {}, "asc": 0, "ascMax": 1, "maxLvl": 14, "spd": 1}
	G._after_load()
	G.M["tut"] = {"off": true}
	G.S = null
	m.hall()
	await wait(pause + 0.4)
	if not clip:
		await shot("store_0_hall")
	var look := {"a": D.ARM[1], "c": D.ACC[1], "s": D.SKIN[1], "h": 1, "cr": 1, "fh": 4, "mt": 1}
	G.new_run("Kenji", "Man", "ronin", look, [])
	G.S["lvl"] = 14
	G.S["w"] = G.gen(3, "w", 14)
	G.S["a"] = G.gen(3, "a", 14)
	G.S["gold"] = 2400.0
	while G.S["dj"].size() < D.DB.size():
		G.S["dj"].append(0)
	for i in 4:
		G.S["dj"][i] = [12, 8, 4, 1][i]
	for k in ["edge", "storm", "pyre"]:
		G.S["pk"][k] = 1
	G.S["hp"] = G.stats()["hp"]
	# a duel in the rain realm
	G.S["st"] = 9
	G.S["riv"] = G._new_riv()
	while G.S["riv"][0].get("amb", 0):
		G.S["riv"] = G._new_riv()
	m.tab = "q"
	m.ui()
	await wait(pause)
	if not clip:
		await shot("store_1_rivals")
	m.fight(0)
	if clip:
		while m.busy:
			await wait(0.2)
		await wait(1.5)
	else:
		for k in 6:
			await wait(0.35)
			await shot("store_2_duel_%d" % k)
		while m.busy:
			await wait(0.2)
	# the gods offer a kago
	G.S["hp"] = G.stats()["hp"]
	G.S["pend"] = 1
	G.S["off"] = ["plague", "venom", "pyre"]
	m.perk_pick("")
	await wait(1.4 + pause)
	if not clip:
		await shot("store_3_kago")
	var kp = m.get_node_or_null("kago_popup")
	if kp:
		kp.queue_free()
	G.S["pend"] = 0
	G.S["off"] = null
	# the dojo
	m.tab = "d"
	m.ui()
	await wait(0.3)
	m.scroll.scroll_vertical = 560
	await wait(pause)
	if not clip:
		await shot("store_4_dojo")
	# a warlord speaks before the duel
	G.S["ev"] = ""
	G.S["st"] = 21
	G.S["lvl"] = 24
	G.S["w"] = G.gen(4, "w", 24)
	G.S["a"] = G.gen(4, "a", 24)
	G.S["riv"] = G._new_riv()
	# the warlord falls in a few blows, so the clip ends on a win
	G.S["riv"][0]["hp"] = int(G.S["riv"][0]["hp"] * 0.4)
	G.S["riv"][0]["atk"] = G.S["riv"][0]["atk"] * 0.35
	G.S["hp"] = G.stats()["hp"]
	m.tab = "q"
	m.ui()
	await wait(pause)
	m.fight(0)
	if clip:
		while m.busy:
			await wait(0.2)
		await wait(1.2)
		# open the warlord's chest
		var stg = m.app.find_child("chest_stage", true, false)
		if stg:
			var gp: Vector2 = m.get_viewport().get_final_transform() * (stg.get_global_rect().get_center())
			for down in [true, false]:
				var me := InputEventMouseButton.new()
				me.pressed = down
				me.button_index = MOUSE_BUTTON_LEFT
				me.position = gp
				me.global_position = gp
				Input.parse_input_event(me)
				await wait(0.1)
			await wait(4.0)
	else:
		for k in 4:
			await wait(0.5)
			await shot("store_5_boss_%d" % k)
		while m.busy:
			await wait(0.2)
	print("STORESHOTS DONE")
	m.get_tree().quit()

## The monk's guidance on a first climb, screen by screen.  -- --stageshots --guide
func run_guide(main) -> void:
	m = main
	Online.url = ""
	Online.key = ""
	G.nosave = true
	DirAccess.make_dir_recursive_absolute(out)
	await wait(0.3)
	G.S = null
	G.M = {"honor": 0, "best": 0, "leg": {}, "asc": 0, "ascMax": 0, "maxLvl": 1, "spd": 1}
	G._after_load()
	G.guide_start()
	m.hall()
	m.menu("intro")
	await wait(0.4)
	await shot("g01_intro")
	m.get_node("menu").queue_free()
	m.create_screen()
	await wait(0.3)
	await shot("g02_create")
	m.legend_screen("Kenji", "Man", "ronin", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[1], "h": 0, "x": 1, "m": 0})
	await wait(1.2)
	await shot("g03_kago_start")
	m.get_node("kago_popup").queue_free()
	G.new_run("Kenji", "Man", "ronin", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[1], "h": 0, "x": 1, "m": 0}, ["typhoon"] if D.LEGD.has("typhoon") else [D.LEGD.keys()[0]])
	m.tab = "q"
	m.ui()
	await wait(0.3)
	await shot("g04_pick")
	G.guide_seen("pick")
	G.S["wins"] = 1
	G.S["st"] = 2
	G.S["riv"] = null
	G.S["hp"] = int(G.stats()["hp"] * 0.4)
	m.ui()
	await wait(0.3)
	await shot("g05_rest")
	G.guide_seen("rest")
	G.S["hp"] = G.stats()["hp"]
	G.S["gold"] = 400.0
	m.ui()
	await wait(0.3)
	await shot("g06_dojo_nudge")
	m.tab = "d"
	m.ui()
	await wait(0.3)
	await shot("g07_dojo")
	m.tab = "q"
	G.S["gold"] = 400.0
	m.ui()
	await wait(0.3)
	await shot("g08_shop_nudge")
	m.tab = "s"
	m.ui()
	await wait(0.3)
	await shot("g09_shop")
	G.S["inv"].append(G.gen(2, "w", 3))
	m.tab = "g"
	m.ui()
	await wait(0.3)
	await shot("g10_gear")
	G.S["st"] = 7
	G.S["riv"] = null
	m.tab = "q"
	m.ui()
	await wait(0.3)
	await shot("g11_boss")
	G.guide_seen("boss")
	G.S["st"] = 8
	G.S["wins"] = 5
	G.S["riv"] = null
	m.ui()
	await wait(0.3)
	await shot("g12_auto")
	var f: Dictionary = G.S["riv"][0]
	m.end_run(false, "Test fall.", f)
	await wait(4.0)
	await shot("g13_fall")
	m.hall()
	await wait(0.3)
	await shot("g14_legacy")
	m.kago_popup(["tide", "mist", "ember"], func(_k): pass, "The gods grant a blessing", "Level 2 · choose one kago", false)
	await wait(0.6)
	await shot("g15_kago_level")
	m.get_node("kago_popup").queue_free()
	m.daily_screen()
	await wait(0.4)
	await shot("g16_daily")
	m.create_screen(true)
	await wait(0.3)
	await shot("g17_daily_create")
	m.menu("privacy")
	await wait(0.3)
	await shot("g18_privacy")
	m.menu("main")
	await wait(0.3)
	await shot("g19_menu")
	m.menu("home")
	await wait(0.3)
	await shot("g21_home")
	m.menu("privacy")
	await wait(0.3)
	await shot("g22_privacy2")
	m.menu("main")
	await wait(0.3)
	# a board that can't be reached: nothing listens on this port
	if m.get_node_or_null("menu"):
		m.get_node("menu").queue_free()
	Online.url = "http://127.0.0.1:9"
	Online.key = "sb_publishable_test"
	m.daily_screen()
	await wait(3.0)
	await shot("g20_board_unreachable")
	Online.url = ""
	print("GUIDESHOTS DONE")
	m.get_tree().quit()
