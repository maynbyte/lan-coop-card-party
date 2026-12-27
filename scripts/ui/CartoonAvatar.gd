class_name CartoonAvatar
extends Control
## Expressive vector-drawn cartoon avatar portrait (human or bot) with comic outline,
## active-turn golden halo, optional host crown, and optional card-count badge.

var player_name: String = "Player"
var avatar_color: Color = Color("#2398F2")
var is_bot_player: bool = false
var is_host_player: bool = false
var is_active_turn: bool = false
var is_eliminated: bool = false
var card_count_badge: int = -1 # >= 0 displays top-right circular count pill

var _pulse: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(56, 56)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func configure(opts: Dictionary) -> void:
	player_name = str(opts.get("name", "Player"))
	avatar_color = Color(str(opts.get("color", "#2398F2")))
	is_bot_player = bool(opts.get("is_bot", false))
	is_host_player = bool(opts.get("is_host", false))
	is_active_turn = bool(opts.get("is_turn", false))
	is_eliminated = bool(opts.get("eliminated", false))
	card_count_badge = int(opts.get("card_count", -1))
	if opts.has("diameter"):
		var d := float(opts["diameter"])
		custom_minimum_size = Vector2(d, d)
	queue_redraw()


func _process(delta: float) -> void:
	if is_active_turn:
		_pulse += delta * 4.5
		queue_redraw()


func _draw() -> void:
	var d := minf(size.x, size.y)
	if d <= 4.0:
		return
	var c := size * 0.5
	var r := d * 0.44

	# Golden pulsing active-turn aura
	if is_active_turn:
		var glow_r := r + 6.5 + sin(_pulse) * 2.5
		draw_circle(c, glow_r + 3.0, Color(1.0, 0.85, 0.2, 0.35))
		draw_circle(c, glow_r, Color("#FFD43B"))

	# Outer dark comic outline + white badge ring
	draw_circle(c, r + 3.2, ThemeManager.INK_DARK)
	draw_circle(c, r + 0.6, Color.WHITE)
	var bg := Color("#6C757D") if is_eliminated else avatar_color.lightened(0.28)
	draw_circle(c, r - 2.6, bg)

	if is_bot_player:
		_draw_bot_face(c, r)
	else:
		_draw_human_face(c, r)

	# Host golden crown on top-left
	if is_host_player:
		var cr := Vector2(c.x - r * 0.62, c.y - r * 0.72)
		var pts := PackedVector2Array([
			cr + Vector2(-8, 5),
			cr + Vector2(-9, -4),
			cr + Vector2(-3, 0),
			cr + Vector2(0, -7),
			cr + Vector2(3, 0),
			cr + Vector2(9, -4),
			cr + Vector2(8, 5),
		])
		draw_colored_polygon(pts, Color("#FFD43B"))
		draw_polyline(pts + PackedVector2Array([pts[0]]), ThemeManager.INK_DARK, 2.0, true)

	# Eliminated X overlay
	if is_eliminated:
		var xr := r * 0.48
		draw_line(c + Vector2(-xr, -xr), c + Vector2(xr, xr), Color("#F03E3E"), 4.0, true)
		draw_line(c + Vector2(xr, -xr), c + Vector2(-xr, xr), Color("#F03E3E"), 4.0, true)

	# Optional Card Count Pill Badge at top-right
	if card_count_badge >= 0:
		var bp := Vector2(c.x + r * 0.72, c.y - r * 0.66)
		var br := maxf(11.0, r * 0.42)
		var bcol := Color("#F03E3E") if card_count_badge == 1 else Color("#4C5D7A")
		draw_circle(bp, br + 2.4, ThemeManager.INK_DARK)
		draw_circle(bp, br, bcol)
		var font := ThemeDB.fallback_font
		var txt := str(card_count_badge)
		var fsize := int(maxf(11.0, br * 1.15))
		var tsz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		draw_string(font, bp + Vector2(-tsz.x * 0.5, tsz.y * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)


func _draw_human_face(c: Vector2, r: float) -> void:
	var h_val := absi(player_name.hash())
	var skin_tones := [Color("#FFD8B8"), Color("#F5C29B"), Color("#E0A074"), Color("#C68658")]
	var hair_colors := [Color("#FF5C97"), Color("#4A3022"), Color("#8B5CF6"), Color("#E67E22"), Color("#1E293B")]
	var skin: Color = skin_tones[h_val % skin_tones.size()]
	var hair: Color = hair_colors[(h_val / 3) % hair_colors.size()]

	# Shoulders / shirt
	var shirt := avatar_color.darkened(0.1)
	draw_circle(c + Vector2(0, r * 0.85), r * 0.58, ThemeManager.INK_DARK)
	draw_circle(c + Vector2(0, r * 0.85), r * 0.50, shirt)

	# Hair back
	draw_circle(c + Vector2(0, -r * 0.08), r * 0.56, ThemeManager.INK_DARK)
	draw_circle(c + Vector2(0, -r * 0.08), r * 0.49, hair)

	# Head circle
	var head_c := c + Vector2(0, r * 0.04)
	draw_circle(head_c, r * 0.44, ThemeManager.INK_DARK)
	draw_circle(head_c, r * 0.38, skin)

	# Cartoon hair bangs / cap
	if (h_val % 2) == 0:
		# Cap / beanie arc
		draw_arc(head_c + Vector2(0, -r * 0.06), r * 0.36, PI * 1.05, PI * 1.95, 16, hair, r * 0.24, true)
	else:
		draw_arc(head_c + Vector2(0, -r * 0.1), r * 0.34, PI * 1.1, PI * 1.9, 14, hair, r * 0.19, true)

	# Cute eyes
	var eye_y := head_c.y + r * 0.02
	draw_circle(Vector2(head_c.x - r * 0.14, eye_y), maxf(2.0, r * 0.075), ThemeManager.INK_DARK)
	draw_circle(Vector2(head_c.x + r * 0.14, eye_y), maxf(2.0, r * 0.075), ThemeManager.INK_DARK)

	# Rosy cheeks
	draw_circle(Vector2(head_c.x - r * 0.22, eye_y + r * 0.1), r * 0.07, Color(1.0, 0.45, 0.55, 0.45))
	draw_circle(Vector2(head_c.x + r * 0.22, eye_y + r * 0.1), r * 0.07, Color(1.0, 0.45, 0.55, 0.45))

	# Happy smile
	draw_arc(head_c + Vector2(0, r * 0.09), r * 0.14, 0.2, PI - 0.2, 10, ThemeManager.INK_DARK, maxf(1.8, r * 0.065), true)


func _draw_bot_face(c: Vector2, r: float) -> void:
	# Antenna
	draw_line(c + Vector2(0, -r * 0.42), c + Vector2(0, -r * 0.72), ThemeManager.INK_DARK, 3.0, true)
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
	draw_circle(c + Vector2(-r * 0.16, -r * 0.04), maxf(2.4, r * 0.095), eye_col)
	draw_circle(c + Vector2(r * 0.16, -r * 0.04), maxf(2.4, r * 0.095), eye_col)

	# Friendly bot mouth line
	draw_arc(c + Vector2(0, r * 0.16), r * 0.13, 0.25, PI - 0.25, 8, ThemeManager.INK_DARK, maxf(1.8, r * 0.06), true)
