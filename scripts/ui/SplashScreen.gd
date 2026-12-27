extends Control
## Animated MaynByte studio splash intro shown before entering the Cartoony Main Menu.
## Features elastic MB badge pop, expanding cyan energy ring, kinetic bouncing "MaynByte" lettering,
## golden sweep bar, splash studio chime SFX, tap-to-skip, and smooth fade-out transition.

signal splash_finished()

const TOTAL_DURATION := 2.45
const LETTER_TEXT := "MaynByte"

var _elapsed: float = 0.0
var _finished: bool = false
var _emblem_panel: PanelContainer
var _letter_labels: Array = []
var _underline_bar: ColorRect
var _subtitle_lbl: Label
var _skip_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ThemeManager.apply_to_root(self)
	_build_ui()
	if AudioManager != null:
		AudioManager.play("splash")


func _gui_input(event: InputEvent) -> void:
	if _finished:
		return
	if event is InputEventMouseButton and event.pressed:
		_finish_splash()
	elif event is InputEventScreenTouch and event.pressed:
		_finish_splash()


func _unhandled_input(event: InputEvent) -> void:
	if _finished:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_finish_splash()


func _finish_splash() -> void:
	if _finished:
		return
	_finished = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): splash_finished.emit())


func _build_ui() -> void:
	var center_stage := Control.new()
	center_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center_stage)

	# Elastic popping tilted "MB" studio card-chip emblem
	var emblem_wrap := CenterContainer.new()
	emblem_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem_wrap.anchor_left = 0.0
	emblem_wrap.anchor_right = 1.0
	emblem_wrap.anchor_top = 0.14
	emblem_wrap.anchor_bottom = 0.48
	center_stage.add_child(emblem_wrap)

	_emblem_panel = PanelContainer.new()
	_emblem_panel.custom_minimum_size = Vector2(124, 124)
	_emblem_panel.pivot_offset = Vector2(62, 62)
	_emblem_panel.rotation_degrees = -6.0
	_emblem_panel.scale = Vector2(0.01, 0.01)
	var eb_sb := ThemeManager.make_cartoon_panel(Color("#2563EB"), Color("#FFD43B"), 30, 6, 8, 8)
	_emblem_panel.add_theme_stylebox_override("panel", eb_sb)
	emblem_wrap.add_child(_emblem_panel)

	var mb_lbl := Label.new()
	mb_lbl.text = "MB"
	mb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mb_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(mb_lbl, 52, Color.WHITE, 9)
	_emblem_panel.add_child(mb_lbl)

	# Kinetic letter-by-letter "MaynByte" row
	var word_wrap := CenterContainer.new()
	word_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	word_wrap.anchor_left = 0.0
	word_wrap.anchor_right = 1.0
	word_wrap.anchor_top = 0.49
	word_wrap.anchor_bottom = 0.68
	center_stage.add_child(word_wrap)

	var letters_row := HBoxContainer.new()
	letters_row.alignment = BoxContainer.ALIGNMENT_CENTER
	letters_row.add_theme_constant_override("separation", 2)
	letters_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	word_wrap.add_child(letters_row)

	for i in range(LETTER_TEXT.length()):
		var ch := LETTER_TEXT.substr(i, 1)
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(46 if ch != "y" and ch != "t" else 42, 74)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		letters_row.add_child(slot)

		var lbl := Label.new()
		lbl.text = ch
		lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var col := Color.WHITE if i < 4 else Color("#5CE1FF")
		ThemeManager.style_comic_label(lbl, 58, col, 10)
		lbl.modulate.a = 0.0
		lbl.position.y = 32.0
		slot.add_child(lbl)
		_letter_labels.append(lbl)

	# Golden sweep underline bar
	var bar_wrap := CenterContainer.new()
	bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_wrap.anchor_left = 0.0
	bar_wrap.anchor_right = 1.0
	bar_wrap.anchor_top = 0.68
	bar_wrap.anchor_bottom = 0.72
	center_stage.add_child(bar_wrap)

	_underline_bar = ColorRect.new()
	_underline_bar.color = Color("#FFD43B")
	_underline_bar.custom_minimum_size = Vector2(0, 7)
	_underline_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_wrap.add_child(_underline_bar)

	# "PRESENTS • UNO! PARTY" subtitle
	_subtitle_lbl = Label.new()
	_subtitle_lbl.text = "PRESENTS  •  UNO! PARTY"
	_subtitle_lbl.anchor_left = 0.0
	_subtitle_lbl.anchor_right = 1.0
	_subtitle_lbl.anchor_top = 0.73
	_subtitle_lbl.anchor_bottom = 0.81
	_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_lbl.modulate.a = 0.0
	ThemeManager.style_comic_label(_subtitle_lbl, 18, Color("#E2E8F0"), 4)
	center_stage.add_child(_subtitle_lbl)

	# Subtle tap-to-skip hint at bottom
	_skip_lbl = Label.new()
	_skip_lbl.text = "Tap anywhere to skip"
	_skip_lbl.anchor_left = 0.0
	_skip_lbl.anchor_right = 1.0
	_skip_lbl.anchor_top = 0.90
	_skip_lbl.anchor_bottom = 0.97
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(_skip_lbl, 12, Color(1, 1, 1, 0.55), 0)
	center_stage.add_child(_skip_lbl)


func _process(delta: float) -> void:
	if _finished:
		return
	_elapsed += delta
	var t := _elapsed

	# 1. Elastic bounce-in for MB emblem (0.0 -> 0.55s)
	var ep := clampf(t / 0.55, 0.0, 1.0)
	var elastic := 1.0
	if ep < 1.0:
		elastic = 1.0 - pow(2.0, -10.0 * ep) * cos((ep * 10.0 - 0.75) * (TAU / 3.0))
	_emblem_panel.scale = Vector2(elastic, elastic)
	_emblem_panel.rotation_degrees = -6.0 + sin(t * 2.8) * 2.5

	# 2. Kinetic bounce for each letter of "MaynByte" (0.36s+)
	for i in range(_letter_labels.size()):
		var lbl: Label = _letter_labels[i]
		var lt := clampf((t - (0.34 + float(i) * 0.065)) / 0.34, 0.0, 1.0)
		if lt > 0.0:
			lbl.modulate.a = minf(1.0, lt * 1.45)
			lbl.position.y = (1.0 - lt) * 32.0 - sin(lt * PI) * 14.0

	# 3. Golden underline bar sweep + subtitle fade (1.05s+)
	if t > 1.02:
		var sp := clampf((t - 1.02) / 0.42, 0.0, 1.0)
		_underline_bar.custom_minimum_size = Vector2(340.0 * sp, 7.0)
		_subtitle_lbl.modulate.a = sp

	queue_redraw()

	if t >= TOTAL_DURATION:
		_finish_splash()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 1.0 or h <= 1.0:
		return
	var c := Vector2(w * 0.5, h * 0.38)

	# Deep midnight studio backdrop + warm cyan center glow
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0A1229"))
	draw_circle(c, maxf(w, h) * 0.48, Color(0.11, 0.22, 0.48, 0.55))
	draw_circle(c, maxf(w, h) * 0.28, Color(0.18, 0.44, 0.78, 0.35))

	# Expanding cyan shockwave ring on emblem pop
	if _elapsed > 0.14 and _elapsed < 1.15:
		var rp := (_elapsed - 0.14) / 1.01
		draw_arc(Vector2(w * 0.5, h * 0.31), 54.0 + rp * 200.0, 0.0, TAU, 48, Color(0.36, 0.88, 1.0, (1.0 - rp) * 0.75), maxf(1.5, 8.0 * (1.0 - rp)), true)

	# Orbiting cyan & gold studio spark particles
	for i in range(18):
		var a := float(i) * 0.65 + _elapsed * 0.55
		var rad := 105.0 + float(i % 4) * 90.0 + sin(_elapsed * 2.2 + float(i)) * 14.0
		var pos := Vector2(w * 0.5 + cos(a) * rad, h * 0.46 + sin(a) * rad * 0.52)
		var col := Color(0.36, 0.88, 1.0, 0.48) if (i % 2 == 0) else Color(1.0, 0.83, 0.23, 0.48)
		draw_circle(pos, 3.0 + float(i % 3) * 1.6, col)
