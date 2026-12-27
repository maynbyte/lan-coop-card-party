class_name CartoonStarburstButton
extends Control
## Juicy golden comic starburst UNO! shout button with animated pulse & click press.

signal pressed()

var label_text: String = "UNO!"
var is_active: bool = true
var _pulse: float = 0.0
var _hovered: bool = false
var _btn: Button


func _init() -> void:
	custom_minimum_size = Vector2(142, 112)


func _ready() -> void:
	_btn = Button.new()
	_btn.flat = true
	_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		_btn.add_theme_stylebox_override(s, empty)
	_btn.mouse_entered.connect(func(): _hovered = true; queue_redraw())
	_btn.mouse_exited.connect(func(): _hovered = false; queue_redraw())
	_btn.pressed.connect(_on_pressed)
	add_child(_btn)


func set_active(active: bool) -> void:
	is_active = active
	if _btn != null:
		_btn.disabled = not active
	queue_redraw()


func _process(delta: float) -> void:
	if is_active:
		_pulse += delta * 5.0
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var rx := size.x * 0.45
	var ry := size.y * 0.44
	var scale_boost := 1.0 + (0.06 * sin(_pulse) if is_active else 0.0) + (0.05 if _hovered and is_active else 0.0)
	var spikes := 14

	var outer_pts := PackedVector2Array()
	var inner_pts := PackedVector2Array()
	for i in range(spikes * 2):
		var a := (TAU / float(spikes * 2)) * float(i) - 0.12
		var mult := 1.0 if (i % 2) == 0 else 0.66
		var p_out := c + Vector2(cos(a) * rx * mult * scale_boost, sin(a) * ry * mult * scale_boost)
		var p_in := c + Vector2(cos(a) * rx * mult * scale_boost * 0.84, sin(a) * ry * mult * scale_boost * 0.84)
		outer_pts.append(p_out)
		inner_pts.append(p_in)

	var alpha := 1.0 if is_active else 0.42
	# Drop shadow
	var shadow_pts := PackedVector2Array()
	for p in outer_pts:
		shadow_pts.append(p + Vector2(0, 5))
	draw_colored_polygon(shadow_pts, Color(0.08, 0.12, 0.24, 0.35 * alpha))

	# Outer orange-gold starburst + dark outline
	var outer_col := Color("#FF9F1C", alpha) if is_active else Color("#8E9AAF", alpha)
	var inner_col := Color("#FFE066", alpha) if is_active else Color("#B8C0CC", alpha)
	draw_colored_polygon(outer_pts, outer_col)
	draw_polyline(outer_pts + PackedVector2Array([outer_pts[0]]), Color(ThemeManager.INK_DARK.r, ThemeManager.INK_DARK.g, ThemeManager.INK_DARK.b, alpha), 4.0, true)
	draw_colored_polygon(inner_pts, inner_col)

	# Bold tilted comic "UNO!" text
	draw_set_transform(c, -0.14, Vector2(scale_boost, scale_boost))
	var font := ThemeDB.fallback_font
	var fsize := 30
	var tsz := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
	var tpos := Vector2(-tsz.x * 0.5, tsz.y * 0.30)
	draw_string_outline(font, tpos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 9, Color(ThemeManager.INK_DARK.r, ThemeManager.INK_DARK.g, ThemeManager.INK_DARK.b, alpha))
	draw_string(font, tpos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.95, 0.18, 0.18, alpha) if is_active else Color(0.95, 0.95, 0.98, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _on_pressed() -> void:
	if not is_active:
		return
	pivot_offset = size * 0.5
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.18, 1.18), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, 0.12)
	pressed.emit()
