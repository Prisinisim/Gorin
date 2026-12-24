extends RefCounted
## Runs through every screen, plays fights and a chest, and saves screenshots.
## Start with:  godot --path . -- --selftest

var m
var out = "/tmp/shots/"
var n = 0
var errs: Array = []

func shot(name: String) -> void:
	print("shot wait ", name)
	await m.get_tree().process_frame
	await m.get_tree().process_frame
	print("shot frames ok")
	await RenderingServer.frame_post_draw
	n += 1
	var img: Image = m.get_viewport().get_texture().get_image()
	img.save_png(out + "%02d_%s.png" % [n, name])
	print("SHOT ", name)

func find_btn(node: Node, text: String) -> Button:
	for c in node.get_children():
		if c is Button and c.visible and (c.text == text or c.text.begins_with(text)):
			return c
		var r = find_btn(c, text)
		if r:
			return r
	return null

func press(text: String) -> bool:
	var b = find_btn(m.app, text)
	if b == null:
		errs.append("no button: " + text)
		print("NO BUTTON ", text)
		return false
	b.pressed.emit()
	return true

func wait(s: float) -> void:
	await m.get_tree().create_timer(s).timeout

func run(main) -> void:
	Online.url = ""   # never post test scores to the real boards
	Online.key = ""
	m = main
	print("SELFTEST START")
	DirAccess.make_dir_recursive_absolute(out)
	var w = m.get_window()
	pass
	await wait(0.3)
	G.S = null
	G.M = {"honor": 40, "best": 0, "leg": {}, "asc": 0, "ascMax": 1, "maxLvl": 1, "spd": 3}
	G._after_load()
	print("before hall")
	m.hall()
	print("after hall")
	await shot("hall")
	m.create_screen()
	await shot("create")
	print("PREVIEW create ", m.pin_view != null, " at top ", m.scroll.scroll_vertical, " y ", m.pin_view.position.y)
	m.scroll.scroll_vertical = 900
	await wait(0.3)
	m._pin()
	print("PINNED y ", m.pin_view.position.y, " scroll ", m.scroll.scroll_vertical)
	await shot("create_scrolled")
	press("Begin the climb")
	await wait(1.4)
	await shot("legend_none")
	var kp = m.get_node_or_null("kago_popup")
	var panels = kp.find_children("*", "PanelContainer", true, false) if kp else []
	print("LEGEND offer shown ", panels.size())
	if panels.size() != 3: errs.append("legend offer is not 3")
	if panels.size():
		var ev := InputEventScreenTouch.new()
		ev.pressed = true
		ev.index = 0
		ev.position = panels[1].get_global_transform_with_canvas().origin + panels[1].size * panels[1].get_global_transform_with_canvas().get_scale() / 2
		Input.parse_input_event(ev)
		await wait(0.05)
		var ev2 := InputEventScreenTouch.new()
		ev2.pressed = false
		ev2.index = 0
		ev2.position = ev.position
		Input.parse_input_event(ev2)
		await wait(0.3)
		await shot("legend_two")
		await wait(1.2)
	if G.S == null or G.S["lp"].size() != 1: errs.append("legend pick did not start a run with one kago")
	print("LP ", G.S["lp"], " PK ", G.S["pk"], " lpm ", G.lpm())
	await wait(0.2)
	print("TOP quest ", m.scroll.scroll_vertical)
	m.ui()
	await shot("quest")
	m.scroll.scroll_vertical = 400
	await wait(0.1)
	press("Dojo")
	await wait(0.2)
	print("TOP dojo ", m.scroll.scroll_vertical, " tap ", G.tap_gold(), " next ", G.tap_at(int(G.S["tl"]) + 1))
	await shot("dojo")
	# the Clicker Heroes style dojo: buy 10 levels of the first two students and check the price and income
	var dg0: float = G.S["gold"]
	G.S["gold"] = 5000.0
	var dc10: float = G.dcost(0, 10)
	var dwant10: float = ceilf(15.0 * (pow(1.07, 10) - 1) / 0.07)
	if absf(dc10 - dwant10) > 1.0: errs.append("dojo x10 price %s, want %s" % [dc10, dwant10])
	m._dj_buy = 10
	m.ui()
	await wait(0.2)
	var djb0 = m.app.find_child("dj_0", true, false)
	if djb0 == null: errs.append("no dojo hire button")
	else: djb0.pressed.emit()
	await wait(0.2)
	if G.djn(0) != 10: errs.append("dojo buy x10 gave %d" % G.djn(0))
	var djb1 = m.app.find_child("dj_1", true, false)
	if djb1 == null: errs.append("second student did not appear")
	else: djb1.pressed.emit()
	await wait(0.2)
	var dwg: float = 0.06 * 10 * 2 + 0.264 * 10 * 2
	print("DOJO levels ", G.S["dj"], " gps ", G.gps(), " base ", dwg, " dmul10 ", G.dmul(10), " dmul200 ", G.dmul(200), " next ", G.dnext(176), " ", G.dnext(200))
	if G.dmul(10) != 2.0 or G.dmul(200) != 1024.0 or G.dnext(176) != 200 or G.dnext(200) != 225: errs.append("dojo milestones wrong")
	m.scroll.scroll_vertical = 600
	await wait(0.2)
	await shot("dojo_students")
	# kindred kago: three kago from one god make each stronger; one from each of three gods doesn't
	var pk0: Dictionary = G.S["pk"].duplicate()
	G.S["pk"] = {"edge": 1, "draw": 1, "breaker": 1}
	var kn3: float = G.kin("edge")
	G.S["pk"] = {"edge": 1, "thun": 1, "wind": 1}
	var kn1: float = G.kin("edge")
	var op: Array = G.opens("eagle")
	G.S["pk"] = {"edge": 1, "draw": 1}
	var op2: Array = G.opens("eagle")
	G.S["pk"] = {"edge": 1, "thun": 1, "tempest": 1}
	var knl: float = G.kin("thun")
	G.S["pk"] = pk0
	print("KINDRED one god ", kn3, " three gods ", kn1, " with legendary ", knl, " opens ", op, op2)
	if not (absf(kn3 - 1.3) < 0.001 and kn1 == 1.0 and absf(knl - 1.1) < 0.001): errs.append("kindred wrong %s %s %s" % [kn3, kn1, knl])
	if op.size() != 0 or op2.size() != 1: errs.append("opens wrong: %s %s" % [op, op2])
	m._dj_buy = 1
	G.S["dj"] = []
	G.S["gold"] = dg0
	m.ui()
	await wait(0.1)
	press("Train")
	print("TAP gold ", G.S["gold"])
	m.tab = "s"; G.S["gold"] = 50000.0; m.ui()
	await shot("shop")
	m.tab = "h"; m.ui()
	await shot("hero")
	m.customize_screen()
	await shot("customize")
	press("Horned war hat")
	press("Long")
	m.scroll.scroll_vertical = 700
	await wait(0.3)
	print("PREVIEW look h ", G.S["lk"]["h"], " shown ", m.pin_view.vm.look["h"], " y ", m.pin_view.position.y)
	await shot("customize_after")
	G.S["g"] = "Man"; G.S["lk"]["fh"] = 5; G.S["lk"]["mk"] = 0
	m.customize_screen()
	await wait(0.3)
	await shot("cust_man")
	G.S["g"] = "Woman"; G.S["lk"]["fh"] = 0; G.S["lk"]["mk"] = 3
	m.customize_screen()
	await wait(0.3)
	await shot("cust_woman")
	press("White powder and red lips")
	await wait(0.3)
	print("FACE mk ", G.S["lk"]["mk"])
	await shot("cust_woman_powder")
	# a road event and an ambush
	G.S["ev"] = "monk"; m.tab = "q"; m.ui()
	await shot("event")
	press(D.EV["monk"]["o"][0])
	await shot("event_after")
	G.S["ev"] = ""
	G.S["st"] = 6
	var f = G.mk(6, false, 1.0)
	f["amb"] = 1
	f["tag"] = "Ambush"
	G.S["riv"] = [f]
	m.ui()
	await wait(0.75)
	await shot("ambush_popup")
	await wait(1.8)
	await shot("ambush")
	print("AMBUSH popup gone ", m.get_node_or_null("ambush_popup") == null)
	m.ui()
	await wait(0.4)
	print("AMBUSH popup again ", m.get_node_or_null("ambush_popup") != null)
	# fights
	G.S["lvl"] = 12
	G.S["w"] = G.gen(3, "w", 12)
	G.S["a"] = G.gen(3, "a", 12)
	G.S["hp"] = G.stats()["hp"]
	G.S["riv"] = null
	G.S["st"] = 4
	m.ui()
	print("RIVALS st4 ", G.S["riv"].map(func(x): return str(x.get("fid", "-")) + "/" + str(x.get("hu", 0))))
	m.fight(0)
	await wait(1.4)
	print("PIXEL FOE ", m.fight_stage.vf is SpriteView)
	await shot("fight")
	while m.busy:
		await wait(0.2)
	await wait(0.3)
	await shot("after_fight")
	if G.S != null and G.S["pend"] > 0:
		await wait(1.3)
		await shot("perk_pick")
		var pend0 = G.S["pend"]
		var kp2 = m.get_node_or_null("kago_popup")
		var pp = kp2.find_children("*", "PanelContainer", true, false) if kp2 else []
		print("PERK popup panels ", pp.size())
		if pp.is_empty(): errs.append("level-up kago pop-up missing")
		else:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = true
			ev.position = pp[0].get_global_transform_with_canvas().origin + pp[0].size * pp[0].get_global_transform_with_canvas().get_scale() / 2
			Input.parse_input_event(ev)
			var ev2 := ev.duplicate()
			ev2.pressed = false
			Input.parse_input_event(ev2)
			await wait(1.4)
			print("PERK picked pend ", pend0, " -> ", G.S["pend"])
			if G.S["pend"] != pend0 - 1: errs.append("level-up kago tap did not take")
	# chest
	if G.S != null:
		G.S["gold"] = 500000.0
		G.S["st"] = 20
		m.buy(2)
		await wait(0.3)
		await shot("chest_closed")
		# a phone tap: the browser sends a touch and then a copied mouse click at the same spot
		var stg: Control = m.app.find_child("chest_stage", true, false)
		var gp: Vector2 = m.get_viewport().get_final_transform() * (stg.get_global_rect().get_center())
		# let go of anything an earlier test left pressed
		var r0 := InputEventMouseButton.new(); r0.pressed = false; r0.button_index = MOUSE_BUTTON_LEFT; r0.position = Vector2(5, 5); r0.global_position = Vector2(5, 5)
		Input.parse_input_event(r0)
		for ti in 3:
			var t0 := InputEventScreenTouch.new(); t0.pressed = false; t0.index = ti; t0.position = Vector2(5, 5)
			Input.parse_input_event(t0)
		await wait(0.1)
		var te := InputEventScreenTouch.new(); te.pressed = true; te.position = gp
		Input.parse_input_event(te)
		var me := InputEventMouseButton.new(); me.pressed = true; me.button_index = MOUSE_BUTTON_LEFT; me.position = gp; me.global_position = gp
		Input.parse_input_event(me)
		await wait(0.1)
		var me2 := InputEventMouseButton.new(); me2.pressed = false; me2.button_index = MOUSE_BUTTON_LEFT; me2.position = gp; me2.global_position = gp
		Input.parse_input_event(me2)
		var te2 := InputEventScreenTouch.new(); te2.pressed = false; te2.position = gp
		Input.parse_input_event(te2)
		await wait(0.55)
		await shot("chest_corners")
		await wait(0.45)
		print("CHEST tapped ", m.chest_tapped, " not skipped ", m._qk > 0.0)
		if not m.chest_tapped or m._qk <= 0.0:
			errs.append("phone tap skipped the chest reels")
		await shot("chest_open")
		await wait(1.6)
		await shot("chest_slowing")
		await wait(6.0)
		await shot("chest_done")
		press("Collect")
		var inv0 = G.S["inv"].size()
		var g0 = G.S["gold"]
		m.buy(2, 10)
		await wait(0.3)
		print("MULTI cost ", g0 - G.S["gold"], " = 10 x ", G.cprice(2), " items +", G.S["inv"].size() - inv0)
		m.chest_tapped = true
		await wait(7.5)
		await shot("chest_multi")
		m.scroll.scroll_vertical = 700
		await wait(0.3)
		await shot("chest_multi_list")
		press("Collect")
		m.tab = "g"; m.ui()
		await shot("gear")
		var w0 = G.ipw(G.S["w"])
		press("Equip best")
		print("EQUIP BEST weapon ", w0, " -> ", G.ipw(G.S["w"]))
		var iv1 = G.S["inv"].size()
		press("Sell weaker")
		print("SELL WEAKER inv ", iv1, " -> ", G.S["inv"].size())
		m._word("w:pierce")
		await wait(0.2)
		await shot("word_tip")
		print("WORD tip ", m.get_node_or_null("word") != null)
		if m.get_node_or_null("word"):
			m.get_node("word").free()
		# new gear slots, forge and reforge
		var by = {}
		for it in G.S["inv"]:
			by[it["s"]] = by.get(it["s"], 0) + 1
		print("INV BY SLOT ", by)
		G.S["inv"].append(G.gen(4, "k", G.S["lvl"]))
		G.S["inv"].append(G.gen(5, "o", G.S["lvl"]))
		var st0 = G.stats()
		m.gf = "k"; m.ui()
		press("Equip")
		m.gf = "o"; m.ui()
		press("Equip")
		m.gf = "all"; m.ui()
		print("EQUIP k ", G.S.get("k") != null, " o ", G.S.get("o") != null, " stats ", st0, " -> ", G.stats(), " goldmult ", G.gold_mult())
		var a0 = G.stats()["atk"]
		press("Forge +1")
		print("FORGE f ", G.S["w"].get("f", 0), " atk ", a0, " -> ", G.stats()["atk"])
		await shot("gear_slots")
		m.reforge_screen("o")
		await shot("reforge")
		press("Keep the new one")
		print("REFORGE rf ", G.S["o"].get("rf", 0))
		# scouts and bribes
		G.S["st"] = 9
		G.S["ev"] = ""
		G.S["riv"] = [G.mk(9, false, 0.9), G.mk(9, false, 1.0), G.mk(9, false, 1.15)]
		m.tab = "q"; m.ui()
		var n0 = G.S["riv"][0]["n"] + G.S["riv"][1]["n"]
		press("Send scouts")
		var hp0 = G.S["riv"][1]["hp"]
		var bb = []
		for b in m.app.find_children("*", "Button", true, false):
			if b.text.begins_with("Bribe"):
				bb.append(b)
		print("SCOUT changed ", n0 != G.S["riv"][0]["n"] + G.S["riv"][1]["n"], " BRIBE buttons outside ambush ", bb.size())
		await shot("quest_bribe")
		var fa = G.mk(9, false, 1.0)
		fa["amb"] = 1
		fa["tag"] = "Ambush"
		G.S["riv"] = [fa]
		m.ui()
		var ha = G.S["riv"][0]["hp"]
		var bamb = []
		for b in m.app.find_children("*", "Button", true, false):
			if b.text.begins_with("Bribe"):
				bamb.append(b)
		print("BRIBE in ambush ", bamb.size())
		if bamb.size():
			bamb[0].pressed.emit()
		print("BRIBE ambush hp ", ha, " -> ", G.S["riv"][0]["hp"])
		await shot("ambush_pay")
		press("Pay them off")
		print("PAID stage ", G.S["st"])
		# temple and merchant
		m.tab = "s"; m.ui()
		var h0 = G.M["honor"]
		press("+")
		print("TEMPLE honor ", h0, " -> ", G.M["honor"])
		await shot("temple")
		G.S["ev"] = "merchant"
		G.S["mi"] = null
		m.tab = "q"; m.ui()
		await shot("merchant")
		var ni = G.S["inv"].size()
		press("Buy it")
		print("MERCHANT inv ", ni, " -> ", G.S["inv"].size(), " mi ", G.S.get("mi"))
		G.S["ev"] = ""
		# retainers
		G.S["gold"] = 1e7
		G.S["pend"] = 0
		m.tab = "r"; m.ui()
		var hb = []
		for b in m.app.find_children("*", "Button", true, false):
			if b.text.begins_with("Hire"):
				hb.append(b)
		hb[3].pressed.emit()
		var hb2 = []
		for b in m.app.find_children("*", "Button", true, false):
			if b.text.begins_with("Hire"):
				hb2.append(b)
		hb2[1].pressed.emit()
		press("Train")
		print("RETAINERS rt ", G.S.get("rt"), " n ", G.rt_n(), " hire disabled ", find_btn(m.app, "Hire").disabled)
		await shot("retainers")
		G.S["rt"] = {"yar": 5, "wak": 3, "kag": 2, "soh": 3, "shi": 3, "chu": 3}
		print("RT values yar ", G.rt_v("yar"), " shiS ", G.rt_v("shiS"), " chuG ", G.rt_v("chuG"))
		G.S["rt"] = {"yar": 5, "kag": 2}
		G.S["kgu"] = 0
		var fk = G.mk(G.S["st"], false, 0.6)
		fk["amb"] = 1
		G.S["riv"] = [fk]
		G.S["hp"] = 1
		m.tab = "q"; m.ui()
		m.fight(0)
		await wait(1.6)
		await shot("retainer_fight")
		var t0 = 0.0
		while m.busy and t0 < 30.0:
			await wait(0.2)
			t0 += 0.2
		print("KAGEMUSHA kgu ", G.S.get("kgu") if G.S else "dead", " alive ", G.S != null)
		if G.S != null:
			G.S["pend"] = 0
			m.tab = "r"; m.ui()
			await shot("retainers_used")
	# boss fight
	if G.S != null:
		G.S["st"] = 7
		G.S["riv"] = null
		G.S["pend"] = 0
		G.S["hp"] = G.stats()["hp"]
		m.tab = "q"; m.ui()
		await shot("boss_card")
		print("BOSS ", G.S["riv"][0]["n"], " / ", G.S["riv"][0].get("ti", "?"), " bi ", G.S["riv"][0].get("bi", -1))
		m.fight(0)
		await wait(1.5)
		print("TALK BOX ", m.fight_stage.find_child("talk", true, false) != null)
		await shot("boss_fight")
		while m.busy:
			await wait(0.2)
		await wait(1.0)
		await shot("after_boss")
		if m.chest_tapped == false and find_btn(m.app, "Collect") == null:
			pass
	# death
	if G.S == null:
		G.new_run("Tester", "Man", "bushi", {"a": D.ARM[2], "c": D.ACC[1], "s": D.SKIN[1], "h": 1, "x": 0, "m": 0})
	G.S["st"] = 30
	G.S["riv"] = null
	G.S["pend"] = 0
	G.S["ev"] = ""
	m.tab = "q"; m.ui()
	await shot("quest_yokai")
	print("RIVALS st30 ", G.S["riv"].map(func(x): return x["n"] + " " + str(x.get("fid", "-"))))
	m.fight(0)
	await wait(1.2)
	await shot("fight_yokai")
	while m.busy:
		await wait(0.2)
	await wait(3.2)
	await shot("death")
	# victory
	G.new_run("Hana", "Woman", "merchant", {"a": D.ARM[1], "c": D.ACC[2], "s": D.SKIN[0], "h": 3, "x": 1, "m": 0})
	m.end_run(true, "The last warlord falls.")
	await shot("victory")
	# every element kago at once, in a real fight
	G.new_run("Elem", "Man", "bushi", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "x": 1, "m": 0}, [])
	G.S["lvl"] = 12
	G.S["w"] = G.gen(3, "w", 12)
	G.S["a"] = G.gen(3, "a", 12)
	for k in ["venom", "rot", "miasma", "tide", "mist", "under", "ember", "blaze", "kindle", "stone", "quake", "boulder", "gale",
			"plague", "moontide", "pyre", "mountain", "cyclone", "scales", "second", "edge", "vigor", "eagle", "wind"]:
		G.S["pk"][k] = D.PK[k]["m"] if D.PK.has(k) else 1
	G.S["hp"] = G.stats()["hp"]
	G.S["riv"] = null
	G.S["st"] = 7
	m.tab = "q"
	m.ui()
	m.fight(0)
	await wait(3.0)
	await shot("fight_elements")
	while m.busy:
		await wait(0.2)
	await wait(0.3)
	print("ELEMENTS fight done, hp ", G.S["hp"] if G.S else -1)
	if G.S != null:
		m.tab = "h"; m.ui()
		await wait(0.3)
		m.scroll.scroll_vertical = 2400
		await wait(0.3)
		await shot("kago_cards")
		G.S["pend"] = 1
		G.S["off"] = ["plague", "venom", "pyre"]
		m.perk_pick("")
		await wait(1.3)
		await shot("kago_pick")
		# a plain kago that completes a legendary with one you carry glows brighter
		G.S["pk"]["edge"] = 1
		G.S["pk"].erase("blood")
		G.S["pend"] = 1
		G.S["off"] = ["blood", "storm", "wind"]
		print("LINK opens ", G.opens("blood"), " links edge ", G.links("edge"))
		if G.opens("blood").is_empty():
			errs.append("kago link")
		m.perk_pick("")
		await wait(1.3)
		await shot("kago_link")
		G.S["pend"] = 0
		G.S["off"] = null
	m.create_screen()
	await wait(0.4)
	await shot("create_again")
	var nmle = m.app.find_children("*", "LineEdit", true, false)
	print("KEEP character name ", nmle[0].text if nmle.size() else "?", " me ", G.M.get("me"))
	# rules self-check: many stages of rival generation and events
	G.new_run("Sim", "Woman", "ronin", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "x": 1, "m": 0}, ["garrison"])
	var amb = 0
	var evs = 0
	var boss = 0
	for i in 300:
		G.S["st"] = 1 + i % 35
		G.S["riv"] = null
		G.S["ev"] = ""
		var r = G.new_riv()
		if r[0].get("amb", 0):
			amb += 1
		if r[0]["b"]:
			boss += 1
		if str(G.S.get("ev", "")) != "":
			evs += 1
			var k: String = G.S["ev"]
			for o in D.EV[k]["o"].size():
				G.S["ev"] = k
				G.S["gold"] = 1e6
				G.ev_pick(o)
	print("SIM ambush ", amb, " events ", evs, " boss ", boss, " gold ", G.S["gold"] if G.S else -1)
	await endgame()
	print("SELFTEST DONE errors: ", errs)
	m.get_tree().quit()

## Curses, the endless climb, collections, the daily shrine, save slots and backup codes.
func endgame() -> void:
	# curses: one rank of every curse changes the numbers they should
	G.M["cu"] = {}
	G.new_run("Cur", "Man", "bushi", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "x": 0, "m": 0}, ["garrison"])
	seed(7)
	var f0 = G.mk(10, false, 1.0)
	var c0 = G.stats()["crit"]
	var g0 = G.gold_mult()
	G.M["cu"] = {"hp": 3, "atk": 2, "gold": 2, "amb": 1, "rest": 1, "forge": 1, "kago": 1, "crit": 1, "boss": 1}
	# curses are the endgame: closed until every ascension is cleared
	G.M["asc7"] = 0
	G.new_run("Cur", "Man", "bushi", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "x": 0, "m": 0}, ["garrison"])
	if G.heat_of(G.S["cu"]) != 0: errs.append("curses open before every ascension is cleared")
	G.M["asc7"] = 1
	G.new_run("Cur", "Man", "bushi", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "x": 0, "m": 0}, ["garrison"])
	print("HEAT max ", G.heat_max())
	seed(7)
	var f1 = G.mk(10, false, 1.0)
	print("CURSE hp ", f0["hp"], " -> ", f1["hp"], " atk ", f0["atk"], " -> ", f1["atk"], " crit ", c0, " -> ", G.stats()["crit"], " gold ", g0, " -> ", G.gold_mult(), " offers ", G.offers().size(), " heat ", G.heat_of(G.S["cu"]))
	if G.offers().size() != 2 or f1["hp"] <= f0["hp"]:
		errs.append("curses")
	m.ui()
	await wait(0.3)
	await shot("curse_run")
	# the dojo stays after a fall at the same ascension and starts over on a new one
	G.M["cu"] = {}
	G.new_run("Dj", "Man", "bushi", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "x": 0, "m": 0}, ["garrison"])
	G.S["dj"] = [7]
	G.end_run(false)
	G.new_run("Dj", "Man", "bushi", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "x": 0, "m": 0}, ["garrison"])
	var kept: int = G.S["dj"][0]
	G.end_run(false)
	var a0 = G.M["asc"]
	G.M["asc"] = a0 + 1
	G.new_run("Dj", "Man", "bushi", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "x": 0, "m": 0}, ["garrison"])
	var fresh: int = G.S["dj"][0] if G.S["dj"].size() > 0 else 0
	G.M["asc"] = a0
	print("DOJO kept ", kept, " new ascension ", fresh)
	if kept != 7 or fresh != 0: errs.append("dojo carry-over")
	# auto fight: pick a kind of rival and the next duel starts by itself
	G.M["cu"] = {}
	G.new_run("Auto", "Man", "bushi", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "x": 0, "m": 0}, ["garrison"])
	G.S["st"] = 3
	G.S["ev"] = ""
	G.S["riv"] = null
	m.tab = "q"
	m.ui()
	await wait(0.3)
	var ab = m.app.find_child("auto_fair", true, false)
	if ab == null:
		errs.append("no auto fight buttons")
	else:
		await shot("auto_row")
		var st0 = G.S["st"]
		ab.pressed.emit()
		for i in 40:
			await wait(0.25)
			if m.busy:
				break
		print("AUTO busy ", m.busy, " tag ", m.auto_tag)
		if not m.busy:
			errs.append("auto fight did not start a duel")
		else:
			await wait(0.6)
			await shot("auto_fight")
		m.auto_tag = ""
		m._auto_gen += 1
		for i in 120:
			if not m.busy:
				break
			await wait(0.25)
	G.M["cu"] = {"hp": 1, "gold": 1}
	G.S = null
	m.hall()
	await wait(0.3)
	m.scroll.scroll_vertical = 99999
	await wait(0.3)
	await shot("hall_curses")
	# the endless climb: past stage 35, warlords come round again
	G.new_run("End", "Woman", "ronin", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "x": 1, "m": 0}, ["garrison"])
	G.S["st"] = 36
	m.shogun_choice("[b]Victory.[/b] The last warlord falls.")
	await wait(0.4)
	await shot("shogun_choice")
	var eb = m.app.find_child("endless", true, false)
	if eb:
		eb.pressed.emit()
	else:
		errs.append("no endless button")
	await wait(0.4)
	G.S["st"] = 42
	G.S["riv"] = null
	var bz = G.new_riv()
	print("ENDLESS boss ", bz[0]["n"], " / ", bz[0].get("ti", ""), " hp ", bz[0]["hp"])
	m.ui()
	await wait(0.3)
	await shot("endless_run")
	G.S["st"] = 51
	var dp0 = G.M["deep"]
	var r = G.end_run(false)
	print("ENDLESS end deep ", dp0, " -> ", G.M["deep"], " ex ", r["ex"])
	if G.M["deep"] != 50:
		errs.append("deep")
	# daily shrine: the same rivals for the same date and stage
	G.new_run("Day", "Woman", "ronin", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "x": 1, "m": 0}, ["garrison"], true)
	G.S["st"] = 5
	var d1 = G.new_riv()
	var d2 = G.new_riv()
	var same = d1.size() == d2.size() and d1[0]["n"] == d2[0]["n"] and d1[0]["hp"] == d2[0]["hp"]
	print("DAILY same rivals ", same, " asc ", G.S["asc"], " cu ", G.S["cu"])
	if not same:
		errs.append("daily seed")
	# first-climb easing: a brand-new save gets softer stage 1 to 6 rivals, but never on the
	# daily shrine, whose rivals must match every other player's
	var best0 = G.M["best"]
	var asc0 = G.M["asc"]
	G.M["best"] = 0
	G.M["asc"] = 0
	var dlk := {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "x": 1, "m": 0}
	G.new_run("Day", "Woman", "ronin", dlk, ["garrison"], true)
	G.S["st"] = 3
	var dn = G.new_riv()
	G.M["best"] = 30
	G.new_run("Day", "Woman", "ronin", dlk, ["garrison"], true)
	G.S["st"] = 3
	var dv = G.new_riv()
	G.M["best"] = 0
	G.new_run("New", "Woman", "ronin", dlk, ["garrison"])
	var new_flag = G.S.get("new", 0)
	seed(7)
	var soft = G.mk(3, false, 1.0)["hp"]
	G.M["best"] = 30
	G.new_run("Old", "Woman", "ronin", dlk, ["garrison"])
	var vet_flag = G.S.get("new", 0)
	seed(7)
	var hard = G.mk(3, false, 1.0)["hp"]
	randomize()
	print("EASE daily new ", dn[0]["hp"], " daily veteran ", dv[0]["hp"], " new run ", new_flag, " ", soft, " veteran run ", vet_flag, " ", hard)
	if dn[0]["hp"] != dv[0]["hp"] or new_flag != 1 or vet_flag != 0 or soft >= hard:
		errs.append("first climb ease")
	G.M["best"] = best0
	G.M["asc"] = asc0
	G.new_run("Day", "Woman", "ronin", dlk, ["garrison"], true)
	G.M["daily"].erase(G.today())
	G.S["st"] = 9
	G.end_run(false)
	print("DAILY saved ", G.M["daily"].get(G.today()))
	m.daily_screen()
	await wait(0.3)
	await shot("daily")
	# the shared boards, against a stand-in for the online service
	Online.url = "http://127.0.0.1:8765"
	Online.key = "sb_publishable_test"
	print("ONLINE pending ", G.daily_pending())
	m.daily_screen()
	await wait(2.5)
	await shot("daily_online")
	print("ONLINE pending after ", G.daily_pending())
	if not G.daily_pending().is_empty():
		errs.append("daily post")
	# the return counter: one visit a day, none when Count my visits is off
	G.M["vday"] = ""
	G.M["fd"] = ""
	G.M["novisit"] = true
	m._visit()
	await wait(1.0)
	var off_ok: bool = str(G.M.get("vday", "")) == ""
	G.M["novisit"] = false
	m._visit()
	await wait(1.5)
	print("VISIT off ", off_ok, " sent ", G.M.get("vday"), " began ", G.M.get("fd"))
	if not off_ok or str(G.M.get("vday", "")) != G.today() or str(G.M.get("fd", "")) != G.today():
		errs.append("visit counter")
	G.M["vday"] = ""
	m._visit()
	await wait(1.5)
	if str(G.M.get("vday", "")) != G.today():
		errs.append("second visit not taken as sent")
	Online.url = ""
	Online.key = ""
	# collections and achievements
	print("ACH ", G.M["ach"].keys())
	m.collections_screen()
	await wait(0.3)
	await shot("collections")
	m.scroll.scroll_vertical = 1600
	await wait(0.3)
	await shot("collections_kago")
	# kago combinations: found ones lit, the rest grey stones
	m.menu("main")
	await wait(0.6)
	await shot("menu_links")
	for pg in ["combos", "ach", "kago", "godai"]:
		var lk = m.get_node("menu").find_child("link_" + pg, true, false)
		if lk == null:
			errs.append("no link to " + pg)
			continue
		lk.pressed.emit()
		await wait(0.6)
		await shot("tiles_" + pg)
		var want: int = {"combos": D.LEGD.size(), "ach": D.ACH.size(), "kago": D.PK.size(), "godai": D.GODAI.size()}[pg]
		if m.get_node("tiles").find_children("slab_*", "", true, false).size() != want:
			errs.append(pg + " pop-up is missing slabs")
		m.get_node("tiles").find_child("x", true, false).pressed.emit()
		await wait(0.2)
		if m.get_node_or_null("tiles") != null:
			errs.append("red button did not close " + pg)
	m.get_node("menu").queue_free()
	await wait(0.1)
	# menus
	for pg in ["intro", "howto", "saves", "backup"]:
		m.menu(pg)
		await wait(0.6)
		await shot("menu_" + pg)
	m.menu("howto", 4)
	await wait(0.6)
	await shot("menu_howto_last")
	var mn = m.get_node_or_null("menu")
	if mn:
		mn.queue_free()
		mn.name = "menu_gone"
	# backup code round trip
	G.new_run("Bak", "Woman", "ronin", {"a": D.ARM[0], "c": D.ACC[0], "s": D.SKIN[0], "h": 0, "x": 1, "m": 0}, ["garrison"])
	G.S["gold"] = 1234.5
	var code = G.export_code()
	var hon = G.M["honor"]
	G.S["gold"] = 1.0
	G.M["honor"] = 0
	var e = G.import_code(code)
	print("BACKUP len ", code.length(), " err '", e, "' gold ", G.S["gold"], " honor ", G.M["honor"], " / ", hon)
	if e != "" or G.S["gold"] != 1234.5 or G.M["honor"] != hon:
		errs.append("backup")
	print("BACKUP bad ", G.import_code("SR1-abc"), " | ", G.import_code("hello"))
	# save slots: switch to an empty slot and back
	var s0 = G.slot
	var nm0 = G.S["name"]
	var other = (s0 + 1) % 3
	G.delete_slot(other)
	G.switch_slot(other)
	print("SLOT switched to ", G.slot, " fresh ", G.fresh, " S ", G.S)
	if not G.fresh or G.S != null:
		errs.append("slot empty")
	m.hall()
	await wait(0.3)
	await shot("hall_slot2")
	G.switch_slot(s0)
	print("SLOT back ", G.slot, " name ", G.S["name"] if G.S else null, " info ", G.slot_info(other))
	if G.S == null or G.S["name"] != nm0:
		errs.append("slot back")
	G.delete_slot(other)
