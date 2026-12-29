extends Node
## Host-authoritative LAN multiplayer manager using Godot 4 ENetMultiplayerPeer.
## Handles room hosting/joining, player roster, AI bots, customizable UNO! host settings,
## quick solo play, and personalized per-peer state syncing.

signal connection_succeeded()
signal connection_failed(reason: String)
signal disconnected(reason: String)
signal players_updated(players: Dictionary)
signal selected_mode_changed(mode_id: String)
signal game_settings_changed(settings: Dictionary)
signal game_started(mode_id: String)
signal game_ended_to_lobby()
signal game_state_received(state: Dictionary)
signal toast_received(message: String, accent_hex: String)
signal emote_received(sender_id: int, emote_id: String)

const PROFILE_PATH := "user://profile.cfg"
const GAME_PORT := 42424
const MAX_PLAYERS := 8
const PROTOCOL_VERSION := 2
const PROTOCOL_LABEL := "1.5.0"

var local_player_name: String = "Player"
var local_avatar_color: String = "#FF6B9D"
var local_avatar_id: int = 0
var room_name: String = "UNO! Party"
var menu_style_id: String = "cartoon" # "cartoon" | "sunset" | "night"
var last_disconnect_reason: String = ""

var players: Dictionary = {} # peer_id (int, negative for bots) -> {id, name, color, avatar_id, ready, is_bot}
var selected_mode_id: String = "uno"
var game_settings: Dictionary = UnoSettings.get_default()
var in_game: bool = false
var _next_bot_id: int = -1
var _active_mode_node: Node = null
var _action_seq: int = 0
var _rejection_pending: bool = false


func _ready() -> void:
	load_local_profile()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func is_host() -> bool:
	return multiplayer.multiplayer_peer != null and multiplayer.is_server()


func get_local_peer_id() -> int:
	if multiplayer.multiplayer_peer == null:
		return 1
	return multiplayer.get_unique_id()


func set_local_profile(p_name: String, color_hex: String, avatar_id: int = -1) -> void:
	var cleaned := p_name.strip_edges()
	local_player_name = cleaned if not cleaned.is_empty() else "Player"
	local_avatar_color = color_hex
	if avatar_id >= 0:
		local_avatar_id = avatar_id % CartoonAvatar.AVATAR_COUNT


func save_local_profile(path: String = PROFILE_PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "name", local_player_name)
	cfg.set_value("player", "color", local_avatar_color)
	cfg.set_value("player", "avatar", local_avatar_id)
	return cfg.save(path)


func load_local_profile(path: String = PROFILE_PATH) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	var nickname := str(cfg.get_value("player", "name", "Player")).left(16)
	var color := str(cfg.get_value("player", "color", "#FF6B9D"))
	var avatar := int(cfg.get_value("player", "avatar", 0))
	set_local_profile(nickname, color if Color.html_is_valid(color) else "#FF6B9D", maxi(0, avatar))


func host_room(p_room_name: String = "", port: int = GAME_PORT) -> int:
	leave_room()
	room_name = p_room_name.strip_edges()
	if room_name.is_empty():
		room_name = "%s's UNO! Table" % local_player_name

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		connection_failed.emit("Could not start LAN server on port %d (error %d)" % [port, err])
		return err

	multiplayer.multiplayer_peer = peer
	in_game = false
	selected_mode_id = "uno"
	_next_bot_id = -1
	players.clear()
	players[1] = {
		"id": 1,
		"name": local_player_name,
		"color": local_avatar_color,
		"avatar_id": local_avatar_id,
		"ready": true,
		"is_bot": false,
	}
	_refresh_lan_broadcast()
	players_updated.emit(players)
	game_settings_changed.emit(game_settings)
	connection_succeeded.emit()
	return OK


func start_quick_solo(preset_id: String = "classic", bot_count: int = 3) -> int:
	game_settings = UnoSettings.get_preset_rules(preset_id)
	var err := host_room("%s's Solo UNO!" % local_player_name)
	if err != OK:
		return err
	for _i in range(bot_count):
		add_bot()
	request_start_game()
	return OK


func join_room(ip: String, port: int = GAME_PORT) -> int:
	leave_room()
	var target_ip := ip.strip_edges()
	if target_ip.is_empty():
		connection_failed.emit("Please enter a valid host IP address.")
		return ERR_INVALID_PARAMETER

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(target_ip, port)
	if err != OK:
		connection_failed.emit("Could not connect to %s:%d (error %d)" % [target_ip, port, err])
		return err

	multiplayer.multiplayer_peer = peer
	in_game = false
	players.clear()
	return OK


func leave_room() -> void:
	LanDiscovery.stop_broadcasting()
	_active_mode_node = null
	in_game = false
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	players.clear()
	_next_bot_id = -1


func add_bot(difficulty: String = "normal") -> void:
	if not is_host() or in_game:
		return
	if players.size() >= MAX_PLAYERS:
		return
	var bot_id := _next_bot_id
	_next_bot_id -= 1
	var bot_names := ["Bot Ada", "Bot Kai", "Bot Nova", "Bot Rex", "Bot Pip", "Bot Zeke", "Bot Luna"]
	var idx := absi(bot_id + 1) % bot_names.size()
	var color_idx := players.size() % ThemeManager.AVATAR_COLORS.size()
	players[bot_id] = {
		"id": bot_id,
		"name": bot_names[idx],
		"color": ThemeManager.AVATAR_COLORS[color_idx],
		"avatar_id": 5,
		"ready": true,
		"is_bot": true,
		"bot_difficulty": UnoBotPolicy.normalize_difficulty(difficulty),
	}
	_broadcast_lobby_state()


func set_bot_difficulty(bot_id: int, difficulty: String) -> void:
	if not is_host() or in_game:
		return
	if players.has(bot_id) and bool(players[bot_id].get("is_bot", false)):
		players[bot_id]["bot_difficulty"] = UnoBotPolicy.normalize_difficulty(difficulty)
		_broadcast_lobby_state()


func remove_bot(bot_id: int) -> void:
	if not is_host() or in_game:
		return
	if players.has(bot_id) and bool(players[bot_id].get("is_bot", false)):
		players.erase(bot_id)
		_broadcast_lobby_state()


func toggle_ready() -> void:
	if multiplayer.multiplayer_peer == null:
		return
	if is_host():
		if players.has(1):
			players[1]["ready"] = not bool(players[1].get("ready", false))
			_broadcast_lobby_state()
	else:
		rpc_id(1, "rpc_toggle_ready")


func select_game_mode(mode_id: String) -> void:
	if not is_host() or in_game:
		return
	selected_mode_id = mode_id
	_broadcast_lobby_state()


func apply_uno_preset(preset_id: String) -> void:
	if not is_host() or in_game:
		return
	game_settings = UnoSettings.get_preset_rules(preset_id)
	_broadcast_lobby_state()


func update_game_setting(key: String, value: Variant) -> void:
	if not is_host() or in_game:
		return
	game_settings[key] = value
	game_settings["preset_id"] = "custom"
	_broadcast_lobby_state()


func can_start_game() -> bool:
	if not is_host() or in_game or players.size() < 2 or not players.has(1):
		return false
	for player in players.values():
		if not player.get("is_bot", false) and not player.get("ready", false):
			return false
	return true


func request_start_game() -> void:
	if not can_start_game():
		return
	in_game = true
	_refresh_lan_broadcast()
	rpc("rpc_start_game", selected_mode_id, game_settings)


func request_return_to_lobby() -> void:
	if not is_host():
		return
	in_game = false
	_active_mode_node = null
	for pid in players.keys():
		if not bool(players[pid].get("is_bot", false)) and pid != 1:
			players[pid]["ready"] = false
	_refresh_lan_broadcast()
	rpc("rpc_return_to_lobby")
	_broadcast_lobby_state()


func register_active_mode(mode_node: Node) -> void:
	_active_mode_node = mode_node


func next_action_id() -> String:
	_action_seq += 1
	return "%d:%d" % [get_local_peer_id(), _action_seq]


func format_protocol_mismatch_message(peer_protocol: int) -> String:
	if peer_protocol < PROTOCOL_VERSION:
		return "Incompatible UNO! Party version (guest v%d, host v%d / %s). Update this device to join." % [
			peer_protocol, PROTOCOL_VERSION, PROTOCOL_LABEL
		]
	return "Incompatible UNO! Party version (host v%d / %s, guest v%d). Ask the host to update." % [
		PROTOCOL_VERSION, PROTOCOL_LABEL, peer_protocol
	]


func send_game_action(action: Dictionary) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	if is_host():
		_dispatch_host_action(1, action)
	else:
		rpc_id(1, "rpc_submit_game_action", action)


func send_mode_state_to_peer(mode_node: Node, peer_id: int) -> void:
	if not is_host() or mode_node == null:
		return
	if not mode_node.has_method("get_state_for_peer"):
		return
	if players.has(peer_id) and bool(players[peer_id].get("is_bot", false)):
		return
	var peer_state: Dictionary = mode_node.get_state_for_peer(peer_id)
	if peer_id == 1:
		game_state_received.emit(peer_state)
	elif players.has(peer_id):
		rpc_id(peer_id, "rpc_receive_game_state", peer_state)


func broadcast_mode_state(mode_node: Node) -> void:
	if not is_host() or mode_node == null:
		return
	if not mode_node.has_method("get_state_for_peer"):
		return
	for pid in players.keys():
		if bool(players[pid].get("is_bot", false)):
			continue
		var peer_state: Dictionary = mode_node.get_state_for_peer(pid)
		if pid == 1:
			game_state_received.emit(peer_state)
		else:
			rpc_id(pid, "rpc_receive_game_state", peer_state)


func broadcast_toast(message: String, accent_hex: String = "#4DABF7") -> void:
	if not is_host():
		return
	rpc("rpc_receive_toast", message, accent_hex)


func get_human_player_ids() -> Array:
	var ids: Array = []
	for pid in players.keys():
		if not bool(players[pid].get("is_bot", false)):
			ids.append(pid)
	ids.sort()
	return ids


func get_ordered_player_ids() -> Array:
	var humans := get_human_player_ids()
	var bots: Array = []
	for pid in players.keys():
		if bool(players[pid].get("is_bot", false)):
			bots.append(pid)
	bots.sort()
	bots.reverse()
	return humans + bots


func _dispatch_host_action(sender_id: int, action: Dictionary) -> void:
	if _active_mode_node != null and _active_mode_node.has_method("handle_action"):
		_active_mode_node.handle_action(sender_id, action)


func _broadcast_lobby_state() -> void:
	_refresh_lan_broadcast()
	rpc("rpc_sync_lobby", players, selected_mode_id, room_name, game_settings)


func _refresh_lan_broadcast() -> void:
	if not is_host():
		return
	var preset_id := str(game_settings.get("preset_id", "classic"))
	var preset_name := "Custom UNO!" if preset_id == "custom" else str(UnoSettings.get_preset(preset_id)["name"])
	var info := {
		"port": GAME_PORT,
		"room_name": room_name,
		"host_name": local_player_name,
		"players": players.size(),
		"max_players": MAX_PLAYERS,
		"mode_id": selected_mode_id,
		"preset_name": preset_name,
		"in_game": in_game,
		"protocol_version": PROTOCOL_VERSION,
		"app_version": PROTOCOL_LABEL,
	}
	if LanDiscovery._is_broadcasting:
		LanDiscovery.update_broadcast_info(info)
	else:
		LanDiscovery.start_broadcasting(info)


# --- Multiplayer Signals ---

func _on_peer_connected(peer_id: int) -> void:
	if is_host():
		if in_game or players.size() >= MAX_PLAYERS:
			multiplayer.multiplayer_peer.disconnect_peer(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if is_host() and players.has(peer_id):
		var left_name: String = str(players[peer_id].get("name", "Player"))
		players.erase(peer_id)
		_broadcast_lobby_state()
		broadcast_toast("%s left the table." % left_name, "#FF6B6B")
		if in_game and _active_mode_node != null and _active_mode_node.has_method("on_player_left"):
			_active_mode_node.on_player_left(peer_id)


func _on_connected_to_server() -> void:
	_rejection_pending = false
	last_disconnect_reason = ""
	rpc_id(1, "rpc_register_player", local_player_name, local_avatar_color, local_avatar_id, PROTOCOL_VERSION)
	connection_succeeded.emit()


func _on_connection_failed() -> void:
	leave_room()
	last_disconnect_reason = "Connection timed out or refused by host."
	connection_failed.emit(last_disconnect_reason)


func _on_server_disconnected() -> void:
	if _rejection_pending:
		_rejection_pending = false
		return
	leave_room()
	last_disconnect_reason = "Disconnected from host."
	disconnected.emit(last_disconnect_reason)


func _disconnect_peer_safely(peer_id: int) -> void:
	if is_host() and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)


func validate_peer_protocol(peer_protocol: int) -> Dictionary:
	if peer_protocol == PROTOCOL_VERSION:
		return {"ok": true, "reason": ""}
	return {"ok": false, "reason": format_protocol_mismatch_message(peer_protocol)}


# --- RPCs ---

@rpc("any_peer", "reliable")
func rpc_register_player(p_name: String, color_hex: String, avatar_id: int = 0, client_protocol: int = 1) -> void:
	if not is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	var proto_check := validate_peer_protocol(client_protocol)
	if not bool(proto_check["ok"]):
		if sender_id > 1:
			rpc_id(sender_id, "rpc_reject_connection", str(proto_check["reason"]))
			call_deferred("_disconnect_peer_safely", sender_id)
		return
	if in_game or players.size() >= MAX_PLAYERS:
		var busy_reason := "Room is already in play." if in_game else "Room is full (%d/%d)." % [players.size(), MAX_PLAYERS]
		if sender_id > 1:
			rpc_id(sender_id, "rpc_reject_connection", busy_reason)
			call_deferred("_disconnect_peer_safely", sender_id)
		return
	var cleaned := p_name.strip_edges()
	if cleaned.is_empty():
		cleaned = "Player %d" % sender_id
	players[sender_id] = {
		"id": sender_id,
		"name": cleaned.left(18),
		"color": color_hex,
		"avatar_id": clampi(avatar_id, 0, CartoonAvatar.AVATAR_COUNT - 1),
		"ready": false,
		"is_bot": false,
	}
	_broadcast_lobby_state()
	broadcast_toast("%s joined the UNO! table!" % cleaned, "#51CF66")


@rpc("authority", "reliable")
func rpc_reject_connection(reason: String) -> void:
	_rejection_pending = true
	last_disconnect_reason = reason
	leave_room()
	connection_failed.emit(reason)
	disconnected.emit(reason)


@rpc("any_peer", "reliable")
func rpc_toggle_ready() -> void:
	if not is_host() or in_game:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if players.has(sender_id):
		players[sender_id]["ready"] = not bool(players[sender_id].get("ready", false))
		_broadcast_lobby_state()


@rpc("authority", "call_local", "reliable")
func rpc_sync_lobby(synced_players: Dictionary, mode_id: String, synced_room_name: String, synced_settings: Dictionary) -> void:
	players = synced_players
	selected_mode_id = mode_id
	room_name = synced_room_name
	game_settings = synced_settings
	players_updated.emit(players)
	selected_mode_changed.emit(selected_mode_id)
	game_settings_changed.emit(game_settings)


@rpc("authority", "call_local", "reliable")
func rpc_start_game(mode_id: String, synced_settings: Dictionary) -> void:
	selected_mode_id = mode_id
	game_settings = synced_settings
	in_game = true
	game_started.emit(mode_id)


@rpc("authority", "call_local", "reliable")
func rpc_return_to_lobby() -> void:
	in_game = false
	_active_mode_node = null
	game_ended_to_lobby.emit()


@rpc("any_peer", "reliable")
func rpc_submit_game_action(action: Dictionary) -> void:
	if not is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	_dispatch_host_action(sender_id, action)


@rpc("authority", "reliable")
func rpc_receive_game_state(state: Dictionary) -> void:
	game_state_received.emit(state)


@rpc("authority", "call_local", "reliable")
func rpc_receive_toast(message: String, accent_hex: String) -> void:
	toast_received.emit(message, accent_hex)


func send_emote(emote_id: String) -> void:
	if multiplayer.multiplayer_peer == null:
		emote_received.emit(get_local_peer_id(), emote_id)
		return
	if is_host():
		rpc("rpc_broadcast_emote", 1, emote_id)
	else:
		rpc_id(1, "rpc_submit_emote", emote_id)


@rpc("any_peer", "reliable")
func rpc_submit_emote(emote_id: String) -> void:
	if not is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	rpc("rpc_broadcast_emote", sender_id, emote_id)


@rpc("authority", "call_local", "reliable")
func rpc_broadcast_emote(sender_id: int, emote_id: String) -> void:
	emote_received.emit(sender_id, emote_id)
