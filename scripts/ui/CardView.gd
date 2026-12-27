class_name CardView
extends PanelContainer
## Reusable interactive card UI widget shared across all 5 card game modes.

signal card_pressed(card_data: Dictionary)

var card_data: Dictionary = {}
var accent_color: Color = Color("#4DABF7")
var is_selected: bool = false
var is_playable: bool = true
var is_face_down: bool = false

var _top_bar: HBoxContainer
var _badge_label: Label
var _cost_label: Label
var _title_label: Label
var _body_label: Label
var _footer_label: Label
var _click_button: Button


func _init() -> void:
	custom_minimum_size = Vector2(150, 200)


func _ready() -> void:
	_build_internal_ui()
	_refresh_visual()


func configure(data: Dictionary) -> void:
	card_data = data.duplicate(true)
	accent_color = Color(str(data.get("color", "#4DABF7")))
	is_face_down = bool(data.get("face_down", false))
	is_selected = bool(data.get("selected", false))
	is_playable = bool(data.get("playable", true))
	if data.has("min_size"):
		custom_minimum_size = data["min_size"]
	if is_node_ready():
		_refresh_visual()


func set_selected(selected: bool) -> void:
	is_selected = selected
	if is_node_ready():
		_refresh_visual()


func set_playable(playable: bool) -> void:
	is_playable = playable
	if is_node_ready():
		_refresh_visual()


func play_pop_animation() -> void:
	pivot_offset = size * 0.5
	scale = Vector2(0.9, 0.9)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_internal_ui() -> void:
	if _click_button != null:
		return
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	_top_bar = HBoxContainer.new()
	vbox.add_child(_top_bar)

	_badge_label = Label.new()
	_badge_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_badge_label.add_theme_font_size_override("font_size", 13)
	_top_bar.add_child(_badge_label)

	_cost_label = Label.new()
	_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cost_label.add_theme_font_size_override("font_size", 15)
	_top_bar.add_child(_cost_label)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.add_theme_font_size_override("font_size", 18)
	vbox.add_child(_title_label)

	_body_label = Label.new()
	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 14)
	vbox.add_child(_body_label)

	_footer_label = Label.new()
	_footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer_label.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_footer_label)

	_click_button = Button.new()
	_click_button.flat = true
	_click_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_click_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty_style := StyleBoxEmpty.new()
	_click_button.add_theme_stylebox_override("normal", empty_style)
	_click_button.add_theme_stylebox_override("hover", empty_style)
	_click_button.add_theme_stylebox_override("pressed", empty_style)
	_click_button.add_theme_stylebox_override("focus", empty_style)
	_click_button.add_theme_stylebox_override("disabled", empty_style)
	_click_button.pressed.connect(_on_pressed)
	add_child(_click_button)


func _refresh_visual() -> void:
	var bg := ThemeManager.SURFACE_ALT
	var border := accent_color
	var border_w := 3 if is_selected else 2

	if is_face_down:
		bg = Color("#1B2138")
		border = ThemeManager.ACCENT_YELLOW if is_selected else ThemeManager.BORDER_SUBTLE
	elif is_selected:
		bg = accent_color.darkened(0.62)
		border = accent_color.lightened(0.2)
	else:
		bg = accent_color.darkened(0.76)

	if not is_playable:
		modulate = Color(1, 1, 1, 0.55)
	else:
		modulate = Color.WHITE

	var style := ThemeManager.make_panel_box(bg, border, 14, border_w, 4)
	add_theme_stylebox_override("panel", style)

	if is_face_down:
		_badge_label.text = str(card_data.get("hint_color_text", "HIDDEN"))
		_badge_label.add_theme_color_override("font_color", Color(str(card_data.get("hint_color_hex", "#9BA6C2"))))
		_cost_label.text = str(card_data.get("hint_number_text", "?"))
		_cost_label.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
		_title_label.text = str(card_data.get("hidden_title", "?"))
		_title_label.add_theme_font_size_override("font_size", 32)
		_title_label.add_theme_color_override("font_color", ThemeManager.TEXT_PRIMARY)
		_body_label.text = str(card_data.get("hidden_subtitle", "Ask teammates for clues"))
		_body_label.add_theme_color_override("font_color", ThemeManager.TEXT_MUTED)
		_footer_label.text = str(card_data.get("footer", ""))
		_footer_label.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
	else:
		_badge_label.text = str(card_data.get("badge", ""))
		_badge_label.add_theme_color_override("font_color", accent_color.lightened(0.25))
		_cost_label.text = str(card_data.get("cost_text", ""))
		_cost_label.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
		_title_label.text = str(card_data.get("title", "Card"))
		_title_label.add_theme_font_size_override("font_size", int(card_data.get("title_size", 18)))
		_title_label.add_theme_color_override("font_color", ThemeManager.TEXT_PRIMARY)
		_body_label.text = str(card_data.get("body", ""))
		_body_label.add_theme_color_override("font_color", ThemeManager.TEXT_PRIMARY.darkened(0.08))
		_footer_label.text = str(card_data.get("footer", ""))
		_footer_label.add_theme_color_override("font_color", accent_color.lightened(0.2))

	_click_button.disabled = not is_playable


func _on_pressed() -> void:
	play_pop_animation()
	card_pressed.emit(card_data)
