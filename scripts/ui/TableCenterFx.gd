class_name TableCenterFx
extends Control
## Glowing animated clockwise / counter-clockwise curved turn-direction arrows orbiting the center discard pile.
## Supports boost_reverse() for dramatic spinning flare on Reverse card plays!

var direction: int = 1 # 1 = clockwise, -1 = counter-clockwise
var ring_color: Color = Color("#FFE44D")
var _rot: float = 0.0
var _reverse_boost: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure(dir: int, col: Color) -> void:
	direction = 1 if dir >= 0 else -1
	ring_color = col.lerp(Color("#FFF59D"), 0.25)
	queue_redraw()


func boost_reverse() -> void:
	_reverse_boost = 1.6


func _process(delta: float) -> void:
	if PlayerSettings != null and PlayerSettings.reduced_motion:
		if _reverse_boost > 0.0:
			_reverse_boost = maxf(0.0, _reverse_boost - delta * 3.0)
			queue_redraw()
		return
	var speed := 0.72 + _reverse_boost * 4.5
	_rot += delta * speed * float(direction)
	if _reverse_boost > 0.0:
		_reverse_boost = maxf(0.0, _reverse_boost - delta * 1.9)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var rx := minf(size.x * 0.44, 176.0)
	var ry := minf(size.y * 0.44, 108.0)
	if rx < 36.0 or ry < 26.0:
		return

	var glow_alpha := 0.34 + minf(0.36, _reverse_boost * 0.26)
	var core_alpha := 0.84 + minf(0.16, _reverse_boost * 0.14)
	var width_boost := _reverse_boost * 4.0

	# Draw two sweeping curved glowing arrows on opposite sides
	for arc_idx in range(2):
		var start_ang := _rot + float(arc_idx) * PI
		var sweep := 1.68 * float(direction)
		var segs := 28
		var pts := PackedVector2Array()
		for s in range(segs + 1):
			var t := float(s) / float(segs)
			var a := start_ang + sweep * t
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))

		draw_polyline(pts, Color(ring_color.r, ring_color.g, ring_color.b, glow_alpha), 18.0 + width_boost, true)
		draw_polyline(pts, Color(ring_color.r, ring_color.g, ring_color.b, core_alpha), 8.5 + width_boost * 0.5, true)

		# Bold arrowhead at the leading tip
		var tip: Vector2 = pts[pts.size() - 1]
		var prev: Vector2 = pts[pts.size() - 2]
		var fwd := (tip - prev).normalized()
		var perp := Vector2(-fwd.y, fwd.x)
		var head := PackedVector2Array([
			tip + fwd * 16.0,
			tip - fwd * 9.0 + perp * 15.0,
			tip - fwd * 9.0 - perp * 15.0,
		])
		draw_colored_polygon(head, Color(ring_color.r, ring_color.g, ring_color.b, 0.96))
