class_name GameModeBase
extends Control
## Base class for all 5 pluggable LAN Co-Op card game modes.
## Host owns authoritative game state, ticks timers/bots, processes actions,
## and pushes personalized per-peer state dictionaries via NetworkManager.

const CardViewScene := preload("res://scenes/ui/CardView.tscn")

var is_host_mode: bool = false
var local_peer_id: int = 1
var roster: Dictionary = {}
var ordered_player_ids: Array = []
var latest_state: Dictionary = {}

var bot_turn_delay: float = 1.95
var _bot_think_timer: float = 0.0
var _bot_extra_pause: float = 0.0


func reset_bot_think_timer(extra_pause: float = 0.0) -> void:
	_bot_think_timer = 0.0
	_bot_extra_pause = maxf(0.0, extra_pause)


func setup_mode(p_is_host: bool, p_local_peer_id: int, p_roster: Dictionary, p_ordered_ids: Array) -> void:
	is_host_mode = p_is_host
	local_peer_id = p_local_peer_id
	roster = p_roster.duplicate(true)
	ordered_player_ids = p_ordered_ids.duplicate()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	if is_host_mode:
		host_start_game()
		sync_all_peers()


func _process(delta: float) -> void:
	if is_host_mode:
		host_tick(delta)
		_bot_think_timer += delta
		if _bot_think_timer >= (bot_turn_delay + _bot_extra_pause):
			_bot_think_timer = 0.0
			_bot_extra_pause = 0.0
			host_bot_tick()


## Override in subclasses to build touch-friendly Control tree.
func _build_ui() -> void:
	pass


## Override in subclasses (Host only) to initialize decks, hands, and round state.
func host_start_game() -> void:
	pass


## Override in subclasses (Host only) for timers or continuous logic.
func host_tick(_delta: float) -> void:
	pass


## Override in subclasses (Host only) so optional Bot teammates play sensibly.
func host_bot_tick() -> void:
	pass


## Override in subclasses (Host only) to validate and apply an action from sender_id.
func handle_action(_sender_id: int, _action: Dictionary) -> void:
	pass


## Override in subclasses (Host only) to handle a peer disconnecting mid-game.
func on_player_left(_peer_id: int) -> void:
	sync_all_peers()


## Override in subclasses (Host only) to return the state dictionary visible to peer_id.
func get_state_for_peer(_peer_id: int) -> Dictionary:
	return {}


## Override in subclasses (All peers) to refresh UI from authoritative state.
func apply_state(state: Dictionary) -> void:
	latest_state = state


func send_action(action: Dictionary) -> void:
	NetworkManager.send_game_action(action)


func sync_all_peers() -> void:
	if is_host_mode:
		NetworkManager.broadcast_mode_state(self)


func get_player_name(pid: int) -> String:
	if roster.has(pid):
		return str(roster[pid].get("name", "Player %d" % pid))
	return "Player %d" % pid


func get_player_color(pid: int) -> Color:
	if roster.has(pid):
		return Color(str(roster[pid].get("color", "#4DABF7")))
	return ThemeManager.ACCENT_BLUE


func is_bot(pid: int) -> bool:
	return roster.has(pid) and bool(roster[pid].get("is_bot", false))


func create_card_view() -> Control:
	return CardViewScene.instantiate()


func clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func make_section_label(text: String, font_size: int = 18, color: Color = ThemeManager.TEXT_MUTED) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lbl


func make_result_banner(won: bool, title: String, subtitle: String, on_restart: Callable) -> PanelContainer:
	var panel := PanelContainer.new()
	var accent := ThemeManager.BTN_GREEN if won else ThemeManager.BTN_RED
	panel.custom_minimum_size = Vector2(460, 0)
	panel.add_theme_stylebox_override("panel", ThemeManager.make_cartoon_panel(ThemeManager.CREAM_CARD, ThemeManager.BTN_YELLOW, 24, 5, 22, 8))
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var t_lbl := Label.new()
	t_lbl.text = "🏆 " + title
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeManager.style_comic_label(t_lbl, 30, ThemeManager.BTN_ORANGE, 6)
	vbox.add_child(t_lbl)

	var s_lbl := Label.new()
	s_lbl.text = subtitle
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeManager.style_comic_label(s_lbl, 17, ThemeManager.INK_DARK, 0)
	vbox.add_child(s_lbl)

	if is_host_mode:
		var hbox := HBoxContainer.new()
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox.add_theme_constant_override("separation", 14)
		vbox.add_child(hbox)

		var again_btn := Button.new()
		again_btn.text = "PLAY AGAIN"
		again_btn.disabled = ordered_player_ids.size() < 2
		again_btn.custom_minimum_size = Vector2(168, 52)
		ThemeManager.style_accent_button(again_btn, accent, Color.WHITE)
		again_btn.pressed.connect(on_restart)
		hbox.add_child(again_btn)

		var lobby_btn := Button.new()
		lobby_btn.text = "BACK TO LOBBY"
		lobby_btn.custom_minimum_size = Vector2(168, 52)
		ThemeManager.style_accent_button(lobby_btn, ThemeManager.BTN_BLUE, Color.WHITE)
		lobby_btn.pressed.connect(func(): NetworkManager.request_return_to_lobby())
		hbox.add_child(lobby_btn)
	else:
		var wait_lbl := make_section_label("Waiting for host to replay or return to lobby...", 15, ThemeManager.TEXT_MUTED)
		wait_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(wait_lbl)

	return panel
