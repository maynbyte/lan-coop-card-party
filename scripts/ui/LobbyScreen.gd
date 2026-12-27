extends Control
## Customizable UNO! LAN Lobby:
## - Connected players roster (+ Team A/B tags in Team Co-Op + optional AI Bots)
## - 6 UNO! Mode Presets (Classic, Chaos Stack, 7-0 Swap, No Mercy, Speed Blitz, Team Co-Op)
## - Full Host Rule Customization panel synced live to all connected friends!

signal leave_requested()

var _room_title_label: Label
var _ip_banner_label: Label
var _players_box: VBoxContainer
var _presets_flow: HFlowContainer
var _preset_desc_lbl: Label
var _rules_box: VBoxContainer
var _client_chips_flow: HFlowContainer
var _primary_action_btn: Button
var _add_bot_btn: Button


func _ready() -> void:
	ThemeManager.apply_to_root(self)
	_build_ui()
	NetworkManager.players_updated.connect(_on_lobby_changed)
	NetworkManager.game_settings_changed.connect(_on_settings_changed)
	_refresh_all()


func _exit_tree() -> void:
	if NetworkManager.players_updated.is_connected(_on_lobby_changed):
		NetworkManager.players_updated.disconnect(_on_lobby_changed)
	if NetworkManager.game_settings_changed.is_connected(_on_settings_changed):
		NetworkManager.game_settings_changed.disconnect(_on_settings_changed)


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
	_room_title_label.text = "UNO! LAN Table"
	_room_title_label.add_theme_font_size_override("font_size", 22)
	title_col.add_child(_room_title_label)

	_ip_banner_label = Label.new()
	_ip_banner_label.add_theme_font_size_override("font_size", 14)
	_ip_banner_label.add_theme_color_override("font_color", ThemeManager.ACCENT_GREEN)
	title_col.add_child(_ip_banner_label)

	# Scrollable Content
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 18)
	scroll.add_child(margin)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	margin.add_child(content)

	# Players Card
	var p_panel := PanelContainer.new()
	content.add_child(p_panel)
	var p_v := VBoxContainer.new()
	p_v.add_theme_constant_override("separation", 10)
	p_panel.add_child(p_v)

	var p_hdr := HBoxContainer.new()
	p_v.add_child(p_hdr)
	var p_lbl := Label.new()
	p_lbl.text = "Players at Table"
	p_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_lbl.add_theme_font_size_override("font_size", 20)
	p_hdr.add_child(p_lbl)

	_add_bot_btn = Button.new()
	_add_bot_btn.text = "+ Add Bot"
	ThemeManager.style_outline_button(_add_bot_btn, ThemeManager.ACCENT_TEAL)
	_add_bot_btn.pressed.connect(func(): NetworkManager.add_bot())
	p_hdr.add_child(_add_bot_btn)

	_players_box = VBoxContainer.new()
	_players_box.add_theme_constant_override("separation", 8)
	p_v.add_child(_players_box)

	# UNO! Mode Presets Card
	var mode_panel := PanelContainer.new()
	content.add_child(mode_panel)
	var m_v := VBoxContainer.new()
	m_v.add_theme_constant_override("separation", 10)
	mode_panel.add_child(m_v)

	var m_lbl := Label.new()
	m_lbl.text = "UNO! Game Modes (Quick Presets)"
	m_lbl.add_theme_font_size_override("font_size", 20)
	m_v.add_child(m_lbl)

	_presets_flow = HFlowContainer.new()
	_presets_flow.add_theme_constant_override("h_separation", 8)
	_presets_flow.add_theme_constant_override("v_separation", 8)
	m_v.add_child(_presets_flow)

	_preset_desc_lbl = Label.new()
	_preset_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preset_desc_lbl.add_theme_font_size_override("font_size", 15)
	_preset_desc_lbl.add_theme_color_override("font_color", ThemeManager.TEXT_MUTED)
	m_v.add_child(_preset_desc_lbl)

	# Host Customizable Rules Card
	var rules_panel := PanelContainer.new()
	content.add_child(rules_panel)
	var r_v := VBoxContainer.new()
	r_v.add_theme_constant_override("separation", 10)
	rules_panel.add_child(r_v)

	var r_lbl := Label.new()
	r_lbl.text = "House Rules (Host Customizable)"
	r_lbl.add_theme_font_size_override("font_size", 20)
	r_v.add_child(r_lbl)

	_client_chips_flow = HFlowContainer.new()
	_client_chips_flow.add_theme_constant_override("h_separation", 8)
	_client_chips_flow.add_theme_constant_override("v_separation", 8)
	r_v.add_child(_client_chips_flow)

	_rules_box = VBoxContainer.new()
	_rules_box.add_theme_constant_override("separation", 8)
	r_v.add_child(_rules_box)

	# Bottom CTA Bar
	var bottom_panel := PanelContainer.new()
	bottom_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.SURFACE, ThemeManager.BORDER_SUBTLE, 0, 1, 14))
	outer.add_child(bottom_panel)

	_primary_action_btn = Button.new()
	_primary_action_btn.pressed.connect(_on_primary_action)
	bottom_panel.add_child(_primary_action_btn)


func _on_lobby_changed(_p: Dictionary) -> void:
	_refresh_all()


func _on_settings_changed(_s: Dictionary) -> void:
	_refresh_all()


func _refresh_all() -> void:
	var is_host := NetworkManager.is_host()
	var rules: Dictionary = NetworkManager.game_settings
	var team_mode := bool(rules.get("team_mode", false))

	_room_title_label.text = NetworkManager.room_name
	if is_host:
		var ips := LanDiscovery.get_local_ipv4_addresses()
		_ip_banner_label.text = "HOST • Friends join IP: %s" % (", ".join(ips) if not ips.is_empty() else "127.0.0.1")
	else:
		_ip_banner_label.text = "Connected • Host configures UNO! rules"

	_add_bot_btn.visible = is_host
	_add_bot_btn.disabled = NetworkManager.players.size() >= NetworkManager.MAX_PLAYERS

	# Players List
	for c in _players_box.get_children():
		c.queue_free()

	var ordered := NetworkManager.get_ordered_player_ids()
	for idx in range(ordered.size()):
		var pid: int = ordered[idx]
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

		if team_mode:
			var team_a := (idx % 2) == 0
			row.add_child(ThemeManager.make_badge("TEAM A" if team_a else "TEAM B", ThemeManager.ACCENT_BLUE if team_a else ThemeManager.ACCENT_ORANGE))

		row.add_child(ThemeManager.make_badge(
			"READY" if bool(p.get("ready", false)) else "WAIT",
			ThemeManager.ACCENT_GREEN if bool(p.get("ready", false)) else ThemeManager.SURFACE_ALT,
			Color("#0E1222") if bool(p.get("ready", false)) else ThemeManager.TEXT_MUTED
		))

		if is_host and bool(p.get("is_bot", false)):
			var rm_btn := Button.new()
			rm_btn.text = "✕"
			rm_btn.custom_minimum_size = Vector2(40, 36)
			rm_btn.pressed.connect(func(): NetworkManager.remove_bot(pid))
			row.add_child(rm_btn)

	# UNO! Mode Presets
	for c in _presets_flow.get_children():
		c.queue_free()

	var active_preset := str(rules.get("preset_id", "classic"))
	for p in UnoSettings.PRESETS:
		var is_sel: bool = (p["id"] == active_preset)
		var col := Color(p["color"])
		var btn := Button.new()
		btn.text = p["name"]
		btn.disabled = not is_host
		btn.custom_minimum_size.y = 44
		if is_sel:
			ThemeManager.style_accent_button(btn, col, Color.WHITE)
		else:
			ThemeManager.style_outline_button(btn, col)
		btn.pressed.connect(func(): NetworkManager.apply_uno_preset(p["id"]))
		_presets_flow.add_child(btn)

	if active_preset == "custom":
		_preset_desc_lbl.text = "Custom House Rules active — tweak any toggle below!"
	else:
		var pm := UnoSettings.get_preset(active_preset)
		_preset_desc_lbl.text = "%s: %s" % [pm["name"], pm["desc"]]

	# Live Rule Summary Chips (visible to everyone)
	for c in _client_chips_flow.get_children():
		c.queue_free()
	for chip in UnoSettings.format_summary_chips(rules):
		_client_chips_flow.add_child(ThemeManager.make_badge(chip, ThemeManager.SURFACE_ALT, ThemeManager.ACCENT_YELLOW))

	# Host Interactive Rule Toggles
	for c in _rules_box.get_children():
		c.queue_free()
	_rules_box.visible = is_host
	if is_host:
		_add_cycle_rule("Starting Hand Size", "hand_size", [5, 7, 10], ["5 Cards", "7 Cards", "10 Cards"])
		_add_cycle_rule("Stack Draw Cards", "stacking", ["off", "same", "escalating"], ["Off", "Same (+2/+4)", "Any Escalating"])
		_add_cycle_rule("Draw When Stuck", "draw_mode", ["draw_one", "draw_until"], ["Draw 1 Card", "Draw Until Playable"])
		_add_bool_rule("7-0 Swap Rule (7=Swap, 0=Rotate)", "seven_zero")
		_add_bool_rule("Jump-In (Slam Exact Twin Out of Turn)", "jump_in")
		_add_bool_rule("UNO! Callout Penalty (+2 if Caught)", "uno_penalty")
		_add_bool_rule("No Mercy Cards (+6, +10, Skip All, Discard All)", "no_mercy_cards")
		_add_cycle_rule("Mercy Knockout Limit", "mercy_limit", [0, 20, 25], ["Off", "20 Cards", "25 Cards"])
		_add_cycle_rule("Turn Shot Clock", "turn_timer", [0, 15, 10], ["No Timer", "15 sec", "10 sec"])
		_add_bool_rule("Team Co-Op Mode (Team A vs Team B)", "team_mode")

	# Primary CTA
	var pcount := NetworkManager.players.size()
	if is_host:
		var enough := pcount >= 2
		_primary_action_btn.disabled = not enough
		_primary_action_btn.text = "Deal UNO! (%d Players)" % pcount if enough else "Need 2+ Players (Add a Bot or Invite Friends)"
		ThemeManager.style_accent_button(_primary_action_btn, Color("#E53935"), Color.WHITE)
	else:
		var me: Dictionary = NetworkManager.players.get(NetworkManager.get_local_peer_id(), {})
		var am_ready := bool(me.get("ready", false))
		_primary_action_btn.disabled = false
		_primary_action_btn.text = "Ready ✓ (Tap to Unready)" if am_ready else "Tap When Ready"
		ThemeManager.style_accent_button(_primary_action_btn, ThemeManager.ACCENT_GREEN if am_ready else ThemeManager.ACCENT_BLUE)


func _add_bool_rule(label_text: String, key: String) -> void:
	var val := bool(NetworkManager.game_settings.get(key, false))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_rules_box.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 16)
	row.add_child(lbl)

	var btn := Button.new()
	btn.text = "ON" if val else "OFF"
	btn.custom_minimum_size = Vector2(96, 42)
	if val:
		ThemeManager.style_accent_button(btn, ThemeManager.ACCENT_GREEN)
	else:
		ThemeManager.style_outline_button(btn, ThemeManager.BORDER_SUBTLE)
	btn.pressed.connect(func(): NetworkManager.update_game_setting(key, not val))
	row.add_child(btn)


func _add_cycle_rule(label_text: String, key: String, values: Array, labels: Array) -> void:
	var cur = NetworkManager.game_settings.get(key, values[0])
	var idx := values.find(cur)
	if idx == -1:
		idx = 0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_rules_box.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 16)
	row.add_child(lbl)

	var btn := Button.new()
	btn.text = str(labels[idx])
	btn.custom_minimum_size = Vector2(158, 42)
	ThemeManager.style_outline_button(btn, ThemeManager.ACCENT_YELLOW)
	btn.pressed.connect(func():
		var next_val = values[(idx + 1) % values.size()]
		NetworkManager.update_game_setting(key, next_val)
	)
	row.add_child(btn)


func _on_primary_action() -> void:
	if NetworkManager.is_host():
		NetworkManager.request_start_game()
	else:
		NetworkManager.toggle_ready()
