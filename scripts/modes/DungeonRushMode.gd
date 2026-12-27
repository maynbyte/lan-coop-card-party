class_name DungeonRushMode
extends GameModeBase
## Mode 1: Real-Time Dungeon Rush (5-Minute Dungeon inspired).
## No turns! All players simultaneously play symbol cards to clear 10 obstacles + Boss before time expires.

const DATA_PATH := "res://data/dungeon_rush_cards.json"
const RUN_TIME_SEC := 180.0
const HAND_LIMIT := 4
const ENCOUNTER_COUNT := 10

var _config: Dictionary = {}
var _time_left: float = RUN_TIME_SEC
var _timer_sync_accum: float = 0.0
var _encounters: Array = []
var _encounter_index: int = 0
var _remaining_reqs: Array = []
var _player_states: Dictionary = {} # pid -> {hero, deck, discard, hand, skill_cd}
var _log_line: String = "Slam matching symbols to clear the dungeon!"
var _game_over: bool = false
var _won: bool = false
var _next_card_uid: int = 1

# UI Nodes
var _timer_label: Label
var _timer_bar: ProgressBar
var _progress_label: Label
var _encounter_panel: PanelContainer
var _encounter_title: Label
var _encounter_kind: Label
var _reqs_box: HFlowContainer
var _log_label: Label
var _skill_btn: Button
var _cycle_btn: Button
var _hand_box: HBoxContainer
var _result_mount: VBoxContainer


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	# Timer + Progress Row
	var hud_row := HBoxContainer.new()
	hud_row.add_theme_constant_override("separation", 10)
	root.add_child(hud_row)

	_timer_label = Label.new()
	_timer_label.text = "03:00"
	_timer_label.add_theme_font_size_override("font_size", 28)
	_timer_label.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
	hud_row.add_child(_timer_label)

	_progress_label = Label.new()
	_progress_label.text = "Room 1 / 11"
	_progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress_label.add_theme_font_size_override("font_size", 20)
	_progress_label.add_theme_color_override("font_color", ThemeManager.TEXT_MUTED)
	hud_row.add_child(_progress_label)

	_timer_bar = ProgressBar.new()
	_timer_bar.max_value = RUN_TIME_SEC
	_timer_bar.value = RUN_TIME_SEC
	_timer_bar.show_percentage = false
	_timer_bar.custom_minimum_size.y = 14
	root.add_child(_timer_bar)

	# Encounter Card Panel
	_encounter_panel = PanelContainer.new()
	_encounter_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_encounter_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.SURFACE, ThemeManager.ACCENT_RED, 18, 3, 18))
	root.add_child(_encounter_panel)

	var enc_vbox := VBoxContainer.new()
	enc_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	enc_vbox.add_theme_constant_override("separation", 12)
	_encounter_panel.add_child(enc_vbox)

	_encounter_kind = Label.new()
	_encounter_kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_encounter_kind.add_theme_font_size_override("font_size", 16)
	_encounter_kind.add_theme_color_override("font_color", ThemeManager.ACCENT_RED)
	enc_vbox.add_child(_encounter_kind)

	_encounter_title = Label.new()
	_encounter_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_encounter_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_encounter_title.add_theme_font_size_override("font_size", 30)
	enc_vbox.add_child(_encounter_title)

	var need_lbl := make_section_label("Symbols Still Needed:", 16, ThemeManager.TEXT_MUTED)
	need_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enc_vbox.add_child(need_lbl)

	_reqs_box = HFlowContainer.new()
	_reqs_box.alignment = FlowContainer.ALIGNMENT_CENTER
	_reqs_box.add_theme_constant_override("h_separation", 8)
	_reqs_box.add_theme_constant_override("v_separation", 8)
	enc_vbox.add_child(_reqs_box)

	_log_label = Label.new()
	_log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.add_theme_font_size_override("font_size", 16)
	_log_label.add_theme_color_override("font_color", ThemeManager.ACCENT_TEAL)
	root.add_child(_log_label)

	# Result mount (shown on win/loss)
	_result_mount = VBoxContainer.new()
	root.add_child(_result_mount)

	# Hero Action Row
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	root.add_child(action_row)

	_skill_btn = Button.new()
	_skill_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skill_btn.text = "Hero Skill"
	_skill_btn.pressed.connect(func(): send_action({"type": "use_skill"}))
	action_row.add_child(_skill_btn)

	_cycle_btn = Button.new()
	_cycle_btn.text = "Cycle (-3s)"
	ThemeManager.style_outline_button(_cycle_btn, ThemeManager.ACCENT_ORANGE)
	_cycle_btn.pressed.connect(func(): send_action({"type": "cycle_hand"}))
	action_row.add_child(_cycle_btn)

	# Hand Scroll Area
	var hand_scroll := ScrollContainer.new()
	hand_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hand_scroll.custom_minimum_size.y = 216
	root.add_child(hand_scroll)

	_hand_box = HBoxContainer.new()
	_hand_box.add_theme_constant_override("separation", 10)
	_hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_hand_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_scroll.add_child(_hand_box)


func host_start_game() -> void:
	_config = CardData.load_json(DATA_PATH)
	_time_left = RUN_TIME_SEC
	_timer_sync_accum = 0.0
	_game_over = false
	_won = false
	_encounter_index = 0
	_next_card_uid = 1
	_log_line = "GO! Play matching symbols together!"

	var all_obstacles: Array = CardData.shuffled_copy(_config.get("obstacles", []))
	var bosses: Array = CardData.shuffled_copy(_config.get("bosses", []))
	_encounters = []
	for i in range(mini(ENCOUNTER_COUNT, all_obstacles.size())):
		_encounters.append(all_obstacles[i])
	if not bosses.is_empty():
		_encounters.append(bosses[0])

	_remaining_reqs = _encounters[0]["req"].duplicate() if not _encounters.is_empty() else []

	_player_states.clear()
	var heroes: Array = _config.get("heroes", [])
	for idx in range(ordered_player_ids.size()):
		var pid: int = ordered_player_ids[idx]
		var hero: Dictionary = heroes[idx % heroes.size()].duplicate(true)
		var deck := _build_hero_deck(hero)
		var hand := CardData.draw_cards(deck, [], HAND_LIMIT)
		_player_states[pid] = {
			"hero": hero,
			"deck": deck,
			"discard": [],
			"hand": hand,
			"skill_cd": 0.0,
		}


func _build_hero_deck(hero: Dictionary) -> Array:
	var deck: Array = []
	var weights: Dictionary = hero.get("deck_weights", {})
	var symbols_cfg: Dictionary = _config.get("symbols", {})
	for key in weights.keys():
		var count := int(weights[key])
		for _i in range(count):
			var uid := _next_card_uid
			_next_card_uid += 1
			if key == "WILD":
				deck.append({
					"uid": uid,
					"kind": "WILD",
					"title": "WILD",
					"badge": "ANY",
					"body": "Clears any 1 needed symbol!",
					"color": "#38D9A9",
				})
			elif key == "TEAM_DRAW":
				deck.append({
					"uid": uid,
					"kind": "TEAM_DRAW",
					"title": "Rally!",
					"badge": "TEAM",
					"body": "All players draw +1 card & +5s!",
					"color": "#FF922B",
				})
			else:
				var sym: Dictionary = symbols_cfg.get(key, {"label": key, "icon": "*", "color": "#4DABF7"})
				deck.append({
					"uid": uid,
					"kind": "SYMBOL",
					"symbol": key,
					"title": "%s\n%s" % [sym["icon"], sym["label"]],
					"badge": "ACTION",
					"body": "Matches 1 %s" % sym["label"],
					"color": sym["color"],
				})
	deck.shuffle()
	return deck


func host_tick(delta: float) -> void:
	if _game_over:
		return
	_time_left = maxf(0.0, _time_left - delta)
	for pid in _player_states.keys():
		var st: Dictionary = _player_states[pid]
		st["skill_cd"] = maxf(0.0, float(st["skill_cd"]) - delta)

	if _time_left <= 0.0:
		_game_over = true
		_won = false
		_log_line = "Time ran out at room %d/%d!" % [_encounter_index + 1, _encounters.size()]
		sync_all_peers()
		return

	_timer_sync_accum += delta
	if _timer_sync_accum >= 0.5:
		_timer_sync_accum = 0.0
		sync_all_peers()


func host_bot_tick() -> void:
	if _game_over:
		return
	for pid in ordered_player_ids:
		if not is_bot(pid) or not _player_states.has(pid):
			continue
		var st: Dictionary = _player_states[pid]
		var hand: Array = st["hand"]
		var acted := false
		for i in range(hand.size()):
			if _can_play_card(hand[i]):
				handle_action(pid, {"type": "play_card", "card_index": i})
				acted = true
				break
		if not acted and float(st["skill_cd"]) <= 0.0:
			handle_action(pid, {"type": "use_skill"})


func handle_action(sender_id: int, action: Dictionary) -> void:
	var a_type := str(action.get("type", ""))
	if a_type == "restart" and sender_id == 1:
		host_start_game()
		sync_all_peers()
		return
	if _game_over or not _player_states.has(sender_id):
		return

	var st: Dictionary = _player_states[sender_id]
	var pname := get_player_name(sender_id)

	match a_type:
		"play_card":
			var idx := int(action.get("card_index", -1))
			var hand: Array = st["hand"]
			if idx < 0 or idx >= hand.size():
				return
			var card: Dictionary = hand[idx]
			if not _can_play_card(card):
				return
			hand.remove_at(idx)
			st["discard"].append(card)

			if card["kind"] == "SYMBOL":
				var sym: String = card["symbol"]
				var pos := _remaining_reqs.find(sym)
				if pos != -1:
					_remaining_reqs.remove_at(pos)
					_log_line = "%s matched %s!" % [pname, sym]
			elif card["kind"] == "WILD":
				if not _remaining_reqs.is_empty():
					var cleared: String = _remaining_reqs.pop_front()
					_log_line = "%s played WILD to clear %s!" % [pname, cleared]
			elif card["kind"] == "TEAM_DRAW":
				_time_left = minf(RUN_TIME_SEC, _time_left + 5.0)
				for other_pid in _player_states.keys():
					var ost: Dictionary = _player_states[other_pid]
					if ost["hand"].size() < HAND_LIMIT + 1:
						ost["hand"].append_array(CardData.draw_cards(ost["deck"], ost["discard"], 1))
				_log_line = "%s rallied the team (+1 card & +5s)!" % pname

			_refill_hand(sender_id)
			_check_encounter_cleared(pname)
			sync_all_peers()

		"use_skill":
			if float(st["skill_cd"]) > 0.0:
				return
			var hero: Dictionary = st["hero"]
			var eff: Dictionary = hero.get("skill_effect", {})
			st["skill_cd"] = float(hero.get("skill_cooldown", 15.0))
			var etype := str(eff.get("type", ""))
			if etype == "clear_symbols":
				for sym in eff.get("symbols", []):
					var pos := _remaining_reqs.find(sym)
					if pos != -1:
						_remaining_reqs.remove_at(pos)
			elif etype == "time_and_clear":
				_time_left = minf(RUN_TIME_SEC, _time_left + float(eff.get("seconds", 10.0)))
				for sym in eff.get("symbols", []):
					var pos := _remaining_reqs.find(sym)
					if pos != -1:
						_remaining_reqs.remove_at(pos)
			elif etype == "clear_and_draw":
				for sym in eff.get("symbols", []):
					var pos := _remaining_reqs.find(sym)
					if pos != -1:
						_remaining_reqs.remove_at(pos)
				st["hand"].append_array(CardData.draw_cards(st["deck"], st["discard"], int(eff.get("draw", 1))))
			elif etype == "arrow_plus_any":
				var pos := _remaining_reqs.find("ARROW")
				if pos != -1:
					_remaining_reqs.remove_at(pos)
				if not _remaining_reqs.is_empty():
					_remaining_reqs.pop_front()
			_log_line = "%s triggered %s!" % [pname, hero["skill_name"]]
			_check_encounter_cleared(pname)
			sync_all_peers()

		"cycle_hand":
			var hand: Array = st["hand"]
			if hand.is_empty():
				return
			var discarded = hand.pop_front()
			st["discard"].append(discarded)
			_time_left = maxf(1.0, _time_left - 3.0)
			_refill_hand(sender_id)
			_log_line = "%s cycled a card (-3s)." % pname
			sync_all_peers()


func _can_play_card(card: Dictionary) -> bool:
	var kind := str(card.get("kind", ""))
	if kind == "TEAM_DRAW":
		return true
	if kind == "WILD":
		return not _remaining_reqs.is_empty()
	if kind == "SYMBOL":
		return _remaining_reqs.has(str(card.get("symbol", "")))
	return false


func _refill_hand(pid: int) -> void:
	var st: Dictionary = _player_states[pid]
	var missing: int = HAND_LIMIT - st["hand"].size()
	if missing > 0:
		st["hand"].append_array(CardData.draw_cards(st["deck"], st["discard"], missing))


func _check_encounter_cleared(by_player: String) -> void:
	if not _remaining_reqs.is_empty():
		return
	_encounter_index += 1
	if _encounter_index >= _encounters.size():
		_game_over = true
		_won = true
		_log_line = "VICTORY! %s landed the final blow with %.0fs left!" % [by_player, _time_left]
	else:
		_remaining_reqs = _encounters[_encounter_index]["req"].duplicate()
		_log_line = "Room cleared! Next: %s" % _encounters[_encounter_index]["name"]


func get_state_for_peer(peer_id: int) -> Dictionary:
	var enc: Dictionary = _encounters[mini(_encounter_index, _encounters.size() - 1)] if not _encounters.is_empty() else {}
	var pst: Dictionary = _player_states.get(peer_id, {})
	var hand_view: Array = []
	for i in range(pst.get("hand", []).size()):
		var c: Dictionary = pst["hand"][i].duplicate(true)
		c["card_index"] = i
		c["playable"] = (not _game_over) and _can_play_card(c)
		hand_view.append(c)
	return {
		"time_left": _time_left,
		"encounter_index": _encounter_index,
		"total_encounters": _encounters.size(),
		"encounter_name": str(enc.get("name", "")),
		"encounter_kind": str(enc.get("kind", "")),
		"remaining_reqs": _remaining_reqs.duplicate(),
		"symbols": _config.get("symbols", {}),
		"log_line": _log_line,
		"game_over": _game_over,
		"won": _won,
		"hero": pst.get("hero", {}),
		"skill_cd": float(pst.get("skill_cd", 0.0)),
		"my_hand": hand_view,
	}


func apply_state(state: Dictionary) -> void:
	super.apply_state(state)
	var secs := int(ceil(float(state.get("time_left", 0.0))))
	_timer_label.text = "%02d:%02d" % [secs / 60, secs % 60]
	_timer_label.add_theme_color_override("font_color", ThemeManager.ACCENT_RED if secs <= 30 else ThemeManager.ACCENT_YELLOW)
	_timer_bar.value = float(state.get("time_left", 0.0))

	var enc_idx := int(state.get("encounter_index", 0))
	var total := int(state.get("total_encounters", 1))
	_progress_label.text = "Room %d / %d" % [mini(enc_idx + 1, total), total]
	_encounter_kind.text = str(state.get("encounter_kind", "")).to_upper()
	_encounter_title.text = str(state.get("encounter_name", ""))
	_log_label.text = str(state.get("log_line", ""))

	clear_children(_reqs_box)
	var symbols: Dictionary = state.get("symbols", {})
	for req in state.get("remaining_reqs", []):
		var sym: Dictionary = symbols.get(req, {"icon": "*", "label": req, "color": "#4DABF7"})
		_reqs_box.add_child(ThemeManager.make_badge("%s %s" % [sym["icon"], sym["label"]], Color(sym["color"])))

	var hero: Dictionary = state.get("hero", {})
	var cd := float(state.get("skill_cd", 0.0))
	var game_over := bool(state.get("game_over", false))
	_skill_btn.disabled = game_over or cd > 0.0
	if cd > 0.0:
		_skill_btn.text = "%s (%.0fs)" % [str(hero.get("skill_name", "Skill")), ceil(cd)]
	else:
		_skill_btn.text = "★ %s" % str(hero.get("skill_name", "Skill"))
	ThemeManager.style_accent_button(_skill_btn, Color(str(hero.get("color", "#4DABF7"))))
	_cycle_btn.disabled = game_over

	clear_children(_result_mount)
	if game_over:
		var won := bool(state.get("won", false))
		_result_mount.add_child(make_result_banner(
			won,
			"DUNGEON CONQUERED!" if won else "TIME'S UP!",
			str(state.get("log_line", "")),
			func(): send_action({"type": "restart"})
		))

	clear_children(_hand_box)
	for card in state.get("my_hand", []):
		var cv: CardView = create_card_view()
		cv.configure({
			"card_index": card["card_index"],
			"title": card["title"],
			"badge": card["badge"],
			"body": card["body"],
			"color": card["color"],
			"playable": card["playable"],
			"min_size": Vector2(148, 198),
		})
		cv.card_pressed.connect(func(d: Dictionary): send_action({"type": "play_card", "card_index": int(d["card_index"])}))
		_hand_box.add_child(cv)
