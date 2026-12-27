class_name UnoCardView
extends PanelContainer
## Authentic tactile UNO! card widget with oval center emblem, corner pips,
## playable/jump-in highlights, and spring tap animation.

signal card_pressed(card_data: Dictionary)

const COLOR_HEX := {
	"Red": "#E53935",
	"Blue": "#1E88E5",
	"Green": "#43A047",
	"Yellow": "#F9A825",
	"Wild": "#1B1F30",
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
var _top_pip: Label
var _center_oval: PanelContainer
var _center_symbol: Label
var _sub_label: Label
var _bot_pip: Label
var _jump_badge: Label
var _btn: Button


func _init() -> void:
	custom_minimum_size = Vector2(118, 170)


func _ready() -> void:
	_build_internal()
	_refresh()


func configure(data: Dictionary) -> void:
	card_data = data.duplicate(true)
	if data.has("min_size"):
		custom_minimum_size = data["min_size"]
	if is_node_ready():
		_refresh()


func _build_internal() -> void:
	if _btn != null:
		return
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 7)
	margin.add_theme_constant_override("margin_right", 7)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	margin.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)

	_top_pip = Label.new()
	_top_pip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_pip.add_theme_font_size_override("font_size", 16)
	_top_pip.add_theme_color_override("font_color", Color.WHITE)
	top_row.add_child(_top_pip)

	_jump_badge = Label.new()
	_jump_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_jump_badge.add_theme_font_size_override("font_size", 11)
	_jump_badge.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
	top_row.add_child(_jump_badge)

	_center_oval = PanelContainer.new()
	_center_oval.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_center_oval)

	var oval_v := VBoxContainer.new()
	oval_v.alignment = BoxContainer.ALIGNMENT_CENTER
	oval_v.add_theme_constant_override("separation", 0)
	_center_oval.add_child(oval_v)

	_center_symbol = Label.new()
	_center_symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_symbol.add_theme_font_size_override("font_size", 36)
	oval_v.add_child(_center_symbol)

	_sub_label = Label.new()
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_label.add_theme_font_size_override("font_size", 11)
	oval_v.add_child(_sub_label)

	_bot_pip = Label.new()
	_bot_pip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bot_pip.add_theme_font_size_override("font_size", 16)
	_bot_pip.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(_bot_pip)

	_btn = Button.new()
	_btn.flat = true
	_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		_btn.add_theme_stylebox_override(s, empty)
	_btn.pressed.connect(_on_pressed)
	add_child(_btn)


func _refresh() -> void:
	var c_name := str(card_data.get("display_color", card_data.get("color", "Red")))
	var val := str(card_data.get("value", "0"))
	var playable := bool(card_data.get("playable", true))
	var is_jump := bool(card_data.get("jump_in", false))
	var is_back := bool(card_data.get("card_back", false))

	if is_back:
		add_theme_stylebox_override("panel", ThemeManager.make_panel_box(Color("#1A1D2B"), Color.WHITE, 14, 3, 2))
		_center_oval.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(Color("#E53935"), Color("#FFD43B"), 26, 2, 4))
		_top_pip.text = "UNO"
		_bot_pip.text = str(card_data.get("deck_count_text", ""))
		_jump_badge.text = ""
		_center_symbol.text = "DRAW"
		_center_symbol.add_theme_font_size_override("font_size", 22)
		_center_symbol.add_theme_color_override("font_color", Color("#FFD43B"))
		_sub_label.text = str(card_data.get("subtitle", "TAP"))
		_sub_label.add_theme_color_override("font_color", Color.WHITE)
		modulate = Color.WHITE if playable else Color(1, 1, 1, 0.55)
		_btn.disabled = not playable
		return

	var bg_col := Color(COLOR_HEX.get(c_name, "#1B1F30"))
	var border_col := Color("#FFD43B") if is_jump else (Color.WHITE if playable else Color(1, 1, 1, 0.45))
	var border_w := 4 if is_jump else 3
	add_theme_stylebox_override("panel", ThemeManager.make_panel_box(bg_col, border_col, 14, border_w, 2))

	var oval_bg := Color(1, 1, 1, 0.94)
	var oval_border := Color("#B197FC") if c_name == "Wild" else Color.TRANSPARENT
	_center_oval.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(oval_bg, oval_border, 28, 2 if c_name == "Wild" else 0, 4))

	var sym: String = str(VALUE_SYMBOLS.get(val, val))
	var sub: String = str(VALUE_SUBTITLES.get(val, ""))
	_top_pip.text = sym
	_bot_pip.text = sym
	_jump_badge.text = "JUMP!" if is_jump else ""
	_center_symbol.text = sym
	_center_symbol.add_theme_font_size_override("font_size", 26 if sym.length() >= 3 else 36)
	var ink := Color("#1B1F30") if c_name == "Wild" else bg_col.darkened(0.08)
	_center_symbol.add_theme_color_override("font_color", ink)
	_sub_label.text = sub
	_sub_label.add_theme_color_override("font_color", ink)

	modulate = Color.WHITE if playable else Color(0.85, 0.85, 0.9, 0.48)
	_btn.disabled = not playable


func _on_pressed() -> void:
	pivot_offset = size * 0.5
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.1, 1.1), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, 0.1)
	card_pressed.emit(card_data)
