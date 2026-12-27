extends Control
## Home screen: Player profile, Host LAN Party, Auto-discovered LAN rooms, and Manual IP Join.

signal navigate_to_lobby()

var _name_input: LineEdit
var _room_input: LineEdit
var _ip_input: LineEdit
var _status_label: Label
var _rooms_list: VBoxContainer
var _color_buttons: Array = []
var _selected_color: String = ThemeManager.AVATAR_COLORS[0]


func _ready() -> void:
	ThemeManager.apply_to_root(self)
	_build_ui()
	LanDiscovery.rooms_updated.connect(_on_rooms_updated)
	NetworkManager.connection_succeeded.connect(_on_connection_succeeded)
	NetworkManager.connection_failed.connect(_on_connection_failed)
	LanDiscovery.start_listening()


func _exit_tree() -> void:
	if LanDiscovery.rooms_updated.is_connected(_on_rooms_updated):
		LanDiscovery.rooms_updated.disconnect(_on_rooms_updated)
	if NetworkManager.connection_succeeded.is_connected(_on_connection_succeeded):
		NetworkManager.connection_succeeded.disconnect(_on_connection_succeeded)
	if NetworkManager.connection_failed.is_connected(_on_connection_failed):
		NetworkManager.connection_failed.disconnect(_on_connection_failed)
	LanDiscovery.stop_listening()


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = ThemeManager.BG_DARK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	scroll.add_child(margin)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 18)
	margin.add_child(root)

	# Header
	var title := Label.new()
	title.text = "LAN Co-Op Card Party"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
	root.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "5 Co-Op Card Games in 1 APK • Same Wi-Fi or Hotspot"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 17)
	subtitle.add_theme_color_override("font_color", ThemeManager.TEXT_MUTED)
	root.add_child(subtitle)

	# Profile Panel
	var profile_panel := PanelContainer.new()
	root.add_child(profile_panel)
	var p_vbox := VBoxContainer.new()
	p_vbox.add_theme_constant_override("separation", 10)
	profile_panel.add_child(p_vbox)

	var p_hdr := Label.new()
	p_hdr.text = "Your Profile"
	p_hdr.add_theme_font_size_override("font_size", 20)
	p_vbox.add_child(p_hdr)

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Enter your nickname..."
	_name_input.text = NetworkManager.local_player_name
	_name_input.max_length = 16
	p_vbox.add_child(_name_input)

	var color_row := HBoxContainer.new()
	color_row.add_theme_constant_override("separation", 8)
	color_row.alignment = BoxContainer.ALIGNMENT_CENTER
	p_vbox.add_child(color_row)

	for hex in ThemeManager.AVATAR_COLORS:
		var cbtn := Button.new()
		cbtn.custom_minimum_size = Vector2(44, 44)
		cbtn.text = ""
		cbtn.pressed.connect(_on_pick_color.bind(hex))
		color_row.add_child(cbtn)
		_color_buttons.append({"btn": cbtn, "hex": hex})
	_refresh_color_swatches()

	# Host Panel
	var host_panel := PanelContainer.new()
	root.add_child(host_panel)
	var h_vbox := VBoxContainer.new()
	h_vbox.add_theme_constant_override("separation", 10)
	host_panel.add_child(h_vbox)

	var h_hdr := Label.new()
	h_hdr.text = "Host a LAN Party"
	h_hdr.add_theme_font_size_override("font_size", 20)
	h_vbox.add_child(h_hdr)

	_room_input = LineEdit.new()
	_room_input.placeholder_text = "Room name (optional, e.g. Living Room)"
	_room_input.max_length = 24
	h_vbox.add_child(_room_input)

	var host_btn := Button.new()
	host_btn.text = "Create LAN Room (Host)"
	ThemeManager.style_accent_button(host_btn, ThemeManager.ACCENT_GREEN)
	host_btn.pressed.connect(_on_host_pressed)
	h_vbox.add_child(host_btn)

	# Nearby LAN Rooms Panel
	var join_panel := PanelContainer.new()
	root.add_child(join_panel)
	var j_vbox := VBoxContainer.new()
	j_vbox.add_theme_constant_override("separation", 12)
	join_panel.add_child(j_vbox)

	var j_hdr := Label.new()
	j_hdr.text = "Nearby LAN Rooms (Auto-Scanning...)"
	j_hdr.add_theme_font_size_override("font_size", 20)
	j_vbox.add_child(j_hdr)

	_rooms_list = VBoxContainer.new()
	_rooms_list.add_theme_constant_override("separation", 8)
	j_vbox.add_child(_rooms_list)
	_on_rooms_updated([])

	var sep := HSeparator.new()
	j_vbox.add_child(sep)

	var manual_lbl := Label.new()
	manual_lbl.text = "Or Join Directly by Host IP"
	manual_lbl.add_theme_font_size_override("font_size", 16)
	manual_lbl.add_theme_color_override("font_color", ThemeManager.TEXT_MUTED)
	j_vbox.add_child(manual_lbl)

	var manual_row := HBoxContainer.new()
	manual_row.add_theme_constant_override("separation", 8)
	j_vbox.add_child(manual_row)

	_ip_input = LineEdit.new()
	_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_input.placeholder_text = "e.g. 192.168.1.42"
	manual_row.add_child(_ip_input)

	var join_btn := Button.new()
	join_btn.text = "Join"
	ThemeManager.style_accent_button(join_btn, ThemeManager.ACCENT_BLUE)
	join_btn.pressed.connect(_on_manual_join_pressed)
	manual_row.add_child(join_btn)

	# Local IP info + Status
	var ips := LanDiscovery.get_local_ipv4_addresses()
	var ip_info := Label.new()
	ip_info.text = "This Device IP: %s" % (", ".join(ips) if not ips.is_empty() else "Not connected to Wi-Fi")
	ip_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ip_info.add_theme_font_size_override("font_size", 15)
	ip_info.add_theme_color_override("font_color", ThemeManager.TEXT_MUTED)
	root.add_child(ip_info)

	_status_label = Label.new()
	_status_label.text = ""
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 16)
	_status_label.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
	root.add_child(_status_label)


func _on_pick_color(hex: String) -> void:
	_selected_color = hex
	_refresh_color_swatches()


func _refresh_color_swatches() -> void:
	for item in _color_buttons:
		var btn: Button = item["btn"]
		var hex: String = item["hex"]
		var col := Color(hex)
		var border := Color.WHITE if hex == _selected_color else Color.TRANSPARENT
		btn.add_theme_stylebox_override("normal", ThemeManager.make_button_box(col, border, 22))
		btn.add_theme_stylebox_override("hover", ThemeManager.make_button_box(col.lightened(0.1), border, 22))
		btn.add_theme_stylebox_override("pressed", ThemeManager.make_button_box(col, Color.WHITE, 22))
		btn.text = "✓" if hex == _selected_color else ""
		btn.add_theme_color_override("font_color", Color("#0E1222"))


func _apply_profile() -> void:
	NetworkManager.set_local_profile(_name_input.text, _selected_color)


func _on_host_pressed() -> void:
	_apply_profile()
	_status_label.text = "Starting LAN room..."
	LanDiscovery.stop_listening()
	NetworkManager.host_room(_room_input.text)


func _on_manual_join_pressed() -> void:
	_apply_profile()
	var ip := _ip_input.text.strip_edges()
	_status_label.text = "Connecting to %s..." % ip
	NetworkManager.join_room(ip)


func _on_join_discovered(ip: String, port: int) -> void:
	_apply_profile()
	_status_label.text = "Joining room at %s..." % ip
	NetworkManager.join_room(ip, port)


func _on_rooms_updated(rooms: Array) -> void:
	if _rooms_list == null:
		return
	for c in _rooms_list.get_children():
		c.queue_free()

	if rooms.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No LAN rooms found yet. Make sure everyone is on the same Wi-Fi or phone hotspot."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 15)
		empty_lbl.add_theme_color_override("font_color", ThemeManager.TEXT_MUTED)
		_rooms_list.add_child(empty_lbl)
		return

	for room in rooms:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.SURFACE_ALT, ThemeManager.ACCENT_BLUE, 14, 2, 12))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var r_name := Label.new()
		r_name.text = str(room.get("room_name", "LAN Room"))
		r_name.add_theme_font_size_override("font_size", 19)
		info.add_child(r_name)

		var mode_meta := GameRegistry.get_mode(str(room.get("mode_id", "dungeon_rush")))
		var r_sub := Label.new()
		r_sub.text = "%s • %d/%d players • %s" % [
			str(room.get("ip", "")),
			int(room.get("players", 1)),
			int(room.get("max_players", 8)),
			mode_meta["title"],
		]
		r_sub.add_theme_font_size_override("font_size", 14)
		r_sub.add_theme_color_override("font_color", ThemeManager.TEXT_MUTED)
		info.add_child(r_sub)

		var btn := Button.new()
		btn.text = "In Game" if bool(room.get("in_game", false)) else "Join"
		btn.disabled = bool(room.get("in_game", false))
		ThemeManager.style_accent_button(btn, ThemeManager.ACCENT_BLUE)
		btn.pressed.connect(_on_join_discovered.bind(str(room["ip"]), int(room.get("port", NetworkManager.GAME_PORT))))
		row.add_child(btn)

		_rooms_list.add_child(card)


func _on_connection_succeeded() -> void:
	_status_label.text = ""
	navigate_to_lobby.emit()


func _on_connection_failed(reason: String) -> void:
	_status_label.text = reason
	LanDiscovery.start_listening()
