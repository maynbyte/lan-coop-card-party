extends Node
## Programmatic dark-tabletop UI theme and StyleBox builders for mobile-first readability.

const BG_DARK := Color("#131621")
const SURFACE := Color("#1D2233")
const SURFACE_ALT := Color("#262D42")
const BORDER_SUBTLE := Color("#353F5C")
const TEXT_PRIMARY := Color("#F4F6FB")
const TEXT_MUTED := Color("#9BA6C2")

const ACCENT_BLUE := Color("#4DABF7")
const ACCENT_GREEN := Color("#51CF66")
const ACCENT_RED := Color("#FF6B6B")
const ACCENT_YELLOW := Color("#FFD43B")
const ACCENT_PURPLE := Color("#B197FC")
const ACCENT_ORANGE := Color("#FF922B")
const ACCENT_TEAL := Color("#38D9A9")

const AVATAR_COLORS := [
	"#4DABF7",
	"#FF6B6B",
	"#51CF66",
	"#FFD43B",
	"#B197FC",
	"#FF922B",
	"#38D9A9",
	"#F06595",
]

var app_theme: Theme


func _ready() -> void:
	app_theme = _build_theme()


func apply_to_root(control: Control) -> void:
	if app_theme == null:
		app_theme = _build_theme()
	control.theme = app_theme


func make_panel_box(bg: Color = SURFACE, border: Color = BORDER_SUBTLE, radius: int = 16, border_w: int = 2, pad: int = 14) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_w)
	box.set_corner_radius_all(radius)
	box.content_margin_left = pad
	box.content_margin_right = pad
	box.content_margin_top = pad
	box.content_margin_bottom = pad
	return box


func make_button_box(bg: Color, border: Color = Color.TRANSPARENT, radius: int = 14) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	if border != Color.TRANSPARENT:
		box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	return box


func style_accent_button(btn: Button, color: Color, text_color: Color = Color("#0E1222")) -> void:
	btn.add_theme_stylebox_override("normal", make_button_box(color))
	btn.add_theme_stylebox_override("hover", make_button_box(color.lightened(0.12)))
	btn.add_theme_stylebox_override("pressed", make_button_box(color.darkened(0.15)))
	btn.add_theme_stylebox_override("disabled", make_button_box(color.darkened(0.55)))
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color)
	btn.add_theme_color_override("font_pressed_color", text_color)
	btn.add_theme_color_override("font_disabled_color", TEXT_MUTED)
	btn.custom_minimum_size.y = max(btn.custom_minimum_size.y, 52.0)


func style_outline_button(btn: Button, border_color: Color = BORDER_SUBTLE) -> void:
	btn.add_theme_stylebox_override("normal", make_button_box(SURFACE_ALT, border_color))
	btn.add_theme_stylebox_override("hover", make_button_box(SURFACE_ALT.lightened(0.1), border_color.lightened(0.15)))
	btn.add_theme_stylebox_override("pressed", make_button_box(SURFACE, border_color))
	btn.add_theme_stylebox_override("disabled", make_button_box(SURFACE, BORDER_SUBTLE.darkened(0.3)))
	btn.add_theme_color_override("font_color", TEXT_PRIMARY)
	btn.custom_minimum_size.y = max(btn.custom_minimum_size.y, 48.0)


func make_badge(text: String, bg: Color, text_color: Color = Color("#0E1222")) -> PanelContainer:
	var panel := PanelContainer.new()
	var box := make_panel_box(bg, Color.TRANSPARENT, 10, 0, 6)
	box.content_margin_left = 10
	box.content_margin_right = 10
	panel.add_theme_stylebox_override("panel", box)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", text_color)
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(lbl)
	return panel


func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20

	t.set_color("font_color", "Label", TEXT_PRIMARY)
	t.set_color("font_color", "Button", TEXT_PRIMARY)
	t.set_color("font_hover_color", "Button", TEXT_PRIMARY)
	t.set_color("font_pressed_color", "Button", TEXT_PRIMARY)
	t.set_color("font_disabled_color", "Button", TEXT_MUTED)

	t.set_stylebox("panel", "PanelContainer", make_panel_box(SURFACE, BORDER_SUBTLE, 16, 2, 14))
	t.set_stylebox("normal", "Button", make_button_box(SURFACE_ALT, BORDER_SUBTLE, 14))
	t.set_stylebox("hover", "Button", make_button_box(SURFACE_ALT.lightened(0.1), ACCENT_BLUE, 14))
	t.set_stylebox("pressed", "Button", make_button_box(SURFACE, ACCENT_BLUE, 14))
	t.set_stylebox("disabled", "Button", make_button_box(SURFACE, BORDER_SUBTLE.darkened(0.3), 14))

	var le_normal := make_panel_box(BG_DARK, BORDER_SUBTLE, 12, 2, 12)
	var le_focus := make_panel_box(BG_DARK, ACCENT_BLUE, 12, 2, 12)
	t.set_stylebox("normal", "LineEdit", le_normal)
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_color("font_color", "LineEdit", TEXT_PRIMARY)
	t.set_color("font_placeholder_color", "LineEdit", TEXT_MUTED)

	var pb_bg := make_panel_box(BG_DARK, BORDER_SUBTLE, 10, 1, 2)
	var pb_fill := make_panel_box(ACCENT_GREEN, Color.TRANSPARENT, 8, 0, 2)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	return t
