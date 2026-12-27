extends Control
## Cartoony 125%-Zoomed 16:9 Landscape Lobby for UNO! Party:
## - Host View: Side-by-side Players Roster (left) & Game Mode + House Rules + DEAL UNO! (right)
## - Non-Host (Guest) View: Focused Players-Only Room card (2-column grid of players in the room,
##   highlighting YOU in gold) + Waiting status pill + I'M READY! button (zero host rule controls).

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
var _ip_pill: PanelContainer
var _ip_banner_label: Label
var _add_bot_btn: Button
var _guest_mode_pill: PanelContainer
var _guest_mode_lbl: Label

# Host 2-column containers
var _host_body: HBoxContainer
var _players_hdr_lbl: Label
var _players_box: VBoxContainer
var _presets_grid: GridContainer
var _preset_desc_lbl: Label
var _rules_box: VBoxContainer
var _host_deal_btn: Button

# Non-Host Guest Players-Only containers
var _guest_body: VBoxContainer
var _guest_hdr_lbl: Label
var _guest_players_grid: GridContainer
var _guest_wait_lbl: Label
var _guest_ready_btn: Button
var _human_ready: Dictionary = {}


func _ready() -> void:
	ThemeManager.apply_to_root(self)
	_build_ui()
	_human_ready = _ready_snapshot(NetworkManager.players)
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
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 10)
	margin.add_child(outer)

	# --- TOP HUD BAR ---
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	outer.add_child(top_row)

	var leave_btn := Button.new()
	leave_btn.text = "← LEAVE"
	leave_btn.custom_minimum_size = Vector2(114, 42)
	leave_btn.add_theme_font_size_override("font_size", 15)
	ThemeManager.style_accent_button(leave_btn, ThemeManager.BTN_RED, Color.WHITE)
	leave_btn.pressed.connect(func(): leave_requested.emit())
	top_row.add_child(leave_btn)

	var sp_l := Control.new()
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(sp_l)

	# Center Golden-Trimmed Room Title + Optional IP Pill (Host only)
	var title_v := VBoxContainer.new()
	title_v.alignment = BoxContainer.ALIGNMENT_CENTER
	title_v.add_theme_constant_override("separation", 3)
	top_row.add_child(title_v)

	var banner := PanelContainer.new()
	var b_sb := ThemeManager.make_button_box(ThemeManager.BTN_BLUE, ThemeManager.BTN_YELLOW, 15, 4, 4)
	b_sb.content_margin_left = 20
	b_sb.content_margin_right = 20
	b_sb.content_margin_top = 4
	b_sb.content_margin_bottom = 6
	banner.add_theme_stylebox_override("panel", b_sb)
	title_v.add_child(banner)

	_room_title_label = Label.new()
	_room_title_label.text = "UNO! PARTY TABLE"
	_room_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(_room_title_label, 19, Color.WHITE, 5)
	banner.add_child(_room_title_label)

	var ip_center := CenterContainer.new()
	title_v.add_child(ip_center)
	_ip_pill = PanelContainer.new()
	var ip_sb := ThemeManager.make_panel_box(ThemeManager.BTN_GREEN, ThemeManager.INK_DARK, 11, 2, 3)
	ip_sb.content_margin_left = 12
	ip_sb.content_margin_right = 12
	_ip_pill.add_theme_stylebox_override("panel", ip_sb)
	ip_center.add_child(_ip_pill)

	_ip_banner_label = Label.new()
	_ip_banner_label.text = "IP: 127.0.0.1"
	ThemeManager.style_comic_label(_ip_banner_label, 12, Color.WHITE, 3)
	_ip_pill.add_child(_ip_banner_label)

	var sp_r := Control.new()
	sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(sp_r)
	top_row.add_child(SoundButton.new())

	# Top-right: Host sees + ADD BOT, Guest sees read-only Mode Tag
	_add_bot_btn = Button.new()
	_add_bot_btn.text = "+ ADD BOT"
	_add_bot_btn.custom_minimum_size = Vector2(124, 42)
	_add_bot_btn.add_theme_font_size_override("font_size", 15)
	ThemeManager.style_accent_button(_add_bot_btn, ThemeManager.BTN_TEAL, Color.WHITE)
	_add_bot_btn.pressed.connect(func(): NetworkManager.add_bot())
	top_row.add_child(_add_bot_btn)

	_guest_mode_pill = PanelContainer.new()
	_guest_mode_pill.visible = false
	var gm_sb := ThemeManager.make_button_box(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 15, 3, 4)
	gm_sb.content_margin_left = 14
	gm_sb.content_margin_right = 14
	_guest_mode_pill.add_theme_stylebox_override("panel", gm_sb)
	top_row.add_child(_guest_mode_pill)

	_guest_mode_lbl = Label.new()
	_guest_mode_lbl.text = "CLASSIC UNO!"
	ThemeManager.style_comic_label(_guest_mode_lbl, 14, ThemeManager.INK_DARK, 0)
	_guest_mode_pill.add_child(_guest_mode_lbl)

	# --- HOST BODY: TWO-COLUMN PLAYERS + RULES ---
	_host_body = HBoxContainer.new()
	_host_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_host_body.add_theme_constant_override("separation", 16)
	outer.add_child(_host_body)

	# Host Left Panel: Players Roster
	var p_panel := PanelContainer.new()
	p_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_panel.size_flags_stretch_ratio = 0.86
	p_panel.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 20, 4, 12, 5))
	_host_body.add_child(p_panel)

	var p_v := VBoxContainer.new()
	p_v.add_theme_constant_override("separation", 8)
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
	_players_box.add_theme_constant_override("separation", 7)
	p_scroll.add_child(_players_box)

	# Host Right Panel: Game Mode & House Rules + DEAL CTA
	var r_panel := PanelContainer.new()
	r_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_panel.size_flags_stretch_ratio = 1.14
	r_panel.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 20, 4, 12, 5))
	_host_body.add_child(r_panel)

	var r_v := VBoxContainer.new()
	r_v.add_theme_constant_override("separation", 8)
	r_panel.add_child(r_v)

	var r_hdr_wrap := CenterContainer.new()
	r_v.add_child(r_hdr_wrap)
	r_hdr_wrap.add_child(ThemeManager.make_pill_header("GAME MODE & RULES", ThemeManager.BTN_BLUE))

	_presets_grid = GridContainer.new()
	_presets_grid.columns = 3
	_presets_grid.add_theme_constant_override("h_separation", 6)
	_presets_grid.add_theme_constant_override("v_separation", 6)
	r_v.add_child(_presets_grid)

	_preset_desc_lbl = Label.new()
	_preset_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeManager.style_comic_label(_preset_desc_lbl, 12, ThemeManager.TEXT_MUTED, 0)
	r_v.add_child(_preset_desc_lbl)

	var r_scroll := ScrollContainer.new()
	r_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r_v.add_child(r_scroll)

	_rules_box = VBoxContainer.new()
	_rules_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rules_box.add_theme_constant_override("separation", 6)
	r_scroll.add_child(_rules_box)

	_host_deal_btn = Button.new()
	_host_deal_btn.custom_minimum_size.y = 50
	_host_deal_btn.add_theme_font_size_override("font_size", 19)
	_host_deal_btn.pressed.connect(func(): NetworkManager.request_start_game())
	r_v.add_child(_host_deal_btn)

	# --- NON-HOST (GUEST) BODY: PLAYERS IN ROOM ONLY ---
	_guest_body = VBoxContainer.new()
	_guest_body.visible = false
	_guest_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guest_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_guest_body.add_theme_constant_override("separation", 12)
	outer.add_child(_guest_body)

	var g_panel := PanelContainer.new()
	g_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	g_panel.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 22, 4, 16, 6))
	_guest_body.add_child(g_panel)

	var g_v := VBoxContainer.new()
	g_v.add_theme_constant_override("separation", 12)
	g_panel.add_child(g_v)

	var g_hdr_wrap := CenterContainer.new()
	g_v.add_child(g_hdr_wrap)
	var g_hdr_pill := ThemeManager.make_pill_header("PLAYERS IN ROOM (1/8)", ThemeManager.BTN_BLUE)
	_guest_hdr_lbl = g_hdr_pill.get_child(0) as Label
	g_hdr_wrap.add_child(g_hdr_pill)

	var g_scroll := ScrollContainer.new()
	g_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	g_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	g_v.add_child(g_scroll)

	_guest_players_grid = GridContainer.new()
	_guest_players_grid.columns = 2
	_guest_players_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_guest_players_grid.add_theme_constant_override("h_separation", 14)
	_guest_players_grid.add_theme_constant_override("v_separation", 12)
	g_scroll.add_child(_guest_players_grid)

	# Guest Bottom Bar: Waiting pill + Big I'M READY! Button
	var g_bottom := HBoxContainer.new()
	g_bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	g_bottom.add_theme_constant_override("separation", 14)
	_guest_body.add_child(g_bottom)

	var wait_pill := PanelContainer.new()
	var wp_sb := ThemeManager.make_panel_box(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 16, 3, 10)
	wp_sb.content_margin_left = 18
	wp_sb.content_margin_right = 18
	wait_pill.add_theme_stylebox_override("panel", wp_sb)
	g_bottom.add_child(wait_pill)

	_guest_wait_lbl = Label.new()
	_guest_wait_lbl.text = "Waiting for Host to start the game..."
	ThemeManager.style_comic_label(_guest_wait_lbl, 15, ThemeManager.INK_DARK, 0)
	wait_pill.add_child(_guest_wait_lbl)

	_guest_ready_btn = Button.new()
	_guest_ready_btn.text = "I'M READY!"
	_guest_ready_btn.custom_minimum_size = Vector2(210, 52)
	_guest_ready_btn.add_theme_font_size_override("font_size", 20)
	AudioManager.set_button_cue(_guest_ready_btn, "")
	_guest_ready_btn.pressed.connect(func(): NetworkManager.toggle_ready())
	g_bottom.add_child(_guest_ready_btn)


# The host mutates the roster in place. Keep only the previous flags so
# repeated settings broadcasts and the first full roster stay silent.
static func _ready_snapshot(players: Dictionary) -> Dictionary:
	var snapshot := {}
	for pid in players:
		if not players[pid].get("is_bot", false):
			snapshot[pid] = bool(players[pid].get("ready", false))
	return snapshot


static func _lobby_cue(before: Dictionary, current: Dictionary) -> String:
	if before.is_empty() or current.is_empty():
		return ""
	for pid in current:
		if not before.has(pid):
			return "join"
	for pid in before:
		if not current.has(pid):
			return "leave"
		if before[pid] != current[pid]:
			return "confirm" if current[pid] else "swatch"
	return ""


func _on_lobby_changed(players: Dictionary) -> void:
	var snapshot := _ready_snapshot(players)
	var cue := _lobby_cue(_human_ready, snapshot)
	_human_ready = snapshot
	if not cue.is_empty() and not NetworkManager.in_game and not is_queued_for_deletion():
		AudioManager.play(cue)
	_refresh_all()


func _on_settings_changed(_s: Dictionary) -> void:
	_refresh_all()


func _refresh_all() -> void:
	var is_host := NetworkManager.is_host()
	var rules: Dictionary = NetworkManager.game_settings
	var team_mode := bool(rules.get("team_mode", false))
	var active_preset := str(rules.get("preset_id", "classic"))
	var preset_name := "CUSTOM UNO!" if active_preset == "custom" else str(UnoSettings.get_preset(active_preset)["name"]).to_upper()

	_room_title_label.text = NetworkManager.room_name.to_upper()
	_add_bot_btn.visible = is_host
	_add_bot_btn.disabled = NetworkManager.players.size() >= NetworkManager.MAX_PLAYERS
	_guest_mode_pill.visible = not is_host
	_guest_mode_lbl.text = preset_name
	_ip_pill.visible = is_host
	if is_host:
		var ips := LanDiscovery.get_local_ipv4_addresses()
		_ip_banner_label.text = "((•)) IP: %s" % (", ".join(ips) if not ips.is_empty() else "127.0.0.1")

	_host_body.visible = is_host
	_guest_body.visible = not is_host

	var ordered := NetworkManager.get_ordered_player_ids()
	var pcount := NetworkManager.players.size()

	if is_host:
		_refresh_host_view(ordered, pcount, rules, active_preset, team_mode)
	else:
		_refresh_guest_view(ordered, pcount, team_mode)


func _refresh_host_view(ordered: Array, pcount: int, rules: Dictionary, active_preset: String, team_mode: bool) -> void:
	_players_hdr_lbl.text = "PLAYERS (%d/%d)" % [pcount, NetworkManager.MAX_PLAYERS]

	for c in _players_box.get_children():
		_players_box.remove_child(c)
		c.queue_free()

	for idx in range(ordered.size()):
		var pid: int = ordered[idx]
		var p: Dictionary = NetworkManager.players[pid]
		_players_box.add_child(_build_player_card(pid, p, idx, team_mode, true, false))

	# Mode Presets
	for c in _presets_grid.get_children():
		_presets_grid.remove_child(c)
		c.queue_free()

	for p in UnoSettings.PRESETS:
		var pid_s: String = p["id"]
		var is_sel: bool = (pid_s == active_preset)
		var col := Color(p["color"])
		var btn := Button.new()
		var short_name: String = str(SHORT_PRESET_NAMES.get(pid_s, p["name"]))
		btn.text = ("★ " + short_name) if is_sel else short_name
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y = 36
		btn.add_theme_font_size_override("font_size", 14)
		ThemeManager.style_accent_button(btn, col, Color.WHITE)
		if is_sel:
			btn.add_theme_stylebox_override("normal", ThemeManager.make_button_box(col.lightened(0.08), ThemeManager.BTN_YELLOW, 13, 4, 4))
		else:
			btn.modulate = Color(1, 1, 1, 0.85)
		btn.pressed.connect(func(): NetworkManager.apply_uno_preset(pid_s))
		_presets_grid.add_child(btn)

	if active_preset == "custom":
		_preset_desc_lbl.text = "Custom House Rules active — tweak any toggle below!"
	else:
		var pm := UnoSettings.get_preset(active_preset)
		_preset_desc_lbl.text = "%s: %s" % [pm["name"], pm["desc"]]

	# Interactive Rule Toggles
	for c in _rules_box.get_children():
		_rules_box.remove_child(c)
		c.queue_free()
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

	var enough := pcount >= 2
	_host_deal_btn.disabled = not enough
	_host_deal_btn.text = "DEAL UNO!  (%d PLAYERS)" % pcount if enough else "ADD A BOT OR FRIEND (NEED 2+)"
	ThemeManager.style_accent_button(_host_deal_btn, ThemeManager.BTN_RED, Color("#FFE066"))
	if enough:
		_host_deal_btn.add_theme_stylebox_override("normal", ThemeManager.make_button_box(ThemeManager.BTN_RED, ThemeManager.BTN_YELLOW, 16, 4, 5))


func _refresh_guest_view(ordered: Array, pcount: int, team_mode: bool) -> void:
	_guest_hdr_lbl.text = "PLAYERS IN ROOM (%d/%d)" % [pcount, NetworkManager.MAX_PLAYERS]

	for c in _guest_players_grid.get_children():
		_guest_players_grid.remove_child(c)
		c.queue_free()

	var local_id := NetworkManager.get_local_peer_id()
	var host_name := "Host"
	for idx in range(ordered.size()):
		var pid: int = ordered[idx]
		var p: Dictionary = NetworkManager.players[pid]
		if pid == 1:
			host_name = str(p.get("name", "Host"))
		var card := _build_player_card(pid, p, idx, team_mode, false, pid == local_id)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_guest_players_grid.add_child(card)

	_guest_wait_lbl.text = "Waiting for %s to start the game..." % host_name
	var me: Dictionary = NetworkManager.players.get(local_id, {})
	var am_ready := bool(me.get("ready", false))
	_guest_ready_btn.text = "READY! ✓" if am_ready else "I'M READY!"
	ThemeManager.style_accent_button(_guest_ready_btn, ThemeManager.BTN_GREEN if not am_ready else ThemeManager.BTN_BLUE, Color.WHITE)


func _build_player_card(pid: int, p: Dictionary, idx: int, team_mode: bool, allow_bot_remove: bool, highlight_self: bool) -> PanelContainer:
	var slot := PanelContainer.new()
	var bg := Color("#FFF3BF") if highlight_self else ThemeManager.CREAM_SLOT
	var border := ThemeManager.BTN_YELLOW if highlight_self else ThemeManager.CREAM_BORDER
	slot.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(bg, border, 16, 3 if highlight_self else 2, 10))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	slot.add_child(row)

	var is_bot_p := bool(p.get("is_bot", false))
	var av := CartoonAvatar.new()
	av.configure({
		"name": str(p.get("name", "Player")),
		"color": str(p.get("color", "#2398F2")),
		"avatar_id": int(p.get("avatar_id", 5 if is_bot_p else 0)),
		"is_bot": is_bot_p,
		"is_host": pid == 1,
		"diameter": 52.0 if not allow_bot_remove else 42.0,
	})
	row.add_child(av)

	var base_name := str(p.get("name", "Player"))
	var name_lbl := Label.new()
	name_lbl.text = "%s (YOU)" % base_name if highlight_self else base_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeManager.style_comic_label(name_lbl, 18 if not allow_bot_remove else 16, ThemeManager.INK_DARK, 0)
	row.add_child(name_lbl)

	if pid == 1:
		row.add_child(ThemeManager.make_badge("HOST", ThemeManager.BTN_YELLOW, ThemeManager.INK_DARK))
	elif is_bot_p:
		row.add_child(ThemeManager.make_badge("BOT", ThemeManager.BTN_BLUE, Color.WHITE))

	if team_mode:
		var team_a := (idx % 2) == 0
		row.add_child(ThemeManager.make_badge("TEAM A" if team_a else "TEAM B", ThemeManager.BTN_BLUE if team_a else ThemeManager.BTN_ORANGE, Color.WHITE))

	var is_ready := bool(p.get("ready", false))
	row.add_child(ThemeManager.make_badge(
		"READY!" if is_ready else "WAITING",
		ThemeManager.BTN_GREEN if is_ready else ThemeManager.BTN_BLUE,
		Color.WHITE
	))

	if allow_bot_remove and is_bot_p:
		var rm_btn := Button.new()
		rm_btn.text = "✕"
		rm_btn.custom_minimum_size = Vector2(34, 34)
		ThemeManager.style_accent_button(rm_btn, ThemeManager.BTN_RED, Color.WHITE)
		rm_btn.pressed.connect(func(): NetworkManager.remove_bot(pid))
		row.add_child(rm_btn)

	return slot


func _add_bool_rule(label_text: String, key: String) -> void:
	var val := bool(NetworkManager.game_settings.get(key, false))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_rules_box.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeManager.style_comic_label(lbl, 14, ThemeManager.INK_DARK, 0)
	row.add_child(lbl)

	var btn := Button.new()
	btn.text = "ON" if val else "OFF"
	btn.custom_minimum_size = Vector2(74, 32)
	btn.add_theme_font_size_override("font_size", 13)
	ThemeManager.style_accent_button(btn, ThemeManager.BTN_GREEN if val else ThemeManager.BTN_GRAY, Color.WHITE)
	btn.pressed.connect(func(): NetworkManager.update_game_setting(key, not val))
	row.add_child(btn)


func _add_cycle_rule(label_text: String, key: String, values: Array, labels: Array) -> void:
	var cur = NetworkManager.game_settings.get(key, values[0])
	var idx := values.find(cur)
	if idx == -1:
		idx = 0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_rules_box.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeManager.style_comic_label(lbl, 14, ThemeManager.INK_DARK, 0)
	row.add_child(lbl)

	var btn := Button.new()
	btn.text = "◂ %s ▸" % str(labels[idx])
	btn.custom_minimum_size = Vector2(134, 32)
	btn.add_theme_font_size_override("font_size", 13)
	ThemeManager.style_accent_button(btn, ThemeManager.BTN_BLUE, Color.WHITE)
	btn.pressed.connect(func():
		var next_val = values[(idx + 1) % values.size()]
		NetworkManager.update_game_setting(key, next_val)
	)
	row.add_child(btn)
