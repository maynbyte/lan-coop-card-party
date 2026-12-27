class_name CrisisSurvivalMode
extends GameModeBase
## Mode 5: Simultaneous Crisis Survival aboard S.S. Horizon.
## Survive 7 shipwide disasters! Players can pass 1 card directly to a teammate's phone,
## then lock in 1 Action Card simultaneously before the timer runs out.

const DATA_PATH := "res://data/crisis_survival_cards.json"
const ROUND_TIMER_SEC := 35.0
const HAND_SIZE := 4
const MAX_STAT := 10

var _config: Dictionary = {}
var _crises: Array = []
var _deck: Array = []
var _discard: Array = []
var _round_idx: int = 0
var _stats: Dictionary = {"hull": 8, "power": 8, "oxygen": 8, "morale": 8}
var _phase: String = "plan" # "plan" | "reveal" | "ended"
var _time_left: float = ROUND_TIMER_SEC
var _timer_sync_accum: float = 0.0
var _hands: Dictionary = {} # pid -> Array of card dicts
var _locked_cards: Dictionary = {} # pid -> card dict
var _passed_this_round: Dictionary = {} # pid -> bool
var _reveal_summary: String = ""
var _reveal_entries: Array = []
var _won: bool = false

# Client UI state
var _selected_card_idx: int = -1
var _pass_target_pid: int = 0

var _round_lbl: Label
var _stats_row: HFlowContainer
var _crisis_panel: PanelContainer
var _crisis_title: Label
var _crisis_desc: Label
var _crisis_req: Label
var _status_lbl: Label
var _reveal_box: HFlowContainer
var _pass_row: HFlowContainer
var _lock_btn: Button
var _next_btn: Button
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
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	_round_lbl = Label.new()
	_round_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_lbl.add_theme_font_size_override("font_size", 20)
	_round_lbl.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
	root.add_child(_round_lbl)

	_stats_row = HFlowContainer.new()
	_stats_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_stats_row.add_theme_constant_override("h_separation", 8)
	_stats_row.add_theme_constant_override("v_separation", 8)
	root.add_child(_stats_row)

	# Crisis Card
	_crisis_panel = PanelContainer.new()
	_crisis_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.SURFACE, ThemeManager.ACCENT_RED, 16, 3, 14))
	root.add_child(_crisis_panel)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	_crisis_panel.add_child(cv)

	_crisis_title = Label.new()
	_crisis_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crisis_title.add_theme_font_size_override("font_size", 24)
	_crisis_title.add_theme_color_override("font_color", ThemeManager.ACCENT_RED)
	cv.add_child(_crisis_title)

	_crisis_desc = make_section_label("", 15, ThemeManager.TEXT_PRIMARY)
	_crisis_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(_crisis_desc)

	_crisis_req = Label.new()
	_crisis_req.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crisis_req.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_crisis_req.add_theme_font_size_override("font_size", 18)
	_crisis_req.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
	cv.add_child(_crisis_req)

	_status_lbl = make_section_label("", 15, ThemeManager.ACCENT_TEAL)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_status_lbl)

	_reveal_box = HFlowContainer.new()
	_reveal_box.alignment = FlowContainer.ALIGNMENT_CENTER
	_reveal_box.add_theme_constant_override("h_separation", 8)
	_reveal_box.add_theme_constant_override("v_separation", 8)
	root.add_child(_reveal_box)

	_result_mount = VBoxContainer.new()
	root.add_child(_result_mount)

	_next_btn = Button.new()
	_next_btn.visible = false
	_next_btn.text = "Next Crisis →"
	ThemeManager.style_accent_button(_next_btn, ThemeManager.ACCENT_BLUE)
	_next_btn.pressed.connect(func(): send_action({"type": "next_crisis"}))
	root.add_child(_next_btn)

	# Pass Card to Teammate Row
	root.add_child(make_section_label("Select a card below to Lock In — or Pass it to a teammate (1/round):", 15, ThemeManager.TEXT_MUTED))
	_pass_row = HFlowContainer.new()
	_pass_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_pass_row.add_theme_constant_override("h_separation", 8)
	_pass_row.add_theme_constant_override("v_separation", 8)
	root.add_child(_pass_row)

	_lock_btn = Button.new()
	_lock_btn.text = "Lock In Selected Action Card"
	ThemeManager.style_accent_button(_lock_btn, ThemeManager.ACCENT_GREEN)
	_lock_btn.pressed.connect(_on_lock_pressed)
	root.add_child(_lock_btn)

	var hand_scroll := ScrollContainer.new()
	hand_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hand_scroll.custom_minimum_size.y = 208
	root.add_child(hand_scroll)

	_hand_box = HBoxContainer.new()
	_hand_box.add_theme_constant_override("separation", 10)
	_hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_hand_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_scroll.add_child(_hand_box)


func host_start_game() -> void:
	_config = CardData.load_json(DATA_PATH)
	_crises = _config.get("crises", []).duplicate(true)
	_round_idx = 0
	_stats = {"hull": 8, "power": 8, "oxygen": 8, "morale": 8}
	_won = false
	_deck.clear()
	_discard.clear()
	var templates: Array = _config.get("action_cards", [])
	for _copy in range(4):
		for tpl in templates:
			_deck.append(tpl.duplicate(true))
	_deck.shuffle()

	_hands.clear()
	for pid in ordered_player_ids:
		_hands[pid] = CardData.draw_cards(_deck, _discard, HAND_SIZE)
	_start_plan_phase()


func _start_plan_phase() -> void:
	_phase = "plan"
	_time_left = ROUND_TIMER_SEC
	_timer_sync_accum = 0.0
	_locked_cards.clear()
	_passed_this_round.clear()
	_reveal_entries.clear()
	_reveal_summary = "Discuss with your crew, pass a card if needed, and lock in!"
	for pid in ordered_player_ids:
		var missing: int = HAND_SIZE - _hands[pid].size()
		if missing > 0:
			_hands[pid].append_array(CardData.draw_cards(_deck, _discard, missing))


func host_tick(delta: float) -> void:
	if _phase != "plan":
		return
	_time_left = maxf(0.0, _time_left - delta)
	if _time_left <= 0.0:
		# Auto-lock first card for anyone who didn't lock in time
		for pid in ordered_player_ids:
			if not _locked_cards.has(pid) and not _hands[pid].is_empty():
				_locked_cards[pid] = _hands[pid].pop_front()
		_resolve_crisis()
		sync_all_peers()
		return
	_timer_sync_accum += delta
	if _timer_sync_accum >= 0.5:
		_timer_sync_accum = 0.0
		sync_all_peers()


func host_bot_tick() -> void:
	if _phase != "plan":
		return
	var crisis: Dictionary = _crises[_round_idx]
	var req_domain := str(crisis["req_domain"])
	for pid in ordered_player_ids:
		if not is_bot(pid) or _locked_cards.has(pid):
			continue
		var hand: Array = _hands[pid]
		var best_idx := 0
		var best_score := -1
		for i in range(hand.size()):
			var c: Dictionary = hand[i]
			var s := int(c["value"]) if (str(c["domain"]) == req_domain or str(c["domain"]) == "WILD") else 0
			if s > best_score:
				best_score = s
				best_idx = i
		handle_action(pid, {"type": "lock_card", "card_index": best_idx})


func handle_action(sender_id: int, action: Dictionary) -> void:
	var a_type := str(action.get("type", ""))
	if a_type == "restart" and sender_id == 1:
		host_start_game()
		sync_all_peers()
		return

	match a_type:
		"pass_card":
			if _phase != "plan" or _locked_cards.has(sender_id) or bool(_passed_this_round.get(sender_id, false)):
				return
			var idx := int(action.get("card_index", -1))
			var target_pid := int(action.get("target_pid", 0))
			if target_pid == sender_id or not _hands.has(target_pid):
				return
			var hand: Array = _hands[sender_id]
			if idx < 0 or idx >= hand.size():
				return
			var card: Dictionary = hand[idx]
			hand.remove_at(idx)
			_hands[target_pid].append(card)
			_passed_this_round[sender_id] = true
			_reveal_summary = "%s passed a card to %s!" % [get_player_name(sender_id), get_player_name(target_pid)]
			sync_all_peers()

		"lock_card":
			if _phase != "plan" or _locked_cards.has(sender_id):
				return
			var idx := int(action.get("card_index", -1))
			var hand: Array = _hands[sender_id]
			if idx < 0 or idx >= hand.size():
				return
			var card: Dictionary = hand[idx]
			hand.remove_at(idx)
			_locked_cards[sender_id] = card
			if _locked_cards.size() >= ordered_player_ids.size():
				_resolve_crisis()
			sync_all_peers()

		"next_crisis":
			if _phase != "reveal" or sender_id != 1:
				return
			if _round_idx + 1 >= _crises.size():
				_phase = "ended"
				_won = true
				_reveal_summary = "S.S. Horizon survived all 7 crises and reached safety!"
			else:
				_round_idx += 1
				_start_plan_phase()
			sync_all_peers()


func _resolve_crisis() -> void:
	var crisis: Dictionary = _crises[_round_idx]
	var req_domain := str(crisis["req_domain"])
	var threshold := int(crisis["req_per_player"]) * maxi(1, ordered_player_ids.size())
	var total_power := 0
	_reveal_entries.clear()

	for pid in ordered_player_ids:
		var card: Dictionary = _locked_cards.get(pid, {})
		if card.is_empty():
			continue
		_discard.append(card)
		var matched := str(card["domain"]) == req_domain or str(card["domain"]) == "WILD"
		var contrib := int(card["value"]) if matched else 1
		total_power += contrib
		_reveal_entries.append({
			"name": get_player_name(pid),
			"title": str(card["title"]),
			"contrib": contrib,
			"matched": matched,
			"color": str(card["color"]),
		})
		if card.has("side_stat"):
			var ss := str(card["side_stat"])
			var gain := int(card.get("side_gain", 1))
			if ss == "lowest":
				ss = _get_lowest_stat()
			_stats[ss] = mini(MAX_STAT, int(_stats[ss]) + gain)

	if total_power >= threshold:
		var bstat := str(crisis["pass_bonus_stat"])
		_stats[bstat] = mini(MAX_STAT, int(_stats[bstat]) + int(crisis["pass_bonus"]))
		_reveal_summary = "CRISIS AVERTED! (%d / %d) +%d %s!" % [total_power, threshold, int(crisis["pass_bonus"]), bstat.to_upper()]
	else:
		var fstat := str(crisis["fail_stat"])
		var loss := int(crisis["fail_loss"])
		_stats[fstat] = maxi(0, int(_stats[fstat]) - loss)
		_reveal_summary = "CRISIS HIT! (%d / %d) -%d %s!" % [total_power, threshold, loss, fstat.to_upper()]

	for key in _stats.keys():
		if int(_stats[key]) <= 0:
			_phase = "ended"
			_won = false
			_reveal_summary = "SHIP LOST! %s dropped to 0 on Crisis %d." % [key.to_upper(), _round_idx + 1]
			return

	_phase = "reveal"


func _get_lowest_stat() -> String:
	var best := "hull"
	var best_val := 999
	for k in _stats.keys():
		if int(_stats[k]) < best_val:
			best_val = int(_stats[k])
			best = k
	return best


func get_state_for_peer(peer_id: int) -> Dictionary:
	var crisis: Dictionary = _crises[mini(_round_idx, _crises.size() - 1)]
	var threshold := int(crisis["req_per_player"]) * maxi(1, ordered_player_ids.size())
	var hand_view: Array = []
	var locked := _locked_cards.has(peer_id)
	for i in range(_hands.get(peer_id, []).size()):
		var c: Dictionary = _hands[peer_id][i].duplicate(true)
		c["card_index"] = i
		c["playable"] = (_phase == "plan") and (not locked)
		hand_view.append(c)

	var teammates: Array = []
	for pid in ordered_player_ids:
		if pid != peer_id:
			teammates.append({"pid": pid, "name": get_player_name(pid)})

	return {
		"phase": _phase,
		"round_num": _round_idx + 1,
		"total_rounds": _crises.size(),
		"time_left": _time_left,
		"stats": _stats.duplicate(true),
		"crisis_name": str(crisis["name"]),
		"crisis_desc": str(crisis["desc"]),
		"req_domain": str(crisis["req_domain"]),
		"req_threshold": threshold,
		"fail_stat": str(crisis["fail_stat"]),
		"fail_loss": int(crisis["fail_loss"]),
		"locked_count": _locked_cards.size(),
		"total_players": ordered_player_ids.size(),
		"i_locked": locked,
		"i_passed": bool(_passed_this_round.get(peer_id, false)),
		"teammates": teammates,
		"my_hand": hand_view,
		"reveal_summary": _reveal_summary,
		"reveal_entries": _reveal_entries.duplicate(true),
		"won": _won,
	}


func apply_state(state: Dictionary) -> void:
	super.apply_state(state)
	var phase := str(state.get("phase", "plan"))
	var locked := bool(state.get("i_locked", false))
	var passed := bool(state.get("i_passed", false))

	var time_str := "  •  ⏱ %ds" % int(ceil(float(state.get("time_left", 0.0)))) if phase == "plan" else ""
	_round_lbl.text = "Crisis %d / %d%s" % [int(state["round_num"]), int(state["total_rounds"]), time_str]

	clear_children(_stats_row)
	var stats: Dictionary = state.get("stats", {})
	var stat_colors := {"hull": "#4DABF7", "power": "#FFD43B", "oxygen": "#38D9A9", "morale": "#B197FC"}
	for key in ["hull", "power", "oxygen", "morale"]:
		var val := int(stats.get(key, 0))
		var col := ThemeManager.ACCENT_RED if val <= 3 else Color(stat_colors[key])
		_stats_row.add_child(ThemeManager.make_badge("%s: %d/%d" % [key.to_upper(), val, MAX_STAT], col))

	_crisis_title.text = str(state["crisis_name"])
	_crisis_desc.text = str(state["crisis_desc"])
	_crisis_req.text = "Need %d %s  (Fail: -%d %s)" % [
		int(state["req_threshold"]),
		str(state["req_domain"]),
		int(state["fail_loss"]),
		str(state["fail_stat"]).to_upper(),
	]

	if phase == "plan":
		_status_lbl.text = "%s  (%d/%d Locked In)" % [str(state["reveal_summary"]), int(state["locked_count"]), int(state["total_players"])]
	else:
		_status_lbl.text = str(state["reveal_summary"])

	clear_children(_reveal_box)
	if phase == "reveal":
		for e in state.get("reveal_entries", []):
			var tag := "%s: %s (+%d)" % [e["name"], e["title"], int(e["contrib"])]
			_reveal_box.add_child(ThemeManager.make_badge(tag, Color(e["color"])))

	clear_children(_result_mount)
	if phase == "ended":
		var won := bool(state.get("won", false))
		_result_mount.add_child(make_result_banner(
			won,
			"RESCUE REACHED!" if won else "S.S. HORIZON LOST",
			str(state["reveal_summary"]),
			func(): send_action({"type": "restart"})
		))

	_next_btn.visible = (phase == "reveal") and is_host_mode

	var my_hand: Array = state.get("my_hand", [])
	if _selected_card_idx >= my_hand.size():
		_selected_card_idx = -1

	# Pass-to-teammate buttons
	clear_children(_pass_row)
	if phase == "plan" and not locked and not passed and _selected_card_idx >= 0:
		for tm in state.get("teammates", []):
			var tpid := int(tm["pid"])
			var pbtn := Button.new()
			pbtn.text = "Pass Card → %s" % str(tm["name"])
			ThemeManager.style_outline_button(pbtn, ThemeManager.ACCENT_ORANGE)
			pbtn.pressed.connect(func():
				var idx := _selected_card_idx
				_selected_card_idx = -1
				send_action({"type": "pass_card", "card_index": idx, "target_pid": tpid})
			)
			_pass_row.add_child(pbtn)

	_lock_btn.visible = phase == "plan"
	_lock_btn.disabled = locked or _selected_card_idx < 0
	_lock_btn.text = "Card Locked In ✓ (Waiting for crew...)" if locked else "Lock In Selected Card"

	clear_children(_hand_box)
	for c in my_hand:
		var idx := int(c["card_index"])
		var cv: CardView = create_card_view()
		cv.configure({
			"card_index": idx,
			"title": c["title"],
			"badge": str(c["domain"]),
			"cost_text": "+%d" % int(c["value"]),
			"body": c["body"],
			"color": c["color"],
			"selected": idx == _selected_card_idx,
			"playable": c["playable"],
			"min_size": Vector2(150, 198),
		})
		cv.card_pressed.connect(func(d: Dictionary):
			_selected_card_idx = int(d["card_index"])
			apply_state(latest_state)
		)
		_hand_box.add_child(cv)


func _on_lock_pressed() -> void:
	if _selected_card_idx < 0:
		return
	var idx := _selected_card_idx
	_selected_card_idx = -1
	send_action({"type": "lock_card", "card_index": idx})
