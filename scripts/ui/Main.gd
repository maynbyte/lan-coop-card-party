extends Control
## Root scene router managing smooth cartoony transitions between HomeScreen, LobbyScreen, and GameShell.

const SplashScene := preload("res://scenes/SplashScreen.tscn")
const HomeScene := preload("res://scenes/HomeScreen.tscn")
const LobbyScene := preload("res://scenes/LobbyScreen.tscn")
const GameShellScene := preload("res://scenes/GameShell.tscn")

var _current_screen: Control = null


func _ready() -> void:
	ThemeManager.apply_to_root(self)
	NetworkManager.game_started.connect(_on_game_started)
	NetworkManager.game_ended_to_lobby.connect(_show_lobby)
	NetworkManager.disconnected.connect(_on_disconnected)
	_show_splash()


func _swap_screen(scene: PackedScene) -> Control:
	if _current_screen != null:
		var old := _current_screen
		_current_screen = null
		old.queue_free()
	var next: Control = scene.instantiate()
	add_child(next)
	_current_screen = next
	# Smooth cartoony fade & gentle pop-in transition
	next.modulate.a = 0.0
	next.pivot_offset = get_viewport_rect().size * 0.5
	next.scale = Vector2(0.97, 0.97)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(next, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(next, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return next


func _show_splash() -> void:
	var splash := _swap_screen(SplashScene)
	splash.splash_finished.connect(_show_home)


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
