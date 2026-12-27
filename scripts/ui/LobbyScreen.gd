extends Control
## Cartoony 16:9 Landscape Host Lobby & Custom Rules Screen for UNO! Party:
## - Side-by-side cream comic panels: Players Roster (left) & Game Mode + House Rules (right)
## - Top cartoon HUD: LEAVE button, golden Room Banner + LAN IP pill, and + ADD BOT button
## - Anchored DEAL UNO! (or READY) primary CTA at bottom-right.

signal leave_requested()

const SHORT_PRESET_NAMES := {
	"classic": "Classic",
	"chaos_stack": "Chaos Stack",
	"seven_zero": "7-0 Swap",
	"no_mercy": "No Mercy",
	"speed_blitz": "Speed Blitz",
	"team_coop": "Team 2v2",
}

var _room_title_label: Label
var _ip_banner_label: Label
var _players_hdr_lbl: Label
var _players_box: VBoxContainer
var _presets_grid: GridContainer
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

	var bg := CartoonBackground.new()
	bg.style_mode = NetworkManager.menu_style_id if ["cartoon", "sunset", "night"].has(NetworkManager.menu_style_id) else "cartoon"
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 14)
	margin.add_child(outer)

	# --- TOP HUD BAR ---
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	outer.add_child(top_row)

	var leave_btn := Button.new()
	leave_btn.text = "← LEAVE"
	leave_btn.custom_minimum_size = Vector2(132, 48)
	ThemeManager.style_accent_button(leave_btn, ThemeManager.BTN_RED, Color.WHITE)
	leave_btn.pressed.connect(func(): leave_requested.emit())
	top_row.add_child(leave_btn)

	var sp_l := Control.new()
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(sp_l)

	# Center Golden-Trimmed Room Title + Green IP Pill
	var title_v := VBoxContainer.new()
	title_v.alignment = BoxContainer.ALIGNMENT_CENTER
	title_v.add_theme_constant_override("separation", 4)
	top_row.add_child(title_v)

	var banner := PanelContainer.new()
	var b_sb := ThemeManager.make_button_box(ThemeManager.BTN_BLUE, ThemeManager.BTN_YELLOW, 16, 4, 4)
	b_sb.content_margin_left = 26
	b_sb.content_margin_right = 26
	b_sb.content_margin_top = 6
	b_sb.content_margin_bottom = 8
	banner.add_theme_stylebox_override("panel", b_sb)
	title_v.add_child(banner)

	_room_title_label = Label.new()
	_room_title_label.text = "UNO! PARTY TABLE"
	_room_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(_room_title_label, 22, Color.WHITE, 5)
	banner.add_child(_room_title_label)

	var ip_center := CenterContainer.new()
	title_v.add_child(ip_center)
	var ip_pill := PanelContainer.new()
	var ip_sb := ThemeManager.make_panel_box(ThemeManager.BTN_GREEN, ThemeManager.INK_DARK, 12, 2, 4)
	ip_sb.content_margin_left = 14
	ip_sb.content_margin_right = 14
	ip_pill.add_theme_stylebox_override("panel", ip_sb)
	ip_center.add_child(ip_pill)

	_ip_banner_label = Label.new()
	_ip_banner_label.text = "IP: 127.0.0.1"
	ThemeManager.style_comic_label(_ip_banner_label, 13, Color.WHITE, 3)
	ip_pill.add_child(_ip_banner_label)

	var sp_r := Control.new()
	sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(sp_r)
	top_row.add_child(SoundButton.new())

	_add_bot_btn = Button.new()
	_add_bot_btn.text = "+ ADD BOT"
	_add_bot_btn.custom_minimum_size = Vector2(142, 48)
	ThemeManager.style_accent_button(_add_bot_btn, ThemeManager.BTN_TEAL, Color.WHITE)
	_add_bot_btn.pressed.connect(func(): NetworkManager.add_bot())
	top_row.add_child(_add_bot_btn)

	# --- TWO-COLUMN SIDE-BY-SIDE PANELS ---
	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 20)
	outer.add_child(cols)

	# LEFT PANEL: PLAYERS ROSTER
	var p_panel := PanelContainer.new()
	p_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_panel.size_flags_stretch_ratio = 0.88
	p_panel.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 22, 4, 16, 6))
	cols.add_child(p_panel)

	var p_v := VBoxContainer.new()
	p_v.add_theme_constant_override("separation", 10)
	p_panel.add_child(p_v)

	var p_hdr_wrap := CenterContainer.new()
	p_v.add_child(p_hdr_wrap)
	var p_hdr_pill := ThemeManager.make_pill_header("PLAYERS (1/8)", ThemeManager.BTN_BLUE)
	_players_hdr_lbl = p_hdr_pill.get_child(0) as Label
	p_hdr_wrap.add_child(p_hdr_pill)

	var p_scroll := ScrollContainer.new()
	p_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p_v.add_child(p_scroll)

	_players_box = VBoxContainer.new()
	_players_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_players_box.add_theme_constant_override("separation", 9)
	p_scroll.add_child(_players_box)

	# RIGHT PANEL: GAME MODE & HOUSE RULES + CTA
	var r_panel := PanelContainer.new()
	r_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_panel.size_flags_stretch_ratio = 1.12
	r_panel.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 22, 4, 16, 6))
	cols.add_child(r_panel)

	var r_v := VBoxContainer.new()
	r_v.add_theme_constant_override("separation", 10)
	r_panel.add_child(r_v)

	var r_hdr_wrap := CenterContainer.new()
	r_v.add_child(r_hdr_wrap)
	r_hdr_wrap.add_child(ThemeManager.make_pill_header("GAME MODE & RULES", ThemeManager.BTN_BLUE))

	_presets_grid = GridContainer.new()
	_presets_grid.columns = 3
	_presets_grid.add_theme_constant_override("h_separation", 8)
	_presets_grid.add_theme_constant_override("v_separation", 8)
	r_v.add_child(_presets_grid)

	_preset_desc_lbl = Label.new()
	_preset_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeManager.style_comic_label(_preset_desc_lbl, 13, ThemeManager.TEXT_MUTED, 0)
	r_v.add_child(_preset_desc_lbl)

	_client_chips_flow = HFlowContainer.new()
	_client_chips_flow.add_theme_constant_override("h_separation", 6)
	_client_chips_flow.add_theme_constant_override("v_separation", 6)
	r_v.add_child(_client_chips_flow)

	var r_scroll := ScrollContainer.new()
	r_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r_v.add_child(r_scroll)

	_rules_box = VBoxContainer.new()
	_rules_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rules_box.add_theme_constant_override("separation", 7)
	r_scroll.add_child(_rules_box)

	# Bottom Primary Launch / Ready CTA
	_primary_action_btn = Button.new()
	_primary_action_btn.custom_minimum_size.y = 58
	_primary_action_btn.add_theme_font_size_override("font_size", 22)
	_primary_action_btn.pressed.connect(_on_primary_action)
	r_v.add_child(_primary_action_btn)


func _on_lobby_changed(_p: Dictionary) -> void:
	_refresh_all()


func _on_settings_changed(_s: Dictionary) -> void:
	_refresh_all()


func _refresh_all() -> void:
	var is_host := NetworkManager.is_host()
	var rules: Dictionary = NetworkManager.game_settings
	var team_mode := bool(rules.get("team_mode", false))

	_room_title_label.text = NetworkManager.room_name.to_upper()
	if is_host:
		var ips := LanDiscovery.get_local_ipv4_addresses()
		_ip_banner_label.text = "((•)) IP: %s" % (", ".join(ips) if not ips.is_empty() else "127.0.0.1")
	else:
		_ip_banner_label.text = "CONNECTED • HOST CONFIGURES RULES"

	_add_bot_btn.visible = is_host
	_add_bot_btn.disabled = NetworkManager.players.size() >= NetworkManager.MAX_PLAYERS
	_players_hdr_lbl.text = "PLAYERS (%d/%d)" % [NetworkManager.players.size(), NetworkManager.MAX_PLAYERS]

	# Players List
	for c in _players_box.get_children():
		c.queue_free()

	var ordered := NetworkManager.get_ordered_player_ids()
	for idx in range(ordered.size()):
		var pid: int = ordered[idx]
		var p: Dictionary = NetworkManager.players[pid]
		var slot := PanelContainer.new()
		slot.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.CREAM_SLOT, ThemeManager.CREAM_BORDER, 16, 2, 8))
		_players_box.add_child(slot)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		slot.add_child(row)

		var av := CartoonAvatar.new()
		av.configure({
			"name": str(p.get("name", "Player")),
			"color": str(p.get("color", "#2398F2")),
			"is_bot": bool(p.get("is_bot", false)),
			"is_host": pid == 1,
			"diameter": 46.0,
		})
		row.add_child(av)

		var name_lbl := Label.new()
		name_lbl.text = str(p.get("name", "Player"))
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ThemeManager.style_comic_label(name_lbl, 18, ThemeManager.INK_DARK, 0)
		row.add_child(name_lbl)

		if pid == 1:
			row.add_child(ThemeManager.make_badge("HOST", ThemeManager.BTN_YELLOW, ThemeManager.INK_DARK))
		elif bool(p.get("is_bot", false)):
			row.add_child(ThemeManager.make_badge("BOT", ThemeManager.BTN_BLUE, Color.WHITE))

		if team_mode:
			var team_a := (idx % 2) == 0
			row.add_child(ThemeManager.make_badge("TEAM A" if team_a else "TEAM B", ThemeManager.BTN_BLUE if team_a else ThemeManager.BTN_ORANGE, Color.WHITE))

		var is_ready := bool(p.get("ready", false))
		row.add_child(ThemeManager.make_badge(
			"READY!" if is_ready else "WAIT",
			ThemeManager.BTN_GREEN if is_ready else ThemeManager.BTN_GRAY,
			Color.WHITE
		))

		if is_host and bool(p.get("is_bot", false)):
			var rm_btn := Button.new()
			rm_btn.text = "✕"
			rm_btn.custom_minimum_size = Vector2(36, 36)
			ThemeManager.style_accent_button(rm_btn, ThemeManager.BTN_RED, Color.WHITE)
			rm_btn.pressed.connect(func(): NetworkManager.remove_bot(pid))
			row.add_child(rm_btn)

	# UNO! Mode Presets
	for c in _presets_grid.get_children():
		c.queue_free()

	var active_preset := str(rules.get("preset_id", "classic"))
	for p in UnoSettings.PRESETS:
		var pid: String = p["id"]
		var is_sel: bool = (pid == active_preset)
		var col := Color(p["color"])
		var btn := Button.new()
		var short_name: String = str(SHORT_PRESET_NAMES.get(pid, p["name"]))
		btn.text = ("★ " + short_name) if is_sel else short_name
		btn.disabled = not is_host
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y = 40
		btn.add_theme_font_size_override("font_size", 15)
		ThemeManager.style_accent_button(btn, col, Color.WHITE)
		if is_sel:
			btn.add_theme_stylebox_override("normal", ThemeManager.make_button_box(col.lightened(0.08), ThemeManager.BTN_YELLOW, 14, 4, 4))
		else:
			btn.modulate = Color(1, 1, 1, 0.85)
		btn.pressed.connect(func(): NetworkManager.apply_uno_preset(pid))
		_presets_grid.add_child(btn)

	if active_preset == "custom":
		_preset_desc_lbl.text = "Custom House Rules active — tweak any toggle below!"
	else:
		var pm := UnoSettings.get_preset(active_preset)
		_preset_desc_lbl.text = "%s: %s" % [pm["name"], pm["desc"]]

	# Live Rule Summary Chips (shown to non-host clients or as compact summary)
	for c in _client_chips_flow.get_children():
		c.queue_free()
	_client_chips_flow.visible = not is_host
	if not is_host:
		for chip in UnoSettings.format_summary_chips(rules):
			_client_chips_flow.add_child(ThemeManager.make_badge(chip, ThemeManager.BTN_BLUE, Color.WHITE))

	# Host Interactive Rule Toggles
	for c in _rules_box.get_children():
		c.queue_free()
	_rules_box.visible = is_host
	if is_host:
		_add_cycle_rule("Starting Cards", "hand_size", [5, 7, 10], ["5 Cards", "7 Cards", "10 Cards"])
		_add_cycle_rule("Draw Stacking", "stacking", ["off", "same", "escalating"], ["Off", "Same (+2/+4)", "Escalating"])
		_add_cycle_rule("Draw When Stuck", "draw_mode", ["draw_one", "draw_until"], ["Draw 1", "Until Playable"])
		_add_bool_rule("7-0 Swap (7=Swap, 0=Rotate)", "seven_zero")
		_add_bool_rule("Jump-In (Slam Exact Twin)", "jump_in")
		_add_bool_rule("UNO! Callout Penalty (+2)", "uno_penalty")
		_add_bool_rule("No Mercy Cards (+6/+10/Dump)", "no_mercy_cards")
		_add_cycle_rule("Mercy Knockout Limit", "mercy_limit", [0, 20, 25], ["Off", "20 Cards", "25 Cards"])
		_add_cycle_rule("Turn Shot Clock", "turn_timer", [0, 15, 10], ["Off", "15 sec", "10 sec"])
		_add_bool_rule("Team Co-Op (2v2)", "team_mode")

	# Primary CTA
	var pcount := NetworkManager.players.size()
	if is_host:
		var enough := pcount >= 2
		_primary_action_btn.disabled = not enough
		_primary_action_btn.text = "DEAL UNO!  (%d PLAYERS)" % pcount if enough else "ADD A BOT OR FRIEND (NEED 2+)"
		ThemeManager.style_accent_button(_primary_action_btn, ThemeManager.BTN_RED, Color("#FFE066"))
		if enough:
			_primary_action_btn.add_theme_stylebox_override("normal", ThemeManager.make_button_box(ThemeManager.BTN_RED, ThemeManager.BTN_YELLOW, 18, 4, 6))
	else:
		var me: Dictionary = NetworkManager.players.get(NetworkManager.get_local_peer_id(), {})
		var am_ready := bool(me.get("ready", false))
		_primary_action_btn.disabled = false
		_primary_action_btn.text = "READY! ✓  (TAP TO UNREADY)" if am_ready else "TAP WHEN READY!"
		ThemeManager.style_accent_button(_primary_action_btn, ThemeManager.BTN_GREEN if am_ready else ThemeManager.BTN_BLUE, Color.WHITE)


func _add_bool_rule(label_text: String, key: String) -> void:
	var val := bool(NetworkManager.game_settings.get(key, false))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_rules_box.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeManager.style_comic_label(lbl, 15, ThemeManager.INK_DARK, 0)
	row.add_child(lbl)

	var btn := Button.new()
	btn.text = "ON" if val else "OFF"
	btn.custom_minimum_size = Vector2(84, 34)
	btn.add_theme_font_size_override("font_size", 14)
	ThemeManager.style_accent_button(btn, ThemeManager.BTN_GREEN if val else ThemeManager.BTN_GRAY, Color.WHITE)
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
	ThemeManager.style_comic_label(lbl, 15, ThemeManager.INK_DARK, 0)
	row.add_child(lbl)

	var btn := Button.new()
	btn.text = "◂ %s ▸" % str(labels[idx])
	btn.custom_minimum_size = Vector2(148, 34)
	btn.add_theme_font_size_override("font_size", 14)
	ThemeManager.style_accent_button(btn, ThemeManager.BTN_BLUE, Color.WHITE)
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
