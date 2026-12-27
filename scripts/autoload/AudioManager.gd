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
var _players: Dictionary[String, AudioStreamPlayer] = {}


func _ready() -> void:
	_theme.stream = load("res://assets/audio/table.ogg")
	add_child(_theme)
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


func play(cue: String) -> void:
	if effects == 0:
		return
	if cue == "heavy" or cue == "impact":
		_players["impact"].pitch_scale = 0.68 if cue == "heavy" else 1.0
		_players["impact"].play()
	elif _players.has(cue):
		_players[cue].play()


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
