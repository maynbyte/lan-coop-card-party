extends Node
## UDP LAN auto-discovery announcer (host) and listener (client) on port 42425.
## Broadcasts to both 255.255.255.255 and local IPv4 /24 subnet broadcast addresses
## so Android Wi-Fi hotspots and routers reliably discover rooms.

signal rooms_updated(rooms: Array)

const DISCOVERY_PORT := 42425
const APP_SIGNATURE := "lan_coop_card_party_v1"
const BROADCAST_INTERVAL := 1.0
const ROOM_TIMEOUT_SEC := 4.5

var _broadcaster: PacketPeerUDP = null
var _listener: PacketPeerUDP = null
var _is_broadcasting := false
var _is_listening := false
var _broadcast_timer := 0.0
var _broadcast_payload: Dictionary = {}
var _discovered_rooms: Dictionary = {} # ip -> room_info dict


func _process(delta: float) -> void:
	if _is_broadcasting and _broadcaster != null:
		_broadcast_timer += delta
		if _broadcast_timer >= BROADCAST_INTERVAL:
			_broadcast_timer = 0.0
			_send_broadcast_packets()

	if _is_listening and _listener != null:
		_poll_listener()
		_prune_stale_rooms()


func start_broadcasting(room_info: Dictionary) -> void:
	stop_broadcasting()
	_broadcast_payload = room_info.duplicate(true)
	_broadcast_payload["app"] = APP_SIGNATURE
	_broadcaster = PacketPeerUDP.new()
	_broadcaster.set_broadcast_enabled(true)
	_is_broadcasting = true
	_broadcast_timer = BROADCAST_INTERVAL


func update_broadcast_info(room_info: Dictionary) -> void:
	_broadcast_payload = room_info.duplicate(true)
	_broadcast_payload["app"] = APP_SIGNATURE


func stop_broadcasting() -> void:
	_is_broadcasting = false
	if _broadcaster != null:
		_broadcaster.close()
		_broadcaster = null


func start_listening() -> int:
	stop_listening()
	_discovered_rooms.clear()
	_listener = PacketPeerUDP.new()
	var err := _listener.bind(DISCOVERY_PORT)
	if err == OK:
		_is_listening = true
	else:
		_listener = null
		_is_listening = false
	rooms_updated.emit(get_discovered_rooms())
	return err


func stop_listening() -> void:
	_is_listening = false
	if _listener != null:
		_listener.close()
		_listener = null
	_discovered_rooms.clear()


func get_discovered_rooms() -> Array:
	var list: Array = []
	for ip in _discovered_rooms.keys():
		list.append(_discovered_rooms[ip])
	return list


func get_local_ipv4_addresses() -> PackedStringArray:
	var result := PackedStringArray()
	for addr in IP.get_local_addresses():
		if _is_lan_ipv4(addr):
			result.append(addr)
	return result


func _send_broadcast_packets() -> void:
	if _broadcaster == null:
		return
	var data := JSON.stringify(_broadcast_payload).to_utf8_buffer()
	var targets := _get_broadcast_targets()
	for target_ip in targets:
		_broadcaster.set_dest_address(target_ip, DISCOVERY_PORT)
		_broadcaster.put_packet(data)


func _get_broadcast_targets() -> PackedStringArray:
	var targets := PackedStringArray(["255.255.255.255"])
	for addr in get_local_ipv4_addresses():
		var parts := addr.split(".")
		if parts.size() == 4:
			var subnet_bcast := "%s.%s.%s.255" % [parts[0], parts[1], parts[2]]
			if not targets.has(subnet_bcast):
				targets.append(subnet_bcast)
	return targets


func _poll_listener() -> void:
	var changed := false
	while _listener.get_available_packet_count() > 0:
		var packet := _listener.get_packet()
		var sender_ip := _listener.get_packet_ip()
		var text := packet.get_string_from_utf8()
		var parsed = JSON.parse_string(text)
		if typeof(parsed) != TYPE_DICTIONARY:
			continue
		if parsed.get("app", "") != APP_SIGNATURE:
			continue
		var room: Dictionary = {
			"ip": sender_ip,
			"port": int(parsed.get("port", 42424)),
			"room_name": str(parsed.get("room_name", "LAN Room")),
			"host_name": str(parsed.get("host_name", "Host")),
			"players": int(parsed.get("players", 1)),
			"max_players": int(parsed.get("max_players", 8)),
			"mode_id": str(parsed.get("mode_id", "uno")),
			"preset_name": str(parsed.get("preset_name", "Classic UNO!")),
			"in_game": bool(parsed.get("in_game", false)),
			"protocol_version": int(parsed.get("protocol_version", 1)),
			"app_version": str(parsed.get("app_version", "1.4")),
			"last_seen": Time.get_ticks_msec() / 1000.0,
		}
		_discovered_rooms[sender_ip] = room
		changed = true
	if changed:
		rooms_updated.emit(get_discovered_rooms())


func _prune_stale_rooms() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var to_remove: Array = []
	for ip in _discovered_rooms.keys():
		if now - float(_discovered_rooms[ip].get("last_seen", 0.0)) > ROOM_TIMEOUT_SEC:
			to_remove.append(ip)
	if not to_remove.is_empty():
		for ip in to_remove:
			_discovered_rooms.erase(ip)
		rooms_updated.emit(get_discovered_rooms())


func _is_lan_ipv4(addr: String) -> bool:
	if addr.find(":") != -1:
		return false
	if addr.begins_with("127.") or addr.begins_with("169.254.") or addr == "0.0.0.0":
		return false
	return addr.split(".").size() == 4
