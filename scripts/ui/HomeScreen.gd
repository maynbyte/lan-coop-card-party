extends Control
## Cartoony 16:9 Landscape Main Menu for UNO! Party:
## - Two-column landscape layout: tilted UNO! PARTY logo + interactive fanned card deck on left,
##   cream comic panel with 6 mode presets + 3 chunky 3D-beveled action buttons on right.
## - Floating cartoon HUD bar: clickable Profile pill, LAN Ready indicator, and Day/Sunset/Night theme toggle.
## - Clean overlay modals for Player Profile customization and Nearby LAN Rooms / Direct IP join.

signal navigate_to_lobby()

const HERO_CARDS := [
	{"color": "Wild", "value": "WILD4", "title": "WILD +4", "accent": "#8B5CF6", "tip": "Stack +4 on +2 in Chaos Stack & No Mercy modes!"},
	{"color": "Red", "value": "7", "title": "RED 7", "accent": "#EF3030", "tip": "Play a 7 in 7-0 Swap to steal any player's hand!"},
	{"color": "Blue", "value": "REVERSE", "title": "REVERSE", "accent": "#1A85EB", "tip": "Flip turn direction around the 4-player table!"},
	{"color": "Green", "value": "DRAW2", "title": "DRAW +2", "accent": "#32B84A", "tip": "Chain +2 cards together to build huge draw stacks!"},
	{"color": "Yellow", "value": "SKIP", "title": "SKIP", "accent": "#F8BC16", "tip": "Match exact twins out of turn with Jump-In!"},
]

const SHORT_PRESET_NAMES := {
	"classic": "Classic",
	"chaos_stack": "Chaos Stack",
	"seven_zero": "7-0 Swap",
	"no_mercy": "No Mercy",
	"speed_blitz": "Speed Blitz",
	"team_coop": "Team 2v2",
}

var _bg: CartoonBackground
var _profile_avatar: CartoonAvatar
var _profile_name_lbl: Label
var _lan_pill_lbl: Label
var _theme_btn: Button
var _tip_label: Label
var _hero_card_nodes: Array = []
var _hero_base_y: Array = []
var _popped_card_idx: int = -1
var _anim_time: float = 0.0

var _preset_grid: GridContainer
var _join_btn: Button
var _status_label: Label

# Modals
var _profile_modal: ColorRect
var _rooms_modal: ColorRect
var _name_input: LineEdit
var _room_input: LineEdit
var _ip_input: LineEdit
var _rooms_list: VBoxContainer
var _color_buttons: Array = []

var _selected_preset_id: String = "classic"
var _selected_color: String = ThemeManager.AVATAR_COLORS[0]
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
		var bob := sin(_anim_time * 2.3 + float(i) * 0.85) * 4.5
		var target_y: float = float(_hero_base_y[i]) + bob + (-20.0 if i == _popped_card_idx else 0.0)
		node.position.y = lerpf(node.position.y, target_y, minf(1.0, delta * 10.0))


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_bg = CartoonBackground.new()
	_bg.style_mode = "cartoon"
	add_child(_bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 12)
	margin.add_child(outer)

	# --- TOP HUD BAR ---
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 14)
	outer.add_child(top_bar)

	# Left: Profile Pill Button
	var profile_pill := PanelContainer.new()
	var pp_box := ThemeManager.make_button_box(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 24, 3, 4)
	pp_box.content_margin_left = 8
	pp_box.content_margin_right = 16
	pp_box.content_margin_top = 4
	pp_box.content_margin_bottom = 6
	profile_pill.add_theme_stylebox_override("panel", pp_box)
	top_bar.add_child(profile_pill)

	var pp_row := HBoxContainer.new()
	pp_row.add_theme_constant_override("separation", 10)
	profile_pill.add_child(pp_row)

	_profile_avatar = CartoonAvatar.new()
	_profile_avatar.configure({
		"name": NetworkManager.local_player_name,
		"color": _selected_color,
		"diameter": 46.0,
	})
	pp_row.add_child(_profile_avatar)

	var pp_text_col := VBoxContainer.new()
	pp_text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	pp_text_col.add_theme_constant_override("separation", 0)
	pp_row.add_child(pp_text_col)

	_profile_name_lbl = Label.new()
	_profile_name_lbl.text = "%s ✎" % NetworkManager.local_player_name.to_upper()
	ThemeManager.style_comic_label(_profile_name_lbl, 17, ThemeManager.INK_DARK, 0)
	pp_text_col.add_child(_profile_name_lbl)

	var tap_edit_lbl := Label.new()
	tap_edit_lbl.text = "Tap to edit profile"
	ThemeManager.style_comic_label(tap_edit_lbl, 12, ThemeManager.TEXT_MUTED, 0)
	pp_text_col.add_child(tap_edit_lbl)

	var pp_click := Button.new()
	pp_click.flat = true
	pp_click.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pp_click.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus"]:
		pp_click.add_theme_stylebox_override(s, empty)
	pp_click.pressed.connect(func(): _profile_modal.visible = true)
	profile_pill.add_child(pp_click)

	# Center: LAN Ready Pill
	var sp_l := Control.new()
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sp_l)

	var lan_pill := PanelContainer.new()
	var lp_box := ThemeManager.make_button_box(ThemeManager.BTN_GREEN, ThemeManager.INK_DARK, 22, 3, 4)
	lp_box.content_margin_left = 18
	lp_box.content_margin_right = 18
	lp_box.content_margin_top = 8
	lp_box.content_margin_bottom = 10
	lan_pill.add_theme_stylebox_override("panel", lp_box)
	top_bar.add_child(lan_pill)

	var ips := LanDiscovery.get_local_ipv4_addresses()
	_lan_pill_lbl = Label.new()
	_lan_pill_lbl.text = "((•)) LAN READY • %s" % (ips[0] if not ips.is_empty() else "LOCALHOST")
	ThemeManager.style_comic_label(_lan_pill_lbl, 16, Color.WHITE, 4)
	lan_pill.add_child(_lan_pill_lbl)

	var sp_r := Control.new()
	sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sp_r)
	top_bar.add_child(SoundButton.new())

	# Right: Theme Switcher Button
	_theme_btn = Button.new()
	_theme_btn.custom_minimum_size = Vector2(146, 46)
	_theme_btn.pressed.connect(_cycle_menu_theme)
	top_bar.add_child(_theme_btn)

	# --- MAIN TWO-COLUMN LANDSCAPE BODY ---
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 28)
	outer.add_child(body)

	# LEFT COLUMN: Hero Logo + Interactive Card Fan + Speech Bubble Tip
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 0.96
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 8)
	body.add_child(left_col)

	# Dynamic Tilted Cartoon Title
	var logo_box := Control.new()
	logo_box.custom_minimum_size = Vector2(460, 178)
	logo_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left_col.add_child(logo_box)

	var uno_lbl := Label.new()
	uno_lbl.text = "UNO!"
	uno_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	uno_lbl.position = Vector2(30, 0)
	uno_lbl.size = Vector2(400, 105)
	uno_lbl.pivot_offset = Vector2(200, 52)
	uno_lbl.rotation_degrees = -6.0
	ThemeManager.style_comic_label(uno_lbl, 86, Color("#FFD93B"), 14)
	logo_box.add_child(uno_lbl)

	var party_lbl := Label.new()
	party_lbl.text = "PARTY"
	party_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	party_lbl.position = Vector2(40, 88)
	party_lbl.size = Vector2(380, 82)
	party_lbl.pivot_offset = Vector2(190, 40)
	party_lbl.rotation_degrees = -4.5
	ThemeManager.style_comic_label(party_lbl, 64, Color("#FF7B2C"), 13)
	logo_box.add_child(party_lbl)

	# Interactive Animated Hero Card Fan
	var fan_stage := Control.new()
	fan_stage.custom_minimum_size = Vector2(470, 194)
	fan_stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left_col.add_child(fan_stage)

	_hero_card_nodes.clear()
	_hero_base_y.clear()
	var total := HERO_CARDS.size()
	var mid := float(total - 1) * 0.5
	for i in range(total):
		var hc: Dictionary = HERO_CARDS[i]
		var card := UnoCardView.new()
		card.configure({
			"color": hc["color"],
			"value": hc["value"],
			"playable": true,
			"table_card": true,
			"min_size": Vector2(114, 160),
		})
		var base_x := 178.0 + (float(i) - mid) * 76.0
		var base_y := 22.0 + absf(float(i) - mid) * 9.0
		card.position = Vector2(base_x, base_y)
		card.pivot_offset = Vector2(57, 80)
		card.rotation_degrees = (float(i) - mid) * 8.5
		card.card_pressed.connect(func(_d: Dictionary): _on_tap_hero_card(i))
		fan_stage.add_child(card)
		_hero_card_nodes.append(card)
		_hero_base_y.append(base_y)

	# Comic Speech Bubble Tip
	var tip_panel := PanelContainer.new()
	var tip_sb := ThemeManager.make_panel_box(Color.WHITE, ThemeManager.INK_DARK, 18, 3, 10)
	tip_sb.content_margin_left = 18
	tip_sb.content_margin_right = 18
	tip_panel.add_theme_stylebox_override("panel", tip_sb)
	tip_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tip_panel.custom_minimum_size.x = 420
	left_col.add_child(tip_panel)

	_tip_label = Label.new()
	_tip_label.text = "TAP ANY CARD ABOVE • PICK A MODE TO PLAY!"
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeManager.style_comic_label(_tip_label, 14, ThemeManager.INK_DARK, 0)
	tip_panel.add_child(_tip_label)

	# RIGHT COLUMN: Cream Comic Action Card (6 Presets + 3 Big Buttons)
	var right_wrap := CenterContainer.new()
	right_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_wrap.size_flags_stretch_ratio = 1.04
	body.add_child(right_wrap)

	var card_panel := PanelContainer.new()
	card_panel.custom_minimum_size = Vector2(540, 0)
	card_panel.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 24, 4, 20, 7))
	right_wrap.add_child(card_panel)

	var card_v := VBoxContainer.new()
	card_v.add_theme_constant_override("separation", 12)
	card_panel.add_child(card_v)

	_preset_grid = GridContainer.new()
	_preset_grid.columns = 2
	_preset_grid.add_theme_constant_override("h_separation", 12)
	_preset_grid.add_theme_constant_override("v_separation", 10)
	card_v.add_child(_preset_grid)
	_rebuild_preset_chips()

	var sep := Control.new()
	sep.custom_minimum_size.y = 4
	card_v.add_child(sep)

	var host_btn := Button.new()
	host_btn.text = "HOST LAN PARTY"
	host_btn.custom_minimum_size.y = 58
	host_btn.add_theme_font_size_override("font_size", 22)
	ThemeManager.style_accent_button(host_btn, ThemeManager.BTN_GREEN, Color.WHITE)
	host_btn.pressed.connect(_on_host_pressed)
	card_v.add_child(host_btn)

	_join_btn = Button.new()
	_join_btn.text = "JOIN NEARBY ROOM  (SCANNING...)"
	_join_btn.custom_minimum_size.y = 58
	_join_btn.add_theme_font_size_override("font_size", 20)
	ThemeManager.style_accent_button(_join_btn, ThemeManager.BTN_BLUE, Color.WHITE)
	_join_btn.pressed.connect(func(): _rooms_modal.visible = true)
	card_v.add_child(_join_btn)

	var solo_btn := Button.new()
	solo_btn.text = "QUICK PLAY VS 3 BOTS"
	solo_btn.custom_minimum_size.y = 58
	solo_btn.add_theme_font_size_override("font_size", 22)
	ThemeManager.style_accent_button(solo_btn, ThemeManager.BTN_ORANGE, Color.WHITE)
	solo_btn.pressed.connect(_on_quick_solo_pressed)
	card_v.add_child(solo_btn)

	_status_label = Label.new()
	_status_label.text = ""
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeManager.style_comic_label(_status_label, 14, ThemeManager.BTN_RED, 0)
	card_v.add_child(_status_label)

	# --- OVERLAY MODALS ---
	_build_profile_modal()
	_build_rooms_modal()


func _build_profile_modal() -> void:
	_profile_modal = ColorRect.new()
	_profile_modal.visible = false
	_profile_modal.color = Color(0.05, 0.09, 0.2, 0.62)
	_profile_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_profile_modal)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_profile_modal.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(520, 0)
	box.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 24, 4, 22, 8))
	center.add_child(box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	box.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var title := ThemeManager.make_pill_header("PLAYER PROFILE", ThemeManager.BTN_BLUE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(46, 44)
	ThemeManager.style_accent_button(close_btn, ThemeManager.BTN_RED, Color.WHITE)
	close_btn.pressed.connect(func(): _profile_modal.visible = false)
	hdr.add_child(close_btn)

	var name_lbl := Label.new()
	name_lbl.text = "Your Nickname"
	ThemeManager.style_comic_label(name_lbl, 15, ThemeManager.TEXT_MUTED, 0)
	v.add_child(name_lbl)

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Enter nickname..."
	_name_input.text = NetworkManager.local_player_name
	_name_input.max_length = 16
	_name_input.text_changed.connect(_on_name_changed)
	v.add_child(_name_input)

	var room_lbl := Label.new()
	room_lbl.text = "Optional LAN Room Name"
	ThemeManager.style_comic_label(room_lbl, 15, ThemeManager.TEXT_MUTED, 0)
	v.add_child(room_lbl)

	_room_input = LineEdit.new()
	_room_input.placeholder_text = "e.g. Living Room Table"
	_room_input.max_length = 24
	v.add_child(_room_input)

	var col_lbl := Label.new()
	col_lbl.text = "Avatar Color"
	ThemeManager.style_comic_label(col_lbl, 15, ThemeManager.TEXT_MUTED, 0)
	v.add_child(col_lbl)

	var color_row := HBoxContainer.new()
	color_row.alignment = BoxContainer.ALIGNMENT_CENTER
	color_row.add_theme_constant_override("separation", 10)
	v.add_child(color_row)

	for hex in ThemeManager.AVATAR_COLORS:
		var cbtn := Button.new()
		cbtn.custom_minimum_size = Vector2(44, 44)
		cbtn.pressed.connect(_on_pick_color.bind(hex))
		color_row.add_child(cbtn)
		_color_buttons.append({"btn": cbtn, "hex": hex})
	_refresh_color_swatches()

	var save_btn := Button.new()
	save_btn.text = "SAVE PROFILE ✓"
	save_btn.custom_minimum_size.y = 50
	ThemeManager.style_accent_button(save_btn, ThemeManager.BTN_GREEN, Color.WHITE)
	save_btn.pressed.connect(func():
		_apply_profile()
		_profile_modal.visible = false
	)
	v.add_child(save_btn)


func _build_rooms_modal() -> void:
	_rooms_modal = ColorRect.new()
	_rooms_modal.visible = false
	_rooms_modal.color = Color(0.05, 0.09, 0.2, 0.62)
	_rooms_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_rooms_modal)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rooms_modal.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(600, 420)
	box.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 24, 4, 22, 8))
	center.add_child(box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	box.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var title := ThemeManager.make_pill_header("JOIN NEARBY LAN ROOM", ThemeManager.BTN_BLUE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(46, 44)
	ThemeManager.style_accent_button(close_btn, ThemeManager.BTN_RED, Color.WHITE)
	close_btn.pressed.connect(func(): _rooms_modal.visible = false)
	hdr.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	_rooms_list = VBoxContainer.new()
	_rooms_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rooms_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_rooms_list)
	_on_rooms_updated([])

	var manual_lbl := Label.new()
	manual_lbl.text = "Or Connect Directly by Host IP (Same Wi-Fi / Hotspot)"
	ThemeManager.style_comic_label(manual_lbl, 14, ThemeManager.TEXT_MUTED, 0)
	v.add_child(manual_lbl)

	var manual_row := HBoxContainer.new()
	manual_row.add_theme_constant_override("separation", 10)
	v.add_child(manual_row)

	_ip_input = LineEdit.new()
	_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_input.placeholder_text = "e.g. 192.168.1.42"
	manual_row.add_child(_ip_input)

	var join_ip_btn := Button.new()
	join_ip_btn.text = "JOIN IP"
	join_ip_btn.custom_minimum_size = Vector2(120, 48)
	ThemeManager.style_accent_button(join_ip_btn, ThemeManager.BTN_GREEN, Color.WHITE)
	join_ip_btn.pressed.connect(_on_manual_join_pressed)
	manual_row.add_child(join_ip_btn)


func _on_name_changed(t: String) -> void:
	var shown := t.strip_edges()
	var display := shown if not shown.is_empty() else "Player"
	_profile_name_lbl.text = "%s ✎" % display.to_upper()
	_profile_avatar.configure({
		"name": display,
		"color": _selected_color,
		"diameter": 46.0,
	})


func _on_tap_hero_card(idx: int) -> void:
	_popped_card_idx = -1 if _popped_card_idx == idx else idx
	var hc: Dictionary = HERO_CARDS[idx]
	_bg.set_accent_tint(Color(hc["accent"]))
	_tip_label.text = "%s: %s" % [hc["title"], hc["tip"]]
	var node: Control = _hero_card_nodes[idx]
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector2(1.14, 1.14), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "scale", Vector2.ONE, 0.14)


func _rebuild_preset_chips() -> void:
	for c in _preset_grid.get_children():
		c.queue_free()
	for p in UnoSettings.PRESETS:
		var pid: String = p["id"]
		var is_sel := pid == _selected_preset_id
		var col := Color(p["color"])
		var btn := Button.new()
		var short_name: String = str(SHORT_PRESET_NAMES.get(pid, p["name"]))
		btn.text = ("★ " + short_name) if is_sel else short_name
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y = 46
		btn.add_theme_font_size_override("font_size", 17)
		ThemeManager.style_accent_button(btn, col, Color.WHITE)
		if is_sel:
			btn.add_theme_stylebox_override("normal", ThemeManager.make_button_box(col.lightened(0.08), ThemeManager.BTN_YELLOW, 16, 4, 5))
		else:
			btn.modulate = Color(1, 1, 1, 0.88)
		btn.pressed.connect(func():
			_selected_preset_id = pid
			NetworkManager.game_settings = UnoSettings.get_preset_rules(pid)
			_bg.set_accent_tint(col)
			_tip_label.text = "%s — %s" % [p["name"], p["desc"]]
			_rebuild_preset_chips()
		)
		_preset_grid.add_child(btn)


func _cycle_menu_theme() -> void:
	var order := ["cartoon", "sunset", "night"]
	var idx := order.find(NetworkManager.menu_style_id)
	NetworkManager.menu_style_id = order[(idx + 1) % order.size()]
	_apply_menu_theme()


func _apply_menu_theme() -> void:
	var mode := NetworkManager.menu_style_id
	if not ["cartoon", "sunset", "night"].has(mode):
		mode = "cartoon"
		NetworkManager.menu_style_id = mode
	_bg.set_mode(mode)
	var labels := {"cartoon": "☀ DAY SKY", "sunset": "🌅 SUNSET", "night": "🌙 ARCADE"}
	var cols := {"cartoon": ThemeManager.BTN_YELLOW, "sunset": ThemeManager.BTN_ORANGE, "night": ThemeManager.BTN_PURPLE}
	_theme_btn.text = str(labels.get(mode, "☀ DAY SKY"))
	ThemeManager.style_accent_button(_theme_btn, cols.get(mode, ThemeManager.BTN_YELLOW), ThemeManager.INK_DARK if mode == "cartoon" else Color.WHITE)


func _on_pick_color(hex: String) -> void:
	_selected_color = hex
	_refresh_color_swatches()
	_on_name_changed(_name_input.text)


func _refresh_color_swatches() -> void:
	for item in _color_buttons:
		var btn: Button = item["btn"]
		var hex: String = item["hex"]
		var col := Color(hex)
		var border := ThemeManager.BTN_YELLOW if hex == _selected_color else ThemeManager.INK_DARK
		btn.add_theme_stylebox_override("normal", ThemeManager.make_button_box(col, border, 22, 3, 3))
		btn.add_theme_stylebox_override("hover", ThemeManager.make_button_box(col.lightened(0.1), border, 22, 3, 3))
		btn.add_theme_stylebox_override("pressed", ThemeManager.make_button_box(col, ThemeManager.BTN_YELLOW, 22, 3, 2))
		btn.text = "✓" if hex == _selected_color else ""
		btn.add_theme_color_override("font_color", Color.WHITE)


func _apply_profile() -> void:
	NetworkManager.set_local_profile(_name_input.text, _selected_color)
	NetworkManager.game_settings = UnoSettings.get_preset_rules(_selected_preset_id)


func _on_host_pressed() -> void:
	_apply_profile()
	_status_label.text = "Creating UNO! Party LAN room..."
	LanDiscovery.stop_listening()
	NetworkManager.host_room(_room_input.text)


func _on_quick_solo_pressed() -> void:
	_apply_profile()
	_status_label.text = "Dealing 4-Player UNO! Party vs 3 Bots..."
	LanDiscovery.stop_listening()
	NetworkManager.start_quick_solo(_selected_preset_id, 3)


func _on_manual_join_pressed() -> void:
	_apply_profile()
	var ip := _ip_input.text.strip_edges()
	_rooms_modal.visible = false
	_status_label.text = "Connecting to %s..." % ip
	NetworkManager.join_room(ip)


func _on_join_discovered(ip: String, port: int) -> void:
	_apply_profile()
	_rooms_modal.visible = false
	_status_label.text = "Joining UNO! Party room at %s..." % ip
	NetworkManager.join_room(ip, port)


func _on_rooms_updated(rooms: Array) -> void:
	_discovered_count = rooms.size()
	if _join_btn != null:
		if _discovered_count > 0:
			_join_btn.text = "JOIN NEARBY ROOM  (%d FOUND!)" % _discovered_count
		else:
			_join_btn.text = "JOIN NEARBY ROOM  (DIRECT IP)"

	if _rooms_list == null:
		return
	for c in _rooms_list.get_children():
		c.queue_free()

	if rooms.is_empty():
		var empty_panel := PanelContainer.new()
		empty_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.CREAM_SLOT, ThemeManager.CREAM_BORDER, 14, 2, 14))
		var empty_lbl := Label.new()
		empty_lbl.text = "No LAN rooms found yet.\nMake sure everyone is on the same Wi-Fi or phone hotspot, or enter a Host IP below."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ThemeManager.style_comic_label(empty_lbl, 14, ThemeManager.TEXT_MUTED, 0)
		empty_panel.add_child(empty_lbl)
		_rooms_list.add_child(empty_panel)
		return

	for room in rooms:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.CREAM_SLOT, ThemeManager.INK_DARK, 16, 3, 12))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var r_name := Label.new()
		r_name.text = str(room.get("room_name", "UNO! Party Table"))
		ThemeManager.style_comic_label(r_name, 17, ThemeManager.INK_DARK, 0)
		info.add_child(r_name)

		var r_meta := Label.new()
		r_meta.text = "%s • %d/%d players • %s" % [
			str(room.get("ip", "")),
			int(room.get("players", 1)),
			int(room.get("max_players", 8)),
			str(room.get("preset_name", "Classic UNO!")),
		]
		ThemeManager.style_comic_label(r_meta, 13, ThemeManager.TEXT_MUTED, 0)
		info.add_child(r_meta)

		var btn := Button.new()
		btn.text = "IN GAME" if bool(room.get("in_game", false)) else "JOIN"
		btn.disabled = bool(room.get("in_game", false))
		btn.custom_minimum_size = Vector2(104, 44)
		ThemeManager.style_accent_button(btn, ThemeManager.BTN_GREEN, Color.WHITE)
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
