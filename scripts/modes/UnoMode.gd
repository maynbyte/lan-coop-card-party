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

# Client Interactive Modal State
var _pending_wild_card_index: int = -1
var _pending_swap_card_index: int = -1

# UI Nodes
var _header_bar: HBoxContainer
var _dir_badge: PanelContainer
var _dir_lbl: Label
var _color_badge: PanelContainer
var _color_lbl: Label
var _timer_lbl: Label
var _opponents_flow: HFlowContainer
var _stack_banner: PanelContainer
var _stack_lbl: Label
var _table_row: HBoxContainer
var _draw_card_view: UnoCardView
var _discard_card_view: UnoCardView
var _log_label: Label
var _callout_row: HFlowContainer
var _modal_panel: PanelContainer
var _modal_title: Label
var _modal_buttons: HFlowContainer
var _pass_btn: Button
var _hand_info_lbl: Label
var _hand_box: HBoxContainer
var _result_mount: VBoxContainer


func _build_ui() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 18)
	scroll.add_child(margin)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	# Status Strip (Direction • Active Color • Shot Clock)
	_header_bar = HBoxContainer.new()
	_header_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_header_bar.add_theme_constant_override("separation", 8)
	root.add_child(_header_bar)

	_dir_badge = PanelContainer.new()
	_dir_lbl = Label.new()
	_dir_lbl.add_theme_font_size_override("font_size", 15)
	_dir_badge.add_child(_dir_lbl)
	_header_bar.add_child(_dir_badge)

	_color_badge = PanelContainer.new()
	_color_lbl = Label.new()
	_color_lbl.add_theme_font_size_override("font_size", 15)
	_color_badge.add_child(_color_lbl)
	_header_bar.add_child(_color_badge)

	_timer_lbl = Label.new()
	_timer_lbl.add_theme_font_size_override("font_size", 18)
	_timer_lbl.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
	_header_bar.add_child(_timer_lbl)

	# Players Around the Table
	_opponents_flow = HFlowContainer.new()
	_opponents_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	_opponents_flow.add_theme_constant_override("h_separation", 8)
	_opponents_flow.add_theme_constant_override("v_separation", 8)
	root.add_child(_opponents_flow)

	# Active Draw Stack Alert Banner
	_stack_banner = PanelContainer.new()
	_stack_banner.visible = false
	_stack_banner.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(Color("#3B1014"), Color("#FF6B6B"), 14, 3, 10))
	root.add_child(_stack_banner)
	_stack_lbl = Label.new()
	_stack_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stack_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stack_lbl.add_theme_font_size_override("font_size", 17)
	_stack_lbl.add_theme_color_override("font_color", Color("#FFD43B"))
	_stack_banner.add_child(_stack_lbl)

	# Center Table (Draw Pile + Discard Pile)
	var table_panel := PanelContainer.new()
	table_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.SURFACE, ThemeManager.BORDER_SUBTLE, 18, 2, 14))
	root.add_child(table_panel)

	var table_v := VBoxContainer.new()
	table_v.add_theme_constant_override("separation", 10)
	table_panel.add_child(table_v)

	_table_row = HBoxContainer.new()
	_table_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_table_row.add_theme_constant_override("separation", 24)
	table_v.add_child(_table_row)

	_draw_card_view = UnoCardView.new()
	_draw_card_view.card_pressed.connect(func(_d: Dictionary): send_action({"type": "draw_card"}))
	_table_row.add_child(_draw_card_view)

	_discard_card_view = UnoCardView.new()
	_table_row.add_child(_discard_card_view)

	_log_label = make_section_label("", 15, ThemeManager.ACCENT_TEAL)
	_log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	table_v.add_child(_log_label)

	# UNO! Callout / Catch / Pass Row
	_callout_row = HFlowContainer.new()
	_callout_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_callout_row.add_theme_constant_override("h_separation", 8)
	_callout_row.add_theme_constant_override("v_separation", 8)
	root.add_child(_callout_row)

	_pass_btn = Button.new()
	_pass_btn.visible = false
	_pass_btn.text = "Keep Drawn Card & End Turn →"
	ThemeManager.style_outline_button(_pass_btn, ThemeManager.ACCENT_YELLOW)
	_pass_btn.pressed.connect(func(): send_action({"type": "pass_turn"}))
	root.add_child(_pass_btn)

	# Interactive Choice Modal (Wild Color Picker OR 7-Swap Target Picker)
	_modal_panel = PanelContainer.new()
	_modal_panel.visible = false
	_modal_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.SURFACE_ALT, ThemeManager.ACCENT_YELLOW, 16, 3, 14))
	root.add_child(_modal_panel)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	_modal_panel.add_child(mv)
	_modal_title = Label.new()
	_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_title.add_theme_font_size_override("font_size", 18)
	_modal_title.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
	mv.add_child(_modal_title)
	_modal_buttons = HFlowContainer.new()
	_modal_buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	_modal_buttons.add_theme_constant_override("h_separation", 10)
	_modal_buttons.add_theme_constant_override("v_separation", 10)
	mv.add_child(_modal_buttons)

	_result_mount = VBoxContainer.new()
	root.add_child(_result_mount)

	# Player Hand Section
	_hand_info_lbl = make_section_label("Your Hand", 16, ThemeManager.TEXT_MUTED)
	root.add_child(_hand_info_lbl)

	var hand_scroll := ScrollContainer.new()
	hand_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hand_scroll.custom_minimum_size.y = 192
	root.add_child(hand_scroll)

	_hand_box = HBoxContainer.new()
	_hand_box.add_theme_constant_override("separation", 8)
	_hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_hand_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_scroll.add_child(_hand_box)


# --- Host Authoritative Game Logic ---

func host_start_game() -> void:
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
				_apply_take_pending_draw(sender_id, "")
				sync_all_peers()
				return
			if _drew_this_turn:
				return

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
			_rotate_all_hands()
			_log_line = "🌀 0-ROTATE! Everyone passed their entire hand!"
			NetworkManager.broadcast_toast("0-ROTATE! All hands shifted!", "#43A047")
		elif val == "7" and active_count >= 2:
			var target_pid := int(action.get("swap_target_pid", 0))
			if target_pid != sender_id and _hands.has(target_pid) and not bool(_eliminated.get(target_pid, false)):
				var tmp: Array = _hands[sender_id]
				_hands[sender_id] = _hands[target_pid]
				_hands[target_pid] = tmp
				_uno_safe[sender_id] = false
				_uno_safe[target_pid] = false
				_log_line = "🔀 7-SWAP! %s swapped hands with %s!" % [get_player_name(sender_id), get_player_name(target_pid)]
				NetworkManager.broadcast_toast("%s swapped hands with %s!" % [get_player_name(sender_id), get_player_name(target_pid)], "#43A047")

	if DRAW_VALUES.has(val):
		var dv := int(DRAW_VALUES[val])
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
			_advance_turn(2)
		"SKIP_ALL":
			_drew_this_turn = false
			_reset_turn_timer()
			_log_line = "⚡ %s SKIPPED EVERYONE! Go again!" % get_player_name(sender_id)
		"REVERSE":
			_direction *= -1
			if active_count == 2:
				_advance_turn(2)
			else:
				_advance_turn(1)
		_:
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


func _declare_winner(winner_pid: int) -> void:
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
			"color": str(roster.get(pid, {}).get("color", "#4DABF7")),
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
		"winner_title": _winner_title,
		"winner_subtitle": _winner_subtitle,
	}


# --- Client Tabletop UI Rendering ---

func apply_state(state: Dictionary) -> void:
	super.apply_state(state)
	var active_col := str(state.get("active_color", "Red"))
	var col_hex := str(COLOR_HEX.get(active_col, "#E53935"))
	var dir := int(state.get("direction", 1))
	var is_my_turn := bool(state.get("is_my_turn", false))
	var pending_draw := int(state.get("pending_draw", 0))
	var game_over := bool(state.get("game_over", false))
	var rules: Dictionary = state.get("rules", {})

	_dir_badge.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.SURFACE_ALT, ThemeManager.ACCENT_BLUE, 12, 2, 6))
	_dir_lbl.text = "↻ Clockwise" if dir == 1 else "↺ Reverse"

	_color_badge.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(Color(col_hex), Color.WHITE, 12, 2, 6))
	_color_lbl.text = "Color: %s" % active_col.to_upper()
	_color_lbl.add_theme_color_override("font_color", Color("#0E1222") if active_col == "Yellow" else Color.WHITE)

	var t_limit := int(rules.get("turn_timer", 0))
	if t_limit > 0 and not game_over:
		_timer_lbl.visible = true
		var secs := int(ceil(float(state.get("turn_time_left", 0.0))))
		_timer_lbl.text = "⏱ %ds" % secs
		_timer_lbl.add_theme_color_override("font_color", ThemeManager.ACCENT_RED if secs <= 3 else ThemeManager.ACCENT_YELLOW)
	else:
		_timer_lbl.visible = false

	# Players around table
	clear_children(_opponents_flow)
	for p in state.get("players", []):
		var is_turn := bool(p["is_turn"])
		var elim := bool(p["eliminated"])
		var team_tag := (" [%s]" % str(p["team"])) if not str(p["team"]).is_empty() else ""
		var uno_tag := " 🔥UNO!" if bool(p["uno_safe"]) else ""
		var status := "OUT" if elim else "%d cards%s" % [int(p["card_count"]), uno_tag]
		var border := Color("#FFD43B") if is_turn else (ThemeManager.ACCENT_RED if elim else Color(str(p["color"])))
		var bg := Color(str(p["color"])).darkened(0.65) if is_turn else ThemeManager.SURFACE_ALT

		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(bg, border, 12, 3 if is_turn else 1, 8))
		var lbl := Label.new()
		lbl.text = "%s%s%s\n%s" % ["▶ " if is_turn else "", str(p["name"]), team_tag, status]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 14)
		chip.add_child(lbl)
		_opponents_flow.add_child(chip)

	# Stack Banner
	_stack_banner.visible = pending_draw > 0 and not game_over
	if _stack_banner.visible:
		var stk_mode := str(rules.get("stacking", "off"))
		_stack_lbl.text = "🔥 DRAW STACK +%d! %s" % [
			pending_draw,
			"Stack a draw card OR tap DRAW to take %d!" % pending_draw if stk_mode != "off" else "Tap DRAW to take %d cards!" % pending_draw
		]

	# Draw & Discard Cards
	_draw_card_view.configure({
		"card_back": true,
		"deck_count_text": "%d left" % int(state.get("deck_count", 0)),
		"subtitle": "TAKE +%d" % pending_draw if (pending_draw > 0 and is_my_turn) else ("TAP DRAW" if is_my_turn else "DECK"),
		"playable": is_my_turn and (not bool(state.get("drew_this_turn", false))) and (not game_over),
		"min_size": Vector2(124, 174),
	})

	var top: Dictionary = state.get("top_card", {"color": "Red", "value": "0"}).duplicate(true)
	top["display_color"] = active_col if str(top["color"]) == "Wild" else str(top["color"])
	top["playable"] = false
	top["min_size"] = Vector2(124, 174)
	_discard_card_view.configure(top)

	_log_label.text = str(state.get("log_line", ""))

	# Callout Buttons (UNO! + Catch!)
	clear_children(_callout_row)
	if bool(state.get("can_call_uno", false)):
		var uno_btn := Button.new()
		uno_btn.text = "🔥 SHOUT UNO!!"
		ThemeManager.style_accent_button(uno_btn, Color("#FFD43B"), Color("#0E1222"))
		uno_btn.pressed.connect(func(): send_action({"type": "call_uno"}))
		_callout_row.add_child(uno_btn)

	for target in state.get("catchable", []):
		var tpid := int(target["pid"])
		var catch_btn := Button.new()
		catch_btn.text = "🚨 CATCH %s! (+2)" % str(target["name"])
		ThemeManager.style_accent_button(catch_btn, ThemeManager.ACCENT_RED, Color.WHITE)
		catch_btn.pressed.connect(func(): send_action({"type": "catch_uno", "target_pid": tpid}))
		_callout_row.add_child(catch_btn)

	_pass_btn.visible = is_my_turn and bool(state.get("drew_this_turn", false)) and (not game_over)

	# Hide modals if no longer my turn or game ended
	if not is_my_turn or game_over:
		_pending_wild_card_index = -1
		_pending_swap_card_index = -1
		_modal_panel.visible = false

	# Result Banner
	clear_children(_result_mount)
	if game_over:
		_result_mount.add_child(make_result_banner(
			true,
			str(state.get("winner_title", "UNO! WINNER")),
			str(state.get("winner_subtitle", "")),
			func(): send_action({"type": "restart"})
		))

	# Player Hand
	var my_hand: Array = state.get("my_hand", [])
	_hand_info_lbl.text = "%s (%d cards)" % ["★ YOUR TURN — Tap a glowing card to play!" if is_my_turn else "Your Hand (Watch for Jump-In!)", my_hand.size()]
	_hand_info_lbl.add_theme_color_override("font_color", ThemeManager.ACCENT_GREEN if is_my_turn else ThemeManager.TEXT_MUTED)

	clear_children(_hand_box)
	for c in my_hand:
		var cv := UnoCardView.new()
		var c_cfg: Dictionary = c.duplicate(true)
		c_cfg["min_size"] = Vector2(114, 166)
		cv.configure(c_cfg)
		cv.card_pressed.connect(_on_hand_card_tapped)
		_hand_box.add_child(cv)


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
	_modal_panel.visible = true
	_modal_title.text = "Pick the Wild Color!"
	clear_children(_modal_buttons)
	for col in COLORS:
		var btn := Button.new()
		btn.text = col.to_upper()
		btn.custom_minimum_size = Vector2(130, 54)
		ThemeManager.style_accent_button(btn, Color(COLOR_HEX[col]), Color("#0E1222") if col == "Yellow" else Color.WHITE)
		btn.pressed.connect(func():
			var idx := _pending_wild_card_index
			_pending_wild_card_index = -1
			_modal_panel.visible = false
			send_action({"type": "play_card", "card_index": idx, "chosen_color": col})
		)
		_modal_buttons.add_child(btn)


func _show_swap_target_modal(card_index: int, targets: Array) -> void:
	_pending_swap_card_index = card_index
	_modal_panel.visible = true
	_modal_title.text = "7-Swap! Pick Whose Hand to Steal:"
	clear_children(_modal_buttons)
	for p in targets:
		var tpid := int(p["pid"])
		var btn := Button.new()
		btn.text = "%s (%d cards)" % [str(p["name"]), int(p["card_count"])]
		btn.custom_minimum_size = Vector2(160, 52)
		ThemeManager.style_accent_button(btn, Color(str(p["color"])), Color("#0E1222"))
		btn.pressed.connect(func():
			var idx := _pending_swap_card_index
			_pending_swap_card_index = -1
			_modal_panel.visible = false
			send_action({"type": "play_card", "card_index": idx, "swap_target_pid": tpid})
		)
		_modal_buttons.add_child(btn)
