class_name SamuraiView
extends Control
## One painted samurai: recoloured for a look, with gear drawn on, playing its animations.
## Full figure boxes are 1 : 1.57 (width : height); bust portraits are 84 : 100.

var look: Dictionary = {}
var cls := "ronin"
var bust := false
var flip := false
var tint := ""        # "", "foe" or "boss"
var on_stage := false
var glow: Array = []   # kago light: [colour, colour, strength] (see StageFX.kago_light)

var anim := "idle"
var frame := 0
var ticks := 0
var _acc := 0.0
var plan: Dictionary
var mat: ShaderMaterial
var layers: Array = []

class Layer extends Control:
	var view
	var kind := ""
	func _draw() -> void:
		view.draw_layer(self, kind)

static func make(l: Dictionary, c: String, w: float, is_bust := false, t := "", flipped := false, stage := false) -> SamuraiView:
	var v := SamuraiView.new()
	v.look = l
	v.cls = c if c != "" else "ronin"
	v.bust = is_bust
	v.tint = t
	v.flip = flipped
	v.on_stage = stage
	v.custom_minimum_size = Vector2(w, w * (100.0 / 84.0 if is_bust else 1.57))
	return v

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = not on_stage
	plan = P.plan(look, cls)
	mat = P.material_for(plan)
	var kinds := ["shadow", "back", "body", "front"]
	for k in kinds:
		var L := Layer.new()
		L.view = self
		L.kind = k
		L.mouse_filter = Control.MOUSE_FILTER_IGNORE
		L.set_anchors_preset(Control.PRESET_FULL_RECT)
		L.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if k == "body":
			L.material = mat
		elif k == "shadow":
			L.material = P.shadow_material(Color(0.86, 0.12, 0.12, 0.55) if tint == "boss" else Color(0, 0, 0, 0.3))
		add_child(L)
		layers.append(L)
	_set_anim_tex()

## Re-reads the look (after customising) and redraws.
func refresh(l: Dictionary, c := "") -> void:
	look = l
	if c != "":
		cls = c
	plan = P.plan(look, cls)
	mat = P.material_for(plan)
	layers[2].material = mat
	_set_anim_tex()

func _set_anim_tex() -> void:
	mat.set_shader_parameter("gmap", P.gtex[anim])
	if glow.size() == 3:
		mat.set_shader_parameter("kg1", Vector3(glow[0].r, glow[0].g, glow[0].b))
		mat.set_shader_parameter("kg2", Vector3(glow[1].r, glow[1].g, glow[1].b))
		mat.set_shader_parameter("kga", glow[2])
	var t: Texture2D = P.tex[anim]
	mat.set_shader_parameter("tsize", Vector2(t.get_width(), t.get_height()))
	_redraw()

func _redraw() -> void:
	for L in layers:
		L.queue_redraw()

## Plays an animation once (attack1/2/3, block), then goes back to idle.
func play(a: String) -> void:
	if not P.tex.has(a):
		return
	anim = a
	frame = -1
	ticks = 0
	_set_anim_tex()

func _process(delta: float) -> void:
	_acc += delta
	while _acc >= 1.0 / 12.0:
		_acc -= 1.0 / 12.0
		_tick()

func _tick() -> void:
	var A: Dictionary = P.anim(anim)
	ticks += 1
	var step := maxi(1, roundi(12.0 / A["fps"]))
	if ticks % step and frame >= 0:
		return
	frame += 1
	if frame >= int(A["n"]):
		if anim == "idle" or A["loop"]:
			frame = 0
		else:
			anim = "idle"
			frame = 0
			_set_anim_tex()
			return
	_redraw()

## Where the 453x300 frame sits inside this box.
func frame_rect() -> Rect2:
	var W := size.x
	var H := size.y
	if bust:
		return Rect2(-0.74 * W, -0.38 * H, 4.0 * W, 4.0 * W / 1.51)
	var fwid := 2.37 * W
	var fht := fwid / 1.51
	return Rect2(-0.235 * W, H - fht, fwid, fht)

func frame_xform() -> Transform2D:
	var r := frame_rect()
	var k := r.size.x / P.fw
	var t := Transform2D(Vector2(k, 0), Vector2(0, k), r.position)
	if flip:
		t = Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(size.x, 0)) * t
	return t

func draw_layer(ci: CanvasItem, kind: String) -> void:
	var A: Dictionary = P.anim(anim)
	var f := clampi(frame, 0, int(A["n"]) - 1)
	var m: Dictionary = A["m"][f]
	var base := frame_xform()
	var src := Rect2(f * P.fw, 0, P.fw, P.fh)
	var dst := Rect2(0, 0, P.fw, P.fh)
	match kind:
		"shadow":
			var offs := [Vector2(0, 6)]
			if tint == "boss":
				offs = [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3), Vector2(2, 2), Vector2(-2, 2), Vector2(2, -2), Vector2(-2, -2)]
			for o in offs:
				ci.draw_set_transform_matrix(Transform2D(0.0, o) * base)
				ci.draw_texture_rect_region(P.tex[anim], dst, src)
		"back":
			ci.draw_set_transform_matrix(base)
			P.gear_behind(ci, plan, m)
		"body":
			ci.draw_set_transform_matrix(base)
			ci.draw_texture_rect_region(P.tex[anim], dst, src)
		"front":
			ci.draw_set_transform_matrix(base)
			P.face_front(ci, plan, anim, f)
			P.gear_front(ci, plan, m, base)
