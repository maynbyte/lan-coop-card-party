class_name SoundButton
extends Button
## Lives with each screen so leaving the room also closes the overlay.

var _layer: CanvasLayer
var _save_timer: Timer
var _effects_slider: HSlider
var _effects_label: Label


func _ready() -> void:
	text = "SOUND"
	custom_minimum_size = Vector2(88, 42)
	ThemeManager.style_accent_button(self, ThemeManager.BTN_PURPLE)
	add_theme_font_size_override("font_size", 14)
	pressed.connect(_open)
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.timeout.connect(_save)
	add_child(_save_timer)


func _open() -> void:
	if _layer != null:
		# The Settings switch can change the level while this panel is hidden.
		_effects_slider.set_value_no_signal(AudioManager.effects)
		_effects_label.text = _level_text(AudioManager.effects)
		_layer.show()
		return
	_layer = CanvasLayer.new()
	_layer.layer = 10
	add_child(_layer)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.07, 0.15, 0.65)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 480
	panel.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(
		ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 24, 4, 26))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := Label.new()
	title.text = "SOUND"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(title, 30, ThemeManager.BTN_PURPLE, 0)
	box.add_child(title)
	_add_slider(box, "Sound effects", true)
	_add_slider(box, "Music", false)
	var done := Button.new()
	done.text = "DONE"
	done.custom_minimum_size.y = 52
	ThemeManager.style_accent_button(done, ThemeManager.BTN_GREEN)
	done.pressed.connect(_close)
	box.add_child(done)


func _add_slider(box: VBoxContainer, caption: String, is_sfx: bool) -> void:
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := Label.new()
	label.text = caption
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeManager.style_comic_label(label, 20, ThemeManager.INK_DARK, 0)
	row.add_child(label)
	var value_label := Label.new()
	ThemeManager.style_comic_label(value_label, 20, ThemeManager.BTN_PURPLE, 0)
	row.add_child(value_label)
	var slider := HSlider.new()
	slider.custom_minimum_size.y = 44
	slider.accessibility_name = caption
	var track := ThemeManager.make_panel_box(ThemeManager.CREAM_BORDER, ThemeManager.INK_DARK, 6, 1, 5)
	var fill := ThemeManager.make_panel_box(ThemeManager.BTN_PURPLE, ThemeManager.INK_DARK, 6, 1, 5)
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	slider.value = AudioManager.effects if is_sfx else AudioManager.music
	value_label.text = _level_text(int(slider.value))
	slider.value_changed.connect(func(level: float):
		value_label.text = _level_text(int(level))
		if is_sfx:
			AudioManager.set_levels(int(level), AudioManager.music)
		else:
			AudioManager.set_levels(AudioManager.effects, int(level))
		_save_timer.start(0.3)
	)
	if is_sfx:
		_effects_slider = slider
		_effects_label = value_label
		slider.drag_ended.connect(func(changed: bool):
			if changed:
				AudioManager.play("play")
		)
	box.add_child(slider)


func _level_text(level: int) -> String:
	return "Muted" if level == 0 else "%d%%" % level


func _unhandled_key_input(event: InputEvent) -> void:
	if _layer != null and _layer.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	_layer.hide()
	_flush()
	grab_focus()


func _exit_tree() -> void:
	_flush()


func _flush() -> void:
	if _save_timer != null and not _save_timer.is_stopped():
		_save_timer.stop()
		_save()


func _save() -> void:
	if AudioManager.save_settings() != OK:
		push_warning("Could not save sound preferences.")
