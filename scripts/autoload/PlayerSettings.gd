extends Node
## Persistent local player preferences for UNO! Party.
## Saved to user://player_settings.cfg and applied live across all screens.

signal settings_changed()

const SAVE_PATH := "user://player_settings.cfg"
const HAND_SORT_MODES := ["color", "value", "manual"]
const SCREEN_SHAKE_LEVELS := ["off", "low", "normal"]
const FPS_LIMIT_OPTIONS := [30, 60]

var menu_theme: String = "cartoon" # "cartoon" | "sunset" | "night"
var table_felt: String = "emerald" # "emerald" | "royal" | "arcade"
var zoom_percent: int = 125 # 100 | 125 | 135
var hand_sort_mode: String = "color" # "color" | "value" | "manual"
var auto_sort_hand: bool:
	get:
		return hand_sort_mode != "manual"
	set(value):
		hand_sort_mode = "color" if value else "manual"
# The SOUND slider and Settings switch read the same saved volume.
var sfx_enabled: bool:
	get:
		return AudioManager.effects > 0
var haptics_enabled: bool = true
var draw_hint_arrow: bool = true
var emotes_enabled: bool = true
var reduced_motion: bool = false
var screen_shake: String = "normal" # "off" | "low" | "normal"
var fps_limit: int = 60 # 30 | 60
var voice_cues_enabled: bool = false # Opt-in cleared original vocal cues


func _ready() -> void:
	load_settings()
	call_deferred("_apply_runtime_settings")


func load_settings(path: String = SAVE_PATH) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	menu_theme = str(cfg.get_value("appearance", "menu_theme", menu_theme))
	table_felt = str(cfg.get_value("appearance", "table_felt", table_felt))
	zoom_percent = int(cfg.get_value("appearance", "zoom_percent", zoom_percent))
	if cfg.has_section_key("appearance", "hand_sort_mode"):
		var raw_sort := str(cfg.get_value("appearance", "hand_sort_mode", "color")).to_lower()
		hand_sort_mode = raw_sort if HAND_SORT_MODES.has(raw_sort) else "color"
	elif cfg.has_section_key("appearance", "auto_sort_hand"):
		hand_sort_mode = "color" if bool(cfg.get_value("appearance", "auto_sort_hand", true)) else "manual"
	haptics_enabled = bool(cfg.get_value("gameplay", "haptics_enabled", haptics_enabled))
	draw_hint_arrow = bool(cfg.get_value("gameplay", "draw_hint_arrow", draw_hint_arrow))
	emotes_enabled = bool(cfg.get_value("gameplay", "emotes_enabled", emotes_enabled))
	reduced_motion = bool(cfg.get_value("gameplay", "reduced_motion", reduced_motion))
	var raw_shake := str(cfg.get_value("gameplay", "screen_shake", screen_shake)).to_lower()
	screen_shake = raw_shake if SCREEN_SHAKE_LEVELS.has(raw_shake) else "normal"
	var raw_fps := int(cfg.get_value("performance", "fps_limit", fps_limit))
	fps_limit = 30 if raw_fps <= 30 else 60
	voice_cues_enabled = bool(cfg.get_value("gameplay", "voice_cues_enabled", voice_cues_enabled))
	if NetworkManager != null:
		NetworkManager.menu_style_id = menu_theme


func save_settings(path: String = SAVE_PATH) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("appearance", "menu_theme", menu_theme)
	cfg.set_value("appearance", "table_felt", table_felt)
	cfg.set_value("appearance", "zoom_percent", zoom_percent)
	cfg.set_value("appearance", "hand_sort_mode", hand_sort_mode)
	cfg.set_value("appearance", "auto_sort_hand", auto_sort_hand)
	cfg.set_value("gameplay", "haptics_enabled", haptics_enabled)
	cfg.set_value("gameplay", "draw_hint_arrow", draw_hint_arrow)
	cfg.set_value("gameplay", "emotes_enabled", emotes_enabled)
	cfg.set_value("gameplay", "reduced_motion", reduced_motion)
	cfg.set_value("gameplay", "screen_shake", screen_shake)
	cfg.set_value("gameplay", "voice_cues_enabled", voice_cues_enabled)
	cfg.set_value("performance", "fps_limit", fps_limit)
	cfg.save(path)
	if path == SAVE_PATH:
		_apply_runtime_settings()
		settings_changed.emit()


func reset_defaults() -> void:
	menu_theme = "cartoon"
	table_felt = "emerald"
	zoom_percent = 125
	hand_sort_mode = "color"
	AudioManager.set_levels(AudioManager.DEFAULT_EFFECTS, AudioManager.music)
	_save_audio()
	haptics_enabled = true
	draw_hint_arrow = true
	emotes_enabled = true
	reduced_motion = false
	screen_shake = "normal"
	fps_limit = 60
	voice_cues_enabled = false
	save_settings()


func set_pref(key: String, value: Variant) -> void:
	match key:
		"menu_theme":
			menu_theme = str(value)
		"table_felt":
			table_felt = str(value)
		"zoom_percent":
			zoom_percent = int(value)
		"hand_sort_mode":
			var norm := str(value).to_lower()
			hand_sort_mode = norm if HAND_SORT_MODES.has(norm) else "color"
		"auto_sort_hand":
			hand_sort_mode = "color" if bool(value) else "manual"
		"sfx_enabled":
			AudioManager.enable_effects(bool(value))
			_save_audio()
		"haptics_enabled":
			haptics_enabled = bool(value)
		"draw_hint_arrow":
			draw_hint_arrow = bool(value)
		"emotes_enabled":
			emotes_enabled = bool(value)
		"reduced_motion":
			reduced_motion = bool(value)
		"screen_shake":
			var norm_s := str(value).to_lower()
			screen_shake = norm_s if SCREEN_SHAKE_LEVELS.has(norm_s) else "normal"
		"fps_limit":
			fps_limit = 30 if int(value) <= 30 else 60
		"voice_cues_enabled":
			voice_cues_enabled = bool(value)
	save_settings()


func get_shake_scale() -> float:
	if reduced_motion or screen_shake == "off":
		return 0.0
	if screen_shake == "low":
		return 0.45
	return 1.0


func _save_audio() -> void:
	if AudioManager.save_settings() != OK:
		push_warning("Could not save sound preferences.")


func vibrate(duration_ms: int = 28) -> void:
	if haptics_enabled:
		Input.vibrate_handheld(duration_ms)


func _apply_runtime_settings() -> void:
	if NetworkManager != null:
		NetworkManager.menu_style_id = menu_theme
	Engine.max_fps = 30 if fps_limit <= 30 else 60
	var win := get_window()
	if win == null:
		return
	var target_size := Vector2i(1024, 576)
	if zoom_percent <= 100:
		target_size = Vector2i(1280, 720)
	elif zoom_percent >= 135:
		target_size = Vector2i(948, 533)
	win.content_scale_size = target_size
