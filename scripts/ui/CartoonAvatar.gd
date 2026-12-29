class_name CartoonAvatar
extends Control
## Expressive vector-drawn cartoon avatar portrait with 6 selectable character styles:
## 0 = Headphones, 1 = Baseball Cap, 2 = Cool Shades, 3 = Cat-Ear Hoodie, 4 = Star Glasses, 5 = Friendly Bot.
## Supports golden active-turn halo, host crown, selection ring + checkmark, and card-count badge.

const AVATAR_NAMES := [
	"Headphones",
	"Cap",
	"Shades",
	"Cat Hoodie",
	"Star Shades",
	"Bot",
]
const AVATAR_COUNT := 6

var player_name: String = "Player"
var avatar_color: Color = Color("#2398F2")
var avatar_id: int = -1 # 0..5 explicit style, -1 auto from name / is_bot
var is_bot_player: bool = false
var is_host_player: bool = false
var is_active_turn: bool = false
var is_danger_alert: bool = false
var is_eliminated: bool = false
var is_selected: bool = false
var square_tile: bool = false # Glossy rounded-square portrait tile (Island Arena seats!)
var skip_flash: float = 0.0 # > 0 draws red prohibition 🚫 overlay over skipped player
var card_count_badge: int = -1 # >= 0 displays top-right circular count pill
var turn_time_ratio: float = -1.0 # 0.0..1.0 active turn ring driven by host time; < 0 hidden
var turn_urgent: bool = false

var _pulse: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(52, 52)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure(opts: Dictionary) -> void:
	player_name = str(opts.get("name", "Player"))
	avatar_color = Color(str(opts.get("color", "#2398F2")))
	is_bot_player = bool(opts.get("is_bot", false))
	if opts.has("avatar_id"):
		avatar_id = int(opts["avatar_id"])
	else:
		avatar_id = 5 if is_bot_player else (absi(player_name.hash()) % 5)
	is_host_player = bool(opts.get("is_host", false))
	is_active_turn = bool(opts.get("is_turn", false))
	is_danger_alert = bool(opts.get("danger_alert", false))
	is_eliminated = bool(opts.get("eliminated", false))
	is_selected = bool(opts.get("selected", false))
	square_tile = bool(opts.get("square_tile", square_tile))
	card_count_badge = int(opts.get("card_count", -1))
	if opts.has("turn_time_ratio"):
		turn_time_ratio = float(opts["turn_time_ratio"])
	if opts.has("turn_urgent"):
		turn_urgent = bool(opts["turn_urgent"])
	if opts.has("diameter"):
		var d := float(opts["diameter"])
		custom_minimum_size = Vector2(d, d)
	queue_redraw()


func set_turn_countdown(ratio: float, urgent: bool = false) -> void:
	var clamped := clampf(ratio, 0.0, 1.0) if ratio >= 0.0 else -1.0
	if is_equal_approx(turn_time_ratio, clamped) and turn_urgent == urgent:
		return
	turn_time_ratio = clamped
	turn_urgent = urgent
	queue_redraw()


func trigger_skip_flash() -> void:
	skip_flash = 1.35
	queue_redraw()


func _process(delta: float) -> void:
	var needs_draw := false
	var calm := PlayerSettings != null and PlayerSettings.reduced_motion
	if not calm and (is_active_turn or is_selected or is_danger_alert):
		_pulse += delta * (7.5 if is_danger_alert else 4.5)
		needs_draw = true
	if skip_flash > 0.0:
		skip_flash = maxf(0.0, skip_flash - delta * 1.15)
		needs_draw = true
	if needs_draw:
		queue_redraw()


func _resolved_style() -> int:
	if avatar_id >= 0 and avatar_id < AVATAR_COUNT:
		return avatar_id
	if is_bot_player:
		return 5
	return absi(player_name.hash()) % 5


func _draw() -> void:
	var d := minf(size.x, size.y)
	if d <= 4.0:
		return
	var c := size * 0.5
	var r := d * 0.43

	if square_tile:
		var side := d * 0.84
		var tile_rect := Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side))
		var corner := int(clampf(side * 0.20, 10.0, 18.0))
		if is_danger_alert:
			var glow_pad := 5.0 + sin(_pulse) * 2.5
			var g_sb := StyleBoxFlat.new()
			g_sb.bg_color = Color(0.98, 0.18, 0.25, 0.55)
			g_sb.set_corner_radius_all(corner + 5)
			draw_style_box(g_sb, tile_rect.grow(glow_pad))
		elif is_active_turn or is_selected:
			var glow_pad := 4.5 + sin(_pulse) * 2.0
			var g_sb := StyleBoxFlat.new()
			g_sb.bg_color = Color(1.0, 0.84, 0.20, 0.65)
			g_sb.set_corner_radius_all(corner + 5)
			draw_style_box(g_sb, tile_rect.grow(glow_pad))

		var tile_col := Color("#6C757D") if is_eliminated else avatar_color
		var bg_sb := StyleBoxFlat.new()
		bg_sb.bg_color = tile_col
		bg_sb.border_color = Color("#FFF59D") if is_active_turn else Color.WHITE
		bg_sb.set_border_width_all(4)
		bg_sb.set_corner_radius_all(corner)
		bg_sb.shadow_color = Color(0.05, 0.1, 0.24, 0.40)
		bg_sb.shadow_size = 5
		bg_sb.shadow_offset = Vector2(0, 3)
		draw_style_box(bg_sb, tile_rect)

		var inner_sb := StyleBoxFlat.new()
		inner_sb.bg_color = tile_col.lightened(0.32)
		inner_sb.set_corner_radius_all(maxi(4, corner - 3))
		draw_style_box(inner_sb, tile_rect.grow(-5.0))
	else:
		# Pulsing red warning halo when player forgot UNO!, or golden active-turn/selected aura
		if is_danger_alert:
			var glow_r := r + 6.5 + sin(_pulse) * 3.0
			draw_circle(c, glow_r + 4.0, Color(0.95, 0.2, 0.2, 0.48))
			draw_circle(c, glow_r, Color("#FF4D4F"))
		elif is_active_turn or is_selected:
			var glow_r := r + 5.5 + sin(_pulse) * 2.0
			draw_circle(c, glow_r + 2.5, Color(1.0, 0.85, 0.2, 0.35))
			draw_circle(c, glow_r, Color("#FFD43B"))

		# Outer dark comic outline + colored frame ring
		draw_circle(c, r + 3.0, ThemeManager.INK_DARK)
		draw_circle(c, r + 0.5, Color.WHITE if not is_selected else Color("#FFF3B0"))
		var ring_col := Color("#6C757D") if is_eliminated else avatar_color
		draw_circle(c, r - 2.0, ring_col)
		draw_circle(c, r - 5.2, ring_col.lightened(0.45))

	var style := _resolved_style()
	match style:
		0:
			_draw_headphones_kid(c, r * 0.88)
		1:
			_draw_cap_kid(c, r * 0.88)
		2:
			_draw_shades_kid(c, r * 0.88)
		3:
			_draw_cat_hoodie_kid(c, r * 0.88)
		4:
			_draw_star_glasses_kid(c, r * 0.88)
		_:
			_draw_bot_face(c, r * 0.88)

	# Active-turn countdown ring driven by host time
	if is_active_turn and not is_eliminated and turn_time_ratio >= 0.0:
		var ring_r := (d * 0.49) if square_tile else (r + 5.0)
		var ring_w := maxf(3.5, d * 0.068)
		var track_col := Color(0.08, 0.13, 0.25, 0.58)
		draw_arc(c, ring_r, 0.0, TAU, 36, track_col, ring_w + 1.5, true)
		var ratio := clampf(turn_time_ratio, 0.0, 1.0)
		if ratio > 0.005:
			var ring_col := Color("#36C94E")
			if turn_urgent or ratio <= 0.25:
				ring_col = Color("#FF3B3B")
			elif ratio <= 0.50:
				ring_col = Color("#FF941A")
			else:
				ring_col = Color("#FFD43B")
			var start_a := -PI * 0.5
			var end_a := start_a + TAU * ratio
			draw_arc(c, ring_r, start_a, end_a, maxi(8, int(ceil(36.0 * ratio))), ring_col, ring_w, true)

	# Host golden crown on top-left
	if is_host_player:
		var cr := Vector2(c.x - r * 0.62, c.y - r * 0.72)
		var pts := PackedVector2Array([
			cr + Vector2(-7, 4),
			cr + Vector2(-8, -4),
			cr + Vector2(-2.5, 0),
			cr + Vector2(0, -6.5),
			cr + Vector2(2.5, 0),
			cr + Vector2(8, -4),
			cr + Vector2(7, 4),
		])
		draw_colored_polygon(pts, Color("#FFD43B"))
		draw_polyline(pts + PackedVector2Array([pts[0]]), ThemeManager.INK_DARK, 1.8, true)

	# Red Prohibition 🚫 Skip Flash Overlay directly over skipped avatar!
	if skip_flash > 0.01:
		var sa := minf(1.0, skip_flash)
		draw_circle(c, r * 0.92, Color(0.92, 0.16, 0.22, 0.42 * sa))
		draw_arc(c, r * 0.70, 0.0, TAU, 32, Color(1.0, 0.25, 0.25, sa), maxf(4.0, r * 0.16), true)
		var sr := r * 0.48
		draw_line(c + Vector2(-sr, -sr), c + Vector2(sr, sr), Color(1.0, 0.25, 0.25, sa), maxf(4.0, r * 0.16), true)

	# Eliminated X overlay
	if is_eliminated:
		var xr := r * 0.48
		draw_line(c + Vector2(-xr, -xr), c + Vector2(xr, xr), Color("#F03E3E"), 3.6, true)
		draw_line(c + Vector2(xr, -xr), c + Vector2(-xr, xr), Color("#F03E3E"), 3.6, true)

	# Selection green checkmark badge at bottom-right
	if is_selected:
		var cp := Vector2(c.x + r * 0.64, c.y + r * 0.64)
		var cr_b := maxf(8.5, r * 0.34)
		draw_circle(cp, cr_b + 2.0, ThemeManager.INK_DARK)
		draw_circle(cp, cr_b, ThemeManager.BTN_GREEN)
		var check_pts := PackedVector2Array([
			cp + Vector2(-cr_b * 0.45, 0.0),
			cp + Vector2(-cr_b * 0.1, cr_b * 0.38),
			cp + Vector2(cr_b * 0.48, -cr_b * 0.34),
		])
		draw_polyline(check_pts, Color.WHITE, maxf(2.0, cr_b * 0.24), true)

	# Optional Card Count Pill Badge at top-right
	if card_count_badge >= 0:
		var bp := Vector2(c.x + r * 0.72, c.y - r * 0.66)
		var br := maxf(10.0, r * 0.42)
		var bcol := Color("#F03E3E") if card_count_badge == 1 else Color("#4C5D7A")
		draw_circle(bp, br + 2.2, ThemeManager.INK_DARK)
		draw_circle(bp, br, bcol)
		var font := ThemeDB.fallback_font
		var txt := str(card_count_badge)
		var fsize := int(maxf(10.0, br * 1.15))
		var tsz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		draw_string(font, bp + Vector2(-tsz.x * 0.5, tsz.y * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)


func _draw_shoulders_and_head(c: Vector2, r: float, skin: Color, shirt: Color) -> Vector2:
	draw_circle(c + Vector2(0, r * 0.86), r * 0.54, ThemeManager.INK_DARK)
	draw_circle(c + Vector2(0, r * 0.86), r * 0.46, shirt)
	var head_c := c + Vector2(0, r * 0.06)
	draw_circle(head_c, r * 0.45, ThemeManager.INK_DARK)
	draw_circle(head_c, r * 0.38, skin)
	return head_c


func _draw_cute_face_features(head_c: Vector2, r: float, big_grin: bool = false) -> void:
	var eye_y := head_c.y + r * 0.01
	draw_circle(Vector2(head_c.x - r * 0.14, eye_y), maxf(1.8, r * 0.07), ThemeManager.INK_DARK)
	draw_circle(Vector2(head_c.x + r * 0.14, eye_y), maxf(1.8, r * 0.07), ThemeManager.INK_DARK)
	draw_circle(Vector2(head_c.x - r * 0.22, eye_y + r * 0.1), r * 0.07, Color(1.0, 0.45, 0.55, 0.45))
	draw_circle(Vector2(head_c.x + r * 0.22, eye_y + r * 0.1), r * 0.07, Color(1.0, 0.45, 0.55, 0.45))
	if big_grin:
		draw_arc(head_c + Vector2(0, r * 0.09), r * 0.14, 0.15, PI - 0.15, 10, ThemeManager.INK_DARK, maxf(2.0, r * 0.08), true)
	else:
		draw_arc(head_c + Vector2(0, r * 0.09), r * 0.13, 0.22, PI - 0.22, 10, ThemeManager.INK_DARK, maxf(1.6, r * 0.06), true)


func _draw_headphones_kid(c: Vector2, r: float) -> void:
	# Pink long hair back
	draw_circle(c + Vector2(0, r * 0.05), r * 0.58, ThemeManager.INK_DARK)
	draw_circle(c + Vector2(0, r * 0.05), r * 0.51, Color("#FF5D9E"))
	var head_c := _draw_shoulders_and_head(c, r, Color("#FFD6B5"), Color("#9B5DE5"))
	# Bangs
	draw_arc(head_c + Vector2(0, -r * 0.1), r * 0.36, PI * 1.08, PI * 1.92, 14, Color("#FF5D9E"), r * 0.22, true)
	# Headphone band & earcups
	draw_arc(head_c + Vector2(0, -r * 0.04), r * 0.46, PI * 1.04, PI * 1.96, 18, ThemeManager.INK_DARK, r * 0.16, true)
	draw_arc(head_c + Vector2(0, -r * 0.04), r * 0.46, PI * 1.08, PI * 1.92, 18, Color("#7EA8E8"), r * 0.09, true)
	draw_circle(head_c + Vector2(-r * 0.43, r * 0.04), r * 0.14, ThemeManager.INK_DARK)
	draw_circle(head_c + Vector2(-r * 0.43, r * 0.04), r * 0.09, Color("#7EA8E8"))
	draw_circle(head_c + Vector2(r * 0.43, r * 0.04), r * 0.14, ThemeManager.INK_DARK)
	draw_circle(head_c + Vector2(r * 0.43, r * 0.04), r * 0.09, Color("#7EA8E8"))
	_draw_cute_face_features(head_c, r, true)


func _draw_cap_kid(c: Vector2, r: float) -> void:
	var head_c := _draw_shoulders_and_head(c, r, Color("#F6C39B"), Color("#FF7B2C"))
	# Brown hair tufts
	draw_circle(head_c + Vector2(-r * 0.32, -r * 0.12), r * 0.14, Color("#5C3A21"))
	draw_circle(head_c + Vector2(r * 0.32, -r * 0.12), r * 0.14, Color("#5C3A21"))
	# Red sporty cap dome + brim
	draw_arc(head_c + Vector2(0, -r * 0.12), r * 0.38, PI * 1.0, PI * 2.0, 16, ThemeManager.INK_DARK, r * 0.28, true)
	draw_arc(head_c + Vector2(0, -r * 0.12), r * 0.36, PI * 1.03, PI * 1.97, 16, Color("#EF3030"), r * 0.20, true)
	var brim := Rect2(head_c + Vector2(-r * 0.18, -r * 0.26), Vector2(r * 0.64, r * 0.14))
	var brim_sb := StyleBoxFlat.new()
	brim_sb.bg_color = Color("#D92626")
	brim_sb.border_color = ThemeManager.INK_DARK
	brim_sb.set_border_width_all(2)
	brim_sb.set_corner_radius_all(6)
	draw_style_box(brim_sb, brim)
	_draw_cute_face_features(head_c, r, true)


func _draw_shades_kid(c: Vector2, r: float) -> void:
	var head_c := _draw_shoulders_and_head(c, r, Color("#F3BE92"), Color("#2398F2"))
	# Stylish spiky swoop hair
	draw_arc(head_c + Vector2(0, -r * 0.14), r * 0.38, PI * 1.05, PI * 1.95, 16, ThemeManager.INK_DARK, r * 0.25, true)
	draw_arc(head_c + Vector2(0, -r * 0.14), r * 0.35, PI * 1.08, PI * 1.92, 16, Color("#5C3A21"), r * 0.18, true)
	# Cool sunglasses
	var y_sh := head_c.y - r * 0.06
	var lens_l := Rect2(Vector2(head_c.x - r * 0.31, y_sh), Vector2(r * 0.27, r * 0.18))
	var lens_r := Rect2(Vector2(head_c.x + r * 0.04, y_sh), Vector2(r * 0.27, r * 0.18))
	var l_sb := StyleBoxFlat.new()
	l_sb.bg_color = ThemeManager.INK_DARK
	l_sb.set_corner_radius_all(4)
	draw_style_box(l_sb, lens_l)
	draw_style_box(l_sb, lens_r)
	draw_line(Vector2(head_c.x - r * 0.05, y_sh + r * 0.06), Vector2(head_c.x + r * 0.05, y_sh + r * 0.06), ThemeManager.INK_DARK, 2.5)
	draw_line(lens_l.position + Vector2(3, 3), lens_l.position + Vector2(lens_l.size.x * 0.45, 3), Color(1, 1, 1, 0.55), 1.8)
	draw_line(lens_r.position + Vector2(3, 3), lens_r.position + Vector2(lens_r.size.x * 0.45, 3), Color(1, 1, 1, 0.55), 1.8)
	# Confident smile
	draw_arc(head_c + Vector2(0, r * 0.14), r * 0.12, 0.15, PI - 0.35, 8, ThemeManager.INK_DARK, maxf(1.8, r * 0.06), true)


func _draw_cat_hoodie_kid(c: Vector2, r: float) -> void:
	# Cute cream cat-ear hoodie outer hood
	var ear_l := PackedVector2Array([
		c + Vector2(-r * 0.44, -r * 0.16),
		c + Vector2(-r * 0.42, -r * 0.62),
		c + Vector2(-r * 0.08, -r * 0.38),
	])
	var ear_r := PackedVector2Array([
		c + Vector2(r * 0.44, -r * 0.16),
		c + Vector2(r * 0.42, -r * 0.62),
		c + Vector2(r * 0.08, -r * 0.38),
	])
	for ear in [ear_l, ear_r]:
		draw_colored_polygon(ear, Color("#FFF3D6"))
		draw_polyline(ear + PackedVector2Array([ear[0]]), ThemeManager.INK_DARK, 2.4, true)
	draw_circle(c + Vector2(0, r * 0.04), r * 0.54, ThemeManager.INK_DARK)
	draw_circle(c + Vector2(0, r * 0.04), r * 0.48, Color("#FFF3D6"))
	var head_c := _draw_shoulders_and_head(c, r * 0.92, Color("#FFD8B8"), Color("#FF9F1C"))
	draw_arc(head_c + Vector2(0, -r * 0.08), r * 0.33, PI * 1.1, PI * 1.9, 12, Color("#8D5524"), r * 0.14, true)
	_draw_cute_face_features(head_c, r * 0.92, true)


func _draw_star_glasses_kid(c: Vector2, r: float) -> void:
	# Fluffy dark curly afro hair
	for off in [Vector2(-0.34, -0.22), Vector2(0.34, -0.22), Vector2(0, -0.34), Vector2(-0.4, 0.04), Vector2(0.4, 0.04)]:
		draw_circle(c + off * r, r * 0.25, ThemeManager.INK_DARK)
		draw_circle(c + off * r, r * 0.20, Color("#3B2820"))
	var head_c := _draw_shoulders_and_head(c, r, Color("#C68658"), Color("#32B84A"))
	# Golden party star glasses
	for side in [-1.0, 1.0]:
		var sc := head_c + Vector2(side * r * 0.17, -r * 0.01)
		_draw_mini_star(sc, r * 0.15, Color("#FFD43B"))
	draw_line(head_c + Vector2(-r * 0.05, -r * 0.01), head_c + Vector2(r * 0.05, -r * 0.01), ThemeManager.INK_DARK, 2.2)
	draw_arc(head_c + Vector2(0, r * 0.13), r * 0.14, 0.15, PI - 0.15, 10, ThemeManager.INK_DARK, maxf(2.0, r * 0.07), true)


func _draw_mini_star(center: Vector2, rad: float, fill: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(10):
		var a := -PI * 0.5 + (TAU / 10.0) * float(i)
		var rr := rad if (i % 2) == 0 else rad * 0.48
		pts.append(center + Vector2(cos(a) * rr, sin(a) * rr))
	draw_colored_polygon(pts, fill)
	draw_polyline(pts + PackedVector2Array([pts[0]]), ThemeManager.INK_DARK, 1.6, true)


func _draw_bot_face(c: Vector2, r: float) -> void:
	# Antenna
	draw_line(c + Vector2(0, -r * 0.42), c + Vector2(0, -r * 0.72), ThemeManager.INK_DARK, 2.8, true)
	draw_circle(c + Vector2(0, -r * 0.74), r * 0.13, ThemeManager.INK_DARK)
	draw_circle(c + Vector2(0, -r * 0.74), r * 0.08, Color("#FFD43B"))

	# Ear bolts
	draw_circle(c + Vector2(-r * 0.52, 0), r * 0.14, ThemeManager.INK_DARK)
	draw_circle(c + Vector2(r * 0.52, 0), r * 0.14, ThemeManager.INK_DARK)

	# Rounded robot head
	var head_rect := Rect2(c + Vector2(-r * 0.48, -r * 0.42), Vector2(r * 0.96, r * 0.84))
	var head_sb := StyleBoxFlat.new()
	head_sb.bg_color = Color("#DCE8F5")
	head_sb.border_color = ThemeManager.INK_DARK
	head_sb.set_border_width_all(3)
	head_sb.set_corner_radius_all(int(r * 0.26))
	draw_style_box(head_sb, head_rect)

	# Dark screen visor
	var visor_rect := Rect2(c + Vector2(-r * 0.36, -r * 0.22), Vector2(r * 0.72, r * 0.36))
	var visor_sb := StyleBoxFlat.new()
	visor_sb.bg_color = Color("#1B2D4F")
	visor_sb.set_corner_radius_all(int(r * 0.14))
	draw_style_box(visor_sb, visor_rect)

	# Glowing cyan bot eyes
	var eye_col := Color("#48CAE4") if not is_eliminated else Color("#F03E3E")
	draw_circle(c + Vector2(-r * 0.16, -r * 0.04), maxf(2.2, r * 0.095), eye_col)
	draw_circle(c + Vector2(r * 0.16, -r * 0.04), maxf(2.2, r * 0.095), eye_col)

	# Friendly bot mouth
	draw_arc(c + Vector2(0, r * 0.16), r * 0.13, 0.25, PI - 0.25, 8, ThemeManager.INK_DARK, maxf(1.8, r * 0.06), true)
