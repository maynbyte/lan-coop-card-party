class_name GameRegistry
extends RefCounted
## Game registry starting with UNO! as the customizable LAN base game.

const MODES := [
	{
		"id": "uno",
		"title": "UNO! LAN Party",
		"tagline": "Customizable Classic, Chaos Stack, 7-0 Swap, No Mercy, Speed & Team Co-Op",
		"min_players": 2,
		"max_players": 8,
		"recommended": "2-8 Players",
		"accent": "#E53935",
		"badge": "UNO!",
		"rules": "Match color or value, stack draw cards, trigger 7-0 hand swaps, Jump-In on twins, and slam the UNO! button before anyone catches you!",
		"script_path": "res://scripts/modes/UnoMode.gd",
	},
]


static func get_all() -> Array:
	return MODES


static func get_mode(mode_id: String) -> Dictionary:
	for m in MODES:
		if m["id"] == mode_id:
			return m
	return MODES[0]
