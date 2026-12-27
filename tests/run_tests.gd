extends Node
## Headless automated test suite for LAN Co-Op Card Party (Godot 4).
## Run via: godot --headless --path . res://tests/TestRunner.tscn

var _passed := 0
var _failed := 0


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== LAN Co-Op Card Party Headless Test Suite ===")
	_test_scenes_instantiate()
	_test_dungeon_rush()
	_test_blind_hand()
	_test_boss_battler()
	_test_secret_clue()
	_test_crisis_survival()
	_test_full_ui_render_all_modes()
	_test_enet_loopback()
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
	}


func _test_scenes_instantiate() -> void:
	print("-- Testing scenes instantiation --")
	var paths := [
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


func _test_dungeon_rush() -> void:
	print("-- Testing Mode 1: Dungeon Rush --")
	var mode: DungeonRushMode = load("res://scripts/modes/DungeonRushMode.gd").new()
	add_child(mode)
	mode.setup_mode(true, 1, _make_roster(), [1, 2, 3])
	var st := mode.get_state_for_peer(1)
	_assert(st["total_encounters"] == 11, "Dungeon Rush has 10 obstacles + 1 boss")
	_assert(st["my_hand"].size() == 4, "Player starts with 4 cards")

	var before_reqs: int = st["remaining_reqs"].size()
	# Force a WILD card into player 1 hand and play it
	mode._player_states[1]["hand"][0] = {
		"uid": 999, "kind": "WILD", "title": "WILD", "badge": "ANY", "body": "", "color": "#38D9A9"
	}
	mode.handle_action(1, {"type": "play_card", "card_index": 0})
	var after_st := mode.get_state_for_peer(1)
	_assert(after_st["remaining_reqs"].size() == before_reqs - 1 or after_st["encounter_index"] > 0, "Playing WILD reduces required symbols")

	mode.handle_action(1, {"type": "use_skill"})
	var after_skill := mode.get_state_for_peer(1)
	_assert(float(after_skill["skill_cd"]) > 0.0, "Using hero skill puts it on cooldown")
	mode.free()


func _test_blind_hand() -> void:
	print("-- Testing Mode 2: Blind Hand --")
	var mode: BlindHandMode = load("res://scripts/modes/BlindHandMode.gd").new()
	add_child(mode)
	mode.setup_mode(true, 1, _make_roster(), [1, 2, 3])

	var p1_view := mode.get_state_for_peer(1)
	_assert(p1_view["my_hand"].size() == 5, "3-player Blind Hand deals 5 cards each")
	_assert(p1_view["my_hand"][0]["suit_hint"] == "" and p1_view["my_hand"][0]["value_hint"] == 0, "Blind Hand masks own un-clued cards")
	_assert(p1_view["other_hands"].size() == 2, "Player 1 sees 2 teammates' hands")
	_assert(str(p1_view["other_hands"][0]["hand"][0]["suit"]) != "", "Player 1 sees teammate card suits")

	# Give suit clue to player 2 for their first card's suit
	var p2_first_suit: String = mode._hands[2][0]["suit"]
	mode.handle_action(1, {"type": "give_clue", "target_id": 2, "clue_type": "suit", "clue_value": p2_first_suit})
	var p2_view := mode.get_state_for_peer(2)
	_assert(p2_view["clue_tokens"] == 7, "Giving clue spends 1 clue token")
	_assert(p2_view["my_hand"][0]["known_suit"] == true and p2_view["my_hand"][0]["suit_hint"] == p2_first_suit, "Clued teammate now sees matching suit hint")

	# Force a playable Red 1 in player 2's hand and play it on player 2's turn
	mode._hands[2][0] = {"uid": 888, "suit": "Red", "value": 1, "known_suit": true, "known_value": true}
	mode.handle_action(2, {"type": "play_card", "card_index": 0})
	_assert(int(mode._stacks["Red"]) == 1, "Playing valid Red 1 advances Red stack to 1")
	mode.free()


func _test_boss_battler() -> void:
	print("-- Testing Mode 3: Boss Battler --")
	var mode: BossBattlerMode = load("res://scripts/modes/BossBattlerMode.gd").new()
	add_child(mode)
	mode.setup_mode(true, 1, _make_roster(), [1, 2, 3])
	var initial_hp: int = mode._boss["hp"]
	_assert(initial_hp == 42 * 3, "Boss HP scales by player count (42 * 3 = 126)")

	# Test WET + LIGHTNING 2x co-op combo!
	mode._players_state[1]["hand"] = ["frost_bolt", "chain_lightning"]
	mode._players_state[1]["energy"] = 3
	mode.handle_action(1, {"type": "play_card", "card_index": 0, "target_pid": 1})
	_assert(int(mode._boss["statuses"]["WET"]) == 2, "Tidal Surge applies 2 WET stacks")
	var hp_after_frost: int = mode._boss["hp"]
	_assert(hp_after_frost == initial_hp - 5, "Tidal Surge deals 5 base damage")

	mode.handle_action(1, {"type": "play_card", "card_index": 0, "target_pid": 1})
	_assert(int(mode._boss["hp"]) == hp_after_frost - 18, "Storm Bolt deals 2x (18) damage against WET boss")

	# Test OILED + FIRE +12 Ignite combo!
	mode._players_state[2]["hand"] = ["oil_flask", "fireball"]
	mode._players_state[2]["energy"] = 3
	var hp_before_oil: int = mode._boss["hp"]
	mode.handle_action(2, {"type": "play_card", "card_index": 0, "target_pid": 2})
	mode.handle_action(2, {"type": "play_card", "card_index": 0, "target_pid": 2})
	_assert(int(mode._boss["hp"]) == hp_before_oil - 20, "Pyro Blast deals 8 + 12 = 20 damage against OILED boss")
	mode.free()


func _test_secret_clue() -> void:
	print("-- Testing Mode 4: Secret Clue --")
	var mode: SecretClueMode = load("res://scripts/modes/SecretClueMode.gd").new()
	add_child(mode)
	mode.setup_mode(true, 1, _make_roster(), [1, 2, 3])

	var guesser_view := mode.get_state_for_peer(1)
	var helper_view := mode.get_state_for_peer(2)
	_assert(guesser_view["is_guesser"] == true and guesser_view["secret_word"] == "???", "Secret word is strictly hidden from Guesser")
	_assert(helper_view["is_guesser"] == false and helper_view["secret_word"] != "???", "Teammates see the secret word")

	# Test automatic duplicate cancellation (case + plural normalization)
	mode.handle_action(2, {"type": "submit_clue", "clue": "Ocean"})
	mode.handle_action(3, {"type": "submit_clue", "clue": "oceans"})
	var after_clues := mode.get_state_for_peer(1)
	_assert(after_clues["phase"] == "guess", "Submitting all clues advances to guess phase")
	_assert(after_clues["surviving_clues"].size() == 0 and after_clues["canceled_count"] == 2, "Duplicate clues ('Ocean' and 'oceans') auto-cancel")

	# Guess the exact secret word -> score increments!
	var secret: String = mode._current_card["word"]
	mode.handle_action(1, {"type": "submit_guess", "guess": secret.to_lower()})
	var after_guess := mode.get_state_for_peer(1)
	_assert(after_guess["score"] == 1 and after_guess["phase"] == "review", "Exact guess scores +1 and enters review phase")
	mode.free()


func _test_crisis_survival() -> void:
	print("-- Testing Mode 5: Crisis Survival --")
	var mode: CrisisSurvivalMode = load("res://scripts/modes/CrisisSurvivalMode.gd").new()
	add_child(mode)
	mode.setup_mode(true, 1, _make_roster(), [1, 2, 3])

	var p1_before: int = mode._hands[1].size()
	var p2_before: int = mode._hands[2].size()
	mode.handle_action(1, {"type": "pass_card", "card_index": 0, "target_pid": 2})
	_assert(mode._hands[1].size() == p1_before - 1 and mode._hands[2].size() == p2_before + 1, "Passing a card moves it from Player 1 to Player 2")

	# Lock in all 3 players -> resolves crisis to reveal phase
	mode.handle_action(1, {"type": "lock_card", "card_index": 0})
	mode.handle_action(2, {"type": "lock_card", "card_index": 0})
	mode.handle_action(3, {"type": "lock_card", "card_index": 0})
	var st := mode.get_state_for_peer(1)
	_assert(st["phase"] == "reveal" or st["phase"] == "ended", "Locking all players' cards resolves the crisis")
	_assert(st["reveal_entries"].size() == 3, "Reveal summary contains all 3 played cards")
	mode.free()


func _test_full_ui_render_all_modes() -> void:
	print("-- Testing GameShell + UI apply_state across all 5 modes --")
	NetworkManager.set_local_profile("HostTest", "#4DABF7")
	var err := NetworkManager.host_room("Smoke Test Room", 42498)
	_assert(err == OK, "NetworkManager.host_room succeeds")
	NetworkManager.add_bot()
	NetworkManager.add_bot()
	_assert(NetworkManager.players.size() == 3, "NetworkManager hosts 1 human + 2 bots")

	var shell: Control = load("res://scenes/GameShell.tscn").instantiate()
	add_child(shell)
	for m in GameRegistry.get_all():
		shell.load_mode(m["id"])
		var active: GameModeBase = shell._active_mode
		_assert(active != null, "GameShell loaded mode %s" % m["id"])
		active.apply_state(active.get_state_for_peer(1))
		_assert(not active.latest_state.is_empty(), "Rendered UI state for %s" % m["id"])
	shell.free()
	NetworkManager.leave_room()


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
