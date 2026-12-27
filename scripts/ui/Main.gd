extends Control
## Root scene router managing transitions between HomeScreen, LobbyScreen, and GameShell.

const HomeScene := preload("res://scenes/HomeScreen.tscn")
const LobbyScene := preload("res://scenes/LobbyScreen.tscn")
const GameShellScene := preload("res://scenes/GameShell.tscn")

var _current_screen: Control = null


func _ready() -> void:
	ThemeManager.apply_to_root(self)
	NetworkManager.game_started.connect(_on_game_started)
	NetworkManager.game_ended_to_lobby.connect(_show_lobby)
	NetworkManager.disconnected.connect(_on_disconnected)
	_show_home()


func _swap_screen(scene: PackedScene) -> Control:
	if _current_screen != null:
		_current_screen.queue_free()
		_current_screen = null
	var next: Control = scene.instantiate()
	add_child(next)
	_current_screen = next
	return next


func _show_home() -> void:
	var home := _swap_screen(HomeScene)
	home.navigate_to_lobby.connect(_show_lobby)


func _show_lobby() -> void:
	var lobby := _swap_screen(LobbyScene)
	lobby.leave_requested.connect(_on_leave_lobby)


func _on_game_started(mode_id: String) -> void:
	var shell := _swap_screen(GameShellScene)
	shell.load_mode(mode_id)


func _on_leave_lobby() -> void:
	NetworkManager.leave_room()
	_show_home()


func _on_disconnected(_reason: String) -> void:
	_show_home()
