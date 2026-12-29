class_name DrawArrowPointer
extends Control
## Floating glowing 3D golden crystal pointer hovering above the Draw Deck!
## Gently hovers normally and pulses bigger & brighter when urgent (player has no playable cards).

@export var point_angle: float = 1.57 # Points downward onto the Draw Deck
var urgent: bool = true
var _anim_t: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(68, 76)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if visible:
		if PlayerSettings != null and PlayerSettings.reduced_motion:
			if not is_zero_approx(_anim_t):
				_anim_t = 0.0
				queue_redraw()
			return
		_anim_t += delta * (6.8 if urgent else 3.4)
		queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var c := size * 0.5
	var amp := 0.0 if (PlayerSettings != null and PlayerSettings.reduced_motion) else (9.0 if urgent else 4.0)
	var sc := 1.12 if urgent else 0.92
	var center := c + Vector2(0.0, sin(_anim_t) * amp)

	# Soft radiant golden halo behind crystal
	draw_circle(center, 28.0 * sc, Color(1.0, 0.88, 0.25, 0.34 if urgent else 0.18))
	draw_circle(center, 18.0 * sc, Color(1.0, 0.96, 0.65, 0.28))

	draw_set_transform(center, 0.0, Vector2(sc, sc))

	# 3D-faceted golden diamond crystal pointing straight down onto the Draw Deck
	var crystal := PackedVector2Array([
		Vector2(0, 28),
		Vector2(-19, -4),
		Vector2(0, -24),
		Vector2(19, -4),
	])
	# Drop shadow
	var sh := PackedVector2Array()
	for p in crystal:
		sh.append(p + Vector2(2, 4))
	draw_colored_polygon(sh, Color(0.06, 0.1, 0.22, 0.32))

	# Main golden body + right shaded facet + top bright facet
	draw_colored_polygon(crystal, Color("#FFB703"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 28),
		Vector2(0, -4),
		Vector2(19, -4),
	]), Color("#E88A00"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -24),
		Vector2(-19, -4),
		Vector2(0, -4),
	]), Color("#FFF59D"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -24),
		Vector2(0, -4),
		Vector2(19, -4),
	]), Color("#FFE066"))

	# Crisp white-gold inner rim + dark comic outline
	draw_polyline(crystal + PackedVector2Array([crystal[0]]), Color.WHITE, 2.4, true)
	draw_polyline(crystal + PackedVector2Array([crystal[0]]), ThemeManager.INK_DARK, 1.5, true)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
