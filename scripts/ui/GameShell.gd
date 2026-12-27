extends Control
## Shared game wrapper hosting the active GameModeBase node, top HUD bar, and toast notifications.

var _mode_title_label: Label
var _lobby_btn: Button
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
	var preset_label := "Custom UNO!" if preset_id == "custom" else str(UnoSettings.get_preset(preset_id)["name"])
	_mode_title_label.text = preset_label if mode_id == "uno" else meta["title"]
	_mode_title_label.add_theme_color_override("font_color", Color(meta["accent"]))
	_lobby_btn.text = "← Lobby" if NetworkManager.is_host() else "← Leave"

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
	var bg := ColorRect.new()
	bg.color = ThemeManager.BG_DARK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 0)
	add_child(vbox)

	var top_bar := PanelContainer.new()
	top_bar.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.SURFACE, ThemeManager.BORDER_SUBTLE, 0, 1, 10))
	vbox.add_child(top_bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	top_bar.add_child(row)

	_lobby_btn = Button.new()
	_lobby_btn.text = "← Lobby"
	_lobby_btn.custom_minimum_size = Vector2(110, 44)
	ThemeManager.style_outline_button(_lobby_btn, ThemeManager.BORDER_SUBTLE)
	_lobby_btn.pressed.connect(_on_back_pressed)
	row.add_child(_lobby_btn)

	_mode_title_label = Label.new()
	_mode_title_label.text = "Game"
	_mode_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_title_label.add_theme_font_size_override("font_size", 22)
	row.add_child(_mode_title_label)

	var me_badge := ThemeManager.make_badge(
		NetworkManager.local_player_name,
		Color(NetworkManager.local_avatar_color)
	)
	row.add_child(me_badge)

	_mount_point = Control.new()
	_mount_point.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mount_point.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(_mount_point)

	# Floating Toast Banner
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.anchor_left = 0.08
	_toast_panel.anchor_right = 0.92
	_toast_panel.anchor_top = 0.09
	_toast_panel.anchor_bottom = 0.09
	_toast_panel.offset_bottom = 52
	add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.add_theme_font_size_override("font_size", 16)
	_toast_panel.add_child(_toast_label)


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
	_toast_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.SURFACE, accent, 12, 2, 10))
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(func(): _toast_panel.visible = false)
