class_name GameRegistry
extends RefCounted
## Metadata registry for all 5 LAN Co-Op card game modes included in the APK.

const MODES := [
	{
		"id": "dungeon_rush",
		"title": "Dungeon Rush",
		"tagline": "Real-time symbol matching vs. a ticking clock",
		"min_players": 1,
		"max_players": 6,
		"recommended": "2-5 Players",
		"accent": "#FF6B6B",
		"badge": "REAL-TIME",
		"rules": "Beat 10 Dungeon Obstacles + the Boss before 3 minutes run out! No turns—slam matching symbol cards simultaneously and trigger Hero Skills.",
		"script_path": "res://scripts/modes/DungeonRushMode.gd",
	},
	{
		"id": "blind_hand",
		"title": "Blind Hand",
		"tagline": "See everyone's cards except your own",
		"min_players": 2,
		"max_players": 5,
		"recommended": "2-5 Players",
		"accent": "#4DABF7",
		"badge": "DEDUCTION",
		"rules": "Build all 5 color stacks from 1 to 5. You cannot see your own cards! Spend shared Clue Tokens to give color or number hints to teammates.",
		"script_path": "res://scripts/modes/BlindHandMode.gd",
	},
	{
		"id": "boss_battler",
		"title": "Boss Battler",
		"tagline": "Class deckbuilder with co-op elemental combos",
		"min_players": 1,
		"max_players": 4,
		"recommended": "2-4 Players",
		"accent": "#B197FC",
		"badge": "STRATEGY",
		"rules": "Defeat 3 escalating Bosses! Pick Tank, Mage, Healer, or Rogue. Chain elemental combos (Wet + Lightning, Oiled + Fire) and shield teammates before the Boss strikes.",
		"script_path": "res://scripts/modes/BossBattlerMode.gd",
	},
	{
		"id": "secret_clue",
		"title": "Secret Clue",
		"tagline": "One-word clues where duplicates cancel out",
		"min_players": 2,
		"max_players": 8,
		"recommended": "3-8 Players",
		"accent": "#FFD43B",
		"badge": "PARTY WORD",
		"rules": "One player is the Guesser. Everyone else writes a 1-word clue for the secret word—matching clues cancel each other out before the Guesser sees them!",
		"script_path": "res://scripts/modes/SecretClueMode.gd",
	},
	{
		"id": "crisis_survival",
		"title": "Crisis Survival",
		"tagline": "Simultaneous cards & card-passing aboard S.S. Horizon",
		"min_players": 1,
		"max_players": 6,
		"recommended": "3-6 Players",
		"accent": "#38D9A9",
		"badge": "SURVIVAL",
		"rules": "Survive 7 shipwide disasters! Pass cards to teammates and lock in 1 Action Card simultaneously before time runs out to keep Hull, Power, Oxygen & Morale alive.",
		"script_path": "res://scripts/modes/CrisisSurvivalMode.gd",
	},
]


static func get_all() -> Array:
	return MODES


static func get_mode(mode_id: String) -> Dictionary:
	for m in MODES:
		if m["id"] == mode_id:
			return m
	return MODES[0]
