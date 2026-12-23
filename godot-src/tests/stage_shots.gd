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

## The realistic test duel: guard, a strike landing, each time of day, and the end.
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
	await wait(0.4)
	m.menu("main")
	await wait(0.4)
	await shot("real_menu")
	var d := RealDuel.new(m)
	m.add_child(d)
	await wait(0.6)
	await shot("real_0")
	seed(3)
	d._turn()
	await wait(0.31)
	await shot("real_raise")
	await wait(0.12)
	await shot("real_hit")
	await wait(1.6)
	await shot("real_answer")
	for r in [1, 2, 3, 4]:
		d._dress(r)
		await wait(0.5)
		await shot("real_%d" % r)
	d._dress(0)
	for k in 8:
		if d.over:
			break
		await d._turn()
	await wait(0.5)
	await shot("real_end")
	print("REALSHOTS DONE")
	m.get_tree().quit()
