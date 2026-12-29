extends Node
## Headless automated test suite for UNO! Party (Godot 4).
## Run via: godot --headless --path . res://tests/TestRunner.tscn

var _passed := 0
var _failed := 0


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== UNO! Party Headless Test Suite ===")
	_test_audio()
	_test_scenes_instantiate()
	_test_uno_classic()
	_test_uno_chaos_stack_and_jump_in()
	_test_uno_seven_zero()
	_test_uno_no_mercy()
	_test_uno_team_coop()
	_test_full_ui_and_quick_solo()
	_test_enet_loopback()
	_test_disconnects()
	_test_draw_edges()
	_test_knockouts()
	_test_profile_round_trip()
	_test_separate_clocks()
	_test_reliable_inputs_and_protocol()
	_test_bot_levels()
	_test_touch_controls_and_scrolling()
	_test_hand_sorting_and_arrange()
	_test_feedback_and_performance()
	await get_tree().create_timer(0.15).timeout
	# Let the audio thread release active streams before headless shutdown.
	AudioManager.set_levels(0, 0)
	await get_tree().create_timer(1.0).timeout
	print("=== Results: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		printerr("  [FAIL] %s" % msg)


func _make_roster() -> Dictionary:
	return {
		1: {"id": 1, "name": "Alice", "color": "#4DABF7", "ready": true, "is_bot": false},
		2: {"id": 2, "name": "Bob", "color": "#FF6B6B", "ready": true, "is_bot": false},
		3: {"id": 3, "name": "Cara", "color": "#51CF66", "ready": true, "is_bot": false},
		4: {"id": 4, "name": "Dan", "color": "#FFD43B", "ready": true, "is_bot": false},
	}


func _spawn_uno(preset_id: String) -> UnoMode:
	NetworkManager.game_settings = UnoSettings.get_preset_rules(preset_id)
	var mode: UnoMode = load("res://scripts/modes/UnoMode.gd").new()
	add_child(mode)
	mode.setup_mode(true, 1, _make_roster(), [1, 2, 3, 4])
	return mode


func _test_scenes_instantiate() -> void:
	print("-- Testing scenes instantiation --")
	var paths := [
		"res://scenes/SplashScreen.tscn",
		"res://scenes/ui/CardView.tscn",
		"res://scenes/HomeScreen.tscn",
		"res://scenes/LobbyScreen.tscn",
		"res://scenes/GameShell.tscn",
		"res://scenes/Main.tscn",
	]
	for p in paths:
		var packed: PackedScene = load(p)
		_assert(packed != null, "Loaded scene %s" % p)
		if packed != null:
			var inst := packed.instantiate()
			_assert(inst != null, "Instantiated scene %s" % p)
			inst.free()


func _test_uno_classic() -> void:
	print("-- Testing Classic UNO! --")
	var mode := _spawn_uno("classic")
	var st := mode.get_state_for_peer(1)
	_assert(st["my_hand"].size() == 7, "Classic UNO deals 7 cards each")
	_assert(st["is_my_turn"] == true, "Player 1 goes first")
	_assert(not bool(st["can_call_uno"]), "Cannot shout UNO! with 7 cards")
	mode.handle_action(1, {"type": "call_uno"})
	_assert(mode.get_state_for_peer(2)["sounds"] != ["call"], "Premature UNO! shout at 7 cards is ignored")

	# Force a Wild card and play it with chosen color Blue
	mode._hands[1][0] = {"uid": 9001, "color": "Wild", "value": "WILD"}
	mode.handle_action(1, {"type": "play_card", "card_index": 0, "chosen_color": "Blue"})
	_assert(mode._active_color == "Blue", "Playing Wild sets active color to Blue")
	_assert(mode._current_pid() == 2, "Turn advances to Player 2")

	# Reverse flips direction back to Player 1
	mode._hands[2][0] = {"uid": 9002, "color": "Blue", "value": "REVERSE"}
	mode.handle_action(2, {"type": "play_card", "card_index": 0})
	_assert(mode._direction == -1 and mode._current_pid() == 1, "Reverse flips direction back to Player 1")

	# Shouting UNO! is allowed when holding 2 cards with a playable card!
	mode._hands[1] = [
		{"uid": 9003, "color": "Blue", "value": "5"},
		{"uid": 9004, "color": "Green", "value": "9"},
	]
	mode._uno_safe[1] = false
	_assert(bool(mode.get_state_for_peer(1)["can_call_uno"]), "UNO! is enabled with 2 cards when 1 card is playable")
	mode.handle_action(1, {"type": "call_uno"})
	var shouted := mode.get_state_for_peer(2)
	_assert(shouted["sounds"] == ["call"] and bool(shouted["last_event"]["safe"]), "Shouting UNO! at 2 playable cards triggers vocal call SFX and arms protection")

	# UNO! Catch penalty when Player 1 drops to 1 card without calling UNO
	mode._uno_safe[1] = false
	mode.handle_action(1, {"type": "play_card", "card_index": 0})
	_assert(mode._hands[1].size() == 1, "Player 1 now holds 1 card")
	mode.handle_action(2, {"type": "catch_uno", "target_pid": 1})
	_assert(mode._hands[1].size() == 3, "Catching uncalled UNO! deals +2 penalty cards")
	var caught := mode.get_state_for_peer(1)
	_assert(caught["sounds"] == ["catch"], "Confirmed Catch has a single slam cue")
	mode.handle_action(2, {"type": "catch_uno", "target_pid": 1})
	_assert(UnoMode.sound_changes(caught, mode.get_state_for_peer(1)).is_empty(), "Rejected second catch is silent")
	mode.handle_action(1, {"type": "restart"})
	_assert(mode.get_state_for_peer(1)["last_event"].is_empty(), "Restart clears the previous slam animation")
	mode.free()


func _test_uno_chaos_stack_and_jump_in() -> void:
	print("-- Testing Chaos Stack & Jump-In --")
	var mode := _spawn_uno("chaos_stack")
	mode._discard.append({"uid": 8000, "color": "Red", "value": "5"})
	mode._active_color = "Red"
	mode._turn_idx = 0

	# Escalating Stack: P1 plays Red +2, P2 stacks Wild +4 -> Pending Draw = 6!
	mode._hands[1][0] = {"uid": 8001, "color": "Red", "value": "DRAW2"}
	mode._hands[2][0] = {"uid": 8002, "color": "Wild", "value": "WILD4"}
	mode.handle_action(1, {"type": "play_card", "card_index": 0})
	_assert(mode._pending_draw == 2 and mode._current_pid() == 2, "P1 +2 starts +2 draw stack for P2")
	mode.handle_action(2, {"type": "play_card", "card_index": 0, "chosen_color": "Green"})
	_assert(mode._pending_draw == 6 and mode._current_pid() == 3, "P2 stacks Wild +4 onto +2 -> stack hits +6 for P3")

	var p3_before: int = mode._hands[3].size()
	mode.handle_action(3, {"type": "draw_card"})
	_assert(mode._hands[3].size() == p3_before + 6 and mode._pending_draw == 0, "P3 takes all 6 stacked cards and clears stack")
	_assert(mode.get_state_for_peer(3)["sounds"] == ["penalty"], "Stack pickup has a distinct sound")

	# Jump-In: Current turn is P4, top card is Green 8; P2 slams exact Green 8 out of turn!
	mode._discard.append({"uid": 8010, "color": "Green", "value": "8"})
	mode._active_color = "Green"
	mode._hands[2][0] = {"uid": 8011, "color": "Green", "value": "8"}
	mode.handle_action(2, {"type": "play_card", "card_index": 0})
	_assert(mode._current_pid() == 3, "Jump-In by P2 hijacks turn order and advances to P3")
	_assert(mode.get_state_for_peer(1)["sounds"] == ["jump"], "Jump-In replaces the normal throw")
	mode._drew_this_turn = true
	mode.handle_action(3, {"type": "pass_turn"})
	_assert(mode.get_state_for_peer(1)["sounds"] == ["pass"], "Pass sounds after host validation")
	mode.free()


func _test_uno_seven_zero() -> void:
	print("-- Testing 7-0 Swap Madness --")
	var mode := _spawn_uno("seven_zero")
	mode._discard.append({"uid": 7000, "color": "Yellow", "value": "3"})
	mode._active_color = "Yellow"
	mode._turn_idx = 0

	# 7-Swap: P1 has 4 cards, P3 has 1 card -> P1 plays Yellow 7 targeting P3 -> P1 steals P3's 1 card!
	mode._hands[1] = [
		{"uid": 7001, "color": "Yellow", "value": "7"},
		{"uid": 7002, "color": "Red", "value": "1"},
		{"uid": 7003, "color": "Blue", "value": "2"},
		{"uid": 7004, "color": "Green", "value": "4"},
	]
	mode._hands[3] = [{"uid": 7005, "color": "Blue", "value": "9"}]
	mode.handle_action(1, {"type": "play_card", "card_index": 0, "swap_target_pid": 3})
	_assert(mode._hands[1].size() == 1 and mode._hands[3].size() == 3, "7-Swap exchanges P1 and P3 hands")

	# 0-Rotate: P2 plays Yellow 0 -> hands shift clockwise!
	mode._hands[2] = [
		{"uid": 7010, "color": "Yellow", "value": "0"},
		{"uid": 7011, "color": "Red", "value": "6"},
	]
	var p1_hand_before: Array = mode._hands[1].duplicate(true)
	mode.handle_action(2, {"type": "play_card", "card_index": 0})
	_assert(mode._hands[2].size() == p1_hand_before.size() and int(mode._hands[2][0]["uid"]) == int(p1_hand_before[0]["uid"]), "0-Rotate shifts P1's hand into P2's hand")
	mode.free()


func _test_uno_no_mercy() -> void:
	print("-- Testing UNO! No Mercy --")
	var mode := _spawn_uno("no_mercy")
	mode._discard.append({"uid": 6000, "color": "Red", "value": "4"})
	mode._active_color = "Red"
	mode._turn_idx = 0

	# Discard All dumps all Red cards at once
	mode._hands[1] = [
		{"uid": 6001, "color": "Red", "value": "DISCARD_ALL"},
		{"uid": 6002, "color": "Red", "value": "2"},
		{"uid": 6003, "color": "Red", "value": "9"},
		{"uid": 6004, "color": "Blue", "value": "5"},
	]
	mode.handle_action(1, {"type": "play_card", "card_index": 0})
	_assert(mode._hands[1].size() == 1 and mode._hands[1][0]["color"] == "Blue", "DISCARD_ALL dumps all matching Red cards from hand")

	_assert(mode._top_card().value == "DISCARD_ALL"
		and not mode._can_play_card(2, {"color": "Blue", "value": "9"}).ok
		and mode._can_play_card(2, {"color": "Blue", "value": "DISCARD_ALL"}).ok,
		"Discard All remains on top and controls value matching")

	# Mercy Elimination: pushing P2 to 25+ cards eliminates P2
	for k in range(25):
		mode._hands[2].append({"uid": 6100 + k, "color": "Green", "value": "1"})
	mode._check_mercy_elimination(2)
	_assert(bool(mode._eliminated[2]) == true, "Mercy Rule eliminates player reaching 25 cards")
	mode.free()


func _test_uno_team_coop() -> void:
	print("-- Testing Team Co-Op (2v2) --")
	var mode := _spawn_uno("team_coop")
	mode._discard.append({"uid": 5000, "color": "Blue", "value": "2"})
	mode._active_color = "Blue"
	mode._turn_idx = 0
	mode._hands[1] = [{"uid": 5001, "color": "Blue", "value": "9"}]
	mode.handle_action(1, {"type": "play_card", "card_index": 0})
	_assert(mode._game_over == true and mode._winner_title == "TEAM A WINS!", "Emptying hand in Team Co-Op awards victory to TEAM A")
	var ally := mode.get_state_for_peer(3)
	var opponent := mode.get_state_for_peer(2)
	_assert("win" in UnoMode.sound_changes({}, ally), "Teammate hears victory")
	_assert("lose" in UnoMode.sound_changes({}, opponent), "Opponent hears defeat")
	_assert(UnoMode.sound_changes(ally, ally).is_empty(), "Result does not repeat")
	mode.handle_action(1, {"type": "restart"})
	var next := mode.get_state_for_peer(3)
	_assert(UnoMode.sound_changes(ally, next) == ["shuffle"], "Restart deals exactly once")
	mode.free()


func _test_full_ui_and_quick_solo() -> void:
	print("-- Testing 125% Zoom, Profile Avatars, Guest Lobby & Draw Arrow UX --")
	_assert(str(ProjectSettings.get_setting("application/config/name")) == "UNO! Party", "App name is UNO! Party")
	var vw := int(ProjectSettings.get_setting("display/window/size/viewport_width"))
	var vh := int(ProjectSettings.get_setting("display/window/size/viewport_height"))
	_assert(vw == 1024 and vh == 576, "Viewport is configured at 125%% landscape zoom (%dx%d)" % [vw, vh])

	var home: Control = load("res://scenes/HomeScreen.tscn").instantiate()
	add_child(home)
	_assert(home.is_node_ready(), "HomeScreen mounted and built cartoony landscape UI cleanly")
	var has_quick_solo_btn := false
	for b in home.find_children("*", "Button", true, false):
		if "QUICK PLAY" in (b as Button).text.to_upper() or "VS 3 BOTS" in (b as Button).text.to_upper():
			has_quick_solo_btn = true
	_assert(not has_quick_solo_btn, "Redesigned Main Menu removed Quick Play vs 3 Bots button")
	_assert(home._host_btn != null and home._join_btn != null, "Redesigned Main Menu provides clean Host & Join Play Hub")
	var old_level := AudioManager.effects
	AudioManager.set_levels(0, AudioManager.music)
	AudioManager.set_levels(60, AudioManager.music)
	home._open_profile_modal()
	var pick: Button = home._avatar_pick_widgets[2].get_parent().get_child(1)
	pick.pressed.emit()
	_assert(home._selected_avatar_id == 2 and AudioManager._players["avatar"].playing, "Avatar tap gives a distinct cue")
	home._color_buttons[1]["btn"].pressed.emit()
	_assert(AudioManager._players["swatch"].playing and not AudioManager._players["pop"].playing, "Custom profile cues replace generic clicks")
	AudioManager.set_levels(old_level, AudioManager.music)
	home.free()

	NetworkManager.set_local_profile("Alice", "#FF6B9D", 3)
	_assert(NetworkManager.local_avatar_id == 3, "Profile stores chosen cartoon avatar_id")
	var err := NetworkManager.host_room("UNO Smoke Test", 42498)
	_assert(err == OK, "NetworkManager.host_room succeeds")
	_assert(int(NetworkManager.players[1]["avatar_id"]) == 3, "Host roster entry carries chosen avatar_id")
	NetworkManager.add_bot()
	NetworkManager.add_bot()
	NetworkManager.add_bot()
	NetworkManager.apply_uno_preset("no_mercy")
	_assert(bool(NetworkManager.game_settings["no_mercy_cards"]) == true, "Applying No Mercy preset updates game_settings")

	# Host Lobby shows 2-column Host panel with Game Modes & Custom Rules tabs
	var lobby: Control = load("res://scenes/LobbyScreen.tscn").instantiate()
	add_child(lobby)
	_assert(lobby.is_node_ready(), "LobbyScreen mounted and built Host view cleanly")
	_assert(lobby._host_body.visible and not lobby._guest_body.visible, "Host sees full Mode & Rules lobby view")
	_assert(lobby._modes_tab_panel.visible and not lobby._rules_tab_panel.visible, "Host Lobby defaults to Game Modes tab")
	AudioManager.set_levels(60, AudioManager.music)
	lobby._tab_rules_btn.pressed.emit()
	_assert(AudioManager._players["tab"].playing, "Host tab switch gives tactile feedback")
	AudioManager._players["tab"].stop()
	lobby._tab_rules_btn.pressed.emit()
	_assert(not AudioManager._players["tab"].playing, "Reselecting the current tab is silent")
	_assert(lobby._rules_tab_panel.visible and not lobby._modes_tab_panel.visible, "Host Lobby switches cleanly to Custom Rules tab")
	_assert(not lobby._host_deal_btn.disabled, "Bots do not block a ready host")
	NetworkManager.players[2] = {"id": 2, "name": "Guest", "color": "#FF6B6B", "avatar_id": 1, "is_bot": false, "ready": false}
	NetworkManager.players_updated.emit(NetworkManager.players)
	NetworkManager.request_start_game()
	_assert(lobby._host_deal_btn.disabled and not NetworkManager.in_game, "Both UI and host block a deal with an unready guest")
	NetworkManager.players[2].ready = true
	NetworkManager.players_updated.emit(NetworkManager.players)
	_assert(not lobby._host_deal_btn.disabled and NetworkManager.can_start_game(), "Ready guest enables deal")
	NetworkManager.players.erase(2)
	lobby.free()

	# PlayerSettings preferences update cleanly
	PlayerSettings.set_pref("table_felt", "royal")
	PlayerSettings.set_pref("sfx_enabled", false)
	_assert(AudioManager.effects == 0 and not PlayerSettings.sfx_enabled, "Settings mutes the effects slider")
	PlayerSettings.set_pref("sfx_enabled", true)
	_assert(AudioManager.effects == 60, "Re-enabling effects restores the selected volume")
	_assert(PlayerSettings.table_felt == "royal", "PlayerSettings updates table_felt preference")
	PlayerSettings.reset_defaults()
	_assert(PlayerSettings.table_felt == "emerald" and PlayerSettings.zoom_percent == 125, "PlayerSettings.reset_defaults restores emerald & 125% zoom")

	var shell: Control = load("res://scenes/GameShell.tscn").instantiate()
	add_child(shell)
	_assert(shell.get("_lobby_btn") == null and shell._settings_btn != null, "GameShell removed in-game Lobby button and provides Settings gear")
	shell.load_mode("uno")
	var active: UnoMode = shell._active_mode as UnoMode
	_assert(active != null, "GameShell loaded UNO! mode")
	active.apply_state(active.get_state_for_peer(1))
	_assert(not active.latest_state.is_empty(), "Rendered UNO! tabletop UI cleanly")
	_assert(
		active._seat_left_box.get_child_count() == 1 and active._seat_top_box.get_child_count() == 1 and active._seat_right_box.get_child_count() == 1,
		"4-player tabletop places opponents at Left, Top, and Right seats"
	)
	_assert(active._hand_fan_stage.get_child_count() == 7, "Local player hand fan renders 7 cards")
	_assert(not active._uno_starburst_btn.is_active, "UNO! starburst button is disabled at 7 cards")

	# Draw Arrow UX: 0 matching cards -> bouncing pointing arrow + hint appear, and UNO! stays disabled with 2 unplayable cards!
	active._discard.append({"uid": 9500, "color": "Blue", "value": "5"})
	active._active_color = "Blue"
	active._turn_idx = 0
	active._pending_draw = 0
	active._drew_this_turn = false
	active._hands[1] = [
		{"uid": 9501, "color": "Red", "value": "2"},
		{"uid": 9502, "color": "Green", "value": "9"},
	]
	var blocked := active.get_state_for_peer(1)
	_assert(not bool(blocked["can_call_uno"]), "Cannot shout UNO! with 2 cards when neither card can be played")
	var other := active.get_state_for_peer(2)
	var prior := {"sound_id": blocked["sound_id"]}
	_assert(UnoMode.sound_changes(prior, blocked) == ["hint"], "No match gives one draw prompt instead of two chimes")
	_assert(UnoMode.sound_changes(prior, blocked, false) == ["turn"], "Disabling hints keeps the ordinary turn chime")
	_assert(UnoMode.sound_changes(prior, other).is_empty(), "Other phones do not hear the draw prompt")
	var repeated := blocked.duplicate(true)
	repeated["turn_time_left"] = 6.5
	_assert(UnoMode.sound_changes(blocked, repeated).is_empty(), "Bouncing arrow and clock updates stay quiet")
	repeated["pending_draw"] = 4
	_assert(UnoMode.sound_changes(prior, repeated) == ["hint"], "Unstackable draw prompts the active player")
	repeated["drew_this_turn"] = true
	_assert(UnoMode.sound_changes(blocked, repeated).is_empty(), "No prompt after drawing")
	active.apply_state(blocked)
	_assert(active._draw_arrow.visible and active._draw_hint_panel.visible, "Draw pointing arrow & hint appear when player has no matching cards")
	_assert(active._discard_prev_1.visible, "Center discard stack displays recent thrown cards")

	# Adding a matching card hides the Draw pointing arrow
	active._hands[1].append({"uid": 9503, "color": "Blue", "value": "7"})
	active.apply_state(active.get_state_for_peer(1))
	_assert(not active._draw_arrow.visible and not active._draw_hint_panel.visible, "Draw pointing arrow hides when player holds a playable card")

	# High-visibility Catch UNO! slam button appears when an opponent has 1 uncalled card
	var bot_pid: int = active.ordered_player_ids[1]
	active._hands[bot_pid] = [{"uid": 9510, "color": "Red", "value": "4"}]
	active._uno_safe[bot_pid] = false
	active.apply_state(active.get_state_for_peer(1))
	_assert(active._catch_overlay_box.get_child_count() == 1, "Prominent CATCH! +2 slam button appears for uncalled UNO!")

	# A timer sync must not destroy a button between pointer down and release.
	var hand_card := active._hand_fan_stage.get_child(0)
	var catch_button := active._catch_overlay_box.get_child(0)
	active.host_tick(0.51)
	_assert(active._hand_fan_stage.get_child(0) == hand_card and active._catch_overlay_box.get_child(0) == catch_button,
		"Timer-only state retains card and catch buttons for in-progress taps")
	active._active_color = "Yellow"
	active.sync_all_peers()
	_assert(active._hand_fan_stage.get_child(0) != hand_card, "Changed playability refreshes the hand")

	# In-game Emote broadcasts and spawns speech bubble cleanly
	var fx_before := active._fx_layer.get_child_count()
	NetworkManager.send_emote("😂")
	_assert(active._fx_layer.get_child_count() > fx_before, "In-game emote spawns comic speech bubble")
	for emoji in UnoMode.EMOTE_SOUNDS:
		NetworkManager.send_emote(emoji)
		var cue: String = UnoMode.EMOTE_SOUNDS[emoji]
		_assert(AudioManager._players[cue].playing, "Emote plays %s" % cue)
		AudioManager._players[cue].stop()
	PlayerSettings.emotes_enabled = false
	var bubbles := active._fx_layer.get_child_count()
	NetworkManager.send_emote("😂")
	_assert(not AudioManager._players["laugh"].playing and bubbles == active._fx_layer.get_child_count(), "Disabled emotes stay silent and hidden")
	PlayerSettings.emotes_enabled = true
	AudioManager.set_levels(0, AudioManager.music)
	NetworkManager.send_emote("🔥")
	_assert(not AudioManager._players["fire"].playing and bubbles < active._fx_layer.get_child_count(), "Effects mute preserves emote visuals")
	AudioManager.set_levels(old_level, AudioManager.music)

	# Island Arena glossy square tiles + seat-targeted Skip / Reverse / Wild +4 animations
	_assert(active._local_avatar.square_tile, "Island Arena renders local avatar as glossy square tile")
	active._hands[1] = [
		{"uid": 9520, "color": "Blue", "value": "SKIP"},
		{"uid": 9521, "color": "Blue", "value": "REVERSE"},
		{"uid": 9522, "color": "Wild", "value": "WILD4"},
	]
	active._active_color = "Blue"
	active._turn_idx = 0
	active._pending_draw = 0
	active.handle_action(1, {"type": "play_card", "card_index": 0})
	active.apply_state(active.get_state_for_peer(1))
	var skipped_av: CartoonAvatar = active._avatar_by_pid.get(bot_pid) as CartoonAvatar
	_assert(skipped_av != null and skipped_av.skip_flash > 0.0, "Skip card triggers red prohibition flash directly on skipped player avatar")

	active._turn_idx = 0
	active.handle_action(1, {"type": "play_card", "card_index": 0})
	active.apply_state(active.get_state_for_peer(1))
	_assert(active._center_fx._reverse_boost > 0.0, "Reverse card boosts spinning island turn arrows")

	active._turn_idx = 0
	var fx_pre_blast := active._fx_layer.get_child_count()
	active.handle_action(1, {"type": "play_card", "card_index": 0, "chosen_color": "Red"})
	active.apply_state(active.get_state_for_peer(1))
	_assert(active._fx_layer.get_child_count() > fx_pre_blast, "Wild +4 spawns rainbow shockwave and card volley VFX")

	shell.free()
	NetworkManager.leave_room()

	# Non-Host Guest Lobby shows ONLY players in room (hides Host rules panel)
	NetworkManager.players = {
		1: {"id": 1, "name": "Alice", "color": "#FF6B9D", "avatar_id": 0, "ready": true, "is_bot": false},
		2: {"id": 2, "name": "Bob", "color": "#2398F2", "avatar_id": 1, "ready": false, "is_bot": false},
	}
	var guest_lobby: Control = load("res://scenes/LobbyScreen.tscn").instantiate()
	add_child(guest_lobby)
	_assert(not guest_lobby._host_body.visible and guest_lobby._guest_body.visible, "Non-host guest sees ONLY Players in Room view")
	_assert(guest_lobby._guest_players_grid.get_child_count() == 2, "Guest room grid displays all 2 players in room")
	var roster := NetworkManager.players
	var snapshot: Dictionary = guest_lobby._ready_snapshot(roster)
	_assert(guest_lobby._lobby_cue({}, snapshot) == "", "Initial guest roster is silent")
	roster[2]["ready"] = true
	var ready: Dictionary = guest_lobby._ready_snapshot(roster)
	_assert(guest_lobby._lobby_cue(snapshot, ready) == "confirm", "In-place ready change is audible")
	_assert(guest_lobby._lobby_cue(ready, snapshot) == "swatch", "Unready cue differs from ready")
	_assert(guest_lobby._lobby_cue(ready, ready) == "", "Repeated lobby broadcasts are silent")
	roster[-1] = {"is_bot": true, "ready": true}
	_assert(guest_lobby._ready_snapshot(roster) == ready, "Bot setup does not trigger guest sounds")
	roster[3] = {"is_bot": false, "ready": false}
	var joined: Dictionary = guest_lobby._ready_snapshot(roster)
	_assert(guest_lobby._lobby_cue(ready, joined) == "join", "New player gives join cue")
	_assert(guest_lobby._lobby_cue(joined, ready) == "leave", "Departing player gives leave cue")
	guest_lobby.free()
	NetworkManager.players.clear()


func _test_disconnects() -> void:
	var mode := _spawn_uno("chaos_stack")
	mode._rules.turn_timer = 0
	mode._turn_idx = 2
	mode._direction = -1
	mode._pending_draw = 4
	mode._pending_draw_tier = 4
	var deck_size := mode._deck.size()
	mode.on_player_left(3)
	_assert(mode._current_pid() == 2 and mode._pending_draw == 0 and mode._pending_draw_tier == 0,
		"Disconnect advances in reverse order and clears the departed player's stack")
	_assert(not mode.roster.has(3) and not mode._hands.has(3) and mode._deck.size() == deck_size + 7,
		"Disconnected player and private hand leave the table, cards return to the deck")
	mode.host_tick(30.0)
	_assert(mode.get_state_for_peer(2).is_my_turn, "A connected player can act with the shot clock disabled")
	mode.handle_action(1, {"type": "restart"})
	_assert(mode.ordered_player_ids == [1, 2, 4] and not mode._hands.has(3), "Redeal excludes departed players")
	mode._turn_idx = 2
	mode._turn_time_left = 4.0
	mode.on_player_left(2)
	_assert(mode._current_pid() == 4 and mode._turn_time_left == 4.0, "Off-turn departure preserves turn and time")
	mode.on_player_left(4)
	_assert(mode._game_over and mode._winner_pid == 1, "Final opponent leaving ends the round")
	mode.handle_action(1, {"type": "restart"})
	_assert(mode._game_over, "Cannot start a one-player rematch")
	mode.free()


func _test_draw_edges() -> void:
	var mode := _spawn_uno("chaos_stack")
	mode._discard = [{"uid": 81, "color": "Red", "value": "5"}]
	mode._active_color = "Red"
	mode._hands[1] = [{"uid": 82, "color": "Yellow", "value": "2"}]
	var match_card := {"uid": 83, "color": "Red", "value": "9"}
	var misses: Array = []
	for i in range(12):
		misses.append({"uid": 90 + i, "color": "Blue", "value": str(i % 4 + 1)})
	mode._deck = [match_card] + misses
	mode.handle_action(1, {"type": "draw_card"})
	_assert(mode._last_event.count == 13 and mode._drew_this_turn and mode._current_pid() == 1,
		"Draw Until Playable reaches a thirteenth-card match")
	mode.handle_action(1, {"type": "pass_turn"})
	mode._hands[2] = [misses[0]]
	mode._deck = [match_card, misses[1], misses[2]]
	mode._handle_turn_timeout()
	_assert(mode._last_event.count == 3 and mode._current_pid() == 3, "Timeout respects Draw Until Playable and passes")
	mode.handle_action(3, {"type": "draw_card"})
	_assert(mode._last_event.count == 0 and mode._current_pid() == 4, "An exhausted deck passes without a phantom draw")
	mode._rules.turn_timer = 0
	mode._match_time_left = 60.1
	mode.host_tick(0.2)
	_assert(mode._last_event.message == "🔥 FINAL MINUTE!" and mode._log_line == mode._last_event.message,
		"Disabled shot clock never announces five-second turns")
	mode.free()


func _test_knockouts() -> void:
	var mode := _spawn_uno("no_mercy")
	var top := {"uid": 201, "color": "Red", "value": "5"}
	mode._discard = [top]
	mode._active_color = "Red"
	mode._hands[1] = []
	for i in range(24):
		mode._hands[1].append({"uid": 210 + i, "color": "Blue", "value": "1"})
	mode._deck = [{"uid": 240, "color": "Red", "value": "9"}]
	mode.handle_action(1, {"type": "draw_card"})
	_assert(mode._eliminated[1] and not mode._drew_this_turn and mode.get_state_for_peer(2).is_my_turn,
		"Matching card at the Mercy limit eliminates and advances exactly once")
	_assert(mode._discard == [top] and mode._deck.size() == 25, "Knockout keeps private cards out of public discards")
	mode._rules.mercy_limit = 9
	mode._hands[2][0] = {"uid": 250, "color": "Red", "value": "DRAW2"}
	mode.handle_action(2, {"type": "play_card", "card_index": 0})
	mode.handle_action(3, {"type": "draw_card"})
	_assert(mode._eliminated[3] and mode._current_pid() == 4 and mode._top_card().value == "DRAW2",
		"Stack knockout preserves the attack card and the next turn")
	mode.free()

	mode = _spawn_uno("team_coop")
	mode._rules.mercy_limit = 7
	mode._check_mercy_elimination(2)
	_assert(not mode._game_over, "A team with a remaining player stays in the game")
	mode._check_mercy_elimination(4)
	_assert(mode._game_over and mode.get_state_for_peer(1).won and mode.get_state_for_peer(3).won,
		"The surviving team wins immediately after the last opposing knockout")
	mode.host_tick(301)
	_assert(not mode.get_state_for_peer(2).won and mode._winner_pid == 1, "Clock cannot award victory to an eliminated team")
	mode.free()


func _test_profile_round_trip() -> void:
	var path := "user://test-profile-%s.cfg" % Time.get_ticks_usec()
	NetworkManager.set_local_profile("Zed", "#FFD43B", 3)
	_assert(NetworkManager.save_local_profile(path) == OK, "Profile writes to local storage")
	NetworkManager.set_local_profile("Player", "#FF6B9D", 0)
	NetworkManager.load_local_profile(path)
	_assert(NetworkManager.local_player_name == "Zed" and NetworkManager.local_avatar_id == 3
		and NetworkManager.local_avatar_color == "#FFD43B", "Restores name, avatar and ring color together")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_enet_loopback() -> void:
	print("-- Testing ENet LAN Loopback Connection --")
	var server := ENetMultiplayerPeer.new()
	var serr := server.create_server(42499, 4)
	_assert(serr == OK, "ENet server starts on LAN port 42499")

	var client := ENetMultiplayerPeer.new()
	var cerr := client.create_client("127.0.0.1", 42499)
	_assert(cerr == OK, "ENet client initiates connection to 127.0.0.1:42499")

	var connected := false
	for _i in range(40):
		server.poll()
		client.poll()
		if client.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			connected = true
			break
		OS.delay_msec(15)
	_assert(connected, "ENet client successfully connected to ENet server over loopback")
	client.close()
	server.close()


func _test_audio() -> void:
	print("-- Testing offline audio --")
	var old_sfx := AudioManager.effects
	var old_music := AudioManager.music
	for cue in AudioManager.SOUNDS:
		var stream := AudioManager._players[cue].stream
		_assert(stream != null and stream.get_length() > 0, "Loaded effect %s" % cue)
	_assert(AudioManager._theme.stream.loop, "Music loops")
	var path := "user://test-audio-%s.cfg" % Time.get_ticks_usec()
	AudioManager.set_levels(37, 42)
	AudioManager.enable_effects(false)
	AudioManager.play("draw")
	_assert(not AudioManager._players["draw"].playing and AudioManager._theme.playing, "Effects mute independently")
	_assert(AudioManager.save_settings(path) == OK, "Saved audio preferences")
	AudioManager.set_levels(60, 0)
	AudioManager.play("draw")
	_assert(AudioManager._players["draw"].playing and not AudioManager._theme.playing, "Music mutes independently")
	AudioManager.load_settings(path)
	_assert(AudioManager.effects == 0 and AudioManager.music == 42, "Restored saved levels")
	AudioManager.enable_effects(true)
	_assert(AudioManager.effects == 37 and AudioManager.music == 42, "Saved mute remembers the last effects volume independently of music")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	AudioManager.set_levels(old_sfx, old_music)

	var button := SoundButton.new()
	add_child(button)
	button.pressed.emit()
	_assert(button._layer.visible and button._layer.find_children("*", "HSlider", true, false).size() == 2, "Sound controls open")
	button._close()
	_assert(not button._layer.visible, "Sound controls close")
	AudioManager.enable_effects(false)
	button._open()
	_assert(button._effects_slider.value == 0 and not PlayerSettings.sfx_enabled, "Previously opened slider follows Settings mute")
	button._close()
	AudioManager.set_levels(old_sfx, old_music)
	button.free()

	var mode := _spawn_uno("speed_blitz")
	# Make this independent of whether the randomized opening hand/starter can play.
	mode._discard.append({"uid": 9897, "color": "Blue", "value": "9"})
	mode._active_color = "Blue"
	mode._hands[1] = [
		{"uid": 9899, "color": "Wild", "value": "WILD"},
		{"uid": 9898, "color": "Red", "value": "5"},
	]
	var initial := mode.get_state_for_peer(1)
	_assert(UnoMode.sound_changes({}, initial) == ["shuffle", "turn"], "Initial turn prompt for active player")
	_assert(UnoMode.sound_changes({}, mode.get_state_for_peer(2)) == ["shuffle"], "No turn prompt for others")
	mode.handle_action(2, {"type": "draw_card"})
	mode.host_tick(0.5)
	var timer := mode.get_state_for_peer(1)
	_assert(UnoMode.sound_changes(initial, timer).is_empty(), "Invalid draw and timer sync are silent")
	mode.host_tick(6.5)
	var tick := mode.get_state_for_peer(1)
	_assert(UnoMode.sound_changes(timer, tick) == ["tick"], "Last three seconds tick")
	mode.host_tick(0.5)
	_assert(UnoMode.sound_changes(tick, mode.get_state_for_peer(1)).is_empty(), "No half-second double tick")
	# Timeout when holding a playable card auto-plays that playable card!
	mode.host_tick(2.5)
	var after_auto := mode.get_state_for_peer(1)
	_assert(mode._hands[1].size() == 1 and mode._current_pid() == 2, "10s turn timeout auto-plays a playable card")
	_assert(UnoMode.sound_changes(tick, after_auto) == ["flight", "wild"], "Timeout auto-play plays card flight & wild sound")

	# Timeout when holding NO playable card draws 1 card cleanly
	mode._discard.append({"uid": 9901, "color": "Blue", "value": "9"})
	mode._active_color = "Blue"
	mode._hands[2] = [{"uid": 9902, "color": "Red", "value": "2"}]
	mode._turn_time_left = 2.0
	var pre_stuck := mode.get_state_for_peer(1)
	mode.host_tick(2.1)
	_assert(mode._hands[2].size() == 2 and mode._current_pid() == 3, "Turn timeout draws 1 card when player has no playable card")
	_assert(UnoMode.sound_changes(pre_stuck, mode.get_state_for_peer(1)) == ["draw"], "Timeout draw sounds once when stuck")

	# Dying match timer: crossing below 1 minute switches turn timer from 10s -> 5s suspense!
	mode._match_time_left = 61.0
	mode._final_minute_announced = false
	mode._turn_time_left = 10.0
	mode.host_tick(1.5)
	_assert(mode._final_minute_announced and mode._effective_turn_limit() == 5 and mode._turn_time_left <= 5.0, "Match timer under 1 minute switches turn timer from 10s to 5s suspense")
	mode._reset_turn_timer()
	_assert(is_equal_approx(mode._turn_time_left, 5.0), "Subsequent turns in final minute start at 5 seconds")

	# Dying match timer hitting 00:00 declares the fewest-cards player winner!
	mode._hands[1] = [{"uid": 9910, "color": "Red", "value": "1"}]
	mode._hands[2] = [{"uid": 9911, "color": "Red", "value": "2"}, {"uid": 9912, "color": "Blue", "value": "3"}]
	mode._hands[3] = [{"uid": 9913, "color": "Red", "value": "4"}, {"uid": 9914, "color": "Blue", "value": "5"}]
	mode._hands[4] = [{"uid": 9915, "color": "Red", "value": "6"}, {"uid": 9916, "color": "Blue", "value": "7"}]
	mode._match_time_left = 0.2
	mode.host_tick(0.5)
	_assert(mode._game_over and mode._winner_pid == 1 and mode._winner_title.begins_with("TIME'S UP!"), "Dying match timer hitting 00:00 crowns fewest-cards player")
	mode.free()

	# Regression test: Bot actually plays automatically via UnoMode._process(delta) (never frozen!)
	var bot_roster := {
		1: {"id": 1, "name": "Human", "color": "#FF6B9D", "ready": true, "is_bot": false},
		-1: {"id": -1, "name": "Bot Ada", "color": "#4DABF7", "ready": true, "is_bot": true},
	}
	NetworkManager.game_settings = UnoSettings.get_preset_rules("classic")
	var bot_mode: UnoMode = load("res://scripts/modes/UnoMode.gd").new()
	add_child(bot_mode)
	bot_mode.setup_mode(true, 1, bot_roster, [1, -1])
	bot_mode._turn_idx = 1 # Bot Ada's turn
	bot_mode.reset_bot_think_timer(0.0)
	bot_mode._hands[-1] = [{"uid": 9950, "color": "Wild", "value": "WILD"}, {"uid": 9951, "color": "Red", "value": "3"}]
	bot_mode._process(0.6)
	_assert(bot_mode._current_pid() == -1, "Bot waits a calm beat so players can follow card animations")
	bot_mode._process(1.5)
	_assert(bot_mode._current_pid() == 1 and bot_mode._hands[-1].size() == 1, "Bot plays automatically during _process() instead of freezing")
	# Geometry sanity: upper-left Draw Deck bottom (y=166) stays cleanly above left opponent seat top (anchor 0.34 * 576 = 195.8)
	_assert(bot_mode._draw_deck_corner.offset_bottom < 576.0 * bot_mode._seat_left_box.anchor_top, "Upper-left Draw Deck stays cleanly above left opponent avatar with no overlap")
	bot_mode.free()


func _test_separate_clocks() -> void:
	print("-- Testing Separate Match & Turn Clocks --")
	# Preserve preset defaults
	_assert(int(UnoSettings.get_preset_rules("classic")["match_timer"]) == 180
		and int(UnoSettings.get_preset_rules("classic")["turn_timer"]) == 10,
		"Classic preset preserves 3m match / 10s turn defaults")
	_assert(int(UnoSettings.get_preset_rules("speed_blitz")["match_timer"]) == 180
		and int(UnoSettings.get_preset_rules("chaos_stack")["match_timer"]) == 300,
		"Speed Blitz and Chaos Stack preserve preset clock defaults")

	# Exercise every match_timer x turn_timer combination (4 x 6 = 24 combos)
	var all_combos_ok := true
	for mt in UnoSettings.MATCH_TIMER_OPTIONS:
		for tt in UnoSettings.TURN_TIMER_OPTIONS:
			var mode := _spawn_uno("classic")
			mode._rules["match_timer"] = mt
			mode._rules["turn_timer"] = tt
			mode._match_time_left = float(mt)
			mode._final_minute_announced = (mt > 0 and mt <= 60)
			mode._reset_turn_timer()
			var st := mode.get_state_for_peer(1)
			mode.apply_state(st)
			if mode._match_clock_panel.visible != (mt > 0):
				all_combos_ok = false
			if mode._timer_badge.visible != (tt > 0):
				all_combos_ok = false
			if tt > 0:
				if not is_equal_approx(mode._turn_time_left, float(tt)):
					all_combos_ok = false
				if mode._local_avatar.turn_time_ratio < 0.9:
					all_combos_ok = false
			else:
				if mode._turn_time_left != 0.0 or mode._local_avatar.turn_time_ratio >= 0.0:
					all_combos_ok = false
			mode.free()
	_assert(all_combos_ok, "All 24 match/turn clock combinations configure HUD visibility, limits and avatar ring cleanly")

	# Both clocks Off: no timeout, no final-minute announcement, no match end after 600s
	var untimed := _spawn_uno("classic")
	untimed._rules["match_timer"] = 0
	untimed._rules["turn_timer"] = 0
	untimed._match_time_left = 0.0
	untimed._final_minute_announced = false
	untimed._reset_turn_timer()
	var before_pid := untimed._current_pid()
	for _k in range(10):
		untimed.host_tick(60.0)
	_assert(not untimed._game_over and not untimed._final_minute_announced and untimed._current_pid() == before_pid,
		"Both clocks Off never announces final minute, times out a turn, or ends match")
	untimed.free()

	# Untimed match + 20s turn clock: never shortens to 5s, drives avatar ring from host time, times out at 20s
	var timed_turn_only := _spawn_uno("classic")
	timed_turn_only._rules["match_timer"] = 0
	timed_turn_only._rules["turn_timer"] = 20
	timed_turn_only._match_time_left = 0.0
	timed_turn_only._final_minute_announced = false
	timed_turn_only._reset_turn_timer()
	timed_turn_only.host_tick(10.0)
	var half_st := timed_turn_only.get_state_for_peer(1)
	timed_turn_only.apply_state(half_st)
	_assert(not timed_turn_only._final_minute_announced and timed_turn_only._effective_turn_limit() == 20,
		"Untimed match with 20s turn never shortens turns or fires final-minute announcement")
	_assert(is_equal_approx(timed_turn_only._local_avatar.turn_time_ratio, 0.5)
		and (timed_turn_only._avatar_by_pid[2] as CartoonAvatar).turn_time_ratio < 0.0,
		"Active avatar countdown ring reflects host turn progress while inactive avatars stay hidden")
	timed_turn_only.free()

	# Timed match + Turn clock Off: final minute triggers without shortening turn clock or timing out
	var timed_match_only := _spawn_uno("classic")
	timed_match_only._rules["match_timer"] = 180
	timed_match_only._rules["turn_timer"] = 0
	timed_match_only._match_time_left = 60.5
	timed_match_only._final_minute_announced = false
	timed_match_only._reset_turn_timer()
	timed_match_only.host_tick(1.0)
	_assert(timed_match_only._final_minute_announced and timed_match_only._effective_turn_limit() == 0
		and timed_match_only._turn_time_left == 0.0 and timed_match_only._current_pid() == 1,
		"Timed match with Off turn clock announces final minute without enabling turn timeout")
	_assert(UnoMode.sound_changes({}, timed_match_only.get_state_for_peer(1)).find("tick") == -1,
		"Disabled turn clock never emits countdown tick audio")
	timed_match_only.free()


func _test_reliable_inputs_and_protocol() -> void:
	print("-- Testing Reliable Action Envelope & LAN Protocol Versioning --")
	# Protocol version check produces actionable message for older and newer peers
	var ok_proto := NetworkManager.validate_peer_protocol(NetworkManager.PROTOCOL_VERSION)
	var old_proto := NetworkManager.validate_peer_protocol(NetworkManager.PROTOCOL_VERSION - 1)
	var new_proto := NetworkManager.validate_peer_protocol(NetworkManager.PROTOCOL_VERSION + 1)
	_assert(bool(ok_proto["ok"]) and not bool(old_proto["ok"]) and "Update" in str(old_proto["reason"]),
		"Protocol mismatch rejects older peer with actionable update message")
	_assert(not bool(new_proto["ok"]) and "host" in str(new_proto["reason"]).to_lower(),
		"Protocol mismatch rejects newer peer with actionable host-update message")

	# HomeScreen flags incompatible discovered rooms
	var home: Control = load("res://scenes/HomeScreen.tscn").instantiate()
	add_child(home)
	home._on_rooms_updated([
		{"ip": "192.168.1.99", "port": 42424, "room_name": "Old Table", "players": 2, "max_players": 8, "preset_name": "Classic UNO!", "in_game": false, "protocol_version": 1},
	])
	var room_btns: Array = home._rooms_list.find_children("*", "Button", true, false)
	_assert(room_btns.size() == 1 and (room_btns[0] as Button).disabled and (room_btns[0] as Button).text == "UPDATE",
		"HomeScreen disables join and shows UPDATE badge for incompatible LAN protocol version")
	home.free()

	# Action envelope: tap across refresh (UID mismatch), duplicate packet, stale Wild choice, legitimate Jump-In, UNO & Catch
	var mode := _spawn_uno("chaos_stack")
	mode._discard = [{"uid": 4000, "color": "Red", "value": "5"}]
	mode._active_color = "Red"
	mode._turn_idx = 0
	var r_id := mode._round_id
	var t_id := mode._turn_id
	mode._hands[1] = [
		{"uid": 4101, "color": "Red", "value": "7"},
		{"uid": 4102, "color": "Blue", "value": "3"},
		{"uid": 4103, "color": "Wild", "value": "WILD"},
	]
	mode._hands[2] = [
		{"uid": 4201, "color": "Red", "value": "7"},
		{"uid": 4202, "color": "Green", "value": "4"},
	]
	var accepted_before := mode._event_seq
	var rejects_before := mode._rejected_refresh_count

	# 1) Tap across a hand refresh: client sent stale card_index=0 but UID 4199 no longer in hand -> rejected with refresh
	mode.handle_action(1, {
		"type": "play_card",
		"round_id": r_id,
		"turn_id": t_id,
		"action_id": "1:tap-refresh",
		"card_index": 0,
		"card_uid": 4199,
	})
	_assert(mode._event_seq == accepted_before and mode._rejected_refresh_count == rejects_before + 1 and mode._hands[1].size() == 3,
		"Tap across a hand refresh with missing UID is rejected and triggers peer state refresh")

	# 2) Valid play + exact duplicate retry -> exactly 1 accepted action
	var valid_play := {
		"type": "play_card",
		"round_id": r_id,
		"turn_id": t_id,
		"action_id": "1:play-4101",
		"card_index": 0,
		"card_uid": 4101,
	}
	mode.handle_action(1, valid_play)
	mode.handle_action(1, valid_play) # duplicate retry
	_assert(mode._event_seq == accepted_before + 1 and mode._hands[1].size() == 2 and mode._current_pid() == 2,
		"Duplicate action packet is deduplicated and applies exactly once")

	# 3) Stale Wild choice carrying old turn_id -> rejected cleanly even if P1 becomes current player again
	mode._turn_idx = 0 # simulate turn returning later while _turn_id advanced
	var seq_before_wild := mode._event_seq
	mode.handle_action(1, {
		"type": "play_card",
		"round_id": r_id,
		"turn_id": t_id, # stale turn_id!
		"action_id": "1:stale-wild",
		"card_index": 1,
		"card_uid": 4103,
		"chosen_color": "Yellow",
	})
	_assert(mode._event_seq == seq_before_wild and mode._hands[1].size() == 2 and mode._active_color == "Red",
		"Stale Wild choice with outdated turn_id is rejected without consuming card")

	# 4) Legitimate Jump-In by P2 out of turn (carrying earlier turn_id) -> accepted!
	var seq_before_jump := mode._event_seq
	mode.handle_action(2, {
		"type": "play_card",
		"round_id": r_id,
		"turn_id": t_id, # older turn_id, but exact match Red 7 is a legal Jump-In!
		"action_id": "2:jump-4201",
		"card_index": 0,
		"card_uid": 4201,
	})
	_assert(mode._event_seq == seq_before_jump + 1 and mode._hands[2].size() == 1 and mode._current_pid() == 3,
		"Legitimate Jump-In remains accepted across turn transitions")

	# 5) Valid Catch and UNO remain available across turn transitions (different turn_id, same round_id)
	mode.handle_action(1, {
		"type": "catch_uno",
		"round_id": r_id,
		"turn_id": t_id,
		"action_id": "1:catch-p2",
		"target_pid": 2,
	})
	_assert(mode._hands[2].size() == 3, "Catch UNO remains accepted across turn transitions for the active round")

	# 6) Stale round_id after restart is rejected
	mode.handle_action(1, {"type": "restart"})
	var seq_new_round := mode._event_seq
	mode.handle_action(1, {
		"type": "draw_card",
		"round_id": r_id, # old round_id!
		"turn_id": mode._turn_id,
		"action_id": "1:old-round-draw",
	})
	_assert(mode._event_seq == seq_new_round, "Action from an old round_id is rejected after restart")
	mode.free()


func _test_bot_levels() -> void:
	print("-- Testing Four Fair Bot Difficulty Levels --")
	# 1) Fairness invariant: changing ONLY hidden opponent hands and deck order with fixed seed produces identical decisions across all 4 levels
	var fairness_ok := true
	for diff in UnoBotPolicy.DIFFICULTIES:
		var roster := {
			1: {"id": 1, "name": "Alice", "color": "#4DABF7", "ready": true, "is_bot": false},
			-1: {"id": -1, "name": "Bot Ada", "color": "#FF6B6B", "ready": true, "is_bot": true, "bot_difficulty": diff},
			-2: {"id": -2, "name": "Bot Kai", "color": "#51CF66", "ready": true, "is_bot": true, "bot_difficulty": diff},
		}
		var decisions: Array = []
		for variant in range(2):
			NetworkManager.game_settings = UnoSettings.get_preset_rules("chaos_stack")
			var mode: UnoMode = load("res://scripts/modes/UnoMode.gd").new()
			add_child(mode)
			mode.setup_mode(true, 1, roster, [1, -1, -2])
			mode._discard = [{"uid": 3000, "color": "Red", "value": "5"}]
			mode._active_color = "Red"
			mode._turn_idx = 1 # Bot Ada's turn
			mode._hands[-1] = [
				{"uid": 3101, "color": "Red", "value": "3"},
				{"uid": 3102, "color": "Blue", "value": "5"},
				{"uid": 3103, "color": "Blue", "value": "9"},
				{"uid": 3104, "color": "Wild", "value": "WILD"},
			]
			# Mutate ONLY hidden opponent hands (same counts!) and deck order between variants
			if variant == 0:
				mode._hands[1] = [{"uid": 3201, "color": "Green", "value": "1"}, {"uid": 3202, "color": "Yellow", "value": "8"}]
				mode._hands[-2] = [{"uid": 3301, "color": "Red", "value": "2"}, {"uid": 3302, "color": "Blue", "value": "7"}]
				mode._deck = [{"uid": 3401, "color": "Yellow", "value": "4"}, {"uid": 3402, "color": "Green", "value": "6"}]
			else:
				mode._hands[1] = [{"uid": 3291, "color": "Red", "value": "DRAW2"}, {"uid": 3292, "color": "Wild", "value": "WILD4"}]
				mode._hands[-2] = [{"uid": 3391, "color": "Yellow", "value": "SKIP"}, {"uid": 3392, "color": "Green", "value": "9"}]
				mode._deck = [{"uid": 3492, "color": "Blue", "value": "0"}, {"uid": 3491, "color": "Red", "value": "1"}]
			var rng := RandomNumberGenerator.new()
			rng.seed = 424242
			var ctx := mode.build_bot_context(-1)
			decisions.append(UnoBotPolicy.choose_action(ctx, rng))
			mode.free()
		if decisions[0] != decisions[1]:
			fairness_ok = false
	_assert(fairness_ok, "Changing only hidden opponent hands or deck order with a fixed seed yields identical bot decisions for all 4 levels")

	# 2) Exercise all 4 levels across all 6 presets and mandatory draws
	var presets_ok := true
	for preset in UnoSettings.PRESETS:
		var preset_id := str(preset["id"])
		for diff in UnoBotPolicy.DIFFICULTIES:
			var r := {
				1: {"id": 1, "name": "Alice", "color": "#4DABF7", "ready": true, "is_bot": false},
				-1: {"id": -1, "name": "Bot 1", "color": "#FF6B6B", "ready": true, "is_bot": true, "bot_difficulty": diff},
				-2: {"id": -2, "name": "Bot 2", "color": "#51CF66", "ready": true, "is_bot": true, "bot_difficulty": diff},
				-3: {"id": -3, "name": "Bot 3", "color": "#FFD43B", "ready": true, "is_bot": true, "bot_difficulty": diff},
			}
			NetworkManager.game_settings = UnoSettings.get_preset_rules(preset_id)
			var m: UnoMode = load("res://scripts/modes/UnoMode.gd").new()
			add_child(m)
			m.setup_mode(true, 1, r, [1, -1, -2, -3])
			m.set_bot_seed(1001)
			m._turn_idx = 1
			# Mandatory draw case: no playable card in bot hand
			m._discard = [{"uid": 3500, "color": "Red", "value": "5"}]
			m._active_color = "Red"
			m._hands[-1] = [{"uid": 3501, "color": "Blue", "value": "2"}]
			var ctx_draw := m.build_bot_context(-1)
			var act_draw := UnoBotPolicy.choose_action(ctx_draw, m._bot_rng)
			if str(act_draw.get("type", "")) != "draw_card":
				presets_ok = false
			m.host_bot_tick()
			if m._hands[-1].size() < 2 and not m._eliminated[-1]:
				presets_ok = false
			# Mandatory play / legal play case
			m._turn_idx = 1
			m._pending_draw = 0
			m._drew_this_turn = false
			m._hands[-1] = [
				{"uid": 3510, "color": "Red", "value": "7"},
				{"uid": 3511, "color": "Wild", "value": "WILD"},
				{"uid": 3512, "color": "Green", "value": "3"},
			]
			var ctx_play := m.build_bot_context(-1)
			var act_play := UnoBotPolicy.choose_action(ctx_play, m._bot_rng)
			if str(act_play.get("type", "")) != "play_card":
				presets_ok = false
			m.free()
	_assert(presets_ok, "All four bot levels handle legal plays and mandatory draws cleanly across all six presets")

	# 3) Normal favors strongest color; Hard conserves Wild cards and pressures opponents near UNO
	var base_players := [
		{"pid": -1, "card_count": 4, "eliminated": false, "uno_safe": false, "team": ""},
		{"pid": 1, "card_count": 6, "eliminated": false, "uno_safe": false, "team": ""},
	]
	var normal_hand := [
		{"uid": 10, "color": "Red", "value": "5"},
		{"uid": 11, "color": "Blue", "value": "5"},
		{"uid": 12, "color": "Blue", "value": "8"},
		{"uid": 13, "color": "Blue", "value": "9"},
	]
	var normal_ctx := {
		"difficulty": "normal", "bot_pid": -1, "hand": normal_hand,
		"legal_moves": [
			{"card_index": 0, "card_uid": 10, "card": normal_hand[0], "jump_in": false},
			{"card_index": 1, "card_uid": 11, "card": normal_hand[1], "jump_in": false},
		],
		"drew_this_turn": false, "pending_draw": 0, "active_color": "Red",
		"top_card": {"color": "Red", "value": "5"}, "direction": 1,
		"rules": UnoSettings.get_preset_rules("classic"), "players": base_players,
		"public_history": [], "catchable": [],
	}
	var normal_choice := UnoBotPolicy.choose_action(normal_ctx, RandomNumberGenerator.new())
	_assert(int(normal_choice["card_uid"]) == 11, "Normal bot favors its strongest color (Blue over Red)")

	var hard_hand := [
		{"uid": 20, "color": "Wild", "value": "WILD"},
		{"uid": 21, "color": "Red", "value": "3"},
		{"uid": 22, "color": "Red", "value": "DRAW2"},
	]
	var hard_ctx := normal_ctx.duplicate(true)
	hard_ctx["difficulty"] = "hard"
	hard_ctx["hand"] = hard_hand
	hard_ctx["legal_moves"] = [
		{"card_index": 0, "card_uid": 20, "card": hard_hand[0], "jump_in": false},
		{"card_index": 1, "card_uid": 21, "card": hard_hand[1], "jump_in": false},
	]
	_assert(int(UnoBotPolicy.choose_action(hard_ctx, RandomNumberGenerator.new())["card_uid"]) == 21,
		"Hard bot conserves Wild card when a colored play is available")

	hard_ctx["players"] = [
		{"pid": -1, "card_count": 3, "eliminated": false, "uno_safe": false, "team": ""},
		{"pid": 1, "card_count": 1, "eliminated": false, "uno_safe": true, "team": ""},
	]
	hard_ctx["legal_moves"] = [
		{"card_index": 1, "card_uid": 21, "card": hard_hand[1], "jump_in": false},
		{"card_index": 2, "card_uid": 22, "card": hard_hand[2], "jump_in": false},
	]
	_assert(int(UnoBotPolicy.choose_action(hard_ctx, RandomNumberGenerator.new())["card_uid"]) == 22,
		"Hard bot pressures opponent at 1 card with DRAW2 instead of a plain number")

	# 4) Hard/Expert catch missed UNO calls only after reaction delay (allowing human reaction first)
	var catch_roster := {
		1: {"id": 1, "name": "Alice", "color": "#4DABF7", "ready": true, "is_bot": false},
		-1: {"id": -1, "name": "Bot Hard", "color": "#FF6B6B", "ready": true, "is_bot": true, "bot_difficulty": "hard"},
	}
	NetworkManager.game_settings = UnoSettings.get_preset_rules("classic")
	var cmode: UnoMode = load("res://scripts/modes/UnoMode.gd").new()
	add_child(cmode)
	cmode.setup_mode(true, 1, catch_roster, [1, -1])
	cmode._hands[1] = [{"uid": 3601, "color": "Red", "value": "4"}]
	cmode._uno_safe[1] = false
	cmode._turn_idx = 0 # Human's turn, but Hard bot is watching
	cmode.host_tick(0.5)
	cmode.host_bot_tick()
	_assert(cmode._hands[1].size() == 1, "Hard bot delays catch at 0.5s to allow human reaction")
	cmode.host_tick(1.3) # total 1.8s >= 1.6s delay
	cmode.host_bot_tick()
	_assert(cmode._hands[1].size() == 3, "Hard bot catches uncalled UNO after reaction delay")
	cmode.free()

	# 5) Expert estimates opponent void color from public draw history and pivots to exploit it
	var exp_hand := [
		{"uid": 30, "color": "Green", "value": "5"},
		{"uid": 31, "color": "Yellow", "value": "5"},
		{"uid": 32, "color": "Green", "value": "9"},
		{"uid": 33, "color": "Yellow", "value": "9"},
	]
	var exp_ctx := {
		"difficulty": "expert", "bot_pid": -1, "hand": exp_hand,
		"legal_moves": [
			{"card_index": 0, "card_uid": 30, "card": exp_hand[0], "jump_in": false},
			{"card_index": 1, "card_uid": 31, "card": exp_hand[1], "jump_in": false},
		],
		"drew_this_turn": false, "pending_draw": 0, "active_color": "Red",
		"top_card": {"color": "Red", "value": "5"}, "direction": 1,
		"rules": UnoSettings.get_preset_rules("classic"),
		"players": [
			{"pid": -1, "card_count": 4, "eliminated": false, "uno_safe": false, "team": ""},
			{"pid": 1, "card_count": 2, "eliminated": false, "uno_safe": false, "team": ""},
		],
		"public_history": [
			{"type": "draw_card", "actor_pid": 1, "active_color": "Yellow", "penalty": false, "count": 1},
			{"type": "draw_card", "actor_pid": 1, "active_color": "Yellow", "penalty": false, "count": 1},
		],
		"catchable": [],
	}
	_assert(int(UnoBotPolicy.choose_action(exp_ctx, RandomNumberGenerator.new())["card_uid"]) == 31,
		"Expert bot infers opponent void color (Yellow) from public draws and pivots to Yellow")

	# 6) Lobby per-bot difficulty selector defaults to Normal and updates per bot
	var err := NetworkManager.host_room("Bot Lobby Test", 42497)
	_assert(err == OK, "Host room starts for bot difficulty lobby check")
	NetworkManager.add_bot()
	var bid := -1
	_assert(str(NetworkManager.players[bid].get("bot_difficulty", "")) == "normal", "Added bot defaults to Normal difficulty")
	NetworkManager.set_bot_difficulty(bid, "expert")
	_assert(str(NetworkManager.players[bid].get("bot_difficulty", "")) == "expert", "Host can update per-bot difficulty to Expert")
	var lobby: Control = load("res://scenes/LobbyScreen.tscn").instantiate()
	add_child(lobby)
	var diff_btn: Button = null
	for b in lobby._players_box.find_children("*", "Button", true, false):
		if (b as Button).text == "EXPERT":
			diff_btn = b as Button
			break
	_assert(diff_btn != null, "Lobby renders per-bot difficulty selector button")
	if diff_btn != null:
		diff_btn.pressed.emit()
	_assert(str(NetworkManager.players[bid].get("bot_difficulty", "")) == "easy", "Tapping per-bot selector cycles Expert -> Easy")
	lobby.free()
	NetworkManager.leave_room()


func _test_touch_controls_and_scrolling() -> void:
	print("-- Testing Unified Touch Controls & Large-Hand Scrolling --")
	var err := NetworkManager.host_room("Touch UX Test", 42496)
	_assert(err == OK, "Host room starts for touch UX tests")
	NetworkManager.add_bot()
	NetworkManager.apply_uno_preset("seven_zero")
	var shell: Control = load("res://scenes/GameShell.tscn").instantiate()
	add_child(shell)
	shell.load_mode("uno")
	var mode: UnoMode = shell._active_mode as UnoMode
	mode._discard = [{"uid": 7500, "color": "Red", "value": "5"}]
	mode._active_color = "Red"
	mode._turn_idx = 0
	mode._hands[1] = [
		{"uid": 7501, "color": "Red", "value": "3"},
		{"uid": 7502, "color": "Blue", "value": "9"},
		{"uid": 7503, "color": "Wild", "value": "WILD"},
		{"uid": 7504, "color": "Red", "value": "7"},
		{"uid": 7505, "color": "Green", "value": "4"},
		{"uid": 7506, "color": "Yellow", "value": "8"},
		{"uid": 7507, "color": "Blue", "value": "1"},
	]
	mode.apply_state(mode.get_state_for_peer(1))
	_assert(mode._hand_fan_stage.get_child_count() == 7 and mode._hand_max_scroll == 0.0 and not mode._hand_scroll_right_btn.visible,
		"7-card hand uses non-scrolling curved fan")

	var fan_center := mode._hand_fan_stage.get_global_rect().get_center()
	var discard_center := mode._discard_stage.get_global_rect().get_center()

	# 1) 400ms hold previews card (even an unplayable card) and release never plays it
	var unplayable_cv: UnoCardView = null
	var playable_cv: UnoCardView = null
	var wild_cv: UnoCardView = null
	var seven_cv: UnoCardView = null
	for ch in mode._hand_fan_stage.get_children():
		var cv := ch as UnoCardView
		var uid := int(cv.card_data.get("uid", 0))
		if uid == 7502:
			unplayable_cv = cv
		elif uid == 7501:
			playable_cv = cv
		elif uid == 7503:
			wild_cv = cv
		elif uid == 7504:
			seven_cv = cv
	var seq_before := mode._event_seq
	unplayable_cv.begin_pointer(fan_center)
	unplayable_cv._process(0.25)
	_assert(not mode._preview_overlay.visible, "Hold under 400ms does not open preview yet")
	unplayable_cv._process(0.20)
	_assert(mode._preview_overlay.visible and mode._preview_card_uid == 7502, "400ms hold opens card preview overlay")
	unplayable_cv.end_pointer(fan_center)
	_assert(not mode._preview_overlay.visible and mode._event_seq == seq_before, "Releasing preview hides overlay and never triggers a play")

	# 2) Movement cancels the 400ms hold; cancelled drop back in hand area never plays
	playable_cv.begin_pointer(fan_center)
	playable_cv._process(0.20)
	playable_cv.move_pointer(fan_center + Vector2(0, -30)) # moved > 14px -> cancels hold, enters DRAGGING
	playable_cv._process(0.50)
	_assert(not mode._preview_overlay.visible and mode._drag_ghost.visible, "Movement cancels 400ms hold and starts drag")
	playable_cv.end_pointer(fan_center + Vector2(0, 30)) # drop back in hand area (outside discard zone)
	_assert(not mode._drag_ghost.visible and mode._event_seq == seq_before and mode._hands[1].size() == 7,
		"Cancelled drop outside discard zone snaps back without playing")

	# 3) Wild and 7-Swap modals support Cancel without playing, and close safely on expiration
	wild_cv.begin_pointer(fan_center)
	wild_cv.end_pointer(fan_center)
	_assert(mode._modal_backdrop.visible and mode._modal_cancel_btn.visible, "Tapping Wild opens color picker with Cancel button")
	mode._modal_cancel_btn.pressed.emit()
	_assert(not mode._modal_backdrop.visible and mode._event_seq == seq_before and mode._hands[1].size() == 7,
		"Cancel closes Wild dialog without playing card")

	seven_cv.begin_pointer(fan_center)
	seven_cv.end_pointer(fan_center)
	_assert(mode._modal_backdrop.visible and mode._pending_swap_card_uid == 7504, "Tapping 7 opens 7-Swap target dialog")
	# Simulate turn expiring before player picks a target -> modal closes safely
	mode._turn_idx = 1
	mode.apply_state(mode.get_state_for_peer(1))
	_assert(not mode._modal_backdrop.visible and mode._pending_swap_card_uid == 0,
		"Expired 7-Swap selection closes safely when turn changes")

	# 4) Dragging a playable card into the discard drop zone plays the intended UID
	mode._turn_idx = 0
	mode.apply_state(mode.get_state_for_peer(1))
	for ch in mode._hand_fan_stage.get_children():
		if int((ch as UnoCardView).card_data.get("uid", 0)) == 7501:
			playable_cv = ch as UnoCardView
			break
	playable_cv.begin_pointer(fan_center)
	playable_cv.move_pointer(discard_center)
	playable_cv.end_pointer(discard_center)
	_assert(mode._event_seq == seq_before + 1 and int(mode._top_card()["uid"]) == 7501,
		"Drag to discard zone plays the intended card UID")

	# 5) Horizontal scrolling above 12 cards (13 and 24 cards) across 100%, 125%, 135% zoom without playing on release
	var zooms_ok := true
	shell.set_anchors_preset(Control.PRESET_TOP_LEFT)
	mode.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for zp in [100, 125, 135]:
		PlayerSettings.set_pref("zoom_percent", zp)
		var target_w := 1280.0 if zp <= 100 else (948.0 if zp >= 135 else 1024.0)
		var target_h := 720.0 if zp <= 100 else (533.0 if zp >= 135 else 576.0)
		shell.size = Vector2(target_w, target_h)
		mode.size = Vector2(target_w, target_h)
		for hand_n in [13, 24]:
			mode._turn_idx = 0
			mode._hand_scroll_x = 0.0
			mode._hands[1] = []
			for i in range(hand_n):
				mode._hands[1].append({"uid": 7600 + i, "color": UnoMode.COLORS[i % 4], "value": str(i % 9 + 1)})
			mode.apply_state(mode.get_state_for_peer(1))
			if mode._hand_fan_stage.get_child_count() != hand_n:
				zooms_ok = false
			if mode._hand_max_scroll <= 0.0 or not mode._hand_scroll_right_btn.visible:
				zooms_ok = false
			var seq_pre_scroll := mode._event_seq
			var first_card := mode._hand_fan_stage.get_child(0) as UnoCardView
			var fc := mode._hand_fan_stage.get_global_rect().get_center()
			first_card.begin_pointer(fc)
			first_card.move_pointer(fc + Vector2(-120, 2)) # horizontal swipe left to scroll right
			first_card.end_pointer(fc + Vector2(-120, 2))
			if mode._hand_scroll_x <= 0.0 or mode._event_seq != seq_pre_scroll:
				zooms_ok = false
	PlayerSettings.reset_defaults()
	_assert(zooms_ok, "13- and 24-card hands scroll horizontally across 100%, 125%, and 135% zoom without triggering plays on release")

	shell.free()
	NetworkManager.leave_room()


func _test_hand_sorting_and_arrange() -> void:
	print("-- Testing Hand Sorting (Color/Value/Manual) & Arrange Mode --")
	# 1) Legacy auto_sort_hand on/off maps to Color / Manual cleanly
	var legacy_off_path := "user://test-legacy-sort-off-%s.cfg" % Time.get_ticks_usec()
	var cfg := ConfigFile.new()
	cfg.set_value("appearance", "auto_sort_hand", false)
	cfg.save(legacy_off_path)
	PlayerSettings.hand_sort_mode = "color"
	PlayerSettings.load_settings(legacy_off_path)
	_assert(PlayerSettings.hand_sort_mode == "manual" and not PlayerSettings.auto_sort_hand,
		"Legacy auto_sort_hand=false migrates to Manual sort mode")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy_off_path))

	var legacy_on_path := "user://test-legacy-sort-on-%s.cfg" % Time.get_ticks_usec()
	var cfg2 := ConfigFile.new()
	cfg2.set_value("appearance", "auto_sort_hand", true)
	cfg2.save(legacy_on_path)
	PlayerSettings.hand_sort_mode = "manual"
	PlayerSettings.load_settings(legacy_on_path)
	_assert(PlayerSettings.hand_sort_mode == "color" and PlayerSettings.auto_sort_hand,
		"Legacy auto_sort_hand=true migrates to Color sort mode")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy_on_path))

	# 2) Color vs Value sorting preserves authoritative card_index untouched
	var err := NetworkManager.host_room("Sort Test", 42495)
	_assert(err == OK, "Host room starts for hand sorting tests")
	NetworkManager.add_bot()
	var shell: Control = load("res://scenes/GameShell.tscn").instantiate()
	add_child(shell)
	shell.load_mode("uno")
	var mode: UnoMode = shell._active_mode as UnoMode
	mode._discard = [{"uid": 8100, "color": "Red", "value": "5"}]
	mode._active_color = "Red"
	mode._turn_idx = 0
	mode._hands[1] = [
		{"uid": 8101, "color": "Yellow", "value": "2"},
		{"uid": 8102, "color": "Red", "value": "9"},
		{"uid": 8103, "color": "Blue", "value": "2"},
		{"uid": 8104, "color": "Wild", "value": "WILD"},
	]
	PlayerSettings.set_pref("hand_sort_mode", "color")
	mode.apply_state(mode.get_state_for_peer(1))
	var color_uids := mode._cached_hand_cards.map(func(c: Dictionary) -> int: return int(c["uid"]))
	_assert(color_uids == [8102, 8103, 8101, 8104], "Color sort orders Red -> Blue -> Yellow -> Wild")
	_assert(int(mode._cached_hand_cards[0]["card_index"]) == 1, "Color sort preserves host authoritative card_index")

	PlayerSettings.set_pref("hand_sort_mode", "value")
	mode.apply_state(mode.get_state_for_peer(1))
	var value_uids := mode._cached_hand_cards.map(func(c: Dictionary) -> int: return int(c["uid"]))
	_assert(value_uids == [8103, 8101, 8102, 8104], "Value sort orders 2s -> 9 -> Wild (color tie-break)")

	# 3) Explicit Arrange mode reorders local UIDs without playing or mutating authoritative hand indices
	mode.set_arrange_mode(true)
	_assert(mode._arrange_mode and PlayerSettings.hand_sort_mode == "manual", "Arrange mode enables Manual ordering")
	var seq_before := mode._event_seq
	var drag_cv := mode._hand_fan_stage.get_child(0) as UnoCardView # uid 8103
	var last_cv := mode._hand_fan_stage.get_child(3) as UnoCardView
	var start_pos := drag_cv.get_global_rect().get_center()
	var drop_pos := last_cv.get_global_rect().get_center()
	drag_cv.begin_pointer(start_pos)
	drag_cv.move_pointer(drop_pos)
	drag_cv.end_pointer(drop_pos)
	var after_arrange := mode._cached_hand_cards.map(func(c: Dictionary) -> int: return int(c["uid"]))
	_assert(after_arrange == [8101, 8102, 8104, 8103] and mode._event_seq == seq_before,
		"Dragging card in Arrange mode reorders locally without playing a card")
	_assert(int(mode._hands[1][0]["uid"]) == 8101 and int(mode._hands[1][2]["uid"]) == 8103,
		"Authoritative host hand order remains unchanged after Arrange reorder")
	mode.set_arrange_mode(false)

	# 4) Manual order preserved by UID across timer updates, draws, removals, and swaps
	mode.host_tick(0.55)
	var after_timer := mode._cached_hand_cards.map(func(c: Dictionary) -> int: return int(c["uid"]))
	_assert(after_timer == [8101, 8102, 8104, 8103], "Manual UID order persists across timer updates")

	# Draw adds a new card at the end without scrambling existing local order
	mode._hands[1].append({"uid": 8105, "color": "Green", "value": "6"})
	mode.apply_state(mode.get_state_for_peer(1))
	var after_draw := mode._cached_hand_cards.map(func(c: Dictionary) -> int: return int(c["uid"]))
	_assert(after_draw == [8101, 8102, 8104, 8103, 8105], "Drawing a card appends new UID while preserving manual order")

	# Playing a manually positioned card plays the exact intended UID and reconciles removal cleanly
	var red9_cv: UnoCardView = null
	for ch in mode._hand_fan_stage.get_children():
		if int((ch as UnoCardView).card_data.get("uid", 0)) == 8102:
			red9_cv = ch as UnoCardView
			break
	red9_cv._on_pressed()
	var after_play := mode._cached_hand_cards.map(func(c: Dictionary) -> int: return int(c["uid"]))
	_assert(int(mode._top_card()["uid"]) == 8102 and after_play == [8101, 8104, 8103, 8105],
		"Playing a manually reordered card plays exact UID and reconciles removal")

	# Full hand swap replaces old UIDs cleanly with new hand's UIDs
	mode._hands[1] = [
		{"uid": 8201, "color": "Green", "value": "1"},
		{"uid": 8202, "color": "Red", "value": "4"},
	]
	mode.apply_state(mode.get_state_for_peer(1))
	var after_swap := mode._cached_hand_cards.map(func(c: Dictionary) -> int: return int(c["uid"]))
	_assert(after_swap == [8201, 8202], "Hand swap reconciles manual order cleanly to new UIDs")

	PlayerSettings.reset_defaults()
	shell.free()
	NetworkManager.leave_room()


func _test_feedback_and_performance() -> void:
	print("-- Testing Feedback, 5-Entry History, Accessibility & Node Reuse --")
	PlayerSettings.reset_defaults()
	AudioManager.set_levels(80, 0)
	AudioManager.last_voice_cue = ""

	# 1) Accessibility & performance preferences (reduced motion, shake, 30/60 FPS, opt-in voice cues)
	_assert(not PlayerSettings.voice_cues_enabled, "Voice cues default to off (opt-in)")
	_assert(not AudioManager.play_voice_cue("uno_call") and AudioManager.last_voice_cue == "",
		"Disabled voice cues never play audio")
	PlayerSettings.set_pref("voice_cues_enabled", true)
	_assert(AudioManager.play_voice_cue("uno_call") and AudioManager.last_voice_cue == "uno_call",
		"Opt-in voice cues play cleared bundled clip when enabled")
	PlayerSettings.set_pref("screen_shake", "off")
	_assert(is_equal_approx(PlayerSettings.get_shake_scale(), 0.0), "Screen shake Off yields 0.0 scale")
	PlayerSettings.set_pref("screen_shake", "low")
	_assert(is_equal_approx(PlayerSettings.get_shake_scale(), 0.45), "Screen shake Low yields 0.45 scale")
	PlayerSettings.set_pref("screen_shake", "normal")
	_assert(is_equal_approx(PlayerSettings.get_shake_scale(), 1.0), "Screen shake Normal yields 1.0 scale")
	PlayerSettings.set_pref("reduced_motion", true)
	_assert(is_equal_approx(PlayerSettings.get_shake_scale(), 0.0), "Reduced Motion suppresses screen shake")
	PlayerSettings.set_pref("fps_limit", 30)
	_assert(Engine.max_fps == 30, "30 FPS cap applies directly to Engine.max_fps")
	var tmp_cfg := "user://test_v15_perf_prefs.cfg"
	PlayerSettings.save_settings(tmp_cfg)
	PlayerSettings.fps_limit = 60
	PlayerSettings.reduced_motion = false
	PlayerSettings.screen_shake = "normal"
	PlayerSettings.voice_cues_enabled = false
	PlayerSettings.load_settings(tmp_cfg)
	_assert(PlayerSettings.fps_limit == 30 and PlayerSettings.reduced_motion and PlayerSettings.voice_cues_enabled,
		"FPS cap, Reduced Motion and Voice Cues persist across save/load")
	PlayerSettings.reset_defaults()
	_assert(Engine.max_fps == 60, "Resetting defaults restores 60 FPS cap")

	# 2) Public 5-entry history with monotonic sequence IDs & private draws
	var err := NetworkManager.host_room("Polish Test", 42494)
	_assert(err == OK, "Host room starts for feedback and performance tests")
	NetworkManager.add_bot("normal")
	NetworkManager.add_bot("hard")
	var shell: Control = load("res://scenes/GameShell.tscn").instantiate()
	add_child(shell)
	shell.load_mode("uno")
	var mode: UnoMode = shell._active_mode as UnoMode

	var hist_lbl_0: Label = mode._history_labels[0] as Label
	mode._record_event("play_card", 1, {"color": "Red", "value": "3"})
	mode._record_event("draw_card", 2, {"count": 1, "penalty": false, "secret_card": "Blue 9"})
	mode._record_event("pass_turn", 2)
	mode._record_event("play_card", 3, {"color": "Red", "value": "DRAW2"})
	mode._record_event("draw_card", 1, {"count": 2, "penalty": true})
	mode._record_event("call_uno", 2)
	mode._record_event("catch_uno", 1, {"target_pid": 3, "target_name": "Bot 2"})

	var st := mode.get_state_for_peer(1)
	var hist: Array = st.get("event_history", [])
	_assert(hist.size() == 5, "Public history keeps strictly the latest 5 actions")
	var monotonic := true
	for hi in range(1, hist.size()):
		if int(hist[hi]["seq"]) <= int(hist[hi - 1]["seq"]):
			monotonic = false
			break
	_assert(monotonic, "Public history sequence IDs are strictly monotonic")
	var draw_private := true
	for entry in hist:
		var ed: Dictionary = entry
		if str(ed.get("type", "")) == "draw_card":
			if ed.has("color") or ed.has("value") or ed.has("secret_card") or ed.has("card") or ed.has("cards"):
				draw_private = false
			if str(ed.get("summary", "")).find("Blue 9") != -1:
				draw_private = false
	_assert(draw_private, "Draw entries in public history keep drawn cards private")

	mode.apply_state(st)
	_assert(mode._history_labels.size() == 5 and mode._history_labels[0] == hist_lbl_0 and hist_lbl_0.visible,
		"History drawer reuses its 5 pre-allocated Label nodes cleanly")

	# 3) No duplicate sound on timer refresh
	var baseline_seq := mode._last_played_seq
	var s1 := mode.get_state_for_peer(1)
	mode.apply_state(s1)
	var s2 := mode.get_state_for_peer(1)
	s2["turn_time_left"] = float(s2.get("turn_time_left", 10.0)) - 0.5
	var changes_on_refresh: Array = UnoMode.sound_changes(s1, s2, 1)
	mode.apply_state(s2)
	_assert(changes_on_refresh.is_empty() and mode._last_played_seq == baseline_seq,
		"Timer refresh emits no duplicate sound cues and does not replay animations")

	# 4) Animated stack banner distinguishes +2, +4, and +6+ penalties
	mode._pending_draw = 2
	mode.apply_state(mode.get_state_for_peer(1))
	var sb2 := mode._stack_banner.get_theme_stylebox("panel") as StyleBoxFlat
	var lbl2 := mode._stack_lbl.text
	mode._pending_draw = 4
	mode.apply_state(mode.get_state_for_peer(1))
	var sb4 := mode._stack_banner.get_theme_stylebox("panel") as StyleBoxFlat
	var lbl4 := mode._stack_lbl.text
	mode._pending_draw = 6
	mode.apply_state(mode.get_state_for_peer(1))
	var sb6 := mode._stack_banner.get_theme_stylebox("panel") as StyleBoxFlat
	var lbl6 := mode._stack_lbl.text
	_assert(sb2 != null and sb4 != null and sb6 != null
		and sb2.bg_color == ThemeManager.BTN_ORANGE and lbl2.find("+2") != -1
		and sb4.bg_color == ThemeManager.BTN_RED and lbl4.find("+4") != -1
		and sb6.bg_color == ThemeManager.BTN_PURPLE and lbl6.find("+6") != -1,
		"Stack banner visually distinguishes +2 (orange), +4 (red), and +6+ (purple) penalties")
	mode._pending_draw = 0

	# 5) Stable UI node reuse across opponent card updates & timer ticks
	var opp_pid := int(mode.ordered_player_ids[1])
	mode.apply_state(mode.get_state_for_peer(1))
	var opp_widget_before: Dictionary = mode._opponent_seat_widgets.get(opp_pid, {})
	var opp_root_before: Node = opp_widget_before.get("root", null)
	var opp_av_before: Node = opp_widget_before.get("avatar", null)
	var hand_card_before: Node = mode._hand_fan_stage.get_child(0)
	if (mode._hands[opp_pid] as Array).size() > 2:
		(mode._hands[opp_pid] as Array).pop_back()
	mode.apply_state(mode.get_state_for_peer(1))
	var opp_widget_after: Dictionary = mode._opponent_seat_widgets.get(opp_pid, {})
	_assert(opp_root_before != null and opp_widget_after.get("root", null) == opp_root_before
		and opp_widget_after.get("avatar", null) == opp_av_before
		and mode._hand_fan_stage.get_child(0) == hand_card_before,
		"Opponent seat nodes, avatars, and local hand cards are reused without rebuild churn")

	# 6) Gentle win celebration fires once on game_over and reuses result banner
	var fx_before_win := mode._fx_layer.get_child_count()
	mode._game_over = true
	mode._winner_pid = 1
	mode.apply_state(mode.get_state_for_peer(1))
	var result_child_before: Node = mode._result_mount.get_child(0) if mode._result_mount.get_child_count() > 0 else null
	var fx_after_win := mode._fx_layer.get_child_count()
	mode.apply_state(mode.get_state_for_peer(1))
	var result_child_after: Node = mode._result_mount.get_child(0) if mode._result_mount.get_child_count() > 0 else null
	_assert(result_child_before != null and result_child_before == result_child_after and fx_after_win > fx_before_win,
		"Gentle win celebration spawns on victory transition and reuses result overlay on refresh")

	PlayerSettings.reset_defaults()
	shell.free()
	NetworkManager.leave_room()
