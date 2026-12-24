class_name RealView
extends Control
## One realistic samurai (rendered in 3D, see tools/real_samurai.md): recoloured for a look, with its helmet,
## mask, beard, mantle and back swords laid in by depth, playing its moves. A drop-in for SamuraiView.
## Full figure boxes are 1 : 1.57 (width : height); bust portraits are 84 : 100.

const SHADER := preload("res://shaders/real.gdshader")
const DIR := "res://art/real3d/"

static var meta: Dictionary = {}
static var tex: Texture2D
static var gtex: Texture2D
static var ptex: Texture2D
static var pgtex: Texture2D

var look: Dictionary = {}
var cls := "ronin"
var bust := false
var flip := false
var tint := ""        # "", "foe" or "boss"
var on_stage := false
var glow: Array = []   # kago light: [colour, colour, strength] (see StageFX.kago_light)
var yokai := ""        # "tengu", "karasu" or "kitsune" for a masked spirit

var anim := "idle"
var frame := 0
var _acc := 0.0
var mat: ShaderMaterial
var smat: ShaderMaterial
var amat: ShaderMaterial
var layers: Array = []
var _parts := ["", "", "", ""]

class Layer extends Control:
	var view
	var kind := ""
	func _draw() -> void:
		view.draw_layer(self, kind)

static func load_data() -> void:
	if not meta.is_empty():
		return
	var f := FileAccess.open(DIR + "real.json", FileAccess.READ)
	meta = JSON.parse_string(f.get_as_text())
	tex = load(DIR + "body.webp")
	gtex = load(DIR + "body_g.webp")
	ptex = load(DIR + "parts.webp")
	pgtex = load(DIR + "parts_g.webp")

static func make(l: Dictionary, c: String, w: float, is_bust := false, t := "", flipped := false, stage := false) -> RealView:
	load_data()
	var v := RealView.new()
	v.look = l
	v.cls = c if c != "" else "ronin"
	v.bust = is_bust
	v.tint = t
	v.flip = flipped
	v.on_stage = stage
	v.custom_minimum_size = Vector2(w, w * (100.0 / 84.0 if is_bust else 1.57))
	return v

## A spirit rival (tengu, crow tengu or fox) wears its mask over a plain look.
static func make_yokai(kind: String, l: Dictionary, w: float, flipped := false, stage := false) -> RealView:
	var v := make(l, "ronin", w, false, "foe", flipped, stage)
	v.yokai = kind
	return v

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = not on_stage
	for k in ["halo", "aura", "shadow", "body"]:
		var L := Layer.new()
		L.view = self
		L.kind = k
		L.mouse_filter = Control.MOUSE_FILTER_IGNORE
		L.set_anchors_preset(Control.PRESET_FULL_RECT)
		L.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(L)
		layers.append(L)
	_build()

## Re-reads the look (after customising) and redraws.
func refresh(l: Dictionary, c := "") -> void:
	look = l
	if c != "":
		cls = c
	_build()

# ---------- the look ----------
static func hexc(h, d := "#888888") -> Color:
	return Color.html(str(h if h != null else d))

static func mixc(a: Color, b: Color, t: float) -> Color:
	return Color(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t)

func outfit() -> String:
	var ou := int(look.get("o", 0))
	return ["ronin", "bushi", "merchant"][ou - 1] if ou else cls

func head_name() -> String:
	if yokai != "":
		return yokai
	var h := clampi(int(look.get("h", 3)), 0, 3)
	var m := 1 if int(look.get("m", 0)) else 0
	if h == 0:
		return "h0m%d" % m
	if h == 3:
		return "h3m%dx%d" % [m, 1 if int(look.get("x", 0)) else 0]
	return "h%dm%dc%d" % [h, m, clampi(int(look.get("cr", 0)), 0, 2)]

func colours() -> Dictionary:
	var A := hexc(look.get("a"), "#a3262a")
	var C := hexc(look.get("c"), "#d9b24c")
	var Sk := hexc(look.get("s"), "#f1d2b3")
	var ot := outfit()
	var T := {}
	T[1] = mixc(A, Color.BLACK, 0.1)
	T[2] = mixc(C, Color8(70, 68, 74), 0.55)
	T[3] = mixc(mixc(A, C, 0.5), Color8(24, 22, 28), 0.6)
	T[4] = Sk
	T[9] = mixc(C, Color8(30, 26, 34), 0.3)
	T[11] = Color8(206, 200, 192) if int(look.get("fh", 0)) == 6 else Color8(38, 30, 30)
	if ot == "bushi":
		T[2] = mixc(A, Color8(40, 40, 48), 0.5)
		T[3] = Color8(46, 48, 56)
	elif ot == "merchant":
		T[2] = mixc(C, Color8(230, 220, 200), 0.35)
		T[3] = Color8(120, 88, 40)
	var fn := int(look.get("fn", 0))
	if fn == 1:
		T[5] = Color8(196, 150, 58)
		T[6] = Color8(240, 205, 110)
	elif fn == 2:
		T[5] = Color8(22, 20, 34)
		T[3] = Color8(110, 24, 40)
	if tint == "boss":
		T[3] = mixc(T[3], Color8(120, 20, 24), 0.4)
	return {"T": T, "ot": ot, "C": C}

func _build() -> void:
	var pl := colours()
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	var tg := PackedVector3Array()
	var hs := PackedFloat32Array()
	var rl := PackedFloat32Array()
	tg.resize(12)
	hs.resize(12)
	rl.resize(12)
	var ref: Dictionary = meta["ref"]
	for g in 12:
		var k := str(g)
		if pl["T"].has(g) and ref.has(k):
			var t: Color = pl["T"][g]
			tg[g] = Vector3(t.r, t.g, t.b)
			hs[g] = 1.0
			rl[g] = float(ref[k])
	mat.set_shader_parameter("tgt", tg)
	mat.set_shader_parameter("has", hs)
	mat.set_shader_parameter("rl", rl)
	var lc: Color = mixc(pl["C"], Color.WHITE, 0.15)
	mat.set_shader_parameter("lace", Vector3(lc.r, lc.g, lc.b))
	mat.set_shader_parameter("gmap", gtex)
	mat.set_shader_parameter("parts", ptex)
	mat.set_shader_parameter("pmap", pgtex)
	mat.set_shader_parameter("bsize", Vector2(tex.get_width(), tex.get_height()))
	mat.set_shader_parameter("psize", Vector2(ptex.get_width(), ptex.get_height()))
	var masked := yokai != "" or int(look.get("m", 0)) != 0
	var fh := int(look.get("fh", 0))
	var beard := ""
	if not masked and fh >= 2:
		beard = ["", "", "b_moustache", "b_goatee", "b_full", "b_long", "b_long"][clampi(fh, 0, 6)]
	_parts = [head_name(), beard, "mantle" if int(look.get("mt", 0)) else "", "swords" if int(look.get("bs", 0)) else ""]
	mat.set_shader_parameter("stub", 0.7 if fh == 1 and not masked else (0.35 if fh >= 2 and not masked else 0.0))
	mat.set_shader_parameter("mk", 0 if masked else int(look.get("mk", 0)))
	var P: Dictionary = meta["parts"]
	var fr: Array = P["face"]
	mat.set_shader_parameter("face_r", Vector4(fr[0], fr[1], fr[2], fr[3]))
	var sr: Array = P["stubble"]
	mat.set_shader_parameter("stub_r", Vector4(sr[0], sr[1], sr[2], sr[3]))
	if glow.size() == 3:
		mat.set_shader_parameter("kg1", Vector3(glow[0].r, glow[0].g, glow[0].b))
		mat.set_shader_parameter("kg2", Vector3(glow[1].r, glow[1].g, glow[1].b))
		mat.set_shader_parameter("kga", glow[2])
	smat = mat.duplicate()
	smat.set_shader_parameter("kga", 0.0)
	smat.set_shader_parameter("silhouette", Color(0.86, 0.12, 0.12, 0.55) if tint == "boss" else Color(0, 0, 0, 0.3))
	amat = null
	if int(look.get("au", 0)):
		amat = mat.duplicate()
		amat.set_shader_parameter("kga", 0.0)
		amat.set_shader_parameter("silhouette", Color(0.56, 0.83, 1.0, 0.16))
	if layers.size() == 4:
		layers[3].material = mat
		layers[2].material = smat
		layers[1].material = amat
	_set_frame()

# ---------- frames ----------
func anim_data() -> Dictionary:
	var A: Dictionary = meta["anims"]
	return A.get(anim, A["idle"])

func cur() -> Array:
	var f: Array = anim_data()["f"]
	return f[clampi(frame, 0, f.size() - 1)]

func _set_frame() -> void:
	var fr := cur()
	var pose: Dictionary = meta["poses"][fr[0]]
	var r: Array = pose["r"]
	var drop := float(pose["drop"])
	mat.set_shader_parameter("cell", Vector4(r[0], r[1], r[4], r[5]))
	var P: Dictionary = meta["parts"]
	var prs := PackedVector4Array()
	var pos := PackedVector2Array()
	var on := PackedFloat32Array()
	for i in 4:
		var n: String = _parts[i]
		if n != "" and P.has(n):
			var q: Array = P[n]
			prs.append(Vector4(q[0], q[1], q[2], q[3]))
			pos.append(Vector2(q[4], q[5] + drop))
			on.append(1.0)
		else:
			prs.append(Vector4.ZERO)
			pos.append(Vector2.ZERO)
			on.append(0.0)
	var fo: Array = P["face"]
	var so: Array = P["stubble"]
	for m in [mat, smat, amat]:
		if m == null:
			continue
		m.set_shader_parameter("cell", Vector4(r[0], r[1], r[4], r[5]))
		m.set_shader_parameter("pr", prs)
		m.set_shader_parameter("po", pos)
		m.set_shader_parameter("pon", on)
		m.set_shader_parameter("face_o", Vector2(fo[4], fo[5] + drop))
		m.set_shader_parameter("stub_o", Vector2(so[4], so[5] + drop))
	for L in layers:
		L.queue_redraw()

## Plays a move once (attack1/2/3, block, hurt), then goes back to idle; "dead" ends on the ground.
func play(a: String) -> void:
	if not meta["anims"].has(a):
		return
	if anim == "dead" and a != "idle":
		return
	anim = a
	frame = 0
	_acc = 0.0
	_set_frame()

func _process(delta: float) -> void:
	var A := anim_data()
	var sp := 1.0
	if on_stage:
		sp = float(maxi(1, int(G.M.get("spd", 1))))
	_acc += delta * sp
	var step := 1.0 / float(A["fps"])
	var moved := false
	while _acc >= step:
		_acc -= step
		frame += 1
		moved = true
		if frame >= (A["f"] as Array).size():
			if A["loop"]:
				frame = 0
			elif anim == "dead":
				frame = (A["f"] as Array).size() - 1
				_acc = 0.0
				break
			else:
				anim = "idle"
				frame = 0
				A = anim_data()
				step = 1.0 / float(A["fps"])
	if moved:
		_set_frame()

## The frame (in rendered pixels) to box transform.
func frame_xform() -> Transform2D:
	var W := size.x
	var H := size.y
	var hd: Array = meta["head"]
	var hp: Array = meta["hip"]
	var feet := float(meta["feet_y"])
	var ppm := float(meta["ppm"])
	var k: float
	var o: Vector2
	if bust:
		k = H / (0.82 * ppm)
		o = Vector2(W * 0.5 - float(hd[0]) * k + 0.03 * ppm * k, H * 0.36 - float(hd[1]) * k)
	else:
		var top := float(hd[1]) - 0.2 * ppm
		k = H * 0.92 / (feet - top)
		o = Vector2(W * 0.5 - float(hp[0]) * k, H - feet * k)
	var t := Transform2D(Vector2(k, 0), Vector2(0, k), o)
	if flip:
		t = Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(W, 0)) * t
	return t

## Where the head is now, in this box (for breath on cold nights).
func mouth_point() -> Vector2:
	var fr := cur()
	var hd: Array = meta["head"]
	var pose: Dictionary = meta["poses"][fr[0]]
	return _pose_xform() * Vector2(float(hd[0]) + 0.1 * float(meta["ppm"]), float(hd[1]) + float(pose["drop"]) + 0.07 * float(meta["ppm"]))

func _pose_xform() -> Transform2D:
	var fr := cur()
	var pv: Array = meta["pivot"]
	var piv := Vector2(pv[0], pv[1])
	var lean := deg_to_rad(float(fr[1]))
	var t := Transform2D(0.0, Vector2(float(fr[2]), float(fr[3])))
	t = t * Transform2D(0.0, piv) * Transform2D(lean, Vector2.ZERO) * Transform2D(0.0, -piv)
	return frame_xform() * t

func draw_layer(ci: CanvasItem, kind: String) -> void:
	var fr := cur()
	var pose: Dictionary = meta["poses"][fr[0]]
	var r: Array = pose["r"]
	var src := Rect2(r[0], r[1], r[2], r[3])
	var dst := Rect2(r[4], r[5], r[2], r[3])
	var base := _pose_xform()
	match kind:
		"halo":
			if int(look.get("sun", 0)):
				var hd: Array = meta["head"]
				var ppm := float(meta["ppm"])
				var c := Vector2(float(hd[0]) - 0.06 * ppm, float(hd[1]) + float(pose["drop"]) + 0.12 * ppm)
				ci.draw_set_transform_matrix(base)
				ci.draw_circle(c, 0.36 * ppm, Color(192 / 255.0, 38 / 255.0, 45 / 255.0, 0.88))
				ci.draw_circle(c, 0.27 * ppm, Color(246 / 255.0, 239 / 255.0, 230 / 255.0, 0.22))
		"aura":
			if amat != null:
				for a in 10:
					var ang := a * TAU / 10.0
					ci.draw_set_transform_matrix(Transform2D(0.0, Vector2(cos(ang), sin(ang)) * 4.0) * base)
					ci.draw_texture_rect_region(tex, dst, src)
		"shadow":
			var offs := [Vector2(0, 6)]
			if tint == "boss":
				offs = [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3), Vector2(2, 2), Vector2(-2, 2), Vector2(2, -2), Vector2(-2, -2)]
			for o in offs:
				ci.draw_set_transform_matrix(Transform2D(0.0, o) * base)
				ci.draw_texture_rect_region(tex, dst, src)
		"body":
			ci.draw_set_transform_matrix(base)
			ci.draw_texture_rect_region(tex, dst, src)
