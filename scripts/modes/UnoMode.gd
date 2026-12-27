class_name UnoMode
extends GameModeBase
## Interactive Host-Authoritative UNO! Engine supporting all customizable Host settings:
## - Classic UNO!, Chaos Stack, 7-0 Swap Madness, UNO! No Mercy, Speed Blitz, Team Co-Op (2v2)
## - Draw Stacking (Off / Same / Escalating +2/+4/+6/+10)
## - Draw 1 vs Draw Until Playable
## - 7 = Swap Hand with chosen player, 0 = Rotate ALL hands
## - Jump-In (play exact matching color+value out of turn!)
## - UNO! Callout + Catch (+2 Penalty)
## - No Mercy cards (+6, +10, Skip Everyone, Discard All of Color) & Mercy Elimination limit
## - Turn Shot Clock & Team Co-Op victory!

const COLORS := ["Red", "Blue", "Green", "Yellow"]
const COLOR_HEX := {
	"Red": "#E53935",
	"Blue": "#1E88E5",
	"Green": "#43A047",
	"Yellow": "#F9A825",
}
const DRAW_VALUES := {"DRAW2": 2, "WILD4": 4, "WILD6": 6, "WILD10": 10}

# Host Authoritative State
var _rules: Dictionary = {}
var _deck: Array = []
var _discard: Array = []
var _hands: Dictionary = {} # pid -> Array of {uid, color, value}
var _eliminated: Dictionary = {} # pid -> bool
var _uno_safe: Dictionary = {} # pid -> bool (called UNO! before being caught)
var _teams: Dictionary = {} # pid -> "A" | "B"
var _active_color: String = "Red"
var _direction: int = 1 # 1 = clockwise, -1 = counter-clockwise
var _turn_idx: int = 0
var _pending_draw: int = 0
var _pending_draw_tier: int = 0 # 2, 4, 6, 10
var _drew_this_turn: bool = false
var _turn_time_left: float = 0.0
var _timer_sync_accum: float = 0.0
var _log_line: String = "Match color or symbol to play!"
var _game_over: bool = false
var _winner_title: String = ""
var _winner_subtitle: String = ""
var _next_uid: int = 1
var _winner_pid: int = 0
# Keep this counter across restarts. Timer snapshots repeat the latest action.
var _sound_id := 0
var _sounds: Array = []

# Client Interactive Modal State
var _pending_wild_card_index: int = -1
var _pending_swap_card_index: int = -1

# UI Nodes (4-Player Landscape Cartoony Card Table)
var _table_bg: CartoonBackground
var _top_right_hud: HBoxContainer
var _dir_badge: PanelContainer
var _dir_lbl: Label
var _timer_badge: PanelContainer
var _timer_lbl: Label

var _seat_top_box: HBoxContainer
var _seat_left_box: VBoxContainer
var _seat_right_box: VBoxContainer

var _center_fx: TableCenterFx
var _stack_banner: PanelContainer
var _stack_lbl: Label
var _draw_card_view: UnoCardView
var _draw_arrow: DrawArrowPointer
var _draw_pill_btn: Button
var _discard_under_1: UnoCardView
var _discard_under_2: UnoCardView
var _discard_card_view: UnoCardView
var _color_orb: PanelContainer
var _color_lbl: Label
var _log_panel: PanelContainer
var _log_label: Label
var _pass_btn: Button
var _draw_hint_panel: PanelContainer
var _draw_hint_lbl: Label

var _hand_fan_stage: Control
var _local_banner: PanelContainer
var _local_avatar: CartoonAvatar
var _local_name_lbl: Label
var _uno_starburst_btn: CartoonStarburstButton

var _modal_backdrop: ColorRect
var _modal_panel: PanelContainer
var _modal_title: Label
var _modal_buttons: HFlowContainer
var _result_backdrop: ColorRect
var _result_mount: CenterContainer
var _cached_hand_cards: Array = []


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Full-bleed wooden-rimmed emerald felt card table
	_table_bg = CartoonBackground.new()
	_table_bg.style_mode = "table"
	add_child(_table_bg)

	# --- TOP-RIGHT FLOATING HUD (Direction + Shot Clock Timer) ---
	_top_right_hud = HBoxContainer.new()
	_top_right_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_right_hud.anchor_left = 1.0
	_top_right_hud.anchor_right = 1.0
	_top_right_hud.anchor_top = 0.0
	_top_right_hud.anchor_bottom = 0.0
	_top_right_hud.offset_left = -220
	_top_right_hud.offset_right = -16
	_top_right_hud.offset_top = 10
	_top_right_hud.offset_bottom = 48
	_top_right_hud.alignment = BoxContainer.ALIGNMENT_END
	_top_right_hud.add_theme_constant_override("separation", 6)
	add_child(_top_right_hud)

	_dir_badge = PanelContainer.new()
	_dir_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dir_badge.add_theme_stylebox_override("panel", ThemeManager.make_button_box(ThemeManager.BTN_BLUE, ThemeManager.INK_DARK, 14, 3, 4))
	_dir_lbl = Label.new()
	_dir_lbl.text = "↻ CW"
	ThemeManager.style_comic_label(_dir_lbl, 14, Color.WHITE, 4)
	_dir_badge.add_child(_dir_lbl)
	_top_right_hud.add_child(_dir_badge)

	_timer_badge = PanelContainer.new()
	_timer_badge.visible = false
	_timer_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_badge.add_theme_stylebox_override("panel", ThemeManager.make_button_box(ThemeManager.BTN_YELLOW, ThemeManager.INK_DARK, 16, 3, 4))
	_timer_lbl = Label.new()
	_timer_lbl.text = "⏱ 10s"
	ThemeManager.style_comic_label(_timer_lbl, 15, Color.WHITE, 4)
	_timer_badge.add_child(_timer_lbl)
	_top_right_hud.add_child(_timer_badge)

	# --- OPPONENT SEATS AROUND THE TABLE ---
	# Top Seat (across from player)
	_seat_top_box = HBoxContainer.new()
	_seat_top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seat_top_box.anchor_left = 0.25
	_seat_top_box.anchor_right = 0.75
	_seat_top_box.anchor_top = 0.01
	_seat_top_box.anchor_bottom = 0.27
	_seat_top_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_seat_top_box.add_theme_constant_override("separation", 20)
	add_child(_seat_top_box)

	# Left Seat
	_seat_left_box = VBoxContainer.new()
	_seat_left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seat_left_box.anchor_left = 0.015
	_seat_left_box.anchor_right = 0.26
	_seat_left_box.anchor_top = 0.14
	_seat_left_box.anchor_bottom = 0.72
	_seat_left_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_seat_left_box.add_theme_constant_override("separation", 10)
	add_child(_seat_left_box)

	# Right Seat
	_seat_right_box = VBoxContainer.new()
	_seat_right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seat_right_box.anchor_left = 0.74
	_seat_right_box.anchor_right = 0.985
	_seat_right_box.anchor_top = 0.14
	_seat_right_box.anchor_bottom = 0.72
	_seat_right_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_seat_right_box.add_theme_constant_override("separation", 10)
	add_child(_seat_right_box)

	# --- CENTER TABLE PLAY ZONE (Rotating Arrow Ring + Draw Deck + Discard Pile + Color Orb) ---
	var center_zone := Control.new()
	center_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_zone.anchor_left = 0.25
	center_zone.anchor_right = 0.75
	center_zone.anchor_top = 0.23
	center_zone.anchor_bottom = 0.67
	add_child(center_zone)

	_center_fx = TableCenterFx.new()
	_center_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_zone.add_child(_center_fx)

	var center_stack := VBoxContainer.new()
	center_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	center_stack.add_theme_constant_override("separation", 5)
	center_zone.add_child(center_stack)

	# Active Draw Stack Alert Pill
	var stack_wrap := CenterContainer.new()
	stack_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_stack.add_child(stack_wrap)
	_stack_banner = PanelContainer.new()
	_stack_banner.visible = false
	_stack_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack_banner.add_theme_stylebox_override("panel", ThemeManager.make_button_box(ThemeManager.BTN_RED, ThemeManager.BTN_YELLOW, 14, 3, 3))
	stack_wrap.add_child(_stack_banner)
	_stack_lbl = Label.new()
	_stack_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(_stack_lbl, 13, Color("#FFE066"), 4)
	_stack_banner.add_child(_stack_lbl)

	# Draw Pile + Discard Pile + Active Color Orb Row
	var piles_row := HBoxContainer.new()
	piles_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	piles_row.alignment = BoxContainer.ALIGNMENT_CENTER
	piles_row.add_theme_constant_override("separation", 18)
	center_stack.add_child(piles_row)

	# Draw Deck Column (Card Stack + Bouncing Pointing Arrow + DRAW Button)
	var draw_col := VBoxContainer.new()
	draw_col.alignment = BoxContainer.ALIGNMENT_CENTER
	draw_col.add_theme_constant_override("separation", 4)
	piles_row.add_child(draw_col)

	var draw_deck_anchor := Control.new()
	draw_deck_anchor.custom_minimum_size = Vector2(86, 122)
	draw_col.add_child(draw_deck_anchor)

	_draw_card_view = UnoCardView.new()
	_draw_card_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw_card_view.card_pressed.connect(func(_d: Dictionary): send_action({"type": "draw_card"}))
	draw_deck_anchor.add_child(_draw_card_view)

	# Bouncing golden pointing arrow anchored at top-left of Draw Deck, pointing straight at it!
	_draw_arrow = DrawArrowPointer.new()
	_draw_arrow.visible = false
	_draw_arrow.position = Vector2(-62, -48)
	_draw_arrow.size = Vector2(78, 78)
	_draw_arrow.z_index = 40
	draw_deck_anchor.add_child(_draw_arrow)

	_draw_pill_btn = Button.new()
	_draw_pill_btn.text = "DRAW"
	_draw_pill_btn.custom_minimum_size = Vector2(92, 32)
	_draw_pill_btn.add_theme_font_size_override("font_size", 13)
	ThemeManager.style_accent_button(_draw_pill_btn, ThemeManager.TABLE_WOOD_LIGHT, Color.WHITE)
	AudioManager.set_button_cue(_draw_pill_btn, "")
	_draw_pill_btn.pressed.connect(func(): send_action({"type": "draw_card"}))
	draw_col.add_child(_draw_pill_btn)

	# Discard Pile Stack (2 rotated under-cards + top active card)
	var discard_stage := Control.new()
	discard_stage.custom_minimum_size = Vector2(96, 134)
	discard_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	piles_row.add_child(discard_stage)

	_discard_under_1 = UnoCardView.new()
	_discard_under_1.configure({"mini_back": true, "min_size": Vector2(86, 122)})
	_discard_under_1.position = Vector2(3, 8)
	_discard_under_1.pivot_offset = Vector2(43, 61)
	_discard_under_1.rotation_degrees = -11.0
	discard_stage.add_child(_discard_under_1)

	_discard_under_2 = UnoCardView.new()
	_discard_under_2.configure({"mini_back": true, "min_size": Vector2(86, 122)})
	_discard_under_2.position = Vector2(6, 6)
	_discard_under_2.pivot_offset = Vector2(43, 61)
	_discard_under_2.rotation_degrees = 8.0
	discard_stage.add_child(_discard_under_2)

	_discard_card_view = UnoCardView.new()
	_discard_card_view.position = Vector2(5, 4)
	_discard_card_view.pivot_offset = Vector2(43, 61)
	_discard_card_view.rotation_degrees = 5.0
	discard_stage.add_child(_discard_card_view)

	# Active Color Glossy Orb
	var orb_wrap := CenterContainer.new()
	orb_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	piles_row.add_child(orb_wrap)

	_color_orb = PanelContainer.new()
	_color_orb.custom_minimum_size = Vector2(60, 60)
	_color_orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	orb_wrap.add_child(_color_orb)

	_color_lbl = Label.new()
	_color_lbl.text = "RED"
	_color_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_color_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(_color_lbl, 12, Color.WHITE, 4)
	_color_orb.add_child(_color_lbl)

	# Action Feed + Optional Pass Turn Pill
	var feed_row := HBoxContainer.new()
	feed_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feed_row.alignment = BoxContainer.ALIGNMENT_CENTER
	feed_row.add_theme_constant_override("separation", 8)
	center_stack.add_child(feed_row)

	_log_panel = PanelContainer.new()
	_log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lp_sb := ThemeManager.make_panel_box(Color(0.06, 0.14, 0.2, 0.58), Color(1, 1, 1, 0.25), 12, 2, 4)
	lp_sb.content_margin_left = 12
	lp_sb.content_margin_right = 12
	lp_sb.shadow_size = 0
	_log_panel.add_theme_stylebox_override("panel", lp_sb)
	feed_row.add_child(_log_panel)

	_log_label = Label.new()
	_log_label.text = "Match color or symbol to play!"
	_log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(_log_label, 13, Color.WHITE, 3)
	_log_panel.add_child(_log_label)

	_pass_btn = Button.new()
	_pass_btn.visible = false
	_pass_btn.text = "PASS TURN →"
	_pass_btn.custom_minimum_size = Vector2(116, 32)
	_pass_btn.add_theme_font_size_override("font_size", 13)
	ThemeManager.style_accent_button(_pass_btn, ThemeManager.BTN_YELLOW, ThemeManager.INK_DARK)
	_pass_btn.pressed.connect(func(): send_action({"type": "pass_turn"}))
	feed_row.add_child(_pass_btn)

	# Friendly Cream Hint Pill when player has NO playable cards
	var hint_wrap := CenterContainer.new()
	hint_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_wrap.anchor_left = 0.20
	hint_wrap.anchor_right = 0.80
	hint_wrap.anchor_top = 0.625
	hint_wrap.anchor_bottom = 0.695
	add_child(hint_wrap)

	_draw_hint_panel = PanelContainer.new()
	_draw_hint_panel.visible = false
	_draw_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dh_sb := ThemeManager.make_panel_box(ThemeManager.CREAM_CARD, ThemeManager.BTN_YELLOW, 14, 3, 5)
	dh_sb.content_margin_left = 16
	dh_sb.content_margin_right = 16
	_draw_hint_panel.add_theme_stylebox_override("panel", dh_sb)
	hint_wrap.add_child(_draw_hint_panel)

	_draw_hint_lbl = Label.new()
	_draw_hint_lbl.text = "NO MATCHING CARDS — TAP DECK TO DRAW!"
	_draw_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(_draw_hint_lbl, 13, ThemeManager.INK_DARK, 0)
	_draw_hint_panel.add_child(_draw_hint_lbl)

	# --- BOTTOM LOCAL PLAYER HAND FAN + TURN BANNER + STARBURST UNO! BUTTON ---
	_hand_fan_stage = Control.new()
	_hand_fan_stage.anchor_left = 0.06
	_hand_fan_stage.anchor_right = 0.85
	_hand_fan_stage.anchor_top = 0.66
	_hand_fan_stage.anchor_bottom = 0.96
	_hand_fan_stage.resized.connect(_layout_local_hand_fan)
	add_child(_hand_fan_stage)

	# Local Player Turn Pill anchored cleanly at bottom-center
	var bottom_pill_wrap := CenterContainer.new()
	bottom_pill_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_pill_wrap.anchor_left = 0.25
	bottom_pill_wrap.anchor_right = 0.75
	bottom_pill_wrap.anchor_top = 0.895
	bottom_pill_wrap.anchor_bottom = 0.992
	add_child(bottom_pill_wrap)

	_local_banner = PanelContainer.new()
	_local_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_pill_wrap.add_child(_local_banner)

	var lb_row := HBoxContainer.new()
	lb_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lb_row.add_theme_constant_override("separation", 8)
	_local_banner.add_child(lb_row)

	_local_avatar = CartoonAvatar.new()
	_local_avatar.configure({"name": "You", "color": "#FF6B9D", "diameter": 38.0})
	lb_row.add_child(_local_avatar)

	_local_name_lbl = Label.new()
	_local_name_lbl.text = "YOUR HAND"
	ThemeManager.style_comic_label(_local_name_lbl, 15, Color.WHITE, 4)
	lb_row.add_child(_local_name_lbl)

	# Bottom-Right Juicy Comic Starburst UNO! Shout Button
	_uno_starburst_btn = CartoonStarburstButton.new()
	_uno_starburst_btn.anchor_left = 1.0
	_uno_starburst_btn.anchor_right = 1.0
	_uno_starburst_btn.anchor_top = 1.0
	_uno_starburst_btn.anchor_bottom = 1.0
	_uno_starburst_btn.offset_left = -146
	_uno_starburst_btn.offset_right = -14
	_uno_starburst_btn.offset_top = -108
	_uno_starburst_btn.offset_bottom = -10
	_uno_starburst_btn.set_active(false)
	_uno_starburst_btn.pressed.connect(func(): send_action({"type": "call_uno"}))
	add_child(_uno_starburst_btn)

	# --- OVERLAY MODAL (Wild Color Picker OR 7-Swap Target Picker) ---
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.visible = false
	_modal_backdrop.color = Color(0.05, 0.09, 0.2, 0.58)
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_modal_backdrop)

	var m_center := CenterContainer.new()
	m_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.add_child(m_center)

	_modal_panel = PanelContainer.new()
	_modal_panel.custom_minimum_size = Vector2(460, 0)
	_modal_panel.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.BTN_YELLOW, 24, 5, 22, 8))
	m_center.add_child(_modal_panel)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 14)
	_modal_panel.add_child(mv)

	_modal_title = Label.new()
	_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(_modal_title, 22, ThemeManager.BTN_BLUE, 4)
	mv.add_child(_modal_title)

	_modal_buttons = HFlowContainer.new()
	_modal_buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	_modal_buttons.add_theme_constant_override("h_separation", 12)
	_modal_buttons.add_theme_constant_override("v_separation", 12)
	mv.add_child(_modal_buttons)

	# --- WINNER CELEBRATION OVERLAY ---
	_result_backdrop = ColorRect.new()
	_result_backdrop.visible = false
	_result_backdrop.color = Color(0.05, 0.09, 0.2, 0.62)
	_result_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_result_backdrop)

	_result_mount = CenterContainer.new()
	_result_mount.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_backdrop.add_child(_result_mount)


# --- Host Authoritative Game Logic ---

func host_start_game() -> void:
	_winner_pid = 0
	_mark_sound("shuffle")
	_rules = NetworkManager.game_settings.duplicate(true)
	if _rules.is_empty():
		_rules = UnoSettings.get_default()

	_deck.clear()
	_discard.clear()
	_hands.clear()
	_eliminated.clear()
	_uno_safe.clear()
	_teams.clear()
	_direction = 1
	_turn_idx = 0
	_pending_draw = 0
	_pending_draw_tier = 0
	_drew_this_turn = false
	_game_over = false
	_winner_title = ""
	_winner_subtitle = ""
	_next_uid = 1
	_pending_wild_card_index = -1
	_pending_swap_card_index = -1

	_build_deck()
	var hand_size := int(_rules.get("hand_size", 7))
	for i in range(ordered_player_ids.size()):
		var pid: int = ordered_player_ids[i]
		_hands[pid] = _draw_from_deck(hand_size)
		_eliminated[pid] = false
		_uno_safe[pid] = false
		_teams[pid] = "A" if (i % 2) == 0 else "B"

	# Start discard with a clean colored number card
	var starter := _pop_starter_card()
	_discard.append(starter)
	_active_color = str(starter["color"])
	_reset_turn_timer()
	_log_line = "UNO! Dealt %d cards each. %s goes first!" % [hand_size, get_player_name(_current_pid())]


func _build_deck() -> void:
	var no_mercy := bool(_rules.get("no_mercy_cards", false))
	for col in COLORS:
		_add_card(col, "0")
		for n in range(1, 10):
			_add_card(col, str(n))
			_add_card(col, str(n))
		for _k in range(2):
			_add_card(col, "SKIP")
			_add_card(col, "REVERSE")
			_add_card(col, "DRAW2")
			if no_mercy:
				_add_card(col, "SKIP_ALL")
				_add_card(col, "DISCARD_ALL")

	for _w in range(4):
		_add_card("Wild", "WILD")
		_add_card("Wild", "WILD4")
	if no_mercy:
		for _nm in range(2):
			_add_card("Wild", "WILD6")
			_add_card("Wild", "WILD10")
	_deck.shuffle()


func _add_card(color: String, value: String) -> void:
	_deck.append({"uid": _next_uid, "color": color, "value": value})
	_next_uid += 1


func _pop_starter_card() -> Dictionary:
	for i in range(_deck.size() - 1, -1, -1):
		var c: Dictionary = _deck[i]
		if str(c["color"]) != "Wild" and str(c["value"]).is_valid_int():
			_deck.remove_at(i)
			return c
	return _deck.pop_back()


func _draw_from_deck(count: int) -> Array:
	var drawn: Array = []
	for _i in range(count):
		if _deck.is_empty():
			if _discard.size() <= 1:
				break
			var top: Dictionary = _discard.pop_back()
			_deck.append_array(_discard)
			_discard.clear()
			_discard.append(top)
			_deck.shuffle()
		if not _deck.is_empty():
			drawn.append(_deck.pop_back())
	return drawn


func _top_card() -> Dictionary:
	return _discard[_discard.size() - 1] if not _discard.is_empty() else {"color": "Red", "value": "0"}


func _current_pid() -> int:
	if ordered_player_ids.is_empty():
		return 1
	return int(ordered_player_ids[_turn_idx % ordered_player_ids.size()])


func _active_player_ids() -> Array:
	var res: Array = []
	for pid in ordered_player_ids:
		if not bool(_eliminated.get(pid, false)):
			res.append(pid)
	return res


func _advance_turn(steps: int = 1) -> void:
	var total := ordered_player_ids.size()
	if total == 0:
		return
	var moved := 0
	var guard := 0
	while moved < steps and guard < total * 4:
		_turn_idx = (_turn_idx + _direction + total) % total
		if not bool(_eliminated.get(_current_pid(), false)):
			moved += 1
		guard += 1
	_drew_this_turn = false
	_reset_turn_timer()


func _reset_turn_timer() -> void:
	_turn_time_left = float(int(_rules.get("turn_timer", 0)))
	_timer_sync_accum = 0.0


func _can_play_card(pid: int, card: Dictionary) -> Dictionary:
	if _game_over or bool(_eliminated.get(pid, false)):
		return {"ok": false, "jump_in": false}

	var cur_pid := _current_pid()
	var top := _top_card()
	var val := str(card["value"])
	var col := str(card["color"])

	# Pending draw stack active -> only stackable draw cards on current player's turn
	if _pending_draw > 0:
		if pid != cur_pid:
			return {"ok": false, "jump_in": false}
		var stacking := str(_rules.get("stacking", "off"))
		if stacking == "off" or not DRAW_VALUES.has(val):
			return {"ok": false, "jump_in": false}
		var dv := int(DRAW_VALUES[val])
		if stacking == "same":
			return {"ok": dv == _pending_draw_tier, "jump_in": false}
		if stacking == "escalating":
			return {"ok": dv >= _pending_draw_tier, "jump_in": false}
		return {"ok": false, "jump_in": false}

	# Normal turn legality
	if pid == cur_pid:
		if col == "Wild":
			return {"ok": true, "jump_in": false}
		if col == _active_color or val == str(top["value"]):
			return {"ok": true, "jump_in": false}
		return {"ok": false, "jump_in": false}

	# Jump-In legality (exact match out of turn!)
	if bool(_rules.get("jump_in", false)) and col != "Wild":
		if col == str(top["color"]) and val == str(top["value"]):
			return {"ok": true, "jump_in": true}

	return {"ok": false, "jump_in": false}


func host_tick(delta: float) -> void:
	if _game_over:
		return
	var limit := int(_rules.get("turn_timer", 0))
	if limit <= 0:
		return
	_turn_time_left = maxf(0.0, _turn_time_left - delta)
	if _turn_time_left <= 0.0:
		_mark_sound("draw")
		var cur := _current_pid()
		if _pending_draw > 0:
			_apply_take_pending_draw(cur, "Time up!")
		else:
			_hands[cur].append_array(_draw_from_deck(1))
			_uno_safe[cur] = false
			_log_line = "⏱ Time up! %s drew 1 card." % get_player_name(cur)
			_check_mercy_elimination(cur)
			if not _game_over:
				_advance_turn(1)
		sync_all_peers()
		return
	_timer_sync_accum += delta
	if _timer_sync_accum >= 0.5:
		_timer_sync_accum = 0.0
		sync_all_peers()


func host_bot_tick() -> void:
	if _game_over or ordered_player_ids.is_empty():
		return
	var cur := _current_pid()
	if not is_bot(cur):
		return

	var hand: Array = _hands.get(cur, [])
	# Bot calls UNO! 75% of the time when about to drop to 1 card
	if hand.size() == 2 and bool(_rules.get("uno_penalty", true)) and randf() < 0.75:
		_uno_safe[cur] = true

	for i in range(hand.size()):
		var card: Dictionary = hand[i]
		var check := _can_play_card(cur, card)
		if bool(check["ok"]):
			var chosen_color := _bot_pick_best_color(cur)
			var swap_target := _bot_pick_swap_target(cur)
			handle_action(cur, {
				"type": "play_card",
				"card_index": i,
				"chosen_color": chosen_color,
				"swap_target_pid": swap_target,
			})
			return

	if _drew_this_turn:
		handle_action(cur, {"type": "pass_turn"})
	else:
		handle_action(cur, {"type": "draw_card"})


func _bot_pick_best_color(pid: int) -> String:
	var counts := {"Red": 0, "Blue": 0, "Green": 0, "Yellow": 0}
	for c in _hands.get(pid, []):
		if counts.has(c["color"]):
			counts[c["color"]] += 1
	var best := "Red"
	var best_n := -1
	for col in COLORS:
		if int(counts[col]) > best_n:
			best_n = int(counts[col])
			best = col
	return best


func _bot_pick_swap_target(pid: int) -> int:
	var best_pid := pid
	var min_cards := 999
	for other in _active_player_ids():
		if other == pid:
			continue
		if bool(_rules.get("team_mode", false)) and _teams.get(other) == _teams.get(pid):
			continue
		var cnt: int = _hands[other].size()
		if cnt < min_cards:
			min_cards = cnt
			best_pid = other
	return best_pid


func handle_action(sender_id: int, action: Dictionary) -> void:
	var a_type := str(action.get("type", ""))
	if a_type == "restart" and sender_id == 1:
		host_start_game()
		sync_all_peers()
		return
	if _game_over or not _hands.has(sender_id) or bool(_eliminated.get(sender_id, false)):
		return

	var pname := get_player_name(sender_id)

	match a_type:
		"call_uno":
			if _hands[sender_id].size() <= 2:
				if not bool(_uno_safe.get(sender_id, false)):
					_mark_sound("call")
				_uno_safe[sender_id] = true
				_log_line = "🔥 %s shouted UNO!!" % pname
				NetworkManager.broadcast_toast("%s shouted UNO!!" % pname, "#FFD43B")
				sync_all_peers()

		"catch_uno":
			if not bool(_rules.get("uno_penalty", true)):
				return
			var target_pid := int(action.get("target_pid", 0))
			if target_pid == sender_id or not _hands.has(target_pid):
				return
			if _hands[target_pid].size() == 1 and not bool(_uno_safe.get(target_pid, false)):
				_mark_sound("impact")
				_hands[target_pid].append_array(_draw_from_deck(2))
				_uno_safe[target_pid] = false
				_log_line = "🚨 %s CAUGHT %s! +2 penalty cards!" % [pname, get_player_name(target_pid)]
				NetworkManager.broadcast_toast("%s caught %s! (+2)" % [pname, get_player_name(target_pid)], "#FF6B6B")
				_check_mercy_elimination(target_pid)
				sync_all_peers()

		"play_card":
			var idx := int(action.get("card_index", -1))
			var hand: Array = _hands[sender_id]
			if idx < 0 or idx >= hand.size():
				return
			var card: Dictionary = hand[idx]
			var check := _can_play_card(sender_id, card)
			if not bool(check["ok"]):
				return

			var was_jump := bool(check["jump_in"])
			if was_jump:
				var jumper_pos := ordered_player_ids.find(sender_id)
				if jumper_pos != -1:
					_turn_idx = jumper_pos
				NetworkManager.broadcast_toast("⚡ %s JUMPED IN!" % pname, "#FFD43B")

			_mark_sound("play")
			hand.remove_at(idx)
			_discard.append(card)
			var val := str(card["value"])
			var col := str(card["color"])

			if col == "Wild":
				var chosen := str(action.get("chosen_color", "Red"))
				_active_color = chosen if COLORS.has(chosen) else "Red"
			else:
				_active_color = col

			# Discard All of Color (No Mercy)
			if val == "DISCARD_ALL":
				var kept: Array = []
				var dumped := 0
				for rem in hand:
					if str(rem["color"]) == col:
						_discard.append(rem)
						dumped += 1
					else:
						kept.append(rem)
				_hands[sender_id] = kept
				_log_line = "%s played DISCARD ALL %s (dumped %d extra card(s))!" % [pname, col, dumped]
			else:
				_log_line = "%s %s %s %s!" % [pname, "JUMPED IN with" if was_jump else "played", _active_color if col == "Wild" else col, val]

			if is_bot(sender_id) and _hands[sender_id].size() == 1 and _uno_safe.get(sender_id, false):
				_sounds.append("call")

			# Update UNO! vulnerability
			if _hands[sender_id].size() > 1:
				_uno_safe[sender_id] = false

			# Check win immediately!
			if _hands[sender_id].is_empty():
				_declare_winner(sender_id)
				sync_all_peers()
				return

			# Apply card effects & advance turn
			_apply_card_effect_and_advance(sender_id, card, action)
			sync_all_peers()

		"draw_card":
			if sender_id != _current_pid():
				return
			if _pending_draw > 0:
				_mark_sound("draw")
				_apply_take_pending_draw(sender_id, "")
				sync_all_peers()
				return
			if _drew_this_turn:
				return

			_mark_sound("draw")
			var draw_mode := str(_rules.get("draw_mode", "draw_one"))
			if draw_mode == "draw_until":
				var drawn_count := 0
				var found_playable := false
				while drawn_count < 12:
					var pulled := _draw_from_deck(1)
					if pulled.is_empty():
						break
					_hands[sender_id].append(pulled[0])
					drawn_count += 1
					_uno_safe[sender_id] = false
					if bool(_can_play_card(sender_id, pulled[0])["ok"]):
						found_playable = true
						break
				_log_line = "%s drew %d card(s)%s." % [pname, drawn_count, " and found a match!" if found_playable else "."]
				_check_mercy_elimination(sender_id)
				if not _game_over:
					if found_playable:
						_drew_this_turn = true
					else:
						_advance_turn(1)
			else:
				var pulled := _draw_from_deck(1)
				if not pulled.is_empty():
					_hands[sender_id].append(pulled[0])
					_uno_safe[sender_id] = false
					_check_mercy_elimination(sender_id)
					if not _game_over:
						if bool(_can_play_card(sender_id, pulled[0])["ok"]):
							_drew_this_turn = true
							_log_line = "%s drew a playable card — play it or pass!" % pname
						else:
							_log_line = "%s drew 1 card." % pname
							_advance_turn(1)
				else:
					_advance_turn(1)
			sync_all_peers()

		"pass_turn":
			if sender_id != _current_pid() or not _drew_this_turn:
				return
			_log_line = "%s kept their card and passed." % pname
			_advance_turn(1)
			sync_all_peers()


func _apply_card_effect_and_advance(sender_id: int, card: Dictionary, action: Dictionary) -> void:
	var val := str(card["value"])
	var active_count := _active_player_ids().size()
	var stacking := str(_rules.get("stacking", "off"))

	# 7-0 Swap Rule!
	if bool(_rules.get("seven_zero", false)):
		if val == "0" and active_count >= 2:
			_sounds.append("reverse")
			_rotate_all_hands()
			_log_line = "🌀 0-ROTATE! Everyone passed their entire hand!"
			NetworkManager.broadcast_toast("0-ROTATE! All hands shifted!", "#43A047")
		elif val == "7" and active_count >= 2:
			var target_pid := int(action.get("swap_target_pid", 0))
			if target_pid != sender_id and _hands.has(target_pid) and not bool(_eliminated.get(target_pid, false)):
				_sounds.append("reverse")
				var tmp: Array = _hands[sender_id]
				_hands[sender_id] = _hands[target_pid]
				_hands[target_pid] = tmp
				_uno_safe[sender_id] = false
				_uno_safe[target_pid] = false
				_log_line = "🔀 7-SWAP! %s swapped hands with %s!" % [get_player_name(sender_id), get_player_name(target_pid)]
				NetworkManager.broadcast_toast("%s swapped hands with %s!" % [get_player_name(sender_id), get_player_name(target_pid)], "#43A047")

	if DRAW_VALUES.has(val):
		var dv := int(DRAW_VALUES[val])
		_sounds.append("impact" if dv == 2 else "heavy")
		if stacking == "off":
			_advance_turn(1)
			var victim := _current_pid()
			_hands[victim].append_array(_draw_from_deck(dv))
			_uno_safe[victim] = false
			_log_line = "💥 %s took +%d cards and was skipped!" % [get_player_name(victim), dv]
			_check_mercy_elimination(victim)
			if not _game_over:
				_advance_turn(1)
		else:
			_pending_draw += dv
			_pending_draw_tier = dv
			_log_line = "🔥 DRAW STACK IS +%d! Stack or take %d cards!" % [_pending_draw, _pending_draw]
			_advance_turn(1)
		return

	match val:
		"SKIP":
			_sounds.append("skip")
			_advance_turn(2)
		"SKIP_ALL":
			_sounds.append("skip")
			_drew_this_turn = false
			_reset_turn_timer()
			_log_line = "⚡ %s SKIPPED EVERYONE! Go again!" % get_player_name(sender_id)
		"REVERSE":
			_sounds.append("reverse")
			_direction *= -1
			if active_count == 2:
				_advance_turn(2)
			else:
				_advance_turn(1)
		_:
			if val == "WILD":
				_sounds.append("wild")
			elif val == "DISCARD_ALL":
				_sounds.append("shuffle")
			_advance_turn(1)


func _rotate_all_hands() -> void:
	var actives := _active_player_ids()
	if actives.size() < 2:
		return
	var snapshot: Array = []
	for pid in actives:
		snapshot.append(_hands[pid])
	for i in range(actives.size()):
		var src_idx := (i - _direction + actives.size()) % actives.size()
		_hands[actives[i]] = snapshot[src_idx]
		_uno_safe[actives[i]] = false


func _apply_take_pending_draw(victim_pid: int, prefix: String) -> void:
	var count := _pending_draw
	_pending_draw = 0
	_pending_draw_tier = 0
	_hands[victim_pid].append_array(_draw_from_deck(count))
	_uno_safe[victim_pid] = false
	_log_line = "%s%s took +%d cards!" % [(prefix + " ") if not prefix.is_empty() else "", get_player_name(victim_pid), count]
	_check_mercy_elimination(victim_pid)
	if not _game_over:
		_advance_turn(1)


func _check_mercy_elimination(pid: int) -> void:
	var limit := int(_rules.get("mercy_limit", 0))
	if limit <= 0:
		return
	if _hands[pid].size() >= limit:
		_eliminated[pid] = true
		_discard.append_array(_hands[pid])
		_hands[pid] = []
		_log_line = "☠ NO MERCY! %s hit %d cards and is ELIMINATED!" % [get_player_name(pid), limit]
		NetworkManager.broadcast_toast("%s eliminated (Mercy Rule)!" % get_player_name(pid), "#9C27B0")
		var alive := _active_player_ids()
		if alive.size() == 1:
			_declare_winner(int(alive[0]))


func _mark_sound(cue: String) -> void:
	_sound_id += 1
	_sounds = [cue]


func _declare_winner(winner_pid: int) -> void:
	_winner_pid = winner_pid
	_game_over = true
	if bool(_rules.get("team_mode", false)):
		var win_team := str(_teams.get(winner_pid, "A"))
		var members: Array = []
		for pid in ordered_player_ids:
			if str(_teams.get(pid, "")) == win_team:
				members.append(get_player_name(pid))
		_winner_title = "TEAM %s WINS!" % win_team
		_winner_subtitle = "%s emptied their hand! Victory for %s!" % [get_player_name(winner_pid), " & ".join(members)]
	else:
		_winner_title = "%s WINS UNO!!" % get_player_name(winner_pid).to_upper()
		_winner_subtitle = "Cleared their hand first!"
	_log_line = _winner_title


# --- Per-Peer State Serialization (Private Hands Never Leak!) ---

func get_state_for_peer(peer_id: int) -> Dictionary:
	var cur_pid := _current_pid()
	var top := _top_card()
	var team_mode := bool(_rules.get("team_mode", false))

	var players_view: Array = []
	var catchable: Array = []
	for pid in ordered_player_ids:
		var cnt: int = _hands.get(pid, []).size()
		var elim := bool(_eliminated.get(pid, false))
		var safe := bool(_uno_safe.get(pid, false))
		players_view.append({
			"pid": pid,
			"name": get_player_name(pid),
			"color": str(roster.get(pid, {}).get("color", "#2398F2")),
			"avatar_id": int(roster.get(pid, {}).get("avatar_id", 5 if is_bot(pid) else 0)),
			"is_bot": is_bot(pid),
			"is_host": pid == 1,
			"card_count": cnt,
			"is_turn": (pid == cur_pid) and (not _game_over),
			"eliminated": elim,
			"uno_safe": safe and cnt == 1,
			"team": str(_teams.get(pid, "A")) if team_mode else "",
		})
		if bool(_rules.get("uno_penalty", true)) and pid != peer_id and not elim and cnt == 1 and not safe:
			catchable.append({"pid": pid, "name": get_player_name(pid)})

	var my_hand_view: Array = []
	var raw_hand: Array = _hands.get(peer_id, [])
	for i in range(raw_hand.size()):
		var c: Dictionary = raw_hand[i].duplicate(true)
		var check := _can_play_card(peer_id, c)
		c["card_index"] = i
		c["playable"] = bool(check["ok"])
		c["jump_in"] = bool(check["jump_in"])
		my_hand_view.append(c)

	var can_call_uno := (not _game_over) and bool(_rules.get("uno_penalty", true)) and raw_hand.size() <= 2 and raw_hand.size() >= 1 and (not bool(_uno_safe.get(peer_id, false)))

	return {
		"rules": _rules.duplicate(true),
		"active_color": _active_color,
		"direction": _direction,
		"top_card": top.duplicate(true),
		"deck_count": _deck.size(),
		"current_pid": cur_pid,
		"is_my_turn": (peer_id == cur_pid) and (not _game_over) and (not bool(_eliminated.get(peer_id, false))),
		"pending_draw": _pending_draw,
		"drew_this_turn": _drew_this_turn,
		"turn_time_left": _turn_time_left,
		"players": players_view,
		"my_hand": my_hand_view,
		"can_call_uno": can_call_uno,
		"catchable": catchable,
		"log_line": _log_line,
		"game_over": _game_over,
		"sound_id": _sound_id,
		"sounds": _sounds.duplicate(),
		"won": _game_over and (peer_id == _winner_pid or (team_mode and _teams.get(peer_id) == _teams.get(_winner_pid))),
		"winner_title": _winner_title,
		"winner_subtitle": _winner_subtitle,
	}


# --- Client Tabletop UI Rendering (4-Player Landscape Card Table) ---

static func _can_draw(state: Dictionary) -> bool:
	return state.get("is_my_turn", false) and not state.get("drew_this_turn", false) and not state.get("game_over", false)


static func _needs_draw(state: Dictionary) -> bool:
	if not _can_draw(state):
		return false
	for card in state.get("my_hand", []):
		if card.get("playable", false):
			return false
	return true


## Only play public events from the reliable state channel. Personal prompts
## are derived locally so spectators of another player's turn hear no ticking.
static func sound_changes(previous: Dictionary, state: Dictionary) -> Array:
	var cues: Array = []
	if int(state.get("sound_id", 0)) > int(previous.get("sound_id", 0)):
		cues.append_array(state.get("sounds", []))
	if state.get("game_over", false):
		if not previous.get("game_over", false):
			cues.append("win" if state.get("won", false) else "lose")
	elif state.get("is_my_turn", false):
		# One private prompt when the arrow appears, never on animation ticks.
		if _needs_draw(state) and not _needs_draw(previous):
			cues.append("hint")
		elif not previous.get("is_my_turn", false):
			cues.append("turn")
		var seconds := ceili(float(state.get("turn_time_left", 0)))
		if seconds in [1, 2, 3] and seconds != ceili(float(previous.get("turn_time_left", 0))):
			cues.append("tick")
	return cues


func apply_state(state: Dictionary) -> void:
	for cue: String in sound_changes(latest_state, state):
		AudioManager.play(cue)
	super.apply_state(state)
	var active_col := str(state.get("active_color", "Red"))
	var col_hex := str(COLOR_HEX.get(active_col, "#EF3030"))
	var active_color_obj := Color(col_hex)
	var dir := int(state.get("direction", 1))
	var is_my_turn := bool(state.get("is_my_turn", false))
	var pending_draw := int(state.get("pending_draw", 0))
	var game_over := bool(state.get("game_over", false))
	var rules: Dictionary = state.get("rules", {})
	var my_hand: Array = state.get("my_hand", [])

	var can_draw := _can_draw(state)
	var needs_draw := _needs_draw(state)

	# Table center glow & animated turn-direction arrows
	_table_bg.set_accent_tint(active_color_obj)
	_center_fx.configure(dir, active_color_obj)

	# Top-Right HUD: Direction & Shot Clock
	_dir_lbl.text = "↻ CW" if dir == 1 else "↺ CCW"
	_dir_badge.add_theme_stylebox_override("panel", ThemeManager.make_button_box(
		ThemeManager.BTN_BLUE if dir == 1 else ThemeManager.BTN_PURPLE,
		ThemeManager.INK_DARK, 14, 3, 4
	))

	var t_limit := int(rules.get("turn_timer", 0))
	if t_limit > 0 and not game_over:
		_timer_badge.visible = true
		var secs := int(ceil(float(state.get("turn_time_left", 0.0))))
		_timer_lbl.text = "⏱ %ds" % secs
		var t_bg := ThemeManager.BTN_RED if secs <= 3 else ThemeManager.BTN_YELLOW
		_timer_badge.add_theme_stylebox_override("panel", ThemeManager.make_button_box(t_bg, ThemeManager.INK_DARK, 16, 3, 4))
	else:
		_timer_badge.visible = false

	# Active Color Glossy Orb
	var orb_sb := ThemeManager.make_button_box(active_color_obj, ThemeManager.INK_DARK, 30, 4, 4)
	orb_sb.content_margin_left = 3
	orb_sb.content_margin_right = 3
	orb_sb.content_margin_top = 3
	orb_sb.content_margin_bottom = 5
	_color_orb.add_theme_stylebox_override("panel", orb_sb)
	_color_lbl.text = active_col.to_upper()

	# Build catchable lookup map
	var catchable_map: Dictionary = {}
	for t in state.get("catchable", []):
		catchable_map[int(t["pid"])] = true

	# Partition players around the 4 sides relative to local_peer_id
	var players_arr: Array = state.get("players", [])
	var local_player: Dictionary = {}
	var opponents: Array = []
	var my_idx := -1
	for i in range(players_arr.size()):
		if int(players_arr[i]["pid"]) == local_peer_id:
			my_idx = i
			local_player = players_arr[i]
			break
	if my_idx != -1:
		for offset in range(1, players_arr.size()):
			opponents.append(players_arr[(my_idx + offset) % players_arr.size()])
	else:
		opponents = players_arr.duplicate()

	_render_opponent_seats(opponents, catchable_map)

	# Stack Banner
	_stack_banner.visible = pending_draw > 0 and not game_over
	if _stack_banner.visible:
		var stk_mode := str(rules.get("stacking", "off"))
		_stack_lbl.text = "🔥 DRAW STACK +%d! %s" % [
			pending_draw,
			"Stack a draw card or tap DRAW!" if stk_mode != "off" else "Tap DRAW to take %d!" % pending_draw
		]

	# Draw Deck + Pointing Arrow UX Helper + Discard Pile
	_draw_arrow.visible = needs_draw
	_draw_hint_panel.visible = needs_draw
	if needs_draw:
		_draw_hint_lbl.text = (
			"CANNOT STACK — TAP DECK TO TAKE +%d!" % pending_draw
			if pending_draw > 0
			else "NO MATCHING CARDS — TAP DECK TO DRAW!"
		)

	_draw_card_view.configure({
		"card_back": true,
		"deck_stack": true,
		"urgent_draw": needs_draw,
		"deck_count_text": str(int(state.get("deck_count", 0))),
		"playable": can_draw,
		"min_size": Vector2(86, 122),
	})
	_draw_pill_btn.disabled = not can_draw
	if pending_draw > 0 and can_draw:
		_draw_pill_btn.text = "TAKE +%d!" % pending_draw
		ThemeManager.style_accent_button(_draw_pill_btn, ThemeManager.BTN_RED, Color.WHITE)
	elif needs_draw:
		_draw_pill_btn.text = "TAP DRAW!"
		ThemeManager.style_accent_button(_draw_pill_btn, ThemeManager.BTN_GREEN, Color.WHITE)
	elif can_draw:
		_draw_pill_btn.text = "DRAW"
		ThemeManager.style_accent_button(_draw_pill_btn, ThemeManager.BTN_YELLOW, ThemeManager.INK_DARK)
	else:
		_draw_pill_btn.text = "DRAW"
		ThemeManager.style_accent_button(_draw_pill_btn, ThemeManager.TABLE_WOOD_LIGHT, Color.WHITE)

	var top: Dictionary = state.get("top_card", {"color": "Red", "value": "0"}).duplicate(true)
	top["display_color"] = active_col if str(top["color"]) == "Wild" else str(top["color"])
	top["playable"] = false
	top["table_card"] = true
	top["min_size"] = Vector2(86, 122)
	_discard_card_view.configure(top)

	_log_label.text = str(state.get("log_line", ""))
	_log_panel.visible = not needs_draw
	_pass_btn.visible = is_my_turn and bool(state.get("drew_this_turn", false)) and (not game_over)

	# Bottom Local Player Banner & Starburst UNO! Button
	var my_name := str(local_player.get("name", get_player_name(local_peer_id)))
	var my_col := str(local_player.get("color", "#FF6B9D"))
	var my_avatar_id := int(local_player.get("avatar_id", NetworkManager.local_avatar_id))
	var my_team := str(local_player.get("team", ""))
	var team_suffix := (" [TEAM %s]" % my_team) if not my_team.is_empty() else ""

	_local_avatar.configure({
		"name": my_name,
		"color": my_col,
		"avatar_id": my_avatar_id,
		"is_host": bool(local_player.get("is_host", local_peer_id == 1)),
		"is_turn": is_my_turn,
		"eliminated": bool(local_player.get("eliminated", false)),
		"diameter": 38.0,
	})
	var banner_bg := ThemeManager.BTN_ORANGE if is_my_turn else ThemeManager.CREAM_CARD
	var banner_border := ThemeManager.BTN_YELLOW if is_my_turn else ThemeManager.INK_DARK
	var lb_sb := ThemeManager.make_button_box(banner_bg, banner_border, 20, 3, 4)
	lb_sb.content_margin_left = 8
	lb_sb.content_margin_right = 16
	lb_sb.content_margin_top = 3
	lb_sb.content_margin_bottom = 5
	_local_banner.add_theme_stylebox_override("panel", lb_sb)

	if is_my_turn:
		_local_name_lbl.text = "%s%s • YOUR TURN!" % [my_name.to_upper(), team_suffix]
		ThemeManager.style_comic_label(_local_name_lbl, 15, Color.WHITE, 4)
	else:
		_local_name_lbl.text = "%s%s (%d CARDS)" % [my_name.to_upper(), team_suffix, my_hand.size()]
		ThemeManager.style_comic_label(_local_name_lbl, 14, ThemeManager.INK_DARK, 0)

	_uno_starburst_btn.set_active(bool(state.get("can_call_uno", false)))

	# Hide choice modals if turn ended or game finished
	if not is_my_turn or game_over:
		_pending_wild_card_index = -1
		_pending_swap_card_index = -1
		_modal_backdrop.visible = false

	# Winner Celebration Overlay
	clear_children(_result_mount)
	_result_backdrop.visible = game_over
	if game_over:
		_result_mount.add_child(make_result_banner(
			true,
			str(state.get("winner_title", "UNO! WINNER")),
			str(state.get("winner_subtitle", "")),
			func(): send_action({"type": "restart"})
		))

	# Curved Local Player Card Hand Fan
	_cached_hand_cards = my_hand.duplicate(true)
	_rebuild_local_hand_fan()


func _render_opponent_seats(opponents: Array, catchable_map: Dictionary) -> void:
	clear_children(_seat_left_box)
	clear_children(_seat_top_box)
	clear_children(_seat_right_box)

	var left_list: Array = []
	var top_list: Array = []
	var right_list: Array = []

	var n := opponents.size()
	if n == 1:
		top_list.append(opponents[0])
	elif n == 2:
		left_list.append(opponents[0])
		right_list.append(opponents[1])
	elif n == 3:
		# Classic 4-player table: Left (+1), Top (+2), Right (+3)
		left_list.append(opponents[0])
		top_list.append(opponents[1])
		right_list.append(opponents[2])
	else:
		# 5–8 players: distribute cleanly around Left, Top, Right
		var left_n := 1 if n <= 4 else 2
		var right_n := 1 if n <= 5 else 2
		var idx := 0
		for _i in range(left_n):
			if idx < n:
				left_list.append(opponents[idx])
				idx += 1
		var top_n := maxi(1, n - left_n - right_n)
		for _i in range(top_n):
			if idx < n:
				top_list.append(opponents[idx])
				idx += 1
		while idx < n:
			right_list.append(opponents[idx])
			idx += 1

	for p in left_list:
		_seat_left_box.add_child(_build_opponent_seat(p, "left", catchable_map.has(int(p["pid"]))))
	for p in top_list:
		_seat_top_box.add_child(_build_opponent_seat(p, "top", catchable_map.has(int(p["pid"]))))
	for p in right_list:
		_seat_right_box.add_child(_build_opponent_seat(p, "right", catchable_map.has(int(p["pid"]))))


func _build_opponent_seat(p: Dictionary, side: String, is_catchable: bool) -> Control:
	var pid := int(p["pid"])
	var pname := str(p.get("name", "Player"))
	var cnt := int(p.get("card_count", 0))
	var is_turn := bool(p.get("is_turn", false))
	var elim := bool(p.get("eliminated", false))
	var uno_safe := bool(p.get("uno_safe", false))
	var team_str := str(p.get("team", ""))
	var compact := side == "top" and _seat_top_box.get_child_count() >= 1
	var is_bot_p := bool(p.get("is_bot", false))

	# Profile badge block (Avatar + Name Pill + Optional UNO / CATCH!)
	var badge_col := VBoxContainer.new()
	badge_col.alignment = BoxContainer.ALIGNMENT_CENTER
	badge_col.add_theme_constant_override("separation", 3)

	var av_wrap := CenterContainer.new()
	av_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_col.add_child(av_wrap)

	var av := CartoonAvatar.new()
	av.configure({
		"name": pname,
		"color": str(p.get("color", "#2398F2")),
		"avatar_id": int(p.get("avatar_id", 5 if is_bot_p else 0)),
		"is_bot": is_bot_p,
		"is_host": bool(p.get("is_host", false)),
		"is_turn": is_turn,
		"eliminated": elim,
		"card_count": 0 if elim else cnt,
		"diameter": 46.0 if not compact else 40.0,
	})
	av_wrap.add_child(av)

	var name_pill := PanelContainer.new()
	name_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var np_bg := ThemeManager.BTN_YELLOW if is_turn else (Color("#CFD8E3") if elim else ThemeManager.CREAM_CARD)
	var np_sb := ThemeManager.make_panel_box(np_bg, ThemeManager.INK_DARK, 11, 2, 2)
	np_sb.content_margin_left = 8
	np_sb.content_margin_right = 8
	name_pill.add_theme_stylebox_override("panel", np_sb)
	badge_col.add_child(name_pill)

	var team_tag := (" [%s]" % team_str) if not team_str.is_empty() else ""
	var nlbl := Label.new()
	nlbl.text = "%s%s%s" % [pname.to_upper(), team_tag, " (OUT)" if elim else ""]
	nlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(nlbl, 12, ThemeManager.INK_DARK, 0)
	name_pill.add_child(nlbl)

	# UNO! comic alert tag or clickable CATCH! +2 button
	if not elim and cnt == 1:
		var uno_badge := ThemeManager.make_badge("UNO!!" if uno_safe else "UNO!", ThemeManager.BTN_RED, Color("#FFE066"))
		badge_col.add_child(uno_badge)
	if is_catchable:
		var catch_btn := Button.new()
		catch_btn.text = "CATCH! +2"
		catch_btn.custom_minimum_size = Vector2(96, 30)
		catch_btn.add_theme_font_size_override("font_size", 12)
		ThemeManager.style_accent_button(catch_btn, ThemeManager.BTN_RED, Color.WHITE)
		catch_btn.pressed.connect(func(): send_action({"type": "catch_uno", "target_pid": pid}))
		badge_col.add_child(catch_btn)

	# Fanned face-down UNO card backs for this opponent
	var fan := _build_opponent_card_fan(0 if elim else cnt, side)

	if side == "top":
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 3)
		var top_hdr := HBoxContainer.new()
		top_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
		top_hdr.add_theme_constant_override("separation", 6)
		v.add_child(top_hdr)
		top_hdr.add_child(badge_col)
		v.add_child(fan)
		return v

	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 6)
	if side == "left":
		h.add_child(badge_col)
		h.add_child(fan)
	else:
		h.add_child(fan)
		h.add_child(badge_col)
	return h


func _build_opponent_card_fan(card_count: int, side: String) -> Control:
	var shown := mini(card_count, 7)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if side == "top":
		holder.custom_minimum_size = Vector2(150, 56)
		if shown <= 0:
			return holder
		var cw := 36.0
		var ch := 52.0
		var step := minf(22.0, 108.0 / maxf(1.0, float(shown - 1))) if shown > 1 else 0.0
		var total_w := cw + step * float(shown - 1)
		var start_x := (150.0 - total_w) * 0.5
		var mid := float(shown - 1) * 0.5
		for i in range(shown):
			var c := UnoCardView.new()
			c.configure({"mini_back": true, "min_size": Vector2(cw, ch)})
			var d := float(i) - mid
			c.position = Vector2(start_x + float(i) * step, 1.0 + absf(d) * 2.0)
			c.pivot_offset = Vector2(cw * 0.5, ch * 0.5)
			c.rotation_degrees = d * 6.0
			holder.add_child(c)
		return holder

	# Left & Right seats: vertical angled card fan
	holder.custom_minimum_size = Vector2(74, 140)
	if shown <= 0:
		return holder
	var cw_v := 36.0
	var ch_v := 52.0
	var step_y := minf(18.0, 88.0 / maxf(1.0, float(shown - 1))) if shown > 1 else 0.0
	var total_h := ch_v + step_y * float(shown - 1)
	var start_y := (140.0 - total_h) * 0.5
	var mid_v := float(shown - 1) * 0.5
	for i in range(shown):
		var c := UnoCardView.new()
		c.configure({"mini_back": true, "min_size": Vector2(cw_v, ch_v)})
		var d := float(i) - mid_v
		var base_rot := 84.0 if side == "left" else -84.0
		var arc_x := (18.0 - absf(d) * 2.5) if side == "left" else (18.0 + absf(d) * 2.5)
		c.position = Vector2(arc_x, start_y + float(i) * step_y)
		c.pivot_offset = Vector2(cw_v * 0.5, ch_v * 0.5)
		c.rotation_degrees = base_rot + d * (6.5 if side == "left" else -6.5)
		holder.add_child(c)
	return holder


func _rebuild_local_hand_fan() -> void:
	clear_children(_hand_fan_stage)
	for c in _cached_hand_cards:
		var cv := UnoCardView.new()
		var c_cfg: Dictionary = c.duplicate(true)
		c_cfg["min_size"] = Vector2(88, 126)
		cv.configure(c_cfg)
		cv.card_pressed.connect(_on_hand_card_tapped)
		_hand_fan_stage.add_child(cv)
	_layout_local_hand_fan()


func _layout_local_hand_fan() -> void:
	var cards := _hand_fan_stage.get_children()
	var n := cards.size()
	if n == 0:
		return
	var stage_w := _hand_fan_stage.size.x
	var stage_h := _hand_fan_stage.size.y
	if stage_w < 100.0:
		stage_w = 800.0
	if stage_h < 70.0:
		stage_h = 172.0

	var cw := 88.0
	var ch := 126.0
	if n > 11:
		cw = 76.0
		ch = 108.0

	var max_span := stage_w - cw - 18.0
	var step := minf(cw * 0.78, max_span / maxf(1.0, float(n - 1))) if n > 1 else 0.0
	var total_w := cw + step * float(n - 1)
	var start_x := (stage_w - total_w) * 0.5
	var mid := float(n - 1) * 0.5
	var base_y := maxf(20.0, stage_h - ch - 12.0)

	for i in range(n):
		var cv := cards[i] as UnoCardView
		if cv == null:
			continue
		var norm := (float(i) - mid) / maxf(1.0, mid) if n > 1 else 0.0
		var playable := bool(cv.card_data.get("playable", false))
		var arc_drop := norm * norm * 14.0
		var lift := -15.0 if playable else 0.0
		cv.custom_minimum_size = Vector2(cw, ch)
		cv.size = Vector2(cw, ch)
		cv.pivot_offset = Vector2(cw * 0.5, ch * 0.65)
		cv.position = Vector2(start_x + float(i) * step, base_y + arc_drop + lift)
		cv.rotation_degrees = norm * minf(14.0, float(n) * 2.2)
		cv.z_index = i + (20 if playable else 0)


func _on_hand_card_tapped(card: Dictionary) -> void:
	var idx := int(card.get("card_index", -1))
	if idx < 0:
		return
	var col := str(card.get("color", ""))
	var val := str(card.get("value", ""))
	var rules: Dictionary = latest_state.get("rules", {})

	if col == "Wild":
		_show_wild_color_modal(idx)
		return
	if val == "7" and bool(rules.get("seven_zero", false)):
		var targets := _get_swap_targets()
		if targets.size() >= 1:
			_show_swap_target_modal(idx, targets)
			return

	send_action({"type": "play_card", "card_index": idx})


func _get_swap_targets() -> Array:
	var res: Array = []
	for p in latest_state.get("players", []):
		if int(p["pid"]) != local_peer_id and not bool(p["eliminated"]):
			res.append(p)
	return res


func _show_wild_color_modal(card_index: int) -> void:
	_pending_wild_card_index = card_index
	_modal_backdrop.visible = true
	_modal_title.text = "PICK THE WILD COLOR!"
	clear_children(_modal_buttons)
	for col in COLORS:
		var btn := Button.new()
		btn.text = col.to_upper()
		btn.custom_minimum_size = Vector2(140, 56)
		btn.add_theme_font_size_override("font_size", 18)
		ThemeManager.style_accent_button(btn, Color(COLOR_HEX[col]), ThemeManager.INK_DARK if col == "Yellow" else Color.WHITE)
		btn.pressed.connect(func():
			var idx := _pending_wild_card_index
			_pending_wild_card_index = -1
			_modal_backdrop.visible = false
			send_action({"type": "play_card", "card_index": idx, "chosen_color": col})
		)
		_modal_buttons.add_child(btn)


func _show_swap_target_modal(card_index: int, targets: Array) -> void:
	_pending_swap_card_index = card_index
	_modal_backdrop.visible = true
	_modal_title.text = "7-SWAP! PICK WHOSE HAND TO STEAL:"
	clear_children(_modal_buttons)
	for p in targets:
		var tpid := int(p["pid"])
		var btn := Button.new()
		btn.text = "%s (%d cards)" % [str(p["name"]), int(p["card_count"])]
		btn.custom_minimum_size = Vector2(170, 52)
		btn.add_theme_font_size_override("font_size", 16)
		ThemeManager.style_accent_button(btn, Color(str(p["color"])), Color.WHITE)
		btn.pressed.connect(func():
			var idx := _pending_swap_card_index
			_pending_swap_card_index = -1
			_modal_backdrop.visible = false
			send_action({"type": "play_card", "card_index": idx, "swap_target_pid": tpid})
		)
		_modal_buttons.add_child(btn)
