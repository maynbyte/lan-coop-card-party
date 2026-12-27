class_name SecretClueMode
extends GameModeBase
## Mode 4: Secret Clue Party Word-Card Game (Just One inspired).
## One player is the Guesser (secret word is NEVER sent to their phone).
## All teammates submit a 1-word clue; duplicate or invalid clues auto-cancel before reveal!

const DATA_PATH := "res://data/secret_clue_words.json"
const TOTAL_ROUNDS := 8

var _deck: Array = []
var _round_num: int = 1
var _score: int = 0
var _guesser_idx: int = 0
var _phase: String = "clue" # "clue" | "guess" | "review" | "ended"
var _current_card: Dictionary = {}
var _submitted_clues: Dictionary = {} # pid -> raw_clue
var _surviving_clues: Array = [] # [{pid, name, clue}]
var _canceled_clues: Array = [] # [{pid, name, clue, reason}]
var _last_guess: String = ""
var _last_outcome: String = ""
var _pending_judge: bool = false

# UI Nodes
var _header_lbl: Label
var _role_panel: PanelContainer
var _role_title_lbl: Label
var _word_card_lbl: Label
var _status_lbl: Label
var _clues_flow: HFlowContainer
var _input_panel: PanelContainer
var _input_prompt: Label
var _line_edit: LineEdit
var _submit_btn: Button
var _secondary_btn: Button
var _judge_row: HBoxContainer
var _next_round_btn: Button
var _result_mount: VBoxContainer


func _build_ui() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 18)
	scroll.add_child(margin)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	_header_lbl = Label.new()
	_header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header_lbl.add_theme_font_size_override("font_size", 20)
	_header_lbl.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
	root.add_child(_header_lbl)

	# Secret Word / Role Card
	_role_panel = PanelContainer.new()
	_role_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.SURFACE, ThemeManager.ACCENT_YELLOW, 18, 3, 18))
	root.add_child(_role_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	_role_panel.add_child(rv)

	_role_title_lbl = Label.new()
	_role_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_role_title_lbl.add_theme_font_size_override("font_size", 17)
	_role_title_lbl.add_theme_color_override("font_color", ThemeManager.TEXT_MUTED)
	rv.add_child(_role_title_lbl)

	_word_card_lbl = Label.new()
	_word_card_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word_card_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_word_card_lbl.add_theme_font_size_override("font_size", 36)
	_word_card_lbl.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
	rv.add_child(_word_card_lbl)

	_status_lbl = make_section_label("", 16, ThemeManager.ACCENT_TEAL)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_status_lbl)

	# Clue Cards Grid
	_clues_flow = HFlowContainer.new()
	_clues_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	_clues_flow.add_theme_constant_override("h_separation", 10)
	_clues_flow.add_theme_constant_override("v_separation", 10)
	root.add_child(_clues_flow)

	# Input Panel (Clue or Guess)
	_input_panel = PanelContainer.new()
	root.add_child(_input_panel)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 10)
	_input_panel.add_child(iv)

	_input_prompt = make_section_label("", 16, ThemeManager.TEXT_PRIMARY)
	iv.add_child(_input_prompt)

	_line_edit = LineEdit.new()
	_line_edit.placeholder_text = "Type a single word..."
	_line_edit.max_length = 24
	iv.add_child(_line_edit)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	iv.add_child(btn_row)

	_submit_btn = Button.new()
	_submit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_submit_btn.text = "Submit"
	ThemeManager.style_accent_button(_submit_btn, ThemeManager.ACCENT_GREEN)
	_submit_btn.pressed.connect(_on_submit_pressed)
	btn_row.add_child(_submit_btn)

	_secondary_btn = Button.new()
	_secondary_btn.text = "Skip"
	ThemeManager.style_outline_button(_secondary_btn, ThemeManager.ACCENT_ORANGE)
	_secondary_btn.pressed.connect(func(): send_action({"type": "skip_guess"}))
	btn_row.add_child(_secondary_btn)

	# Teammate Judge Row (when guess isn't exact match, e.g., minor typo)
	_judge_row = HBoxContainer.new()
	_judge_row.visible = false
	_judge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_judge_row.add_theme_constant_override("separation", 10)
	root.add_child(_judge_row)

	var accept_btn := Button.new()
	accept_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	accept_btn.text = "✓ Close Enough (Count It!)"
	ThemeManager.style_accent_button(accept_btn, ThemeManager.ACCENT_GREEN)
	accept_btn.pressed.connect(func(): send_action({"type": "judge_guess", "accepted": true}))
	_judge_row.add_child(accept_btn)

	var reject_btn := Button.new()
	reject_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reject_btn.text = "✕ Wrong"
	ThemeManager.style_outline_button(reject_btn, ThemeManager.ACCENT_RED)
	reject_btn.pressed.connect(func(): send_action({"type": "judge_guess", "accepted": false}))
	_judge_row.add_child(reject_btn)

	_next_round_btn = Button.new()
	_next_round_btn.visible = false
	_next_round_btn.text = "Next Word Card →"
	ThemeManager.style_accent_button(_next_round_btn, ThemeManager.ACCENT_BLUE)
	_next_round_btn.pressed.connect(func(): send_action({"type": "next_round"}))
	root.add_child(_next_round_btn)

	_result_mount = VBoxContainer.new()
	root.add_child(_result_mount)


func host_start_game() -> void:
	var cfg: Dictionary = CardData.load_json(DATA_PATH)
	_deck = CardData.shuffled_copy(cfg.get("words", []))
	_round_num = 1
	_score = 0
	_guesser_idx = 0
	_start_round()


func _start_round() -> void:
	if _deck.is_empty():
		var cfg: Dictionary = CardData.load_json(DATA_PATH)
		_deck = CardData.shuffled_copy(cfg.get("words", []))
	_current_card = _deck.pop_back()
	_phase = "clue"
	_submitted_clues.clear()
	_surviving_clues.clear()
	_canceled_clues.clear()
	_last_guess = ""
	_last_outcome = ""
	_pending_judge = false


func _get_guesser_pid() -> int:
	if ordered_player_ids.is_empty():
		return 1
	return ordered_player_ids[_guesser_idx % ordered_player_ids.size()]


func host_bot_tick() -> void:
	if _phase == "ended":
		return
	var guesser := _get_guesser_pid()
	if _phase == "clue":
		var bot_clues: Array = _current_card.get("bot_clues", ["HINT"])
		var b_idx := 0
		for pid in ordered_player_ids:
			if pid == guesser or not is_bot(pid) or _submitted_clues.has(pid):
				continue
			var word: String = str(bot_clues[b_idx % bot_clues.size()])
			b_idx += 1
			handle_action(pid, {"type": "submit_clue", "clue": word})
			return
	elif _phase == "guess" and is_bot(guesser) and not _pending_judge:
		# Bot guesses correctly 75% of the time if at least 1 clue survived
		if not _surviving_clues.is_empty() and randf() < 0.75:
			handle_action(guesser, {"type": "submit_guess", "guess": str(_current_card["word"])})
		else:
			handle_action(guesser, {"type": "skip_guess"})


func handle_action(sender_id: int, action: Dictionary) -> void:
	var a_type := str(action.get("type", ""))
	if a_type == "restart" and sender_id == 1:
		host_start_game()
		sync_all_peers()
		return

	var guesser := _get_guesser_pid()

	match a_type:
		"submit_clue":
			if _phase != "clue" or sender_id == guesser or _submitted_clues.has(sender_id):
				return
			var raw := str(action.get("clue", "")).strip_edges()
			if raw.is_empty():
				return
			# Keep first word only
			var one_word := raw.split(" ", false)[0].left(20)
			_submitted_clues[sender_id] = one_word
			if _all_clue_givers_submitted():
				_deduplicate_clues()
				_phase = "guess"
			sync_all_peers()

		"submit_guess":
			if _phase != "guess" or sender_id != guesser or _pending_judge:
				return
			var guess := str(action.get("guess", "")).strip_edges()
			if guess.is_empty():
				return
			_last_guess = guess
			var norm_guess := _normalize_word(guess)
			var norm_target := _normalize_word(str(_current_card["word"]))
			if norm_guess == norm_target:
				_score += 1
				_last_outcome = "CORRECT! %s nailed '%s'!" % [get_player_name(guesser), _current_card["word"]]
				_phase = "review"
			else:
				# Allow non-guesser teammates (or host if only bots) to judge typos/synonyms
				_pending_judge = true
				_last_outcome = "%s guessed '%s' — does it count?" % [get_player_name(guesser), guess]
				var has_human_judge := false
				for pid in ordered_player_ids:
					if pid != guesser and not is_bot(pid):
						has_human_judge = true
						break
				if not has_human_judge:
					_finalize_judgment(false)
			sync_all_peers()

		"judge_guess":
			if _phase != "guess" or not _pending_judge or sender_id == guesser:
				return
			_finalize_judgment(bool(action.get("accepted", false)))
			sync_all_peers()

		"skip_guess":
			if _phase != "guess" or sender_id != guesser:
				return
			_last_outcome = "%s passed. The secret word was '%s'." % [get_player_name(guesser), _current_card["word"]]
			_phase = "review"
			sync_all_peers()

		"next_round":
			if _phase != "review" or sender_id != 1:
				return
			if _round_num >= TOTAL_ROUNDS:
				_phase = "ended"
			else:
				_round_num += 1
				_guesser_idx = (_guesser_idx + 1) % ordered_player_ids.size()
				_start_round()
			sync_all_peers()


func _finalize_judgment(accepted: bool) -> void:
	_pending_judge = false
	if accepted:
		_score += 1
		_last_outcome = "ACCEPTED! '%s' counts for '%s'!" % [_last_guess, _current_card["word"]]
	else:
		_last_outcome = "Not quite! '%s' missed — the word was '%s'." % [_last_guess, _current_card["word"]]
	_phase = "review"


func _all_clue_givers_submitted() -> bool:
	var guesser := _get_guesser_pid()
	for pid in ordered_player_ids:
		if pid != guesser and not _submitted_clues.has(pid):
			return false
	return true


func _deduplicate_clues() -> void:
	_surviving_clues.clear()
	_canceled_clues.clear()
	var secret_norm := _normalize_word(str(_current_card["word"]))
	var counts: Dictionary = {}
	var norm_map: Dictionary = {}

	for pid in _submitted_clues.keys():
		var norm := _normalize_word(str(_submitted_clues[pid]))
		norm_map[pid] = norm
		counts[norm] = int(counts.get(norm, 0)) + 1

	for pid in _submitted_clues.keys():
		var raw: String = str(_submitted_clues[pid])
		var norm: String = str(norm_map[pid])
		var entry := {"pid": pid, "name": get_player_name(pid), "clue": raw}
		if norm == secret_norm or (secret_norm.length() >= 4 and (norm.find(secret_norm) != -1 or secret_norm.find(norm) != -1)):
			entry["reason"] = "Too close to secret word"
			_canceled_clues.append(entry)
		elif int(counts.get(norm, 0)) > 1:
			entry["reason"] = "Duplicate clue!"
			_canceled_clues.append(entry)
		else:
			_surviving_clues.append(entry)


static func _normalize_word(w: String) -> String:
	var s := w.strip_edges().to_lower()
	var cleaned := ""
	for i in range(s.length()):
		var ch := s[i]
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			cleaned += ch
	if cleaned.length() > 4 and cleaned.ends_with("s") and not cleaned.ends_with("ss"):
		cleaned = cleaned.left(cleaned.length() - 1)
	return cleaned


func get_state_for_peer(peer_id: int) -> Dictionary:
	var guesser := _get_guesser_pid()
	var is_guesser := peer_id == guesser
	var hide_word := is_guesser and (_phase == "clue" or _phase == "guess")

	var needed := maxi(0, ordered_player_ids.size() - 1)
	return {
		"round_num": _round_num,
		"total_rounds": TOTAL_ROUNDS,
		"score": _score,
		"phase": _phase,
		"guesser_pid": guesser,
		"guesser_name": get_player_name(guesser),
		"is_guesser": is_guesser,
		"category": str(_current_card.get("category", "")),
		"secret_word": "???" if hide_word else str(_current_card.get("word", "")),
		"clues_submitted_count": _submitted_clues.size(),
		"clues_needed_count": needed,
		"i_submitted_clue": _submitted_clues.has(peer_id),
		"surviving_clues": _surviving_clues.duplicate(true) if _phase != "clue" else [],
		"canceled_clues": _canceled_clues.duplicate(true) if (_phase == "review" or (not is_guesser and _phase == "guess")) else [],
		"canceled_count": _canceled_clues.size(),
		"pending_judge": _pending_judge,
		"last_outcome": _last_outcome,
	}


func apply_state(state: Dictionary) -> void:
	super.apply_state(state)
	var phase := str(state.get("phase", "clue"))
	var is_guesser := bool(state.get("is_guesser", false))
	var pending_judge := bool(state.get("pending_judge", false))

	_header_lbl.text = "Round %d / %d  •  Team Score: %d" % [int(state["round_num"]), int(state["total_rounds"]), int(state["score"])]

	if is_guesser:
		_role_title_lbl.text = "YOU ARE THE GUESSER • Category: %s" % str(state["category"])
	else:
		_role_title_lbl.text = "Secret Word for %s • Category: %s" % [str(state["guesser_name"]), str(state["category"])]
	_word_card_lbl.text = str(state["secret_word"])

	clear_children(_clues_flow)
	clear_children(_result_mount)
	_judge_row.visible = false
	_next_round_btn.visible = false
	_input_panel.visible = false

	match phase:
		"clue":
			if is_guesser:
				_status_lbl.text = "Teammates are writing secret 1-word clues... (%d/%d ready)" % [int(state["clues_submitted_count"]), int(state["clues_needed_count"])]
			elif bool(state["i_submitted_clue"]):
				_status_lbl.text = "Clue locked in! Waiting for others... (%d/%d)" % [int(state["clues_submitted_count"]), int(state["clues_needed_count"])]
			else:
				_status_lbl.text = "Write a unique 1-word clue! Matching clues cancel out!"
				_input_panel.visible = true
				_input_prompt.text = "Your 1-Word Clue:"
				_line_edit.placeholder_text = "One word only..."
				_submit_btn.text = "Lock Clue"
				_secondary_btn.visible = false

		"guess":
			for item in state.get("surviving_clues", []):
				var cv: CardView = create_card_view()
				cv.configure({
					"title": str(item["clue"]).to_upper(),
					"badge": "CLUE",
					"body": "from %s" % str(item["name"]),
					"color": "#51CF66",
					"playable": false,
					"min_size": Vector2(150, 128),
				})
				_clues_flow.add_child(cv)
			for item in state.get("canceled_clues", []):
				var cv: CardView = create_card_view()
				cv.configure({
					"title": "✕ %s" % str(item["clue"]).to_upper(),
					"badge": "CANCELED",
					"body": str(item["reason"]),
					"color": "#FF6B6B",
					"playable": false,
					"min_size": Vector2(150, 128),
				})
				_clues_flow.add_child(cv)

			var c_cnt := int(state.get("canceled_count", 0))
			if pending_judge:
				_status_lbl.text = str(state["last_outcome"])
				_judge_row.visible = not is_guesser
			elif is_guesser:
				_status_lbl.text = "%d clue(s) canceled as duplicates. Take your guess!" % c_cnt
				_input_panel.visible = true
				_input_prompt.text = "What is the Secret Word?"
				_line_edit.placeholder_text = "Type your guess..."
				_submit_btn.text = "Submit Guess"
				_secondary_btn.visible = true
			else:
				_status_lbl.text = "Waiting for %s to guess... (%d clue(s) canceled)" % [str(state["guesser_name"]), c_cnt]

		"review":
			_status_lbl.text = str(state["last_outcome"])
			for item in state.get("surviving_clues", []):
				_clues_flow.add_child(ThemeManager.make_badge("%s: %s" % [item["name"], item["clue"]], ThemeManager.ACCENT_GREEN))
			for item in state.get("canceled_clues", []):
				_clues_flow.add_child(ThemeManager.make_badge("✕ %s: %s" % [item["name"], item["clue"]], ThemeManager.ACCENT_RED))
			_next_round_btn.visible = is_host_mode

		"ended":
			var score := int(state["score"])
			var won := score >= 5
			_status_lbl.text = "All %d words completed!" % int(state["total_rounds"])
			_result_mount.add_child(make_result_banner(
				won,
				"GREAT TELEPATHY!" if won else "TOUGH CROWD!",
				"Final Team Score: %d / %d" % [score, int(state["total_rounds"])],
				func(): send_action({"type": "restart"})
			))


func _on_submit_pressed() -> void:
	var txt := _line_edit.text.strip_edges()
	if txt.is_empty():
		return
	_line_edit.text = ""
	var phase := str(latest_state.get("phase", "clue"))
	if phase == "clue":
		send_action({"type": "submit_clue", "clue": txt})
	elif phase == "guess":
		send_action({"type": "submit_guess", "guess": txt})
