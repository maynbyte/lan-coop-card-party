extends Control
## Full-screen landscape game wrapper mounting the active GameModeBase edge-to-edge:
## - NO in-game ← LOBBY button on the tabletop (prevents accidental quits!)
## - Top-left shows ONLY the clean mode badge (e.g. CLASSIC UNO!)
## - Top-right hosts the glossy ⚙ Settings & Pause Menu button (Return to Lobby / Leave lives inside ⚙)
## - Floating comic toast notifications near top-center.

var _mode_title_label: Label
var _mode_pill: PanelContainer
var _settings_btn: Button
var _settings_modal: SettingsModal
var _mount_point: Control
var _toast_panel: PanelContainer
var _toast_label: Label
var _active_mode: GameModeBase = null
var _toast_tween: Tween = null


func _ready() -> void:
	ThemeManager.apply_to_root(self)
	_build_ui()
	NetworkManager.game_state_received.connect(_on_game_state_received)
	NetworkManager.toast_received.connect(_on_toast_received)


func _exit_tree() -> void:
	if NetworkManager.game_state_received.is_connected(_on_game_state_received):
		NetworkManager.game_state_received.disconnect(_on_game_state_received)
	if NetworkManager.toast_received.is_connected(_on_toast_received):
		NetworkManager.toast_received.disconnect(_on_toast_received)


func load_mode(mode_id: String) -> void:
	if _active_mode != null:
		_active_mode.queue_free()
		_active_mode = null

	var meta := GameRegistry.get_mode(mode_id)
	var preset_id := str(NetworkManager.game_settings.get("preset_id", "classic"))
	var preset_meta := UnoSettings.get_preset(preset_id)
	var preset_label := "CUSTOM UNO!" if preset_id == "custom" else str(preset_meta["name"]).to_upper()
	var pill_col := ThemeManager.BTN_PURPLE if preset_id == "custom" else Color(str(preset_meta.get("color", meta["accent"])))

	_mode_title_label.text = preset_label if mode_id == "uno" else str(meta["title"]).to_upper()
	_mode_pill.add_theme_stylebox_override("panel", ThemeManager.make_button_box(pill_col, ThemeManager.INK_DARK, 14, 3, 4))

	var script_res: Script = load(meta["script_path"])
	if script_res == null:
		push_error("GameShell: Failed to load mode script: %s" % meta["script_path"])
		return

	var instance: GameModeBase = script_res.new()
	_active_mode = instance
	_mount_point.add_child(instance)
	NetworkManager.register_active_mode(instance)
	instance.setup_mode(
		NetworkManager.is_host(),
		NetworkManager.get_local_peer_id(),
		NetworkManager.players,
		NetworkManager.get_ordered_player_ids()
	)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Full-screen tabletop mount point
	_mount_point = Control.new()
	_mount_point.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_mount_point)

	# Floating Top-Right: Clean Mode Badge + Sound Button (NO Lobby button on the tabletop!)
	var top_hud := HBoxContainer.new()
	top_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hud.anchor_left = 1.0
	top_hud.anchor_right = 1.0
	top_hud.anchor_top = 0.0
	top_hud.anchor_bottom = 0.0
	top_hud.offset_left = -250
	top_hud.offset_right = -14
	top_hud.offset_top = 10
	top_hud.offset_bottom = 48
	top_hud.alignment = BoxContainer.ALIGNMENT_END
	top_hud.add_theme_constant_override("separation", 8)
	add_child(top_hud)

	_mode_pill = PanelContainer.new()
	_mode_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_pill.add_theme_stylebox_override("panel", ThemeManager.make_button_box(ThemeManager.BTN_RED, ThemeManager.INK_DARK, 14, 3, 4))
	top_hud.add_child(_mode_pill)
	top_hud.add_child(SoundButton.new())

	_mode_title_label = Label.new()
	_mode_title_label.text = "CLASSIC UNO!"
	_mode_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(_mode_title_label, 13, Color.WHITE, 4)
	_mode_pill.add_child(_mode_title_label)

	# Floating Bottom-Left: Glossy Gold ⚙ Settings & Pause Menu Gear Button (matching reference!)
	_settings_btn = Button.new()
	_settings_btn.text = "⚙"
	_settings_btn.anchor_left = 0.0
	_settings_btn.anchor_right = 0.0
	_settings_btn.anchor_top = 1.0
	_settings_btn.anchor_bottom = 1.0
	_settings_btn.offset_left = 14
	_settings_btn.offset_right = 60
	_settings_btn.offset_top = -56
	_settings_btn.offset_bottom = -12
	_settings_btn.add_theme_font_size_override("font_size", 22)
	ThemeManager.style_accent_button(_settings_btn, ThemeManager.BTN_YELLOW, ThemeManager.INK_DARK)
	AudioManager.set_button_cue(_settings_btn, "tab")
	_settings_btn.pressed.connect(func(): _settings_modal.open_modal(true))
	add_child(_settings_btn)

	# Floating Comic Toast Banner
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.anchor_left = 0.28
	_toast_panel.anchor_right = 0.72
	_toast_panel.anchor_top = 0.14
	_toast_panel.anchor_bottom = 0.14
	_toast_panel.offset_bottom = 44
	add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeManager.style_comic_label(_toast_label, 15, ThemeManager.INK_DARK, 0)
	_toast_panel.add_child(_toast_label)

	# Settings & In-Game Pause Overlay (hosts Return to Lobby / Leave Game safely!)
	_settings_modal = SettingsModal.new()
	_settings_modal.return_to_lobby_requested.connect(_on_back_pressed)
	add_child(_settings_modal)


func _on_back_pressed() -> void:
	if NetworkManager.is_host():
		NetworkManager.request_return_to_lobby()
	else:
		NetworkManager.leave_room()
		NetworkManager.disconnected.emit("Left the game.")


func _on_game_state_received(state: Dictionary) -> void:
	if _active_mode != null:
		_active_mode.apply_state(state)


func _on_toast_received(message: String, accent_hex: String) -> void:
	_toast_label.text = message
	var accent := Color(accent_hex)
	_toast_panel.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, accent, 16, 4, 8, 4))
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(func(): _toast_panel.visible = false)
