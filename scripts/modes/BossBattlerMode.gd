class_name BossBattlerMode
extends GameModeBase
## Mode 3: Co-Op Combo Boss Battler (Slay the Spire for groups).
## 3-Boss gauntlet with Tank/Mage/Healer/Rogue decks, telegraphed boss intents,
## teammate targeting, elemental co-op combos (Wet + Lightning, Oiled + Fire), and reward drafts.

const DATA_PATH := "res://data/boss_battler_cards.json"
const BASE_ENERGY := 3
const DRAW_PER_TURN := 5

var _config: Dictionary = {}
var _phase: String = "combat" # "combat" | "draft" | "ended"
var _boss_idx: int = 0
var _boss: Dictionary = {}
var _turn_num: int = 1
var _players_state: Dictionary = {} # pid -> {cls, hp, max_hp, block, energy, deck, discard, hand, ended_turn, draft_choices, drafted}
var _log_line: String = "Coordinate elemental combos and block before the Boss strikes!"
var _won: bool = false

# Client UI state
var _selected_ally_pid: int = 1

var _boss_panel: PanelContainer
var _boss_name_lbl: Label
var _boss_hp_bar: ProgressBar
var _boss_hp_lbl: Label
var _boss_intent_lbl: Label
var _boss_status_row: HFlowContainer
var _party_row: HFlowContainer
var _log_label: Label
var _draft_panel: PanelContainer
var _draft_cards_row: HBoxContainer
var _energy_lbl: Label
var _end_turn_btn: Button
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

	# Boss Panel
	_boss_panel = PanelContainer.new()
	root.add_child(_boss_panel)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	_boss_panel.add_child(bv)

	_boss_name_lbl = Label.new()
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_lbl.add_theme_font_size_override("font_size", 24)
	bv.add_child(_boss_name_lbl)

	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.custom_minimum_size.y = 18
	_boss_hp_bar.show_percentage = false
	bv.add_child(_boss_hp_bar)

	_boss_hp_lbl = Label.new()
	_boss_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_lbl.add_theme_font_size_override("font_size", 16)
	bv.add_child(_boss_hp_lbl)

	_boss_intent_lbl = Label.new()
	_boss_intent_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_intent_lbl.add_theme_font_size_override("font_size", 18)
	_boss_intent_lbl.add_theme_color_override("font_color", ThemeManager.ACCENT_RED)
	bv.add_child(_boss_intent_lbl)

	_boss_status_row = HFlowContainer.new()
	_boss_status_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_boss_status_row.add_theme_constant_override("h_separation", 8)
	bv.add_child(_boss_status_row)

	# Party Roster (tap to target ally)
	root.add_child(make_section_label("Party (Tap a hero to target with Heal / Shield / Energy cards)", 15, ThemeManager.TEXT_MUTED))
	_party_row = HFlowContainer.new()
	_party_row.add_theme_constant_override("h_separation", 8)
	_party_row.add_theme_constant_override("v_separation", 8)
	root.add_child(_party_row)

	_log_label = make_section_label("", 15, ThemeManager.ACCENT_TEAL)
	_log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_log_label)

	_result_mount = VBoxContainer.new()
	root.add_child(_result_mount)

	# Draft Panel (between bosses)
	_draft_panel = PanelContainer.new()
	_draft_panel.visible = false
	_draft_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(ThemeManager.SURFACE_ALT, ThemeManager.ACCENT_YELLOW, 16, 2, 12))
	root.add_child(_draft_panel)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	_draft_panel.add_child(dv)
	var dlbl := make_section_label("Boss Defeated! Draft 1 Reward Card for the Next Fight:", 18, ThemeManager.ACCENT_YELLOW)
	dlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(dlbl)
	_draft_cards_row = HBoxContainer.new()
	_draft_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_draft_cards_row.add_theme_constant_override("separation", 10)
	dv.add_child(_draft_cards_row)

	# Energy & End Turn Bar
	var turn_row := HBoxContainer.new()
	turn_row.add_theme_constant_override("separation", 10)
	root.add_child(turn_row)

	_energy_lbl = Label.new()
	_energy_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_energy_lbl.add_theme_font_size_override("font_size", 20)
	_energy_lbl.add_theme_color_override("font_color", ThemeManager.ACCENT_YELLOW)
	turn_row.add_child(_energy_lbl)

	_end_turn_btn = Button.new()
	_end_turn_btn.text = "End Turn"
	ThemeManager.style_accent_button(_end_turn_btn, ThemeManager.ACCENT_PURPLE)
	_end_turn_btn.pressed.connect(func(): send_action({"type": "end_turn"}))
	turn_row.add_child(_end_turn_btn)

	# Hand Scroll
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
	_phase = "combat"
	_boss_idx = 0
	_turn_num = 1
	_won = false
	_players_state.clear()
	_selected_ally_pid = local_peer_id

	var classes: Array = _config.get("classes", [])
	for i in range(ordered_player_ids.size()):
		var pid: int = ordered_player_ids[i]
		var cls: Dictionary = classes[i % classes.size()].duplicate(true)
		var deck: Array = cls["starter_deck"].duplicate()
		deck.shuffle()
		_players_state[pid] = {
			"cls": cls,
			"hp": int(cls["max_hp"]),
			"max_hp": int(cls["max_hp"]),
			"block": 0,
			"energy": BASE_ENERGY,
			"deck": deck,
			"discard": [],
			"hand": [],
			"ended_turn": false,
			"draft_choices": [],
			"drafted": false,
		}
	_spawn_boss(0)
	_start_player_turn()


func _spawn_boss(idx: int) -> void:
	var bosses: Array = _config.get("bosses", [])
	var tpl: Dictionary = bosses[idx % bosses.size()]
	var max_hp := int(tpl["hp_per_player"]) * maxi(1, ordered_player_ids.size())
	_boss = {
		"name": str(tpl["name"]),
		"hp": max_hp,
		"max_hp": max_hp,
		"block": 0,
		"color": str(tpl["color"]),
		"intents": tpl["intents"].duplicate(true),
		"intent_idx": 0,
		"target_pid": ordered_player_ids[0] if not ordered_player_ids.is_empty() else 1,
		"statuses": {"WET": 0, "OILED": 0, "VULNERABLE": 0},
		"weakened": 0,
	}
	_pick_next_boss_target()
	_log_line = "Boss %d/%d appeared: %s!" % [idx + 1, bosses.size(), _boss["name"]]


func _pick_next_boss_target() -> void:
	var living: Array = []
	for pid in ordered_player_ids:
		if _players_state.has(pid) and int(_players_state[pid]["hp"]) > 0:
			living.append(pid)
	if not living.is_empty():
		_boss["target_pid"] = living[randi() % living.size()]


func _start_player_turn() -> void:
	for pid in ordered_player_ids:
		var ps: Dictionary = _players_state[pid]
		ps["block"] = 0
		ps["energy"] = BASE_ENERGY
		ps["ended_turn"] = int(ps["hp"]) <= 0
		ps["discard"].append_array(ps["hand"])
		ps["hand"] = []
		if int(ps["hp"]) > 0:
			ps["hand"] = CardData.draw_cards(ps["deck"], ps["discard"], DRAW_PER_TURN)


func host_bot_tick() -> void:
	if _phase == "ended":
		return
	if _phase == "draft":
		for pid in ordered_player_ids:
			if is_bot(pid) and not bool(_players_state[pid]["drafted"]):
				handle_action(pid, {"type": "pick_draft", "choice_index": 0})
		return

	for pid in ordered_player_ids:
		if not is_bot(pid):
			continue
		var ps: Dictionary = _players_state[pid]
		if bool(ps["ended_turn"]) or int(ps["hp"]) <= 0:
			continue
		var cards_cfg: Dictionary = _config.get("cards", {})
		var played := false
		for i in range(ps["hand"].size()):
			var cid: String = ps["hand"][i]
			var card: Dictionary = cards_cfg.get(cid, {})
			if int(card.get("cost", 1)) <= int(ps["energy"]):
				var target_ally := _find_lowest_hp_ally()
				handle_action(pid, {"type": "play_card", "card_index": i, "target_pid": target_ally})
				played = true
				break
		if not played:
			handle_action(pid, {"type": "end_turn"})


func _find_lowest_hp_ally() -> int:
	var best_pid: int = int(ordered_player_ids[0])
	var best_hp := 9999
	for pid in ordered_player_ids:
		var hp := int(_players_state[pid]["hp"])
		if hp > 0 and hp < best_hp:
			best_hp = hp
			best_pid = pid
	return best_pid


func handle_action(sender_id: int, action: Dictionary) -> void:
	var a_type := str(action.get("type", ""))
	if a_type == "restart" and sender_id == 1:
		host_start_game()
		sync_all_peers()
		return
	if not _players_state.has(sender_id):
		return

	var ps: Dictionary = _players_state[sender_id]
	var pname := get_player_name(sender_id)

	if _phase == "draft" and a_type == "pick_draft":
		if bool(ps["drafted"]):
			return
		var idx := int(action.get("choice_index", 0))
		var choices: Array = ps["draft_choices"]
		if idx >= 0 and idx < choices.size():
			ps["deck"].append(choices[idx])
			ps["drafted"] = true
			_log_line = "%s drafted %s!" % [pname, _config["cards"][choices[idx]]["title"]]
			_check_all_drafted()
			sync_all_peers()
		return

	if _phase != "combat" or int(ps["hp"]) <= 0 or bool(ps["ended_turn"]):
		return

	match a_type:
		"play_card":
			var idx := int(action.get("card_index", -1))
			var hand: Array = ps["hand"]
			if idx < 0 or idx >= hand.size():
				return
			var cid: String = hand[idx]
			var card: Dictionary = _config["cards"].get(cid, {})
			var cost := int(card.get("cost", 1))
			if cost > int(ps["energy"]):
				return
			ps["energy"] = int(ps["energy"]) - cost
			hand.remove_at(idx)
			ps["discard"].append(cid)

			var target_pid := int(action.get("target_pid", sender_id))
			if not _players_state.has(target_pid) or int(_players_state[target_pid]["hp"]) <= 0:
				target_pid = sender_id
			_resolve_card_effects(sender_id, target_pid, card)

			if int(_boss["hp"]) <= 0:
				_on_boss_defeated()
			sync_all_peers()

		"end_turn":
			ps["ended_turn"] = true
			_log_line = "%s ended their turn." % pname
			if _all_living_ended_turn():
				_execute_boss_turn()
			sync_all_peers()


func _resolve_card_effects(caster_pid: int, target_pid: int, card: Dictionary) -> void:
	var cname := get_player_name(caster_pid)
	var notes: Array = []
	for eff in card.get("effects", []):
		var etype := str(eff["type"])
		match etype:
			"damage":
				var dmg := int(eff["amount"])
				var elem := str(eff.get("element", ""))
				if elem == "LIGHTNING" and int(_boss["statuses"]["WET"]) > 0:
					dmg *= 2
					_boss["statuses"]["WET"] = int(_boss["statuses"]["WET"]) - 1
					notes.append("WET+SHOCK 2x!")
				elif elem == "FIRE" and int(_boss["statuses"]["OILED"]) > 0:
					dmg += 12
					_boss["statuses"]["OILED"] = int(_boss["statuses"]["OILED"]) - 1
					notes.append("OIL IGNITE +12!")
				if int(_boss["statuses"]["VULNERABLE"]) > 0:
					dmg = int(ceil(float(dmg) * 1.5))
				var blocked := mini(int(_boss["block"]), dmg)
				_boss["block"] = int(_boss["block"]) - blocked
				var net := dmg - blocked
				_boss["hp"] = maxi(0, int(_boss["hp"]) - net)
				notes.append("%d DMG" % net)
			"status_boss":
				var st_name := str(eff["status"])
				_boss["statuses"][st_name] = int(_boss["statuses"].get(st_name, 0)) + int(eff["stacks"])
				notes.append("+%d %s" % [int(eff["stacks"]), st_name])
			"weaken_boss":
				_boss["weakened"] = int(_boss["weakened"]) + int(eff["amount"])
				notes.append("Boss -%d ATK" % int(eff["amount"]))
			"block_self":
				_players_state[caster_pid]["block"] = int(_players_state[caster_pid]["block"]) + int(eff["amount"])
				notes.append("+%d Block" % int(eff["amount"]))
			"block_ally":
				_players_state[target_pid]["block"] = int(_players_state[target_pid]["block"]) + int(eff["amount"])
				notes.append("+%d Block to %s" % [int(eff["amount"]), get_player_name(target_pid)])
			"block_all":
				for pid in ordered_player_ids:
					if int(_players_state[pid]["hp"]) > 0:
						_players_state[pid]["block"] = int(_players_state[pid]["block"]) + int(eff["amount"])
				notes.append("Team +%d Block" % int(eff["amount"]))
			"heal_self":
				var ps: Dictionary = _players_state[caster_pid]
				ps["hp"] = mini(int(ps["max_hp"]), int(ps["hp"]) + int(eff["amount"]))
			"heal_ally":
				var tps: Dictionary = _players_state[target_pid]
				tps["hp"] = mini(int(tps["max_hp"]), int(tps["hp"]) + int(eff["amount"]))
				notes.append("Healed %s +%d" % [get_player_name(target_pid), int(eff["amount"])])
			"heal_all":
				for pid in ordered_player_ids:
					var aps: Dictionary = _players_state[pid]
					if int(aps["hp"]) > 0:
						aps["hp"] = mini(int(aps["max_hp"]), int(aps["hp"]) + int(eff["amount"]))
				notes.append("Team +%d HP" % int(eff["amount"]))
			"energy_ally":
				_players_state[target_pid]["energy"] = int(_players_state[target_pid]["energy"]) + int(eff["amount"])
				notes.append("+%d Energy to %s" % [int(eff["amount"]), get_player_name(target_pid)])
			"energy_all":
				for pid in ordered_player_ids:
					if int(_players_state[pid]["hp"]) > 0:
						_players_state[pid]["energy"] = int(_players_state[pid]["energy"]) + int(eff["amount"])
				notes.append("Team +%d Energy!" % int(eff["amount"]))
			"draw":
				var ps: Dictionary = _players_state[caster_pid]
				ps["hand"].append_array(CardData.draw_cards(ps["deck"], ps["discard"], int(eff["amount"])))
			"draw_ally":
				var tps: Dictionary = _players_state[target_pid]
				tps["hand"].append_array(CardData.draw_cards(tps["deck"], tps["discard"], int(eff["amount"])))
			"draw_all":
				for pid in ordered_player_ids:
					var aps: Dictionary = _players_state[pid]
					if int(aps["hp"]) > 0:
						aps["hand"].append_array(CardData.draw_cards(aps["deck"], aps["discard"], int(eff["amount"])))
				notes.append("Team +1 Card")
	_log_line = "%s played %s (%s)" % [cname, card["title"], ", ".join(notes)]


func _all_living_ended_turn() -> bool:
	for pid in ordered_player_ids:
		var ps: Dictionary = _players_state[pid]
		if int(ps["hp"]) > 0 and not bool(ps["ended_turn"]):
			return false
	return true


func _execute_boss_turn() -> void:
	var intent: Dictionary = _boss["intents"][int(_boss["intent_idx"]) % _boss["intents"].size()]
	var base_dmg := maxi(1, int(intent.get("dmg", 8)) - int(_boss["weakened"]))
	_boss["weakened"] = 0
	_boss["block"] = 0
	var itype := str(intent["type"])

	if itype == "aoe":
		for pid in ordered_player_ids:
			_damage_player(pid, base_dmg)
		_log_line = "%s used %s for %d DMG to ALL!" % [_boss["name"], intent["label"], base_dmg]
	else:
		var tpid := int(_boss["target_pid"])
		if int(_players_state.get(tpid, {}).get("hp", 0)) <= 0:
			tpid = _find_lowest_hp_ally()
		_damage_player(tpid, base_dmg)
		if itype == "single_shield":
			_boss["block"] = int(intent.get("block", 6))
		_log_line = "%s hit %s with %s for %d DMG!" % [_boss["name"], get_player_name(tpid), intent["label"], base_dmg]

	# Decay vulnerable
	if int(_boss["statuses"]["VULNERABLE"]) > 0:
		_boss["statuses"]["VULNERABLE"] = int(_boss["statuses"]["VULNERABLE"]) - 1

	# Check team wipe
	var any_alive := false
	for pid in ordered_player_ids:
		if int(_players_state[pid]["hp"]) > 0:
			any_alive = true
			break
	if not any_alive:
		_phase = "ended"
		_won = false
		_log_line = "The party fell to %s!" % _boss["name"]
		return

	_boss["intent_idx"] = (int(_boss["intent_idx"]) + 1) % _boss["intents"].size()
	_pick_next_boss_target()
	_turn_num += 1
	_start_player_turn()


func _damage_player(pid: int, dmg: int) -> void:
	var ps: Dictionary = _players_state[pid]
	if int(ps["hp"]) <= 0:
		return
	var absorbed := mini(int(ps["block"]), dmg)
	ps["block"] = int(ps["block"]) - absorbed
	ps["hp"] = maxi(0, int(ps["hp"]) - (dmg - absorbed))


func _on_boss_defeated() -> void:
	var bosses: Array = _config.get("bosses", [])
	if _boss_idx + 1 >= bosses.size():
		_phase = "ended"
		_won = true
		_log_line = "ALL 3 BOSSES DEFEATED! Legendary Co-Op Victory!"
		return

	_phase = "draft"
	var pool: Array = _config.get("reward_pool", [])
	for pid in ordered_player_ids:
		var ps: Dictionary = _players_state[pid]
		# Revive fallen heroes at 40% HP & heal survivors +8 HP between bosses
		if int(ps["hp"]) <= 0:
			ps["hp"] = int(ceil(float(ps["max_hp"]) * 0.4))
		else:
			ps["hp"] = mini(int(ps["max_hp"]), int(ps["hp"]) + 8)
		ps["discard"].append_array(ps["hand"])
		ps["hand"] = []
		ps["deck"].append_array(ps["discard"])
		ps["discard"] = []
		ps["deck"].shuffle()
		var shuffled_pool := CardData.shuffled_copy(pool)
		ps["draft_choices"] = shuffled_pool.slice(0, mini(3, shuffled_pool.size()))
		ps["drafted"] = false
	_log_line = "%s defeated! Everyone draft 1 card for Boss %d!" % [_boss["name"], _boss_idx + 2]


func _check_all_drafted() -> void:
	for pid in ordered_player_ids:
		if not bool(_players_state[pid]["drafted"]):
			return
	_boss_idx += 1
	_phase = "combat"
	_spawn_boss(_boss_idx)
	_start_player_turn()


func get_state_for_peer(peer_id: int) -> Dictionary:
	var cards_cfg: Dictionary = _config.get("cards", {})
	var intent: Dictionary = _boss["intents"][int(_boss["intent_idx"]) % _boss["intents"].size()]
	var effective_dmg := maxi(1, int(intent.get("dmg", 8)) - int(_boss["weakened"]))
	var intent_text := ""
	if str(intent["type"]) == "aoe":
		intent_text = "Next Intent: %s (%d DMG to ALL)" % [intent["label"], effective_dmg]
	else:
		intent_text = "Next Intent: %s (%d DMG to %s)" % [intent["label"], effective_dmg, get_player_name(int(_boss["target_pid"]))]

	var party_view: Array = []
	for pid in ordered_player_ids:
		var ps: Dictionary = _players_state[pid]
		party_view.append({
			"pid": pid,
			"name": get_player_name(pid),
			"class_name": str(ps["cls"]["name"]),
			"color": str(ps["cls"]["color"]),
			"hp": int(ps["hp"]),
			"max_hp": int(ps["max_hp"]),
			"block": int(ps["block"]),
			"energy": int(ps["energy"]),
			"ended_turn": bool(ps["ended_turn"]),
		})

	var my_ps: Dictionary = _players_state.get(peer_id, {})
	var my_hand_view: Array = []
	for i in range(my_ps.get("hand", []).size()):
		var cid: String = my_ps["hand"][i]
		var c: Dictionary = cards_cfg.get(cid, {}).duplicate(true)
		c["card_index"] = i
		c["playable"] = (_phase == "combat") and (int(my_ps.get("hp", 0)) > 0) and (not bool(my_ps.get("ended_turn", true))) and (int(c.get("cost", 1)) <= int(my_ps.get("energy", 0)))
		my_hand_view.append(c)

	var draft_view: Array = []
	for i in range(my_ps.get("draft_choices", []).size()):
		var cid: String = my_ps["draft_choices"][i]
		var c: Dictionary = cards_cfg.get(cid, {}).duplicate(true)
		c["choice_index"] = i
		draft_view.append(c)

	return {
		"phase": _phase,
		"boss_stage": _boss_idx + 1,
		"boss_total": _config.get("bosses", []).size(),
		"boss_name": _boss["name"],
		"boss_hp": int(_boss["hp"]),
		"boss_max_hp": int(_boss["max_hp"]),
		"boss_block": int(_boss["block"]),
		"boss_color": _boss["color"],
		"boss_intent": intent_text,
		"boss_statuses": _boss["statuses"].duplicate(true),
		"party": party_view,
		"my_energy": int(my_ps.get("energy", 0)),
		"my_ended_turn": bool(my_ps.get("ended_turn", false)),
		"my_hp": int(my_ps.get("hp", 0)),
		"my_hand": my_hand_view,
		"my_drafted": bool(my_ps.get("drafted", false)),
		"draft_choices": draft_view,
		"log_line": _log_line,
		"won": _won,
	}


func apply_state(state: Dictionary) -> void:
	super.apply_state(state)
	var phase := str(state.get("phase", "combat"))

	_boss_panel.add_theme_stylebox_override("panel", ThemeManager.make_panel_box(
		ThemeManager.SURFACE, Color(str(state.get("boss_color", "#FF6B6B"))), 16, 3, 14
	))
	_boss_name_lbl.text = "Boss %d/%d: %s" % [int(state["boss_stage"]), int(state["boss_total"]), str(state["boss_name"])]
	_boss_hp_bar.max_value = int(state["boss_max_hp"])
	_boss_hp_bar.value = int(state["boss_hp"])
	var bblock := int(state.get("boss_block", 0))
	_boss_hp_lbl.text = "HP: %d / %d%s" % [int(state["boss_hp"]), int(state["boss_max_hp"]), ("  •  Shield: %d" % bblock) if bblock > 0 else ""]
	_boss_intent_lbl.text = str(state["boss_intent"])

	clear_children(_boss_status_row)
	var statuses: Dictionary = state.get("boss_statuses", {})
	for st in statuses.keys():
		var cnt := int(statuses[st])
		if cnt > 0:
			var col := ThemeManager.ACCENT_TEAL if st == "WET" else (ThemeManager.ACCENT_ORANGE if st == "OILED" else ThemeManager.ACCENT_YELLOW)
			_boss_status_row.add_child(ThemeManager.make_badge("%s (%d)" % [st, cnt], col))

	# Party Chips
	clear_children(_party_row)
	var party: Array = state.get("party", [])
	for p in party:
		var pid := int(p["pid"])
		var selected := pid == _selected_ally_pid
		var btn := Button.new()
		var status_mark := "✓" if bool(p["ended_turn"]) else ""
		var blk := (" +%d🛡" % int(p["block"])) if int(p["block"]) > 0 else ""
		btn.text = "%s (%s)%s\nHP %d/%d%s" % [str(p["name"]), str(p["class_name"]), status_mark, int(p["hp"]), int(p["max_hp"]), blk]
		btn.custom_minimum_size = Vector2(160, 66)
		if selected:
			ThemeManager.style_accent_button(btn, Color(str(p["color"])))
		else:
			ThemeManager.style_outline_button(btn, Color(str(p["color"])))
		btn.pressed.connect(func():
			_selected_ally_pid = pid
			apply_state(latest_state)
		)
		_party_row.add_child(btn)

	_log_label.text = str(state.get("log_line", ""))

	clear_children(_result_mount)
	if phase == "ended":
		var won := bool(state.get("won", false))
		_result_mount.add_child(make_result_banner(
			won,
			"GAUNTLET CLEARED!" if won else "PARTY DEFEATED",
			str(state.get("log_line", "")),
			func(): send_action({"type": "restart"})
		))

	# Draft UI
	_draft_panel.visible = (phase == "draft") and (not bool(state.get("my_drafted", false)))
	clear_children(_draft_cards_row)
	if _draft_panel.visible:
		for c in state.get("draft_choices", []):
			var cv: CardView = create_card_view()
			cv.configure({
				"choice_index": c["choice_index"],
				"title": c["title"],
				"badge": c["badge"],
				"cost_text": "⚡%d" % int(c["cost"]),
				"body": c["body"],
				"color": c["color"],
				"playable": true,
				"min_size": Vector2(165, 200),
			})
			cv.card_pressed.connect(func(d: Dictionary): send_action({"type": "pick_draft", "choice_index": int(d["choice_index"])}))
			_draft_cards_row.add_child(cv)

	# Energy & Hand
	_energy_lbl.text = "⚡ Energy: %d / %d" % [int(state.get("my_energy", 0)), BASE_ENERGY]
	_end_turn_btn.disabled = (phase != "combat") or bool(state.get("my_ended_turn", false)) or int(state.get("my_hp", 0)) <= 0
	_end_turn_btn.text = "Waiting for Team..." if bool(state.get("my_ended_turn", false)) else "End Turn"

	clear_children(_hand_box)
	for c in state.get("my_hand", []):
		var cv: CardView = create_card_view()
		cv.configure({
			"card_index": c["card_index"],
			"title": c["title"],
			"badge": c["badge"],
			"cost_text": "⚡%d" % int(c["cost"]),
			"body": c["body"],
			"color": c["color"],
			"playable": c["playable"],
			"min_size": Vector2(150, 204),
		})
		cv.card_pressed.connect(func(d: Dictionary):
			send_action({"type": "play_card", "card_index": int(d["card_index"]), "target_pid": _selected_ally_pid})
		)
		_hand_box.add_child(cv)
