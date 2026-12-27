class_name DrawArrowPointer
extends Control
## Chunky bouncing golden cartoon arrow pointing toward the Draw Deck when the player has no playable cards.

@export var point_angle: float = 2.35 # ~135 deg (diagonally down-left toward lower-left Draw Deck)
var _anim_t: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(74, 74)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if visible:
		_anim_t += delta * 6.0
		queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var c := size * 0.5
	var bounce := sin(_anim_t) * 8.0
	var angle := point_angle
	var offset := Vector2(cos(angle), sin(angle)) * bounce
	var center := c + offset

	# Soft golden glow behind the arrow
	draw_circle(center, 31.0, Color(1.0, 0.88, 0.25, 0.24))

	draw_set_transform(center, angle, Vector2.ONE)

	# Chunky comic arrow polygon pointing along +X
	var pts := PackedVector2Array([
		Vector2(-26, -11),
		Vector2(2, -11),
		Vector2(2, -22),
		Vector2(28, 0),
		Vector2(2, 22),
		Vector2(2, 11),
		Vector2(-26, 11),
	])

	# Drop shadow
	var sh_pts := PackedVector2Array()
	for p in pts:
		sh_pts.append(p + Vector2(2, 5))
	draw_colored_polygon(sh_pts, Color(0.06, 0.1, 0.22, 0.34))

	# Main golden-orange fill + inner bright yellow shine + dark comic outline
	draw_colored_polygon(pts, Color("#FFB703"))
	var hi_pts := PackedVector2Array([
		Vector2(-22, -7),
		Vector2(5, -7),
		Vector2(5, -14),
		Vector2(20, 0),
		Vector2(5, 2),
		Vector2(-22, 2),
	])
	draw_colored_polygon(hi_pts, Color("#FFE45E"))
	draw_polyline(pts + PackedVector2Array([pts[0]]), ThemeManager.INK_DARK, 3.8, true)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
