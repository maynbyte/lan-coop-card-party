extends Control
## Shared LAN Lobby: connected players, optional Bot teammates, 5-in-1 Game Mode Picker, and Start.

signal leave_requested()

var _room_title_label: Label
var _ip_banner_label: Label
var _players_box: VBoxContainer
var _modes_box: VBoxContainer
var _rules_label: Label
var _primary_action_btn: Button
var _add_bot_btn: Button


func _ready() -> void:
	ThemeManager.apply_to_root(self)
	_build_ui()
	NetworkManager.players_updated.connect(_refresh_all)
	NetworkManager.selected_mode_changed.connect(_on_mode_changed)
	_refresh_all(NetworkManager.players)


func _exit_tree() -> void:
	if NetworkManager.players_updated.is_connected(_refresh_all):
		NetworkManager.players_updated.disconnect(_refresh_all)
	if NetworkManager.selected_mode_changed.is_connected(_on_mode_changed):
		NetworkManager.selected_mode_changed.disconnect(_on_mode_changed)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = ThemeManager.BG_DARK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(outer)

	# Top Bar
	var top_panel := PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.SURFACE, ThemeManager.BORDER_SUBTLE, 0, 1, 14))
	outer.add_child(top_panel)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	top_panel.add_child(top_row)

	var leave_btn := Button.new()
	leave_btn.text = "← Leave"
	ThemeManager.style_outline_button(leave_btn, ThemeManager.ACCENT_RED)
	leave_btn.pressed.connect(func(): leave_requested.emit())
	top_row.add_child(leave_btn)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(title_col)

	_room_title_label = Label.new()
	_room_title_label.text = "LAN Party Lobby"
	_room_title_label.add_theme_font_size_override("font_size", 22)
	title_col.add_child(_room_title_label)

	_ip_banner_label = Label.new()
	_ip_banner_label.add_theme_font_size_override("font_size", 14)
	_ip_banner_label.add_theme_color_override("font_color", ThemeManager.ACCENT_GREEN)
	title_col.add_child(_ip_banner_label)

	# Scrollable Body
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	scroll.add_child(margin)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 16)
	margin.add_child(content)

	# Players Section
	var p_panel := PanelContainer.new()
	content.add_child(p_panel)
	var p_vbox := VBoxContainer.new()
	p_vbox.add_theme_constant_override("separation", 10)
	p_panel.add_child(p_vbox)

	var p_hdr_row := HBoxContainer.new()
	p_vbox.add_child(p_hdr_row)

	var p_hdr := Label.new()
	p_hdr.text = "Players in Room"
	p_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_hdr.add_theme_font_size_override("font_size", 20)
	p_hdr_row.add_child(p_hdr)

	_add_bot_btn = Button.new()
	_add_bot_btn.text = "+ Add Bot"
	ThemeManager.style_outline_button(_add_bot_btn, ThemeManager.ACCENT_TEAL)
	_add_bot_btn.pressed.connect(func(): NetworkManager.add_bot())
	p_hdr_row.add_child(_add_bot_btn)

	_players_box = VBoxContainer.new()
	_players_box.add_theme_constant_override("separation", 8)
	p_vbox.add_child(_players_box)

	# 5-in-1 Game Mode Picker
	var m_panel := PanelContainer.new()
	content.add_child(m_panel)
	var m_vbox := VBoxContainer.new()
	m_vbox.add_theme_constant_override("separation", 10)
	m_panel.add_child(m_vbox)

	var m_hdr := Label.new()
	m_hdr.text = "Select Co-Op Card Game (5-in-1 Pack)"
	m_hdr.add_theme_font_size_override("font_size", 20)
	m_vbox.add_child(m_hdr)

	_modes_box = VBoxContainer.new()
	_modes_box.add_theme_constant_override("separation", 8)
	m_vbox.add_child(_modes_box)

	_rules_label = Label.new()
	_rules_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rules_label.add_theme_font_size_override("font_size", 15)
	_rules_label.add_theme_color_override("font_color", ThemeManager.TEXT_MUTED)
	m_vbox.add_child(_rules_label)

	# Bottom CTA Bar
	var bottom_panel := PanelContainer.new()
	bottom_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.SURFACE, ThemeManager.BORDER_SUBTLE, 0, 1, 14))
	outer.add_child(bottom_panel)

	_primary_action_btn = Button.new()
	_primary_action_btn.text = "Start Game"
	_primary_action_btn.pressed.connect(_on_primary_action)
	bottom_panel.add_child(_primary_action_btn)


func _on_mode_changed(_mode_id: String) -> void:
	_refresh_all(NetworkManager.players)


func _refresh_all(_players_dict: Dictionary) -> void:
	_room_title_label.text = NetworkManager.room_name
	if NetworkManager.is_host():
		var ips := LanDiscovery.get_local_ipv4_addresses()
		_ip_banner_label.text = "HOST • Tell friends to join IP: %s" % (", ".join(ips) if not ips.is_empty() else "127.0.0.1")
	else:
		_ip_banner_label.text = "Connected to Host • Waiting for Host to pick a game"

	_add_bot_btn.visible = NetworkManager.is_host()
	_add_bot_btn.disabled = NetworkManager.players.size() >= NetworkManager.MAX_PLAYERS

	# Rebuild Players List
	for c in _players_box.get_children():
		c.queue_free()

	for pid in NetworkManager.get_ordered_player_ids():
		var p: Dictionary = NetworkManager.players[pid]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_players_box.add_child(row)

		var swatch := ColorRect.new()
		swatch.color = Color(str(p.get("color", "#4DABF7")))
		swatch.custom_minimum_size = Vector2(18, 32)
		row.add_child(swatch)

		var role_tag := " (Host)" if pid == 1 else (" [BOT]" if bool(p.get("is_bot", false)) else "")
		var name_lbl := Label.new()
		name_lbl.text = "%s%s" % [str(p.get("name", "Player")), role_tag]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 18)
		row.add_child(name_lbl)

		var ready_badge := ThemeManager.make_badge(
			"READY" if bool(p.get("ready", false)) else "WAITING",
			ThemeManager.ACCENT_GREEN if bool(p.get("ready", false)) else ThemeManager.SURFACE_ALT,
			Color("#0E1222") if bool(p.get("ready", false)) else ThemeManager.TEXT_MUTED
		)
		row.add_child(ready_badge)

		if NetworkManager.is_host() and bool(p.get("is_bot", false)):
			var rm_btn := Button.new()
			rm_btn.text = "✕"
			rm_btn.custom_minimum_size = Vector2(40, 36)
			rm_btn.pressed.connect(func(): NetworkManager.remove_bot(pid))
			row.add_child(rm_btn)

	# Rebuild Game Modes Picker
	for c in _modes_box.get_children():
		c.queue_free()

	var current_mode := GameRegistry.get_mode(NetworkManager.selected_mode_id)
	for mode in GameRegistry.get_all():
		var is_selected: bool = mode["id"] == NetworkManager.selected_mode_id
		var accent := Color(mode["accent"])
		var card := PanelContainer.new()
		var bg := accent.darkened(0.72) if is_selected else ThemeManager.SURFACE_ALT
		var border := accent if is_selected else ThemeManager.BORDER_SUBTLE
		card.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(bg, border, 14, 3 if is_selected else 1, 12))
		_modes_box.add_child(card)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		card.add_child(hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(info)

		var title_row := HBoxContainer.new()
		title_row.add_theme_constant_override("separation", 8)
		info.add_child(title_row)

		var t_lbl := Label.new()
		t_lbl.text = mode["title"]
		t_lbl.add_theme_font_size_override("font_size", 19)
		title_row.add_child(t_lbl)

		title_row.add_child(ThemeManager.make_badge(mode["badge"], accent))

		var sub_lbl := Label.new()
		sub_lbl.text = "%s • %s" % [mode["recommended"], mode["tagline"]]
		sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub_lbl.add_theme_font_size_override("font_size", 14)
		sub_lbl.add_theme_color_override("font_color", ThemeManager.TEXT_MUTED)
		info.add_child(sub_lbl)

		if NetworkManager.is_host():
			var pick_btn := Button.new()
			pick_btn.text = "Selected" if is_selected else "Pick"
			pick_btn.disabled = is_selected
			if is_selected:
				ThemeManager.style_accent_button(pick_btn, accent)
			else:
				ThemeManager.style_outline_button(pick_btn, accent)
			pick_btn.pressed.connect(func(): NetworkManager.select_game_mode(mode["id"]))
			hbox.add_child(pick_btn)

	_rules_label.text = "How to Play %s: %s" % [current_mode["title"], current_mode["rules"]]

	# Bottom Button
	var player_count := NetworkManager.players.size()
	var min_p := int(current_mode["min_players"])
	if NetworkManager.is_host():
		var enough := player_count >= min_p
		_primary_action_btn.disabled = not enough
		if enough:
			_primary_action_btn.text = "Start %s (%d Players)" % [current_mode["title"], player_count]
		else:
			_primary_action_btn.text = "Need %d+ Players (Add a Bot or Invite Friends)" % min_p
		ThemeManager.style_accent_button(_primary_action_btn, Color(current_mode["accent"]))
	else:
		var me: Dictionary = NetworkManager.players.get(NetworkManager.get_local_peer_id(), {})
		var am_ready := bool(me.get("ready", false))
		_primary_action_btn.disabled = false
		_primary_action_btn.text = "Ready ✓ (Tap to Unready)" if am_ready else "Tap When Ready"
		ThemeManager.style_accent_button(
			_primary_action_btn,
			ThemeManager.ACCENT_GREEN if am_ready else ThemeManager.ACCENT_BLUE
		)


func _on_primary_action() -> void:
	if NetworkManager.is_host():
		NetworkManager.request_start_game()
	else:
		NetworkManager.toggle_ready()
