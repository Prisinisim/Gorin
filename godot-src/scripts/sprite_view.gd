class_name SpriteView
extends Control
## One CraftPix pixel rival (D.FTR), playing its animations from art/fighters/<id>/<anim>.png.
## Each picture is a strip of 128px square frames with the fighter standing at the foot.
## The box is 1 : 1.57 like a full painted samurai; the frame is drawn 2.2 box widths wide
## so the rivals stand as tall as the samurai (the same sizes as .spr in css/style.css).

var fid := "sam"
var hue := 0.0
var flip := false
var on_stage := false

var anim := "idle"
var frame := 0
var ticks := 0
var _acc := 0.0
var tex := {}

## Inks the pixel sprite to sit with the painted art: softer colours on warm paper tones and a
## dark brush outline. "hue" still turns the colours for rivals saved before this change.
const HUE_SHADER := """
shader_type canvas_item;
uniform float hue = 0.0;
varying vec4 vcol;
void vertex() { vcol = COLOR; }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float a = radians(hue);
	float co = cos(a);
	float si = sin(a);
	mat3 m = mat3(
		vec3(0.213 + co * 0.787 - si * 0.213, 0.213 - co * 0.213 + si * 0.143, 0.213 - co * 0.213 - si * 0.787),
		vec3(0.715 - co * 0.715 - si * 0.715, 0.715 + co * 0.285 + si * 0.140, 0.715 - co * 0.715 + si * 0.715),
		vec3(0.072 - co * 0.072 + si * 0.928, 0.072 - co * 0.072 - si * 0.283, 0.072 + co * 0.928 + si * 0.072));
	vec3 rgb = clamp(m * c.rgb, 0.0, 1.0);
	float l = dot(rgb, vec3(0.299, 0.587, 0.114));
	rgb = mix(vec3(l), rgb, 0.7) * vec3(1.05, 0.97, 0.86);
	// a dark ink line just outside the figure
	vec2 px = TEXTURE_PIXEL_SIZE;
	float n = 0.0;
	n = max(n, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
	n = max(n, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
	n = max(n, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
	n = max(n, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
	vec4 ink = vec4(0.16, 0.08, 0.06, 0.85 * n);
	vec4 o = mix(ink, vec4(rgb, 1.0), c.a);
	o.a = max(c.a, ink.a);
	COLOR = o * vcol;
}
"""
static var _shader: Shader

static func make(id: String, w: float, h := 0.0, flipped := false, stage := false) -> SpriteView:
	var v := SpriteView.new()
	v.fid = id
	v.hue = h
	v.flip = flipped
	v.on_stage = stage
	v.custom_minimum_size = Vector2(w, w * 1.57)
	return v

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = not on_stage
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if true:
		if _shader == null:
			_shader = Shader.new()
			_shader.code = HUE_SHADER
		var m := ShaderMaterial.new()
		m.shader = _shader
		m.set_shader_parameter("hue", hue)
		material = m

func frames(a: String) -> int:
	return int(D.FTR[fid]["a"].get(a, 0))

func _tex(a: String) -> Texture2D:
	if not tex.has(a):
		tex[a] = load("res://art/fighters/%s/%s.png" % [fid, a])
	return tex[a]

## Where the body stands across the first idle frame, 0 to 1: the middle of its opaque pixels,
## counted per column, so a long blade or bow doesn't pull it off centre. Worked out once per rival.
static var _bx := {}
func _body_x(id: String) -> float:
	if _bx.has(id):
		return _bx[id]
	var c := 0.5
	var t := _tex("idle")
	var img: Image = t.get_image() if t else null
	if img:
		if img.is_compressed():
			img.decompress()
		var n := maxi(1, frames("idle"))
		var fw := img.get_width() / n
		var cols := []
		var tot := 0
		for x in fw:
			var k := 0
			for y in range(0, img.get_height(), 2):
				if img.get_pixel(x, y).a > 0.5:
					k += 1
			cols.append(k)
			tot += k
		var acc := 0
		for x in fw:
			acc += cols[x]
			if acc * 2 >= tot:
				c = (x + 0.5) / fw
				break
	_bx[id] = c
	return c

## Plays an animation once (attack1/2/3, block, hurt), then goes back to idle. "dead" holds its last frame.
func play(a: String) -> void:
	if frames(a) == 0 or anim == "dead":
		return
	anim = a
	frame = -1
	ticks = 0
	queue_redraw()

func _process(delta: float) -> void:
	_acc += delta
	while _acc >= 1.0 / 12.0:
		_acc -= 1.0 / 12.0
		_tick()

func _tick() -> void:
	var n := frames(anim)
	ticks += 1
	if anim == "idle" and ticks % 2 and frame >= 0:
		return
	frame += 1
	if frame >= n:
		if anim == "dead":
			frame = n - 1
			return
		elif anim == "idle":
			frame = 0
		else:
			anim = "idle"
			frame = 0
	queue_redraw()

func _draw() -> void:
	var t := _tex(anim)
	if t == null:
		return
	var n := maxi(1, frames(anim))
	var fsz := float(t.get_width()) / n
	var f := clampi(frame, 0, n - 1)
	var W := size.x
	var side := 2.2 * W
	var dst := Rect2(-0.49 * W, size.y - side, side, side)
	if not on_stage:
		# on a card the box is narrow, so stand the body itself in the middle (a sword or bow
		# held out to one side would otherwise push the figure half out of the box)
		dst.position.x = W * 0.5 - _body_x(fid) * side
	if flip:
		draw_set_transform(Vector2(W, 0), 0.0, Vector2(-1, 1))
	draw_texture_rect_region(t, dst, Rect2(f * fsz, 0, fsz, t.get_height()))
