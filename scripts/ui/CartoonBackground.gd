class_name CartoonBackground
extends Control
## Procedural vector-drawn cartoony background supporting:
## - "cartoon" / "sunset" / "night": sunny radial sunburst sky + drifting card silhouettes & sparkles
## - "table": warm cartoon wooden-rimmed emerald-teal felt 4-player card tabletop

@export var style_mode: String = "cartoon"

const SKY_PALETTES := {
	"cartoon": {
		"base": Color("#0F74D6"),
		"ray": Color("#2BA6F2"),
		"center": Color("#4FD2FF"),
		"sparkle": Color("#FFE066"),
	},
	"sunset": {
		"base": Color("#D94E4E"),
		"ray": Color("#F78436"),
		"center": Color("#FFD166"),
		"sparkle": Color("#FFF3B0"),
	},
	"night": {
		"base": Color("#1C2352"),
		"ray": Color("#2E3B82"),
		"center": Color("#4A63BF"),
		"sparkle": Color("#64DFDF"),
	},
}

var _anim_t: float = 0.0
var _accent_tint: Color = Color.TRANSPARENT


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_mode(mode: String) -> void:
	style_mode = mode
	queue_redraw()


func set_accent_tint(col: Color) -> void:
	_accent_tint = col
	queue_redraw()


func _process(delta: float) -> void:
	_anim_t += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 1.0 or h <= 1.0:
		return

	if style_mode == "table":
		_draw_card_table(w, h)
	else:
		_draw_sunburst_sky(w, h)


func _draw_sunburst_sky(w: float, h: float) -> void:
	var pal: Dictionary = SKY_PALETTES.get(style_mode, SKY_PALETTES["cartoon"])
	var base_col: Color = pal["base"]
	var ray_col: Color = pal["ray"]
	var center_col: Color = pal["center"]
	var sparkle_col: Color = pal["sparkle"]

	if _accent_tint.a > 0.01:
		ray_col = ray_col.lerp(_accent_tint, 0.14)

	draw_rect(Rect2(Vector2.ZERO, size), base_col)

	var center := Vector2(w * 0.34, h * 0.5)
	var radius := maxf(w, h) * 1.15
	var ray_count := 18
	var spin := _anim_t * 0.045
	for i in range(ray_count):
		var a0 := spin + (TAU / float(ray_count)) * float(i)
		var a1 := a0 + (TAU / float(ray_count)) * 0.48
		var pts := PackedVector2Array([
			center,
			center + Vector2(cos(a0), sin(a0)) * radius,
			center + Vector2(cos(a1), sin(a1)) * radius,
		])
		draw_colored_polygon(pts, Color(ray_col.r, ray_col.g, ray_col.b, 0.42))

	# Soft radial center glow
	for ring in range(4, 0, -1):
		var r := float(ring) * minf(w, h) * 0.17
		draw_circle(center, r, Color(center_col.r, center_col.g, center_col.b, 0.12))

	# Subtle floating card silhouettes
	var cards := [
		Vector3(0.08, 0.25, -0.25),
		Vector3(0.45, 0.18, 0.22),
		Vector3(0.72, 0.12, 0.35),
		Vector3(0.92, 0.36, -0.2),
		Vector3(0.06, 0.78, 0.3),
		Vector3(0.47, 0.85, -0.18),
		Vector3(0.91, 0.84, 0.24),
	]
	for idx in range(cards.size()):
		var c: Vector3 = cards[idx]
		var bob := sin(_anim_t * 1.1 + float(idx) * 1.3) * 8.0
		var pos := Vector2(w * c.x, h * c.y + bob)
		_draw_ghost_card(pos, Vector2(54, 78), c.z)

	# Playful 4-point cartoon sparkles
	var stars := [
		Vector2(0.14, 0.18), Vector2(0.39, 0.23), Vector2(0.44, 0.60),
		Vector2(0.05, 0.56), Vector2(0.56, 0.09), Vector2(0.84, 0.15),
		Vector2(0.17, 0.90), Vector2(0.51, 0.76),
	]
	for idx in range(stars.size()):
		var sp: Vector2 = stars[idx]
		var pulse := 0.75 + 0.35 * sin(_anim_t * 2.4 + float(idx) * 0.9)
		var pos := Vector2(w * sp.x, h * sp.y)
		_draw_sparkle(pos, 8.5 * pulse, Color(sparkle_col.r, sparkle_col.g, sparkle_col.b, 0.75))


func _draw_ghost_card(center: Vector2, sz: Vector2, angle: float) -> void:
	draw_set_transform(center, angle, Vector2.ONE)
	var rect := Rect2(-sz * 0.5, sz)
	draw_rect(rect, Color(1, 1, 1, 0.08), true)
	draw_rect(rect, Color(1, 1, 1, 0.16), false, 2.5)
	draw_circle(Vector2.ZERO, sz.x * 0.24, Color(1, 1, 1, 0.07))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sparkle(pos: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array([
		pos + Vector2(0, -r),
		pos + Vector2(r * 0.28, -r * 0.28),
		pos + Vector2(r, 0),
		pos + Vector2(r * 0.28, r * 0.28),
		pos + Vector2(0, r),
		pos + Vector2(-r * 0.28, r * 0.28),
		pos + Vector2(-r, 0),
		pos + Vector2(-r * 0.28, -r * 0.28),
	])
	draw_colored_polygon(pts, col)


func _draw_card_table(w: float, h: float) -> void:
	# Outer room backdrop behind table corners
	draw_rect(Rect2(Vector2.ZERO, size), Color("#184E77"))

	# Chunky Cartoon Wooden Table Frame
	var frame_pad := 10.0
	var wood_rect := Rect2(Vector2(frame_pad, frame_pad), Vector2(w - frame_pad * 2.0, h - frame_pad * 2.0))
	var wood_sb := StyleBoxFlat.new()
	wood_sb.bg_color = ThemeManager.TABLE_WOOD
	wood_sb.border_color = ThemeManager.INK_DARK
	wood_sb.set_border_width_all(5)
	wood_sb.set_corner_radius_all(34)
	draw_style_box(wood_sb, wood_rect)

	# Warm wood top highlight bevel
	var wood_hi := StyleBoxFlat.new()
	wood_hi.bg_color = Color.TRANSPARENT
	wood_hi.border_color = Color(ThemeManager.TABLE_WOOD_LIGHT.r, ThemeManager.TABLE_WOOD_LIGHT.g, ThemeManager.TABLE_WOOD_LIGHT.b, 0.65)
	wood_hi.border_width_top = 4
	wood_hi.border_width_left = 3
	wood_hi.border_width_right = 3
	wood_hi.set_corner_radius_all(30)
	draw_style_box(wood_hi, wood_rect.grow(-5.0))

	# Recessed dark-wood inner cushion rim
	var rim_pad := 34.0
	var felt_rect := Rect2(Vector2(rim_pad, rim_pad), Vector2(w - rim_pad * 2.0, h - rim_pad * 2.0))
	var rim_sb := StyleBoxFlat.new()
	rim_sb.bg_color = ThemeManager.TABLE_FELT
	rim_sb.border_color = ThemeManager.TABLE_WOOD_DARK
	rim_sb.set_border_width_all(7)
	rim_sb.set_corner_radius_all(28)
	draw_style_box(rim_sb, felt_rect)

	# Subtle sunburst rays clipped visually inside the felt area
	var center := Vector2(w * 0.5, h * 0.48)
	var inner_felt := felt_rect.grow(-8.0)
	var ray_count := 16
	for i in range(ray_count):
		var a0 := (TAU / float(ray_count)) * float(i)
		var a1 := a0 + (TAU / float(ray_count)) * 0.46
		var p1 := _ray_box_hit(center, Vector2(cos(a0), sin(a0)), inner_felt)
		var p2 := _ray_box_hit(center, Vector2(cos(a1), sin(a1)), inner_felt)
		var pts := PackedVector2Array([center, p1, p2])
		draw_colored_polygon(pts, Color(ThemeManager.TABLE_FELT_RAY.r, ThemeManager.TABLE_FELT_RAY.g, ThemeManager.TABLE_FELT_RAY.b, 0.34))

	# Center table felt glow
	var glow_col := _accent_tint if _accent_tint.a > 0.05 else ThemeManager.TABLE_FELT_RAY
	draw_circle(center, minf(w, h) * 0.29, Color(glow_col.r, glow_col.g, glow_col.b, 0.14))
	draw_circle(center, minf(w, h) * 0.19, Color(1, 1, 1, 0.07))

	# Crisp inner outline of felt cushion
	var felt_outline := StyleBoxFlat.new()
	felt_outline.bg_color = Color.TRANSPARENT
	felt_outline.border_color = ThemeManager.INK_DARK
	felt_outline.set_border_width_all(3)
	felt_outline.set_corner_radius_all(24)
	draw_style_box(felt_outline, felt_rect.grow(-4.0))

	# Corner cartoon wood-grain studs
	var studs := [
		Vector2(24, 24), Vector2(w - 24, 24),
		Vector2(24, h - 24), Vector2(w - 24, h - 24),
	]
	for st in studs:
		draw_circle(st, 6.5, ThemeManager.INK_DARK)
		draw_circle(st, 4.2, ThemeManager.TABLE_WOOD_LIGHT)


func _ray_box_hit(origin: Vector2, dir: Vector2, box: Rect2) -> Vector2:
	var t_min := 10000.0
	if absf(dir.x) > 0.0001:
		var tx1 := (box.position.x - origin.x) / dir.x
		var tx2 := (box.end.x - origin.x) / dir.x
		if tx1 > 0.0:
			t_min = minf(t_min, tx1)
		if tx2 > 0.0:
			t_min = minf(t_min, tx2)
	if absf(dir.y) > 0.0001:
		var ty1 := (box.position.y - origin.y) / dir.y
		var ty2 := (box.end.y - origin.y) / dir.y
		if ty1 > 0.0:
			t_min = minf(t_min, ty1)
		if ty2 > 0.0:
			t_min = minf(t_min, ty2)
	return origin + dir * t_min
