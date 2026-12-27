extends Control
## Interactive UNO! LAN Party Main Menu:
## - Tappable, animated hero UNO! card fan that shifts the menu spotlight & shows tips
## - Live Theme Switcher (Arcade / Neon / Felt) matching the UI samples
## - Collapsible Profile Pill & Live UDP Nearby Rooms drawer
## - 1-Tap Quick Play vs Bots + Host LAN Party + Join Nearby Room

signal navigate_to_lobby()

const HERO_CARDS := [
	{"label": "+4", "title": "WILD +4", "color": "#1A1D2B", "accent": "#B197FC", "tip": "Stack +4 on +2 in Chaos Stack & No Mercy modes!"},
	{"label": "7", "title": "RED 7", "color": "#E53935", "accent": "#FF6B6B", "tip": "Play a 7 in 7-0 Mode to swap hands with any player!"},
	{"label": "⇄", "title": "REVERSE", "color": "#1E88E5", "accent": "#4DABF7", "tip": "Flip turn direction (acts like Skip in 2-player UNO!)."},
	{"label": "+2", "title": "DRAW +2", "color": "#43A047", "accent": "#51CF66", "tip": "Chain +2 cards together to build massive draw stacks!"},
	{"label": "⊘", "title": "SKIP", "color": "#F9A825", "accent": "#FFD43B", "tip": "Match exact color & symbol out of turn with Jump-In!"},
]

const MENU_THEMES := {
	"arcade": {"label": "Arcade", "bg": Color("#11162B"), "surface": Color("#1C2340"), "border": Color("#3A4775")},
	"neon": {"label": "Neon", "bg": Color("#090C16"), "surface": Color("#12182B"), "border": Color("#4DABF7")},
	"felt": {"label": "Felt", "bg": Color("#0E3B2B"), "surface": Color("#144D38"), "border": Color("#FFD43B")},
}

var _bg_rect: ColorRect
var _profile_btn: Button
var _theme_btn: Button
var _spotlight_badge: PanelContainer
var _spotlight_lbl: Label
var _tip_label: Label
var _hero_card_nodes: Array = []
var _hero_base_y: Array = []
var _popped_card_idx: int = -1
var _accent_color: Color = Color("#E53935")
var _anim_time: float = 0.0

var _profile_drawer: PanelContainer
var _rooms_drawer: PanelContainer
var _name_input: LineEdit
var _room_input: LineEdit
var _ip_input: LineEdit
var _join_toggle_btn: Button
var _rooms_list: VBoxContainer
var _color_buttons: Array = []
var _preset_chips_box: HFlowContainer
var _selected_preset_id: String = "classic"
var _selected_color: String = ThemeManager.AVATAR_COLORS[0]
var _status_label: Label
var _discovered_count: int = 0


func _ready() -> void:
	ThemeManager.apply_to_root(self)
	_selected_color = NetworkManager.local_avatar_color
	_selected_preset_id = str(NetworkManager.game_settings.get("preset_id", "classic"))
	if _selected_preset_id == "custom":
		_selected_preset_id = "classic"
	_build_ui()
	_apply_menu_theme()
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


func _process(delta: float) -> void:
	_anim_time += delta
	for i in range(_hero_card_nodes.size()):
		var node: Control = _hero_card_nodes[i]
		if not is_instance_valid(node):
			continue
		var bob := sin(_anim_time * 2.2 + float(i) * 0.9) * 4.5
		var target_y: float = float(_hero_base_y[i]) + bob + (-18.0 if i == _popped_card_idx else 0.0)
		node.position.y = lerpf(node.position.y, target_y, minf(1.0, delta * 10.0))


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg_rect)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 26)
	scroll.add_child(margin)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	# Top Pill Bar (Profile + Theme Switcher)
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	root.add_child(top_bar)

	_profile_btn = Button.new()
	_profile_btn.text = "● %s ✎" % NetworkManager.local_player_name
	_profile_btn.custom_minimum_size.y = 42
	ThemeManager.style_outline_button(_profile_btn, Color(_selected_color))
	_profile_btn.pressed.connect(_toggle_profile_drawer)
	top_bar.add_child(_profile_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer)

	_theme_btn = Button.new()
	_theme_btn.custom_minimum_size.y = 42
	_theme_btn.pressed.connect(_cycle_menu_theme)
	top_bar.add_child(_theme_btn)

	# Collapsible Profile Drawer
	_profile_drawer = PanelContainer.new()
	_profile_drawer.visible = false
	root.add_child(_profile_drawer)
	var pd_v := VBoxContainer.new()
	pd_v.add_theme_constant_override("separation", 10)
	_profile_drawer.add_child(pd_v)

	pd_v.add_child(_make_label("Player Profile & Room Name", 16, ThemeManager.TEXT_MUTED))

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Your nickname..."
	_name_input.text = NetworkManager.local_player_name
	_name_input.max_length = 16
	_name_input.text_changed.connect(func(t: String):
		var shown := t.strip_edges()
		_profile_btn.text = "● %s ✎" % (shown if not shown.is_empty() else "Player")
	)
	pd_v.add_child(_name_input)

	_room_input = LineEdit.new()
	_room_input.placeholder_text = "Optional LAN room name (e.g. Living Room)"
	_room_input.max_length = 24
	pd_v.add_child(_room_input)

	var color_row := HBoxContainer.new()
	color_row.alignment = BoxContainer.ALIGNMENT_CENTER
	color_row.add_theme_constant_override("separation", 8)
	pd_v.add_child(color_row)

	for hex in ThemeManager.AVATAR_COLORS:
		var cbtn := Button.new()
		cbtn.custom_minimum_size = Vector2(40, 40)
		cbtn.pressed.connect(_on_pick_color.bind(hex))
		color_row.add_child(cbtn)
		_color_buttons.append({"btn": cbtn, "hex": hex})
	_refresh_color_swatches()

	# Hero Title + Spotlight Badge
	var hero_v := VBoxContainer.new()
	hero_v.add_theme_constant_override("separation", 6)
	root.add_child(hero_v)

	var badge_center := CenterContainer.new()
	hero_v.add_child(badge_center)
	_spotlight_badge = PanelContainer.new()
	_spotlight_lbl = Label.new()
	_spotlight_lbl.text = "LAN WI-FI & HOTSPOT EDITION"
	_spotlight_lbl.add_theme_font_size_override("font_size", 13)
	_spotlight_badge.add_child(_spotlight_lbl)
	badge_center.add_child(_spotlight_badge)

	var title := Label.new()
	title.text = "UNO! PARTY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
	hero_v.add_child(title)

	# Interactive Animated Hero Card Fan Stage
	var stage_center := CenterContainer.new()
	root.add_child(stage_center)
	var fan_stage := Control.new()
	fan_stage.custom_minimum_size = Vector2(430, 178)
	stage_center.add_child(fan_stage)

	_hero_card_nodes.clear()
	_hero_base_y.clear()
	var total := HERO_CARDS.size()
	var mid := float(total - 1) * 0.5
	for i in range(total):
		var hc: Dictionary = HERO_CARDS[i]
		var card := _build_hero_card(hc, i)
		var base_x := 165.0 + (float(i) - mid) * 70.0
		var base_y := 22.0 + absf(float(i) - mid) * 10.0
		card.position = Vector2(base_x, base_y)
		card.pivot_offset = Vector2(52, 74)
		card.rotation_degrees = (float(i) - mid) * 9.0
		fan_stage.add_child(card)
		_hero_card_nodes.append(card)
		_hero_base_y.append(base_y)

	_tip_label = _make_label("Tap any card above to flip its spotlight • Pick a UNO! preset below", 15, ThemeManager.TEXT_MUTED)
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_tip_label)

	# Interactive Preset Quick-Selector Chips
	_preset_chips_box = HFlowContainer.new()
	_preset_chips_box.alignment = FlowContainer.ALIGNMENT_CENTER
	_preset_chips_box.add_theme_constant_override("h_separation", 8)
	_preset_chips_box.add_theme_constant_override("v_separation", 8)
	root.add_child(_preset_chips_box)
	_rebuild_preset_chips()

	# Primary Action Buttons
	var host_btn := Button.new()
	host_btn.text = "HOST LAN PARTY  (Customize UNO! Rules →)"
	host_btn.custom_minimum_size.y = 60
	ThemeManager.style_accent_button(host_btn, Color("#43A047"), Color.WHITE)
	host_btn.pressed.connect(_on_host_pressed)
	root.add_child(host_btn)

	_join_toggle_btn = Button.new()
	_join_toggle_btn.text = "JOIN NEARBY LAN ROOM  (Scanning...)"
	_join_toggle_btn.custom_minimum_size.y = 58
	ThemeManager.style_accent_button(_join_toggle_btn, Color("#1E88E5"), Color.WHITE)
	_join_toggle_btn.pressed.connect(_toggle_rooms_drawer)
	root.add_child(_join_toggle_btn)

	var solo_btn := Button.new()
	solo_btn.text = "QUICK PLAY VS 3 BOTS  (Instant UNO!)"
	solo_btn.custom_minimum_size.y = 54
	ThemeManager.style_accent_button(solo_btn, Color("#FB8C00"), Color("#0E1222"))
	solo_btn.pressed.connect(_on_quick_solo_pressed)
	root.add_child(solo_btn)

	# Collapsible Nearby Rooms & Direct IP Drawer
	_rooms_drawer = PanelContainer.new()
	_rooms_drawer.visible = false
	root.add_child(_rooms_drawer)
	var rd_v := VBoxContainer.new()
	rd_v.add_theme_constant_override("separation", 10)
	_rooms_drawer.add_child(rd_v)

	rd_v.add_child(_make_label("Nearby LAN Rooms (Same Wi-Fi or Hotspot)", 17, ThemeManager.ACCENT_GREEN))

	_rooms_list = VBoxContainer.new()
	_rooms_list.add_theme_constant_override("separation", 8)
	rd_v.add_child(_rooms_list)
	_on_rooms_updated([])

	rd_v.add_child(HSeparator.new())
	rd_v.add_child(_make_label("Or Connect Directly by Host IP", 15, ThemeManager.TEXT_MUTED))

	var manual_row := HBoxContainer.new()
	manual_row.add_theme_constant_override("separation", 8)
	rd_v.add_child(manual_row)

	_ip_input = LineEdit.new()
	_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_input.placeholder_text = "e.g. 192.168.1.42"
	manual_row.add_child(_ip_input)

	var join_ip_btn := Button.new()
	join_ip_btn.text = "Join IP"
	ThemeManager.style_accent_button(join_ip_btn, ThemeManager.ACCENT_BLUE)
	join_ip_btn.pressed.connect(_on_manual_join_pressed)
	manual_row.add_child(join_ip_btn)

	# Footer Device IP & Status
	var ips := LanDiscovery.get_local_ipv4_addresses()
	var ip_lbl := _make_label(
		"Device IP: %s" % (", ".join(ips) if not ips.is_empty() else "Offline / Localhost"),
		14, ThemeManager.TEXT_MUTED
	)
	ip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(ip_lbl)

	_status_label = _make_label("", 15, ThemeManager.ACCENT_YELLOW)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_status_label)


func _build_hero_card(hc: Dictionary, idx: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(104, 148)
	var bg_col := Color(hc["color"])
	var style := ThemeManager.make_panel_box(bg_col, Color.WHITE, 14, 3, 6)
	card.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add_child(vbox)

	var top_lbl := Label.new()
	top_lbl.text = str(hc["label"])
	top_lbl.add_theme_font_size_override("font_size", 15)
	top_lbl.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(top_lbl)

	var oval := PanelContainer.new()
	oval.size_flags_vertical = Control.SIZE_EXPAND_FILL
	oval.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(Color(1, 1, 1, 0.94), Color.TRANSPARENT, 26, 0, 4))
	vbox.add_child(oval)

	var center_lbl := Label.new()
	center_lbl.text = str(hc["label"])
	center_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	center_lbl.add_theme_font_size_override("font_size", 34)
	center_lbl.add_theme_color_override("font_color", bg_col)
	oval.add_child(center_lbl)

	var bot_lbl := Label.new()
	bot_lbl.text = str(hc["label"])
	bot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bot_lbl.add_theme_font_size_override("font_size", 15)
	bot_lbl.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(bot_lbl)

	var btn := Button.new()
	btn.flat = true
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for s_name in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(s_name, empty)
	btn.pressed.connect(_on_tap_hero_card.bind(idx))
	card.add_child(btn)
	return card


func _on_tap_hero_card(idx: int) -> void:
	_popped_card_idx = -1 if _popped_card_idx == idx else idx
	var hc: Dictionary = HERO_CARDS[idx]
	_accent_color = Color(hc["accent"])
	_tip_label.text = "%s: %s" % [hc["title"], hc["tip"]]
	_tip_label.add_theme_color_override("font_color", _accent_color)
	var node: Control = _hero_card_nodes[idx]
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector2(1.14, 1.14), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", Vector2.ONE, 0.16)
	_apply_menu_theme()


func _rebuild_preset_chips() -> void:
	for c in _preset_chips_box.get_children():
		c.queue_free()
	for p in UnoSettings.PRESETS:
		var pid: String = p["id"]
		var is_sel := pid == _selected_preset_id
		var col := Color(p["color"])
		var btn := Button.new()
		btn.text = p["name"]
		btn.custom_minimum_size.y = 38
		if is_sel:
			ThemeManager.style_accent_button(btn, col, Color.WHITE)
		else:
			ThemeManager.style_outline_button(btn, col)
		btn.pressed.connect(func():
			_selected_preset_id = pid
			NetworkManager.game_settings = UnoSettings.get_preset_rules(pid)
			_accent_color = col
			_tip_label.text = "%s — %s" % [p["name"], p["desc"]]
			_tip_label.add_theme_color_override("font_color", ThemeManager.TEXT_PRIMARY)
			_rebuild_preset_chips()
			_apply_menu_theme()
		)
		_preset_chips_box.add_child(btn)


func _cycle_menu_theme() -> void:
	var order := ["arcade", "neon", "felt"]
	var idx := order.find(NetworkManager.menu_style_id)
	NetworkManager.menu_style_id = order[(idx + 1) % order.size()]
	_apply_menu_theme()


func _apply_menu_theme() -> void:
	var t: Dictionary = MENU_THEMES.get(NetworkManager.menu_style_id, MENU_THEMES["arcade"])
	_bg_rect.color = t["bg"]
	_theme_btn.text = "Theme: %s ✦" % t["label"]
	ThemeManager.style_outline_button(_theme_btn, t["border"])
	_spotlight_badge.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(_accent_color.darkened(0.65), _accent_color, 18, 2, 6))
	_spotlight_lbl.add_theme_color_override("font_color", Color.WHITE)
	_profile_drawer.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(t["surface"], t["border"], 16, 2, 14))
	_rooms_drawer.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(t["surface"], t["border"], 16, 2, 14))


func _toggle_profile_drawer() -> void:
	_profile_drawer.visible = not _profile_drawer.visible


func _toggle_rooms_drawer() -> void:
	_rooms_drawer.visible = not _rooms_drawer.visible


func _on_pick_color(hex: String) -> void:
	_selected_color = hex
	_refresh_color_swatches()
	ThemeManager.style_outline_button(_profile_btn, Color(_selected_color))


func _refresh_color_swatches() -> void:
	for item in _color_buttons:
		var btn: Button = item["btn"]
		var hex: String = item["hex"]
		var col := Color(hex)
		var border := Color.WHITE if hex == _selected_color else Color.TRANSPARENT
		btn.add_theme_stylebox_override("normal", ThemeManager.make_button_box(col, border, 20))
		btn.add_theme_stylebox_override("hover", ThemeManager.make_button_box(col.lightened(0.1), border, 20))
		btn.add_theme_stylebox_override("pressed", ThemeManager.make_button_box(col, Color.WHITE, 20))
		btn.text = "✓" if hex == _selected_color else ""
		btn.add_theme_color_override("font_color", Color("#0E1222"))


func _apply_profile() -> void:
	NetworkManager.set_local_profile(_name_input.text, _selected_color)
	NetworkManager.game_settings = UnoSettings.get_preset_rules(_selected_preset_id)


func _on_host_pressed() -> void:
	_apply_profile()
	_status_label.text = "Creating UNO! LAN room..."
	LanDiscovery.stop_listening()
	NetworkManager.host_room(_room_input.text)


func _on_quick_solo_pressed() -> void:
	_apply_profile()
	_status_label.text = "Launching Quick Solo UNO! vs 3 Bots..."
	LanDiscovery.stop_listening()
	NetworkManager.start_quick_solo(_selected_preset_id, 3)


func _on_manual_join_pressed() -> void:
	_apply_profile()
	var ip := _ip_input.text.strip_edges()
	_status_label.text = "Connecting to %s..." % ip
	NetworkManager.join_room(ip)


func _on_join_discovered(ip: String, port: int) -> void:
	_apply_profile()
	_status_label.text = "Joining UNO! room at %s..." % ip
	NetworkManager.join_room(ip, port)


func _on_rooms_updated(rooms: Array) -> void:
	_discovered_count = rooms.size()
	if _join_toggle_btn != null:
		if _discovered_count > 0:
			_join_toggle_btn.text = "JOIN NEARBY LAN ROOM  (%d Found!)" % _discovered_count
		else:
			_join_toggle_btn.text = "JOIN NEARBY LAN ROOM  (Tap / Direct IP)"

	if _rooms_list == null:
		return
	for c in _rooms_list.get_children():
		c.queue_free()

	if rooms.is_empty():
		var empty_lbl := _make_label("No LAN rooms found yet. Make sure everyone is on the same Wi-Fi or phone hotspot.", 14, ThemeManager.TEXT_MUTED)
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

		info.add_child(_make_label(str(room.get("room_name", "UNO! Table")), 18, ThemeManager.TEXT_PRIMARY))
		info.add_child(_make_label(
			"%s • %d/%d players • %s" % [
				str(room.get("ip", "")),
				int(room.get("players", 1)),
				int(room.get("max_players", 8)),
				str(room.get("preset_name", "Classic UNO!")),
			],
			13, ThemeManager.TEXT_MUTED
		))

		var btn := Button.new()
		btn.text = "In Game" if bool(room.get("in_game", false)) else "Join"
		btn.disabled = bool(room.get("in_game", false))
		ThemeManager.style_accent_button(btn, ThemeManager.ACCENT_BLUE)
		btn.pressed.connect(_on_join_discovered.bind(str(room["ip"]), int(room.get("port", NetworkManager.GAME_PORT))))
		row.add_child(btn)
		_rooms_list.add_child(card)


func _on_connection_succeeded() -> void:
	_status_label.text = ""
	if not NetworkManager.in_game:
		navigate_to_lobby.emit()


func _on_connection_failed(reason: String) -> void:
	_status_label.text = reason
	LanDiscovery.start_listening()


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl
