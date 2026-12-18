extends RefCounted
## Balance simulator (not exported). Plays many runs with a simple bot and prints how far they get.
## Run: godot --headless --path . -- --sim [--n=200] [--asc=0] [--leg=0] [--t=40] [--wait=0] [--cu=hp:1,atk:2] [--each]
## --each runs one batch with no curses, then one per curse rank alone, and prints how much each
## curse cuts the clear rate and the stages reached, for setting heat.
## The duel is a copy of main.gd's _hit without the pictures; keep them in step.

var T := 40.0      # seconds of play per stage (duel, menus): dojo income per stage
var WAIT := 0.0    # most extra seconds the bot waits for gold when no rival looks winnable
var LEG := 0       # Hall of Legacy rank for every upgrade
var ASC := 0

func arg(name: String, dflt: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.substr(name.length() + 3)
	return dflt

func run(m) -> void:
	G.nosave = true
	var n := int(arg("n", "200"))
	ASC = int(arg("asc", "0"))
	LEG = int(arg("leg", "0"))
	T = float(arg("t", "40"))
	WAIT = float(arg("wait", "0"))
	var cus := {}
	for p in arg("cu", "").split(",", false):
		var kv := p.split(":")
		cus[kv[0]] = int(kv[1]) if kv.size() > 1 else 1
	if "--all" in OS.get_cmdline_user_args() and not "--each" in OS.get_cmdline_user_args():
		for k in D.CU:
			cus[k] = int(D.CU[k]["m"])
	if "--each" in OS.get_cmdline_user_args():
		var base := batch(n, {})
		print("SIM base ", _fmt(base))
		var only := arg("only", "")
		for k in D.CU:
			if only != "" and not only.split(",").has(k):
				continue
			for r in range(1, int(D.CU[k]["m"]) + 1):
				var b := batch(n, {k: r})
				print("SIM %s:%d %s  clear_drop=%.3f stage_drop=%.2f" % [k, r, _fmt(b), base["clear"] - b["clear"], base["mean"] - b["mean"]])
		if "--all" in OS.get_cmdline_user_args():
			var full := {}
			for k in D.CU:
				full[k] = int(D.CU[k]["m"])
			print("SIM all ", _fmt(batch(n, full)))
	else:
		print("SIM ", cus, " ", _fmt(batch(n, cus)))
	print("SIM DONE")
	m.get_tree().quit()

func _fmt(b: Dictionary) -> String:
	return "clear=%.3f mean=%.2f p25=%d p50=%d p75=%d reach5=%.2f reach15=%.2f lvl=%.1f gps=%s ms=%d" % [b["clear"], b["mean"], b["p25"], b["p50"], b["p75"], b["r5"], b["r15"], b["lvl"], G.fmt(b["gps"]), b["ms"]]

func batch(n: int, cus: Dictionary) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var sts := []
	var clears := 0
	var lv := 0.0
	var gp := 0.0
	for i in n:
		var r := one(cus)
		sts.append(r["st"])
		lv += r["lvl"]
		gp += r["gps"]
		if r["clear"]:
			clears += 1
	sts.sort()
	var tot := 0.0
	var r5 := 0
	var r15 := 0
	for s in sts:
		tot += s
		if s >= 5: r5 += 1
		if s >= 15: r15 += 1
	return {"clear": float(clears) / n, "mean": tot / n, "p25": sts[n / 4], "p50": sts[n / 2], "p75": sts[n * 3 / 4],
		"r5": float(r5) / n, "r15": float(r15) / n, "lvl": lv / n, "gps": gp / n, "ms": Time.get_ticks_msec() - t0}

func one(cus: Dictionary) -> Dictionary:
	var leg := {}
	for L in D.LG:
		leg[L["k"]] = mini(LEG, int(L["m"]))
	G.M["leg"] = leg
	G.M["asc"] = ASC
	G.M["ascMax"] = 7
	G.M["asc7"] = 1
	G.M["godai"] = int(arg("godai", "5"))
	G.M["cu"] = cus.duplicate()
	G.M["dojo"] = null
	var lp := []
	for k in D.LEGD:
		if G.leg_ok(k):
			lp.append(k)
	lp.shuffle()
	G.new_run("Sim", "m", G.pick(D.CL.keys()), G.look(), [lp[0]])
	var S = G.S
	while S["st"] <= D.NS:
		S["gold"] += G.gps() * T + 4 * G.tap_gold()
		while S["pend"] > 0:
			pick_kago()
		S["ev"] = ""
		spend()
		if S["riv"] == null:
			S["riv"] = G.new_riv()
		S["ev"] = ""
		var R: Array = S["riv"]
		var st := G.stats()
		var pick_i := 0
		if R.size() > 1:
			var best := -1
			for i in R.size():
				var w := 0
				for j in 3:
					if duel(R[i], st) > 0:
						w += 1
				if w >= 3:
					best = i
			if best < 0 and WAIT > 0:
				# wait at the dojo for gold, then shop again
				S["gold"] += G.gps() * WAIT
				spend()
				st = G.stats()
			pick_i = maxi(0, best)
		var f: Dictionary = R[pick_i].duplicate(true)
		var left := duel(f, st)
		if left <= 0:
			return {"st": S["st"], "clear": false, "lvl": S["lvl"], "gps": G.gps()}
		G.win_fight(left, f, st)
		S["rest"] = 1
		if f["b"]:
			G.roll_chest(mini(4, int(f["s"] / D.BE)))
			G.equip_best()
	return {"st": S["st"], "clear": true, "lvl": S["lvl"], "gps": G.gps()}

## Picks a legendary first, then a kago of the god it carries most.
func pick_kago() -> void:
	var S = G.S
	var off: Array = G.offers()
	if off.is_empty():
		S["pend"] = 0
		return
	var best = off[0]
	var bs := -1.0
	for k in off:
		var sc := randf()
		if D.LEGD.has(k):
			sc += 100
		else:
			sc += G.god_n(D.PK[k]["g"]) * 2 + G.opens(k).size() * 5
		if sc > bs:
			bs = sc
			best = k
	var pc: float = float(S["hp"]) / G.stats()["hp"]
	S["pk"][best] = G.pk(best) + 1
	S["hp"] = maxi(1, roundi(pc * G.stats()["hp"]))
	S["pend"] -= 1

func spend() -> void:
	var S = G.S
	var st := G.stats()
	# rest first, heal if still low
	var p: float = (0.2 if S["asc"] >= 4 else 0.3) + 0.2 * G.pe("meditate")
	if S["rest"] and not G.cu("rest") and S["hp"] < st["hp"]:
		S["hp"] = mini(st["hp"], S["hp"] + ceili(st["hp"] * p))
		S["rest"] = 0
	if S["hp"] < st["hp"] * 0.6 and S["gold"] >= G.hcost():
		S["gold"] -= G.hcost()
		S["hp"] = st["hp"]
	# the best chest you can afford, up to three
	for k in 3:
		var bi := -1
		for i in D.CH.size():
			if not G.lockd(i) and S["gold"] >= G.cprice(i) * 1.3:
				bi = i
		if bi < 0:
			break
		S["gold"] -= G.cprice(bi)
		G.roll_chest(bi)
		G.equip_best()
		G.sell_weaker()
	# forge what you wear while it costs under half your gold
	for s in D.SLOTS:
		var it = S.get(s)
		if it is Dictionary and int(it.get("f", 0)) < G.fmax(it) and G.fcost(it) < S["gold"] * 0.5:
			G.forge(s)
	# the rest into the dojo: best income per gold first
	var g := 0
	while g < 60:
		g += 1
		var bi := -1
		var bv := 0.0
		for i in D.DB.size():
			if i > 0 and G.djn(i - 1) == 0:
				break
			var c := G.dcost(i)
			if c > S["gold"]:
				continue
			var n := G.djn(i)
			var gain: float = D.DB[i][2] * ((n + 1) * G.dmul(n + 1) - n * G.dmul(n))
			if gain / c > bv:
				bv = gain / c
				bi = i
		if bi < 0:
			break
		S["gold"] -= G.dcost(bi)
		G.dj_add(bi, 1)
	if S["gold"] >= G.tcost() and G.tcost() < G.gps() * 120 + 50:
		S["gold"] -= G.tcost()
		S["tl"] += 1

## One duel without pictures. Returns your health left (0 if you fell).
func duel(f0: Dictionary, st: Dictionary) -> int:
	var f: Dictionary = f0.duplicate(true)
	f["used"] = 0
	var me := {"hp": maxi(1, G.S["hp"]), "max": st["hp"], "rage": 0, "used": 0, "sh": 0, "stone": 2 if G.pk("riverstone") else 0, "pg": 0, "moon": 0, "gust": 0, "molt": 0, "bm": 0}
	if G.pk("mist"):
		me["sh"] = ceili(st["hp"] * 0.1 * G.pe("mist") * (2 if G.pk("steamveil") else 1))
	if G.pk("dawnlight"):
		me["hp"] = mini(me["max"], me["hp"] + ceili(st["hp"] * 0.06 * G.pe("dawnlight") * (2 if G.pk("deeproot") else 1)))
	if G.pk("nightshade"):
		f["pz"] = maxi(int(f.get("pz", 0)), G.pk("nightshade"))
	var fo := {"hp": f["hp"], "max": f["hp"]}
	var tm: float = (1 - minf(0.5, 0.04 * G.pe("scales"))) * (0.88 if G.pk("orochi") else 1.0)
	var turn := 0
	while me["hp"] > 0 and fo["hp"] > 0 and turn < 300:
		hit((turn + (1 if f.get("amb", 0) or G.cu("first") else 0)) % 2 == 0, f, st, me, fo, tm, turn)
		turn += 1
	return me["hp"]

func hit(is_me: bool, f: Dictionary, st: Dictionary, me: Dictionary, fo: Dictionary, tm: float, turn: int) -> void:
	var tgt: Dictionary = fo if is_me else me
	var d := 0
	var crit := false
	var pk := func(k): return G.pk(k)
	var pe := func(k): return G.pe(k)
	if is_me and pk.call("tide") and me["hp"] < me["max"]:
		me["hp"] = mini(me["max"], me["hp"] + ceili(me["max"] * (0.02 * pe.call("tide") * (2 if pk.call("moontide") else 1) + (0.01 * int(f.get("pz", 0)) if pk.call("miresong") else 0.0))))
	if is_me:
		var fdef: float = f["def"] * (0.75 if pk.call("ashfall") and int(f.get("bn", 0)) > 0 else 1.0)
		d = maxi(1, roundi(st["atk"] * (0.85 + randf() * 0.3) - fdef * (1 - minf(0.8, st["pierce"])) * 0.5))
		if randf() < st["crit"]:
			d = roundi(d * (1.8 + 0.2 * pe.call("spark")))
			crit = true
		if pk.call("draw") and turn == 0:
			d *= 3 if pk.call("thunderdraw") else 2
			if pk.call("thunderdraw") and not crit:
				d = roundi(d * 1.8)
				crit = true
		if pk.call("radiance") and me["hp"] > me["max"] * 0.7:
			d = roundi(d * 1.15)
		if me["rage"] and pk.call("rage"):
			d = roundi(d * (1 + 0.25 * pe.call("rage")))
			me["rage"] = 0
		if pk.call("thun") and randf() < 0.12 * pe.call("thun") + (0.1 if pk.call("tempest") else 0.0):
			var l := roundi(st["atk"] * 0.5 * (1 + 0.25 * pe.call("storm")))
			d += l
			if pk.call("thunderbrand"):
				f["bn"] = 3
			if pk.call("venomstorm"):
				f["pz"] = mini(G.pz_cap(), int(f.get("pz", 0)) + 2)
			if pk.call("maelstrom"):
				me["hp"] = mini(me["max"], me["hp"] + ceili(l * 0.5))
		if pk.call("blaze") and int(f.get("bn", 0)) > 0:
			d = roundi(d * (1 + 0.1 * pe.call("blaze")))
		if pk.call("sunforge") and int(f.get("bn", 0)) > 0:
			d = roundi(d * 1.2)
		if pk.call("quake"):
			d += roundi(st["def"] * (0.25 if pk.call("ashfall") else 0.15) * pe.call("quake"))
		if pk.call("rotting") and int(f.get("pz", 0)) > 0:
			d = roundi(d * (1 + 0.04 * pe.call("rotting") * int(f["pz"])))
		if pk.call("landslide") and me["stone"] > 0:
			d = roundi(d * (1 + (0.03 * pe.call("landslide") + (0.02 if pk.call("ironwill") else 0.0)) * me["stone"]))
		if pk.call("valour") and f["b"]:
			d = roundi(d * (1 + 0.12 * pe.call("valour")))
		if pk.call("steamveil") and me["sh"] > 0:
			d = roundi(d * 1.2)
		if pk.call("seaserpent") and me["hp"] < me["max"] * 0.5:
			d = roundi(d * 1.25)
		if me["bm"]:
			d *= 2
		if me["gust"]:
			d = roundi(d * 1.4)
			me["gust"] = 0
		if f["b"]:
			d = mini(d, ceili(fo["max"] * 0.3))
	else:
		var dot := 0
		if int(f.get("pz", 0)) > 0:
			dot += ceili(fo["max"] * 0.02 * f["pz"] * (1 + 0.35 * pe.call("rot")) * (0.5 if f["b"] else 1.0))
		if int(f.get("bn", 0)) > 0:
			var bz := maxi(1, roundi(st["atk"] * 0.25 * (1 + 0.3 * pe.call("kindle")) * (2 if pk.call("pyre") else 1) * (1.5 if pk.call("thunderbrand") else 1.0)))
			dot += bz
			f["bn"] -= 1
			if pk.call("sunforge") and me["hp"] < me["max"]:
				me["hp"] = mini(me["max"], me["hp"] + ceili(bz * 0.5))
		if dot > 0:
			fo["hp"] = maxi(0, fo["hp"] - dot)
			if fo["hp"] <= 0:
				return
		if int(f.get("stun", 0)) > 0:
			f["stun"] = 0
			return
		if f["b"] and not f.get("en", 0) and fo["hp"] < fo["max"] * 0.5:
			f["en"] = 1
			f["atk"] = roundi(f["atk"] * 1.25)
		if f["tr"].has("clumsy") and randf() < 0.2:
			return
		if pk.call("blackwind") and int(f.get("pz", 0)) > 0 and randf() < 0.08:
			return
		if pk.call("smoke") and int(f.get("bn", 0)) > 0 and randf() < 0.08 * pe.call("smoke"):
			return
		if randf() < 0.07 * pe.call("wind") + st["dodge"]:
			if pk.call("tempest"):
				var l := roundi(st["atk"] * 0.8)
				fo["hp"] = maxi(0, fo["hp"] - l)
				if pk.call("maelstrom"):
					me["hp"] = mini(me["max"], me["hp"] + ceili(l * 0.5))
			if pk.call("cyclone"):
				me["gust"] = 1
			if pk.call("tailwind") and me["hp"] < me["max"]:
				me["hp"] = mini(me["max"], me["hp"] + ceili(me["max"] * 0.04 * pe.call("tailwind")))
			if pk.call("blackwind"):
				f["pz"] = mini(G.pz_cap(), int(f.get("pz", 0)) + 1)
			return
		var dfe: float = st["def"] * (1 + 0.04 * pe.call("stone") * me["stone"])
		d = maxi(1, roundi((f["atk"] * (0.85 + randf() * 0.3) - dfe * 0.5) * tm))
		if f["tr"].has("duelist") and randf() < 0.2:
			d = roundi(d * 1.7)
			crit = true
		if int(f.get("pz", 0)) > 0 and pk.call("miasma"):
			d = maxi(1, roundi(d * (1 - minf(0.5, 0.06 * pe.call("miasma")))))
		if pk.call("coil") and me["hp"] < me["max"] * 0.5:
			d = maxi(1, roundi(d * (1 - minf(0.5, 0.06 * pe.call("coil")))))
		if me["pg"] < pk.call("boulder"):
			me["pg"] += 1
			d = 0
		if d > 0 and me["sh"] > 0:
			var ab := mini(me["sh"], d)
			me["sh"] -= ab
			d -= ab
			if me["sh"] <= 0 and pk.call("ripple"):
				f["stun"] = 1
		if pk.call("stone"):
			me["stone"] = mini(8 if pk.call("ironwill") else 5, me["stone"] + (2 if pk.call("mountain") else 1))
	tgt["hp"] = maxi(0, tgt["hp"] - d)
	if is_me and tgt["hp"] <= 0 and f["tr"].has("standfast") and not f["used"]:
		f["used"] = 1
		tgt["hp"] = 1
	if not is_me and tgt["hp"] <= 0 and pk.call("second") and not me["used"]:
		me["used"] = 1
		tgt["hp"] = ceili(me["max"] * 0.4) if pk.call("moonveil") else 1
		if pk.call("bloodmoon"):
			me["bm"] = 1
	if not is_me:
		me["rage"] = 1
	if not is_me and f["tr"].has("regen"):
		fo["hp"] = mini(fo["max"], fo["hp"] + ceili(fo["max"] * 0.03))
	if is_me and fo["hp"] > 0 and f["tr"].has("counter") and randf() < 0.25:
		me["hp"] = maxi(0, me["hp"] - maxi(1, roundi(f["atk"] / 2.0)))
	if not is_me and me["hp"] > 0 and pk.call("kaeshi") and randf() < 0.2 * pe.call("kaeshi") + (0.2 if pk.call("orochi") else 0.0):
		fo["hp"] = maxi(0, fo["hp"] - maxi(1, roundi(st["atk"] / 2.0)))
	if is_me and st["leech"]:
		me["hp"] = mini(me["max"], me["hp"] + ceili(d * st["leech"]))
	if is_me and crit and pk.call("flare"):
		me["hp"] = mini(me["max"], me["hp"] + ceili(me["max"] * 0.03 * pe.call("flare")))
	if not is_me and pk.call("molt") and not me["molt"] and me["hp"] > 0 and me["hp"] < me["max"] * 0.3:
		me["molt"] = 1
		me["hp"] = mini(me["max"], me["hp"] + ceili(me["max"] * 0.15 * pe.call("molt")))
	if is_me and fo["hp"] > 0:
		if pk.call("plague") or (pk.call("venom") and randf() < 0.15 * pe.call("venom")):
			if int(f.get("pz", 0)) < G.pz_cap():
				f["pz"] = int(f.get("pz", 0)) + 1
		if (pk.call("ember") and randf() < 0.15 * pe.call("ember")) or (crit and pk.call("pyre")):
			f["bn"] = 3
		if pk.call("under") and not int(f.get("stun", 0)) and randf() < (0.15 * pe.call("under") + (0.02 * me["stone"] if pk.call("riverstone") else 0.0)) * (2 if pk.call("seaserpent") else 1):
			f["stun"] = 1
			if pk.call("current"):
				fo["hp"] = maxi(0, fo["hp"] - maxi(1, roundi(st["atk"] * 0.3 * pe.call("current"))))
		if pk.call("gale") and randf() < 0.15 * pe.call("gale") * (2 if pk.call("cyclone") else 1):
			var gl := maxi(1, roundi(d * 0.5))
			if f["b"]:
				gl = mini(gl, ceili(fo["max"] * 0.15))
			fo["hp"] = maxi(0, fo["hp"] - gl)
	if not is_me and d > 0 and me["hp"] > 0 and pk.call("mountain") and fo["hp"] > 0:
		fo["hp"] = maxi(0, fo["hp"] - maxi(1, roundi(d * 0.2)))
	if not is_me and pk.call("moontide") and not me["moon"] and me["hp"] > 0 and me["hp"] < me["max"] * 0.3:
		me["moon"] = 1
		me["sh"] += ceili(me["max"] * 0.25)
