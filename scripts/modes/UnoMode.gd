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

const EMOTE_SOUNDS := {
	"😂": "laugh", "🔥": "fire", "😱": "shock",
	"😎": "cool", "😭": "tears", "👏": "clap",
}
const COLOR_SORT_ORDER := {"Red": 0, "Blue": 1, "Green": 2, "Yellow": 3, "Wild": 4}
const VALUE_SORT_ORDER := {
	"0": 0, "1": 1, "2": 2, "3": 3, "4": 4,
	"5": 5, "6": 6, "7": 7, "8": 8, "9": 9,
	"SKIP": 10, "REVERSE": 11, "DRAW2": 12,
	"SKIP_ALL": 13, "DISCARD_ALL": 14,
	"WILD": 15, "WILD4": 16, "WILD6": 17, "WILD10": 18,
}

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
var _match_time_left: float = 180.0
var _final_minute_announced: bool = false
var _timer_sync_accum: float = 0.0
var _log_line: String = "Match color or symbol to play!"
var _game_over: bool = false
var _winner_title: String = ""
var _winner_subtitle: String = ""
var _next_uid: int = 1
var _round_id: int = 0
var _turn_id: int = 0
var _seen_action_ids: Dictionary = {} # sender_id -> Array of recent action_id strings
var _rejected_refresh_count: int = 0
var _event_seq: int = 0
var _last_event: Dictionary = {}
var _public_play_history: Array = [] # Strictly public records supplied to UnoBotPolicy
var _uno_exposed_sec: Dictionary = {} # pid -> seconds exposed uncalled at 1 card
var _bot_rng: RandomNumberGenerator = null
var _winner_pid: int = 0
var _winner_team := ""
# Keep this counter across restarts. Timer snapshots repeat the latest action.
var _sound_id := 0
var _sounds: Array = []

# Client Interactive Modal & Animation State
var _pending_wild_card_index: int = -1
var _pending_wild_card_uid: int = 0
var _pending_wild_round_id: int = 0
var _pending_wild_turn_id: int = 0
var _pending_swap_card_index: int = -1
var _pending_swap_card_uid: int = 0
var _pending_swap_round_id: int = 0
var _pending_swap_turn_id: int = 0
var _last_played_seq: int = 0
var _seat_side_by_pid: Dictionary = {} # pid -> "bottom" | "left" | "top" | "right"
var _avatar_by_pid: Dictionary = {} # pid -> CartoonAvatar for seat-targeted VFX
var _skip_flash_until_by_pid: Dictionary = {} # pid -> msec timestamp for persistent skip 🚫 flash
var _emote_cooldown_until: int = 0
var _client_match_time_left: float = 180.0

# UI Nodes (Cartoony Island Globe Arena 4-Player Landscape Card Table)
var _table_bg: CartoonBackground
var _top_right_hud: HBoxContainer
var _match_clock_panel: PanelContainer
var _match_clock_lbl: Label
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
var _discard_stage: Control
var _discard_prev_2: UnoCardView
var _discard_prev_1: UnoCardView
var _discard_card_view: UnoCardView
var _color_orb: PanelContainer
var _color_lbl: Label
var _log_panel: PanelContainer
var _log_label: Label
var _pass_btn: Button

# Upper-Left Angled Draw Deck + Floating Crystal Pointer + Bottom-Right Emote Tray
var _draw_deck_corner: HBoxContainer
var _draw_card_view: UnoCardView
var _draw_arrow: DrawArrowPointer
var _draw_pill_btn: Button
var _emote_btn: Button
var _emote_tray: PanelContainer
var _draw_hint_panel: PanelContainer
var _draw_hint_lbl: Label

# Prominent Catch UNO! Slam Overlay
var _catch_overlay_box: VBoxContainer

# Foreground Local Player Hand + Square Glowing Avatar + Starburst UNO!
var _hand_fan_stage: Control
var _local_banner: PanelContainer
var _local_avatar: CartoonAvatar
var _local_name_lbl: Label
var _uno_starburst_btn: CartoonStarburstButton

# Dynamic Animation & Emote Speech Bubble Layer
var _fx_layer: Control

const HAND_SCROLL_THRESHOLD := 12

var _modal_backdrop: ColorRect
var _modal_panel: PanelContainer
var _modal_title: Label
var _modal_buttons: HFlowContainer
var _modal_cancel_btn: Button
var _result_backdrop: ColorRect
var _result_mount: CenterContainer
var _cached_hand_cards: Array = []

# Touch UX: Horizontal Hand Scroll (>12 cards), 400ms Preview & Drag-to-Discard
var _hand_scroll_x: float = 0.0
var _hand_max_scroll: float = 0.0
var _hand_scroll_left_btn: Button
var _hand_scroll_right_btn: Button
var _discard_drop_ring: Panel
var _preview_overlay: CenterContainer
var _preview_card_view: UnoCardView
var _preview_desc_lbl: Label
var _preview_card_uid: int = 0
var _drag_ghost: UnoCardView
var _dragging_card_data: Dictionary = {}
var _dragging_card_view: UnoCardView = null
var _manual_hand_order: Array = [] # Local card UID ordering preserved across refreshes
var _arrange_mode: bool = false
var _arrange_btn: Button


const MAX_PUBLIC_HISTORY := 5

var _event_history: Array = [] # Latest 5 public actions with sequence IDs (draws remain private)
var _history_toggle_btn: Button
var _history_drawer: PanelContainer
var _history_labels: Array = [] # 5 pre-allocated reusable Label nodes

# Stable UI Node Reuse & Dirty-Check Caches
var _opponent_seat_order: Array = []
var _opponent_seat_widgets: Dictionary = {} # pid -> reusable seat dictionary
var _last_dir_rendered: int = 0
var _last_color_rendered: String = ""
var _last_recent_discard: Array = []
var _last_draw_deck_key: String = ""
var _last_local_avatar_key: String = ""
var _last_arrange_btn_state: int = -1
var _last_pending_draw: int = 0
var _last_history_key: String = ""
var _last_clock_sec: int = -1
var _last_clock_final: bool = false
var _last_timer_sec: int = -1
var _last_timer_urgent: bool = false
var _last_timer_final: bool = false


func _process(delta: float) -> void:
	super._process(delta)
	if _match_clock_panel != null and _match_clock_panel.visible and _match_clock_lbl != null and not bool(latest_state.get("game_over", false)):
		if _client_match_time_left > 0.0:
			_client_match_time_left = maxf(0.0, _client_match_time_left - delta)
			_update_match_clock_label(_client_match_time_left, _client_match_time_left <= 60.0)


func _update_match_clock_label(time_left: float, final_minute: bool) -> void:
	if _match_clock_lbl == null or _match_clock_panel == null:
		return
	var secs := maxi(0, int(ceil(time_left)))
	if secs == _last_clock_sec and final_minute == _last_clock_final:
		return
	var style_changed := (_last_clock_sec == -1) or (final_minute != _last_clock_final)
	_last_clock_sec = secs
	_last_clock_final = final_minute
	_match_clock_lbl.text = ("🔥 %02d:%02d" % [secs / 60, secs % 60]) if final_minute else ("⏱ %02d:%02d" % [secs / 60, secs % 60])
	if style_changed:
		var clk_sb: StyleBoxFlat
		if final_minute:
			clk_sb = ThemeManager.make_button_box(ThemeManager.BTN_RED, ThemeManager.BTN_YELLOW, 16, 3, 4)
		else:
			clk_sb = ThemeManager.make_panel_box(Color(0.08, 0.22, 0.42, 0.56), Color(1, 1, 1, 0.65), 16, 2, 4)
		ThemeManager.style_comic_label(_match_clock_lbl, 14, Color("#FFE066"), 4)
		clk_sb.content_margin_left = 10
		clk_sb.content_margin_right = 12
		_match_clock_panel.add_theme_stylebox_override("panel", clk_sb)


func _exit_tree() -> void:
	if NetworkManager.emote_received.is_connected(_on_emote_received):
		NetworkManager.emote_received.disconnect(_on_emote_received)
	if PlayerSettings.settings_changed.is_connected(_on_player_settings_changed):
		PlayerSettings.settings_changed.disconnect(_on_player_settings_changed)


func _on_player_settings_changed() -> void:
	if _table_bg != null:
		_table_bg.queue_redraw()
	if not latest_state.is_empty():
		apply_state(latest_state)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not NetworkManager.emote_received.is_connected(_on_emote_received):
		NetworkManager.emote_received.connect(_on_emote_received)
	if not PlayerSettings.settings_changed.is_connected(_on_player_settings_changed):
		PlayerSettings.settings_changed.connect(_on_player_settings_changed)

	# Full-bleed vibrant Island Globe Arena
	_table_bg = CartoonBackground.new()
	_table_bg.style_mode = "table"
	add_child(_table_bg)

	# --- TOP-LEFT FLOATING HUD (Dying Match Clock + Direction + 10s/5s Turn Clock) ---
	_top_right_hud = HBoxContainer.new()
	_top_right_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_right_hud.anchor_left = 0.0
	_top_right_hud.anchor_right = 0.0
	_top_right_hud.anchor_top = 0.0
	_top_right_hud.anchor_bottom = 0.0
	_top_right_hud.offset_left = 14
	_top_right_hud.offset_right = 340
	_top_right_hud.offset_top = 10
	_top_right_hud.offset_bottom = 46
	_top_right_hud.alignment = BoxContainer.ALIGNMENT_BEGIN
	_top_right_hud.add_theme_constant_override("separation", 6)
	add_child(_top_right_hud)

	_match_clock_panel = PanelContainer.new()
	_match_clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_match_clock_lbl = Label.new()
	_match_clock_lbl.text = "⏱ 03:00"
	_match_clock_panel.add_child(_match_clock_lbl)
	_update_match_clock_label(180.0, false)
	_top_right_hud.add_child(_match_clock_panel)

	_dir_badge = PanelContainer.new()
	_dir_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dir_badge.add_theme_stylebox_override("panel", ThemeManager.make_button_box(ThemeManager.BTN_BLUE, ThemeManager.INK_DARK, 14, 3, 4))
	_dir_lbl = Label.new()
	_dir_lbl.text = "↻ CW"
	ThemeManager.style_comic_label(_dir_lbl, 12, Color.WHITE, 4)
	_dir_badge.add_child(_dir_lbl)
	_top_right_hud.add_child(_dir_badge)

	_timer_badge = PanelContainer.new()
	_timer_badge.visible = false
	_timer_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_badge.add_theme_stylebox_override("panel", ThemeManager.make_button_box(ThemeManager.BTN_YELLOW, ThemeManager.INK_DARK, 16, 3, 4))
	_timer_lbl = Label.new()
	_timer_lbl.text = "⏱ 10s"
	ThemeManager.style_comic_label(_timer_lbl, 13, Color.WHITE, 4)
	_timer_badge.add_child(_timer_lbl)
	_top_right_hud.add_child(_timer_badge)

	_history_toggle_btn = Button.new()
	_history_toggle_btn.text = "📜"
	_history_toggle_btn.tooltip_text = "Recent 5 public actions"
	_history_toggle_btn.custom_minimum_size = Vector2(36, 32)
	_history_toggle_btn.add_theme_font_size_override("font_size", 14)
	ThemeManager.style_accent_button(_history_toggle_btn, ThemeManager.BTN_BLUE, Color.WHITE)
	AudioManager.set_button_cue(_history_toggle_btn, "tab")
	_history_toggle_btn.pressed.connect(func():
		if _history_drawer != null:
			_history_drawer.visible = not _history_drawer.visible
	)
	_top_right_hud.add_child(_history_toggle_btn)

	# 5-Entry Public Action History Drawer (5 pre-allocated reusable Label nodes)
	_history_drawer = PanelContainer.new()
	_history_drawer.visible = false
	_history_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_history_drawer.anchor_left = 0.0
	_history_drawer.anchor_right = 0.0
	_history_drawer.anchor_top = 0.0
	_history_drawer.anchor_bottom = 0.0
	_history_drawer.offset_left = 14
	_history_drawer.offset_right = 276
	_history_drawer.offset_top = 50
	_history_drawer.offset_bottom = 176
	_history_drawer.z_index = 62
	var hd_sb := ThemeManager.make_panel_box(Color(0.06, 0.13, 0.24, 0.88), ThemeManager.BTN_YELLOW, 14, 2, 8)
	_history_drawer.add_theme_stylebox_override("panel", hd_sb)
	add_child(_history_drawer)

	var hd_col := VBoxContainer.new()
	hd_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hd_col.add_theme_constant_override("separation", 2)
	_history_drawer.add_child(hd_col)

	var hd_title := Label.new()
	hd_title.text = "RECENT ACTIONS (5)"
	ThemeManager.style_comic_label(hd_title, 11, Color("#FFE066"), 2)
	hd_col.add_child(hd_title)

	_history_labels.clear()
	for _hi in range(MAX_PUBLIC_HISTORY):
		var hlbl := Label.new()
		hlbl.visible = false
		hlbl.clip_text = true
		hlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ThemeManager.style_comic_label(hlbl, 11, Color.WHITE, 2)
		hd_col.add_child(hlbl)
		_history_labels.append(hlbl)

	# --- ISLAND RIM OPPONENTS ---
	# Top Opponent on upper island edge
	_seat_top_box = HBoxContainer.new()
	_seat_top_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seat_top_box.anchor_left = 0.28
	_seat_top_box.anchor_right = 0.74
	_seat_top_box.anchor_top = 0.006
	_seat_top_box.anchor_bottom = 0.245
	_seat_top_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_seat_top_box.add_theme_constant_override("separation", 20)
	add_child(_seat_top_box)

	# Left Opponent seated cleanly at island equator (well below upper-left Draw Deck!)
	_seat_left_box = VBoxContainer.new()
	_seat_left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seat_left_box.anchor_left = 0.008
	_seat_left_box.anchor_right = 0.25
	_seat_left_box.anchor_top = 0.34
	_seat_left_box.anchor_bottom = 0.78
	_seat_left_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_seat_left_box.add_theme_constant_override("separation", 8)
	add_child(_seat_left_box)

	# Right Opponent seated cleanly at island equator
	_seat_right_box = VBoxContainer.new()
	_seat_right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seat_right_box.anchor_left = 0.75
	_seat_right_box.anchor_right = 0.992
	_seat_right_box.anchor_top = 0.34
	_seat_right_box.anchor_bottom = 0.78
	_seat_right_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_seat_right_box.add_theme_constant_override("separation", 8)
	add_child(_seat_right_box)

	# --- CENTER TABLE ZONE: STRICTLY RECENT THROWN CARDS + ACTIVE COLOR ORB + TURN RING ---
	var center_zone := Control.new()
	center_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_zone.anchor_left = 0.26
	center_zone.anchor_right = 0.74
	center_zone.anchor_top = 0.22
	center_zone.anchor_bottom = 0.65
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

	# Center Row: ONLY Recent Thrown Cards Stack + Active Color Orb
	var thrown_row := HBoxContainer.new()
	thrown_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thrown_row.alignment = BoxContainer.ALIGNMENT_CENTER
	thrown_row.add_theme_constant_override("separation", 18)
	center_stack.add_child(thrown_row)

	_discard_stage = Control.new()
	_discard_stage.custom_minimum_size = Vector2(126, 136)
	_discard_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thrown_row.add_child(_discard_stage)

	_discard_prev_2 = UnoCardView.new()
	_discard_prev_2.visible = false
	_discard_prev_2.position = Vector2(4, 10)
	_discard_prev_2.pivot_offset = Vector2(44, 62)
	_discard_prev_2.rotation_degrees = -14.0
	_discard_stage.add_child(_discard_prev_2)

	_discard_prev_1 = UnoCardView.new()
	_discard_prev_1.visible = false
	_discard_prev_1.position = Vector2(16, 7)
	_discard_prev_1.pivot_offset = Vector2(44, 62)
	_discard_prev_1.rotation_degrees = -5.0
	_discard_stage.add_child(_discard_prev_1)

	_discard_card_view = UnoCardView.new()
	_discard_card_view.position = Vector2(28, 4)
	_discard_card_view.pivot_offset = Vector2(44, 62)
	_discard_card_view.rotation_degrees = 6.0
	_discard_stage.add_child(_discard_card_view)

	var orb_wrap := CenterContainer.new()
	orb_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thrown_row.add_child(orb_wrap)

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
	var lp_sb := ThemeManager.make_panel_box(Color(0.06, 0.14, 0.2, 0.56), Color(1, 1, 1, 0.24), 12, 2, 4)
	lp_sb.content_margin_left = 12
	lp_sb.content_margin_right = 12
	lp_sb.shadow_size = 0
	_log_panel.add_theme_stylebox_override("panel", lp_sb)
	feed_row.add_child(_log_panel)

	_log_label = Label.new()
	_log_label.text = "Match color or symbol to play!"
	_log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(_log_label, 12, Color.WHITE, 3)
	_log_panel.add_child(_log_label)

	_pass_btn = Button.new()
	_pass_btn.visible = false
	_pass_btn.text = "PASS TURN →"
	_pass_btn.custom_minimum_size = Vector2(114, 30)
	_pass_btn.add_theme_font_size_override("font_size", 12)
	ThemeManager.style_accent_button(_pass_btn, ThemeManager.BTN_YELLOW, ThemeManager.INK_DARK)
	AudioManager.set_button_cue(_pass_btn, "")
	_pass_btn.pressed.connect(func(): send_action({"type": "pass_turn"}))
	feed_row.add_child(_pass_btn)

	# --- UPPER-LEFT ISLAND SHOULDER: ANGLED 3D DRAW DECK + FLOATING GOLDEN CRYSTAL POINTER ---
	_draw_deck_corner = HBoxContainer.new()
	_draw_deck_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_deck_corner.anchor_left = 0.0
	_draw_deck_corner.anchor_right = 0.0
	_draw_deck_corner.anchor_top = 0.0
	_draw_deck_corner.anchor_bottom = 0.0
	_draw_deck_corner.offset_left = 166
	_draw_deck_corner.offset_right = 248
	_draw_deck_corner.offset_top = 48
	_draw_deck_corner.offset_bottom = 166
	_draw_deck_corner.alignment = BoxContainer.ALIGNMENT_CENTER
	_draw_deck_corner.z_index = 28
	add_child(_draw_deck_corner)

	var draw_col := VBoxContainer.new()
	draw_col.alignment = BoxContainer.ALIGNMENT_CENTER
	draw_col.add_theme_constant_override("separation", 3)
	_draw_deck_corner.add_child(draw_col)

	var draw_deck_anchor := Control.new()
	draw_deck_anchor.custom_minimum_size = Vector2(62, 86)
	draw_col.add_child(draw_deck_anchor)

	_draw_card_view = UnoCardView.new()
	_draw_card_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw_card_view.pivot_offset = Vector2(31, 43)
	_draw_card_view.rotation_degrees = -20.0
	_draw_card_view.card_pressed.connect(func(_d: Dictionary): send_action({"type": "draw_card"}))
	draw_deck_anchor.add_child(_draw_card_view)

	# Floating golden 3D crystal pointer hovering directly above the angled Draw Deck!
	_draw_arrow = DrawArrowPointer.new()
	_draw_arrow.visible = false
	_draw_arrow.position = Vector2(-2, -52)
	_draw_arrow.size = Vector2(66, 72)
	_draw_arrow.z_index = 45
	draw_deck_anchor.add_child(_draw_arrow)

	_draw_pill_btn = Button.new()
	_draw_pill_btn.text = "DRAW"
	_draw_pill_btn.custom_minimum_size = Vector2(72, 24)
	_draw_pill_btn.add_theme_font_size_override("font_size", 11)
	ThemeManager.style_accent_button(_draw_pill_btn, ThemeManager.BTN_GREEN, Color.WHITE)
	AudioManager.set_button_cue(_draw_pill_btn, "")
	_draw_pill_btn.pressed.connect(func(): send_action({"type": "draw_card"}))
	draw_col.add_child(_draw_pill_btn)

	# --- HIGH-VISIBILITY CATCH UNO! SLAM OVERLAY ---
	_catch_overlay_box = VBoxContainer.new()
	_catch_overlay_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_catch_overlay_box.anchor_left = 0.56
	_catch_overlay_box.anchor_right = 0.88
	_catch_overlay_box.anchor_top = 0.48
	_catch_overlay_box.anchor_bottom = 0.65
	_catch_overlay_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_catch_overlay_box.add_theme_constant_override("separation", 6)
	_catch_overlay_box.z_index = 42
	add_child(_catch_overlay_box)

	# Friendly Cream Hint Pill when player has NO playable cards
	var hint_wrap := CenterContainer.new()
	hint_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_wrap.anchor_left = 0.22
	hint_wrap.anchor_right = 0.78
	hint_wrap.anchor_top = 0.585
	hint_wrap.anchor_bottom = 0.655
	hint_wrap.z_index = 35
	add_child(hint_wrap)

	_draw_hint_panel = PanelContainer.new()
	_draw_hint_panel.visible = false
	_draw_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dh_sb := ThemeManager.make_panel_box(ThemeManager.CREAM_CARD, ThemeManager.BTN_YELLOW, 14, 3, 5)
	dh_sb.content_margin_left = 14
	dh_sb.content_margin_right = 14
	_draw_hint_panel.add_theme_stylebox_override("panel", dh_sb)
	hint_wrap.add_child(_draw_hint_panel)

	_draw_hint_lbl = Label.new()
	_draw_hint_lbl.text = "NO MATCHING CARDS — TAP DECK TO DRAW!"
	_draw_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(_draw_hint_lbl, 12, ThemeManager.INK_DARK, 0)
	_draw_hint_panel.add_child(_draw_hint_lbl)

	# --- GIANT FOREGROUND PLAYER HAND FAN (Playable Cards Pop UP Higher!) ---
	_hand_fan_stage = Control.new()
	_hand_fan_stage.anchor_left = 0.21
	_hand_fan_stage.anchor_right = 0.84
	_hand_fan_stage.anchor_top = 0.63
	_hand_fan_stage.anchor_bottom = 1.03
	_hand_fan_stage.resized.connect(_layout_local_hand_fan)
	add_child(_hand_fan_stage)

	# Scroll Arrows for large hands (>12 cards) placed cleanly beside hand stage
	_hand_scroll_left_btn = Button.new()
	_hand_scroll_left_btn.visible = false
	_hand_scroll_left_btn.text = "‹"
	_hand_scroll_left_btn.anchor_left = 0.195
	_hand_scroll_left_btn.anchor_right = 0.195
	_hand_scroll_left_btn.anchor_top = 0.77
	_hand_scroll_left_btn.anchor_bottom = 0.77
	_hand_scroll_left_btn.offset_left = -16
	_hand_scroll_left_btn.offset_right = 20
	_hand_scroll_left_btn.offset_top = 0
	_hand_scroll_left_btn.offset_bottom = 52
	_hand_scroll_left_btn.z_index = 44
	_hand_scroll_left_btn.add_theme_font_size_override("font_size", 24)
	ThemeManager.style_accent_button(_hand_scroll_left_btn, ThemeManager.BTN_BLUE, Color.WHITE)
	AudioManager.set_button_cue(_hand_scroll_left_btn, "tab")
	_hand_scroll_left_btn.pressed.connect(func(): _scroll_hand_by(140.0))
	add_child(_hand_scroll_left_btn)

	_hand_scroll_right_btn = Button.new()
	_hand_scroll_right_btn.visible = false
	_hand_scroll_right_btn.text = "›"
	_hand_scroll_right_btn.anchor_left = 0.845
	_hand_scroll_right_btn.anchor_right = 0.845
	_hand_scroll_right_btn.anchor_top = 0.77
	_hand_scroll_right_btn.anchor_bottom = 0.77
	_hand_scroll_right_btn.offset_left = -16
	_hand_scroll_right_btn.offset_right = 20
	_hand_scroll_right_btn.offset_top = 0
	_hand_scroll_right_btn.offset_bottom = 52
	_hand_scroll_right_btn.z_index = 44
	_hand_scroll_right_btn.add_theme_font_size_override("font_size", 24)
	ThemeManager.style_accent_button(_hand_scroll_right_btn, ThemeManager.BTN_BLUE, Color.WHITE)
	AudioManager.set_button_cue(_hand_scroll_right_btn, "tab")
	_hand_scroll_right_btn.pressed.connect(func(): _scroll_hand_by(-140.0))
	add_child(_hand_scroll_right_btn)

	# Explicit Arrange Mode toggle for dragging cards into custom local order
	_arrange_btn = Button.new()
	_arrange_btn.visible = false
	_arrange_btn.text = "⇅ ARRANGE"
	_arrange_btn.anchor_left = 0.0
	_arrange_btn.anchor_right = 0.0
	_arrange_btn.anchor_top = 1.0
	_arrange_btn.anchor_bottom = 1.0
	_arrange_btn.offset_left = 74
	_arrange_btn.offset_right = 184
	_arrange_btn.offset_top = -156
	_arrange_btn.offset_bottom = -126
	_arrange_btn.z_index = 44
	_arrange_btn.add_theme_font_size_override("font_size", 11)
	ThemeManager.style_outline_button(_arrange_btn, ThemeManager.INK_DARK)
	AudioManager.set_button_cue(_arrange_btn, "tab")
	_arrange_btn.pressed.connect(func(): set_arrange_mode(not _arrange_mode))
	add_child(_arrange_btn)

	# Bottom-Left Glowing Square Local Player Avatar + Name (right beside gold ⚙ gear, matching reference!)
	_local_banner = PanelContainer.new()
	_local_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_local_banner.anchor_left = 0.0
	_local_banner.anchor_right = 0.0
	_local_banner.anchor_top = 1.0
	_local_banner.anchor_bottom = 1.0
	_local_banner.offset_left = 74
	_local_banner.offset_right = 196
	_local_banner.offset_top = -124
	_local_banner.offset_bottom = -8
	_local_banner.z_index = 36
	_local_banner.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(_local_banner)

	var lb_col := VBoxContainer.new()
	lb_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lb_col.alignment = BoxContainer.ALIGNMENT_CENTER
	lb_col.add_theme_constant_override("separation", 2)
	_local_banner.add_child(lb_col)

	var lav_wrap := CenterContainer.new()
	lav_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lb_col.add_child(lav_wrap)

	_local_avatar = CartoonAvatar.new()
	_local_avatar.configure({"name": "You", "color": "#FF6B9D", "square_tile": true, "diameter": 78.0})
	lav_wrap.add_child(_local_avatar)

	_local_name_lbl = Label.new()
	_local_name_lbl.text = "You"
	_local_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(_local_name_lbl, 15, Color.WHITE, 5)
	lb_col.add_child(_local_name_lbl)

	# Bottom-Right Emote Button + Floating 6-Emote Tray beside UNO! Starburst
	var emote_wrap := Control.new()
	emote_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emote_wrap.anchor_left = 1.0
	emote_wrap.anchor_right = 1.0
	emote_wrap.anchor_top = 1.0
	emote_wrap.anchor_bottom = 1.0
	emote_wrap.offset_left = -200
	emote_wrap.offset_right = -146
	emote_wrap.offset_top = -122
	emote_wrap.offset_bottom = -12
	emote_wrap.z_index = 46
	add_child(emote_wrap)

	_emote_btn = Button.new()
	_emote_btn.text = "😀"
	_emote_btn.position = Vector2(4, 62)
	_emote_btn.size = Vector2(44, 44)
	_emote_btn.custom_minimum_size = Vector2(44, 44)
	_emote_btn.add_theme_font_size_override("font_size", 20)
	ThemeManager.style_accent_button(_emote_btn, ThemeManager.BTN_YELLOW, ThemeManager.INK_DARK)
	AudioManager.set_button_cue(_emote_btn, "tab")
	_emote_btn.pressed.connect(func(): _emote_tray.visible = not _emote_tray.visible)
	emote_wrap.add_child(_emote_btn)

	_emote_tray = PanelContainer.new()
	_emote_tray.visible = false
	_emote_tray.z_index = 60
	_emote_tray.position = Vector2(-196, 4)
	_emote_tray.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.INK_DARK, 18, 3, 6, 4))
	emote_wrap.add_child(_emote_tray)

	var et_row := HBoxContainer.new()
	et_row.add_theme_constant_override("separation", 4)
	_emote_tray.add_child(et_row)
	for em in EMOTE_SOUNDS:
		var eb := Button.new()
		eb.text = em
		eb.custom_minimum_size = Vector2(36, 36)
		eb.add_theme_font_size_override("font_size", 18)
		ThemeManager.style_outline_button(eb, ThemeManager.CREAM_BORDER)
		AudioManager.set_button_cue(eb, "")
		eb.pressed.connect(_on_pick_emote.bind(em))
		et_row.add_child(eb)

	# Bottom-Right Always-Clickable Golden Starburst UNO! Shout Button
	_uno_starburst_btn = CartoonStarburstButton.new()
	_uno_starburst_btn.anchor_left = 1.0
	_uno_starburst_btn.anchor_right = 1.0
	_uno_starburst_btn.anchor_top = 1.0
	_uno_starburst_btn.anchor_bottom = 1.0
	_uno_starburst_btn.offset_left = -142
	_uno_starburst_btn.offset_right = -10
	_uno_starburst_btn.offset_top = -108
	_uno_starburst_btn.offset_bottom = -8
	_uno_starburst_btn.z_index = 38
	_uno_starburst_btn.set_active(false)
	_uno_starburst_btn.pressed.connect(func(): send_action({"type": "call_uno"}))
	add_child(_uno_starburst_btn)

	# Dynamic Flying Cards, Comic Action Bursts & Emote Bubbles Overlay
	_fx_layer = Control.new()
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_layer.z_index = 70
	add_child(_fx_layer)

	# Discard Drop Highlight Ring (shown while dragging a playable card)
	_discard_drop_ring = Panel.new()
	_discard_drop_ring.visible = false
	_discard_drop_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_discard_drop_ring.anchor_left = 0.34
	_discard_drop_ring.anchor_right = 0.66
	_discard_drop_ring.anchor_top = 0.25
	_discard_drop_ring.anchor_bottom = 0.60
	_discard_drop_ring.z_index = 68
	var drop_sb := StyleBoxFlat.new()
	drop_sb.bg_color = Color(0.22, 0.88, 0.45, 0.14)
	drop_sb.border_color = Color("#FFE066")
	drop_sb.set_border_width_all(4)
	drop_sb.set_corner_radius_all(28)
	_discard_drop_ring.add_theme_stylebox_override("panel", drop_sb)
	add_child(_discard_drop_ring)

	# 400ms Long-Press Card Preview Overlay (non-blocking)
	_preview_overlay = CenterContainer.new()
	_preview_overlay.visible = false
	_preview_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_overlay.anchor_left = 0.25
	_preview_overlay.anchor_right = 0.75
	_preview_overlay.anchor_top = 0.12
	_preview_overlay.anchor_bottom = 0.66
	_preview_overlay.z_index = 78
	add_child(_preview_overlay)

	var pv_panel := PanelContainer.new()
	pv_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_panel.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.BTN_YELLOW, 22, 4, 14, 6))
	_preview_overlay.add_child(pv_panel)

	var pv_col := VBoxContainer.new()
	pv_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_col.alignment = BoxContainer.ALIGNMENT_CENTER
	pv_col.add_theme_constant_override("separation", 8)
	pv_panel.add_child(pv_col)

	var pv_card_wrap := CenterContainer.new()
	pv_card_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv_col.add_child(pv_card_wrap)

	_preview_card_view = UnoCardView.new()
	_preview_card_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_card_view.custom_minimum_size = Vector2(146, 208)
	pv_card_wrap.add_child(_preview_card_view)

	_preview_desc_lbl = Label.new()
	_preview_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_desc_lbl.custom_minimum_size.x = 240
	ThemeManager.style_comic_label(_preview_desc_lbl, 14, ThemeManager.INK_DARK, 0)
	pv_col.add_child(_preview_desc_lbl)

	# Floating Drag Ghost for Drag-to-Discard
	_drag_ghost = UnoCardView.new()
	_drag_ghost.visible = false
	_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.z_index = 79
	add_child(_drag_ghost)

	# --- OVERLAY MODAL (Wild Color Picker OR 7-Swap Target Picker) ---
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.visible = false
	_modal_backdrop.color = Color(0.05, 0.09, 0.2, 0.58)
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.z_index = 80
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
	ThemeManager.style_comic_label(_modal_title, 20, ThemeManager.BTN_BLUE, 4)
	mv.add_child(_modal_title)

	_modal_buttons = HFlowContainer.new()
	_modal_buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	_modal_buttons.add_theme_constant_override("h_separation", 12)
	_modal_buttons.add_theme_constant_override("v_separation", 12)
	mv.add_child(_modal_buttons)

	var cancel_wrap := CenterContainer.new()
	mv.add_child(cancel_wrap)
	_modal_cancel_btn = Button.new()
	_modal_cancel_btn.text = "CANCEL"
	_modal_cancel_btn.custom_minimum_size = Vector2(150, 42)
	_modal_cancel_btn.add_theme_font_size_override("font_size", 15)
	ThemeManager.style_outline_button(_modal_cancel_btn, ThemeManager.INK_DARK)
	AudioManager.set_button_cue(_modal_cancel_btn, "tab")
	_modal_cancel_btn.pressed.connect(_close_choice_modal)
	cancel_wrap.add_child(_modal_cancel_btn)

	# --- WINNER CELEBRATION OVERLAY ---
	_result_backdrop = ColorRect.new()
	_result_backdrop.visible = false
	_result_backdrop.color = Color(0.05, 0.09, 0.2, 0.62)
	_result_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_backdrop.z_index = 85
	add_child(_result_backdrop)

	_result_mount = CenterContainer.new()
	_result_mount.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_backdrop.add_child(_result_mount)


# --- Host Authoritative Game Logic ---

func on_player_left(peer_id: int) -> void:
	if not is_host_mode or not ordered_player_ids.has(peer_id):
		return
	var left_name_for_log := get_player_name(peer_id)
	# Choose the successor in the original seating order, including reversed play.
	# A departing player's pending penalty is cancelled, never passed to a bystander.
	var leaving_turn := _current_pid() == peer_id
	if leaving_turn and not _game_over:
		_pending_draw = 0
		_pending_draw_tier = 0
		_advance_turn()
	var current := _current_pid()
	_return_hand_to_deck(peer_id)
	ordered_player_ids.erase(peer_id)
	_turn_idx = maxi(0, ordered_player_ids.find(current))
	roster.erase(peer_id)
	_hands.erase(peer_id)
	_eliminated.erase(peer_id)
	_uno_safe.erase(peer_id)
	_teams.erase(peer_id)
	if not _game_over:
		_record_event("player_left", peer_id, {"left_name": left_name_for_log})
		_check_last_side_standing()
		if not _game_over and leaving_turn:
			_log_line = "%s goes next." % get_player_name(_current_pid())
	sync_all_peers()


func host_start_game() -> void:
	_winner_pid = 0
	_winner_team = ""
	_last_event = {}
	_event_history.clear()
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
	_round_id += 1
	_turn_id = 1
	_seen_action_ids.clear()
	_public_play_history.clear()
	_uno_exposed_sec.clear()
	_pending_wild_card_index = -1
	_pending_wild_card_uid = 0
	_pending_wild_round_id = 0
	_pending_wild_turn_id = 0
	_pending_swap_card_index = -1
	_pending_swap_card_uid = 0
	_pending_swap_round_id = 0
	_pending_swap_turn_id = 0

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
	_match_time_left = float(maxi(0, int(_rules.get("match_timer", 180))))
	_final_minute_announced = (_match_time_left > 0.0 and _match_time_left <= 60.0)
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
	_turn_id += 1
	_drew_this_turn = false
	_reset_turn_timer()


func _effective_turn_limit() -> int:
	var base_limit := int(_rules.get("turn_timer", 10))
	if base_limit <= 0:
		return 0
	var match_cfg := int(_rules.get("match_timer", 180))
	if match_cfg > 0 and _match_time_left <= 60.0:
		return mini(base_limit, 5)
	return base_limit


func _reset_turn_timer() -> void:
	_turn_time_left = float(_effective_turn_limit())
	_timer_sync_accum = 0.0
	var in_final_min := int(_rules.get("match_timer", 180)) > 0 and _match_time_left <= 60.0
	bot_turn_delay = 1.30 if in_final_min else 1.95
	var extra_pause := 0.0
	var ev_val := str(_last_event.get("value", ""))
	if ev_val in ["SKIP", "SKIP_ALL", "REVERSE", "DRAW2", "WILD4", "WILD6", "WILD10", "DISCARD_ALL"] or bool(_last_event.get("seven_zero", false)):
		extra_pause = 0.65
	reset_bot_think_timer(extra_pause)


func _find_auto_play_index(pid: int) -> int:
	var hand: Array = _hands.get(pid, [])
	var wild_fallback := -1
	for i in range(hand.size()):
		var card: Dictionary = hand[i]
		if bool(_can_play_card(pid, card)["ok"]):
			if str(card.get("color", "")) != "Wild":
				return i
			if wild_fallback == -1:
				wild_fallback = i
	return wild_fallback


func _handle_turn_timeout() -> void:
	var cur := _current_pid()
	var play_idx := _find_auto_play_index(cur)
	if play_idx >= 0:
		var card: Dictionary = _hands[cur][play_idx]
		var pname := get_player_name(cur)
		var chosen_color := _bot_pick_best_color(cur)
		var swap_target := _bot_pick_swap_target(cur)
		handle_action(cur, {
			"type": "play_card",
			"card_index": play_idx,
			"chosen_color": chosen_color,
			"swap_target_pid": swap_target,
		})
		if not _game_over:
			_log_line = "⏱ Auto-played %s %s for %s!" % [
				chosen_color if str(card["color"]) == "Wild" else str(card["color"]),
				str(card["value"]),
				pname,
			]
			sync_all_peers()
		return

	if _pending_draw > 0:
		var taken := _pending_draw
		_mark_sound("penalty")
		_apply_take_pending_draw(cur, "Time up!")
		_record_event("draw_card", cur, {"count": taken, "penalty": true})
		sync_all_peers()
	elif _drew_this_turn:
		handle_action(cur, {"type": "pass_turn"})
	else:
		_draw_for_turn(cur, true)
		sync_all_peers()


# Use the same draw rule on manual turns, bot turns and timeouts. A timeout
# keeps the drawn cards and ends the turn, even if the last card matches.
func _draw_for_turn(pid: int, timed_out: bool = false) -> void:
	_mark_sound("draw")
	var until_match := str(_rules.get("draw_mode", "draw_one")) == "draw_until"
	var limit := int(_rules.get("mercy_limit", 0))
	var count := 0
	var matched := false
	while limit <= 0 or _hands[pid].size() < limit:
		var pulled := _draw_from_deck(1)
		if pulled.is_empty():
			break
		_hands[pid].append(pulled[0])
		_uno_safe[pid] = false
		count += 1
		matched = bool(_can_play_card(pid, pulled[0])["ok"])
		if matched or not until_match:
			break
	_record_event("draw_card", pid, {"count": count, "penalty": false})
	if _check_mercy_elimination(pid):
		return
	var prefix := "⏱ Time up! " if timed_out else ""
	_log_line = "%s%s drew %d card(s)." % [prefix, get_player_name(pid), count]
	if matched and not timed_out:
		_drew_this_turn = true
		_log_line += " Play or pass!"
	else:
		_advance_turn()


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


func set_bot_seed(seed_value: int) -> void:
	_bot_rng = RandomNumberGenerator.new()
	_bot_rng.seed = seed_value


func get_bot_difficulty(pid: int) -> String:
	return UnoBotPolicy.normalize_difficulty(str(roster.get(pid, {}).get("bot_difficulty", "normal")))


func _update_uno_exposure(delta: float) -> void:
	if not bool(_rules.get("uno_penalty", true)):
		_uno_exposed_sec.clear()
		return
	for pid in ordered_player_ids:
		var elim := bool(_eliminated.get(pid, false))
		var cnt: int = (_hands.get(pid, []) as Array).size()
		var safe := bool(_uno_safe.get(pid, false))
		if not elim and cnt == 1 and not safe:
			_uno_exposed_sec[pid] = float(_uno_exposed_sec.get(pid, 0.0)) + delta
		else:
			_uno_exposed_sec.erase(pid)


func host_tick(delta: float) -> void:
	if _game_over:
		return

	_update_uno_exposure(delta)

	var match_cfg := int(_rules.get("match_timer", 180))
	var turn_cfg := int(_rules.get("turn_timer", 10))
	if match_cfg <= 0 and turn_cfg <= 0:
		return

	var force_sync := false
	if match_cfg > 0:
		_match_time_left = maxf(0.0, _match_time_left - delta)
		if _match_time_left <= 60.0 and not _final_minute_announced:
			_final_minute_announced = true
			if turn_cfg > 0 and _turn_time_left > 5.0:
				_turn_time_left = 5.0
			_log_line = "🔥 FINAL MINUTE!"
			if turn_cfg > 0:
				_log_line += " %ds TURNS!" % _effective_turn_limit()
			_record_event("final_minute", _current_pid(), {"message": _log_line})
			NetworkManager.broadcast_toast(_log_line, "#FF3B3B")
			force_sync = true
		if _match_time_left <= 0.0:
			_declare_time_up_winner()
			sync_all_peers()
			return

	if turn_cfg > 0:
		_turn_time_left = maxf(0.0, _turn_time_left - delta)
		if _turn_time_left <= 0.0:
			_handle_turn_timeout()
			return

	if force_sync:
		_timer_sync_accum = 0.0
		sync_all_peers()
		return

	_timer_sync_accum += delta
	if _timer_sync_accum >= 0.5:
		_timer_sync_accum = 0.0
		sync_all_peers()


## Builds a strictly fair decision context for bot_pid containing ONLY the bot's own hand,
## legal moves, visible counts, public play history, teams, declared color, and UNO exposure times.
func build_bot_context(bot_pid: int) -> Dictionary:
	var hand: Array = (_hands.get(bot_pid, []) as Array).duplicate(true)
	var legal_moves: Array = []
	for i in range(hand.size()):
		var card: Dictionary = hand[i]
		var check := _can_play_card(bot_pid, card)
		if bool(check["ok"]):
			legal_moves.append({
				"card_index": i,
				"card_uid": int(card.get("uid", 0)),
				"card": card.duplicate(true),
				"jump_in": bool(check["jump_in"]),
			})
	var team_mode := bool(_rules.get("team_mode", false))
	var public_players: Array = []
	var catchable: Array = []
	for pid in ordered_player_ids:
		var elim := bool(_eliminated.get(pid, false))
		var cnt: int = (_hands.get(pid, []) as Array).size()
		var safe := bool(_uno_safe.get(pid, false))
		public_players.append({
			"pid": pid,
			"card_count": cnt,
			"eliminated": elim,
			"uno_safe": safe and cnt == 1,
			"team": str(_teams.get(pid, "A")) if team_mode else "",
		})
		if bool(_rules.get("uno_penalty", true)) and pid != bot_pid and not elim and cnt == 1 and not safe:
			catchable.append({
				"pid": pid,
				"exposed_sec": float(_uno_exposed_sec.get(pid, 0.0)),
			})
	return {
		"difficulty": get_bot_difficulty(bot_pid),
		"bot_pid": bot_pid,
		"hand": hand,
		"legal_moves": legal_moves,
		"drew_this_turn": _drew_this_turn,
		"pending_draw": _pending_draw,
		"active_color": _active_color,
		"top_card": _top_card().duplicate(true),
		"direction": _direction,
		"rules": _rules.duplicate(true),
		"players": public_players,
		"public_history": _public_play_history.duplicate(true),
		"catchable": catchable,
	}


func _try_bot_catch() -> bool:
	if _uno_exposed_sec.is_empty():
		return false
	for pid in ordered_player_ids:
		if not is_bot(pid) or bool(_eliminated.get(pid, false)):
			continue
		var diff := get_bot_difficulty(pid)
		if diff != "hard" and diff != "expert":
			continue
		var ctx := build_bot_context(pid)
		var target_pid := UnoBotPolicy.choose_catch(ctx, _bot_rng)
		if target_pid != 0:
			handle_action(pid, {
				"type": "catch_uno",
				"target_pid": target_pid,
				"round_id": _round_id,
				"turn_id": _turn_id,
			})
			return true
	return false


func host_bot_tick() -> void:
	if _game_over or ordered_player_ids.is_empty():
		return
	if _try_bot_catch():
		return
	var cur := _current_pid()
	if not is_bot(cur):
		return

	var ctx := build_bot_context(cur)
	var decision := UnoBotPolicy.choose_action(ctx, _bot_rng)
	if bool(decision.get("call_uno", false)) and _can_player_call_uno(cur):
		_uno_safe[cur] = true
	var action := decision.duplicate(true)
	action.erase("call_uno")
	action["round_id"] = _round_id
	action["turn_id"] = _turn_id
	handle_action(cur, action)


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


func _format_public_event_summary(ev_type: String, actor_name: String, ev: Dictionary) -> String:
	match ev_type:
		"play_card":
			var val := str(ev.get("value", ""))
			var col := str(ev.get("color", ""))
			if bool(ev.get("jump_in", false)):
				return "⚡ %s jumped in: %s %s" % [actor_name, col, val]
			if val == "DISCARD_ALL":
				return "✦ %s dumped %s" % [actor_name, col]
			return "%s played %s %s" % [actor_name, col, val]
		"draw_card":
			var cnt := int(ev.get("count", 0))
			if bool(ev.get("penalty", false)):
				return "💥 %s took +%d penalty" % [actor_name, cnt]
			return "%s drew %d" % [actor_name, cnt]
		"pass_turn":
			return "%s passed" % actor_name
		"call_uno":
			return "🔥 %s shouted UNO!" % actor_name
		"catch_uno":
			return "🚨 %s caught %s (+2)" % [actor_name, str(ev.get("target_name", "Player"))]
		"mercy_ko":
			return "☠ %s KO'd (Mercy %d)" % [actor_name, int(ev.get("limit", 25))]
		"final_minute":
			return str(ev.get("message", "🔥 FINAL MINUTE!"))
		"player_left":
			return "%s left the table" % str(ev.get("left_name", actor_name))
		_:
			return "%s: %s" % [actor_name, ev_type]


func _record_event(ev_type: String, actor_pid: int, extra: Dictionary = {}) -> void:
	_event_seq += 1
	var ev := extra.duplicate(true)
	var actor_name := str(ev.get("left_name", get_player_name(actor_pid)))
	ev["seq"] = _event_seq
	ev["round_id"] = _round_id
	ev["turn_id"] = _turn_id
	ev["type"] = ev_type
	ev["actor_pid"] = actor_pid
	ev["actor_name"] = actor_name
	ev["summary"] = _format_public_event_summary(ev_type, actor_name, ev)
	_last_event = ev

	# Strictly public 5-entry history (draws expose count & penalty only, never card faces).
	var hist := {
		"seq": _event_seq,
		"round_id": _round_id,
		"turn_id": _turn_id,
		"type": ev_type,
		"actor_pid": actor_pid,
		"actor_name": actor_name,
		"summary": str(ev["summary"]),
	}
	if ev_type == "play_card":
		hist["color"] = str(ev.get("color", _active_color))
		hist["value"] = str(ev.get("value", ""))
		hist["jump_in"] = bool(ev.get("jump_in", false))
	elif ev_type == "draw_card":
		hist["count"] = int(ev.get("count", 0))
		hist["penalty"] = bool(ev.get("penalty", false))
	elif ev_type == "catch_uno":
		hist["target_pid"] = int(ev.get("target_pid", 0))
		hist["target_name"] = str(ev.get("target_name", ""))
	elif ev_type == "mercy_ko":
		hist["limit"] = int(ev.get("limit", 25))
	_event_history.append(hist)
	while _event_history.size() > MAX_PUBLIC_HISTORY:
		_event_history.pop_front()

	# Strictly public play log for UnoBotPolicy (never includes hidden drawn cards).
	var pub := {
		"seq": _event_seq,
		"type": ev_type,
		"actor_pid": actor_pid,
		"active_color": _active_color,
	}
	if ev_type == "play_card":
		pub["color"] = str(ev.get("color", _active_color))
		pub["card_color"] = str(ev.get("card", {}).get("color", ""))
		pub["value"] = str(ev.get("value", ""))
		pub["jump_in"] = bool(ev.get("jump_in", false))
	elif ev_type == "draw_card":
		pub["count"] = int(ev.get("count", 0))
		pub["penalty"] = bool(ev.get("penalty", false))
	_public_play_history.append(pub)
	if _public_play_history.size() > 120:
		_public_play_history.pop_front()


func _can_player_call_uno(pid: int) -> bool:
	if _game_over or not _hands.has(pid) or bool(_eliminated.get(pid, false)):
		return false
	if bool(_uno_safe.get(pid, false)):
		return false
	var hand: Array = _hands[pid]
	var cnt := hand.size()
	if cnt == 1:
		return true
	if cnt == 2:
		for c in hand:
			if bool(_can_play_card(pid, c)["ok"]):
				return true
	return false


func send_action(action: Dictionary) -> void:
	var payload := action.duplicate(true)
	if not payload.has("round_id") and latest_state.has("round_id"):
		payload["round_id"] = int(latest_state["round_id"])
	if not payload.has("turn_id") and latest_state.has("turn_id"):
		payload["turn_id"] = int(latest_state["turn_id"])
	if not payload.has("action_id") or str(payload["action_id"]).is_empty():
		payload["action_id"] = NetworkManager.next_action_id()
	super.send_action(payload)


func _refresh_peer_state(peer_id: int) -> void:
	_rejected_refresh_count += 1
	if is_host_mode and not is_bot(peer_id):
		NetworkManager.send_mode_state_to_peer(self, peer_id)


func _is_duplicate_action(sender_id: int, action: Dictionary) -> bool:
	var action_id := str(action.get("action_id", ""))
	if action_id.is_empty():
		return false
	var seen: Array = _seen_action_ids.get(sender_id, [])
	if seen.has(action_id):
		return true
	seen.append(action_id)
	if seen.size() > 64:
		seen.pop_front()
	_seen_action_ids[sender_id] = seen
	return false


func _find_card_index_by_uid(hand: Array, card_uid: int) -> int:
	for i in range(hand.size()):
		if int(hand[i].get("uid", 0)) == card_uid:
			return i
	return -1


func handle_action(sender_id: int, action: Dictionary) -> void:
	if _is_duplicate_action(sender_id, action):
		_refresh_peer_state(sender_id)
		return

	var a_type := str(action.get("type", ""))
	if a_type == "restart" and sender_id == 1 and ordered_player_ids.size() >= 2:
		host_start_game()
		sync_all_peers()
		return
	if _game_over or not _hands.has(sender_id) or bool(_eliminated.get(sender_id, false)):
		_refresh_peer_state(sender_id)
		return

	var req_round := int(action.get("round_id", 0))
	if req_round > 0 and req_round != _round_id:
		_refresh_peer_state(sender_id)
		return
	var req_turn := int(action.get("turn_id", 0))

	var pname := get_player_name(sender_id)

	match a_type:
		"call_uno":
			if not _can_player_call_uno(sender_id):
				_refresh_peer_state(sender_id)
				return
			_mark_sound("call")
			_uno_safe[sender_id] = true
			_log_line = "🔥 %s shouted UNO!!" % pname
			_record_event("call_uno", sender_id, {"safe": true})
			NetworkManager.broadcast_toast("🔥 %s shouted UNO!!" % pname, "#FFD43B")
			sync_all_peers()

		"catch_uno":
			if not bool(_rules.get("uno_penalty", true)):
				_refresh_peer_state(sender_id)
				return
			var target_pid := int(action.get("target_pid", 0))
			if target_pid == sender_id or not _hands.has(target_pid):
				_refresh_peer_state(sender_id)
				return
			if _hands[target_pid].size() == 1 and not bool(_uno_safe.get(target_pid, false)):
				_mark_sound("catch")
				_hands[target_pid].append_array(_draw_from_deck(2))
				_uno_safe[target_pid] = false
				var tname := get_player_name(target_pid)
				_log_line = "🚨 %s CAUGHT %s! +2 penalty cards!" % [pname, tname]
				_record_event("catch_uno", sender_id, {"target_pid": target_pid, "target_name": tname})
				NetworkManager.broadcast_toast("%s caught %s! (+2)" % [pname, tname], "#FF6B6B")
				_check_mercy_elimination(target_pid)
				sync_all_peers()
			else:
				_refresh_peer_state(sender_id)

		"play_card":
			var hand: Array = _hands[sender_id]
			var idx := -1
			var req_uid := int(action.get("card_uid", 0))
			if req_uid > 0:
				idx = _find_card_index_by_uid(hand, req_uid)
				if idx < 0:
					_refresh_peer_state(sender_id)
					return
			else:
				idx = int(action.get("card_index", -1))
				if idx < 0 or idx >= hand.size():
					_refresh_peer_state(sender_id)
					return
			var card: Dictionary = hand[idx]
			var check := _can_play_card(sender_id, card)
			if not bool(check["ok"]):
				_refresh_peer_state(sender_id)
				return

			var was_jump := bool(check["jump_in"])
			# Outdated turn_id rejects stale normal plays (e.g. stale Wild choice), while valid Jump-In remains allowed.
			if not was_jump and req_turn > 0 and req_turn != _turn_id:
				_refresh_peer_state(sender_id)
				return

			if was_jump:
				var jumper_pos := ordered_player_ids.find(sender_id)
				if jumper_pos != -1:
					_turn_idx = jumper_pos
				NetworkManager.broadcast_toast("⚡ %s JUMPED IN!" % pname, "#FFD43B")

			_mark_sound("jump" if was_jump else "flight")
			hand.remove_at(idx)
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

			# All matching cards go underneath the action card that was played.
			_discard.append(card)
			var ev_card := card.duplicate(true)
			ev_card["display_color"] = _active_color if col == "Wild" else col
			_record_event("play_card", sender_id, {
				"card": ev_card,
				"color": _active_color,
				"value": val,
				"jump_in": was_jump,
				"seven_zero": bool(_rules.get("seven_zero", false)) and (val == "7" or val == "0"),
			})
			if is_bot(sender_id) and _hands[sender_id].size() == 1 and _uno_safe.get(sender_id, false):
				_sounds.append("call")
				NetworkManager.broadcast_toast("🔥 %s shouted UNO!!" % pname, "#FFD43B")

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
			if req_turn > 0 and req_turn != _turn_id:
				_refresh_peer_state(sender_id)
				return
			if sender_id != _current_pid():
				_refresh_peer_state(sender_id)
				return
			if _pending_draw > 0:
				var taken := _pending_draw
				_mark_sound("penalty")
				_apply_take_pending_draw(sender_id, "")
				_record_event("draw_card", sender_id, {"count": taken, "penalty": true})
				sync_all_peers()
				return
			if _drew_this_turn:
				_refresh_peer_state(sender_id)
				return

			_draw_for_turn(sender_id)
			sync_all_peers()

		"pass_turn":
			if req_turn > 0 and req_turn != _turn_id:
				_refresh_peer_state(sender_id)
				return
			if sender_id != _current_pid() or not _drew_this_turn:
				_refresh_peer_state(sender_id)
				return
			_mark_sound("pass")
			_log_line = "%s kept their card and passed." % pname
			_record_event("pass_turn", sender_id)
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
			_last_event["victim_pid"] = victim
			_last_event["victim_name"] = get_player_name(victim)
			_hands[victim].append_array(_draw_from_deck(dv))
			_uno_safe[victim] = false
			_log_line = "💥 %s took +%d cards and was skipped!" % [get_player_name(victim), dv]
			if not _check_mercy_elimination(victim):
				_advance_turn(1)
		else:
			_pending_draw += dv
			_pending_draw_tier = dv
			_log_line = "🔥 DRAW STACK IS +%d! Stack or take %d cards!" % [_pending_draw, _pending_draw]
			_advance_turn(1)
			var next_victim := _current_pid()
			_last_event["victim_pid"] = next_victim
			_last_event["victim_name"] = get_player_name(next_victim)
		return

	match val:
		"SKIP":
			_sounds.append("skip")
			_advance_turn(1)
			var skipped_pid := _current_pid()
			_last_event["victim_pid"] = skipped_pid
			_last_event["victim_name"] = get_player_name(skipped_pid)
			_advance_turn(1)
		"SKIP_ALL":
			_sounds.append("skip")
			_turn_id += 1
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
	if not _check_mercy_elimination(victim_pid):
		_advance_turn(1)


func _return_hand_to_deck(pid: int) -> void:
	# Keep private hands out of recent_discard and leave the active card intact.
	if not _hands[pid].is_empty():
		_deck.append_array(_hands[pid])
		_deck.shuffle()
		_hands[pid] = []


func _check_last_side_standing() -> bool:
	var alive := _active_player_ids()
	if alive.is_empty():
		return false
	var first := int(alive[0])
	if alive.size() > 1:
		if not bool(_rules.get("team_mode", false)):
			return false
		for pid in alive:
			if _teams[pid] != _teams[first]:
				return false
	_declare_winner(first)
	_winner_subtitle = "Last team standing!" if _winner_team != "" else "Last player standing!"
	return true


# An elimination resolves its own turn exactly once, including a matching draw
# at the limit. Callers must not offer a pass or skip the next player again.
func _check_mercy_elimination(pid: int) -> bool:
	var limit := int(_rules.get("mercy_limit", 0))
	if limit <= 0 or _hands[pid].size() < limit:
		return false
	_eliminated[pid] = true
	_return_hand_to_deck(pid)
	_log_line = "☠ NO MERCY! %s hit %d cards and is ELIMINATED!" % [get_player_name(pid), limit]
	_record_event("mercy_ko", pid, {"limit": limit})
	NetworkManager.broadcast_toast("%s eliminated (Mercy Rule)!" % get_player_name(pid), "#9C27B0")
	if not _check_last_side_standing() and pid == _current_pid():
		_advance_turn()
	return true


func _mark_sound(cue: String) -> void:
	_sound_id += 1
	_sounds = [cue]


func _declare_winner(winner_pid: int) -> void:
	_winner_pid = winner_pid
	_game_over = true
	_turn_id += 1
	if bool(_rules.get("team_mode", false)):
		_winner_team = str(_teams[winner_pid])
		var members: Array = []
		for pid in ordered_player_ids:
			if str(_teams.get(pid, "")) == _winner_team:
				members.append(get_player_name(pid))
		_winner_title = "TEAM %s WINS!" % _winner_team
		_winner_subtitle = "%s emptied their hand! Victory for %s!" % [get_player_name(winner_pid), " & ".join(members)]
	else:
		_winner_title = "%s WINS UNO!!" % get_player_name(winner_pid).to_upper()
		_winner_subtitle = "Cleared their hand first!"
	_log_line = _winner_title


func _hand_points(pid: int) -> int:
	var pts := 0
	for c in _hands.get(pid, []):
		var v := str(c.get("value", "0"))
		if v.is_valid_int():
			pts += int(v)
		elif str(c.get("color", "")) == "Wild":
			pts += 50
		else:
			pts += 20
	return pts


func _declare_time_up_winner() -> void:
	if _game_over or _check_last_side_standing():
		return
	var actives := _active_player_ids()
	if actives.is_empty():
		_game_over = true
		_winner_title = "TIME'S UP!"
		_winner_subtitle = "Match ended!"
		return
	if bool(_rules.get("team_mode", false)):
		var counts := {"A": 0, "B": 0}
		var pts := {"A": 0, "B": 0}
		var rep := {"A": 0, "B": 0}
		for pid in actives:
			var t := str(_teams.get(pid, "A"))
			counts[t] = int(counts.get(t, 0)) + (_hands.get(pid, []) as Array).size()
			pts[t] = int(pts.get(t, 0)) + _hand_points(pid)
			if int(rep.get(t, 0)) == 0:
				rep[t] = int(pid)
		var win_team := "A" if (counts["A"] < counts["B"] or (counts["A"] == counts["B"] and pts["A"] <= pts["B"])) else "B"
		_winner_team = win_team
		_winner_pid = int(rep[win_team])
		_game_over = true
		_winner_title = "TIME'S UP! TEAM %s WINS!" % win_team
		_winner_subtitle = "Fewest cards remaining (%d cards vs %d cards)!" % [counts[win_team], counts["B" if win_team == "A" else "A"]]
		_log_line = _winner_title
		return

	var best_pid := int(actives[0])
	var best_cnt: int = (_hands.get(best_pid, []) as Array).size()
	var best_pts := _hand_points(best_pid)
	for pid in actives:
		var cnt: int = (_hands.get(pid, []) as Array).size()
		var p := _hand_points(pid)
		if cnt < best_cnt or (cnt == best_cnt and p < best_pts):
			best_pid = int(pid)
			best_cnt = cnt
			best_pts = p
	_winner_pid = best_pid
	_game_over = true
	_winner_title = "TIME'S UP! %s WINS!" % get_player_name(best_pid).to_upper()
	_winner_subtitle = "Fewest cards left when the clock hit 00:00 (%d card%s)!" % [best_cnt, "" if best_cnt == 1 else "s"]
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
			"bot_difficulty": get_bot_difficulty(pid) if is_bot(pid) else "",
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

	var is_turn_now := (peer_id == cur_pid) and (not _game_over) and (not bool(_eliminated.get(peer_id, false)))
	var can_call_uno := _can_player_call_uno(peer_id)

	# Last up to 3 thrown cards so center stack displays real recent cards played!
	var recent_discard: Array = []
	var start_idx := maxi(0, _discard.size() - 3)
	for di in range(start_idx, _discard.size()):
		recent_discard.append(_discard[di].duplicate(true))

	return {
		"round_id": _round_id,
		"turn_id": _turn_id,
		"rules": _rules.duplicate(true),
		"active_color": _active_color,
		"direction": _direction,
		"top_card": top.duplicate(true),
		"recent_discard": recent_discard,
		"deck_count": _deck.size(),
		"current_pid": cur_pid,
		"is_my_turn": is_turn_now,
		"pending_draw": _pending_draw,
		"drew_this_turn": _drew_this_turn,
		"turn_time_left": _turn_time_left,
		"turn_time_limit": _effective_turn_limit(),
		"turn_timer_enabled": int(_rules.get("turn_timer", 10)) > 0,
		"match_time_left": _match_time_left,
		"match_timer_enabled": int(_rules.get("match_timer", 180)) > 0,
		"final_minute": int(_rules.get("match_timer", 180)) > 0 and _match_time_left <= 60.0,
		"players": players_view,
		"my_hand": my_hand_view,
		"can_call_uno": can_call_uno,
		"catchable": catchable,
		"log_line": _log_line,
		"last_event": _last_event.duplicate(true),
		"event_history": _event_history.duplicate(true),
		"game_over": _game_over,
		"sound_id": _sound_id,
		"sounds": _sounds.duplicate(),
		"won": _game_over and (peer_id == _winner_pid or (team_mode and _teams.get(peer_id) == _winner_team)),
		"winner_title": _winner_title,
		"winner_subtitle": _winner_subtitle,
	}


# --- Client Tabletop UI Rendering (Seated First-Person POV 4-Player Card Table) ---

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
static func sound_changes(previous: Dictionary, state: Dictionary, hints_enabled: bool = true) -> Array:
	var cues: Array = []
	if int(state.get("sound_id", 0)) > int(previous.get("sound_id", 0)):
		cues.append_array(state.get("sounds", []))
	if state.get("game_over", false):
		if not previous.get("game_over", false):
			cues.append("win" if state.get("won", false) else "lose")
	elif state.get("is_my_turn", false):
		# One private prompt when the arrow appears, never on animation ticks.
		if hints_enabled and _needs_draw(state) and not _needs_draw(previous):
			cues.append("hint")
		elif not previous.get("is_my_turn", false):
			cues.append("turn")
		var turn_enabled := int(state.get("rules", {}).get("turn_timer", 10)) > 0
		if turn_enabled:
			var seconds := ceili(float(state.get("turn_time_left", 0)))
			if seconds in [1, 2, 3] and seconds != ceili(float(previous.get("turn_time_left", 0))):
				cues.append("tick")
	return cues


func apply_state(state: Dictionary) -> void:
	var had_prev_state := not latest_state.is_empty()
	var players_changed: bool = state.get("players", []) != latest_state.get("players", [])
	var catches_changed: bool = state.get("catchable", []) != latest_state.get("catchable", [])
	var result_changed: bool = state.get("game_over", false) != latest_state.get("game_over", false)
	var was_my_turn := bool(latest_state.get("is_my_turn", false))
	for cue: String in sound_changes(latest_state, state, PlayerSettings.draw_hint_arrow):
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
	var final_minute := bool(state.get("final_minute", false))

	if had_prev_state and not was_my_turn and is_my_turn and not game_over and is_inside_tree() and _fx_layer != null:
		var sz := size if (size.x >= 100.0 and size.y >= 100.0) else Vector2(1024.0, 576.0)
		_spawn_comic_burst("✨ YOUR TURN!", Color("#FFE066"), Vector2(sz.x * 0.50, sz.y * 0.62))

	var can_draw := _can_draw(state)
	var needs_draw := _needs_draw(state)
	var show_arrow := needs_draw and (PlayerSettings.draw_hint_arrow if PlayerSettings != null else true)

	# Table center glow & animated turn-direction arrows
	if active_col != _last_color_rendered or dir != _last_dir_rendered:
		_table_bg.set_accent_tint(active_color_obj)
		_center_fx.configure(dir, active_color_obj)

	# Emote button visibility from PlayerSettings
	var emotes_on := PlayerSettings.emotes_enabled if PlayerSettings != null else true
	_emote_btn.visible = emotes_on
	if not emotes_on:
		_emote_tray.visible = false

	# Top-Left HUD: Match Clock (hidden when Off) + Direction + Turn Shot Clock (hidden when Off)
	var match_cfg := int(rules.get("match_timer", 180))
	_match_clock_panel.visible = match_cfg > 0
	if match_cfg > 0:
		_client_match_time_left = float(state.get("match_time_left", 0.0))
		_update_match_clock_label(_client_match_time_left, final_minute)
	else:
		_client_match_time_left = 0.0

	if dir != _last_dir_rendered:
		_last_dir_rendered = dir
		_dir_lbl.text = "↻ CW" if dir == 1 else "↺ CCW"
		_dir_badge.add_theme_stylebox_override("panel", ThemeManager.make_button_box(
			ThemeManager.BTN_BLUE if dir == 1 else ThemeManager.BTN_PURPLE,
			ThemeManager.INK_DARK, 14, 3, 4
		))

	var turn_cfg := int(rules.get("turn_timer", 10))
	var turn_limit := int(state.get("turn_time_limit", turn_cfg))
	var turn_left := float(state.get("turn_time_left", 0.0))
	var turn_ratio := -1.0
	var turn_urgent := false
	if turn_cfg > 0 and turn_limit > 0 and not game_over:
		_timer_badge.visible = true
		var secs := maxi(0, int(ceil(turn_left)))
		turn_urgent = (secs <= 3 or final_minute)
		if secs != _last_timer_sec or final_minute != _last_timer_final:
			_last_timer_sec = secs
			_last_timer_final = final_minute
			_timer_lbl.text = ("⚡ %ds" % secs) if final_minute else ("⏱ %ds" % secs)
		if turn_urgent != _last_timer_urgent or not _timer_badge.has_theme_stylebox_override("panel"):
			_last_timer_urgent = turn_urgent
			var t_bg := ThemeManager.BTN_RED if turn_urgent else ThemeManager.BTN_YELLOW
			_timer_badge.add_theme_stylebox_override("panel", ThemeManager.make_button_box(t_bg, ThemeManager.INK_DARK, 16, 3, 4))
		turn_ratio = clampf(turn_left / float(turn_limit), 0.0, 1.0)
	else:
		_timer_badge.visible = false

	# Active Color Glossy Orb (dirty-checked to avoid per-tick StyleBox churn)
	if active_col != _last_color_rendered:
		_last_color_rendered = active_col
		var orb_sb := ThemeManager.make_button_box(active_color_obj, ThemeManager.INK_DARK, 30, 4, 4)
		orb_sb.content_margin_left = 3
		orb_sb.content_margin_right = 3
		orb_sb.content_margin_top = 3
		orb_sb.content_margin_bottom = 5
		_color_orb.add_theme_stylebox_override("panel", orb_sb)
		_color_lbl.text = active_col.to_upper()

	# Build catchable lookup map
	var catchable_list: Array = state.get("catchable", [])
	var catchable_map: Dictionary = {}
	for t in catchable_list:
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

	if players_changed or catches_changed:
		_render_opponent_seats(opponents, catchable_map)
	if catches_changed or result_changed:
		_render_catch_slam_buttons(catchable_list, game_over)

	# Animated Stack Banner with distinct penalty-size styling
	_update_stack_banner(pending_draw, game_over, rules)

	# Lower-Left Draw Deck + Pointing Arrow UX Helper (dirty-checked)
	_draw_arrow.visible = show_arrow
	_draw_hint_panel.visible = show_arrow
	if show_arrow:
		_draw_hint_lbl.text = (
			"CANNOT STACK — TAP DECK TO TAKE +%d!" % pending_draw
			if pending_draw > 0
			else "NO MATCHING CARDS — TAP DECK TO DRAW!"
		)

	var deck_cnt := int(state.get("deck_count", 0))
	var draw_key := "%d|%s|%s|%s|%d" % [deck_cnt, can_draw, needs_draw, show_arrow, pending_draw]
	if draw_key != _last_draw_deck_key:
		_last_draw_deck_key = draw_key
		_draw_card_view.configure({
			"card_back": true,
			"deck_stack": true,
			"urgent_draw": show_arrow,
			"deck_count_text": str(deck_cnt),
			"playable": can_draw,
			"min_size": Vector2(62, 86),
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
			ThemeManager.style_accent_button(_draw_pill_btn, ThemeManager.BTN_GREEN, Color.WHITE)
		else:
			_draw_pill_btn.text = "DRAW"
			ThemeManager.style_accent_button(_draw_pill_btn, ThemeManager.TABLE_WOOD_LIGHT, Color.WHITE)

	# Center Recent Thrown Cards Stack (only reconfigure when discard or active color changes)
	var recent: Array = state.get("recent_discard", [])
	if recent.is_empty():
		recent = [state.get("top_card", {"color": "Red", "value": "0"})]
	var discard_sig := recent + [{"active_col": active_col}]
	if discard_sig != _last_recent_discard:
		_last_recent_discard = discard_sig.duplicate(true)
		var rc_count := recent.size()

		_discard_prev_2.visible = rc_count >= 3
		if rc_count >= 3:
			var c2: Dictionary = recent[rc_count - 3].duplicate(true)
			c2["playable"] = false
			c2["table_card"] = true
			c2["min_size"] = Vector2(88, 124)
			_discard_prev_2.configure(c2)

		_discard_prev_1.visible = rc_count >= 2
		if rc_count >= 2:
			var c1: Dictionary = recent[rc_count - 2].duplicate(true)
			c1["playable"] = false
			c1["table_card"] = true
			c1["min_size"] = Vector2(88, 124)
			_discard_prev_1.configure(c1)

		var top: Dictionary = recent[rc_count - 1].duplicate(true)
		top["display_color"] = active_col if str(top["color"]) == "Wild" else str(top["color"])
		top["playable"] = false
		top["table_card"] = true
		top["min_size"] = Vector2(88, 124)
		_discard_card_view.configure(top)

	_log_label.text = str(state.get("log_line", ""))
	_log_panel.visible = not show_arrow
	_pass_btn.visible = is_my_turn and bool(state.get("drew_this_turn", false)) and (not game_over)

	# 5-Entry Reusable Public History Drawer
	_update_history_drawer(state.get("event_history", []))

	# Bottom Local Player Banner & Always-Clickable Turn UNO! Starburst Button (dirty-checked)
	var my_name := str(local_player.get("name", get_player_name(local_peer_id)))
	var my_col := str(local_player.get("color", "#FF6B9D"))
	var my_avatar_id := int(local_player.get("avatar_id", NetworkManager.local_avatar_id))
	var my_team := str(local_player.get("team", ""))
	var team_suffix := (" [TEAM %s]" % my_team) if not my_team.is_empty() else ""
	var my_elim := bool(local_player.get("eliminated", false))
	var my_host := bool(local_player.get("is_host", local_peer_id == 1))
	var local_av_key := "%s|%s|%d|%s|%s|%s|%d" % [my_name, my_col, my_avatar_id, my_host, is_my_turn, my_elim, my_hand.size()]
	if local_av_key != _last_local_avatar_key:
		_last_local_avatar_key = local_av_key
		_local_avatar.configure({
			"name": my_name,
			"color": my_col,
			"avatar_id": my_avatar_id,
			"is_host": my_host,
			"is_turn": is_my_turn,
			"eliminated": my_elim,
			"square_tile": true,
			"diameter": 78.0,
		})
		if is_my_turn:
			_local_name_lbl.text = "%s%s" % [my_name, team_suffix]
			ThemeManager.style_comic_label(_local_name_lbl, 15, Color("#FFE066"), 5)
		else:
			_local_name_lbl.text = "%s%s (%d)" % [my_name, team_suffix, my_hand.size()]
			ThemeManager.style_comic_label(_local_name_lbl, 14, Color.WHITE, 5)
	_avatar_by_pid[local_peer_id] = _local_avatar
	var cur_turn_pid := int(state.get("current_pid", 0))
	for av_pid in _avatar_by_pid:
		var av_node := _avatar_by_pid[av_pid] as CartoonAvatar
		if av_node != null and is_instance_valid(av_node):
			if int(av_pid) == cur_turn_pid and not game_over:
				av_node.set_turn_countdown(turn_ratio, turn_urgent)
			else:
				av_node.set_turn_countdown(-1.0, false)

	_uno_starburst_btn.set_active(bool(state.get("can_call_uno", false)))

	# Close expired Wild/Swap selections, previews, or drags safely when state shifts
	_validate_open_selections(state)

	# Winner Celebration Overlay (only rebuild when game_over transitions!)
	_result_backdrop.visible = game_over
	if result_changed or (game_over and _result_mount.get_child_count() == 0):
		clear_children(_result_mount)
		if game_over:
			var won_now := bool(state.get("won", false))
			_result_mount.add_child(make_result_banner(
				won_now,
				str(state.get("winner_title", "UNO! WINNER")),
				str(state.get("winner_subtitle", "")),
				func(): send_action({"type": "restart"})
			))
			if result_changed:
				_play_win_celebration(won_now)
				if won_now and AudioManager != null:
					AudioManager.play_voice_cue("win")

	if game_over and _arrange_mode:
		_arrange_mode = false
	if _arrange_btn != null:
		_arrange_btn.visible = (not game_over) and my_hand.size() >= 2
		_sync_arrange_button_visual()

	# Foreground Player Hand sorted by Color, Value, or preserved Manual UID order
	var display_hand := _sort_and_reconcile_hand(my_hand)
	# Timer snapshots arrive every 0.5s. Removing a pressed button before
	# release loses the tap. Compare the full sorted view, including playability.
	if display_hand != _cached_hand_cards:
		_cached_hand_cards = display_hand
		_rebuild_local_hand_fan()

	# Trigger Juicy In-Game Animations for newly received game events!
	var ev: Dictionary = state.get("last_event", {})
	var seq := int(ev.get("seq", 0))
	if seq > 0 and seq != _last_played_seq:
		_last_played_seq = seq
		_play_event_animation(ev)


func _update_history_drawer(history: Array) -> void:
	if _history_labels.is_empty():
		return
	var last_seq := int(history[history.size() - 1].get("seq", 0)) if not history.is_empty() else 0
	var key := "%d:%d" % [history.size(), last_seq]
	if key == _last_history_key:
		return
	_last_history_key = key
	var count := mini(history.size(), _history_labels.size())
	var start := history.size() - count
	for i in range(_history_labels.size()):
		var lbl := _history_labels[i] as Label
		if i < count:
			var item: Dictionary = history[start + i]
			lbl.text = "#%d %s" % [int(item.get("seq", i + 1)), str(item.get("summary", ""))]
			lbl.visible = true
		else:
			lbl.text = ""
			lbl.visible = false


func _update_stack_banner(pending_draw: int, game_over: bool, rules: Dictionary) -> void:
	var visible_now := pending_draw > 0 and not game_over
	_stack_banner.visible = visible_now
	if not visible_now:
		_last_pending_draw = 0
		return
	if pending_draw != _last_pending_draw:
		var increased := pending_draw > _last_pending_draw
		_last_pending_draw = pending_draw
		var stk_mode := str(rules.get("stacking", "off"))
		var banner_bg := ThemeManager.BTN_ORANGE
		var prefix := "💥 DRAW STACK +%d!" % pending_draw
		if pending_draw >= 6:
			banner_bg = ThemeManager.BTN_PURPLE
			prefix = "☠ MASSIVE STACK +%d!!" % pending_draw
		elif pending_draw >= 4:
			banner_bg = ThemeManager.BTN_RED
			prefix = "🔥 HEAVY STACK +%d!" % pending_draw
		_stack_banner.add_theme_stylebox_override("panel", ThemeManager.make_button_box(banner_bg, ThemeManager.BTN_YELLOW, 14, 3, 3))
		_stack_lbl.text = "%s %s" % [
			prefix,
			"Stack or tap DRAW!" if stk_mode != "off" else "Tap DRAW to take %d!" % pending_draw
		]
		if increased and is_inside_tree() and not _is_reduced_motion():
			_stack_banner.pivot_offset = _stack_banner.size * 0.5
			var tw := _stack_banner.create_tween()
			var peak := 1.24 if pending_draw >= 6 else (1.16 if pending_draw >= 4 else 1.10)
			tw.tween_property(_stack_banner, "scale", Vector2(peak, peak), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(_stack_banner, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_SINE)


func _is_reduced_motion() -> bool:
	return PlayerSettings != null and PlayerSettings.reduced_motion


func _play_win_celebration(won: bool) -> void:
	if not is_inside_tree() or _fx_layer == null:
		return
	var sz := size if (size.x >= 100.0 and size.y >= 100.0) else Vector2(1024.0, 576.0)
	if _is_reduced_motion():
		var halo := Panel.new()
		halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1.0, 0.88, 0.30, 0.14) if won else Color(0.25, 0.45, 0.85, 0.12)
		sb.set_corner_radius_all(0)
		halo.add_theme_stylebox_override("panel", sb)
		halo.size = sz
		_fx_layer.add_child(halo)
		var tw := halo.create_tween()
		tw.tween_property(halo, "modulate:a", 0.0, 0.65).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(halo.queue_free)
		return
	var palette := [Color("#FFD43B"), Color("#36C94E"), Color("#2398F2"), Color("#FF6B9D"), Color("#FF941A")] if won else [Color("#4DABF7"), Color("#A5D8FF"), Color("#FFD43B")]
	var pieces := 16 if won else 8
	for i in range(pieces):
		var dot := ColorRect.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.color = palette[i % palette.size()]
		dot.size = Vector2(10, 10)
		dot.pivot_offset = Vector2(5, 5)
		var start_x := sz.x * (0.14 + 0.72 * (float(i) / float(maxi(1, pieces - 1))))
		dot.position = Vector2(start_x, -16.0 - float((i % 4) * 18))
		_fx_layer.add_child(dot)
		var tw := dot.create_tween()
		tw.tween_interval(0.05 * float(i % 5))
		tw.set_parallel(true)
		tw.tween_property(dot, "position:y", sz.y * 0.72 + float((i % 3) * 35), 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(dot, "rotation_degrees", 240.0 if (i % 2) == 0 else -240.0, 1.15)
		tw.tween_property(dot, "modulate:a", 0.0, 1.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(dot.queue_free)


func _render_catch_slam_buttons(catchable_list: Array, game_over: bool) -> void:
	clear_children(_catch_overlay_box)
	if game_over or catchable_list.is_empty():
		return
	for target in catchable_list:
		var tpid := int(target["pid"])
		var tname := str(target.get("name", "PLAYER")).to_upper()
		var slam_btn := Button.new()
		slam_btn.text = "🚨 CATCH %s! +2" % tname
		slam_btn.custom_minimum_size = Vector2(210, 50)
		slam_btn.add_theme_font_size_override("font_size", 17)
		ThemeManager.style_accent_button(slam_btn, ThemeManager.BTN_RED, Color("#FFE066"))
		slam_btn.add_theme_stylebox_override("normal", ThemeManager.make_button_box(ThemeManager.BTN_RED, ThemeManager.BTN_YELLOW, 18, 4, 6))
		AudioManager.set_button_cue(slam_btn, "")
		slam_btn.pressed.connect(func():
			if PlayerSettings != null:
				PlayerSettings.vibrate(40)
			send_action({"type": "catch_uno", "target_pid": tpid})
		)
		_catch_overlay_box.add_child(slam_btn)
		if is_inside_tree() and not _is_reduced_motion():
			slam_btn.pivot_offset = Vector2(105, 25)
			var tw := slam_btn.create_tween().set_loops()
			tw.tween_property(slam_btn, "scale", Vector2(1.06, 1.06), 0.42).set_trans(Tween.TRANS_SINE)
			tw.tween_property(slam_btn, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_SINE)


func _render_opponent_seats(opponents: Array, catchable_map: Dictionary) -> void:
	var incoming_pids: Array = []
	for p in opponents:
		incoming_pids.append(int(p.get("pid", 0)))

	# Reuse existing opponent seat nodes in-place when seat membership/order has not changed!
	if incoming_pids == _opponent_seat_order and not _opponent_seat_widgets.is_empty():
		var all_valid := true
		for pid in incoming_pids:
			if not _opponent_seat_widgets.has(pid) or not is_instance_valid(_opponent_seat_widgets[pid]["root"]):
				all_valid = false
				break
		if all_valid:
			for p in opponents:
				var pid := int(p.get("pid", 0))
				_update_opponent_seat_widget(_opponent_seat_widgets[pid], p, catchable_map.has(pid))
			return

	clear_children(_seat_left_box)
	clear_children(_seat_top_box)
	clear_children(_seat_right_box)
	_avatar_by_pid.clear()
	_seat_side_by_pid.clear()
	_seat_side_by_pid[local_peer_id] = "bottom"
	_opponent_seat_widgets.clear()
	_opponent_seat_order = incoming_pids.duplicate()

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
		left_list.append(opponents[0])
		top_list.append(opponents[1])
		right_list.append(opponents[2])
	else:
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
		var pid := int(p["pid"])
		_seat_side_by_pid[pid] = "left"
		var w := _build_opponent_seat_widget(p, "left", false, catchable_map.has(pid))
		_opponent_seat_widgets[pid] = w
		_seat_left_box.add_child(w["root"])
	for p in top_list:
		var pid := int(p["pid"])
		_seat_side_by_pid[pid] = "top"
		var compact := _seat_top_box.get_child_count() >= 1
		var w := _build_opponent_seat_widget(p, "top", compact, catchable_map.has(pid))
		_opponent_seat_widgets[pid] = w
		_seat_top_box.add_child(w["root"])
	for p in right_list:
		var pid := int(p["pid"])
		_seat_side_by_pid[pid] = "right"
		var w := _build_opponent_seat_widget(p, "right", false, catchable_map.has(pid))
		_opponent_seat_widgets[pid] = w
		_seat_right_box.add_child(w["root"])


func _build_opponent_seat_widget(p: Dictionary, side: String, compact: bool, is_catchable: bool) -> Dictionary:
	var pid := int(p.get("pid", 0))
	var av := CartoonAvatar.new()

	var avatar_col := VBoxContainer.new()
	avatar_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_col.alignment = BoxContainer.ALIGNMENT_CENTER
	avatar_col.add_theme_constant_override("separation", 2)

	var status_badge := ThemeManager.make_badge("UNO!!", ThemeManager.BTN_RED, Color("#FFE066"))
	status_badge.visible = false
	var status_lbl := status_badge.get_child(0) as Label
	avatar_col.add_child(status_badge)

	var av_wrap := CenterContainer.new()
	av_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	av_wrap.add_child(av)
	avatar_col.add_child(av_wrap)

	var nlbl := Label.new()
	nlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	avatar_col.add_child(nlbl)

	var fan_data := _create_reusable_opponent_fan(side)
	var fan: Control = fan_data["holder"]

	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	if side == "right":
		h.add_child(fan)
		h.add_child(avatar_col)
	else:
		h.add_child(avatar_col)
		h.add_child(fan)

	var widget := {
		"pid": pid,
		"root": h,
		"avatar": av,
		"name_lbl": nlbl,
		"status_badge": status_badge,
		"status_lbl": status_lbl,
		"fan_cards": fan_data["cards"],
		"side": side,
		"compact": compact,
		"last_shown": -1,
		"last_turn": false,
		"last_key": "",
	}
	_update_opponent_seat_widget(widget, p, is_catchable)
	return widget


func _update_opponent_seat_widget(w: Dictionary, p: Dictionary, is_catchable: bool) -> void:
	var pid := int(p.get("pid", 0))
	var pname := str(p.get("name", "Player"))
	var cnt := int(p.get("card_count", 0))
	var is_turn := bool(p.get("is_turn", false))
	var elim := bool(p.get("eliminated", false))
	var uno_safe := bool(p.get("uno_safe", false))
	var team_str := str(p.get("team", ""))
	var is_bot_p := bool(p.get("is_bot", false))
	var av: CartoonAvatar = w["avatar"]
	_avatar_by_pid[pid] = av

	var key := "%s|%d|%s|%s|%s|%s|%s" % [pname, cnt, is_turn, elim, uno_safe, team_str, is_catchable]
	if key == str(w["last_key"]):
		return
	w["last_key"] = key

	var compact := bool(w["compact"])
	av.configure({
		"name": pname,
		"color": str(p.get("color", "#2398F2")),
		"avatar_id": int(p.get("avatar_id", 5 if is_bot_p else 0)),
		"is_bot": is_bot_p,
		"is_host": bool(p.get("is_host", false)),
		"is_turn": is_turn,
		"danger_alert": is_catchable,
		"eliminated": elim,
		"square_tile": true,
		"card_count": 0 if elim else cnt,
		"diameter": 68.0 if not compact else 54.0,
	})
	var rem_skip := int(_skip_flash_until_by_pid.get(pid, 0)) - Time.get_ticks_msec()
	if rem_skip > 0:
		av.skip_flash = float(rem_skip) / 1000.0

	var status_badge: PanelContainer = w["status_badge"]
	var status_lbl: Label = w["status_lbl"]
	if is_catchable:
		status_lbl.text = "FORGOT UNO!"
		status_badge.visible = true
	elif not elim and cnt == 1 and uno_safe:
		status_lbl.text = "UNO!!"
		status_badge.visible = true
	else:
		status_badge.visible = false

	var team_tag := (" [%s]" % team_str) if not team_str.is_empty() else ""
	var nlbl: Label = w["name_lbl"]
	nlbl.text = "%s%s%s" % [pname, team_tag, " (OUT)" if elim else ""]
	ThemeManager.style_comic_label(nlbl, 14, Color("#FFE066") if is_turn else Color.WHITE, 5)

	var shown := mini(0 if elim else cnt, 7)
	if shown != int(w["last_shown"]):
		w["last_shown"] = shown
		_layout_reusable_opponent_fan(w["fan_cards"], shown, str(w["side"]))


func _create_reusable_opponent_fan(side: String) -> Dictionary:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.custom_minimum_size = Vector2(150, 52) if side == "top" else Vector2(72, 134)
	var cards: Array = []
	for _i in range(7):
		var c := UnoCardView.new()
		c.visible = false
		c.configure({"mini_back": true, "min_size": Vector2(36.0, 50.0)})
		c.pivot_offset = Vector2(18.0, 25.0)
		holder.add_child(c)
		cards.append(c)
	return {"holder": holder, "cards": cards}


func _layout_reusable_opponent_fan(cards: Array, shown: int, side: String) -> void:
	for i in range(cards.size()):
		var c := cards[i] as UnoCardView
		c.visible = i < shown
	if shown <= 0:
		return
	var cw := 36.0
	var ch := 50.0
	var mid := float(shown - 1) * 0.5
	if side == "top":
		var step := minf(22.0, 108.0 / maxf(1.0, float(shown - 1))) if shown > 1 else 0.0
		var total_w := cw + step * float(shown - 1)
		var start_x := (150.0 - total_w) * 0.5
		for i in range(shown):
			var c := cards[i] as UnoCardView
			var d := float(i) - mid
			c.position = Vector2(start_x + float(i) * step, 1.0 + absf(d) * 2.0)
			c.rotation_degrees = d * 6.0
		return
	var step_y := minf(18.0, 84.0 / maxf(1.0, float(shown - 1))) if shown > 1 else 0.0
	var total_h := ch + step_y * float(shown - 1)
	var start_y := (134.0 - total_h) * 0.5
	var base_rot := 84.0 if side == "left" else -84.0
	for i in range(shown):
		var c := cards[i] as UnoCardView
		var d := float(i) - mid
		var arc_x := (16.0 - absf(d) * 2.5) if side == "left" else (16.0 + absf(d) * 2.5)
		c.position = Vector2(arc_x, start_y + float(i) * step_y)
		c.rotation_degrees = base_rot + d * (6.5 if side == "left" else -6.5)


func _sync_arrange_button_visual() -> void:
	if _arrange_btn == null:
		return
	var state_code := 1 if _arrange_mode else 0
	if state_code == _last_arrange_btn_state:
		return
	_last_arrange_btn_state = state_code
	if _arrange_mode:
		_arrange_btn.text = "✓ DONE"
		ThemeManager.style_accent_button(_arrange_btn, ThemeManager.BTN_GREEN, Color.WHITE)
	else:
		_arrange_btn.text = "⇅ ARRANGE"
		ThemeManager.style_outline_button(_arrange_btn, ThemeManager.INK_DARK)


func set_arrange_mode(enabled: bool) -> void:
	if _arrange_mode == enabled:
		return
	_arrange_mode = enabled
	_hide_card_preview()
	_cancel_active_drag()
	if _arrange_mode:
		# Seed manual UID order from the current visual order so entering Arrange never jumps cards.
		var seeded: Array = []
		for c in _cached_hand_cards:
			var uid := int(c.get("uid", 0))
			if uid > 0 and not seeded.has(uid):
				seeded.append(uid)
		if not seeded.is_empty():
			_manual_hand_order = seeded
		if PlayerSettings != null and PlayerSettings.hand_sort_mode != "manual":
			PlayerSettings.set_pref("hand_sort_mode", "manual")
	_sync_arrange_button_visual()
	if not latest_state.is_empty():
		_cached_hand_cards = _sort_and_reconcile_hand(latest_state.get("my_hand", []))
		_rebuild_local_hand_fan()


func _reconcile_manual_order(my_hand: Array) -> void:
	var present: Dictionary = {}
	var incoming_uids: Array = []
	for c in my_hand:
		var uid := int(c.get("uid", 0))
		if uid > 0:
			present[uid] = true
			incoming_uids.append(uid)
	var kept: Array = []
	for uid in _manual_hand_order:
		if present.has(uid) and not kept.has(uid):
			kept.append(uid)
	for uid in incoming_uids:
		if not kept.has(uid):
			kept.append(uid)
	_manual_hand_order = kept


func _sort_and_reconcile_hand(my_hand: Array) -> Array:
	var display_hand := my_hand.duplicate(true)
	_reconcile_manual_order(display_hand)
	var sort_mode := PlayerSettings.hand_sort_mode if PlayerSettings != null else "color"
	if sort_mode == "manual":
		var pos_by_uid: Dictionary = {}
		for i in range(_manual_hand_order.size()):
			pos_by_uid[int(_manual_hand_order[i])] = i
		display_hand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var pa := int(pos_by_uid.get(int(a.get("uid", 0)), 999999))
			var pb := int(pos_by_uid.get(int(b.get("uid", 0)), 999999))
			if pa != pb:
				return pa < pb
			return int(a.get("card_index", 0)) < int(b.get("card_index", 0))
		)
	elif sort_mode == "value":
		display_hand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var va := int(VALUE_SORT_ORDER.get(str(a.get("value", "")), 99))
			var vb := int(VALUE_SORT_ORDER.get(str(b.get("value", "")), 99))
			if va != vb:
				return va < vb
			var ca := int(COLOR_SORT_ORDER.get(str(a.get("color", "Wild")), 4))
			var cb := int(COLOR_SORT_ORDER.get(str(b.get("color", "Wild")), 4))
			if ca != cb:
				return ca < cb
			return int(a.get("uid", 0)) < int(b.get("uid", 0))
		)
	else:
		display_hand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ca := int(COLOR_SORT_ORDER.get(str(a.get("color", "Wild")), 4))
			var cb := int(COLOR_SORT_ORDER.get(str(b.get("color", "Wild")), 4))
			if ca != cb:
				return ca < cb
			var va := int(VALUE_SORT_ORDER.get(str(a.get("value", "")), 99))
			var vb := int(VALUE_SORT_ORDER.get(str(b.get("value", "")), 99))
			if va != vb:
				return va < vb
			return int(a.get("uid", 0)) < int(b.get("uid", 0))
		)
	return display_hand


func reorder_manual_card(card_uid: int, target_index: int) -> bool:
	var cur_idx := _manual_hand_order.find(card_uid)
	if cur_idx == -1 or _manual_hand_order.size() < 2:
		return false
	var clamped := clampi(target_index, 0, _manual_hand_order.size() - 1)
	if clamped == cur_idx:
		return false
	_manual_hand_order.remove_at(cur_idx)
	_manual_hand_order.insert(clamped, card_uid)
	if PlayerSettings != null and PlayerSettings.hand_sort_mode != "manual":
		PlayerSettings.set_pref("hand_sort_mode", "manual")
	if not latest_state.is_empty():
		_cached_hand_cards = _sort_and_reconcile_hand(latest_state.get("my_hand", []))
		_rebuild_local_hand_fan()
	return true


func _compute_arrange_drop_index(global_pos: Vector2) -> int:
	var cards := _hand_fan_stage.get_children()
	if cards.is_empty():
		return 0
	var local_x := global_pos.x - _hand_fan_stage.get_global_rect().position.x
	var best_idx := 0
	var best_dist := INF
	for i in range(cards.size()):
		var cv := cards[i] as UnoCardView
		if cv == null:
			continue
		var cx := cv.position.x + cv.size.x * 0.5
		var d := absf(local_x - cx)
		if d < best_dist:
			best_dist = d
			best_idx = i
	return best_idx


func _rebuild_local_hand_fan() -> void:
	clear_children(_hand_fan_stage)
	var scrollable := _cached_hand_cards.size() > HAND_SCROLL_THRESHOLD
	for c in _cached_hand_cards:
		var cv := UnoCardView.new()
		var c_cfg: Dictionary = c.duplicate(true)
		c_cfg["hand_card"] = true
		c_cfg["scrollable"] = scrollable
		c_cfg["arrange_mode"] = _arrange_mode
		c_cfg["min_size"] = Vector2(102, 146)
		cv.configure(c_cfg)
		cv.card_pressed.connect(_on_hand_card_tapped)
		cv.card_preview_started.connect(_on_card_preview_started)
		cv.card_preview_ended.connect(_on_card_preview_ended)
		cv.card_drag_started.connect(_on_card_drag_started)
		cv.card_drag_moved.connect(_on_card_drag_moved)
		cv.card_drag_ended.connect(_on_card_drag_ended)
		cv.card_scroll_delta.connect(_scroll_hand_by)
		_hand_fan_stage.add_child(cv)
	_layout_local_hand_fan(true)


func _scroll_hand_by(dx: float) -> void:
	if _hand_max_scroll <= 0.0:
		return
	var next_scroll := clampf(_hand_scroll_x - dx, 0.0, _hand_max_scroll)
	if is_equal_approx(next_scroll, _hand_scroll_x):
		return
	_hand_scroll_x = next_scroll
	_layout_local_hand_fan(false)


func _layout_local_hand_fan(animate_pop: bool = false) -> void:
	var cards := _hand_fan_stage.get_children()
	var n := cards.size()
	if n == 0:
		_hand_scroll_x = 0.0
		_hand_max_scroll = 0.0
		if _hand_scroll_left_btn != null:
			_hand_scroll_left_btn.visible = false
		if _hand_scroll_right_btn != null:
			_hand_scroll_right_btn.visible = false
		return
	var stage_w := _hand_fan_stage.size.x
	var stage_h := _hand_fan_stage.size.y
	if stage_w < 100.0:
		stage_w = 640.0
	if stage_h < 70.0:
		stage_h = 215.0

	var scrollable := n > HAND_SCROLL_THRESHOLD
	if scrollable:
		var cw := 94.0
		var ch := 134.0
		var step := 68.0
		var total_w := cw + step * float(n - 1)
		_hand_max_scroll = maxf(0.0, total_w - stage_w + 16.0)
		_hand_scroll_x = clampf(_hand_scroll_x, 0.0, _hand_max_scroll)
		var base_y := maxf(32.0, stage_h - ch + 14.0)
		for i in range(n):
			var cv := cards[i] as UnoCardView
			if cv == null:
				continue
			var playable := bool(cv.card_data.get("playable", false))
			var lift := -28.0 if playable else 6.0
			var x := 8.0 + float(i) * step - _hand_scroll_x
			var target_pos := Vector2(x, base_y + lift)
			cv.custom_minimum_size = Vector2(cw, ch)
			cv.size = Vector2(cw, ch)
			cv.pivot_offset = Vector2(cw * 0.5, ch * 0.65)
			cv.rotation_degrees = 0.0
			cv.z_index = i + (30 if playable else 0)
			cv.position = target_pos
			var in_bounds := (x + cw >= -8.0) and (x <= stage_w + 8.0)
			cv.visible = in_bounds
		if _hand_scroll_left_btn != null:
			_hand_scroll_left_btn.visible = _hand_max_scroll > 1.0
			_hand_scroll_left_btn.disabled = _hand_scroll_x <= 1.0
		if _hand_scroll_right_btn != null:
			_hand_scroll_right_btn.visible = _hand_max_scroll > 1.0
			_hand_scroll_right_btn.disabled = _hand_scroll_x >= _hand_max_scroll - 1.0
		return

	_hand_scroll_x = 0.0
	_hand_max_scroll = 0.0
	if _hand_scroll_left_btn != null:
		_hand_scroll_left_btn.visible = false
	if _hand_scroll_right_btn != null:
		_hand_scroll_right_btn.visible = false

	# Giant close-up foreground cards seated right at the bottom edge
	# Playable cards clearly pop UP higher than unplayable cards for instant scannability!
	var cw := 104.0
	var ch := 148.0
	if n > 10:
		cw = 88.0
		ch = 126.0

	var max_span := stage_w - cw - 12.0
	var step := minf(cw * 0.72, max_span / maxf(1.0, float(n - 1))) if n > 1 else 0.0
	var total_w := cw + step * float(n - 1)
	var start_x := (stage_w - total_w) * 0.5
	var mid := float(n - 1) * 0.5
	var base_y := maxf(30.0, stage_h - ch + 18.0)

	for i in range(n):
		var cv := cards[i] as UnoCardView
		if cv == null:
			continue
		cv.visible = true
		var norm := (float(i) - mid) / maxf(1.0, mid) if n > 1 else 0.0
		var playable := bool(cv.card_data.get("playable", false))
		var arc_drop := norm * norm * 14.0
		var lift := -34.0 if playable else 4.0
		var target_pos := Vector2(start_x + float(i) * step, base_y + arc_drop + lift)
		cv.custom_minimum_size = Vector2(cw, ch)
		cv.size = Vector2(cw, ch)
		cv.pivot_offset = Vector2(cw * 0.5, ch * 0.65)
		cv.rotation_degrees = norm * minf(11.0, float(n) * 1.8)
		cv.z_index = i + (20 if playable else 0)
		if animate_pop and playable and is_inside_tree():
			cv.position = target_pos + Vector2(0, 14.0)
			var tw := cv.create_tween()
			tw.tween_property(cv, "position", target_pos, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			cv.position = target_pos


func _describe_card_for_preview(card: Dictionary) -> String:
	var col := str(card.get("color", "Red"))
	var val := str(card.get("value", "0"))
	var playable := bool(card.get("playable", false))
	var status := "Playable now" if playable else "Not playable right now"
	if bool(card.get("jump_in", false)):
		status = "JUMP-IN ready! Exact match out of turn"
	match val:
		"SKIP":
			return "%s SKIP — Skips the next player (%s)" % [col, status]
		"REVERSE":
			return "%s REVERSE — Flips turn direction (%s)" % [col, status]
		"DRAW2":
			return "%s +2 — Next player draws 2 (%s)" % [col, status]
		"WILD":
			return "WILD — Choose the active color (%s)" % status
		"WILD4":
			return "WILD +4 — Pick color & add +4 (%s)" % status
		"WILD6":
			return "WILD +6 — Pick color & add +6 (%s)" % status
		"WILD10":
			return "WILD +10 — Pick color & add +10 (%s)" % status
		"SKIP_ALL":
			return "%s SKIP ALL — Everyone skipped, go again! (%s)" % [col, status]
		"DISCARD_ALL":
			return "%s DUMP ALL — Discard every %s card (%s)" % [col, col, status]
		_:
			return "%s %s (%s)" % [col, val, status]


func _on_card_preview_started(card: Dictionary, _view: UnoCardView) -> void:
	if _preview_overlay == null or _preview_card_view == null:
		return
	_preview_card_uid = int(card.get("uid", 0))
	var cfg := card.duplicate(true)
	cfg["hand_card"] = false
	cfg["table_card"] = true
	cfg["playable"] = false
	cfg["min_size"] = Vector2(146, 208)
	_preview_card_view.configure(cfg)
	if _preview_desc_lbl != null:
		_preview_desc_lbl.text = _describe_card_for_preview(card)
	_preview_overlay.visible = true


func _on_card_preview_ended(_card: Dictionary, _view: UnoCardView) -> void:
	_hide_card_preview()


func _hide_card_preview() -> void:
	_preview_card_uid = 0
	if _preview_overlay != null:
		_preview_overlay.visible = false


func is_in_discard_drop_zone(global_pos: Vector2) -> bool:
	if _discard_stage != null and is_inside_tree():
		var disc_rect := _discard_stage.get_global_rect().grow(64.0)
		if disc_rect.size.x > 10.0 and disc_rect.has_point(global_pos):
			return true
	if _hand_fan_stage != null and is_inside_tree():
		var fan_rect := _hand_fan_stage.get_global_rect()
		if fan_rect.size.y > 10.0 and global_pos.y < fan_rect.position.y - 16.0:
			return true
	var sz := size if (size.x >= 100.0 and size.y >= 100.0) else Vector2(1024.0, 576.0)
	return global_pos.y < sz.y * 0.60


func _on_card_drag_started(card: Dictionary, view: UnoCardView, global_pos: Vector2) -> void:
	_hide_card_preview()
	_dragging_card_data = card.duplicate(true)
	_dragging_card_view = view
	if view != null and is_instance_valid(view):
		view.modulate.a = 0.35
	if _drag_ghost != null:
		var cfg := card.duplicate(true)
		cfg["hand_card"] = false
		cfg["table_card"] = true
		cfg["playable"] = not _arrange_mode
		cfg["arrange_mode"] = _arrange_mode
		cfg["min_size"] = Vector2(96, 138)
		_drag_ghost.configure(cfg)
		_drag_ghost.size = Vector2(96, 138)
		_drag_ghost.global_position = global_pos - _drag_ghost.size * 0.5
		_drag_ghost.visible = true
	if _discard_drop_ring != null:
		_discard_drop_ring.visible = not _arrange_mode
		if not _arrange_mode:
			_update_drop_ring_visual(is_in_discard_drop_zone(global_pos))


func _on_card_drag_moved(_card: Dictionary, _view: UnoCardView, global_pos: Vector2) -> void:
	if _drag_ghost != null and _drag_ghost.visible:
		_drag_ghost.global_position = global_pos - _drag_ghost.size * 0.5
	if not _arrange_mode and _discard_drop_ring != null and _discard_drop_ring.visible:
		_update_drop_ring_visual(is_in_discard_drop_zone(global_pos))


func _on_card_drag_ended(card: Dictionary, view: UnoCardView, global_pos: Vector2) -> void:
	if _arrange_mode:
		var target_idx := _compute_arrange_drop_index(global_pos)
		var card_uid := int(card.get("uid", 0))
		_cancel_active_drag()
		reorder_manual_card(card_uid, target_idx)
		return
	var dropped_in_zone := is_in_discard_drop_zone(global_pos)
	var was_playable := bool(card.get("playable", false))
	_cancel_active_drag()
	if view != null and is_instance_valid(view):
		view.modulate.a = 1.0
	if dropped_in_zone and was_playable:
		_on_hand_card_tapped(card)


func _cancel_active_drag() -> void:
	if _dragging_card_view != null and is_instance_valid(_dragging_card_view):
		_dragging_card_view.modulate.a = 1.0
	_dragging_card_view = null
	_dragging_card_data = {}
	if _drag_ghost != null:
		_drag_ghost.visible = false
	if _discard_drop_ring != null:
		_discard_drop_ring.visible = false


func _update_drop_ring_visual(hot: bool) -> void:
	if _discard_drop_ring == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.22, 0.90, 0.45, 0.28) if hot else Color(1.0, 0.85, 0.20, 0.12)
	sb.border_color = Color("#36C94E") if hot else Color("#FFE066")
	sb.set_border_width_all(5 if hot else 3)
	sb.set_corner_radius_all(28)
	_discard_drop_ring.add_theme_stylebox_override("panel", sb)


func _find_hand_card_in_state(state: Dictionary, card_uid: int) -> Dictionary:
	for c in state.get("my_hand", []):
		if int(c.get("uid", 0)) == card_uid:
			return c
	return {}


func _validate_open_selections(state: Dictionary) -> void:
	var game_over := bool(state.get("game_over", false))
	var cur_round := int(state.get("round_id", 0))
	if _pending_wild_card_index >= 0 or _pending_wild_card_uid > 0:
		var valid_wild := not game_over and (_pending_wild_round_id == 0 or _pending_wild_round_id == cur_round)
		if valid_wild and _pending_wild_card_uid > 0:
			var c := _find_hand_card_in_state(state, _pending_wild_card_uid)
			valid_wild = (not c.is_empty()) and bool(c.get("playable", false))
		elif valid_wild:
			valid_wild = bool(state.get("is_my_turn", false))
		if not valid_wild:
			_close_choice_modal()
	if _pending_swap_card_index >= 0 or _pending_swap_card_uid > 0:
		var valid_swap := not game_over and (_pending_swap_round_id == 0 or _pending_swap_round_id == cur_round) and not _get_swap_targets().is_empty()
		if valid_swap and _pending_swap_card_uid > 0:
			var c := _find_hand_card_in_state(state, _pending_swap_card_uid)
			valid_swap = (not c.is_empty()) and bool(c.get("playable", false))
		elif valid_swap:
			valid_swap = bool(state.get("is_my_turn", false))
		if not valid_swap:
			_close_choice_modal()
	if _preview_card_uid > 0:
		if game_over or _find_hand_card_in_state(state, _preview_card_uid).is_empty():
			_hide_card_preview()
	if not _dragging_card_data.is_empty():
		var duid := int(_dragging_card_data.get("uid", 0))
		if game_over or (duid > 0 and _find_hand_card_in_state(state, duid).is_empty()):
			_cancel_active_drag()


# --- In-Game Emotes & Juicy Seat-Targeted Action Animations + SFX ---

func _on_pick_emote(emoji: String) -> void:
	_emote_tray.visible = false
	var now := Time.get_ticks_msec()
	if now < _emote_cooldown_until:
		return
	_emote_cooldown_until = now + 900
	if PlayerSettings != null:
		PlayerSettings.vibrate(18)
	NetworkManager.send_emote(emoji)


func _on_emote_received(sender_id: int, emote_id: String) -> void:
	if PlayerSettings != null and not PlayerSettings.emotes_enabled:
		return
	if not is_inside_tree() or _fx_layer == null:
		return
	# Play only on receipt, including the sender's local broadcast.
	if not EMOTE_SOUNDS.has(emote_id):
		return
	AudioManager.play(EMOTE_SOUNDS[emote_id])
	var anchor_pos := _get_seat_anchor_pos(sender_id)
	var bubble := PanelContainer.new()
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := ThemeManager.make_cartoon_panel(Color.WHITE, ThemeManager.INK_DARK, 18, 3, 6, 4)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	bubble.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.text = emote_id
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 28)
	bubble.add_child(lbl)

	bubble.position = anchor_pos - Vector2(28, 42)
	bubble.pivot_offset = Vector2(28, 28)
	bubble.scale = Vector2(0.2, 0.2)
	_fx_layer.add_child(bubble)

	var tw := bubble.create_tween()
	tw.tween_property(bubble, "scale", Vector2(1.15, 1.15), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(bubble, "scale", Vector2.ONE, 0.10)
	tw.tween_interval(1.65)
	tw.parallel().tween_property(bubble, "position:y", bubble.position.y - 22.0, 0.45)
	tw.parallel().tween_property(bubble, "modulate:a", 0.0, 0.45)
	tw.tween_callback(bubble.queue_free)


func _get_seat_anchor_pos(pid: int) -> Vector2:
	var sz := size
	if sz.x < 100.0 or sz.y < 100.0:
		sz = Vector2(1024.0, 576.0)
	var side := str(_seat_side_by_pid.get(pid, "top"))
	match side:
		"bottom":
			return Vector2(sz.x * 0.16, sz.y * 0.84)
		"left":
			return Vector2(sz.x * 0.11, sz.y * 0.43)
		"right":
			return Vector2(sz.x * 0.89, sz.y * 0.43)
		_:
			return Vector2(sz.x * 0.44, sz.y * 0.14)


func _play_event_animation(ev: Dictionary) -> void:
	if not is_inside_tree() or _fx_layer == null:
		return
	var sz := size
	if sz.x < 100.0 or sz.y < 100.0:
		sz = Vector2(1024.0, 576.0)
	var center_pos := Vector2(sz.x * 0.49, sz.y * 0.46)
	var deck_pos := Vector2(204.0, 96.0)
	var ev_type := str(ev.get("type", ""))
	var actor_pid := int(ev.get("actor_pid", 1))
	var actor_pos := _get_seat_anchor_pos(actor_pid)
	var victim_pid := int(ev.get("victim_pid", 0))
	var victim_name := str(ev.get("victim_name", "")).to_upper()
	var victim_pos := _get_seat_anchor_pos(victim_pid) if victim_pid != 0 else center_pos

	match ev_type:
		"final_minute":
			if AudioManager != null:
				AudioManager.play("catch_alarm")
			_spawn_shockwave(center_pos, Color("#FF2A4B"), false)
			_spawn_comic_burst(str(ev.get("message", "🔥 FINAL MINUTE!")), Color("#FFE066"), center_pos - Vector2(0, 44))
			_micro_shake()

		"play_card":
			var card: Dictionary = ev.get("card", {})
			var val := str(ev.get("value", ""))
			var col_name := str(ev.get("color", "Red"))
			var col := Color(str(COLOR_HEX.get(col_name, "#EF3030")))
			var throw_from := Vector2(sz.x * 0.52, sz.y * 0.86) if actor_pid == local_peer_id else actor_pos
			_animate_flying_card(throw_from, center_pos, card, false, 0.0)
			_animate_center_pop()
			if AudioManager != null:
				AudioManager.play("whoosh")
			if PlayerSettings != null and actor_pid == local_peer_id:
				PlayerSettings.vibrate(22)

			if bool(ev.get("jump_in", false)):
				if AudioManager != null:
					AudioManager.play_voice_cue("jump_in")
				_spawn_shockwave(center_pos, Color("#FFE066"), false)
				_spawn_comic_burst("⚡ JUMP-IN!", Color("#FFE066"), center_pos)
				_micro_shake(0.9)
			elif val == "REVERSE":
				if AudioManager != null:
					AudioManager.play("reverse_spin")
				if _center_fx != null:
					_center_fx.boost_reverse()
				_spawn_shockwave(center_pos, col, false)
				_spawn_comic_burst("⇄ REVERSED!", Color("#4DABF7"), center_pos - Vector2(0, 48))
			elif val == "SKIP":
				if AudioManager != null:
					AudioManager.play("skip_slam")
				_skip_flash_until_by_pid[victim_pid] = Time.get_ticks_msec() + 1350
				if _avatar_by_pid.has(victim_pid) and is_instance_valid(_avatar_by_pid[victim_pid]):
					(_avatar_by_pid[victim_pid] as CartoonAvatar).trigger_skip_flash()
				_spawn_shockwave(victim_pos, Color("#FF3B3B"), false)
				var skip_txt := "🚫 %s SKIPPED!" % victim_name if not victim_name.is_empty() else "🚫 SKIPPED!"
				_spawn_comic_burst(skip_txt, Color("#FF4D4F"), victim_pos.lerp(center_pos, 0.35))
				_micro_shake(0.8)
			elif val == "SKIP_ALL":
				if AudioManager != null:
					AudioManager.play("skip_slam")
				var until_ms := Time.get_ticks_msec() + 1350
				for pid_key in _avatar_by_pid:
					if int(pid_key) != actor_pid and is_instance_valid(_avatar_by_pid[pid_key]):
						_skip_flash_until_by_pid[int(pid_key)] = until_ms
						(_avatar_by_pid[pid_key] as CartoonAvatar).trigger_skip_flash()
				_spawn_shockwave(center_pos, Color("#FFE066"), false)
				_spawn_comic_burst("⚡ SKIP EVERYONE!", Color("#FFE066"), center_pos - Vector2(0, 44))
				_micro_shake(1.0)
			elif DRAW_VALUES.has(val):
				var dv := int(DRAW_VALUES[val])
				var is_massive := (dv >= 6)
				var is_wild_blast := (dv >= 4)
				if AudioManager != null:
					AudioManager.play("blast" if is_wild_blast else "skip_slam")
				_spawn_shockwave(center_pos, Color("#9C27B0") if is_massive else col, is_wild_blast)
				var burst_txt := ("☠ MASSIVE +%d!!" % dv) if is_massive else (("🌈 WILD +%d!!" % dv) if is_wild_blast else ("💥 +%d HIT!" % dv))
				var burst_col := Color("#E040FB") if is_massive else (Color("#FFE066") if is_wild_blast else Color("#FF941A"))
				_spawn_comic_burst(burst_txt, burst_col, victim_pos.lerp(center_pos, 0.45))
				if victim_pid != 0:
					var volley := mini(dv, 4)
					for vi in range(volley):
						_animate_flying_card(deck_pos, victim_pos, {}, true, 0.24 + 0.18 * float(vi))
				_micro_shake(1.4 if is_massive else (1.0 if is_wild_blast else 0.7))
			elif val == "WILD":
				_spawn_shockwave(center_pos, col, true)
				_spawn_comic_burst("🌈 %s!" % col_name.to_upper(), col, center_pos - Vector2(0, 48))
			elif val == "DISCARD_ALL":
				_spawn_shockwave(center_pos, col, false)
				_spawn_comic_burst("✦ DUMP ALL!", col, center_pos)
				_micro_shake(0.85)
			elif bool(ev.get("seven_zero", false)):
				if AudioManager != null:
					AudioManager.play("reverse_spin")
				_spawn_shockwave(center_pos, Color("#51CF66"), false)
				_spawn_comic_burst("🌀 HAND ROTATE!" if val == "0" else "🔀 7-SWAP!", Color("#51CF66"), center_pos)
				_micro_shake(0.85)

		"draw_card":
			var cnt := int(ev.get("count", 1))
			if cnt == 0:
				return
			var draw_to := Vector2(sz.x * 0.52, sz.y * 0.86) if actor_pid == local_peer_id else actor_pos
			var volley := clampi(cnt, 1, 4)
			for vi in range(volley):
				_animate_flying_card(deck_pos, draw_to, {}, true, 0.16 * float(vi))
			if AudioManager != null:
				AudioManager.play("whoosh")
			if bool(ev.get("penalty", false)):
				var p_col := Color("#9C27B0") if cnt >= 6 else (Color("#FF3B3B") if cnt >= 4 else Color("#FF941A"))
				var p_txt := ("☠ +%d PENALTY!!" % cnt) if cnt >= 6 else (("🔥 +%d PENALTY!" % cnt) if cnt >= 4 else ("💥 +%d CARDS!" % cnt))
				_spawn_shockwave(actor_pos, p_col, cnt >= 6)
				_spawn_comic_burst(p_txt, p_col, actor_pos.lerp(center_pos, 0.35))
				_micro_shake(1.35 if cnt >= 6 else (1.0 if cnt >= 4 else 0.65))

		"call_uno":
			var aname := str(ev.get("actor_name", "PLAYER")).to_upper()
			if AudioManager != null:
				AudioManager.play_voice_cue("uno_call")
			_spawn_shockwave(actor_pos, Color("#FFD43B"), false)
			_spawn_comic_burst("🔥 %s: UNO!!" % aname, Color("#FFE066"), center_pos - Vector2(0, 40))
			if PlayerSettings != null:
				PlayerSettings.vibrate(32)

		"catch_uno":
			var tpid := int(ev.get("target_pid", actor_pid))
			var tname := str(ev.get("target_name", "PLAYER")).to_upper()
			var tpos := _get_seat_anchor_pos(tpid)
			if AudioManager != null:
				AudioManager.play("catch_alarm")
				AudioManager.play_voice_cue("catch")
			_spawn_shockwave(tpos, Color("#FF2A4B"), false)
			_animate_flying_card(deck_pos, tpos, {}, true, 0.12)
			_animate_flying_card(deck_pos, tpos, {}, true, 0.32)
			_spawn_comic_burst("🚨 CAUGHT %s! +2!" % tname, Color("#FF4D4F"), tpos.lerp(center_pos, 0.4))
			_micro_shake(0.95)
			if PlayerSettings != null:
				PlayerSettings.vibrate(45)


func _animate_flying_card(from_pos: Vector2, to_pos: Vector2, card: Dictionary, face_down: bool, delay: float = 0.0) -> void:
	if _is_reduced_motion():
		return
	var fly := UnoCardView.new()
	fly.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if face_down:
		fly.configure({"mini_back": true, "min_size": Vector2(68, 96)})
	else:
		var cfg := card.duplicate(true)
		cfg["playable"] = false
		cfg["table_card"] = true
		cfg["min_size"] = Vector2(82, 116)
		fly.configure(cfg)
	fly.size = fly.custom_minimum_size
	fly.pivot_offset = fly.size * 0.5
	fly.position = from_pos - fly.pivot_offset
	fly.rotation_degrees = -24.0
	fly.scale = Vector2(1.04, 1.04)
	fly.visible = delay <= 0.0
	_fx_layer.add_child(fly)

	var mid_pos := from_pos.lerp(to_pos, 0.5) + Vector2(0, -76.0) - fly.pivot_offset
	var end_pos := to_pos - fly.pivot_offset
	var tw := fly.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func():
			fly.visible = true
			if AudioManager != null:
				AudioManager.play("whoosh")
		)
	# Graceful, readable parabolic arc (~0.56s flight + gentle settle)
	tw.tween_property(fly, "position", mid_pos, 0.27).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(fly, "rotation_degrees", -4.0, 0.27)
	tw.parallel().tween_property(fly, "scale", Vector2(1.18, 1.18), 0.27)
	tw.tween_property(fly, "position", end_pos, 0.29).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(fly, "rotation_degrees", 8.0, 0.29)
	tw.parallel().tween_property(fly, "scale", Vector2(0.96, 0.96), 0.29)
	tw.tween_property(fly, "modulate:a", 0.0, 0.14)
	tw.tween_callback(fly.queue_free)


func _spawn_shockwave(pos: Vector2, col: Color, rainbow: bool) -> void:
	if _is_reduced_motion():
		return
	var colors := [Color("#FF4B4B"), Color("#FFD43B"), Color("#43C84B"), Color("#2BA4F8")] if rainbow else [col]
	for idx in range(colors.size()):
		var ring := Panel.new()
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.TRANSPARENT
		sb.border_color = colors[idx]
		sb.set_border_width_all(8)
		sb.set_corner_radius_all(80)
		ring.add_theme_stylebox_override("panel", sb)
		ring.size = Vector2(72, 72)
		ring.pivot_offset = Vector2(36, 36)
		ring.position = pos - Vector2(36, 36)
		ring.scale = Vector2(0.5, 0.5)
		_fx_layer.add_child(ring)

		var target_scale := 4.6 - float(idx) * 0.55
		var tw := ring.create_tween()
		if idx > 0:
			tw.tween_interval(0.08 * float(idx))
		tw.set_parallel(true)
		tw.tween_property(ring, "scale", Vector2(target_scale, target_scale), 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(ring, "modulate:a", 0.0, 0.85).set_trans(Tween.TRANS_SINE)
		tw.chain().tween_callback(ring.queue_free)


func _animate_center_pop() -> void:
	if _discard_stage == null or _is_reduced_motion():
		return
	_discard_stage.pivot_offset = _discard_stage.size * 0.5
	var tw := _discard_stage.create_tween()
	tw.tween_interval(0.36)
	tw.tween_property(_discard_stage, "scale", Vector2(1.20, 1.20), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_discard_stage, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE)


func _spawn_comic_burst(text: String, color: Color, pos: Vector2) -> void:
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(lbl, 30, color, 9)
	lbl.position = pos - Vector2(190, 28)
	lbl.size = Vector2(380, 56)
	lbl.pivot_offset = Vector2(190, 28)
	_fx_layer.add_child(lbl)

	var tw := lbl.create_tween()
	if _is_reduced_motion():
		lbl.rotation_degrees = 0.0
		lbl.scale = Vector2.ONE
		tw.tween_interval(0.85)
		tw.tween_property(lbl, "modulate:a", 0.0, 0.30)
		tw.tween_callback(lbl.queue_free)
		return
	lbl.rotation_degrees = -5.0
	lbl.scale = Vector2(0.22, 0.22)
	tw.tween_property(lbl, "scale", Vector2(1.20, 1.20), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.14)
	tw.tween_interval(0.95)
	tw.parallel().tween_property(lbl, "position:y", lbl.position.y - 42.0, 0.44)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.44)
	tw.tween_callback(lbl.queue_free)


func _micro_shake(intensity: float = 1.0) -> void:
	if _table_bg == null:
		return
	var scale := PlayerSettings.get_shake_scale() * intensity if PlayerSettings != null else intensity
	if scale <= 0.01:
		return
	var tw := _table_bg.create_tween()
	tw.tween_property(_table_bg, "position", Vector2(-6.0, 4.0) * scale, 0.06)
	tw.tween_property(_table_bg, "position", Vector2(6.0, -4.0) * scale, 0.06)
	tw.tween_property(_table_bg, "position", Vector2(-4.0, -2.0) * scale, 0.06)
	tw.tween_property(_table_bg, "position", Vector2.ZERO, 0.06)


func _on_hand_card_tapped(card: Dictionary) -> void:
	var idx := int(card.get("card_index", -1))
	var uid := int(card.get("uid", 0))
	if idx < 0 and uid <= 0:
		return
	var col := str(card.get("color", ""))
	var val := str(card.get("value", ""))
	var rules: Dictionary = latest_state.get("rules", {})

	if col == "Wild":
		_show_wild_color_modal(idx, uid)
		return
	if val == "7" and bool(rules.get("seven_zero", false)):
		var targets := _get_swap_targets()
		if targets.size() >= 1:
			_show_swap_target_modal(idx, uid, targets)
			return

	send_action({"type": "play_card", "card_index": idx, "card_uid": uid})


func _get_swap_targets() -> Array:
	var res: Array = []
	for p in latest_state.get("players", []):
		if int(p["pid"]) != local_peer_id and not bool(p["eliminated"]):
			res.append(p)
	return res


func _close_choice_modal() -> void:
	_pending_wild_card_index = -1
	_pending_wild_card_uid = 0
	_pending_wild_round_id = 0
	_pending_wild_turn_id = 0
	_pending_swap_card_index = -1
	_pending_swap_card_uid = 0
	_pending_swap_round_id = 0
	_pending_swap_turn_id = 0
	if _modal_backdrop != null:
		_modal_backdrop.visible = false


func _show_wild_color_modal(card_index: int, card_uid: int = 0) -> void:
	_pending_wild_card_index = card_index
	_pending_wild_card_uid = card_uid
	_pending_wild_round_id = int(latest_state.get("round_id", 0))
	_pending_wild_turn_id = int(latest_state.get("turn_id", 0))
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
			var uid := _pending_wild_card_uid
			var rid := _pending_wild_round_id
			var tid := _pending_wild_turn_id
			_close_choice_modal()
			send_action({
				"type": "play_card",
				"card_index": idx,
				"card_uid": uid,
				"round_id": rid,
				"turn_id": tid,
				"chosen_color": col,
			})
		)
		_modal_buttons.add_child(btn)


func _show_swap_target_modal(card_index: int, card_uid: int, targets: Array) -> void:
	_pending_swap_card_index = card_index
	_pending_swap_card_uid = card_uid
	_pending_swap_round_id = int(latest_state.get("round_id", 0))
	_pending_swap_turn_id = int(latest_state.get("turn_id", 0))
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
			var uid := _pending_swap_card_uid
			var rid := _pending_swap_round_id
			var tid := _pending_swap_turn_id
			_close_choice_modal()
			send_action({
				"type": "play_card",
				"card_index": idx,
				"card_uid": uid,
				"round_id": rid,
				"turn_id": tid,
				"swap_target_pid": tpid,
			})
		)
		_modal_buttons.add_child(btn)
