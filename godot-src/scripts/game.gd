extends Node
## Game state and rules. M is the meta save (Honor, legacy, ascensions), S is the current run (or null).

const SAVE_PATH := "user://samurai-rank.json"

var M: Dictionary = {"honor": 0, "best": 0, "asc": 0, "ascMax": 0, "maxLvl": 1, "spd": 1, "leg": {}, "lk": null}
var S = null

# ---------- small helpers ----------
func rnd(a: int, b: int) -> int:
	return randi_range(a, b)

func pick(a: Array):
	return a[randi() % a.size()]

func shuffled(a: Array) -> Array:
	var b := a.duplicate()
	b.shuffle()
	return b

func fmt(n) -> String:
	var v := floorf(float(n))
	if v >= 1e6:
		return "%.1fM" % (v / 1e6)
	if v >= 1e4:
		return "%.1fk" % (v / 1e3)
	return str(int(v))

func f2(n: float) -> String:
	if n >= 10:
		return f1(n)
	var t := "%.2f" % n
	return t.substr(0, t.length() - 1) if t.ends_with("0") else t

func f1(n) -> String:
	return fmt(n) if float(n) >= 100 else "%.1f" % float(n)

## Gold with one decimal below 10k.
func fg(n) -> String:
	return "%.1f" % (floorf(float(n) * 10.0) / 10.0) if float(n) < 1e4 else fmt(n)

func esc(t: String) -> String:
	return t.replace("[", "[lb]")

func col(t: String, c: String) -> String:
	return "[color=%s]%s[/color]" % [c, t]

func look() -> Dictionary:
	return {"a": pick(D.ARM), "c": pick(D.ACC), "s": pick(D.SKIN), "h": rnd(0, 3), "x": rnd(0, 1), "m": rnd(0, 1), "fh": pick([0, 0, 0, 1, 2, 3, 4, 5, 6])}

# ---------- save ----------
func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"M": M, "S": S}))

func _intify(v):
	if v is float and v == floorf(v) and absf(v) < 1e15:
		return int(v)
	if v is Array:
		var out := []
		for x in v:
			out.append(_intify(x))
		return out
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = _intify(v[k])
		return o
	return v

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var g = JSON.parse_string(f.get_as_text())
	if g is Dictionary:
		if g.get("M") is Dictionary:
			var m = _intify(g["M"])
			for k in m:
				M[k] = m[k]
		S = _intify(g["S"]) if g.get("S") is Dictionary else null
		if S != null:
			S["gold"] = float(S["gold"])

# ---------- derived numbers ----------
func lg(k: String) -> int:
	return int(M["leg"].get(k, 0))

func pk(k: String) -> int:
	if S == null:
		return 0
	return int(S["pk"].get(k, 0))

func pw(h, a, d) -> int:
	return roundi(float(h) / 2.0 + a * 3 + d * 3)

func need() -> int:
	return 20 * int(S["lvl"])

func rk() -> String:
	return D.RK[mini(9, int(floor((S["lvl"] - 1) / 3.0)))]

func ar_of() -> int:
	return mini(3, int(floor(S["a"]["r"] / 1.5)))

func wr_of() -> int:
	return mini(3, int(floor(S["w"]["r"] / 1.5)))

func fr(f: Dictionary) -> int:
	return mini(3, int(floor(f["s"] / 8.0)))

func gold_mult() -> float:
	var c: Dictionary = D.CL[S["cls"]]
	return (c["gold"] + c.get("gpl", 0.0) * (S["lvl"] - 1)) * (1 + 0.1 * pk("fortune") + 0.1 * lg("gold") + 0.25 * pk("windfall")) * (1 + ab_s("gold"))

func dmul(n: int) -> float:
	var k := 0
	for m in D.MS:
		if n >= m:
			k += 1
	return pow(1.5, k)

func gps() -> float:
	var t := 0.0
	for i in D.DB.size():
		var n := int(S["dj"][i])
		t += D.DB[i][2] * n * dmul(n)
	return t * D.CL[S["cls"]].get("idle", 1.0) * (1 + 0.1 * lg("idle") + 0.15 * pk("dojo") + 0.5 * pk("garrison"))

## Tap gold at Sharper Focus level t: 0.1 base, +0.5 per level, doubled every 5 levels, then your gold bonuses.
func tap_at(tl: int) -> float:
	return (0.1 + 0.5 * tl) * pow(2, floor(tl / 5.0)) * gold_mult()

func tap_gold() -> float:
	return tap_at(int(S["tl"]))

func dcost(i: int) -> int:
	return roundi(D.DB[i][1] * pow(1.18, int(S["dj"][i])))

func tcost() -> int:
	return roundi(30 * pow(1.5, int(S["tl"])))

func lockd(i: int) -> bool:
	return S["st"] < D.CH[i]["u"]

func cprice(i: int) -> int:
	return roundi(D.CH[i]["p"] * (1 + 0.1 * S["st"]) * (1.25 if S["asc"] >= 6 else 1.0))

func hcost() -> int:
	return roundi((10 + 5.7 * S["st"]) * 1.2)

func rg(f: Dictionary) -> int:
	return roundi((11 + 4 * f["z"]) * f["rm"] * gold_mult())

func rx(f: Dictionary) -> int:
	return roundi((12 + 5 * f["z"]) * f["rm"] * (1 + 0.2 * pk("scholar")) * (1 + ab_s("wis")))

func ab_val(k: String, r: int) -> float:
	match k:
		"crit": return 0.04 + 0.03 * r
		"leech": return 0.02 + 0.02 * r
		"pierce": return 0.05 * r
		"dodge": return 0.015 + 0.01 * r
		"gold", "wis": return 0.05 + 0.05 * r
		"mend": return 0.02 + 0.015 * r
	return 0.0

## An item's ability value: helmets and charms give half the weapon value for crit, lifesteal and piercing;
## charms also scale with their roll and forge level.
func ab_v(it: Dictionary, k: String) -> float:
	var half := 0.5 if it["s"] != "w" and D.ABP["w"].has(k) else 1.0
	var m = (it["q"] / 100.0) * (1 + 0.1 * int(it.get("f", 0))) if it["s"] == "o" else 1.0
	return ab_val(k, int(it["r"])) * half * m

func eq_items() -> Array:
	var out := []
	if S == null:
		return out
	for s in D.SLOTS:
		if S.get(s) is Dictionary:
			out.append(S[s])
	return out

func ab_s(k: String) -> float:
	var t := 0.0
	for it in eq_items():
		if it.get("ab", []).has(k):
			t += ab_v(it, k)
	return t

## A stat after forging: +10% per forge level, and at least +1 per level.
func fst(it: Dictionary, k: String) -> int:
	var v: int = int(it.get(k, 0))
	var f: int = int(it.get("f", 0))
	if v == 0:
		return 0
	return maxi(roundi(v * (1 + 0.1 * f)), v + f)

func gs(k: String) -> int:
	var t := 0
	for it in eq_items():
		t += fst(it, k)
	return t

func stats() -> Dictionary:
	var c: Dictionary = D.CL[S["cls"]]
	var L: int = S["lvl"] - 1
	var hp: float = 60 + 10 * L + c["ph"] * L + gs("h")
	var atk: float = 6 + 1.6 * L + c["pa"] * L + gs("v")
	var df: float = 2 + 0.7 * L + gs("d")
	hp *= c["hp"] * (1 + 0.1 * pk("vigor") + 0.05 * lg("hp") + 0.25 * pk("maelstrom"))
	atk *= c["atk"] * (1 + 0.08 * pk("edge") + 0.05 * lg("dmg") + 0.1 * pk("garrison"))
	df *= c["def"] * (1 + 0.08 * pk("skin"))
	var crit: float = c["crit"] + 0.1 * pk("eagle")
	var leech: float = 0.1 * pk("blood") * (2 if pk("radiance") else 1)
	var pierce: float = 0.06 * pk("breaker")
	crit += ab_s("crit")
	leech += ab_s("leech")
	pierce += ab_s("pierce")
	return {"hp": roundi(hp), "atk": roundi(atk), "def": roundi(df), "crit": crit, "leech": leech, "pierce": pierce, "dodge": minf(0.35, ab_s("dodge"))}

# ---------- items ----------
var _idc := 0
func gen(r: int, s: String, L: int) -> Dictionary:
	var roll := 0.8 + randf() * 0.45
	_idc += 1
	var it := {"id": "%d-%d-%d" % [Time.get_ticks_msec(), rnd(0, 1000000), _idc], "s": s, "r": r, "l": L, "q": roundi(roll * 100)}
	if s == "w":
		it["n"] = pick(D.WN[r])
		it["v"] = maxi(1, roundi(D.RMU[r] * (4 + 1.8 * L) * roll))
		it["ab"] = shuffled(D.AB_NAMES.keys()).slice(0, 2 if r >= 4 else (1 if r >= 2 else 0))
	elif s == "a":
		it["n"] = pick(D.AN[r])
		it["d"] = maxi(1, roundi(D.RMU[r] * (1.5 + 0.8 * L) * roll))
		it["h"] = roundi(D.RMU[r] * (8 + 3.5 * L) * (0.8 + randf() * 0.45))
		it["ab"] = []
	else:
		if s == "k":
			it["n"] = pick(D.KN[r])
			it["d"] = maxi(1, roundi(D.RMU[r] * (1 + 0.5 * L) * roll))
			it["h"] = roundi(D.RMU[r] * (5 + 2 * L) * (0.8 + randf() * 0.45))
		else:
			it["n"] = pick(D.ON[r])
		it["ab"] = shuffled(D.ABP[s]).slice(0, ab_n(s, r))
	return it

func ab_n(s: String, r: int) -> int:
	if s == "o":
		return 1 + int(r >= 2) + int(r >= 4)
	if s == "a":
		return 0
	return 2 if r >= 4 else (1 if r >= 2 else 0)

## Wraps a game word so it can be tapped (or hovered) for its description in D.WD.
func kw(k: String, shown := "") -> String:
	var t: String = shown if shown != "" else str(D.WD[k][0])
	var h := str(D.WD[k][1]).replace("]", ")").replace("[", "(").replace("\"", "").replace("'", "’")
	return "[url=w:%s][hint=\"%s\"]%s[/hint][/url]" % [k, h, t]

func ab_txt(it: Dictionary) -> String:
	var a := []
	for k in it.get("ab", []):
		a.append("%s %d%%" % [kw(k), roundi(ab_v(it, k) * 100)])
	return ", ".join(a)

func sell_v(it: Dictionary) -> int:
	return roundi(D.SELLB[it["r"]] * (1 + 0.15 * it["l"]) * (1 + 0.25 * int(it.get("f", 0))))

func dv(a, b) -> String:
	var d = a - b
	if d > 0: return col("+" + str(d), "#3a8f5e")
	if d < 0: return col(str(d), "#b3342b")
	return str(d)

func it_text(it: Dictionary, cmp := false) -> String:
	var cur = S.get(it["s"])
	var c := func(k: String, lab: String) -> String:
		var a := fst(it, k)
		var b := fst(cur, k) if cur is Dictionary else 0
		return "%s [b]%d[/b]%s" % [lab, a, (" (" + dv(a, b) + ")") if cmp else ""]
	var t := ""
	if it["s"] == "w":
		t = c.call("v", kw("atk"))
	elif it["s"] != "o":
		t = c.call("d", kw("def")) + " · " + c.call("h", kw("hp"))
	var ab := ab_txt(it)
	var nm: String = col(it["n"], D.RC[it["r"]]) + ((" " + col(kw("forge", "+%d" % int(it["f"])), D.RC[it["r"]])) if int(it.get("f", 0)) > 0 else "")
	var out := "[b]%s[/b] %s" % [nm, col("%s · %s · %s · %s" % [D.SN[it["s"]], kw("r%d" % int(it["r"]), D.RN[it["r"]]), kw("roll", "roll %d%%" % it["q"]), kw("lvl", "lvl %d" % it["l"])], "#6b5f50")]
	if t != "": out += "\n" + t
	if ab != "": out += "\n" + ab
	if cmp and not (cur is Dictionary): out += "\n" + col("Fills an empty slot", "#3a8f5e")
	return out

func reel_txt(it: Dictionary) -> String:
	if it["s"] == "w":
		return "+%d atk" % it["v"]
	if it["s"] == "o":
		var a := []
		for k in it.get("ab", []):
			a.append("%s %d%%" % [D.AB_NAMES[k], roundi(ab_v(it, k) * 100)])
		return "\n".join(a)
	return "+%d def, +%d hp" % [it["d"], it["h"]]

func ipw(it: Dictionary) -> float:
	var ab := 0.0
	for k in it.get("ab", []):
		ab += 20 + ab_v(it, k) * 100
	return fst(it, "v") * 3 + fst(it, "d") * 3 + fst(it, "h") / 2.0 + ab + int(it.get("f", 0)) * 5

## Wears the strongest item for each slot from the bag. Returns how many slots changed.
func equip_best() -> int:
	var n := [0]
	keep_hp(func():
		for s in D.SLOTS:
			var cur = S.get(s)
			var best = cur
			for it in S["inv"]:
				if it["s"] == s and (not (best is Dictionary) or ipw(it) > ipw(best)):
					best = it
			if best is Dictionary and best != cur:
				var bid = best["id"]
				S["inv"] = S["inv"].filter(func(i): return i["id"] != bid)
				if cur is Dictionary:
					S["inv"].append(cur)
				S[s] = best
				n[0] += 1)
	return n[0]

## Sells every bag item weaker than what you wear in its slot. Returns [count, gold].
func sell_weaker() -> Array:
	var keep := []
	var n := 0
	var g := 0
	for it in S["inv"]:
		var cur = S.get(it["s"])
		if cur is Dictionary and ipw(it) <= ipw(cur):
			n += 1
			g += sell_v(it)
		else:
			keep.append(it)
	S["inv"] = keep
	S["gold"] += g
	return [n, g]

# ---------- forge and reforging ----------
func asc_p() -> float:
	return 1.25 if S["asc"] >= 6 else 1.0

func fmax(it: Dictionary) -> int:
	return 3 + int(it["r"])

func fcost(it: Dictionary) -> int:
	return roundi(D.SELLB[it["r"]] * 3 * (1 + 0.15 * it["l"]) * pow(1.6, int(it.get("f", 0))) * asc_p())

func rcost(it: Dictionary) -> int:
	return roundi(D.SELLB[it["r"]] * 2 * (1 + 0.15 * it["l"]) * pow(1.3, int(it.get("rf", 0))) * asc_p())

## Keeps the same share of health when gear changes.
func keep_hp(f: Callable) -> void:
	var pc: float = float(S["hp"]) / stats()["hp"]
	f.call()
	S["hp"] = maxi(1, roundi(pc * stats()["hp"]))

func forge(s: String) -> String:
	var it = S.get(s)
	if not (it is Dictionary) or int(it.get("f", 0)) >= fmax(it):
		return ""
	var c := fcost(it)
	if S["gold"] < c:
		return ""
	S["gold"] -= c
	keep_hp(func(): it["f"] = int(it.get("f", 0)) + 1)
	save()
	return "[b]The forge rings.[/b] %s is now +%d%s." % [it["n"], it["f"], ", as strong as the smith can make it" if it["f"] >= fmax(it) else ""]

## Pays for a reforge and returns the new version (the caller decides which to keep), or {} if it can't be afforded.
func reforge(s: String) -> Dictionary:
	var it = S.get(s)
	if not (it is Dictionary):
		return {}
	var c := rcost(it)
	if S["gold"] < c:
		return {}
	S["gold"] -= c
	var rf: int = int(it.get("rf", 0)) + 1
	var nw := gen(int(it["r"]), it["s"], int(it["l"]))
	nw["id"] = it["id"]
	nw["n"] = it["n"]
	nw["f"] = int(it.get("f", 0))
	nw["rf"] = rf
	it["rf"] = rf
	save()
	return nw

# ---------- scouts and bribes ----------
func sc_n() -> int:
	return int(S.get("sc", 0)) if int(S.get("scs", -1)) == int(S["st"]) else 0

func scost() -> int:
	return roundi((20 + 9 * S["st"]) * gold_mult() * pow(1.5, sc_n()) * (1 - rt_v("shiS")))

func bcost(f: Dictionary) -> int:
	return roundi(rg(f) * (2.0 if f["b"] else 0.8))

func pcost(f: Dictionary) -> int:
	return roundi(rg(f) * 1.5)

func scout() -> String:
	var c := scost()
	if S["gold"] < c:
		return ""
	S["gold"] -= c
	var n := sc_n() + 1
	S["scs"] = S["st"]
	S["sc"] = n
	S["riv"] = [mk(S["st"], false, 0.9), mk(S["st"], false, 1.0), mk(S["st"], false, 1.15)]
	save()
	return "Your scouts return with three new rivals."

func bribe(i: int) -> String:
	var f: Dictionary = S["riv"][i]
	var c := bcost(f)
	if S["gold"] < c or int(f.get("br", 0)):
		return ""
	S["gold"] -= c
	f["br"] = 1
	f["hp"] = maxi(1, roundi(f["hp"] * 0.7))
	save()
	return "[b]Bribe paid.[/b] %s %s will start with %d health." % [pick(D.BRB), f["n"], f["hp"]]

func pay_off() -> String:
	var f: Dictionary = S["riv"][0]
	var c := pcost(f)
	if S["gold"] < c:
		return ""
	S["gold"] -= c
	S["st"] += 1
	S["riv"] = null
	S["rest"] = 1
	S["ev"] = ""
	save()
	return "You toss %s a heavy purse. They melt back into the trees and you walk on to stage %d." % [f["n"], S["st"]]

# ---------- the temple ----------
func tcost_t() -> int:
	return roundi(120 * pow(1.55, int(S.get("tp", 0))) * (1 + 0.12 * S["st"]) * asc_p())

func t_hon() -> int:
	return maxi(1, roundi((2 + S["st"] / 5.0) * (1 + 0.25 * S["asc"])))

func offer() -> String:
	var c := tcost_t()
	var h := t_hon()
	if S["gold"] < c:
		return ""
	S["gold"] -= c
	S["tp"] = int(S.get("tp", 0)) + 1
	S["tph"] = int(S.get("tph", 0)) + h
	M["honor"] += h
	save()
	return "[b]The temple bell sounds.[/b] The monks bank %d Honor in your name (total %d)." % [h, M["honor"]]

# ---------- the travelling merchant ----------
func mi_get() -> Dictionary:
	if not (S.get("mi") is Dictionary):
		var r := mini(5, 2 + int(floor(S["st"] / 9.0)))
		if r < 5 and randf() < 0.25:
			r += 1
		var it := gen(r, pick(D.SLOTS), S["lvl"])
		it["q"] = maxi(int(it["q"]), 105)
		S["mi"] = it
	return S["mi"]

func mi_p() -> int:
	return roundi(D.SELLB[mi_get()["r"]] * 10 * (1 + 0.1 * S["st"]) * asc_p())

func tr_txt(f: Dictionary) -> String:
	var w := []
	var s := []
	for k in f["tr"]:
		if D.TW.has(k): w.append("%s (%s)" % [D.TW[k][0], D.TW[k][1]])
		if D.TS.has(k): s.append("%s (%s)" % [D.TS[k][0], D.TS[k][1]])
	var out := ""
	if w.size(): out += "[b]Weak:[/b] " + ", ".join(w)
	if w.size() and s.size(): out += "\n"
	if s.size(): out += "[b]Strong:[/b] " + ", ".join(s)
	return out

# ---------- enemies ----------
func mk(s: int, b: bool, v: float) -> Dictionary:
	var A: int = S["asc"]
	var z := s * 1.43
	var lt := 1 + D.LATE * maxf(0, z - 14)
	var lk := look()
	lk["o"] = rnd(0, 3)
	var f := {"lk": lk, "cls": "bushi" if b else pick(D.CL.keys()), "n": D.BOSS[clampi(int(s / D.BE) - 1, 0, D.BOSS.size() - 1)] if b else pick(D.GN) + " " + pick(D.FN),
		"s": s, "z": z, "b": b, "v": v, "tr": []}
	var hp: float = (30 + 8 * z) * pow(1.028, z) * lt * lpm()
	var atk: float = (4 + 1.2 * z) * pow(1.02, z) * lt * (1.1 if A >= 5 else 1.0) * lpm()
	var df: float = 1 + 0.9 * z
	# the harder climb: every foe is about HARD times tougher in health and attack, easing in
	# over the first three stages so a new samurai with a bamboo sword can still win
	var hd := 1.0 + (D.HARD - 1.0) * clampf((s + 2) / 6.0, 0.5, 1.0)
	hp *= hd
	atk *= hd
	hp *= v * (1.12 if A >= 1 else 1.0) * (((0.6 + 0.018 * z) * (1.25 if A >= 7 else 1.0)) if b else 1.0)
	atk *= v * (1.08 if A >= 2 else 1.0) * ((0.7 + 0.009 * z) if b else 1.0)
	df *= 1.05 if b else 1.0
	if b:
		var bi := clampi(int(s / D.BE) - 1, 0, D.BOSSD.size() - 1)
		f["bi"] = bi
		f["ti"] = D.BOSSD[bi]["ti"]
		f["lk"] = D.BOSSD[bi]["lk"].duplicate()
	else:
		# every rival has its own CraftPix figure (ashigaru, archer, banner captain, tengu,
		# kitsune), inked to sit with the painted art; only the warlords are painted samurai
		var k: String = pick(D.FBAND[clampi(int((s - 1) / D.BE), 0, 4)])
		var F: Dictionary = D.FTR[k]
		f["fid"] = k
		if F.has("nm"):
			f["n"] = pick(F["nm"]) + " the " + F["n"]
	var nw := 0 if b else (2 if s <= 7 else (1 if s <= 18 else rnd(0, 1)))
	var ns := (2 if A >= 7 else 1) if b else (rnd(0, 1) if s <= 7 else (1 if s <= 18 else 2))
	if A >= 3 and nw > 0:
		nw -= 1
	f["tr"] = shuffled(D.TW.keys()).slice(0, nw) + shuffled(D.TS.keys()).slice(0, ns)
	var tr: Array = f["tr"]
	if tr.has("wound"): hp *= 0.75
	if tr.has("bare"): df *= 0.7
	if tr.has("rusty"): atk *= 0.8
	if tr.has("plate"): df *= 1.4
	if tr.has("fury"): atk *= 1.25
	f["hp"] = roundi(hp)
	f["atk"] = roundi(atk)
	f["def"] = roundi(df)
	f["rm"] = 3.0 if b else (1.4 if v == 1.15 else (0.8 if v == 0.9 else 1.0))
	f["tag"] = "Boss" if b else ("Easy" if v == 0.9 else ("Fair" if v == 1.0 else "Hard"))
	return f

## What waits at a new stage: a boss, an ambush, or three rivals to choose from (sometimes after a road event).
func new_riv() -> Array:
	if S["st"] % D.BE == 0:
		return [mk(S["st"], true, 1.0)]
	var r := randf()
	if S["st"] > 1 and r < 0.2:
		var f := mk(S["st"], false, pick([1.0, 1.0, 1.15]))
		f["amb"] = 1
		f["rm"] *= 1.5
		f["tag"] = "Ambush"
		return [f]
	if S["st"] > 1 and r < 0.32:
		S["ev"] = pick(D.EV.keys())
	var R := [mk(S["st"], false, 0.9), mk(S["st"], false, 1.0), mk(S["st"], false, 1.15)]
	# three different kinds of rival where the stretch has them, so the choice never shows
	# the same figure three times
	var kinds: Array = []
	for k in D.FBAND[clampi(int((S["st"] - 1) / D.BE), 0, 4)]:
		if not kinds.has(k):
			kinds.append(k)
	kinds.shuffle()
	for i in R.size():
		var F: Dictionary = D.FTR[kinds[i % kinds.size()]]
		var k: String = kinds[i % kinds.size()]
		if str(R[i].get("fid", "")) != k:
			R[i]["fid"] = k
			if F.has("nm"):
				R[i]["n"] = pick(F["nm"]) + " the " + F["n"]
			else:
				R[i]["n"] = pick(D.GN) + " " + pick(D.FN)
	return R

# ---------- chests ----------
func roll_chest(ci: int) -> Array:
	var c: Dictionary = D.CH[ci]
	var got := []
	for k in 4:
		var t := rnd(1, 100)
		var r := 0
		var s := 0
		for j in 6:
			s += c["w"][j]
			if t <= s:
				r = j
				break
		if r < 5 and randf() < 0.1 * pk("luck") + 0.15 * pk("windfall"):
			r += 1
		var slot = pick(["w", "a"]) if k == 0 else (pick(["k", "o"]) if k == 1 else pick(D.SLOTS))
		var it := gen(r, slot, S["lvl"])
		S["inv"].append(it)
		got.append({"it": it, "r": r})
	return got

# ---------- boons ----------
func _have_god(g: String) -> bool:
	for k in D.PK:
		if D.PK[k]["g"] == g and pk(k):
			return true
	return false

func offers() -> Array:
	var el := []
	for k in D.LEGD:
		if not pk(k) and D.LEGD[k]["req"].all(func(r): return pk(r) > 0):
			el.append(k)
	var av := []
	for k in D.PK:
		if pk(k) < D.PK[k]["m"]:
			av.append(k)
	var out := []
	if el.size() and randf() < 0.6:
		out.append(pick(el))
	var g := 0
	while out.size() < 3 and g < 80:
		g += 1
		var bag := []
		for x in av:
			var w: int = 1 + (2 if _have_god(D.PK[x]["g"]) else 0) + (1 if pk(x) else 0)
			for i in w:
				bag.append(x)
		if bag.is_empty():
			break
		var k = pick(bag)
		if not out.has(k):
			out.append(k)
	return out

func ulk(u) -> bool:
	if u == null:
		return true
	if u.has("lv"):
		return maxi(S["lvl"] if S != null else 1, int(M.get("maxLvl", 1))) >= u["lv"]
	return int(M["ascMax"]) >= u["asc"]

func ul_msg(l: int) -> String:
	var n := []
	for u in D.UL:
		if u.get("lv", -1) == l:
			n.append(u["n"])
	return (" Cosmetic unlocked: " + ", ".join(n) + ".") if n.size() else ""

# ---------- road events ----------
func ev_g() -> int:
	return roundi((11 + 5.7 * S["st"]) * gold_mult())

func ev_x() -> int:
	return roundi((12 + 7 * S["st"]) * (1 + 0.2 * pk("scholar")) * (1 + ab_s("wis")))

func add_xp(x: int) -> String:
	S["xp"] += x
	var m := " You gain %s XP." % fmt(x)
	var up := false
	while S["lvl"] < 30 and S["xp"] >= need():
		S["xp"] -= need()
		S["lvl"] += 1
		S["pend"] += 1
		up = true
		m += "\n[b]Level %d.[/b] You are now %s. The gods grant you a kago (加護), a blessing.%s" % [S["lvl"], rk(), ul_msg(S["lvl"])]
	if up:
		S["hp"] = stats()["hp"]
	M["maxLvl"] = maxi(int(M.get("maxLvl", 1)), S["lvl"])
	return m

func _hl(h: int) -> String:
	return " You recover %d health." % h if h > 0 else " You were already at full health."

func ev_heal(p: float) -> int:
	var m: int = stats()["hp"]
	var b: int = S["hp"]
	S["hp"] = mini(m, S["hp"] + ceili(m * p))
	return S["hp"] - b

func ev_hurt(p: float) -> int:
	var b: int = S["hp"]
	S["hp"] = maxi(1, S["hp"] - ceili(stats()["hp"] * p))
	return b - S["hp"]

func ev_cost(k: String, i: int) -> int:
	match [k, i]:
		["monk", 0], ["kitsune", 0], ["ronin", 0]: return ceili(ev_g() / 2.0)
		["dice", 0], ["dice", 1], ["smith", 0]: return ev_g()
		["tea", 0]: return ceili(ev_g() / 4.0)
		["merchant", 0]: return mi_p()
	return 0

func _chohan(odd: int, g: int) -> String:
	var a := rnd(1, 6)
	var b := rnd(1, 6)
	var win := (a + b) % 2 == odd
	if win:
		S["gold"] += g * 2
	return "The cup lifts: %d and %d, %s. %s" % [a, b, "han" if (a + b) % 2 else "chō", ("You win %s gold." % fmt(g * 2)) if win else "You lose your bet."]

func ev_outcome(k: String, i: int, g: int) -> String:
	match [k, i]:
		["monk", 0]:
			var h := ev_heal(1.0)
			return "You drop coins in the monk's bowl. The song settles over you like warm rain, and your spirit eases." + _hl(h)
		["monk", 1]: return "The flute follows you down the road, then fades."
		["onsen", 0]: return "You soak in the steaming water." + _hl(ev_heal(0.4))
		["onsen", 1]: return "You run the mountain path instead of resting." + add_xp(ev_x())
		["dice", 0]: return _chohan(0, g)
		["dice", 1]: return _chohan(1, g)
		["dice", 2]: return "You leave them to their dice."
		["field", 0]:
			if randf() < 0.55:
				var r := mini(4, rnd(0, 1) + int(floor(S["st"] / 12.0)))
				var it := gen(r, pick(["w", "a"]), S["lvl"])
				S["inv"].append(it)
				return "Under a broken shield you find [b]%s[/b]. It is in your Gear." % col(it["n"], D.RC[it["r"]])
			return "A looter leaps from the grass. You drive him off but lose %d health." % ev_hurt(0.15)
		["field", 1]: return "You bow to the fallen and walk on with a clear mind." + add_xp(ev_x())
		["smith", 0]:
			var b: int = S["w"]["v"]
			S["w"]["v"] = roundi(S["w"]["v"] * 1.1) + 1
			return "Your %s gleams. Its attack rises from %d to %d." % [S["w"]["n"], b, S["w"]["v"]]
		["smith", 1]: return "You thank him and keep walking."
		["kitsune", 0]:
			if randf() < 0.6:
				var w := g * 3
				S["gold"] += w
				return "The fox bows its head. Later you find %s gold in your pack that was not there before." % fmt(w)
			return "The fox snatches the offering and vanishes into the cedars."
		["kitsune", 1]: return "The fox watches you go."
		["tea", 0]:
			var t := "The bitter matcha steadies you." + _hl(ev_heal(0.25))
			return t + add_xp(roundi(ev_x() / 2.0))
		["tea", 1]: return "Travellers whisper about the warlords ahead. You learn their habits." + add_xp(ev_x())
		["merchant", 0]:
			var it := mi_get()
			S["inv"].append(it)
			S["mi"] = null
			return "You pay %s gold. The %s is in your pack." % [fmt(g), it["n"]]
		["merchant", 1]:
			var it := mi_get()
			var p := roundi(mi_p() * 0.7)
			S["mi"] = null
			if randf() < 0.5 and S["gold"] >= p:
				S["gold"] -= p
				S["inv"].append(it)
				return "He sighs and takes %s gold. The %s is in your pack." % [fmt(p), it["n"]]
			return "He is offended, ties up his pack and walks off."
		["merchant", 2]:
			S["mi"] = null
			return "You nod politely and keep walking."
		["ronin", 0]: return "He bows low and lets you pass."
		["ronin", 1]:
			if randf() < 0.7:
				var gg := ev_g()
				S["gold"] += gg
				return "A short, sharp duel. He yields and hands over his purse of %s gold, but you lose %d health." % [fmt(gg), ev_hurt(0.1)]
			return "He is faster than he looks. You win the bridge but lose %d health." % ev_hurt(0.25)
	return ""

## Pays for a road event choice and returns the message, or "" if it can't be afforded.
func ev_pick(i: int) -> String:
	var k = S.get("ev", "")
	if not (k is String) or not D.EV.has(k):
		return ""
	var c := ev_cost(k, i)
	if c > S["gold"]:
		return ""
	S["gold"] -= c
	S["ev"] = ""
	var m := ev_outcome(k, i, c)
	save()
	return "[b]%s.[/b] %s" % [D.EV[k]["t"], m]

# ---------- run start, fight results, run end ----------
## Legendary path: one legendary kago chosen from three at the start of a run. LPS makes foes
## stronger per legendary (0 now that every run takes exactly one).
const LPMAX := 1
const LPS := 0.0
func lp_n() -> int:
	return S["lp"].size() if S != null and S.get("lp") is Array else 0
func lpm() -> float:
	return 1.0 + LPS * lp_n()
func lp_txt() -> String:
	if not lp_n():
		return ""
	var names := []
	for k in S["lp"]:
		names.append(D.LEGD[k]["n"])
	return " · Kago %s" % ", ".join(names)

func new_run(name: String, g: String, cls: String, lk: Dictionary, lp: Array = []) -> void:
	M["lk"] = lk.duplicate()
	M["me"] = {"name": name, "g": g, "cls": cls}
	S = {"name": name, "g": g, "cls": cls, "lk": lk, "lvl": 1, "xp": 0, "gold": float(70 + 100 * lg("start")), "st": 1,
		"w": {"id": "s1", "s": "w", "n": "Bamboo Sword", "r": 0, "v": 3, "ab": [], "l": 1, "q": 100},
		"a": {"id": "s2", "s": "a", "n": "Cloth Robe", "r": 0, "d": 1, "h": 6, "ab": [], "l": 1, "q": 100},
		"inv": [], "pk": {}, "pend": 0, "hp": 0, "rest": 1, "asc": M["asc"], "wins": 0, "losses": 0, "dj": [0, 0, 0, 0, 0], "tl": 0,
		"ts": Time.get_unix_time_from_system(), "riv": null, "ev": "", "inf": "", "off": null, "lp": lp.duplicate()}
	for k in lp:
		S["pk"][k] = 1
		for r in D.LEGD[k]["req"]:
			S["pk"][r] = maxi(1, pk(r))
	S["hp"] = stats()["hp"]
	save()

## Applies a won fight and returns the victory message.
func win_fight(me_hp: int, f: Dictionary, st: Dictionary) -> String:
	S["rest"] = 1
	S["ev"] = ""
	S["inf"] = ""
	S["hp"] = maxi(1, me_hp)
	if ab_s("mend") > 0:
		S["hp"] = mini(st["hp"], S["hp"] + ceili(st["hp"] * ab_s("mend")))
	if rt_l("chu") > 0:
		S["hp"] = mini(st["hp"], S["hp"] + ceili(st["hp"] * rt_v("chuH")))
	var g := roundi(rg(f) * (1 + rt_v("chuG")))
	var xp := rx(f)
	S["xp"] += xp
	S["gold"] += g
	S["wins"] += 1
	if pk("resolve"):
		S["hp"] = mini(st["hp"], S["hp"] + ceili(st["hp"] * 0.15 * pk("resolve") * (2 if pk("moonveil") else 1)))
	var msg := "[b]Victory.[/b] You defeated %s and earned %s gold and %s XP." % [f["n"], fmt(g), fmt(xp)]
	var up := false
	while S["lvl"] < 30 and S["xp"] >= need():
		S["xp"] -= need()
		S["lvl"] += 1
		S["pend"] += 1
		up = true
		msg += "\n[b]Level %d.[/b] You are now %s. The gods grant you a kago (加護), a blessing.%s" % [S["lvl"], rk(), ul_msg(S["lvl"])]
	if up:
		S["hp"] = stats()["hp"]
	M["maxLvl"] = maxi(int(M.get("maxLvl", 1)), S["lvl"])
	S["st"] += 1
	S["riv"] = null
	save()
	return msg

## Ends the run, banks Honor and returns the summary used by the end screens.
func end_run(victory: bool) -> Dictionary:
	M["maxLvl"] = maxi(int(M.get("maxLvl", 1)), S["lvl"])
	var h := roundi((pow(maxf(0, S["st"] - 1), 1.2) * 1.4 + (60 if victory else 0)) * (1 + 0.25 * S["asc"]))
	M["honor"] += h
	M["best"] = maxi(M["best"], D.NS if victory else S["st"])
	var ex := ""
	if victory and S["asc"] == M["ascMax"] and M["ascMax"] < 7:
		M["ascMax"] += 1
		ex = "[b]Ascension %d unlocked.[/b]" % M["ascMax"]
		for u in D.UL:
			if u.get("asc", -1) == M["ascMax"]:
				ex += " Cosmetic unlocked: %s." % u["n"]
	var out := {"h": h, "ex": ex, "st": mini(S["st"], D.NS), "wins": S["wins"], "losses": S["losses"], "name": S["name"], "lk": S["lk"], "cls": S["cls"], "wr": wr_of()}
	S = null
	save()
	return out

## Dojo income since the last tick (capped at 2 hours away).
func idle_tick() -> float:
	if S == null:
		return 0.0
	var n := Time.get_unix_time_from_system()
	var dt := minf(n - float(S["ts"]), 7200.0)
	S["ts"] = n
	if dt > 0:
		var g := gps() * dt
		S["gold"] += g
		return g
	return 0.0

# ---------- retainers (RETAINERS_MARK) ----------
const RTMAX := 2
const RTLV := 5

func rt_l(k: String) -> int:
	if S == null:
		return 0
	var r = S.get("rt", {})
	if not (r is Dictionary):
		return 0
	return int(r.get(k, 0))

func rt_n() -> int:
	var n := 0
	for k in D.RTK:
		if rt_l(k) > 0:
			n += 1
	return n

## Strength of a retainer's effect at its current level (0 if not hired).
func rt_v(k: String) -> float:
	var L := rt_l(k.substr(0, 3))
	if L == 0:
		return 0.0
	match k:
		"kag": return 0.25 + 0.05 * L
		"soh": return 0.06 + 0.02 * L
		"wak": return 0.06 + 0.02 * L
		"yar": return 0.2 + 0.05 * L
		"chuH": return 0.04 + 0.01 * L
		"chuG": return 0.03 + 0.02 * L
		"shiS": return minf(0.6, 0.27 + 0.03 * L)
		"shiP": return 0.12 + 0.03 * L
	return 0.0

func rt_desc(k: String, L: int) -> String:
	var p := func(v: float) -> int: return roundi(100 * v)
	match k:
		"kag": return "Once per run, takes a killing blow for you. You fight on at %d%% health." % p.call(0.25 + 0.05 * L)
		"soh": return "Turns aside %d%% of enemy strikes with his naginata." % p.call(0.06 + 0.02 * L)
		"wak": return "Strikes beside you every turn for %d%% of your attack, and grows bolder with each win this run." % p.call(0.06 + 0.02 * L)
		"yar": return "Opens every fight with a spear thrust for %d%% of your attack that ignores armour. Double against bosses." % p.call(0.2 + 0.05 * L)
		"chu": return "After each win, tends your wounds for %d%% health and gathers %d%% more gold." % [p.call(0.04 + 0.01 * L), p.call(0.03 + 0.02 * L)]
		"shi": return "Scouts cost %d%% less, ambushers lose their first strike, and %d%% of your strikes poison the foe." % [p.call(minf(0.6, 0.27 + 0.03 * L)), p.call(0.12 + 0.03 * L)]
	return ""

func rt_base() -> float:
	return (90 + 18 * S["st"]) * gold_mult() * asc_p()

func rt_hire() -> int:
	return roundi(rt_base() * (1.6 if rt_n() > 0 else 1.0))

func rt_train(k: String) -> int:
	return roundi(rt_base() * 0.7 * pow(1.6, rt_l(k)))

func hire(k: String) -> String:
	var c := rt_hire()
	if S["gold"] < c or rt_n() >= RTMAX or rt_l(k) > 0:
		return ""
	S["gold"] -= c
	if not (S.get("rt") is Dictionary):
		S["rt"] = {}
	S["rt"][k] = 1
	save()
	return "[b]%s joins you.[/b] Your %s will travel with you for the rest of this run." % [D.RT[k]["n"], String(D.RT[k]["r"]).to_lower()]

func train(k: String) -> String:
	var c := rt_train(k)
	var L := rt_l(k)
	if S["gold"] < c or L == 0 or L >= RTLV:
		return ""
	S["gold"] -= c
	S["rt"][k] = L + 1
	save()
	return "[b]%s trains hard.[/b] Now level %d." % [D.RT[k]["n"], L + 1]

func dismiss(k: String) -> String:
	if rt_l(k) == 0:
		return ""
	S["rt"].erase(k)
	save()
	return "%s bows and leaves your service." % D.RT[k]["n"]
