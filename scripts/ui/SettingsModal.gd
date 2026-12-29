class_name SettingsModal
extends ColorRect
## Cartoony 2-column Player Preferences & In-Game Pause Modal for UNO! Party.
## Used from the top-right ⚙ gear button on both the Home Screen and In-Game Tabletop.

signal closed()
signal return_to_lobby_requested()

var in_game_mode: bool = false
var _left_col: VBoxContainer
var _right_col: VBoxContainer
var _leave_btn: Button


func _ready() -> void:
	visible = false
	color = Color(0.05, 0.09, 0.2, 0.66)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 90
	_build_ui()
	PlayerSettings.settings_changed.connect(_rebuild_controls)


func _exit_tree() -> void:
	if PlayerSettings.settings_changed.is_connected(_rebuild_controls):
		PlayerSettings.settings_changed.disconnect(_rebuild_controls)


func open_modal(p_in_game: bool = false) -> void:
	in_game_mode = p_in_game
	if _leave_btn != null:
		_leave_btn.visible = in_game_mode
		_leave_btn.text = "← RETURN TO LOBBY" if NetworkManager.is_host() else "← LEAVE GAME"
	_rebuild_controls()
	visible = true
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.14)


func close_modal() -> void:
	visible = false
	closed.emit()


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(760, 444)
	box.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.BTN_YELLOW, 24, 5, 18, 8))
	center.add_child(box)

	var outer_v := VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", 10)
	box.add_child(outer_v)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	outer_v.add_child(hdr)

	var sp_l := Control.new()
	sp_l.custom_minimum_size.x = 40
	hdr.add_child(sp_l)

	var title_wrap := CenterContainer.new()
	title_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_wrap)
	title_wrap.add_child(ThemeManager.make_pill_header("⚙ SETTINGS", ThemeManager.BTN_BLUE))

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(40, 38)
	ThemeManager.style_accent_button(close_btn, ThemeManager.BTN_RED, Color.WHITE)
	close_btn.pressed.connect(close_modal)
	hdr.add_child(close_btn)

	# Scrollable Two-Column Preferences Grid (fits cleanly at 100%, 125%, and 135% zoom)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer_v.add_child(scroll)

	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	scroll.add_child(cols)

	_left_col = VBoxContainer.new()
	_left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_col.add_theme_constant_override("separation", 7)
	cols.add_child(_left_col)

	_right_col = VBoxContainer.new()
	_right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_col.add_theme_constant_override("separation", 7)
	cols.add_child(_right_col)

	# Footer Row
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	outer_v.add_child(footer)

	var reset_btn := Button.new()
	reset_btn.text = "↺ RESET"
	reset_btn.custom_minimum_size = Vector2(124, 44)
	reset_btn.add_theme_font_size_override("font_size", 14)
	ThemeManager.style_accent_button(reset_btn, ThemeManager.BTN_PURPLE, Color.WHITE)
	AudioManager.set_button_cue(reset_btn, "confirm")
	reset_btn.pressed.connect(func(): PlayerSettings.reset_defaults())
	footer.add_child(reset_btn)

	_leave_btn = Button.new()
	_leave_btn.visible = false
	_leave_btn.text = "← RETURN TO LOBBY"
	_leave_btn.custom_minimum_size = Vector2(190, 44)
	_leave_btn.add_theme_font_size_override("font_size", 14)
	ThemeManager.style_accent_button(_leave_btn, ThemeManager.BTN_RED, Color.WHITE)
	_leave_btn.pressed.connect(func():
		close_modal()
		return_to_lobby_requested.emit()
	)
	footer.add_child(_leave_btn)

	var sp_f := Control.new()
	sp_f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(sp_f)

	var save_btn := Button.new()
	save_btn.text = "SAVE & CLOSE ✓"
	save_btn.custom_minimum_size = Vector2(210, 46)
	save_btn.add_theme_font_size_override("font_size", 17)
	ThemeManager.style_accent_button(save_btn, ThemeManager.BTN_GREEN, Color.WHITE)
	AudioManager.set_button_cue(save_btn, "confirm")
	save_btn.pressed.connect(close_modal)
	footer.add_child(save_btn)

	_rebuild_controls()


func _rebuild_controls() -> void:
	if _left_col == null or _right_col == null:
		return
	for c in _left_col.get_children():
		_left_col.remove_child(c)
		c.queue_free()
	for c in _right_col.get_children():
		_right_col.remove_child(c)
		c.queue_free()

	# LEFT COLUMN: Appearance, Hand & Performance
	var l_hdr := Label.new()
	l_hdr.text = "APPEARANCE & PERFORMANCE"
	ThemeManager.style_comic_label(l_hdr, 13, ThemeManager.BTN_ORANGE, 3)
	_left_col.add_child(l_hdr)

	_add_segment_card(_left_col, "Menu Theme", "menu_theme", ["cartoon", "sunset", "night"], ["Day", "Sunset", "Night"], PlayerSettings.menu_theme)
	_add_segment_card(_left_col, "Table Felt", "table_felt", ["emerald", "royal", "arcade"], ["Emerald", "Royal", "Arcade"], PlayerSettings.table_felt)
	_add_segment_card(_left_col, "Screen Zoom", "zoom_percent", [100, 125, 135], ["100%", "125%", "135%"], PlayerSettings.zoom_percent)
	_add_segment_card(_left_col, "Hand Sort", "hand_sort_mode", ["color", "value", "manual"], ["Color", "Value", "Manual"], PlayerSettings.hand_sort_mode)
	_add_segment_card(_left_col, "Frame Rate Cap", "fps_limit", [30, 60], ["30 FPS", "60 FPS"], PlayerSettings.fps_limit)
	_add_toggle_card(_left_col, "Reduced Motion", "Calm effects & disable bounces", "reduced_motion", PlayerSettings.reduced_motion)

	# RIGHT COLUMN: Gameplay & Feedback
	var r_hdr := Label.new()
	r_hdr.text = "GAMEPLAY & FEEDBACK"
	ThemeManager.style_comic_label(r_hdr, 13, ThemeManager.BTN_ORANGE, 3)
	_right_col.add_child(r_hdr)

	_add_toggle_card(_right_col, "Sound Effects", "Card swooshes & alert chimes", "sfx_enabled", PlayerSettings.sfx_enabled)
	_add_toggle_card(_right_col, "Voice Cues (Opt-In)", "Optional vocal callouts & cheers", "voice_cues_enabled", PlayerSettings.voice_cues_enabled)
	_add_segment_card(_right_col, "Screen Shake", "screen_shake", ["off", "low", "normal"], ["Off", "Low", "Normal"], PlayerSettings.screen_shake)
	_add_toggle_card(_right_col, "Haptic Vibration", "Vibrate on plays & catches", "haptics_enabled", PlayerSettings.haptics_enabled)
	_add_toggle_card(_right_col, "Draw Hint Arrow", "Point to deck when no cards match", "draw_hint_arrow", PlayerSettings.draw_hint_arrow)
	_add_toggle_card(_right_col, "In-Game Emotes", "Show and hear player reactions", "emotes_enabled", PlayerSettings.emotes_enabled)


func _add_segment_card(parent: VBoxContainer, title: String, key: String, values: Array, labels: Array, current_val: Variant) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.CREAM_SLOT, ThemeManager.CREAM_BORDER, 14, 2, 8))
	parent.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)

	var lbl := Label.new()
	lbl.text = title
	ThemeManager.style_comic_label(lbl, 14, ThemeManager.INK_DARK, 0)
	v.add_child(lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	v.add_child(row)

	for i in range(values.size()):
		var opt_val = values[i]
		var is_sel: bool = (opt_val == current_val)
		var btn := Button.new()
		btn.text = str(labels[i])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y = 32
		btn.add_theme_font_size_override("font_size", 13)
		if is_sel:
			ThemeManager.style_accent_button(btn, ThemeManager.BTN_YELLOW, ThemeManager.INK_DARK)
		else:
			ThemeManager.style_accent_button(btn, ThemeManager.BTN_BLUE, Color.WHITE)
			btn.modulate = Color(1, 1, 1, 0.8)
		AudioManager.set_button_cue(btn, "swatch")
		btn.pressed.connect(func(): PlayerSettings.set_pref(key, opt_val))
		row.add_child(btn)


func _add_toggle_card(parent: VBoxContainer, title: String, subtitle: String, key: String, current_val: bool) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.CREAM_SLOT, ThemeManager.CREAM_BORDER, 14, 2, 9))
	parent.add_child(card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)

	var text_v := VBoxContainer.new()
	text_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_v.add_theme_constant_override("separation", 1)
	row.add_child(text_v)

	var t_lbl := Label.new()
	t_lbl.text = title
	ThemeManager.style_comic_label(t_lbl, 14, ThemeManager.INK_DARK, 0)
	text_v.add_child(t_lbl)

	var s_lbl := Label.new()
	s_lbl.text = subtitle
	ThemeManager.style_comic_label(s_lbl, 11, ThemeManager.TEXT_MUTED, 0)
	text_v.add_child(s_lbl)

	var btn := Button.new()
	btn.text = "ON" if current_val else "OFF"
	btn.custom_minimum_size = Vector2(72, 34)
	btn.add_theme_font_size_override("font_size", 13)
	ThemeManager.style_accent_button(btn, ThemeManager.BTN_GREEN if current_val else ThemeManager.BTN_GRAY, Color.WHITE)
	AudioManager.set_button_cue(btn, "swatch" if current_val else "confirm")
	btn.pressed.connect(func(): PlayerSettings.set_pref(key, not current_val))
	row.add_child(btn)
