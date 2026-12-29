class_name UnoSettings
extends RefCounted
## Customizable UNO! game modes, presets, and host-configurable rule options.

const PRESETS := [
	{
		"id": "classic",
		"name": "Classic UNO!",
		"badge": "CLASSIC",
		"color": "#E53935",
		"desc": "Standard 108-card rules. Draw 1, no stacking, call UNO! on your last card.",
		"rules": {
			"preset_id": "classic",
			"hand_size": 7,
			"stacking": "off",
			"draw_mode": "draw_one",
			"seven_zero": false,
			"jump_in": false,
			"uno_penalty": true,
			"no_mercy_cards": false,
			"mercy_limit": 0,
			"match_timer": 180,
			"turn_timer": 10,
			"team_mode": false,
		},
	},
	{
		"id": "chaos_stack",
		"name": "Chaos Stack",
		"badge": "STACK + JUMP",
		"color": "#1E88E5",
		"desc": "Stack +2 and +4 freely, Jump-In on exact matches, and Draw Until Playable!",
		"rules": {
			"preset_id": "chaos_stack",
			"hand_size": 7,
			"stacking": "escalating",
			"draw_mode": "draw_until",
			"seven_zero": false,
			"jump_in": true,
			"uno_penalty": true,
			"no_mercy_cards": false,
			"mercy_limit": 0,
			"match_timer": 300,
			"turn_timer": 10,
			"team_mode": false,
		},
	},
	{
		"id": "seven_zero",
		"name": "7-0 Swap Madness",
		"badge": "7-0 SWAP",
		"color": "#43A047",
		"desc": "Play a 7 to swap hands with any player. Play a 0 to rotate EVERY hand around the table!",
		"rules": {
			"preset_id": "seven_zero",
			"hand_size": 7,
			"stacking": "same",
			"draw_mode": "draw_one",
			"seven_zero": true,
			"jump_in": false,
			"uno_penalty": true,
			"no_mercy_cards": false,
			"mercy_limit": 0,
			"match_timer": 300,
			"turn_timer": 10,
			"team_mode": false,
		},
	},
	{
		"id": "no_mercy",
		"name": "UNO! No Mercy",
		"badge": "BRUTAL",
		"color": "#9C27B0",
		"desc": "Adds Wild +6, Wild +10, Skip Everyone & Discard All! Reach 25 cards = Eliminated!",
		"rules": {
			"preset_id": "no_mercy",
			"hand_size": 7,
			"stacking": "escalating",
			"draw_mode": "draw_until",
			"seven_zero": true,
			"jump_in": false,
			"uno_penalty": true,
			"no_mercy_cards": true,
			"mercy_limit": 25,
			"match_timer": 300,
			"turn_timer": 10,
			"team_mode": false,
		},
	},
	{
		"id": "speed_blitz",
		"name": "Speed Blitz",
		"badge": "3m + 10s→5s",
		"color": "#FB8C00",
		"desc": "5 starting cards, 3-min dying clock, 10s turns (5s in final min!), Jump-In enabled!",
		"rules": {
			"preset_id": "speed_blitz",
			"hand_size": 5,
			"stacking": "same",
			"draw_mode": "draw_one",
			"seven_zero": false,
			"jump_in": true,
			"uno_penalty": true,
			"no_mercy_cards": false,
			"mercy_limit": 0,
			"match_timer": 180,
			"turn_timer": 10,
			"team_mode": false,
		},
	},
	{
		"id": "team_coop",
		"name": "Team Co-Op (2v2)",
		"badge": "CO-OP TEAMS",
		"color": "#00ACC1",
		"desc": "Team A vs Team B! Win together when EITHER teammate empties their hand first.",
		"rules": {
			"preset_id": "team_coop",
			"hand_size": 7,
			"stacking": "same",
			"draw_mode": "draw_one",
			"seven_zero": false,
			"jump_in": false,
			"uno_penalty": true,
			"no_mercy_cards": false,
			"mercy_limit": 0,
			"match_timer": 300,
			"turn_timer": 10,
			"team_mode": true,
		},
	},
]


const MATCH_TIMER_OPTIONS := [0, 180, 300, 600]
const TURN_TIMER_OPTIONS := [0, 5, 10, 15, 20, 30]


static func get_default() -> Dictionary:
	return PRESETS[0]["rules"].duplicate(true)


static func get_preset(preset_id: String) -> Dictionary:
	for p in PRESETS:
		if p["id"] == preset_id:
			return p
	return PRESETS[0]


static func get_preset_rules(preset_id: String) -> Dictionary:
	return get_preset(preset_id)["rules"].duplicate(true)


static func format_summary_chips(rules: Dictionary) -> Array:
	var chips: Array = []
	chips.append("%d Cards" % int(rules.get("hand_size", 7)))
	var mt := int(rules.get("match_timer", 180))
	if mt > 0:
		chips.append("%dm Match" % maxi(1, mt / 60))
	else:
		chips.append("Untimed Match")
	var timer := int(rules.get("turn_timer", 10))
	if timer > 0:
		if mt > 0 and timer > 5:
			chips.append("%ds→5s Turn" % timer)
		else:
			chips.append("%ds Turn" % timer)
	else:
		chips.append("No Turn Clock")
	var stk := str(rules.get("stacking", "off"))
	if stk == "same":
		chips.append("Stack Same")
	elif stk == "escalating":
		chips.append("Stack Any+")
	if str(rules.get("draw_mode", "draw_one")) == "draw_until":
		chips.append("Draw Until Playable")
	if bool(rules.get("seven_zero", false)):
		chips.append("7-0 Swap")
	if bool(rules.get("jump_in", false)):
		chips.append("Jump-In")
	if bool(rules.get("no_mercy_cards", false)):
		chips.append("No Mercy Deck")
	var mercy := int(rules.get("mercy_limit", 0))
	if mercy > 0:
		chips.append("Mercy %d" % mercy)
	if bool(rules.get("team_mode", false)):
		chips.append("Team Co-Op")
	if bool(rules.get("uno_penalty", true)):
		chips.append("UNO! Callout")
	return chips
