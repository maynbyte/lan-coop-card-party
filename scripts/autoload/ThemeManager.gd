extends Node
## Cartoony comic-outline & glossy 3D-bevel UI theme system for UNO! Party.

# Core Comic Palette
const INK_DARK := Color("#16233E")
const CREAM_CARD := Color("#FFFDF5")
const CREAM_SLOT := Color("#F6F1DF")
const CREAM_BORDER := Color("#D8CEB2")

const SKY_CENTER := Color("#36B9F5")
const SKY_EDGE := Color("#0B6FD3")

const TABLE_FELT := Color("#179E7B")
const TABLE_FELT_RAY := Color("#21B48D")
const TABLE_FELT_DARK := Color("#0D6E55")
const TABLE_WOOD := Color("#B87035")
const TABLE_WOOD_LIGHT := Color("#D98E4B")
const TABLE_WOOD_DARK := Color("#6E3B16")

const BTN_GREEN := Color("#36C94E")
const BTN_BLUE := Color("#2398F2")
const BTN_ORANGE := Color("#FF941A")
const BTN_RED := Color("#F03E3E")
const BTN_YELLOW := Color("#FFD43B")
const BTN_PURPLE := Color("#8B5CF6")
const BTN_TEAL := Color("#1FC4A6")
const BTN_GRAY := Color("#A8B4C7")

# Backward-compatible theme constants
const BG_DARK := Color("#1172D1")
const SURFACE := Color("#FFFDF5")
const SURFACE_ALT := Color("#F6F1DF")
const BORDER_SUBTLE := Color("#16233E")
const TEXT_PRIMARY := Color("#16233E")
const TEXT_MUTED := Color("#546482")

const ACCENT_BLUE := Color("#2398F2")
const ACCENT_GREEN := Color("#36C94E")
const ACCENT_RED := Color("#F03E3E")
const ACCENT_YELLOW := Color("#FFD43B")
const ACCENT_PURPLE := Color("#8B5CF6")
const ACCENT_ORANGE := Color("#FF941A")
const ACCENT_TEAL := Color("#1FC4A6")

const AVATAR_COLORS := [
	"#FF6B9D",
	"#2398F2",
	"#36C94E",
	"#FFD43B",
	"#8B5CF6",
	"#FF941A",
	"#1FC4A6",
	"#F03E3E",
]

var app_theme: Theme


func _ready() -> void:
	app_theme = _build_theme()


func apply_to_root(control: Control) -> void:
	if app_theme == null:
		app_theme = _build_theme()
	control.theme = app_theme


func make_panel_box(bg: Color = SURFACE, border: Color = INK_DARK, radius: int = 18, border_w: int = 3, pad: int = 12) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_w)
	box.set_corner_radius_all(radius)
	box.content_margin_left = pad
	box.content_margin_right = pad
	box.content_margin_top = pad
	box.content_margin_bottom = pad
	if border_w > 0:
		box.shadow_color = Color(0.05, 0.09, 0.2, 0.28)
		box.shadow_size = 2
		box.shadow_offset = Vector2(0, 4)
	return box


func make_cartoon_panel(bg: Color = CREAM_CARD, border: Color = INK_DARK, radius: int = 22, border_w: int = 4, pad: int = 14, shadow_y: int = 6) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_w)
	box.border_width_bottom = border_w + 3
	box.set_corner_radius_all(radius)
	box.content_margin_left = pad
	box.content_margin_right = pad
	box.content_margin_top = pad
	box.content_margin_bottom = pad
	box.shadow_color = Color(0.05, 0.09, 0.2, 0.34)
	box.shadow_size = 2
	box.shadow_offset = Vector2(0, shadow_y)
	return box


func make_button_box(bg: Color, border: Color = INK_DARK, radius: int = 16, border_w: int = 3, bevel: int = 5) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	var actual_border := border if border != Color.TRANSPARENT else INK_DARK
	box.border_color = actual_border
	box.border_width_left = border_w
	box.border_width_right = border_w
	box.border_width_top = border_w
	box.border_width_bottom = border_w + bevel
	box.set_corner_radius_all(radius)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 8
	box.content_margin_bottom = 10
	box.shadow_color = Color(0.05, 0.09, 0.2, 0.28)
	box.shadow_size = 1
	box.shadow_offset = Vector2(0, 3)
	return box


func style_accent_button(btn: Button, color: Color, text_color: Color = Color.WHITE) -> void:
	btn.add_theme_stylebox_override("normal", make_button_box(color, INK_DARK, 16, 3, 5))
	btn.add_theme_stylebox_override("hover", make_button_box(color.lightened(0.1), INK_DARK, 16, 3, 5))
	var pressed_box := make_button_box(color.darkened(0.1), INK_DARK, 16, 3, 2)
	pressed_box.content_margin_top = 11
	pressed_box.content_margin_bottom = 7
	pressed_box.shadow_offset = Vector2(0, 1)
	btn.add_theme_stylebox_override("pressed", pressed_box)
	btn.add_theme_stylebox_override("disabled", make_button_box(color.lerp(BTN_GRAY, 0.65), INK_DARK.lightened(0.25), 16, 2, 3))
	btn.add_theme_stylebox_override("focus", make_button_box(color.lightened(0.06), BTN_YELLOW, 16, 3, 5))

	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color)
	btn.add_theme_color_override("font_pressed_color", text_color)
	btn.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.65))
	if text_color.get_luminance() > 0.55:
		btn.add_theme_color_override("font_outline_color", INK_DARK)
		btn.add_theme_constant_override("outline_size", 4)
	else:
		btn.add_theme_constant_override("outline_size", 0)
	btn.custom_minimum_size.y = maxf(btn.custom_minimum_size.y, 44.0)


func style_outline_button(btn: Button, border_color: Color = INK_DARK) -> void:
	var bcol := INK_DARK if border_color == Color.TRANSPARENT else border_color
	btn.add_theme_stylebox_override("normal", make_button_box(CREAM_CARD, bcol, 15, 3, 4))
	btn.add_theme_stylebox_override("hover", make_button_box(CREAM_CARD.lerp(bcol, 0.14), bcol, 15, 3, 4))
	var pressed_box := make_button_box(CREAM_SLOT, bcol, 15, 3, 2)
	pressed_box.content_margin_top = 10
	pressed_box.content_margin_bottom = 8
	btn.add_theme_stylebox_override("pressed", pressed_box)
	btn.add_theme_stylebox_override("disabled", make_button_box(CREAM_SLOT, CREAM_BORDER, 15, 2, 2))
	btn.add_theme_color_override("font_color", INK_DARK)
	btn.add_theme_color_override("font_hover_color", INK_DARK)
	btn.add_theme_color_override("font_pressed_color", INK_DARK)
	btn.add_theme_color_override("font_disabled_color", TEXT_MUTED)
	btn.add_theme_constant_override("outline_size", 0)
	btn.custom_minimum_size.y = maxf(btn.custom_minimum_size.y, 40.0)


func style_comic_label(lbl: Label, font_size: int, color: Color = Color.WHITE, outline_size: int = 5) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if outline_size > 0:
		lbl.add_theme_color_override("font_outline_color", INK_DARK)
		lbl.add_theme_constant_override("outline_size", outline_size)
	else:
		lbl.add_theme_constant_override("outline_size", 0)


func make_badge(text: String, bg: Color, text_color: Color = Color.WHITE) -> PanelContainer:
	var panel := PanelContainer.new()
	var box := make_panel_box(bg, INK_DARK, 12, 2, 4)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.shadow_offset = Vector2(0, 2)
	panel.add_theme_stylebox_override("panel", box)
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var use_outline := 3 if text_color.get_luminance() > 0.55 else 0
	style_comic_label(lbl, 13, text_color, use_outline)
	panel.add_child(lbl)
	return panel


func make_pill_header(text: String, bg: Color = BTN_BLUE) -> PanelContainer:
	var panel := PanelContainer.new()
	var box := make_button_box(bg, INK_DARK, 14, 3, 4)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 5
	box.content_margin_bottom = 7
	panel.add_theme_stylebox_override("panel", box)
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	style_comic_label(lbl, 17, Color.WHITE, 4)
	panel.add_child(lbl)
	return panel


func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 17

	t.set_color("font_color", "Label", TEXT_PRIMARY)
	t.set_color("font_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", TEXT_MUTED)

	t.set_stylebox("panel", "PanelContainer", make_cartoon_panel(CREAM_CARD, INK_DARK, 20, 4, 14, 5))
	t.set_stylebox("normal", "Button", make_button_box(BTN_BLUE, INK_DARK, 15, 3, 5))
	t.set_stylebox("hover", "Button", make_button_box(BTN_BLUE.lightened(0.1), INK_DARK, 15, 3, 5))
	t.set_stylebox("pressed", "Button", make_button_box(BTN_BLUE.darkened(0.1), INK_DARK, 15, 3, 2))
	t.set_stylebox("disabled", "Button", make_button_box(BTN_GRAY, INK_DARK.lightened(0.2), 15, 2, 2))

	var le_normal := make_panel_box(Color.WHITE, INK_DARK, 12, 3, 10)
	var le_focus := make_panel_box(Color.WHITE, BTN_BLUE, 12, 3, 10)
	t.set_stylebox("normal", "LineEdit", le_normal)
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_color("font_color", "LineEdit", INK_DARK)
	t.set_color("font_placeholder_color", "LineEdit", TEXT_MUTED)
	t.set_color("caret_color", "LineEdit", BTN_BLUE)

	var pb_bg := make_panel_box(CREAM_SLOT, INK_DARK, 10, 2, 2)
	var pb_fill := make_panel_box(BTN_GREEN, Color.TRANSPARENT, 8, 0, 2)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	return t
