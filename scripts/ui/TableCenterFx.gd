class_name TableCenterFx
extends Control
## Glowing animated clockwise / counter-clockwise curved turn-direction arrows orbiting the center card piles.

var direction: int = 1 # 1 = clockwise, -1 = counter-clockwise
var ring_color: Color = Color("#B8F7C8")
var _rot: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure(dir: int, col: Color) -> void:
	direction = 1 if dir >= 0 else -1
	ring_color = col.lerp(Color("#D9FFE3"), 0.55)
	queue_redraw()


func _process(delta: float) -> void:
	_rot += delta * 0.55 * float(direction)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var rx := minf(size.x * 0.44, 215.0)
	var ry := minf(size.y * 0.44, 128.0)
	if rx < 40.0 or ry < 30.0:
		return

	# Draw two sweeping curved arcs with arrowheads on opposite sides
	for arc_idx in range(2):
		var start_ang := _rot + float(arc_idx) * PI
		var sweep := 1.85 * float(direction)
		var segs := 26
		var pts := PackedVector2Array()
		for s in range(segs + 1):
			var t := float(s) / float(segs)
			var a := start_ang + sweep * t
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))

		# Outer soft glow stroke + crisp inner arrow stroke
		draw_polyline(pts, Color(ring_color.r, ring_color.g, ring_color.b, 0.26), 14.0, true)
		draw_polyline(pts, Color(ring_color.r, ring_color.g, ring_color.b, 0.85), 6.0, true)

		# Arrowhead at the leading tip
		var tip: Vector2 = pts[pts.size() - 1]
		var prev: Vector2 = pts[pts.size() - 2]
		var fwd := (tip - prev).normalized()
		var perp := Vector2(-fwd.y, fwd.x)
		var head := PackedVector2Array([
			tip + fwd * 12.0,
			tip - fwd * 8.0 + perp * 12.0,
			tip - fwd * 8.0 - perp * 12.0,
		])
		draw_colored_polygon(head, Color(ring_color.r, ring_color.g, ring_color.b, 0.92))
