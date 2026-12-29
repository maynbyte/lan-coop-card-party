extends Control
## Cartoony 125%-Zoomed 16:9 Landscape Lobby for UNO! Party:
## - Host View: Left Players Roster + Right Two-Tab Customization Panel:
##     Tab 1 (GAME MODES): Big colorful 2x3 visual Mode Cards with icons, 1-line twist, and active chips
##     Tab 2 (CUSTOM RULES): Spacious 2-column grid of Rule Cards with segmented pills, ON/OFF switches & Reset
## - Non-Host (Guest) View: Clean Players-Only Room card (2-column grid highlighting YOU) + I'M READY! CTA.

signal leave_requested()

const MODE_CARD_META := {
	"classic": {"icon": "🃏", "short": "CLASSIC UNO!", "sub": "Standard rules"},
	"chaos_stack": {"icon": "🔥", "short": "CHAOS STACK", "sub": "Stack +2/+4 & Jump-In"},
	"seven_zero": {"icon": "⇄", "short": "7-0 SWAP", "sub": "Swap & Rotate hands"},
	"no_mercy": {"icon": "☠", "short": "NO MERCY", "sub": "+6, +10 & 25-card KO"},
	"speed_blitz": {"icon": "⚡", "short": "SPEED BLITZ", "sub": "10s fast turns"},
	"team_coop": {"icon": "🤝", "short": "TEAM 2v2", "sub": "Win together!"},
}

var _bg: CartoonBackground
var _room_title_label: Label
var _ip_pill: PanelContainer
var _ip_banner_label: Label
var _add_bot_btn: Button
var _guest_mode_pill: PanelContainer
var _guest_mode_lbl: Label

# Host 2-column containers + Tabs
var _host_body: HBoxContainer
var _players_hdr_lbl: Label
var _players_box: VBoxContainer
var _active_host_tab: String = "modes" # "modes" | "rules"
var _tab_modes_btn: Button
var _tab_rules_btn: Button
var _modes_tab_panel: VBoxContainer
var _presets_grid: GridContainer
var _summary_chips_flow: HFlowContainer
var _rules_tab_panel: VBoxContainer
var _rules_mode_lbl: Label
var _rules_grid: GridContainer
var _host_deal_btn: Button
var _last_preset_id: String = "classic"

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
	PlayerSettings.settings_changed.connect(_on_player_settings_changed)
	_refresh_all()


func _exit_tree() -> void:
	if NetworkManager.players_updated.is_connected(_on_lobby_changed):
		NetworkManager.players_updated.disconnect(_on_lobby_changed)
	if NetworkManager.game_settings_changed.is_connected(_on_settings_changed):
		NetworkManager.game_settings_changed.disconnect(_on_settings_changed)
	if PlayerSettings.settings_changed.is_connected(_on_player_settings_changed):
		PlayerSettings.settings_changed.disconnect(_on_player_settings_changed)


func _on_player_settings_changed() -> void:
	if _bg != null:
		_bg.set_mode(PlayerSettings.menu_theme)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_bg = CartoonBackground.new()
	_bg.style_mode = PlayerSettings.menu_theme
	add_child(_bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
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
	leave_btn.custom_minimum_size = Vector2(110, 40)
	leave_btn.add_theme_font_size_override("font_size", 14)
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
	ThemeManager.style_comic_label(_room_title_label, 18, Color.WHITE, 5)
	banner.add_child(_room_title_label)

	var ip_center := CenterContainer.new()
	title_v.add_child(ip_center)
	_ip_pill = PanelContainer.new()
	var ip_sb := ThemeManager.make_panel_box(ThemeManager.BTN_GREEN, ThemeManager.INK_DARK, 10, 2, 2)
	ip_sb.content_margin_left = 10
	ip_sb.content_margin_right = 10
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
	_add_bot_btn.custom_minimum_size = Vector2(120, 40)
	_add_bot_btn.add_theme_font_size_override("font_size", 14)
	ThemeManager.style_accent_button(_add_bot_btn, ThemeManager.BTN_TEAL, Color.WHITE)
	_add_bot_btn.pressed.connect(func(): NetworkManager.add_bot())
	top_row.add_child(_add_bot_btn)

	_guest_mode_pill = PanelContainer.new()
	_guest_mode_pill.visible = false
	var gm_sb := ThemeManager.make_button_box(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 14, 3, 4)
	gm_sb.content_margin_left = 12
	gm_sb.content_margin_right = 12
	_guest_mode_pill.add_theme_stylebox_override("panel", gm_sb)
	top_row.add_child(_guest_mode_pill)

	_guest_mode_lbl = Label.new()
	_guest_mode_lbl.text = "CLASSIC UNO!"
	ThemeManager.style_comic_label(_guest_mode_lbl, 13, ThemeManager.INK_DARK, 0)
	_guest_mode_pill.add_child(_guest_mode_lbl)

	# --- HOST BODY: LEFT PLAYERS (38%) + RIGHT TABBED CUSTOMIZER (62%) ---
	_host_body = HBoxContainer.new()
	_host_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_host_body.add_theme_constant_override("separation", 14)
	outer.add_child(_host_body)

	# Host Left Panel: Players Roster
	var p_panel := PanelContainer.new()
	p_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_panel.size_flags_stretch_ratio = 0.72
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

	# Host Right Panel: Two-Tab Customizer (GAME MODES | CUSTOM RULES) + DEAL CTA
	var r_panel := PanelContainer.new()
	r_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_panel.size_flags_stretch_ratio = 1.28
	r_panel.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 20, 4, 12, 5))
	_host_body.add_child(r_panel)

	var r_v := VBoxContainer.new()
	r_v.add_theme_constant_override("separation", 8)
	r_panel.add_child(r_v)

	# Prominent Segmented Two-Tab Switcher
	var tab_row := HBoxContainer.new()
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_row.add_theme_constant_override("separation", 8)
	r_v.add_child(tab_row)

	_tab_modes_btn = Button.new()
	_tab_modes_btn.text = "🎴 GAME MODES"
	_tab_modes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_modes_btn.custom_minimum_size.y = 40
	_tab_modes_btn.add_theme_font_size_override("font_size", 15)
	AudioManager.set_button_cue(_tab_modes_btn, "")
	_tab_modes_btn.pressed.connect(func(): _switch_host_tab("modes"))
	tab_row.add_child(_tab_modes_btn)

	_tab_rules_btn = Button.new()
	_tab_rules_btn.text = "⚙ CUSTOM RULES"
	_tab_rules_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_rules_btn.custom_minimum_size.y = 40
	_tab_rules_btn.add_theme_font_size_override("font_size", 15)
	AudioManager.set_button_cue(_tab_rules_btn, "")
	_tab_rules_btn.pressed.connect(func(): _switch_host_tab("rules"))
	tab_row.add_child(_tab_rules_btn)

	# TAB 1: Big 2x3 Visual Game Mode Cards + Summary Chips
	_modes_tab_panel = VBoxContainer.new()
	_modes_tab_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modes_tab_panel.add_theme_constant_override("separation", 8)
	r_v.add_child(_modes_tab_panel)

	_presets_grid = GridContainer.new()
	_presets_grid.columns = 3
	_presets_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_presets_grid.add_theme_constant_override("h_separation", 8)
	_presets_grid.add_theme_constant_override("v_separation", 8)
	_modes_tab_panel.add_child(_presets_grid)

	_summary_chips_flow = HFlowContainer.new()
	_summary_chips_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	_summary_chips_flow.add_theme_constant_override("h_separation", 6)
	_summary_chips_flow.add_theme_constant_override("v_separation", 4)
	_modes_tab_panel.add_child(_summary_chips_flow)

	# TAB 2: Spacious 2-Column Custom Rules Cards + Reset Button
	_rules_tab_panel = VBoxContainer.new()
	_rules_tab_panel.visible = false
	_rules_tab_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rules_tab_panel.add_theme_constant_override("separation", 6)
	r_v.add_child(_rules_tab_panel)

	var rules_hdr := HBoxContainer.new()
	rules_hdr.add_theme_constant_override("separation", 8)
	_rules_tab_panel.add_child(rules_hdr)

	_rules_mode_lbl = Label.new()
	_rules_mode_lbl.text = "Customizing: Classic UNO!"
	_rules_mode_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeManager.style_comic_label(_rules_mode_lbl, 14, ThemeManager.INK_DARK, 0)
	rules_hdr.add_child(_rules_mode_lbl)

	var reset_rules_btn := Button.new()
	reset_rules_btn.text = "↺ RESET"
	reset_rules_btn.custom_minimum_size = Vector2(92, 32)
	reset_rules_btn.add_theme_font_size_override("font_size", 12)
	ThemeManager.style_outline_button(reset_rules_btn, ThemeManager.BTN_BLUE)
	AudioManager.set_button_cue(reset_rules_btn, "confirm")
	reset_rules_btn.pressed.connect(func(): NetworkManager.apply_uno_preset(_last_preset_id))
	rules_hdr.add_child(reset_rules_btn)

	var r_scroll := ScrollContainer.new()
	r_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rules_tab_panel.add_child(r_scroll)

	_rules_grid = GridContainer.new()
	_rules_grid.columns = 2
	_rules_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rules_grid.add_theme_constant_override("h_separation", 8)
	_rules_grid.add_theme_constant_override("v_separation", 8)
	r_scroll.add_child(_rules_grid)

	# Anchored Big Deal UNO! Button
	_host_deal_btn = Button.new()
	_host_deal_btn.custom_minimum_size.y = 48
	_host_deal_btn.add_theme_font_size_override("font_size", 18)
	AudioManager.set_button_cue(_host_deal_btn, "")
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


func _switch_host_tab(tab_name: String) -> void:
	if tab_name != _active_host_tab:
		AudioManager.play("tab")
	_active_host_tab = tab_name
	_update_host_tab_visuals()


func _update_host_tab_visuals() -> void:
	var is_modes := (_active_host_tab == "modes")
	_modes_tab_panel.visible = is_modes
	_rules_tab_panel.visible = not is_modes
	if is_modes:
		ThemeManager.style_accent_button(_tab_modes_btn, ThemeManager.BTN_BLUE, Color.WHITE)
		_tab_modes_btn.add_theme_stylebox_override("normal", ThemeManager.make_button_box(ThemeManager.BTN_BLUE, ThemeManager.BTN_YELLOW, 14, 4, 4))
		ThemeManager.style_outline_button(_tab_rules_btn, ThemeManager.CREAM_BORDER)
	else:
		ThemeManager.style_outline_button(_tab_modes_btn, ThemeManager.CREAM_BORDER)
		ThemeManager.style_accent_button(_tab_rules_btn, ThemeManager.BTN_BLUE, Color.WHITE)
		_tab_rules_btn.add_theme_stylebox_override("normal", ThemeManager.make_button_box(ThemeManager.BTN_BLUE, ThemeManager.BTN_YELLOW, 14, 4, 4))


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
	if active_preset != "custom":
		_last_preset_id = active_preset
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
	_update_host_tab_visuals()

	for c in _players_box.get_children():
		_players_box.remove_child(c)
		c.queue_free()

	for idx in range(ordered.size()):
		var pid: int = ordered[idx]
		var p: Dictionary = NetworkManager.players[pid]
		_players_box.add_child(_build_player_card(pid, p, idx, team_mode, true, false))

	# TAB 1: Big 2x3 Visual Mode Cards
	for c in _presets_grid.get_children():
		_presets_grid.remove_child(c)
		c.queue_free()

	for p in UnoSettings.PRESETS:
		var pid_s: String = p["id"]
		var is_sel: bool = (pid_s == active_preset)
		var col := Color(p["color"])
		var m: Dictionary = MODE_CARD_META.get(pid_s, {"icon": "🃏", "short": p["name"], "sub": ""})

		var card_panel := PanelContainer.new()
		card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var card_bg := col.lightened(0.08) if is_sel else col
		var card_border := ThemeManager.BTN_YELLOW if is_sel else ThemeManager.INK_DARK
		var sb := ThemeManager.make_button_box(card_bg, card_border, 16, 4 if is_sel else 3, 5)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 8
		sb.content_margin_bottom = 10
		card_panel.add_theme_stylebox_override("panel", sb)
		if not is_sel:
			card_panel.modulate = Color(1, 1, 1, 0.92)
		_presets_grid.add_child(card_panel)

		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 2)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_panel.add_child(cv)

		var icon_lbl := Label.new()
		icon_lbl.text = ("%s ✓" % str(m["icon"])) if is_sel else str(m["icon"])
		icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ThemeManager.style_comic_label(icon_lbl, 24, Color.WHITE, 4)
		cv.add_child(icon_lbl)

		var title_lbl := Label.new()
		title_lbl.text = str(m["short"])
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ThemeManager.style_comic_label(title_lbl, 14, Color("#FFE066") if is_sel else Color.WHITE, 4)
		cv.add_child(title_lbl)

		var sub_lbl := Label.new()
		sub_lbl.text = str(m["sub"])
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ThemeManager.style_comic_label(sub_lbl, 11, Color(1, 1, 1, 0.94), 2)
		cv.add_child(sub_lbl)

		var hit := Button.new()
		hit.flat = true
		hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus"]:
			hit.add_theme_stylebox_override(st, empty)
		AudioManager.set_button_cue(hit, "confirm")
		hit.pressed.connect(func(): NetworkManager.apply_uno_preset(pid_s))
		card_panel.add_child(hit)

	# Active Rule Summary Chips under Mode Cards
	for c in _summary_chips_flow.get_children():
		_summary_chips_flow.remove_child(c)
		c.queue_free()
	for chip in UnoSettings.format_summary_chips(rules):
		_summary_chips_flow.add_child(ThemeManager.make_badge(chip, ThemeManager.BTN_YELLOW, ThemeManager.INK_DARK))

	# TAB 2: Spacious 2-Column Custom Rules Cards
	var label_base := "Custom House Rules" if active_preset == "custom" else str(UnoSettings.get_preset(active_preset)["name"])
	_rules_mode_lbl.text = "Customizing: %s" % label_base

	for c in _rules_grid.get_children():
		_rules_grid.remove_child(c)
		c.queue_free()

	_add_segment_rule_card("Match Timer", "Timed match ends at 00:00 (final min ≤5s)", "match_timer", UnoSettings.MATCH_TIMER_OPTIONS, ["Off", "3m", "5m", "10m"])
	_add_segment_rule_card("Turn Shot Clock", "Auto-plays at 0s; Off = relaxed turns", "turn_timer", UnoSettings.TURN_TIMER_OPTIONS, ["Off", "5s", "10s", "15s", "20s", "30s"])
	_add_segment_rule_card("Starting Cards", "Initial cards dealt per player", "hand_size", [5, 7, 10], ["5", "7", "10"])
	_add_segment_rule_card("Draw Stacking", "Chain +2/+4 draw penalties", "stacking", ["off", "same", "escalating"], ["Off", "Same", "Any+"])
	_add_toggle_rule_card("7-0 Hand Swap", "7 swaps hand, 0 rotates all", "seven_zero")
	_add_toggle_rule_card("Jump-In Twins", "Play exact match out of turn", "jump_in")
	_add_toggle_rule_card("No Mercy Deck", "Adds +6, +10, Skip All, Dump", "no_mercy_cards")
	_add_segment_rule_card("Draw When Stuck", "Cards drawn when no match", "draw_mode", ["draw_one", "draw_until"], ["Draw 1", "Until Match"])
	_add_segment_rule_card("Mercy KO Limit", "Eliminate if hand hits limit", "mercy_limit", [0, 20, 25], ["Off", "20", "25"])
	_add_toggle_rule_card("UNO! Callout (+2)", "Catch uncalled 1-card players", "uno_penalty")
	_add_toggle_rule_card("Team Co-Op (2v2)", "Team A vs Team B win together", "team_mode")

	var can_deal := NetworkManager.can_start_game()
	_host_deal_btn.disabled = not can_deal
	if pcount < 2:
		_host_deal_btn.text = "ADD A BOT OR FRIEND (NEED 2+)"
	elif not can_deal:
		_host_deal_btn.text = "WAITING FOR PLAYERS TO READY UP"
	else:
		_host_deal_btn.text = "DEAL UNO!  (%d PLAYERS)" % pcount
	ThemeManager.style_accent_button(_host_deal_btn, ThemeManager.BTN_RED, Color("#FFE066"))
	if can_deal:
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
	slot.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(bg, border, 15, 3 if highlight_self else 2, 8))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	slot.add_child(row)

	var is_bot_p := bool(p.get("is_bot", false))
	var av := CartoonAvatar.new()
	av.configure({
		"name": str(p.get("name", "Player")),
		"color": str(p.get("color", "#2398F2")),
		"avatar_id": int(p.get("avatar_id", 5 if is_bot_p else 0)),
		"is_bot": is_bot_p,
		"is_host": pid == 1,
		"diameter": 50.0 if not allow_bot_remove else 38.0,
	})
	row.add_child(av)

	var base_name := str(p.get("name", "Player"))
	var name_lbl := Label.new()
	name_lbl.text = "%s (YOU)" % base_name if highlight_self else base_name
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeManager.style_comic_label(name_lbl, 17 if not allow_bot_remove else 14, ThemeManager.INK_DARK, 0)
	row.add_child(name_lbl)

	if pid == 1:
		row.add_child(ThemeManager.make_badge("HOST", ThemeManager.BTN_YELLOW, ThemeManager.INK_DARK))
	elif is_bot_p:
		var b_diff := UnoBotPolicy.normalize_difficulty(str(p.get("bot_difficulty", "normal")))
		var diff_cols := {
			"easy": ThemeManager.BTN_GREEN,
			"normal": ThemeManager.BTN_BLUE,
			"hard": ThemeManager.BTN_ORANGE,
			"expert": ThemeManager.BTN_PURPLE,
		}
		var diff_col: Color = diff_cols.get(b_diff, ThemeManager.BTN_BLUE)
		if allow_bot_remove:
			var diff_btn := Button.new()
			diff_btn.text = UnoBotPolicy.get_label(b_diff).to_upper()
			diff_btn.tooltip_text = "Tap to change bot level"
			diff_btn.custom_minimum_size = Vector2(72, 30)
			diff_btn.add_theme_font_size_override("font_size", 11)
			ThemeManager.style_accent_button(diff_btn, diff_col, Color.WHITE)
			AudioManager.set_button_cue(diff_btn, "swatch")
			diff_btn.pressed.connect(func():
				NetworkManager.set_bot_difficulty(pid, UnoBotPolicy.next_difficulty(b_diff))
			)
			row.add_child(diff_btn)
		else:
			row.add_child(ThemeManager.make_badge("BOT • %s" % UnoBotPolicy.get_label(b_diff).to_upper(), diff_col, Color.WHITE))

	if team_mode:
		var team_a := (idx % 2) == 0
		row.add_child(ThemeManager.make_badge("A" if team_a else "B", ThemeManager.BTN_BLUE if team_a else ThemeManager.BTN_ORANGE, Color.WHITE))

	var is_ready := bool(p.get("ready", false))
	if not (allow_bot_remove and is_bot_p):
		row.add_child(ThemeManager.make_badge(
			"READY!" if is_ready else "WAIT",
			ThemeManager.BTN_GREEN if is_ready else ThemeManager.BTN_BLUE,
			Color.WHITE
		))

	if allow_bot_remove and is_bot_p:
		var rm_btn := Button.new()
		rm_btn.text = "✕"
		rm_btn.custom_minimum_size = Vector2(30, 30)
		ThemeManager.style_accent_button(rm_btn, ThemeManager.BTN_RED, Color.WHITE)
		rm_btn.pressed.connect(func(): NetworkManager.remove_bot(pid))
		row.add_child(rm_btn)

	return slot


func _add_toggle_rule_card(title: String, subtitle: String, key: String) -> void:
	var val := bool(NetworkManager.game_settings.get(key, false))
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.CREAM_SLOT, ThemeManager.CREAM_BORDER, 14, 2, 8))
	_rules_grid.add_child(card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)

	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 1)
	row.add_child(tv)

	var tl := Label.new()
	tl.text = title
	ThemeManager.style_comic_label(tl, 13, ThemeManager.INK_DARK, 0)
	tv.add_child(tl)

	var sl := Label.new()
	sl.text = subtitle
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeManager.style_comic_label(sl, 11, ThemeManager.TEXT_MUTED, 0)
	tv.add_child(sl)

	var btn := Button.new()
	btn.text = "ON" if val else "OFF"
	btn.custom_minimum_size = Vector2(64, 34)
	btn.add_theme_font_size_override("font_size", 13)
	ThemeManager.style_accent_button(btn, ThemeManager.BTN_GREEN if val else ThemeManager.BTN_GRAY, Color.WHITE)
	AudioManager.set_button_cue(btn, "swatch" if val else "confirm")
	btn.pressed.connect(func(): NetworkManager.update_game_setting(key, not val))
	row.add_child(btn)


func _add_segment_rule_card(title: String, subtitle: String, key: String, values: Array, labels: Array) -> void:
	var cur = NetworkManager.game_settings.get(key, values[0])
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.CREAM_SLOT, ThemeManager.CREAM_BORDER, 14, 2, 8))
	_rules_grid.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)

	var tl := Label.new()
	tl.text = title
	ThemeManager.style_comic_label(tl, 13, ThemeManager.INK_DARK, 0)
	v.add_child(tl)

	var sl := Label.new()
	sl.text = subtitle
	ThemeManager.style_comic_label(sl, 11, ThemeManager.TEXT_MUTED, 0)
	v.add_child(sl)

	var seg_row := HBoxContainer.new()
	seg_row.add_theme_constant_override("separation", 4)
	v.add_child(seg_row)

	var compact := values.size() >= 5
	for i in range(values.size()):
		var opt_val = values[i]
		var is_sel: bool = (opt_val == cur)
		var btn := Button.new()
		btn.text = str(labels[i])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y = 30
		btn.add_theme_font_size_override("font_size", 11 if compact else 12)
		if is_sel:
			ThemeManager.style_accent_button(btn, ThemeManager.BTN_YELLOW, ThemeManager.INK_DARK)
		else:
			ThemeManager.style_accent_button(btn, ThemeManager.BTN_BLUE, Color.WHITE)
			btn.modulate = Color(1, 1, 1, 0.82)
		if compact:
			for st in ["normal", "hover", "pressed", "focus"]:
				var sb := btn.get_theme_stylebox(st)
				if sb is StyleBoxFlat:
					var dup: StyleBoxFlat = sb.duplicate()
					dup.content_margin_left = 4
					dup.content_margin_right = 4
					btn.add_theme_stylebox_override(st, dup)
		AudioManager.set_button_cue(btn, "swatch")
		btn.pressed.connect(func(): NetworkManager.update_game_setting(key, opt_val))
		seg_row.add_child(btn)
