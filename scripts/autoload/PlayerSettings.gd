extends Node
## Persistent local player preferences for UNO! Party.
## Saved to user://player_settings.cfg and applied live across all screens.

signal settings_changed()

const SAVE_PATH := "user://player_settings.cfg"

var menu_theme: String = "cartoon" # "cartoon" | "sunset" | "night"
var table_felt: String = "emerald" # "emerald" | "royal" | "arcade"
var zoom_percent: int = 125 # 100 | 125 | 135
var auto_sort_hand: bool = true
# The SOUND slider and Settings switch read the same saved volume.
var sfx_enabled: bool:
	get:
		return AudioManager.effects > 0
var haptics_enabled: bool = true
var draw_hint_arrow: bool = true
var emotes_enabled: bool = true


func _ready() -> void:
	load_settings()
	call_deferred("_apply_runtime_settings")


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	menu_theme = str(cfg.get_value("appearance", "menu_theme", menu_theme))
	table_felt = str(cfg.get_value("appearance", "table_felt", table_felt))
	zoom_percent = int(cfg.get_value("appearance", "zoom_percent", zoom_percent))
	auto_sort_hand = bool(cfg.get_value("appearance", "auto_sort_hand", auto_sort_hand))
	haptics_enabled = bool(cfg.get_value("gameplay", "haptics_enabled", haptics_enabled))
	draw_hint_arrow = bool(cfg.get_value("gameplay", "draw_hint_arrow", draw_hint_arrow))
	emotes_enabled = bool(cfg.get_value("gameplay", "emotes_enabled", emotes_enabled))
	if NetworkManager != null:
		NetworkManager.menu_style_id = menu_theme


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("appearance", "menu_theme", menu_theme)
	cfg.set_value("appearance", "table_felt", table_felt)
	cfg.set_value("appearance", "zoom_percent", zoom_percent)
	cfg.set_value("appearance", "auto_sort_hand", auto_sort_hand)
	cfg.set_value("gameplay", "haptics_enabled", haptics_enabled)
	cfg.set_value("gameplay", "draw_hint_arrow", draw_hint_arrow)
	cfg.set_value("gameplay", "emotes_enabled", emotes_enabled)
	cfg.save(SAVE_PATH)
	_apply_runtime_settings()
	settings_changed.emit()


func reset_defaults() -> void:
	menu_theme = "cartoon"
	table_felt = "emerald"
	zoom_percent = 125
	auto_sort_hand = true
	AudioManager.set_levels(AudioManager.DEFAULT_EFFECTS, AudioManager.music)
	_save_audio()
	haptics_enabled = true
	draw_hint_arrow = true
	emotes_enabled = true
	save_settings()


func set_pref(key: String, value: Variant) -> void:
	match key:
		"menu_theme":
			menu_theme = str(value)
		"table_felt":
			table_felt = str(value)
		"zoom_percent":
			zoom_percent = int(value)
		"auto_sort_hand":
			auto_sort_hand = bool(value)
		"sfx_enabled":
			AudioManager.enable_effects(bool(value))
			_save_audio()
		"haptics_enabled":
			haptics_enabled = bool(value)
		"draw_hint_arrow":
			draw_hint_arrow = bool(value)
		"emotes_enabled":
			emotes_enabled = bool(value)
	save_settings()


func _save_audio() -> void:
	if AudioManager.save_settings() != OK:
		push_warning("Could not save sound preferences.")


func vibrate(duration_ms: int = 28) -> void:
	if haptics_enabled:
		Input.vibrate_handheld(duration_ms)


func _apply_runtime_settings() -> void:
	if NetworkManager != null:
		NetworkManager.menu_style_id = menu_theme
	var win := get_window()
	if win == null:
		return
	var target_size := Vector2i(1024, 576)
	if zoom_percent <= 100:
		target_size = Vector2i(1280, 720)
	elif zoom_percent >= 135:
		target_size = Vector2i(948, 533)
	win.content_scale_size = target_size
