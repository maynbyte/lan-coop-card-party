class_name UnoCardView
extends Control
## Cartoony tactile UNO! card widget rendered with crisp comic outlines,
## white card rim, angled UNO oval emblem, 4-color wild fan art,
## playable golden glow, and mini face-down back support for opponent fans.

signal card_pressed(card_data: Dictionary)
signal card_preview_started(card_data: Dictionary, card_view: UnoCardView)
signal card_preview_ended(card_data: Dictionary, card_view: UnoCardView)
signal card_drag_started(card_data: Dictionary, card_view: UnoCardView, global_pos: Vector2)
signal card_drag_moved(card_data: Dictionary, card_view: UnoCardView, global_pos: Vector2)
signal card_drag_ended(card_data: Dictionary, card_view: UnoCardView, global_pos: Vector2)
signal card_scroll_delta(dx: float)

enum GestureState { IDLE, PRESSED, PREVIEWING, DRAGGING, SCROLLING, CANCELLED }

const LONG_PRESS_SEC := 0.40
const MOVE_CANCEL_PX := 14.0

const COLOR_HEX := {
	"Red": "#EF3030",
	"Blue": "#1A85EB",
	"Green": "#32B84A",
	"Yellow": "#F8BC16",
	"Wild": "#1A2238",
}

const VALUE_SYMBOLS := {
	"SKIP": "⊘",
	"REVERSE": "⇄",
	"DRAW2": "+2",
	"WILD": "★",
	"WILD4": "+4",
	"WILD6": "+6",
	"WILD10": "+10",
	"SKIP_ALL": "⊘⊘",
	"DISCARD_ALL": "✦",
}

const VALUE_SUBTITLES := {
	"SKIP": "SKIP",
	"REVERSE": "REV",
	"DRAW2": "DRAW 2",
	"WILD": "WILD",
	"WILD4": "WILD +4",
	"WILD6": "WILD +6",
	"WILD10": "WILD +10",
	"SKIP_ALL": "SKIP ALL",
	"DISCARD_ALL": "DUMP ALL",
}

var card_data: Dictionary = {}
var _btn: Button
var _hovered: bool = false
var gesture_state: int = GestureState.IDLE
var _press_elapsed: float = 0.0
var _press_start_global: Vector2 = Vector2.ZERO
var _last_pointer_global: Vector2 = Vector2.ZERO
var _active_touch_idx: int = -1


func _init() -> void:
	custom_minimum_size = Vector2(106, 152)


func _ready() -> void:
	_build_internal()
	queue_redraw()


func _process(delta: float) -> void:
	if gesture_state == GestureState.PRESSED:
		_press_elapsed += delta
		if _press_elapsed >= LONG_PRESS_SEC:
			gesture_state = GestureState.PREVIEWING
			card_preview_started.emit(card_data, self)


func configure(data: Dictionary) -> void:
	card_data = data.duplicate(true)
	if data.has("min_size"):
		custom_minimum_size = data["min_size"]
		if is_equal_approx(anchor_left, anchor_right) and is_equal_approx(anchor_top, anchor_bottom):
			size = data["min_size"]
	if is_node_ready():
		_sync_button()
		queue_redraw()


func _build_internal() -> void:
	if _btn != null:
		return
	_btn = Button.new()
	_btn.flat = true
	_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		_btn.add_theme_stylebox_override(s, empty)
	_btn.mouse_entered.connect(func():
		_hovered = true
		queue_redraw()
	)
	_btn.mouse_exited.connect(func():
		_hovered = false
		queue_redraw()
	)
	_btn.pressed.connect(_on_pressed)
	add_child(_btn)
	_sync_button()


func _sync_button() -> void:
	if _btn == null:
		return
	var is_mini := bool(card_data.get("mini_back", false))
	var is_hand := bool(card_data.get("hand_card", false))
	var playable := bool(card_data.get("playable", true))
	if is_hand:
		# Hand cards use unified gesture input directly on UnoCardView so
		# unplayable cards still support 400ms long-press preview, scroll, and arrange.
		_btn.visible = false
		_btn.disabled = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (playable or bool(card_data.get("arrange_mode", false))) else Control.CURSOR_ARROW
	else:
		_btn.visible = not is_mini
		_btn.disabled = (not playable) or is_mini
		mouse_filter = Control.MOUSE_FILTER_IGNORE if is_mini else Control.MOUSE_FILTER_PASS


func begin_pointer(global_pos: Vector2) -> void:
	gesture_state = GestureState.PRESSED
	_press_elapsed = 0.0
	_press_start_global = global_pos
	_last_pointer_global = global_pos
	_hovered = true
	queue_redraw()


func move_pointer(global_pos: Vector2) -> void:
	var delta_start := global_pos - _press_start_global
	var step := global_pos - _last_pointer_global
	_last_pointer_global = global_pos
	if gesture_state == GestureState.PRESSED:
		if delta_start.length() >= MOVE_CANCEL_PX:
			var arrange := bool(card_data.get("arrange_mode", false))
			var scrollable := bool(card_data.get("scrollable", false))
			var playable := bool(card_data.get("playable", false))
			if arrange:
				gesture_state = GestureState.DRAGGING
				card_drag_started.emit(card_data, self, global_pos)
			elif scrollable and absf(delta_start.x) > absf(delta_start.y) * 1.15:
				gesture_state = GestureState.SCROLLING
				card_scroll_delta.emit(step.x)
			elif playable:
				gesture_state = GestureState.DRAGGING
				card_drag_started.emit(card_data, self, global_pos)
			elif scrollable:
				gesture_state = GestureState.SCROLLING
				card_scroll_delta.emit(step.x)
			else:
				gesture_state = GestureState.CANCELLED
	elif gesture_state == GestureState.DRAGGING:
		card_drag_moved.emit(card_data, self, global_pos)
	elif gesture_state == GestureState.SCROLLING:
		card_scroll_delta.emit(step.x)


func end_pointer(global_pos: Vector2) -> void:
	var prev_state := gesture_state
	gesture_state = GestureState.IDLE
	_press_elapsed = 0.0
	_active_touch_idx = -1
	_hovered = false
	queue_redraw()
	match prev_state:
		GestureState.PREVIEWING:
			card_preview_ended.emit(card_data, self)
		GestureState.DRAGGING:
			card_drag_ended.emit(card_data, self, global_pos)
		GestureState.SCROLLING, GestureState.CANCELLED:
			pass
		GestureState.PRESSED:
			if bool(card_data.get("playable", false)) and not bool(card_data.get("arrange_mode", false)):
				_on_pressed()


func cancel_gesture() -> void:
	var was_preview := (gesture_state == GestureState.PREVIEWING)
	gesture_state = GestureState.IDLE
	_press_elapsed = 0.0
	_active_touch_idx = -1
	_hovered = false
	if was_preview:
		card_preview_ended.emit(card_data, self)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not bool(card_data.get("hand_card", false)):
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if bool(card_data.get("scrollable", false)):
				card_scroll_delta.emit(56.0)
				accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if bool(card_data.get("scrollable", false)):
				card_scroll_delta.emit(-56.0)
				accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				begin_pointer(mb.global_position)
			elif gesture_state != GestureState.IDLE:
				end_pointer(mb.global_position)
			accept_event()
	elif event is InputEventMouseMotion:
		if gesture_state != GestureState.IDLE:
			move_pointer((event as InputEventMouseMotion).global_position)
			accept_event()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var gpos := get_global_transform_with_canvas() * st.position
		if st.pressed and _active_touch_idx == -1:
			_active_touch_idx = st.index
			begin_pointer(gpos)
			accept_event()
		elif not st.pressed and st.index == _active_touch_idx:
			end_pointer(gpos)
			accept_event()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _active_touch_idx and gesture_state != GestureState.IDLE:
			var gpos := get_global_transform_with_canvas() * sd.position
			move_pointer(gpos)
			accept_event()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 6.0 or h <= 6.0:
		return

	var is_mini := bool(card_data.get("mini_back", false))
	var is_back := bool(card_data.get("card_back", false)) or is_mini
	var playable := bool(card_data.get("playable", true))
	var is_jump := bool(card_data.get("jump_in", false))
	var is_deck := bool(card_data.get("deck_stack", false))
	var is_urgent_draw := bool(card_data.get("urgent_draw", false))
	var is_table_card := bool(card_data.get("table_card", false))
	var is_arrange := bool(card_data.get("arrange_mode", false))
	var radius := int(maxf(8.0, w * 0.13))

	# High-contrast golden playable / Jump-In / Arrange / Urgent Draw aura behind the card
	if not is_mini and not is_table_card and (playable or is_arrange) and (not is_back or _hovered or is_urgent_draw):
		var pad_g := 9.0 if is_urgent_draw else (6.0 if (is_jump or _hovered or is_arrange) else 5.0)
		var glow_sb := StyleBoxFlat.new()
		if is_arrange:
			glow_sb.bg_color = Color(0.18, 0.85, 0.95, 0.52)
		elif is_jump:
			glow_sb.bg_color = Color(1.0, 0.92, 0.25, 0.78)
		else:
			glow_sb.bg_color = Color(1.0, 0.87, 0.22, 0.72 if is_urgent_draw else (0.64 if _hovered else 0.48))
		glow_sb.set_corner_radius_all(radius + int(pad_g))
		draw_style_box(glow_sb, Rect2(Vector2(-pad_g, -pad_g), size + Vector2(pad_g * 2.0, pad_g * 2.0)))

	# Stacked deck thickness effect for Draw Pile
	if is_deck:
		for layer in [6.0, 3.5]:
			var st := StyleBoxFlat.new()
			st.bg_color = Color("#DCE3F0")
			st.border_color = ThemeManager.INK_DARK
			st.set_border_width_all(2)
			st.set_corner_radius_all(radius)
			draw_style_box(st, Rect2(Vector2(layer * 0.5, layer), size))

	# Hard cartoon drop shadow
	var sh_sb := StyleBoxFlat.new()
	sh_sb.bg_color = Color(0.05, 0.1, 0.2, 0.30)
	sh_sb.set_corner_radius_all(radius)
	draw_style_box(sh_sb, Rect2(Vector2(2, 5), size))

	# White outer card rim with clearer playable outline
	var outer_border := ThemeManager.INK_DARK
	var outer_w := 3 if not is_mini else 2
	if not is_mini and not is_table_card and not is_back:
		if is_arrange:
			outer_border = Color("#38BDF8")
			outer_w = 4
		elif is_jump:
			outer_border = Color("#FFE066")
			outer_w = 4
		elif playable:
			outer_border = Color("#FFD43B")
			outer_w = 4
	var outer_sb := StyleBoxFlat.new()
	outer_sb.bg_color = Color.WHITE
	outer_sb.border_color = outer_border
	outer_sb.set_border_width_all(outer_w)
	outer_sb.set_corner_radius_all(radius)
	draw_style_box(outer_sb, Rect2(Vector2.ZERO, size))

	var inset := maxf(4.0, w * 0.068)
	var inner_rect := Rect2(Vector2(inset, inset), size - Vector2(inset * 2.0, inset * 2.0))
	var inner_radius := int(maxf(5.0, float(radius) - inset * 0.55))

	if is_back:
		_draw_card_back(inner_rect, inner_radius, is_mini)
		return

	var c_name := str(card_data.get("display_color", card_data.get("color", "Red")))
	var val := str(card_data.get("value", "0"))
	var face_col := Color(COLOR_HEX.get(c_name, "#1A2238"))

	# Colored inner card face
	var face_sb := StyleBoxFlat.new()
	face_sb.bg_color = face_col
	face_sb.set_corner_radius_all(inner_radius)
	draw_style_box(face_sb, inner_rect)

	# Subtle glossy top shine band
	var shine_rect := Rect2(inner_rect.position + Vector2(3, 3), Vector2(inner_rect.size.x - 6, inner_rect.size.y * 0.24))
	var shine_sb := StyleBoxFlat.new()
	shine_sb.bg_color = Color(1, 1, 1, 0.16)
	shine_sb.set_corner_radius_all(inner_radius)
	draw_style_box(shine_sb, shine_rect)

	# Tilted white UNO comic oval in the center
	var center := size * 0.5
	var oval_rx := inner_rect.size.x * 0.43
	var oval_ry := inner_rect.size.y * 0.39
	_draw_tilted_oval(center, oval_rx, oval_ry, 0.34, Color(1, 1, 1, 0.96), ThemeManager.INK_DARK, 2.2)

	var sym: String = str(VALUE_SYMBOLS.get(val, val))
	var sub: String = str(VALUE_SUBTITLES.get(val, ""))
	var font := ThemeDB.fallback_font

	# Wild card 4-color mini-cards emblem inside oval
	if str(card_data.get("color", "")) == "Wild":
		_draw_wild_emblem(center, minf(oval_rx, oval_ry) * 0.85)

	# Center symbol
	var sym_size := int(clampf(w * (0.29 if sym.length() >= 3 else 0.42), 18.0, 44.0))
	var sym_col := Color.WHITE if str(card_data.get("color", "")) == "Wild" else face_col
	var s_sz := font.get_string_size(sym, HORIZONTAL_ALIGNMENT_CENTER, -1, sym_size)
	var s_pos := center + Vector2(-s_sz.x * 0.5, s_sz.y * 0.30 - (4.0 if not sub.is_empty() else 0.0))
	draw_string_outline(font, s_pos, sym, HORIZONTAL_ALIGNMENT_LEFT, -1, sym_size, 7, ThemeManager.INK_DARK)
	draw_string(font, s_pos, sym, HORIZONTAL_ALIGNMENT_LEFT, -1, sym_size, sym_col)

	# Optional short action subtitle
	if not sub.is_empty() and w >= 78.0:
		var sub_size := int(clampf(w * 0.105, 9.0, 12.0))
		var sub_sz := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_CENTER, -1, sub_size)
		var sub_pos := center + Vector2(-sub_sz.x * 0.5, oval_ry * 0.68)
		draw_string_outline(font, sub_pos, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size, 3, Color.WHITE)
		draw_string(font, sub_pos, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size, ThemeManager.INK_DARK)

	# Top-left & bottom-right corner pips
	var pip_size := int(clampf(w * 0.17, 11.0, 19.0))
	var tl_pos := inner_rect.position + Vector2(6, float(pip_size) + 1.0)
	draw_string_outline(font, tl_pos, sym, HORIZONTAL_ALIGNMENT_LEFT, -1, pip_size, 4, ThemeManager.INK_DARK)
	draw_string(font, tl_pos, sym, HORIZONTAL_ALIGNMENT_LEFT, -1, pip_size, Color.WHITE)

	var br_sz := font.get_string_size(sym, HORIZONTAL_ALIGNMENT_LEFT, -1, pip_size)
	var br_pos := inner_rect.end - Vector2(br_sz.x + 6.0, 5.0)
	draw_string_outline(font, br_pos, sym, HORIZONTAL_ALIGNMENT_LEFT, -1, pip_size, 4, ThemeManager.INK_DARK)
	draw_string(font, br_pos, sym, HORIZONTAL_ALIGNMENT_LEFT, -1, pip_size, Color.WHITE)

	# Jump-In flash pill at top-right
	if is_jump:
		var jsize := 10
		var jtxt := "JUMP!"
		var jsz := font.get_string_size(jtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, jsize)
		var jpos := Vector2(inner_rect.end.x - jsz.x - 5.0, inner_rect.position.y + 13.0)
		draw_string_outline(font, jpos, jtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, jsize, 4, ThemeManager.INK_DARK)
		draw_string(font, jpos, jtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, jsize, Color("#FFD43B"))

	# Clear dimming for unplayable cards in player hand (not on discard pile or arrange mode)
	if not is_table_card and not playable and not is_arrange:
		var dim_sb := StyleBoxFlat.new()
		dim_sb.bg_color = Color(0.08, 0.12, 0.24, 0.42)
		dim_sb.set_corner_radius_all(radius)
		draw_style_box(dim_sb, Rect2(Vector2.ZERO, size))


func _draw_card_back(inner_rect: Rect2, inner_radius: int, is_mini: bool) -> void:
	var back_sb := StyleBoxFlat.new()
	back_sb.bg_color = Color("#1B2133")
	back_sb.set_corner_radius_all(inner_radius)
	draw_style_box(back_sb, inner_rect)

	var center := size * 0.5
	var rx := inner_rect.size.x * 0.43
	var ry := inner_rect.size.y * 0.37
	_draw_tilted_oval(center, rx, ry, 0.36, Color("#EF3030"), Color("#FFD43B"), 2.0 if not is_mini else 1.3)

	# Bold tilted yellow UNO logo inside oval
	draw_set_transform(center, -0.26, Vector2.ONE)
	var font := ThemeDB.fallback_font
	var fsize := int(clampf(size.x * 0.27, 10.0, 28.0))
	var txt := "UNO"
	var tsz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
	var tpos := Vector2(-tsz.x * 0.5, tsz.y * 0.32)
	draw_string_outline(font, tpos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 5 if not is_mini else 3, ThemeManager.INK_DARK)
	draw_string(font, tpos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color("#FFD43B"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Optional remaining deck count pill on bottom-right (for Draw Deck)
	var count_txt := str(card_data.get("deck_count_text", ""))
	if not is_mini and not count_txt.is_empty():
		var badge_rect := Rect2(Vector2(size.x - 42, size.y - 26), Vector2(38, 22))
		var b_sb := StyleBoxFlat.new()
		b_sb.bg_color = Color("#DCE8F8")
		b_sb.border_color = ThemeManager.INK_DARK
		b_sb.set_border_width_all(2)
		b_sb.set_corner_radius_all(8)
		draw_style_box(b_sb, badge_rect)
		var font2 := ThemeDB.fallback_font
		var csz := font2.get_string_size(count_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
		draw_string(font2, badge_rect.position + Vector2((badge_rect.size.x - csz.x) * 0.5, 16), count_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ThemeManager.INK_DARK)


func _draw_tilted_oval(center: Vector2, rx: float, ry: float, angle: float, fill: Color, stroke: Color, stroke_w: float) -> void:
	draw_set_transform(center, angle, Vector2.ONE)
	var pts := PackedVector2Array()
	var segs := 28
	for i in range(segs):
		var a := (TAU / float(segs)) * float(i)
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, fill)
	if stroke_w > 0.0:
		draw_polyline(pts + PackedVector2Array([pts[0]]), stroke, stroke_w, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_wild_emblem(center: Vector2, rad: float) -> void:
	var swatches := [
		{"col": Color("#EF3030"), "off": Vector2(-rad * 0.36, -rad * 0.16), "ang": -0.22},
		{"col": Color("#1A85EB"), "off": Vector2(rad * 0.28, -rad * 0.24), "ang": 0.12},
		{"col": Color("#32B84A"), "off": Vector2(-rad * 0.22, rad * 0.26), "ang": -0.10},
		{"col": Color("#F8BC16"), "off": Vector2(rad * 0.34, rad * 0.20), "ang": 0.24},
	]
	var cw := rad * 0.58
	var ch := rad * 0.80
	for sw in swatches:
		draw_set_transform(center + sw["off"], sw["ang"], Vector2.ONE)
		var r := Rect2(Vector2(-cw * 0.5, -ch * 0.5), Vector2(cw, ch))
		var sb := StyleBoxFlat.new()
		sb.bg_color = sw["col"]
		sb.border_color = ThemeManager.INK_DARK
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(4)
		draw_style_box(sb, r)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _on_pressed() -> void:
	if not card_data.get("card_back", false):
		AudioManager.play("select")
	pivot_offset = size * 0.5
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, 0.10)
	card_pressed.emit(card_data)
