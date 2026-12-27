class_name CartoonBackground
extends Control
## Procedural vector-drawn cartoony background supporting:
## - "cartoon" / "sunset" / "night": sunny radial sunburst sky + drifting card silhouettes & sparkles
## - "table": seated first-person trapezoidal perspective wooden-rimmed felt card table
##            supporting PlayerSettings.table_felt ("emerald" | "royal" | "arcade")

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

const FELT_PALETTES := {
	"emerald": {
		"room": Color("#144D78"),
		"felt": Color("#179E7B"),
		"ray": Color("#24BA92"),
		"cushion": Color("#0E6E54"),
	},
	"royal": {
		"room": Color("#0E2954"),
		"felt": Color("#1A66B8"),
		"ray": Color("#2A84DE"),
		"cushion": Color("#0F427D"),
	},
	"arcade": {
		"room": Color("#1B143D"),
		"felt": Color("#4B2E83"),
		"ray": Color("#6442A8"),
		"cushion": Color("#2E1959"),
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
		_draw_seated_card_table(w, h)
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

	for ring in range(4, 0, -1):
		var r := float(ring) * minf(w, h) * 0.17
		draw_circle(center, r, Color(center_col.r, center_col.g, center_col.b, 0.12))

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


func _draw_seated_card_table(w: float, h: float) -> void:
	var felt_key := PlayerSettings.table_felt if PlayerSettings != null else "emerald"
	var fp: Dictionary = FELT_PALETTES.get(felt_key, FELT_PALETTES["emerald"])
	var room_col: Color = fp["room"]
	var felt_col: Color = fp["felt"]
	var ray_col: Color = fp["ray"]
	var cushion_col: Color = fp["cushion"]

	# Cozy room backdrop behind top corners
	draw_rect(Rect2(Vector2.ZERO, size), room_col)

	# Seated first-person trapezoidal wooden table (narrower across top, wider at bottom foreground!)
	var top_inset := w * 0.068
	var bot_inset := w * 0.004
	var top_y := h * 0.028
	var bot_y := h * 0.992

	var wood_outer := PackedVector2Array([
		Vector2(top_inset, top_y),
		Vector2(w - top_inset, top_y),
		Vector2(w - bot_inset, bot_y),
		Vector2(bot_inset, bot_y),
	])
	draw_colored_polygon(wood_outer, ThemeManager.TABLE_WOOD)
	draw_polyline(_close_poly(wood_outer), ThemeManager.INK_DARK, 5.5, true)

	# Warm wood upper specular bevel
	var wood_hi := PackedVector2Array([
		Vector2(top_inset + 7.0, top_y + 6.0),
		Vector2(w - top_inset - 7.0, top_y + 6.0),
		Vector2(w - bot_inset - 8.0, bot_y - 6.0),
		Vector2(bot_inset + 8.0, bot_y - 6.0),
	])
	draw_polyline(_close_poly(wood_hi), Color(ThemeManager.TABLE_WOOD_LIGHT.r, ThemeManager.TABLE_WOOD_LIGHT.g, ThemeManager.TABLE_WOOD_LIGHT.b, 0.72), 4.0, true)

	# Recessed dark-wood inner cushion lip
	var felt_top_in := w * 0.098
	var felt_bot_in := w * 0.044
	var felt_top_y := h * 0.088
	var felt_bot_y := h * 0.916

	var lip_poly := PackedVector2Array([
		Vector2(felt_top_in - 6.0, felt_top_y - 6.0),
		Vector2(w - felt_top_in + 6.0, felt_top_y - 6.0),
		Vector2(w - felt_bot_in + 7.0, felt_bot_y + 6.0),
		Vector2(felt_bot_in - 7.0, felt_bot_y + 6.0),
	])
	draw_colored_polygon(lip_poly, ThemeManager.TABLE_WOOD_DARK)
	draw_polyline(_close_poly(lip_poly), ThemeManager.INK_DARK, 3.2, true)

	# Felt play surface polygon
	var felt_poly := PackedVector2Array([
		Vector2(felt_top_in, felt_top_y),
		Vector2(w - felt_top_in, felt_top_y),
		Vector2(w - felt_bot_in, felt_bot_y),
		Vector2(felt_bot_in, felt_bot_y),
	])
	draw_colored_polygon(felt_poly, felt_col)

	# Inner top-edge cushion shadow for seated 3D depth
	var top_shadow := PackedVector2Array([
		Vector2(felt_top_in, felt_top_y),
		Vector2(w - felt_top_in, felt_top_y),
		Vector2(w - felt_top_in + 4.0, felt_top_y + 22.0),
		Vector2(felt_top_in - 4.0, felt_top_y + 22.0),
	])
	draw_colored_polygon(top_shadow, Color(cushion_col.r, cushion_col.g, cushion_col.b, 0.45))

	# Subtle sunburst rays clipped cleanly inside the trapezoidal felt
	var center := Vector2(w * 0.5, h * 0.45)
	var ray_count := 16
	for i in range(ray_count):
		var a0 := (TAU / float(ray_count)) * float(i)
		var a1 := a0 + (TAU / float(ray_count)) * 0.46
		var p1 := _ray_convex_hit(center, Vector2(cos(a0), sin(a0)), felt_poly)
		var p2 := _ray_convex_hit(center, Vector2(cos(a1), sin(a1)), felt_poly)
		draw_colored_polygon(PackedVector2Array([center, p1, p2]), Color(ray_col.r, ray_col.g, ray_col.b, 0.28))

	# Center active-color felt glow
	var glow_col := _accent_tint if _accent_tint.a > 0.05 else ray_col
	draw_circle(center, minf(w, h) * 0.30, Color(glow_col.r, glow_col.g, glow_col.b, 0.14))
	draw_circle(center, minf(w, h) * 0.19, Color(1, 1, 1, 0.07))

	# Crisp comic ink outline on inner felt rim
	draw_polyline(_close_poly(felt_poly), ThemeManager.INK_DARK, 3.0, true)

	# Decorative cartoon brass corner studs on the wooden frame
	var studs := [
		Vector2(top_inset + 14.0, top_y + 14.0),
		Vector2(w - top_inset - 14.0, top_y + 14.0),
		Vector2(bot_inset + 20.0, bot_y - 16.0),
		Vector2(w - bot_inset - 20.0, bot_y - 16.0),
	]
	for st in studs:
		draw_circle(st, 6.0, ThemeManager.INK_DARK)
		draw_circle(st, 3.8, ThemeManager.TABLE_WOOD_LIGHT)


func _close_poly(pts: PackedVector2Array) -> PackedVector2Array:
	var closed := PackedVector2Array(pts)
	if not pts.is_empty():
		closed.append(pts[0])
	return closed


func _ray_convex_hit(origin: Vector2, dir: Vector2, poly: PackedVector2Array) -> Vector2:
	var best_t := 10000.0
	var n := poly.size()
	for i in range(n):
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var e := b - a
		var denom := dir.x * e.y - dir.y * e.x
		if absf(denom) < 0.00001:
			continue
		var diff := a - origin
		var t := (diff.x * e.y - diff.y * e.x) / denom
		var u := (diff.x * dir.y - diff.y * dir.x) / denom
		if t > 0.0 and u >= -0.001 and u <= 1.001 and t < best_t:
			best_t = t
	return origin + dir * best_t
