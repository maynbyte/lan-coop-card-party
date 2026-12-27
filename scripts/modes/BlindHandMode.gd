class_name BlindHandMode
extends GameModeBase
## Mode 2: Blind-Hand Co-Op (Hanabi inspired).
## You see every teammate's cards EXCEPT your own. Spend shared Clue Tokens to give
## color or number hints so the team can build all 5 suits from 1 to 5.

const SUITS := ["Red", "Blue", "Green", "Yellow", "Purple"]
const SUIT_COLORS := {
	"Red": "#FF6B6B",
	"Blue": "#4DABF7",
	"Green": "#51CF66",
	"Yellow": "#FFD43B",
	"Purple": "#B197FC",
}
const VALUE_COUNTS := {1: 3, 2: 2, 3: 2, 4: 2, 5: 1}
const MAX_CLUES := 8
const MAX_FUSES := 3

var _deck: Array = []
var _discard: Array = []
var _stacks: Dictionary = {} # suit -> 0..5
var _hands: Dictionary = {} # pid -> Array of {uid, suit, value, known_suit, known_value}
var _clue_tokens: int = MAX_CLUES
var _fuses: int = MAX_FUSES
var _turn_idx: int = 0
var _final_turns_left: int = -1
var _log_line: String = "Give clues or play your hidden cards!"
var _game_over: bool = false
var _won: bool = false
var _next_uid: int = 1

# Client UI state
var _selected_my_index: int = -1
var _clue_target_pid: int = 0

var _stats_label: Label
var _stacks_row: HBoxContainer
var _turn_label: Label
var _log_label: Label
var _teammates_box: VBoxContainer
var _clue_panel: PanelContainer
var _clue_buttons_box: HFlowContainer
var _my_hand_box: HBoxContainer
var _my_actions_row: HBoxContainer
var _play_btn: Button
var _discard_btn: Button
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
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	# Stats & Stacks
	var top_panel := PanelContainer.new()
	root.add_child(top_panel)
	var top_v := VBoxContainer.new()
	top_v.add_theme_constant_override("separation", 8)
	top_panel.add_child(top_v)

	_stats_label = Label.new()
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_label.add_theme_font_size_override("font_size", 18)
	top_v.add_child(_stats_label)

	_stacks_row = HBoxContainer.new()
	_stacks_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_stacks_row.add_theme_constant_override("separation", 8)
	top_v.add_child(_stacks_row)

	_turn_label = Label.new()
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_label.add_theme_font_size_override("font_size", 19)
	_turn_label.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
	root.add_child(_turn_label)

	_log_label = make_section_label("", 15, ThemeManager.ACCENT_TEAL)
	_log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_log_label)

	_result_mount = VBoxContainer.new()
	root.add_child(_result_mount)

	# Teammates' Visible Hands
	root.add_child(make_section_label("Teammates' Hands (Tap a teammate to Give Clue)", 16, ThemeManager.TEXT_MUTED))
	_teammates_box = VBoxContainer.new()
	_teammates_box.add_theme_constant_override("separation", 10)
	root.add_child(_teammates_box)

	# Contextual Clue Picker Panel
	_clue_panel = PanelContainer.new()
	_clue_panel.visible = false
	_clue_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.SURFACE_ALT, ThemeManager.ACCENT_BLUE, 14, 2, 12))
	root.add_child(_clue_panel)
	var clue_v := VBoxContainer.new()
	clue_v.add_theme_constant_override("separation", 8)
	_clue_panel.add_child(clue_v)
	clue_v.add_child(make_section_label("Pick a Color or Number Clue (Costs 1 Token):", 15, ThemeManager.TEXT_PRIMARY))
	_clue_buttons_box = HFlowContainer.new()
	_clue_buttons_box.add_theme_constant_override("h_separation", 8)
	_clue_buttons_box.add_theme_constant_override("v_separation", 8)
	clue_v.add_child(_clue_buttons_box)

	# Your Own Blind Hand
	root.add_child(make_section_label("Your Hidden Hand (Tap a card to Play or Discard)", 16, ThemeManager.TEXT_MUTED))
	var my_scroll := ScrollContainer.new()
	my_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	my_scroll.custom_minimum_size.y = 195
	root.add_child(my_scroll)

	_my_hand_box = HBoxContainer.new()
	_my_hand_box.add_theme_constant_override("separation", 8)
	_my_hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_my_hand_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	my_scroll.add_child(_my_hand_box)

	_my_actions_row = HBoxContainer.new()
	_my_actions_row.add_theme_constant_override("separation", 10)
	root.add_child(_my_actions_row)

	_play_btn = Button.new()
	_play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_btn.text = "Play Selected Card"
	ThemeManager.style_accent_button(_play_btn, ThemeManager.ACCENT_GREEN)
	_play_btn.pressed.connect(_on_play_selected)
	_my_actions_row.add_child(_play_btn)

	_discard_btn = Button.new()
	_discard_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_discard_btn.text = "Discard (+1 Clue)"
	ThemeManager.style_outline_button(_discard_btn, ThemeManager.ACCENT_ORANGE)
	_discard_btn.pressed.connect(_on_discard_selected)
	_my_actions_row.add_child(_discard_btn)


func host_start_game() -> void:
	_deck.clear()
	_discard.clear()
	_stacks.clear()
	_hands.clear()
	_clue_tokens = MAX_CLUES
	_fuses = MAX_FUSES
	_turn_idx = 0
	_final_turns_left = -1
	_game_over = false
	_won = false
	_next_uid = 1
	_log_line = "Work together to stack every color from 1 to 5!"

	for suit in SUITS:
		_stacks[suit] = 0
		for val in VALUE_COUNTS.keys():
			for _c in range(int(VALUE_COUNTS[val])):
				_deck.append({
					"uid": _next_uid,
					"suit": suit,
					"value": int(val),
					"known_suit": false,
					"known_value": false,
				})
				_next_uid += 1
	_deck.shuffle()

	var hand_size := 5 if ordered_player_ids.size() <= 3 else 4
	for pid in ordered_player_ids:
		_hands[pid] = CardData.draw_cards(_deck, [], hand_size)


func host_bot_tick() -> void:
	if _game_over or ordered_player_ids.is_empty():
		return
	var current_pid: int = ordered_player_ids[_turn_idx % ordered_player_ids.size()]
	if not is_bot(current_pid):
		return

	# 1) Play any card known to be immediately playable
	var my_hand: Array = _hands.get(current_pid, [])
	for i in range(my_hand.size()):
		var c: Dictionary = my_hand[i]
		if bool(c["known_suit"]) and bool(c["known_value"]):
			if int(c["value"]) == int(_stacks[c["suit"]]) + 1:
				handle_action(current_pid, {"type": "play_card", "card_index": i})
				return
		elif bool(c["known_value"]) and int(c["value"]) == 1 and _all_stacks_zero():
			handle_action(current_pid, {"type": "play_card", "card_index": i})
			return

	# 2) Give a useful clue to a teammate if clues remain
	if _clue_tokens > 0:
		for other_pid in ordered_player_ids:
			if other_pid == current_pid:
				continue
			var ohand: Array = _hands.get(other_pid, [])
			for c in ohand:
				if int(c["value"]) == int(_stacks[c["suit"]]) + 1:
					if not bool(c["known_value"]):
						handle_action(current_pid, {"type": "give_clue", "target_id": other_pid, "clue_type": "value", "clue_value": int(c["value"])})
						return
					elif not bool(c["known_suit"]):
						handle_action(current_pid, {"type": "give_clue", "target_id": other_pid, "clue_type": "suit", "clue_value": str(c["suit"])})
						return

	# 3) Otherwise discard oldest card to recover a clue token
	if not my_hand.is_empty():
		handle_action(current_pid, {"type": "discard_card", "card_index": 0})


func _all_stacks_zero() -> bool:
	for s in SUITS:
		if int(_stacks.get(s, 0)) != 0:
			return false
	return true


func handle_action(sender_id: int, action: Dictionary) -> void:
	var a_type := str(action.get("type", ""))
	if a_type == "restart" and sender_id == 1:
		host_start_game()
		sync_all_peers()
		return
	if _game_over or ordered_player_ids.is_empty():
		return

	var current_pid: int = ordered_player_ids[_turn_idx % ordered_player_ids.size()]
	if sender_id != current_pid:
		return

	var pname := get_player_name(sender_id)
	var acted := false

	match a_type:
		"give_clue":
			var target_id := int(action.get("target_id", 0))
			var clue_type := str(action.get("clue_type", ""))
			var clue_val = action.get("clue_value")
			if _clue_tokens <= 0 or target_id == sender_id or not _hands.has(target_id):
				return
			var matched := 0
			for c in _hands[target_id]:
				if clue_type == "suit" and str(c["suit"]) == str(clue_val):
					c["known_suit"] = true
					matched += 1
				elif clue_type == "value" and int(c["value"]) == int(clue_val):
					c["known_value"] = true
					matched += 1
			if matched == 0:
				return
			_clue_tokens -= 1
			_log_line = "%s clued %s: %d card(s) are %s!" % [pname, get_player_name(target_id), matched, str(clue_val)]
			acted = true

		"play_card":
			var idx := int(action.get("card_index", -1))
			var hand: Array = _hands.get(sender_id, [])
			if idx < 0 or idx >= hand.size():
				return
			var card: Dictionary = hand[idx]
			hand.remove_at(idx)
			var suit: String = card["suit"]
			var val: int = int(card["value"])
			if val == int(_stacks[suit]) + 1:
				_stacks[suit] = val
				_log_line = "%s played %s %d! Nice!" % [pname, suit, val]
				if val == 5 and _clue_tokens < MAX_CLUES:
					_clue_tokens += 1
					_log_line += " (+1 Clue)"
			else:
				_fuses -= 1
				_discard.append(card)
				_log_line = "BOOM! %s played %s %d (needed %d). %d fuse(s) left!" % [pname, suit, val, int(_stacks[suit]) + 1, _fuses]
			_draw_one(sender_id)
			acted = true

		"discard_card":
			var idx := int(action.get("card_index", -1))
			var hand: Array = _hands.get(sender_id, [])
			if idx < 0 or idx >= hand.size():
				return
			var card: Dictionary = hand[idx]
			hand.remove_at(idx)
			_discard.append(card)
			if _clue_tokens < MAX_CLUES:
				_clue_tokens += 1
			_log_line = "%s discarded %s %d (+1 Clue)." % [pname, card["suit"], int(card["value"])]
			_draw_one(sender_id)
			acted = true

	if acted:
		_advance_turn_and_check_end()
		sync_all_peers()


func _draw_one(pid: int) -> void:
	if not _deck.is_empty():
		_hands[pid].append(_deck.pop_back())
		if _deck.is_empty() and _final_turns_left < 0:
			_final_turns_left = ordered_player_ids.size()


func _advance_turn_and_check_end() -> void:
	var score := _total_score()
	if score >= 25:
		_game_over = true
		_won = true
		_log_line = "PERFECT 25/25! Legendary teamwork!"
		return
	if _fuses <= 0:
		_game_over = true
		_won = false
		_log_line = "All fuses blew! Final Score: %d / 25" % score
		return
	if _final_turns_left > 0:
		_final_turns_left -= 1
		if _final_turns_left == 0:
			_game_over = true
			_won = score >= 15
			_log_line = "Deck finished! Final Score: %d / 25" % score
			return
	_turn_idx = (_turn_idx + 1) % ordered_player_ids.size()


func _total_score() -> int:
	var total := 0
	for s in SUITS:
		total += int(_stacks.get(s, 0))
	return total


func get_state_for_peer(peer_id: int) -> Dictionary:
	# Strictly mask peer_id's own cards so hidden info can never leak!
	var my_masked: Array = []
	var raw_my_hand: Array = _hands.get(peer_id, [])
	for i in range(raw_my_hand.size()):
		var c: Dictionary = raw_my_hand[i]
		my_masked.append({
			"card_index": i,
			"known_suit": bool(c["known_suit"]),
			"suit_hint": str(c["suit"]) if bool(c["known_suit"]) else "",
			"known_value": bool(c["known_value"]),
			"value_hint": int(c["value"]) if bool(c["known_value"]) else 0,
		})

	var others: Array = []
	for pid in ordered_player_ids:
		if pid == peer_id:
			continue
		others.append({
			"pid": pid,
			"name": get_player_name(pid),
			"hand": _hands.get(pid, []).duplicate(true),
		})

	var current_pid: int = ordered_player_ids[_turn_idx % ordered_player_ids.size()] if not ordered_player_ids.is_empty() else 1
	return {
		"stacks": _stacks.duplicate(true),
		"clue_tokens": _clue_tokens,
		"fuses": _fuses,
		"deck_left": _deck.size(),
		"score": _total_score(),
		"current_pid": current_pid,
		"current_name": get_player_name(current_pid),
		"is_my_turn": current_pid == peer_id,
		"my_hand": my_masked,
		"other_hands": others,
		"log_line": _log_line,
		"game_over": _game_over,
		"won": _won,
	}


func apply_state(state: Dictionary) -> void:
	super.apply_state(state)
	var is_my_turn := bool(state.get("is_my_turn", false))
	var game_over := bool(state.get("game_over", false))
	var clues := int(state.get("clue_tokens", 0))

	_stats_label.text = "Clues: %d/%d  •  Fuses: %d/%d  •  Deck: %d  •  Score: %d/25" % [
		clues, MAX_CLUES,
		int(state.get("fuses", 0)), MAX_FUSES,
		int(state.get("deck_left", 0)),
		int(state.get("score", 0)),
	]

	clear_children(_stacks_row)
	var stacks: Dictionary = state.get("stacks", {})
	for suit in SUITS:
		var val := int(stacks.get(suit, 0))
		_stacks_row.add_child(ThemeManager.make_badge("%s: %d" % [suit.left(1), val], Color(SUIT_COLORS[suit])))

	if game_over:
		_turn_label.text = "Game Finished"
	elif is_my_turn:
		_turn_label.text = "★ YOUR TURN — Clue a teammate, Play, or Discard"
		_turn_label.add_theme_color_override("font_color", ThemeManager.ACCENT_GREEN)
	else:
		_turn_label.text = "%s's Turn..." % str(state.get("current_name", "Player"))
		_turn_label.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)

	_log_label.text = str(state.get("log_line", ""))

	clear_children(_result_mount)
	if game_over:
		var won := bool(state.get("won", false))
		_result_mount.add_child(make_result_banner(
			won,
			"FIREWORKS COMPLETE!" if won else "FUSE BLOWN!",
			str(state.get("log_line", "")),
			func(): send_action({"type": "restart"})
		))

	# Render teammates' visible hands
	clear_children(_teammates_box)
	var found_target := false
	for other in state.get("other_hands", []):
		var opid := int(other["pid"])
		if opid == _clue_target_pid:
			found_target = true
		var panel := PanelContainer.new()
		var selected_target := (opid == _clue_target_pid) and is_my_turn and not game_over
		panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(
			ThemeManager.SURFACE,
			ThemeManager.ACCENT_BLUE if selected_target else ThemeManager.BORDER_SUBTLE,
			14, 2, 10
		))
		_teammates_box.add_child(panel)

		var pv := VBoxContainer.new()
		pv.add_theme_constant_override("separation", 6)
		panel.add_child(pv)

		var hdr_row := HBoxContainer.new()
		pv.add_child(hdr_row)
		var name_lbl := Label.new()
		name_lbl.text = str(other["name"])
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 18)
		hdr_row.add_child(name_lbl)

		if is_my_turn and not game_over and clues > 0:
			var cbtn := Button.new()
			cbtn.text = "Clue %s" % str(other["name"])
			cbtn.custom_minimum_size.y = 38
			ThemeManager.style_outline_button(cbtn, ThemeManager.ACCENT_BLUE)
			cbtn.pressed.connect(_on_pick_clue_target.bind(opid))
			hdr_row.add_child(cbtn)

		var cards_row := HBoxContainer.new()
		cards_row.add_theme_constant_override("separation", 6)
		pv.add_child(cards_row)

		for card in other.get("hand", []):
			var known_tag := ""
			if bool(card["known_suit"]) and bool(card["known_value"]):
				known_tag = "KNOWN"
			elif bool(card["known_suit"]):
				known_tag = "Knows Color"
			elif bool(card["known_value"]):
				known_tag = "Knows #"
			var cv: CardView = create_card_view()
			cv.configure({
				"title": "%s\n%d" % [str(card["suit"]), int(card["value"])],
				"title_size": 20,
				"badge": str(card["suit"]).to_upper(),
				"body": "",
				"footer": known_tag,
				"color": SUIT_COLORS[str(card["suit"])],
				"playable": false,
				"min_size": Vector2(110, 128),
			})
			cards_row.add_child(cv)

	if not found_target:
		_clue_target_pid = 0
	_rebuild_clue_panel(state)

	# Render my hidden hand
	var my_hand: Array = state.get("my_hand", [])
	if _selected_my_index >= my_hand.size():
		_selected_my_index = -1

	clear_children(_my_hand_box)
	for c in my_hand:
		var idx := int(c["card_index"])
		var k_suit := bool(c["known_suit"])
		var k_val := bool(c["known_value"])
		var s_hint := str(c["suit_hint"])
		var v_hint := int(c["value_hint"])
		var cv: CardView = create_card_view()
		cv.configure({
			"card_index": idx,
			"face_down": true,
			"hint_color_text": s_hint.to_upper() if k_suit else "COLOR: ?",
			"hint_color_hex": SUIT_COLORS[s_hint] if k_suit else "#9BA6C2",
			"hint_number_text": str(v_hint) if k_val else "# ?",
			"hidden_title": str(v_hint) if k_val else "?",
			"hidden_subtitle": s_hint if k_suit else "Hidden Card",
			"footer": "SELECTED" if idx == _selected_my_index else "Tap to select",
			"selected": idx == _selected_my_index,
			"playable": is_my_turn and not game_over,
			"min_size": Vector2(126, 178),
		})
		cv.card_pressed.connect(func(d: Dictionary):
			_selected_my_index = int(d["card_index"])
			apply_state(latest_state)
		)
		_my_hand_box.add_child(cv)

	_play_btn.disabled = (not is_my_turn) or game_over or _selected_my_index < 0
	_discard_btn.disabled = (not is_my_turn) or game_over or _selected_my_index < 0


func _on_pick_clue_target(opid: int) -> void:
	_clue_target_pid = opid
	_rebuild_clue_panel(latest_state)


func _rebuild_clue_panel(state: Dictionary) -> void:
	var is_my_turn := bool(state.get("is_my_turn", false))
	var game_over := bool(state.get("game_over", false))
	var clues := int(state.get("clue_tokens", 0))
	if not is_my_turn or game_over or clues <= 0 or _clue_target_pid == 0:
		_clue_panel.visible = false
		return

	var target_hand: Array = []
	for o in state.get("other_hands", []):
		if int(o["pid"]) == _clue_target_pid:
			target_hand = o["hand"]
			break
	if target_hand.is_empty():
		_clue_panel.visible = false
		return

	_clue_panel.visible = true
	clear_children(_clue_buttons_box)

	var seen_suits: Dictionary = {}
	var seen_vals: Dictionary = {}
	for c in target_hand:
		seen_suits[str(c["suit"])] = true
		seen_vals[int(c["value"])] = true

	for suit in seen_suits.keys():
		var b := Button.new()
		b.text = suit
		ThemeManager.style_accent_button(b, Color(SUIT_COLORS[suit]))
		b.pressed.connect(func():
			var target := _clue_target_pid
			_clue_target_pid = 0
			send_action({"type": "give_clue", "target_id": target, "clue_type": "suit", "clue_value": suit})
		)
		_clue_buttons_box.add_child(b)

	var vals := seen_vals.keys()
	vals.sort()
	for val in vals:
		var b := Button.new()
		b.text = "Number %d" % int(val)
		ThemeManager.style_outline_button(b, ThemeManager.ACCENT_YELLOW)
		b.pressed.connect(func():
			var target := _clue_target_pid
			_clue_target_pid = 0
			send_action({"type": "give_clue", "target_id": target, "clue_type": "value", "clue_value": int(val)})
		)
		_clue_buttons_box.add_child(b)


func _on_play_selected() -> void:
	if _selected_my_index < 0:
		return
	var idx := _selected_my_index
	_selected_my_index = -1
	send_action({"type": "play_card", "card_index": idx})


func _on_discard_selected() -> void:
	if _selected_my_index < 0:
		return
	var idx := _selected_my_index
	_selected_my_index = -1
	send_action({"type": "discard_card", "card_index": idx})
