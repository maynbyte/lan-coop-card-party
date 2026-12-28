class_name CartoonBackground
extends Control
## Procedural vector-drawn cartoony background supporting:
## - "cartoon" / "sunset" / "night": sunny radial sunburst sky + drifting puffy cartoon clouds + rolling island hills
## - "table": vibrant circular miniature Island Globe Arena matching the cartoony 3D island aesthetic
##            (ocean, drifting clouds, sunlit island tabletop, stylized trees/bushes, sculpted embossed "UNO" center)
##            supporting PlayerSettings.table_felt ("emerald" | "royal" | "arcade")

@export var style_mode: String = "cartoon"

const SKY_PALETTES := {
	"cartoon": {
		"base": Color("#148CE8"),
		"ray": Color("#38B6FF"),
		"center": Color("#7BE8FF"),
		"sparkle": Color("#FFE066"),
		"cloud": Color(1.0, 1.0, 1.0, 0.80),
		"hill_back": Color("#55C83B"),
		"hill_front": Color("#84E543"),
	},
	"sunset": {
		"base": Color("#D94E4E"),
		"ray": Color("#F78436"),
		"center": Color("#FFD166"),
		"sparkle": Color("#FFF3B0"),
		"cloud": Color(1.0, 0.92, 0.82, 0.72),
		"hill_back": Color("#B84A39"),
		"hill_front": Color("#E07A3F"),
	},
	"night": {
		"base": Color("#141B42"),
		"ray": Color("#263473"),
		"center": Color("#465EB5"),
		"sparkle": Color("#64DFDF"),
		"cloud": Color(0.66, 0.78, 1.0, 0.22),
		"hill_back": Color("#1D523A"),
		"hill_front": Color("#2A724F"),
	},
}

const ISLAND_PALETTES := {
	"emerald": {
		"ocean_outer": Color("#0F6AC9"),
		"ocean_mid": Color("#1CA9F5"),
		"ocean_glow": Color("#5CE6FF"),
		"cliff": Color("#2D9436"),
		"grass_outer": Color("#56BE32"),
		"grass_mid": Color("#85DD38"),
		"grass_hi": Color("#B6F247"),
		"emboss_shadow": Color("#4EA92A"),
		"emboss_top": Color("#99EC42"),
		"tree_dark": Color("#389C2F"),
		"tree_light": Color("#6AD642"),
	},
	"royal": {
		"ocean_outer": Color("#0B2A63"),
		"ocean_mid": Color("#1662BA"),
		"ocean_glow": Color("#4FC3FF"),
		"cliff": Color("#1B5896"),
		"grass_outer": Color("#2178C4"),
		"grass_mid": Color("#389BE8"),
		"grass_hi": Color("#6EC4FF"),
		"emboss_shadow": Color("#1A66AD"),
		"emboss_top": Color("#5CB5F8"),
		"tree_dark": Color("#1C5FA6"),
		"tree_light": Color("#4BA6F5"),
	},
	"arcade": {
		"ocean_outer": Color("#1B1042"),
		"ocean_mid": Color("#3B1F7A"),
		"ocean_glow": Color("#7A49D9"),
		"cliff": Color("#4E2285"),
		"grass_outer": Color("#6B32B0"),
		"grass_mid": Color("#8949D6"),
		"grass_hi": Color("#AE72F7"),
		"emboss_shadow": Color("#5B2899"),
		"emboss_top": Color("#9F62ED"),
		"tree_dark": Color("#562296"),
		"tree_light": Color("#9D5EF0"),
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
		_draw_island_arena(w, h)
	else:
		_draw_sunburst_sky(w, h)


func _draw_sunburst_sky(w: float, h: float) -> void:
	var pal: Dictionary = SKY_PALETTES.get(style_mode, SKY_PALETTES["cartoon"])
	var base_col: Color = pal["base"]
	var ray_col: Color = pal["ray"]
	var center_col: Color = pal["center"]
	var sparkle_col: Color = pal["sparkle"]
	var cloud_col: Color = pal["cloud"]

	if _accent_tint.a > 0.01:
		ray_col = ray_col.lerp(_accent_tint, 0.14)

	draw_rect(Rect2(Vector2.ZERO, size), base_col)

	var center := Vector2(w * 0.30, h * 0.45)
	var radius := maxf(w, h) * 1.18
	var ray_count := 16
	var spin := _anim_t * 0.042
	for i in range(ray_count):
		var a0 := spin + (TAU / float(ray_count)) * float(i)
		var a1 := a0 + (TAU / float(ray_count)) * 0.46
		var pts := PackedVector2Array([
			center,
			center + Vector2(cos(a0), sin(a0)) * radius,
			center + Vector2(cos(a1), sin(a1)) * radius,
		])
		draw_colored_polygon(pts, Color(ray_col.r, ray_col.g, ray_col.b, 0.42))

	for ring in range(4, 0, -1):
		var r := float(ring) * minf(w, h) * 0.18
		draw_circle(center, r, Color(center_col.r, center_col.g, center_col.b, 0.13))

	# Drifting puffy cartoon clouds
	for ci in range(4):
		var speed := 14.0 if (ci % 2 == 0) else 9.0
		var cx := fmod(_anim_t * speed + float(ci) * (w * 0.31), w + 180.0) - 90.0
		var cy := h * (0.14 + float(ci % 3) * 0.13)
		_draw_cloud(Vector2(cx, cy), 34.0 + float(ci % 2) * 10.0, cloud_col)

	# Rolling sunny cartoon island hills along the bottom edge with wildflowers
	var hill_back: Color = pal["hill_back"]
	var hill_front: Color = pal["hill_front"]
	_draw_ellipse_filled(Vector2(w * 0.24, h * 1.03), w * 0.44, h * 0.24, hill_back)
	_draw_ellipse_filled(Vector2(w * 0.78, h * 1.04), w * 0.46, h * 0.25, hill_front)
	_draw_meadow_details(w, h, style_mode)

	var cards := [
		Vector3(0.07, 0.27, -0.25),
		Vector3(0.45, 0.18, 0.22),
		Vector3(0.92, 0.32, -0.2),
		Vector3(0.06, 0.78, 0.3),
		Vector3(0.91, 0.80, 0.24),
	]
	for idx in range(cards.size()):
		var c: Vector3 = cards[idx]
		var bob := sin(_anim_t * 1.1 + float(idx) * 1.3) * 7.0
		var pos := Vector2(w * c.x, h * c.y + bob)
		_draw_ghost_card(pos, Vector2(52, 74), c.z)

	var stars := [
		Vector2(0.14, 0.18), Vector2(0.39, 0.23), Vector2(0.44, 0.60),
		Vector2(0.05, 0.56), Vector2(0.56, 0.09), Vector2(0.84, 0.15),
		Vector2(0.17, 0.88), Vector2(0.51, 0.76),
	]
	for idx in range(stars.size()):
		var sp: Vector2 = stars[idx]
		var pulse := 0.75 + 0.35 * sin(_anim_t * 2.4 + float(idx) * 0.9)
		var pos := Vector2(w * sp.x, h * sp.y)
		_draw_sparkle(pos, 8.5 * pulse, Color(sparkle_col.r, sparkle_col.g, sparkle_col.b, 0.78))


func _draw_island_arena(w: float, h: float) -> void:
	var felt_key := PlayerSettings.table_felt if PlayerSettings != null else "emerald"
	var ip: Dictionary = ISLAND_PALETTES.get(felt_key, ISLAND_PALETTES["emerald"])

	# 1. Vibrant ocean-sky radial backdrop
	draw_rect(Rect2(Vector2.ZERO, size), ip["ocean_outer"])
	var sky_c := Vector2(w * 0.5, h * 0.48)
	draw_circle(sky_c, maxf(w, h) * 0.60, ip["ocean_mid"])
	draw_circle(sky_c, maxf(w, h) * 0.42, Color(ip["ocean_glow"].r, ip["ocean_glow"].g, ip["ocean_glow"].b, 0.52))

	# Soft drifting white cartoon clouds peeking in the 4 ocean corners
	var cloud_col := Color(1.0, 1.0, 1.0, 0.62)
	var drift := sin(_anim_t * 0.45) * 12.0
	_draw_cloud(Vector2(w * 0.07 + drift, h * 0.14), 48.0, cloud_col)
	_draw_cloud(Vector2(w * 0.91 - drift, h * 0.13), 56.0, cloud_col)
	_draw_cloud(Vector2(w * 0.04 - drift * 0.7, h * 0.75), 46.0, cloud_col)
	_draw_cloud(Vector2(w * 0.95 + drift * 0.7, h * 0.77), 52.0, cloud_col)

	# 2. Miniature Circular Island Globe Tabletop
	var island_c := Vector2(w * 0.5, h * 0.57)
	var rx := w * 0.405
	var ry := h * 0.475

	# Water shoreline foam ring
	_draw_ellipse_filled(island_c + Vector2(0, 8), rx * 1.08, ry * 1.08, Color(1, 1, 1, 0.24))

	# Island 3D dark-green cliff underside
	_draw_ellipse_filled(island_c + Vector2(0, 16), rx * 1.015, ry * 1.02, ip["cliff"])

	# Layered sunlit lime-green island surface
	_draw_ellipse_filled(island_c, rx, ry, ip["grass_outer"])
	_draw_ellipse_filled(island_c + Vector2(-w * 0.01, -h * 0.025), rx * 0.91, ry * 0.89, ip["grass_mid"])
	_draw_ellipse_filled(island_c + Vector2(-w * 0.02, -h * 0.065), rx * 0.68, ry * 0.64, ip["grass_hi"])

	# Soft active-color island glow right around center discard pile
	if _accent_tint.a > 0.05:
		_draw_ellipse_filled(Vector2(w * 0.5, h * 0.48), rx * 0.52, ry * 0.44, Color(_accent_tint.r, _accent_tint.g, _accent_tint.b, 0.16))

	# 3. Stylized 3D Cartoon Pine Cones & Bushes around the Island Rim (just like reference!)
	_draw_cone_tree(Vector2(w * 0.22, h * 0.34), 30.0, ip["tree_dark"], ip["tree_light"])
	_draw_cone_tree(Vector2(w * 0.27, h * 0.28), 24.0, ip["tree_dark"], ip["tree_light"])
	_draw_cone_tree(Vector2(w * 0.73, h * 0.30), 28.0, ip["tree_dark"], ip["tree_light"])
	_draw_cone_tree(Vector2(w * 0.79, h * 0.33), 34.0, ip["tree_dark"], ip["tree_light"])

	# Cute round cartoon bush on lower-right rim & left rim
	draw_circle(Vector2(w * 0.86, h * 0.73), 52.0, ip["tree_dark"])
	draw_circle(Vector2(w * 0.85, h * 0.71), 44.0, ip["tree_light"])
	draw_circle(Vector2(w * 0.14, h * 0.66), 34.0, ip["tree_dark"])
	draw_circle(Vector2(w * 0.135, h * 0.645), 28.0, ip["tree_light"])

	# 4. Giant Sculpted Embossed "UNO" Letters on the Island Center!
	var font := ThemeDB.fallback_font
	if font != null:
		var uno_c := Vector2(w * 0.495, h * 0.505)
		var fsize := int(clampf(minf(w, h) * 0.22, 82.0, 140.0))
		var tsz := font.get_string_size("UNO", HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		draw_set_transform(uno_c, -0.32, Vector2.ONE)
		var base_pt := Vector2(-tsz.x * 0.5, tsz.y * 0.30)
		draw_string(font, base_pt + Vector2(0, 11.0), "UNO", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, ip["emboss_shadow"])
		draw_string(font, base_pt, "UNO", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, ip["emboss_top"])
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_ellipse_filled(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var segs := 44
	var pts := PackedVector2Array()
	pts.resize(segs)
	for i in range(segs):
		var a := (TAU / float(segs)) * float(i)
		pts[i] = center + Vector2(cos(a) * rx, sin(a) * ry)
	draw_colored_polygon(pts, col)


func _draw_cloud(pos: Vector2, r: float, col: Color) -> void:
	draw_circle(pos, r, col)
	draw_circle(pos + Vector2(r * 0.68, r * 0.12), r * 0.72, col)
	draw_circle(pos + Vector2(-r * 0.65, r * 0.16), r * 0.66, col)
	draw_circle(pos + Vector2(r * 0.18, -r * 0.25), r * 0.74, col)


func _draw_meadow_details(w: float, h: float, mode: String) -> void:
	var flower_alpha := 0.55 if mode == "night" else 0.92
	var blooms := [
		[Vector2(0.035, 0.91), Color(1.0, 0.85, 0.22, flower_alpha), 5.5],
		[Vector2(0.088, 0.94), Color(1.0, 1.0, 1.0, flower_alpha), 4.8],
		[Vector2(0.145, 0.89), Color(1.0, 0.60, 0.74, flower_alpha), 4.5],
		[Vector2(0.41, 0.95), Color(1.0, 0.92, 0.45, flower_alpha), 4.5],
		[Vector2(0.925, 0.94), Color(1.0, 1.0, 1.0, flower_alpha), 5.0],
		[Vector2(0.962, 0.89), Color(1.0, 0.78, 0.28, flower_alpha), 5.2],
	]
	for b in blooms:
		var p := Vector2(w * b[0].x, h * b[0].y)
		var col: Color = b[1]
		var r: float = b[2]
		for pi in range(5):
			var a := float(pi) * (TAU / 5.0)
			draw_circle(p + Vector2(cos(a), sin(a)) * (r * 0.78), r * 0.52, col)
		draw_circle(p, r * 0.42, Color(1.0, 0.68, 0.12, flower_alpha))


func _draw_cone_tree(base: Vector2, s: float, dark_col: Color, light_col: Color) -> void:
	_draw_ellipse_filled(base + Vector2(4, 5), s * 0.65, s * 0.30, Color(0.06, 0.25, 0.09, 0.28))
	var full := PackedVector2Array([
		base + Vector2(0, -s * 1.45),
		base + Vector2(s * 0.68, 4.0),
		base + Vector2(-s * 0.68, 4.0),
	])
	draw_colored_polygon(full, dark_col)
	var lit := PackedVector2Array([
		base + Vector2(0, -s * 1.45),
		base + Vector2(s * 0.20, 4.0),
		base + Vector2(-s * 0.68, 4.0),
	])
	draw_colored_polygon(lit, light_col)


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
