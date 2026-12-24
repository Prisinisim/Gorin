class_name ShrineView
extends Control
## The customise preview: your samurai glowing on a sacred shrine stone (iwakura, bound with a
## shimenawa rope) under a beam of light from above. Same look as .shrine in css/style.css.
## main.gd keeps it pinned to the top of the screen while you scroll through the options.

const H := 240.0
var vm = null
var t := 0.0
var motes: Array = []
var stone: TextureRect

static func make(l: Dictionary, c: String) -> ShrineView:
	var v := ShrineView.new()
	v.custom_minimum_size = Vector2(0, H)
	v.vm = RealView.make(l, c if c != "" else "ronin", 92, false)
	return v

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	for i in 6:
		motes.append([0.3 + 0.08 * i + randf() * 0.04, randf(), 0.25 + randf() * 0.2, 1.5 + randf() * 1.5])
	stone = TextureRect.new()
	stone.texture = load("res://art/shrine_stone.svg")
	stone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	stone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stone.size = Vector2(190, 190.0 * 124.0 / 240.0)
	add_child(stone)
	vm.name = "fig"
	add_child(vm)
	resized.connect(_place)
	_place()

func _place() -> void:
	stone.position = Vector2((size.x - stone.size.x) / 2.0, H - 4 - stone.size.y)
	var vs: Vector2 = vm.custom_minimum_size
	vm.size = vs
	vm.position = Vector2((size.x - vs.x) / 2.0, H - 66 - vs.y)

## Shows a new look without rebuilding the shrine, so the light keeps its rhythm.
func set_look(l: Dictionary, c: String) -> void:
	vm.refresh(l, c if c != "" else "ronin")

func _process(delta: float) -> void:
	if not visible:
		return
	t += delta
	for m in motes:
		m[1] = fmod(m[1] + delta * m[2], 1.0)
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var r := Rect2(Vector2.ZERO, Vector2(w, H))
	# night sky panel
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#1d1712")
	bg.border_color = UITheme.RIM
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(12)
	draw_style_box(bg, r)
	var top := Color("#3a2c1c")
	var ptsv := PackedVector2Array([Vector2(2, 2), Vector2(w - 2, 2), Vector2(w - 2, H * 0.6), Vector2(2, H * 0.6)])
	draw_polygon(ptsv, PackedColorArray([top, top, Color(top, 0), Color(top, 0)]))
	# beam of light from above
	var cx := w / 2.0
	var pulse := 0.75 + 0.25 * sin(t * TAU / 4.0)
	var hi := Color(1.0, 0.95, 0.75, 0.55 * pulse)
	var lo := Color(1.0, 0.86, 0.5, 0.0)
	var mid := Color(1.0, 0.9, 0.62, 0.3 * pulse)
	draw_polygon(PackedVector2Array([Vector2(cx - 40, 0), Vector2(cx + 40, 0), Vector2(cx + 70, H * 0.55), Vector2(cx - 70, H * 0.55)]),
		PackedColorArray([hi, hi, mid, mid]))
	draw_polygon(PackedVector2Array([Vector2(cx - 70, H * 0.55), Vector2(cx + 70, H * 0.55), Vector2(cx + 110, H - 40), Vector2(cx - 110, H - 40)]),
		PackedColorArray([mid, mid, lo, lo]))
	var core := Color(1, 1, 0.9, 0.35 * pulse)
	draw_polygon(PackedVector2Array([Vector2(cx - 14, 0), Vector2(cx + 14, 0), Vector2(cx + 34, H - 70), Vector2(cx - 34, H - 70)]),
		PackedColorArray([core, core, Color(core, 0), Color(core, 0)]))
	# warm halo where the samurai stands
	var hc := Vector2(cx, H - 50 - 70)
	for i in 10:
		var k := 1.0 - i / 10.0
		draw_circle(hc, 95.0 * k, Color(1.0, 0.82, 0.4, 0.035 * pulse))
	# drifting motes of light
	for m in motes:
		var p := Vector2(w * m[0] + sin(t * m[3] + m[0] * 9.0) * 8.0, 10 + m[1] * 150.0)
		var a := sin(m[1] * PI)
		draw_circle(p, 2.2, Color(1, 0.93, 0.7, 0.8 * a))
		draw_circle(p, 5.0, Color(1, 0.9, 0.6, 0.15 * a))
