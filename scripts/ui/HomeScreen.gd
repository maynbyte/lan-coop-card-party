extends Control
## Cartoony 125%-Zoomed 16:9 Landscape Main Menu for UNO! Party:
## - Tuned cleanly for 1024x576 logical viewport (125% zoomed mobile scale)
## - Two-column EDIT PROFILE modal with live avatar preview, 6 selectable cartoon characters,
##   ring color picker, nickname input, room name field, and 1-tap Randomize button.

signal navigate_to_lobby()

const HERO_CARDS := [
	{"color": "Wild", "value": "WILD4", "title": "WILD +4", "accent": "#EF3030", "tip": "Stack +4 on +2 in Chaos Stack & No Mercy modes!"},
	{"color": "Blue", "value": "REVERSE", "title": "REVERSE", "accent": "#1A85EB", "tip": "Flip turn direction around the 4-player island table!"},
	{"color": "Yellow", "value": "7", "title": "LUCKY 7", "accent": "#F8BC16", "tip": "Play a 7 in 7-0 Swap to steal any player's hand!"},
	{"color": "Green", "value": "DRAW2", "title": "DRAW +2", "accent": "#32B84A", "tip": "Chain +2 cards together to build huge draw stacks!"},
]

const PROFILE_SWATCHES := [
	"#2398F2",
	"#FFD43B",
	"#F03E3E",
	"#36C94E",
	"#8B5CF6",
	"#FF6B9D",
]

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

var _host_btn: Button
var _join_btn: Button
var _live_rooms_badge: PanelContainer
var _live_rooms_badge_lbl: Label
var _status_label: Label

# Upgraded Profile Modal & Rooms Modal
var _profile_modal: ColorRect
var _settings_modal: SettingsModal
var _preview_avatar: CartoonAvatar
var _preview_name_lbl: Label
var _avatar_pick_widgets: Array = []
var _rooms_modal: ColorRect
var _name_input: LineEdit
var _room_input: LineEdit
var _ip_input: LineEdit
var _rooms_list: VBoxContainer
var _color_buttons: Array = []

var _selected_preset_id: String = "classic"
var _selected_color: String = PROFILE_SWATCHES[5]
var _selected_avatar_id: int = 0
var _discovered_count: int = 0


func _ready() -> void:
	ThemeManager.apply_to_root(self)
	_selected_color = NetworkManager.local_avatar_color
	_selected_avatar_id = NetworkManager.local_avatar_id
	_selected_preset_id = str(NetworkManager.game_settings.get("preset_id", "classic"))
	if _selected_preset_id == "custom":
		_selected_preset_id = "classic"
	_build_ui()
	_apply_menu_theme()
	if not NetworkManager.last_disconnect_reason.is_empty():
		_status_label.text = NetworkManager.last_disconnect_reason
		NetworkManager.last_disconnect_reason = ""
	LanDiscovery.rooms_updated.connect(_on_rooms_updated)
	NetworkManager.connection_succeeded.connect(_on_connection_succeeded)
	NetworkManager.connection_failed.connect(_on_connection_failed)
	PlayerSettings.settings_changed.connect(_apply_menu_theme)
	LanDiscovery.start_listening()


func _exit_tree() -> void:
	if LanDiscovery.rooms_updated.is_connected(_on_rooms_updated):
		LanDiscovery.rooms_updated.disconnect(_on_rooms_updated)
	if NetworkManager.connection_succeeded.is_connected(_on_connection_succeeded):
		NetworkManager.connection_succeeded.disconnect(_on_connection_succeeded)
	if NetworkManager.connection_failed.is_connected(_on_connection_failed):
		NetworkManager.connection_failed.disconnect(_on_connection_failed)
	if PlayerSettings.settings_changed.is_connected(_apply_menu_theme):
		PlayerSettings.settings_changed.disconnect(_apply_menu_theme)
	LanDiscovery.stop_listening()


func _process(delta: float) -> void:
	_anim_time += delta
	for i in range(_hero_card_nodes.size()):
		var node: Control = _hero_card_nodes[i]
		if not is_instance_valid(node):
			continue
		var bob := sin(_anim_time * 2.3 + float(i) * 0.85) * 4.0
		var target_y: float = float(_hero_base_y[i]) + bob + (-16.0 if i == _popped_card_idx else 0.0)
		node.position.y = lerpf(node.position.y, target_y, minf(1.0, delta * 10.0))


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_bg = CartoonBackground.new()
	_bg.style_mode = PlayerSettings.menu_theme
	add_child(_bg)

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
	outer.add_theme_constant_override("separation", 8)
	margin.add_child(outer)

	# --- TOP HUD BAR ---
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	outer.add_child(top_bar)

	# Left: Profile Pill Button
	var profile_pill := PanelContainer.new()
	var pp_box := ThemeManager.make_button_box(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 22, 3, 4)
	pp_box.content_margin_left = 7
	pp_box.content_margin_right = 14
	pp_box.content_margin_top = 3
	pp_box.content_margin_bottom = 5
	profile_pill.add_theme_stylebox_override("panel", pp_box)
	top_bar.add_child(profile_pill)

	var pp_row := HBoxContainer.new()
	pp_row.add_theme_constant_override("separation", 8)
	profile_pill.add_child(pp_row)

	_profile_avatar = CartoonAvatar.new()
	_profile_avatar.configure({
		"name": NetworkManager.local_player_name,
		"color": _selected_color,
		"avatar_id": _selected_avatar_id,
		"square_tile": true,
		"diameter": 44.0,
	})
	pp_row.add_child(_profile_avatar)

	var pp_text_col := VBoxContainer.new()
	pp_text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	pp_text_col.add_theme_constant_override("separation", 0)
	pp_row.add_child(pp_text_col)

	_profile_name_lbl = Label.new()
	_profile_name_lbl.text = "%s ✎" % NetworkManager.local_player_name.to_upper()
	ThemeManager.style_comic_label(_profile_name_lbl, 15, ThemeManager.INK_DARK, 0)
	pp_text_col.add_child(_profile_name_lbl)

	var tap_edit_lbl := Label.new()
	tap_edit_lbl.text = "Change Avatar & Name"
	ThemeManager.style_comic_label(tap_edit_lbl, 11, ThemeManager.TEXT_MUTED, 0)
	pp_text_col.add_child(tap_edit_lbl)

	var pp_click := Button.new()
	pp_click.flat = true
	pp_click.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pp_click.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus"]:
		pp_click.add_theme_stylebox_override(s, empty)
	AudioManager.set_button_cue(pp_click, "pop")
	pp_click.pressed.connect(_open_profile_modal)
	profile_pill.add_child(pp_click)

	# Center: LAN Ready Pill
	var sp_l := Control.new()
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sp_l)

	var lan_pill := PanelContainer.new()
	var lp_box := ThemeManager.make_button_box(ThemeManager.BTN_GREEN, ThemeManager.INK_DARK, 20, 3, 4)
	lp_box.content_margin_left = 16
	lp_box.content_margin_right = 16
	lp_box.content_margin_top = 6
	lp_box.content_margin_bottom = 8
	lan_pill.add_theme_stylebox_override("panel", lp_box)
	top_bar.add_child(lan_pill)

	var ips := LanDiscovery.get_local_ipv4_addresses()
	_lan_pill_lbl = Label.new()
	_lan_pill_lbl.text = "((•)) LAN READY • %s" % (ips[0] if not ips.is_empty() else "LOCALHOST")
	ThemeManager.style_comic_label(_lan_pill_lbl, 14, Color.WHITE, 4)
	lan_pill.add_child(_lan_pill_lbl)

	var sp_r := Control.new()
	sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sp_r)
	top_bar.add_child(SoundButton.new())

	# Right: Compact Glossy Square Theme Icon + Settings Gear Icon
	_theme_btn = Button.new()
	_theme_btn.custom_minimum_size = Vector2(46, 42)
	_theme_btn.add_theme_font_size_override("font_size", 20)
	_theme_btn.pressed.connect(_cycle_menu_theme)
	top_bar.add_child(_theme_btn)

	var gear_btn := Button.new()
	gear_btn.text = "⚙"
	gear_btn.custom_minimum_size = Vector2(46, 42)
	gear_btn.add_theme_font_size_override("font_size", 20)
	ThemeManager.style_accent_button(gear_btn, ThemeManager.BTN_BLUE, Color.WHITE)
	AudioManager.set_button_cue(gear_btn, "tab")
	gear_btn.pressed.connect(func(): _settings_modal.open_modal(false))
	top_bar.add_child(gear_btn)

	# --- MAIN TWO-COLUMN LANDSCAPE BODY ---
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	outer.add_child(body)

	# LEFT COLUMN: Flagship UNO! PARTY! Hero Logo + by MaynByte + Interactive 4-Card Fan
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 0.96
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 4)
	body.add_child(left_col)

	var logo_box := Control.new()
	logo_box.custom_minimum_size = Vector2(400, 174)
	logo_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left_col.add_child(logo_box)

	var uno_lbl := Label.new()
	uno_lbl.text = "UNO!"
	uno_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	uno_lbl.position = Vector2(10, 0)
	uno_lbl.size = Vector2(380, 96)
	uno_lbl.pivot_offset = Vector2(190, 48)
	uno_lbl.rotation_degrees = -6.0
	ThemeManager.style_comic_label(uno_lbl, 84, Color("#FFD93B"), 15)
	logo_box.add_child(uno_lbl)

	var party_pill := PanelContainer.new()
	party_pill.position = Vector2(92, 86)
	party_pill.size = Vector2(218, 52)
	party_pill.pivot_offset = Vector2(109, 26)
	party_pill.rotation_degrees = -4.5
	party_pill.add_theme_stylebox_override("panel", ThemeManager.make_button_box(ThemeManager.BTN_RED, ThemeManager.INK_DARK, 24, 4, 5))
	logo_box.add_child(party_pill)

	var party_lbl := Label.new()
	party_lbl.text = "PARTY!"
	party_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	party_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(party_lbl, 30, Color("#FFE45E"), 7)
	party_pill.add_child(party_lbl)

	var studio_lbl := Label.new()
	studio_lbl.text = "by MaynByte"
	studio_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	studio_lbl.position = Vector2(60, 144)
	studio_lbl.size = Vector2(280, 26)
	ThemeManager.style_comic_label(studio_lbl, 16, ThemeManager.INK_DARK, 0)
	logo_box.add_child(studio_lbl)

	# Interactive Animated 4-Card Hero Fan (+4, Reverse, 7, +2)
	var fan_stage := Control.new()
	fan_stage.custom_minimum_size = Vector2(396, 166)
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
			"min_size": Vector2(96, 136),
		})
		var base_x := 150.0 + (float(i) - mid) * 68.0
		var base_y := 16.0 + absf(float(i) - mid) * 9.0
		card.position = Vector2(base_x, base_y)
		card.pivot_offset = Vector2(48, 68)
		card.rotation_degrees = (float(i) - mid) * 10.5
		card.card_pressed.connect(func(_d: Dictionary): _on_tap_hero_card(i))
		fan_stage.add_child(card)
		_hero_card_nodes.append(card)
		_hero_base_y.append(base_y)

	# Subtle Interactive Speech Tip Pill
	var tip_panel := PanelContainer.new()
	var tip_sb := ThemeManager.make_panel_box(Color(1, 1, 1, 0.90), ThemeManager.INK_DARK, 16, 3, 6)
	tip_sb.content_margin_left = 14
	tip_sb.content_margin_right = 14
	tip_panel.add_theme_stylebox_override("panel", tip_sb)
	tip_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tip_panel.custom_minimum_size.x = 344
	left_col.add_child(tip_panel)

	_tip_label = Label.new()
	_tip_label.text = "TAP A CARD ABOVE • PLAY OFFLINE ON WI-FI!"
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeManager.style_comic_label(_tip_label, 12, ThemeManager.INK_DARK, 0)
	tip_panel.add_child(_tip_label)

	# RIGHT COLUMN: Spacious Glossy Cream Two-Card Play Hub (NO Quick Play vs 3 Bots!)
	var right_wrap := CenterContainer.new()
	right_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_wrap.size_flags_stretch_ratio = 1.04
	body.add_child(right_wrap)

	var card_panel := PanelContainer.new()
	card_panel.custom_minimum_size = Vector2(458, 392)
	card_panel.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 28, 5, 22, 8))
	right_wrap.add_child(card_panel)

	var card_v := VBoxContainer.new()
	card_v.alignment = BoxContainer.ALIGNMENT_CENTER
	card_v.add_theme_constant_override("separation", 18)
	card_panel.add_child(card_v)

	# BIG ACTION CARD 1: HOST A TABLE (+ floating "6 MODES" corner badge)
	var host_wrap := Control.new()
	host_wrap.custom_minimum_size = Vector2(404, 120)
	card_v.add_child(host_wrap)

	_host_btn = Button.new()
	_host_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_host_btn.offset_top = 8
	ThemeManager.style_accent_button(_host_btn, ThemeManager.BTN_GREEN, Color.WHITE)
	_host_btn.pressed.connect(_on_host_pressed)
	host_wrap.add_child(_host_btn)

	var host_txt := VBoxContainer.new()
	host_txt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host_txt.alignment = BoxContainer.ALIGNMENT_CENTER
	host_txt.add_theme_constant_override("separation", 2)
	_host_btn.add_child(host_txt)

	var host_title := Label.new()
	host_title.text = "HOST A TABLE"
	host_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ThemeManager.style_comic_label(host_title, 34, Color.WHITE, 7)
	host_txt.add_child(host_title)

	var host_sub := Label.new()
	host_sub.text = "Create LAN room • Pick Modes, Rules & Bots"
	host_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ThemeManager.style_comic_label(host_sub, 13, Color(1, 1, 1, 0.95), 3)
	host_txt.add_child(host_sub)

	var modes_badge := PanelContainer.new()
	modes_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modes_badge.position = Vector2(288, -4)
	modes_badge.custom_minimum_size = Vector2(106, 30)
	var mb_sb := ThemeManager.make_button_box(ThemeManager.BTN_ORANGE, ThemeManager.BTN_YELLOW, 15, 3, 3)
	mb_sb.content_margin_left = 10
	mb_sb.content_margin_right = 10
	modes_badge.add_theme_stylebox_override("panel", mb_sb)
	host_wrap.add_child(modes_badge)

	var mb_lbl := Label.new()
	mb_lbl.text = "6 MODES"
	mb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mb_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(mb_lbl, 13, Color.WHITE, 4)
	modes_badge.add_child(mb_lbl)

	# BIG ACTION CARD 2: JOIN A TABLE (+ floating live rooms corner badge)
	var join_wrap := Control.new()
	join_wrap.custom_minimum_size = Vector2(404, 120)
	card_v.add_child(join_wrap)

	_join_btn = Button.new()
	_join_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_join_btn.offset_top = 8
	ThemeManager.style_accent_button(_join_btn, ThemeManager.BTN_BLUE, Color.WHITE)
	_join_btn.pressed.connect(func(): _rooms_modal.visible = true)
	join_wrap.add_child(_join_btn)

	var join_txt := VBoxContainer.new()
	join_txt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	join_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	join_txt.alignment = BoxContainer.ALIGNMENT_CENTER
	join_txt.add_theme_constant_override("separation", 2)
	_join_btn.add_child(join_txt)

	var join_title := Label.new()
	join_title.text = "JOIN A TABLE"
	join_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	join_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ThemeManager.style_comic_label(join_title, 34, Color.WHITE, 7)
	join_txt.add_child(join_title)

	var join_sub := Label.new()
	join_sub.text = "Connect to nearby Wi-Fi room"
	join_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	join_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ThemeManager.style_comic_label(join_sub, 13, Color(1, 1, 1, 0.95), 3)
	join_txt.add_child(join_sub)

	_live_rooms_badge = PanelContainer.new()
	_live_rooms_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live_rooms_badge.position = Vector2(288, -4)
	_live_rooms_badge.custom_minimum_size = Vector2(106, 30)
	var lrb_sb := ThemeManager.make_button_box(ThemeManager.BTN_ORANGE, ThemeManager.INK_DARK, 15, 3, 3)
	lrb_sb.content_margin_left = 10
	lrb_sb.content_margin_right = 10
	_live_rooms_badge.add_theme_stylebox_override("panel", lrb_sb)
	join_wrap.add_child(_live_rooms_badge)

	_live_rooms_badge_lbl = Label.new()
	_live_rooms_badge_lbl.text = "SCANNING"
	_live_rooms_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_live_rooms_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(_live_rooms_badge_lbl, 13, Color.WHITE, 4)
	_live_rooms_badge.add_child(_live_rooms_badge_lbl)

	# COMPACT BOTTOM STRIP: Nearby Tables / Enter IP
	var nearby_center := CenterContainer.new()
	card_v.add_child(nearby_center)

	var nearby_btn := Button.new()
	nearby_btn.text = "🔍  Nearby Tables / Enter IP  ›"
	nearby_btn.custom_minimum_size = Vector2(304, 42)
	nearby_btn.add_theme_font_size_override("font_size", 15)
	ThemeManager.style_outline_button(nearby_btn, ThemeManager.CREAM_BORDER)
	nearby_btn.pressed.connect(func(): _rooms_modal.visible = true)
	nearby_center.add_child(nearby_btn)

	_status_label = Label.new()
	_status_label.text = ""
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeManager.style_comic_label(_status_label, 13, ThemeManager.BTN_RED, 0)
	card_v.add_child(_status_label)

	# --- OVERLAY MODALS ---
	_build_profile_modal()
	_build_rooms_modal()
	_settings_modal = SettingsModal.new()
	add_child(_settings_modal)


func _build_profile_modal() -> void:
	_profile_modal = ColorRect.new()
	_profile_modal.visible = false
	_profile_modal.color = Color(0.05, 0.09, 0.2, 0.65)
	_profile_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_profile_modal)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_profile_modal.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(760, 444)
	box.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.BTN_YELLOW, 24, 5, 18, 8))
	center.add_child(box)

	var outer_v := VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", 12)
	box.add_child(outer_v)

	# Header Row: ★ EDIT PROFILE ★ + Close X
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	outer_v.add_child(hdr)

	var sp_h := Control.new()
	sp_h.custom_minimum_size.x = 42
	hdr.add_child(sp_h)

	var title_wrap := CenterContainer.new()
	title_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_wrap)
	title_wrap.add_child(ThemeManager.make_pill_header("★ EDIT PROFILE ★", ThemeManager.BTN_BLUE))

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(42, 40)
	ThemeManager.style_accent_button(close_btn, ThemeManager.BTN_RED, Color.WHITE)
	close_btn.pressed.connect(func(): _profile_modal.visible = false)
	hdr.add_child(close_btn)

	# Two-Column Profile Editor Body
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 18)
	outer_v.add_child(cols)

	# LEFT COLUMN: Live Preview Card + Nameplate + Randomize
	var preview_card := PanelContainer.new()
	preview_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_card.size_flags_stretch_ratio = 0.78
	preview_card.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.CREAM_SLOT, ThemeManager.CREAM_BORDER, 18, 2, 14))
	cols.add_child(preview_card)

	var pv := VBoxContainer.new()
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_theme_constant_override("separation", 10)
	preview_card.add_child(pv)

	var pv_hdr := Label.new()
	pv_hdr.text = "LIVE PREVIEW"
	pv_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(pv_hdr, 14, ThemeManager.BTN_ORANGE, 3)
	pv.add_child(pv_hdr)

	var av_center := CenterContainer.new()
	pv.add_child(av_center)
	_preview_avatar = CartoonAvatar.new()
	_preview_avatar.configure({
		"name": NetworkManager.local_player_name,
		"color": _selected_color,
		"avatar_id": _selected_avatar_id,
		"is_turn": true,
		"diameter": 134.0,
	})
	av_center.add_child(_preview_avatar)

	var np_panel := PanelContainer.new()
	np_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(Color.WHITE, ThemeManager.BTN_YELLOW, 14, 3, 6))
	pv.add_child(np_panel)

	_preview_name_lbl = Label.new()
	_preview_name_lbl.text = NetworkManager.local_player_name.to_upper()
	_preview_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(_preview_name_lbl, 20, ThemeManager.INK_DARK, 0)
	np_panel.add_child(_preview_name_lbl)

	var rand_btn := Button.new()
	rand_btn.text = "🎲 RANDOMIZE"
	rand_btn.custom_minimum_size.y = 42
	rand_btn.add_theme_font_size_override("font_size", 15)
	ThemeManager.style_accent_button(rand_btn, ThemeManager.BTN_PURPLE, Color.WHITE)
	AudioManager.set_button_cue(rand_btn, "randomize")
	rand_btn.pressed.connect(_on_randomize_profile)
	pv.add_child(rand_btn)

	# RIGHT COLUMN: Nickname + Choose Avatar Grid + Ring Color + Room Name + Save
	var form_v := VBoxContainer.new()
	form_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_v.size_flags_stretch_ratio = 1.22
	form_v.add_theme_constant_override("separation", 8)
	cols.add_child(form_v)

	var name_hdr := Label.new()
	name_hdr.text = "NICKNAME"
	ThemeManager.style_comic_label(name_hdr, 13, ThemeManager.BTN_ORANGE, 3)
	form_v.add_child(name_hdr)

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Enter your nickname..."
	_name_input.text = NetworkManager.local_player_name
	_name_input.max_length = 16
	_name_input.text_changed.connect(_on_name_changed)
	form_v.add_child(_name_input)

	var av_hdr := Label.new()
	av_hdr.text = "CHOOSE AVATAR"
	ThemeManager.style_comic_label(av_hdr, 13, ThemeManager.BTN_ORANGE, 3)
	form_v.add_child(av_hdr)

	var av_panel := PanelContainer.new()
	av_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.CREAM_SLOT, ThemeManager.CREAM_BORDER, 16, 2, 8))
	form_v.add_child(av_panel)

	var av_grid := GridContainer.new()
	av_grid.columns = 6
	av_grid.add_theme_constant_override("h_separation", 6)
	av_grid.add_theme_constant_override("v_separation", 6)
	av_panel.add_child(av_grid)

	_avatar_pick_widgets.clear()
	for i in range(CartoonAvatar.AVATAR_COUNT):
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(58, 58)
		av_grid.add_child(slot)

		var av_w := CartoonAvatar.new()
		av_w.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		av_w.configure({
			"name": CartoonAvatar.AVATAR_NAMES[i],
			"color": _selected_color,
			"avatar_id": i,
			"selected": i == _selected_avatar_id,
			"diameter": 56.0,
		})
		slot.add_child(av_w)

		var btn := Button.new()
		btn.flat = true
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty_sb := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, empty_sb)
		AudioManager.set_button_cue(btn, "avatar")
		btn.pressed.connect(_on_pick_avatar.bind(i))
		slot.add_child(btn)
		_avatar_pick_widgets.append(av_w)

	var col_hdr := Label.new()
	col_hdr.text = "RING COLOR"
	ThemeManager.style_comic_label(col_hdr, 13, ThemeManager.BTN_ORANGE, 3)
	form_v.add_child(col_hdr)

	var color_row := HBoxContainer.new()
	color_row.add_theme_constant_override("separation", 10)
	form_v.add_child(color_row)

	_color_buttons.clear()
	for hex in PROFILE_SWATCHES:
		var cbtn := Button.new()
		cbtn.custom_minimum_size = Vector2(40, 40)
		AudioManager.set_button_cue(cbtn, "swatch")
		cbtn.pressed.connect(_on_pick_color.bind(hex))
		color_row.add_child(cbtn)
		_color_buttons.append({"btn": cbtn, "hex": hex})
	_refresh_color_swatches()

	_room_input = LineEdit.new()
	_room_input.placeholder_text = "Optional Host Room Name (e.g. Living Room)"
	_room_input.max_length = 24
	form_v.add_child(_room_input)

	var save_btn := Button.new()
	save_btn.text = "SAVE PROFILE ✓"
	save_btn.custom_minimum_size.y = 48
	save_btn.add_theme_font_size_override("font_size", 18)
	ThemeManager.style_accent_button(save_btn, ThemeManager.BTN_GREEN, Color.WHITE)
	AudioManager.set_button_cue(save_btn, "confirm")
	save_btn.pressed.connect(func():
		_apply_profile()
		if NetworkManager.save_local_profile() != OK:
			_status_label.text = "Could not save profile. Changes apply only to this session."
		else:
			_status_label.text = ""
		_profile_modal.visible = false
	)
	form_v.add_child(save_btn)


func _build_rooms_modal() -> void:
	_rooms_modal = ColorRect.new()
	_rooms_modal.visible = false
	_rooms_modal.color = Color(0.05, 0.09, 0.2, 0.65)
	_rooms_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_rooms_modal)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rooms_modal.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(580, 380)
	box.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 22, 4, 18, 8))
	center.add_child(box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	box.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var title := ThemeManager.make_pill_header("JOIN NEARBY LAN ROOM", ThemeManager.BTN_BLUE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(42, 40)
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
	ThemeManager.style_comic_label(manual_lbl, 13, ThemeManager.TEXT_MUTED, 0)
	v.add_child(manual_lbl)

	var manual_row := HBoxContainer.new()
	manual_row.add_theme_constant_override("separation", 8)
	v.add_child(manual_row)

	_ip_input = LineEdit.new()
	_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_input.placeholder_text = "e.g. 192.168.1.42"
	manual_row.add_child(_ip_input)

	var join_ip_btn := Button.new()
	join_ip_btn.text = "JOIN IP"
	join_ip_btn.custom_minimum_size = Vector2(110, 44)
	ThemeManager.style_accent_button(join_ip_btn, ThemeManager.BTN_GREEN, Color.WHITE)
	join_ip_btn.pressed.connect(_on_manual_join_pressed)
	manual_row.add_child(join_ip_btn)


func _open_profile_modal() -> void:
	_refresh_profile_preview()
	_profile_modal.visible = true


func _on_name_changed(_t: String) -> void:
	_refresh_profile_preview()


func _on_pick_avatar(avatar_idx: int) -> void:
	_selected_avatar_id = avatar_idx
	_refresh_profile_preview()


func _on_pick_color(hex: String) -> void:
	_selected_color = hex
	_refresh_color_swatches()
	_refresh_profile_preview()


func _on_randomize_profile() -> void:
	_selected_avatar_id = randi() % CartoonAvatar.AVATAR_COUNT
	_selected_color = PROFILE_SWATCHES[randi() % PROFILE_SWATCHES.size()]
	_refresh_color_swatches()
	_refresh_profile_preview()


func _refresh_profile_preview() -> void:
	var shown := _name_input.text.strip_edges() if _name_input != null else NetworkManager.local_player_name
	var display := shown if not shown.is_empty() else "Player"
	_profile_name_lbl.text = "%s ✎" % display.to_upper()
	_profile_avatar.configure({
		"name": display,
		"color": _selected_color,
		"avatar_id": _selected_avatar_id,
		"diameter": 42.0,
	})
	if _preview_avatar != null:
		_preview_avatar.configure({
			"name": display,
			"color": _selected_color,
			"avatar_id": _selected_avatar_id,
			"is_turn": true,
			"diameter": 134.0,
		})
	if _preview_name_lbl != null:
		_preview_name_lbl.text = display.to_upper()
	for i in range(_avatar_pick_widgets.size()):
		var aw: CartoonAvatar = _avatar_pick_widgets[i]
		aw.configure({
			"name": CartoonAvatar.AVATAR_NAMES[i],
			"color": _selected_color,
			"avatar_id": i,
			"selected": i == _selected_avatar_id,
			"diameter": 56.0,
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


func _cycle_menu_theme() -> void:
	var order := ["cartoon", "sunset", "night"]
	var idx := order.find(PlayerSettings.menu_theme)
	var next_mode: String = order[(idx + 1) % order.size()]
	PlayerSettings.set_pref("menu_theme", next_mode)


func _apply_menu_theme() -> void:
	var mode := PlayerSettings.menu_theme
	if not ["cartoon", "sunset", "night"].has(mode):
		mode = "cartoon"
	NetworkManager.menu_style_id = mode
	_bg.set_mode(mode)
	var icons := {"cartoon": "☀", "sunset": "🌅", "night": "🌙"}
	var cols := {"cartoon": ThemeManager.BTN_ORANGE, "sunset": ThemeManager.BTN_RED, "night": ThemeManager.BTN_PURPLE}
	_theme_btn.text = str(icons.get(mode, "☀"))
	ThemeManager.style_accent_button(_theme_btn, cols.get(mode, ThemeManager.BTN_ORANGE), Color.WHITE)


func _refresh_color_swatches() -> void:
	for item in _color_buttons:
		var btn: Button = item["btn"]
		var hex: String = item["hex"]
		var col := Color(hex)
		var border := ThemeManager.BTN_YELLOW if hex == _selected_color else ThemeManager.INK_DARK
		btn.add_theme_stylebox_override("normal", ThemeManager.make_button_box(col, border, 20, 3, 3))
		btn.add_theme_stylebox_override("hover", ThemeManager.make_button_box(col.lightened(0.1), border, 20, 3, 3))
		btn.add_theme_stylebox_override("pressed", ThemeManager.make_button_box(col, ThemeManager.BTN_YELLOW, 20, 3, 2))
		btn.text = "✓" if hex == _selected_color else ""
		btn.add_theme_color_override("font_color", Color.WHITE)


func _apply_profile() -> void:
	NetworkManager.set_local_profile(_name_input.text, _selected_color, _selected_avatar_id)
	if NetworkManager.game_settings.is_empty():
		NetworkManager.game_settings = UnoSettings.get_preset_rules(_selected_preset_id)


func _on_host_pressed() -> void:
	_apply_profile()
	_status_label.text = "Creating UNO! Party LAN room..."
	LanDiscovery.stop_listening()
	NetworkManager.host_room(_room_input.text)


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
	if _live_rooms_badge != null and _live_rooms_badge_lbl != null:
		if _discovered_count > 0:
			_live_rooms_badge_lbl.text = "%d LIVE" % _discovered_count
			_live_rooms_badge.add_theme_stylebox_override("panel", ThemeManager.make_button_box(ThemeManager.BTN_GREEN, ThemeManager.INK_DARK, 14, 3, 3))
		else:
			_live_rooms_badge_lbl.text = "SCANNING"
			_live_rooms_badge.add_theme_stylebox_override("panel", ThemeManager.make_button_box(ThemeManager.BTN_ORANGE, ThemeManager.INK_DARK, 14, 3, 3))

	if _rooms_list == null:
		return
	for c in _rooms_list.get_children():
		c.queue_free()

	if rooms.is_empty():
		var empty_panel := PanelContainer.new()
		empty_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.CREAM_SLOT, ThemeManager.CREAM_BORDER, 14, 2, 12))
		var empty_lbl := Label.new()
		empty_lbl.text = "No LAN rooms found yet.\nMake sure everyone is on the same Wi-Fi or phone hotspot, or enter a Host IP below."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ThemeManager.style_comic_label(empty_lbl, 13, ThemeManager.TEXT_MUTED, 0)
		empty_panel.add_child(empty_lbl)
		_rooms_list.add_child(empty_panel)
		return

	for room in rooms:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.CREAM_SLOT, ThemeManager.INK_DARK, 16, 3, 10))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var r_name := Label.new()
		r_name.text = str(room.get("room_name", "UNO! Party Table"))
		ThemeManager.style_comic_label(r_name, 16, ThemeManager.INK_DARK, 0)
		info.add_child(r_name)

		var room_proto := int(room.get("protocol_version", 1))
		var proto_ok := (room_proto == NetworkManager.PROTOCOL_VERSION)
		var r_meta := Label.new()
		if proto_ok:
			r_meta.text = "%s • %d/%d players • %s" % [
				str(room.get("ip", "")),
				int(room.get("players", 1)),
				int(room.get("max_players", 8)),
				str(room.get("preset_name", "Classic UNO!")),
			]
		else:
			r_meta.text = "%s • Update required (host v%d vs yours v%d)" % [
				str(room.get("ip", "")),
				room_proto,
				NetworkManager.PROTOCOL_VERSION,
			]
		ThemeManager.style_comic_label(r_meta, 12, ThemeManager.TEXT_MUTED if proto_ok else ThemeManager.BTN_RED, 0)
		info.add_child(r_meta)

		var btn := Button.new()
		if not proto_ok:
			btn.text = "UPDATE"
			btn.disabled = true
		else:
			btn.text = "IN GAME" if bool(room.get("in_game", false)) else "JOIN"
			btn.disabled = bool(room.get("in_game", false))
		btn.custom_minimum_size = Vector2(96, 40)
		ThemeManager.style_accent_button(btn, ThemeManager.BTN_GREEN if proto_ok else ThemeManager.BTN_GRAY, Color.WHITE)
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
