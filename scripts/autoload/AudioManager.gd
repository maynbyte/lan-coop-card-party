extends Node
## Device-local playback. Network state only carries public cue names.

const SETTINGS := "user://audio.cfg"
const SOUNDS := [
	"pop", "select", "play", "shuffle", "draw", "reverse", "skip",
	"wild", "impact", "turn", "tick", "call", "win", "lose",
	"avatar", "swatch", "randomize", "confirm", "join", "leave", "hint",
	"catch", "jump", "penalty", "pass", "flight", "tab",
	"laugh", "fire", "shock", "cool", "tears", "clap",
	"splash", "whoosh", "skip_slam", "reverse_spin", "blast", "catch_alarm", "emote",
]

const DEFAULT_EFFECTS := 80

var effects := DEFAULT_EFFECTS
var _last_effects := DEFAULT_EFFECTS
var music := 20
var _theme := AudioStreamPlayer.new()
var _voice_player := AudioStreamPlayer.new()
var _players: Dictionary[String, AudioStreamPlayer] = {}
var last_voice_cue: String = ""


func _ready() -> void:
	_theme.stream = load("res://assets/audio/table.ogg")
	add_child(_theme)
	add_child(_voice_player)
	for cue: String in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/audio/sfx/%s.wav" % cue)
		add_child(player)
		_players[cue] = player
	load_settings()
	get_tree().node_added.connect(_on_node_added)


## Configure before adding the button. An empty cue reserves feedback for
## the host's confirmation instead of playing a second, speculative pop.
func set_button_cue(button: Button, cue: String) -> void:
	button.set_meta(&"button_cue", cue)


func _on_node_added(node: Node) -> void:
	if node is Button:
		var cue := str(node.get_meta(&"button_cue", "" if node.flat else "pop"))
		if not cue.is_empty() and not node.pressed.is_connected(play):
			node.pressed.connect(play.bind(cue))


const VOICE_CUES := {
	"uno_call": {"clip": "call", "pitch": 1.16},
	"catch": {"clip": "catch", "pitch": 1.12},
	"jump_in": {"clip": "jump", "pitch": 1.18},
	"win": {"clip": "clap", "pitch": 1.06},
}


func play(cue: String) -> void:
	if effects == 0:
		return
	if cue == "heavy" or cue == "impact":
		_players["impact"].pitch_scale = 0.68 if cue == "heavy" else 1.0
		_players["impact"].play()
	elif _players.has(cue):
		_players[cue].play()


## Optional opt-in voice cues using cleared original bundled clips.
func play_voice_cue(voice_id: String) -> bool:
	if effects == 0 or PlayerSettings == null or not PlayerSettings.voice_cues_enabled:
		return false
	if not VOICE_CUES.has(voice_id):
		return false
	var spec: Dictionary = VOICE_CUES[voice_id]
	var clip := str(spec.get("clip", ""))
	if clip.is_empty() or not _players.has(clip):
		return false
	_voice_player.stream = _players[clip].stream
	_voice_player.pitch_scale = float(spec.get("pitch", 1.0))
	_voice_player.volume_linear = effects / 100.0
	_voice_player.play()
	last_voice_cue = voice_id
	return true


func enable_effects(enabled: bool) -> void:
	set_levels(_last_effects if enabled else 0, music)


func set_levels(sfx_percent: int, music_percent: int) -> void:
	effects = clampi(sfx_percent, 0, 100)
	if effects > 0:
		_last_effects = effects
	music = clampi(music_percent, 0, 100)
	for player: AudioStreamPlayer in _players.values():
		if effects == 0:
			player.stop()
		player.volume_linear = effects / 100.0
	if effects == 0:
		_voice_player.stop()
	_voice_player.volume_linear = effects / 100.0
	_theme.volume_linear = music / 100.0
	if music > 0 and not _theme.playing:
		_theme.play()
	elif music == 0:
		_theme.stop()


func save_settings(path: String = SETTINGS) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "effects", effects)
	cfg.set_value("audio", "last_effects", _last_effects)
	cfg.set_value("audio", "music", music)
	return cfg.save(path)


func load_settings(path: String = SETTINGS) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		cfg.clear()
	_last_effects = clampi(int(cfg.get_value("audio", "last_effects", DEFAULT_EFFECTS)), 1, 100)
	set_levels(int(cfg.get_value("audio", "effects", DEFAULT_EFFECTS)), int(cfg.get_value("audio", "music", 20)))
