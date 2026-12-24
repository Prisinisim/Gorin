extends Node
## Game state and rules. M is the meta save (Honour, legacy, ascensions), S is the current run (or null).

const SAVE_PATH := "user://samurai-rank.json"

var M: Dictionary = {"honor": 0, "best": 0, "asc": 0, "ascMax": 0, "maxLvl": 1, "spd": 1, "leg": {}, "lk": null, "col": {}, "ach": {}, "cu": {}, "daily": {}, "deep": 0, "heatMax": 0}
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
	for u in [[1e15, "Qa"], [1e12, "T"], [1e9, "B"]]:
		if v >= u[0]:
			return ("%.1f" % (v / u[0])) + u[1]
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
## Three save slots. Slot 0 keeps the old file name, so saves from before slots carry over.
## Settings (sound, visuals, fight speed) live in a small shared file, so they stay the same
## whichever slot is played.
const SLOTS_N := 3
const META_PATH := "user://samurai-rank-meta.json"
const SETTINGS := ["mus", "sfx", "mvol", "svol", "vfl", "vsh", "vsp", "spd", "gfx"]
const M0 := {"honor": 0, "best": 0, "asc": 0, "ascMax": 0, "maxLvl": 1, "spd": 1, "leg": {}, "lk": null}
var slot := 0
var fresh := true   # this slot has never been played

func slot_path(i: int) -> String:
	return SAVE_PATH if i == 0 else "user://samurai-rank-%d.json" % i

func _settings() -> Dictionary:
	var o := {}
	for k in SETTINGS:
		if M.has(k):
			o[k] = M[k]
	return o

func _write_meta() -> void:
	var f := FileAccess.open(META_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"slot": slot, "set": _settings()}))

var nosave := false   # the balance simulator plays without saving
func save() -> void:
	if nosave:
		return
	sync_col()
	var f := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"M": M, "S": S}))
	fresh = false
	_write_meta()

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

func _read(path: String):
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return null
	var g = JSON.parse_string(f.get_as_text())
	return g if g is Dictionary else null

## Puts a save's M and S in place, keeping the shared settings.
func _apply(g: Dictionary) -> void:
	var keep := _settings()
	M = M0.duplicate(true)
	S = null
	if g.get("M") is Dictionary:
		var m = _intify(g["M"])
		for k in m:
			M[k] = m[k]
	S = _intify(g["S"]) if g.get("S") is Dictionary else null
	if S != null:
		S["gold"] = float(S["gold"])
	for k in keep:
		M[k] = keep[k]

func load_game() -> void:
	var meta = _read(META_PATH)
	if meta != null:
		slot = clampi(int(meta.get("slot", 0)), 0, SLOTS_N - 1)
		if meta.get("set") is Dictionary:
			for k in meta["set"]:
				M[k] = _intify(meta["set"][k])
	var g = _read(slot_path(slot))
	fresh = g == null
	if g != null:
		_apply(g)
	_after_load()

## A short look at a slot for the save screen.
func slot_info(i: int) -> Dictionary:
	var g = {"M": M, "S": S} if i == slot else _read(slot_path(i))
	if g == null or (i == slot and fresh):
		return {}
	var m: Dictionary = g.get("M") if g.get("M") is Dictionary else {}
	var s = g.get("S")
	var me = m.get("me")
	var nm := str(me.get("name", "")) if me is Dictionary else ""
	if s is Dictionary:
		nm = str(s.get("name", nm))
	return {"name": nm if nm != "" else "Nameless", "best": int(m.get("best", 0)), "honor": int(m.get("honor", 0)),
		"st": int(s.get("st", 0)) if s is Dictionary else 0, "deep": int(m.get("deep", 0))}

## Saves this slot and opens another (empty if it has never been played).
func switch_slot(i: int) -> void:
	if not fresh or S != null:
		save()
	slot = clampi(i, 0, SLOTS_N - 1)
	var g = _read(slot_path(slot))
	fresh = g == null
	_apply(g if g != null else {})
	_after_load()
	_write_meta()

func delete_slot(i: int) -> void:
	if FileAccess.file_exists(slot_path(i)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path(i)) if not OS.has_feature("web") else slot_path(i))
	if i == slot:
		_apply({})
		fresh = true
		_after_load()

## A backup code: this slot's whole save, packed small enough to copy and paste.
func export_code() -> String:
	var raw := JSON.stringify({"v": 1, "M": M, "S": S}).to_utf8_buffer()
	var z := raw.compress(FileAccess.COMPRESSION_GZIP)
	return "SR1-" + Marshalls.raw_to_base64(z) + "-" + str(raw.size())

## Loads a backup code into this slot. Returns "" when it worked, or why it didn't.
func import_code(code: String) -> String:
	var c := code.strip_edges().replace(" ", "").replace("\n", "")
	if not c.begins_with("SR1-"):
		return "That doesn't look like a Gorin backup code."
	var parts := c.substr(4).rsplit("-", true, 1)
	if parts.size() != 2 or not parts[1].is_valid_int():
		return "The code is cut short. Copy the whole code and try again."
	var z := Marshalls.base64_to_raw(parts[0])
	if z.is_empty():
		return "The code is cut short. Copy the whole code and try again."
	var raw := z.decompress(int(parts[1]), FileAccess.COMPRESSION_GZIP)
	var g = JSON.parse_string(raw.get_string_from_utf8())
	if not (g is Dictionary) or not (g.get("M") is Dictionary):
		return "The code couldn't be read. Copy the whole code and try again."
	_apply(g)
	_after_load()
	save()
	return ""

## Fills in anything an older save is missing.
func _after_load() -> void:
	for k in ["col", "ach", "cu", "daily", "tot"]:
		if not (M.get(k) is Dictionary):
			M[k] = {}
	for k in ["pk", "gear", "foe"]:
		if not (M["col"].get(k) is Dictionary):
			M["col"][k] = {}
	if not M.has("deep"):
		M["deep"] = 0
	if not M.has("heatMax"):
		M["heatMax"] = 0
	if str(M.get("pid", "")) == "":
		M["pid"] = new_pid()
	check_ach()

# ---------- collections, achievements, curses, daily shrine ----------
## Notes every kago and the best item rarity per slot this run has found.
func sync_col() -> void:
	if S == null or not (M.get("col") is Dictionary):
		return
	var cp: Dictionary = M["col"]["pk"]
	for k in S["pk"]:
		cp[k] = 1
	var cg: Dictionary = M["col"]["gear"]
	var items: Array = S["inv"].duplicate()
	for s in D.SLOTS:
		if S.get(s) is Dictionary:
			items.append(S[s])
	for it in items:
		var s: String = it["s"]
		cg[s] = maxi(int(cg.get(s, -1)), int(it["r"]))

func tot(k: String) -> int:
	return int(M["tot"].get(k, 0))

func add_tot(k: String, n := 1) -> void:
	M["tot"][k] = tot(k) + n

func _ach_met(id: String) -> bool:
	var cp: Dictionary = M["col"]["pk"]
	var cg: Dictionary = M["col"]["gear"]
	match id:
		"duel1": return tot("duels") >= 1 or int(M["best"]) >= 2
		"boss1": return tot("bosses") >= 1 or int(M["best"]) >= 8
		"amb10": return tot("amb") >= 10
		"boss3": return int(M["best"]) >= 22
		"clear": return int(M["ascMax"]) >= 1 or tot("clears") >= 1
		"kago20": return cp.size() >= 20
		"gods":
			for g in D.GOD:
				var found := false
				for k in cp:
					if D.PK.has(k) and D.PK[k]["g"] == g:
						found = true
				if not found:
					return false
			return true
		"scroll":
			for k in D.PK:
				if not cp.has(k):
					return false
			for k in D.LEGD:
				if not cp.has(k):
					return false
			return true
		"myth":
			for s in cg:
				if int(cg[s]) >= 5:
					return true
			return false
		"armoury":
			return D.SLOTS.all(func(s): return int(cg.get(s, -1)) >= 4)
		"foes":
			for k in D.FTR:
				if not M["col"]["foe"].has(k):
					return false
			for i in D.BOSS.size():
				if not M["col"]["foe"].has("b%d" % i):
					return false
			return true
		"asc3": return int(M["ascMax"]) >= 3
		"asc7": return int(M["ascMax"]) >= 7
		"heat5": return int(M["heatMax"]) >= 10
		"heat15": return int(M["heatMax"]) >= heat_max()
		"deep50": return int(M["deep"]) >= 50
		"deep70": return int(M["deep"]) >= 70
		"daily1": return M["daily"].size() >= 1
		"daily7": return M["daily"].size() >= 7
	return false

## Unlocks every achievement now met, pays its Honour, and returns the new ones' ids.
func check_ach() -> Array:
	var got := []
	for id in D.ACH:
		if not M["ach"].has(id) and _ach_met(id):
			M["ach"][id] = 1
			M["honor"] += int(D.ACH[id]["h"])
			got.append(id)
	return got

## A line for the end screens about new achievements.
func ach_txt(ids: Array) -> String:
	var o := []
	for id in ids:
		var t := "[b]Achievement: %s[/b] (+%d Honour)" % [D.ACH[id]["n"], D.ACH[id]["h"]]
		for k in D.LOCK:
			if D.LOCK[k] == id:
				t += ". New starting kago: %s" % D.LEGD[k]["n"]
		o.append(t)
	return "\n".join(o)

## A legendary kago is open once the achievement that guards it is done.
func leg_ok(k: String) -> bool:
	return not D.LOCK.has(k) or M["ach"].has(D.LOCK[k])

func cu(k: String) -> int:
	if S == null or not (S.get("cu") is Dictionary):
		return 0
	return int(S["cu"].get(k, 0))

## Heat of a set of curses: each rank adds the heat the simulator gave it.
func heat_of(d) -> int:
	var h := 0
	if d is Dictionary:
		for k in d:
			if D.CU.has(k):
				var hs: Array = D.CU[k]["h"]
				for r in mini(int(d[k]), hs.size()):
					h += int(hs[r])
	return h

## Heat with every curse at full rank.
func heat_max() -> int:
	var full := {}
	for k in D.CU:
		full[k] = int(D.CU[k]["m"])
	return heat_of(full)

## Curses are the endgame: they open once a climb at the last ascension is cleared.
func curses_open() -> bool:
	return int(M.get("asc7", 0)) >= 1

func today() -> String:
	var d := Time.get_date_dict_from_system(true)
	return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]

func daily_done() -> bool:
	return M["daily"].has(today())

## In a daily shrine run, the rivals and kago at each step come from the date, so every
## player meets the same climb that day. Duels and chests stay random.
func _seed_daily(tag: String) -> bool:
	if S == null or str(S.get("daily", "")) == "":
		return false
	seed(hash("%s:%s" % [S["daily"], tag]))
	return true

## A random id for the online board, one per save slot, so a player's rows can be shown as theirs.
func new_pid() -> String:
	var b := Crypto.new().generate_random_bytes(16)
	b[6] = (b[6] & 0x0f) | 0x40
	b[8] = (b[8] & 0x3f) | 0x80
	var hx := b.hex_encode()
	return "%s-%s-%s-%s-%s" % [hx.substr(0, 8), hx.substr(8, 4), hx.substr(12, 4), hx.substr(16, 4), hx.substr(20, 12)]

## The day's score waiting to go up to the online board, if any.
## The monk's guidance on a first climb: a new save gets M["tut"], and each note shows once.
## Older saves have no "tut", so they never see it unless it is turned on in the Menu.
func guide_on() -> bool:
	return M.get("tut") is Dictionary and not M["tut"].get("off", false)

func guide_new(id: String) -> bool:
	return guide_on() and not M["tut"].has(id)

func guide_seen(id: String) -> void:
	if M.get("tut") is Dictionary and not M["tut"].has(id):
		M["tut"][id] = 1
		save()

func guide_start() -> void:
	M["tut"] = {}

func daily_pending() -> Dictionary:
	return M.get("dpost") if M.get("dpost") is Dictionary else {}

func daily_score(st: int, lvl: int) -> int:
	return (st - 1) * 100 + lvl

## Stage text for the top of the screen, endless stages included.
func st_txt() -> String:
	if S == null:
		return ""
	return "Stage %d / %d" % [S["st"], D.NS] if int(S["st"]) <= D.NS else "Stage %d · endless" % S["st"]

# ---------- derived numbers ----------
func lg(k: String) -> int:
	return int(M["leg"].get(k, 0))

## 1 if the element badge (0 Earth, 1 Water, 2 Fire, 3 Wind, 4 Sky) is mastered, else 0.
func ring(i: int) -> int:
	return 1 if int(M.get("godai", 0)) > i else 0

## How many kago this run carries from one god (a legendary counts for both its gods).
## Kindred kago: each kago grows D.KIN stronger for every other kago you carry from its god,
## and D.KINL stronger for every legendary its god is part of, so a run built on one or two gods
## beats one of each. Legendaries themselves don't grow.
func kin(k: String) -> float:
	if S == null or not D.PK.has(k):
		return 1.0
	var g: String = D.PK[k]["g"]
	var n := 0
	var l := 0
	for x in S["pk"]:
		if int(S["pk"][x]) <= 0 or x == k:
			continue
		if D.PK.has(x) and str(D.PK[x]["g"]) == g:
			n += 1
		elif D.LEGD.has(x) and g in D.LEGD[x]["g"]:
			l += 1
	return 1.0 + D.KIN * n + D.KINL * l

## Names of the legendaries that taking kago k would open (their other kago already carried).
func opens(k: String) -> Array:
	var out := []
	if S == null or pk(k) or not D.PK.has(k):
		return out
	for l in D.LEGD:
		var L: Dictionary = D.LEGD[l]
		if pk(l) or not leg_ok(l) or not L["req"].has(k):
			continue
		if L["req"].all(func(r): return r == k or pk(r) > 0):
			out.append(L["n"])
	return out

## Legendaries a kago you carry is part of, where every other kago it needs is carried too
## (owned, or ready to be offered). These kago glow brighter in the lists.
func links(k: String) -> Array:
	var out := []
	if S == null or not pk(k) or not D.PK.has(k):
		return out
	for l in D.LEGD:
		var L: Dictionary = D.LEGD[l]
		if L["req"].has(k) and L["req"].all(func(r): return pk(r) > 0):
			out.append(L["n"])
	return out

## Your side of a duel as it begins (health, shields and the counters the kago keep during the fight).
func duel_me(st: Dictionary) -> Dictionary:
	return {"hp": maxi(1, S["hp"]), "max": st["hp"], "rage": 0, "used": 0, "sh": 0, "stone": 2 if pk("riverstone") else 0, "pg": 0, "moon": 0, "gust": 0, "molt": 0, "bm": 0,
		"ns": 0, "eye": 0, "ws": 0, "shd": 0, "shdu": 0, "coil": 0, "low": 0, "stag": 0, "fs": 0, "smk": 0, "sear": 0, "calm": 0, "dawn": 0}

## Kago that act as a duel begins. Returns short lines for the fight log.
func duel_open(f: Dictionary, me: Dictionary, fo: Dictionary, st: Dictionary) -> Array:
	var t := []
	if pk("mist"):
		me["sh"] = ceili(st["hp"] * 0.1 * pe("mist") * (2 if pk("steamveil") else 1))
	if pk("dawnlight"):
		heal(me, fo, f, ceili(st["hp"] * 0.06 * pe("dawnlight") * (2 if pk("deeproot") else 1)))
	if pk("nightshade"):
		f["pz"] = maxi(int(f.get("pz", 0)), pk("nightshade"))
	if int(S.get("rot", 0)) > 0:
		if pk("rot"):
			f["pz"] = mini(pz_cap(), maxi(int(f.get("pz", 0)), int(S["rot"])))
			t.append("The rot spreads: poison ×%d." % f["pz"])
		S["rot"] = 0
	if pk("bale") and int(S.get("rice", 0)) > 0 and me["hp"] < me["max"] * 0.5:
		S["rice"] = int(S["rice"]) - 1
		heal(me, fo, f, ceili(me["max"] * 0.2 * kin("bale")))
		t.append("You eat a rice ball.")
	if pk("valour") and f.get("b"):
		var cut := ceili(fo["max"] * minf(0.3, 0.08 * pe("valour")))
		fo["hp"] = maxi(1, fo["hp"] - cut)
		t.append("The warlord is already wounded.")
	if pk("hearth"):
		ignite(f, me, 1 + pk("hearth"))
		t.append("The hearth fire sets the foe ablaze.")
	if pk("meditate") and int(S.get("calm", 0)):
		me["calm"] = 1
	S["calm"] = 0
	if pk("resolve") and int(S.get("dawn", 0)):
		me["dawn"] = 1
	S["dawn"] = 0
	return t

## Sets the foe ablaze for at least n turns. A fresh fire starts Wildfire over, and Smokescreen blinds the foe.
func ignite(f: Dictionary, me: Dictionary, n: int) -> bool:
	var fresh := int(f.get("bn", 0)) <= 0
	f["bn"] = maxi(int(f.get("bn", 0)), n)
	if fresh:
		f["bt"] = 0
		if pk("smoke") and (pk("smoke") >= 2 or not me["smk"]):
			me["smk"] = 1
			f["blind"] = 1
	return fresh

## Heals you in a duel. With Sun's Mercy, healing past full health sears the foe for twice the extra.
func heal(me: Dictionary, fo: Dictionary, f: Dictionary, n: int) -> int:
	if n <= 0:
		return 0
	var got := maxi(0, mini(me["max"] - me["hp"], n))
	me["hp"] += got
	if pk("blood") and n > got and fo["hp"] > 0:
		var sr := (n - got) * 2
		if f.get("b"):
			sr = mini(sr, ceili(fo["max"] * 0.1))
		fo["hp"] = maxi(0, fo["hp"] - sr)
		me["sear"] += sr
	return got

# ---------- duel math shared by the fight screen and the balance sim ----------
## Caps a bonus hit on a boss at a share of its health, so no kago one-shots a warlord.
func bcap(f: Dictionary, fo: Dictionary, n: int, share: float) -> int:
	return mini(n, ceili(fo["max"] * share)) if f.get("b") else n

## Iron Body: at the start of each of your turns, 40% of the held damage seeps in, never past 1 health.
func my_turn_start(me: Dictionary) -> int:
	if me["stag"] <= 0:
		return 0
	var s := ceili(me["stag"] * 0.4)
	me["stag"] -= s
	var b: int = me["hp"]
	me["hp"] = maxi(1, me["hp"] - s)
	if me["hp"] < me["max"] * 0.5:
		me["low"] = 1
	return b - me["hp"]

## Your strike before it lands. Returns [damage, crit, tag].
func my_strike(f: Dictionary, me: Dictionary, st: Dictionary, fo: Dictionary, first: bool) -> Array:
	var t := ""
	me["ns"] += 1
	var fdef: float = f["def"] * (0.75 if pk("ashfall") and int(f.get("bn", 0)) > 0 else 1.0) * (1.0 - float(f.get("crk", 0.0)))
	var d := maxi(1, roundi(st["atk"] * (0.85 + randf() * 0.3) - fdef * (1 - minf(0.8, st["pierce"])) * 0.5))
	var crit := false
	if me["dawn"]:
		me["dawn"] = 0
		crit = true
		t += " The dawn strike!"
	elif randf() < st["crit"] + me["eye"]:
		crit = true
	if crit:
		d = roundi(d * 1.8)
	if pk("eagle"):
		me["eye"] = 0.0 if crit else me["eye"] + 0.06 * pe("eagle")
	if pk("draw") and first:
		d *= 3 if pk("thunderdraw") else 2
		if pk("thunderdraw") and not crit:
			d = roundi(d * 1.8)
			crit = true
	if pk("radiance") and me["hp"] > me["max"] * 0.7:
		d = roundi(d * 1.15)
	if me["rage"] and pk("rage"):
		d = roundi(d * (1 + 0.25 * pe("rage")))
		me["rage"] = 0
		t += " Thunder Drum!"
	if pk("edge") and me["ns"] % 3 == 0:
		d = roundi(d * (1 + 0.25 * pe("edge")))
		t += " The war banner rallies!"
	if pk("thun") and randf() < 0.12 * pe("thun") + (0.1 if pk("tempest") else 0.0):
		var l := roundi(st["atk"] * 0.5)
		d += l
		t += " Lightning!"
		if pk("thunderbrand"):
			ignite(f, me, 3)
		if pk("venomstorm"):
			f["pz"] = mini(pz_cap(), int(f.get("pz", 0)) + 2)
		if pk("maelstrom"):
			heal(me, fo, f, ceili(l * 0.5))
		if pk("storm") and not int(f.get("stun", 0)) and randf() < minf(0.8, 0.25 * pe("storm")):
			f["stun"] = 1
			f["stx"] = "is numb from the lightning and loses the attack"
			t += " The foe goes numb!"
	if pk("sunforge") and int(f.get("bn", 0)) > 0:
		d = roundi(d * 1.2)
	if pk("quake"):
		d += roundi(st["def"] * (0.25 if pk("ashfall") else 0.15) * pe("quake"))
	if pk("rotting") and int(f.get("pz", 0)) > 0:
		d = roundi(d * (1 + 0.04 * pe("rotting") * int(f["pz"])))
	if pk("ironwill") and me["stone"] > 0:
		d = roundi(d * (1 + 0.02 * me["stone"]))
	if pk("landslide") and me["stone"] >= (8 if pk("ironwill") else 5):
		d += roundi(st["atk"] * 0.2 * pe("landslide") * me["stone"])
		me["stone"] = 0
		t += " Landslide!"
	if pk("steamveil") and me["sh"] > 0:
		d = roundi(d * 1.2)
	if pk("seaserpent") and me["hp"] < me["max"] * 0.5:
		d = roundi(d * 1.25)
	if me["bm"]:
		d *= 2
	if me["gust"]:
		d = roundi(d * 1.4)
		me["gust"] = 0
		t += " Gust!"
	d = bcap(f, fo, d, 0.3)
	if pk("breaker"):
		f["crk"] = minf(0.4, float(f.get("crk", 0.0)) + 0.04 * pe("breaker"))
	return [d, crit, t]

## What follows your strike once it lands: sparks, the calm cut and Sun's Mercy. Returns a tag.
func after_me(f: Dictionary, me: Dictionary, st: Dictionary, fo: Dictionary, d: int, crit: bool) -> String:
	var t := ""
	if fo["hp"] > 0 and crit and pk("spark"):
		var s := bcap(f, fo, maxi(1, roundi(st["atk"] * 0.3 * pe("spark"))), 0.15)
		fo["hp"] = maxi(0, fo["hp"] - s)
		t += " A spark arcs for %d." % s
	if fo["hp"] > 0 and me["calm"]:
		me["calm"] = 0
		var c := bcap(f, fo, maxi(1, roundi(d * 0.6 * pe("meditate"))), 0.15)
		fo["hp"] = maxi(0, fo["hp"] - c)
		t += " A calm second cut for %d." % c
	var sr: int = me["sear"]
	if pk("blood"):
		heal(me, fo, f, ceili(me["max"] * 0.02 * pe("blood") * (2 if pk("radiance") else 1)))
	if st["leech"] > 0:
		heal(me, fo, f, ceili(d * st["leech"]))
	if crit and pk("flare"):
		heal(me, fo, f, ceili(me["max"] * 0.03 * pe("flare")))
	if me["sear"] > sr:
		t += " Sun’s Mercy sears for %d." % (me["sear"] - sr)
	return t

## Poison and fire before the foe moves. Takes the health off and returns [poison, burn, ember burst].
func dot_tick(f: Dictionary, me: Dictionary, st: Dictionary, fo: Dictionary) -> Array:
	var pz := 0
	var bz := 0
	var eb := 0
	if int(f.get("pz", 0)) > 0:
		pz = ceili(fo["max"] * 0.02 * f["pz"] * (0.5 if f["b"] else 1.0))
	if int(f.get("bn", 0)) > 0:
		var bt := mini(5, int(f.get("bt", 0)))
		bz = maxi(1, roundi(st["atk"] * 0.25 * (1 + 0.2 * pe("blaze") * bt) * (2 if pk("pyre") else 1) * (1.5 if pk("thunderbrand") else 1.0)))
		f["bt"] = int(f.get("bt", 0)) + 1
		f["bn"] -= 1
		if pk("sunforge"):
			heal(me, fo, f, ceili(bz * 0.5))
		if int(f["bn"]) <= 0 and pk("kindle"):
			eb = bcap(f, fo, maxi(1, roundi(st["atk"] * 0.4 * pe("kindle"))), 0.15)
	fo["hp"] = maxi(0, fo["hp"] - pz - bz - eb)
	return [pz, bz, eb]

## The foe's strike before your guards. Returns [damage, crit].
func foe_raw(f: Dictionary, me: Dictionary, st: Dictionary, tm: float) -> Array:
	var dfe: float = st["def"] * (1 + 0.04 * pe("stone") * me["stone"])
	var d := maxi(1, roundi((f["atk"] * (0.85 + randf() * 0.3) - dfe * 0.5) * tm))
	var crit := false
	if f["tr"].has("duelist") and randf() < 0.2:
		d = roundi(d * 1.7)
		crit = true
	return [d, crit]

## Whether you dodge a strike of d: "shade", "wind", "dodge" or "".
func foe_dodge(me: Dictionary, st: Dictionary, d: int) -> String:
	if me["shd"] > 0:
		me["shd"] -= 1
		return "shade"
	if pk("wind") and me["ws"] < pk("wind") and d > me["max"] * 0.15:
		me["ws"] += 1
		return "wind"
	if randf() < st["dodge"]:
		return "dodge"
	return ""

## What a dodge sets off. Returns a tag.
func on_dodge(f: Dictionary, me: Dictionary, st: Dictionary, fo: Dictionary) -> String:
	var t := ""
	if pk("tempest"):
		var l := roundi(st["atk"] * 0.8)
		fo["hp"] = maxi(0, fo["hp"] - l)
		t += " Lightning strikes back for %d." % l
		if pk("maelstrom"):
			heal(me, fo, f, ceili(l * 0.5))
	if pk("swallow") and fo["hp"] > 0:
		var c := bcap(f, fo, maxi(1, roundi(st["atk"] * 0.4 * pe("swallow"))), 0.15)
		fo["hp"] = maxi(0, fo["hp"] - c)
		t += " You cut back for %d." % c
	if pk("cyclone"):
		me["gust"] = 1
	if pk("tailwind"):
		heal(me, fo, f, ceili(me["max"] * 0.04 * pe("tailwind")))
	if pk("blackwind"):
		f["pz"] = mini(pz_cap(), int(f.get("pz", 0)) + 1)
	return t

## Your guards against a strike of d. Returns [damage, tag].
func foe_guard(f: Dictionary, me: Dictionary, st: Dictionary, fo: Dictionary, d: int) -> Array:
	var t := ""
	me["fs"] += 1
	if pk("discipline") and me["fs"] % (6 - pk("discipline")) == 0:
		var c := bcap(f, fo, maxi(1, roundi(st["atk"] * 0.2 * pe("discipline"))), 0.15)
		fo["hp"] = maxi(0, fo["hp"] - c)
		return [0, " Parried! You strike back for %d." % c]
	if pk("skin") and d < me["max"] * minf(0.25, 0.04 * pe("skin")):
		return [0, " It glances off your scales."]
	if pk("scales"):
		var lost := floorf((1.0 - float(me["hp"]) / me["max"]) * 10.0)
		d = maxi(1, roundi(d * (1 - minf(0.5, 0.01 * pe("scales") * lost))))
	if pk("bedrock"):
		d = mini(d, ceili(me["max"] * (0.35 - 0.05 * pk("bedrock"))))
	if me["pg"] < pk("boulder"):
		me["pg"] += 1
		d = 0
		t += " The mountain does not move."
	if d > 0 and me["sh"] > 0:
		var ab := mini(me["sh"], d)
		me["sh"] -= ab
		d -= ab
		t += " The water shield takes %d." % ab
		if me["sh"] <= 0 and pk("ripple"):
			f["stun"] = 1
			f["stx"] = "is knocked off balance by the ripple and loses the attack"
			t += " The shield breaks in a ripple that knocks them off balance!"
	if d > 0 and pk("vigor"):
		var h := floori(d * minf(0.6, 0.12 * pe("vigor")))
		d -= h
		me["stag"] += h
	if pk("stone"):
		me["stone"] = mini(8 if pk("ironwill") else 5, me["stone"] + (2 if pk("mountain") else 1))
	return [d, t]

## After a foe's strike lands: the miasma, the serpent's coil and the moon's shadow. Returns a tag.
func after_foe(f: Dictionary, me: Dictionary, st: Dictionary, fo: Dictionary) -> String:
	var t := ""
	if me["hp"] <= 0:
		return t
	if me["hp"] < me["max"] * 0.5:
		me["low"] = 1
	if pk("miasma") and int(f.get("pz", 0)) > 0 and int(f["pz"]) < pz_cap() and randf() < 0.2 * pe("miasma"):
		f["pz"] = int(f["pz"]) + 1
		t += " It breathes in the miasma: poison ×%d." % f["pz"]
	if pk("coil") and not me["coil"] and me["hp"] < me["max"] * 0.5 and fo["hp"] > 0:
		me["coil"] = 1
		var c := bcap(f, fo, maxi(1, roundi(st["atk"] * 0.4 * pe("coil"))), 0.15)
		fo["hp"] = maxi(0, fo["hp"] - c)
		f["stun"] = 1
		f["stx"] = "is caught in the serpent’s coils and loses the attack"
		t += " The serpent coils and crushes for %d!" % c
	if pk("shade") and not me["shdu"] and me["hp"] < me["max"] * 0.3:
		me["shdu"] = 1
		me["shd"] = pk("shade")
		t += " You slip into the moon’s shadow."
	return t

## Most poison stacks a foe can carry.
func pz_cap() -> int:
	return 10 if pk("plague") else (7 if pk("miresong") else 5)

## How strong kago k is this run: its rank times its kindred bonus.
func pe(k: String) -> float:
	var r := pk(k)
	return r * kin(k) if r > 0 else 0.0

func god_n(g: String) -> int:
	if S == null:
		return 0
	var n := 0
	for k in S["pk"]:
		if int(S["pk"][k]) <= 0:
			continue
		if D.PK.has(k) and str(D.PK[k]["g"]) == g:
			n += 1
		elif D.LEGD.has(k) and g in D.LEGD[k]["g"]:
			n += 1
	return n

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
	return (c["gold"] + c.get("gpl", 0.0) * (S["lvl"] - 1)) * (1 + 0.1 * lg("gold") + 0.25 * pk("windfall") + 0.3 * pk("goldhearth") + 0.2 * pk("foxtrick")) * (1 + ab_s("gold")) * (1 - 0.15 * cu("gold")) * (1 + 0.1 * ring(4))

## Income multiplier for a student at level n: x2 at each MS milestone, then x4 every 25 levels from 200
## (x10 at each thousand), as heroes level in Clicker Heroes.
func dmul(n: int) -> float:
	var x := 1.0
	for m in D.MS:
		if n >= m:
			x *= 2.0
	var l := 200
	while l <= mini(n, 4100):
		x *= 10.0 if l % 1000 == 0 else 4.0
		l += 25
	return x

## The next level at which a student's income jumps, or -1.
func dnext(n: int) -> int:
	for m in D.MS:
		if m > n:
			return m
	return 200 + 25 * maxi(0, ceili((n + 1 - 200) / 25.0)) if n < 4100 else -1

func djn(i: int) -> int:
	return int(S["dj"][i]) if i < S["dj"].size() else 0

func dj_add(i: int, k: int) -> void:
	while S["dj"].size() < D.DB.size():
		S["dj"].append(0)
	S["dj"][i] = int(S["dj"][i]) + k

func gps() -> float:
	var t := 0.0
	for i in D.DB.size():
		var n := djn(i)
		t += D.DB[i][2] * n * dmul(n)
	return t * D.CL[S["cls"]].get("idle", 1.0) * (1 + 0.1 * lg("idle") + 0.5 * pk("garrison"))

## Tap gold at Sharper Focus level t: 0.1 base, +0.5 per level, doubled every 5 levels, then your gold bonuses.
func tap_at(tl: int) -> float:
	return (0.1 + 0.5 * tl) * pow(2, floor(tl / 5.0)) * gold_mult()

func tap_gold() -> float:
	return tap_at(int(S["tl"]))

## Price of the next k levels of student i: each level costs 7% more than the one before.
func dcost(i: int, k := 1) -> float:
	var c: float = D.DB[i][1] * pow(D.DGROW, djn(i))
	return ceilf(c * (pow(D.DGROW, k) - 1.0) / (D.DGROW - 1.0)) if k > 1 else ceilf(c)

## How many levels of student i the gold you hold buys right now.
func dmax(i: int) -> int:
	var c: float = D.DB[i][1] * pow(D.DGROW, djn(i))
	if S["gold"] < c:
		return 0
	return int(floor(log(S["gold"] * (D.DGROW - 1.0) / c + 1.0) / log(D.DGROW)))

func tcost() -> int:
	return roundi(30 * pow(1.5, int(S["tl"])))

func lockd(i: int) -> bool:
	return S["st"] < D.CH[i]["u"]

## A chest costs its base price, rising 6% a stage, plus some minutes of what your dojo earns
## (D.CHT seconds), so a big dojo never makes chests cheap.
func cprice(i: int) -> int:
	return roundi((D.CH[i]["p"] * (1 + 0.1 * S["st"]) * pow(D.CHG, S["st"] - 1) + D.CHT[i] * gps()) * (1.25 if S["asc"] >= 6 else 1.0) * (1 + 0.3 * cu("chest")))

## A full heal costs a base that rises with stage and level, plus some seconds of dojo income
## that also grow with your level.
## Seconds of dojo income that grow 10% a level, the same way the healing price grows.
## Bribes, scouts, the temple, the merchant, the forge, retainers and road events all add
## some of this, so they stay worth thinking about however big the dojo gets.
func gsec(sec: float) -> float:
	return sec * (1 + D.HLL / D.HLT * S["lvl"]) * gps()

func hcost() -> int:
	return roundi(((10 + 5.7 * S["st"]) * 1.2 + 4 * S["lvl"] + (D.HLT + D.HLL * S["lvl"]) * gps()) * (1 + 0.5 * cu("heal")))

func rg(f: Dictionary) -> int:
	return roundi((11 + 4 * f["z"]) * f["rm"] * gold_mult())

func rx(f: Dictionary) -> int:
	return roundi((12 + 5 * f["z"]) * f["rm"] * (1 + ab_s("wis")))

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
	hp *= c["hp"] * (1 + 0.05 * lg("hp") + 0.25 * pk("maelstrom") + 0.2 * pk("deeproot") + 0.1 * ring(0) + 0.05 * ring(4))
	atk *= c["atk"] * (1 + 0.05 * lg("dmg") + 0.1 * pk("garrison") + 0.15 * pk("bloodmoon") + 0.1 * pk("goldhearth") + 0.1 * ring(2) + 0.05 * ring(4))
	df *= c["def"]
	var crit: float = c["crit"]
	var leech: float = 0.0
	var pierce: float = 0.0
	crit += ab_s("crit")
	if cu("crit"):
		crit *= 0.5
	leech += ab_s("leech") + 0.03 * ring(1)
	pierce += ab_s("pierce")
	return {"hp": roundi(hp), "atk": roundi(atk), "def": roundi(df), "crit": crit, "leech": leech, "pierce": pierce, "dodge": minf(0.35, ab_s("dodge") + 0.04 * ring(3) + 0.08 * pk("foxtrick"))}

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

## How many times a bronze chest costs now compared with stage 1 (its stage growth plus the dojo part).
func chest_scale() -> float:
	var c0: float = D.CH[0]["p"]
	return (c0 * (1 + 0.1 * S["st"]) * pow(D.CHG, S["st"] - 1) + D.CHT[0] * gps()) / (c0 * 1.1)

## An item sells for its rarity's base price, grown as chest prices grow, and less if it was found
## many levels ago, so selling keeps pace with what chests cost.
func sell_v(it: Dictionary) -> int:
	var lv := clampf((1 + 0.15 * it["l"]) / (1 + 0.15 * S["lvl"]), 0.4, 1.0)
	return maxi(1, roundi(D.SELLB[it["r"]] * 0.4 * chest_scale() * lv * (1 + 0.25 * int(it.get("f", 0)))))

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
	return roundi((D.SELLB[it["r"]] * 3 * (1 + 0.15 * it["l"]) + gsec(4 + 4 * it["r"])) * pow(1.6, int(it.get("f", 0))) * asc_p() * (1.5 if cu("forge") else 1.0))

func rcost(it: Dictionary) -> int:
	return roundi((D.SELLB[it["r"]] * 2 * (1 + 0.15 * it["l"]) + gsec(3 + 3 * it["r"])) * pow(1.3, int(it.get("rf", 0))) * asc_p() * (1.5 if cu("forge") else 1.0))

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
	return roundi(((20 + 9 * S["st"]) * gold_mult() + gsec(8)) * pow(1.5, sc_n()) * (1 - rt_v("shiS")))

func bcost(f: Dictionary) -> int:
	return roundi(rg(f) * (2.0 if f["b"] else 0.8) + gsec(30.0 if f["b"] else 12.0))

func pcost(f: Dictionary) -> int:
	return roundi(rg(f) * 1.5 + gsec(20))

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
	return roundi((120 * (1 + 0.12 * S["st"]) + gsec(25)) * pow(1.55, int(S.get("tp", 0))) * asc_p())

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
	return "[b]The temple bell sounds.[/b] The monks bank %d Honour in your name (total %d)." % [h, M["honor"]]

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
	return roundi((D.SELLB[mi_get()["r"]] * 10 * (1 + 0.1 * S["st"]) + gsec(10 + 8 * mi_get()["r"])) * asc_p())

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
## How much softer stage 1 to 6 rivals are on a new save's first climbs (see new_run).
var new_ease := 0.07

func mk(s: int, b: bool, v: float) -> Dictionary:
	var A: int = S["asc"]
	var z := s * 1.43
	var lt := 1 + D.LATE * maxf(0, z - 14)
	var lk := look()
	lk["o"] = rnd(0, 3)
	var f := {"lk": lk, "cls": "bushi" if b else pick(D.CL.keys()), "n": D.BOSS[posmod(int(s / D.BE) - 1, D.BOSS.size())] if b else pick(D.GN) + " " + pick(D.FN),
		"s": s, "z": z, "b": b, "v": v, "tr": []}
	var hp: float = (30 + 8 * z) * pow(1.028, z) * lt * lpm()
	var atk: float = (4 + 1.2 * z) * pow(1.02, z) * lt * (1.1 if A >= 5 else 1.0) * lpm()
	var df: float = 1 + 0.9 * z
	# the harder climb: every foe is about HARD times tougher in health and attack, easing in
	# over the first three stages so a new samurai with a bamboo sword can still win
	var hd := 1.0 + (D.HARD - 1.0) * clampf((s + 2) / 6.0, 0.5, 1.0)
	hp *= hd
	atk *= hd
	if not b and s < D.BE and S != null and S.get("new", 0) == 1:
		hp *= 1.0 - new_ease
		atk *= 1.0 - new_ease
	hp *= v * (1.12 if A >= 1 else 1.0) * (((0.6 + 0.018 * z) * (1.25 if A >= 7 else 1.0)) if b else 1.0)
	atk *= v * (1.08 if A >= 2 else 1.0) * ((0.7 + 0.009 * z) if b else 1.0)
	df *= 1.05 if b else 1.0
	# curses
	hp *= (1 + 0.15 * cu("hp")) * ((1 + 0.25 * cu("boss")) if b else 1.0)
	atk *= 1 + 0.1 * cu("atk")
	if b:
		var bi := posmod(int(s / D.BE) - 1, D.BOSSD.size())
		f["bi"] = bi
		f["ti"] = D.BOSSD[bi]["ti"] if s <= D.NS else "Risen again: " + D.BOSSD[bi]["ti"]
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
	# warlords pay three times a rival; the last warlord, the Shogun, pays six times
	f["rm"] = (6.0 if s == D.NS else 3.0) if b else (1.4 if v == 1.15 else (0.8 if v == 0.9 else 1.0))
	f["tag"] = "Boss" if b else ("Easy" if v == 0.9 else ("Fair" if v == 1.0 else "Hard"))
	return f

## What waits at a new stage: a boss, an ambush, or three rivals to choose from (sometimes after a road event).
func new_riv() -> Array:
	var seeded := _seed_daily("r%d" % S["st"])
	var R := _new_riv()
	if seeded:
		randomize()
	return R

func _new_riv() -> Array:
	if S["st"] % D.BE == 0:
		return [mk(S["st"], true, 1.0)]
	var r := randf()
	var ac := 0.4 if cu("amb") else 0.2
	if S["st"] > 1 and r < ac:
		var f := mk(S["st"], false, pick([1.0, 1.0, 1.15]))
		f["amb"] = 1
		f["rm"] *= 1.5
		f["tag"] = "Ambush"
		return [f]
	if S["st"] > 1 and r < ac + 0.12:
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
	# Lucky Charm: every fifth chest (fourth at II, third at III) lifts each item one rarity
	var bless := false
	if pk("luck"):
		S["lch"] = int(S.get("lch", 0)) + 1
		if int(S["lch"]) >= 6 - pk("luck"):
			S["lch"] = 0
			bless = true
	for k in 4:
		var t := rnd(1, 100)
		var r := 0
		var s := 0
		for j in 6:
			s += c["w"][j]
			if t <= s:
				r = j
				break
		if r < 5 and randf() < 0.15 * pk("windfall"):
			r += 1
		if bless and r < 5:
			r += 1
		var slot = pick(["w", "a"]) if k == 0 else (pick(["k", "o"]) if k == 1 else pick(D.SLOTS))
		var it := gen(r, slot, S["lvl"])
		S["inv"].append(it)
		got.append({"it": it, "r": r, "bl": bless})
	return got

# ---------- boons ----------
func _have_god(g: String) -> bool:
	for k in D.PK:
		if D.PK[k]["g"] == g and pk(k):
			return true
	return false

func offers() -> Array:
	var seeded := _seed_daily("k%d-%d" % [S["lvl"], S["pend"]])
	var out := _offers()
	if seeded:
		randomize()
	if cu("kago") and out.size() > 2:
		out = out.slice(0, 2)
	return out

func _offers() -> Array:
	var el := []
	for k in D.LEGD:
		if not pk(k) and leg_ok(k) and D.LEGD[k]["req"].all(func(r): return pk(r) > 0):
			el.append(k)
	var av := []
	for k in D.PK:
		if pk(k) < D.PK[k]["m"]:
			av.append(k)
	var out := []
	# every pair of kago that opens a legendary makes legendaries likelier: one is offered 70% of the
	# time once any is open, and a second 35% of the time once two or more are
	el.shuffle()
	if el.size() and randf() < 0.7:
		out.append(el[0])
	if el.size() > 1 and randf() < 0.35:
		out.append(el[1])
	var g := 0
	while out.size() < 3 and g < 80:
		g += 1
		var bag := []
		for x in av:
			# the gods you already follow come back far more often, the deeper you go the more
			var w: int = 1 + 3 * god_n(D.PK[x]["g"]) + (2 if pk(x) else 0)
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
	return roundi((12 + 7 * S["st"]) * (1 + ab_s("wis")))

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
		["monk", 0], ["kitsune", 0], ["ronin", 0]: return ceili(ev_g() / 2.0 + gsec(6))
		["dice", 0], ["dice", 1], ["smith", 0]: return ceili(ev_g() + gsec(12))
		["tea", 0]: return ceili(ev_g() / 4.0 + gsec(3))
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
			# he re-tempers the blade to your level with a finer edge, and adds a forge level for free,
			# so the sword is worth keeping rather than swapping for the next drop
			var w: Dictionary = S["w"]
			var b: int = w["v"]
			var q := mini(125, int(w.get("q", 100)) + 10)
			keep_hp(func():
				w["q"] = q
				w["l"] = maxi(int(w["l"]), int(S["lvl"]))
				w["v"] = maxi(int(w["v"]) + 1, roundi(D.RMU[w["r"]] * (4 + 1.8 * int(w["l"])) * q / 100.0))
				if int(w.get("f", 0)) < fmax(w):
					w["f"] = int(w.get("f", 0)) + 1)
			return "The smith re-tempers your %s to match your strength and folds in a finer edge. Its base attack rises from %d to %d, and it is now forged +%d." % [w["n"], b, w["v"], int(w.get("f", 0))]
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

func new_run(name: String, g: String, cls: String, lk: Dictionary, lp: Array = [], daily := false) -> void:
	M["lk"] = lk.duplicate()
	M["me"] = {"name": name, "g": g, "cls": cls}
	S = {"name": name, "g": g, "cls": cls, "lk": lk, "lvl": 1, "xp": 0, "gold": float(70 + 100 * lg("start")), "st": 1,
		"w": {"id": "s1", "s": "w", "n": "Bamboo Sword", "r": 0, "v": 3, "ab": [], "l": 1, "q": 100},
		"a": {"id": "s2", "s": "a", "n": "Cloth Robe", "r": 0, "d": 1, "h": 6, "ab": [], "l": 1, "q": 100},
		"inv": [], "pk": {}, "pend": 0, "hp": 0, "rest": 1, "asc": M["asc"], "wins": 0, "losses": 0, "dj": [], "tl": 0,
		"ts": Time.get_unix_time_from_system(), "riv": null, "ev": "", "inf": "", "off": null, "lp": lp.duplicate(),
		"cu": {} if daily or not curses_open() else M["cu"].duplicate(), "daily": today() if daily else ""}
	# a new samurai's first climbs: until a save first beats the opening warlord (stage 7),
	# the rivals of stages 1 to 6 are a little softer (NEW_EASE). Never on the daily shrine,
	# whose climb is the same for everyone, and never above ascension 0.
	if not daily and int(M["asc"]) == 0 and int(M["best"]) <= D.BE:
		S["new"] = 1
	if daily:
		S["asc"] = 0
	else:
		# the dojo carries over after a fall at the same ascension, and starts over on a new one
		var dj = M.get("dojo")
		if dj is Dictionary and int(dj.get("asc", -1)) == int(S["asc"]) and dj.get("dj") is Array and dj["dj"].size() <= D.DB.size():
			S["dj"] = dj["dj"].duplicate()
			while S["dj"].size() < D.DB.size():
				S["dj"].append(0)
			S["tl"] = int(dj.get("tl", 0))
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
	# kago that act when a duel is won
	var kn := []
	if pk("fortune") and randf() < minf(0.6, 0.12 * pe("fortune")):
		g *= 2
		kn.append("A gold koban turns up in the dust: double gold!")
	if pk("harvest") and me_hp < st["hp"] * (0.4 if pk("harvest") >= 2 else 0.25):
		g *= 2
		xp *= 2
		kn.append("Night Harvest: a narrow win pays double.")
	if pk("scholar"):
		var sk: String = ("b%d" % int(f.get("bi", 0))) if f.get("b") else str(f.get("fid", f.get("n", "")))
		if not S.has("sch") or not (S["sch"] is Dictionary):
			S["sch"] = {}
		if not S["sch"].has(sk):
			S["sch"][sk] = 1
			xp = roundi(xp * (1 + pe("scholar")))
			kn.append("Scholar of War: a new kind of rival studied.")
	if pk("dojo"):
		var dg := roundi(15 * pe("dojo") * gps())
		if dg > 0:
			g += dg
			kn.append("Your students cheer: +%s gold." % fmt(dg))
	if pk("bale") and int(S.get("rice", 0)) < pk("bale"):
		S["rice"] = int(S.get("rice", 0)) + 1
	if pk("rot") and int(f.get("pz", 0)) > 0:
		S["rot"] = mini(pz_cap(), floori(int(f["pz"]) * pe("rot") / 3.0))
	if pk("resolve"):
		S["dawn"] = 0 if f.get("_low", 0) else 1
	S["xp"] += xp
	S["gold"] += g
	S["gd"] = int(S.get("gd", 0)) + g
	S["wins"] += 1
	add_tot("duels")
	if f.get("b"):
		add_tot("bosses")
		M["col"]["foe"]["b%d" % int(f.get("bi", 0))] = 1
	elif str(f.get("fid", "")) != "":
		M["col"]["foe"][str(f["fid"])] = 1
	if f.get("amb"):
		add_tot("amb")
	if pk("resolve"):
		S["hp"] = mini(st["hp"], S["hp"] + ceili(st["hp"] * 0.15 * pe("resolve") * (2 if pk("moonveil") else 1)))
	var msg := "[b]Victory.[/b] You defeated %s. This duel won you %s gold and %s XP." % [f["n"], fmt(g), fmt(xp)]
	for t in kn:
		msg += "\n" + t
	if f.get("b") and int(f.get("s", 0)) == D.NS:
		msg += "\nAcross the whole climb your duels won you %s gold." % fmt(int(S["gd"]))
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

## Lives left this run, shown as hearts at the top. A run has one life: fall once and it ends.
func lives() -> int:
	return 1

## Ends the run, banks Honour and returns the summary used by the end screens.
func end_run(victory: bool) -> Dictionary:
	sync_col()
	victory = victory or bool(S.get("clear", 0))
	M["maxLvl"] = maxi(int(M.get("maxLvl", 1)), S["lvl"])
	var heat := heat_of(S.get("cu"))
	var h := roundi((pow(maxf(0, S["st"] - 1), 1.2) * 1.4 + (60 if victory else 0)) * (1 + 0.25 * S["asc"]) * (1 + 0.05 * heat))
	M["honor"] += h
	M["best"] = maxi(M["best"], D.NS if victory else mini(S["st"], D.NS))
	add_tot("runs")
	var ex := ""
	if victory:
		add_tot("clears")
		if heat > int(M["heatMax"]):
			M["heatMax"] = heat
	if S["st"] > D.NS + 1 and S["st"] - 1 > int(M["deep"]):
		M["deep"] = S["st"] - 1
		ex += "[b]New endless record: stage %d.[/b] " % M["deep"]
	var dk := str(S.get("daily", ""))
	if dk == "":
		M["dojo"] = {"asc": int(S["asc"]), "dj": S["dj"].duplicate(), "tl": int(S["tl"])}
	if dk != "" and not M["daily"].has(dk):
		var cleared: int = S["st"] - 1
		M["daily"][dk] = {"st": cleared, "lvl": S["lvl"], "score": daily_score(cleared + 1, S["lvl"]), "name": S["name"]}
		ex += "[b]Daily shrine score: %d[/b] (%d stages, level %d). " % [M["daily"][dk]["score"], cleared, S["lvl"]]
		M["dpost"] = {"day": dk, "player": M["pid"], "name": (str(S["name"]).strip_edges().left(14) if str(S["name"]).strip_edges() != "" else "Nameless"), "score": M["daily"][dk]["score"], "stages": cleared, "lvl": S["lvl"]}
		# keep the last 30 days
		var ks: Array = M["daily"].keys()
		ks.sort()
		while ks.size() > 30:
			M["daily"].erase(ks.pop_front())
	# the five elements: each clear at or above your next ascension masters one more
	var ring := -1
	var gd := int(M.get("godai", 0))
	if victory and gd < D.GODAI.size() and S["asc"] >= gd:
		M["godai"] = gd + 1
		ring = gd
	if victory and int(S["asc"]) >= 7 and not int(M.get("asc7", 0)) and str(S.get("daily", "")) == "":
		M["asc7"] = 1
		ex += "[b]Every ascension is cleared. Curses are open in the Hall.[/b] "
	if victory and S["asc"] == M["ascMax"] and M["ascMax"] < 7:
		M["ascMax"] += 1
		ex += "[b]Ascension %d unlocked.[/b]" % M["ascMax"]
		for u in D.UL:
			if u.get("asc", -1) == M["ascMax"]:
				ex += " Cosmetic unlocked: %s." % u["n"]
	var na := check_ach()
	if na.size():
		ex += ("\n" if ex != "" else "") + ach_txt(na)
	var out := {"h": h, "heat": heat, "ex": ex, "st": S["st"] - 1 if S["st"] > D.NS else S["st"], "wins": S["wins"], "losses": S["losses"], "gd": int(S.get("gd", 0)), "name": S["name"], "lk": S["lk"], "cls": S["cls"], "wr": wr_of(), "ring": ring}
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
	return ((90 + 18 * S["st"]) * gold_mult() + gsec(30)) * asc_p()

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
