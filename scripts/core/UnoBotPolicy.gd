class_name UnoBotPolicy
extends RefCounted
## Fair, zero-hidden-information bot decision policy for UNO! Party.
## Consumes ONLY the bot's own hand, legal moves, visible player card counts,
## public play history, teams, declared active color, rules, and an optional
## seeded RandomNumberGenerator. Never inspects opponent hands or deck order.

const DIFFICULTIES := ["easy", "normal", "hard", "expert"]
const DIFFICULTY_LABELS := {
	"easy": "Easy",
	"normal": "Normal",
	"hard": "Hard",
	"expert": "Expert",
}
const COLORS := ["Red", "Blue", "Green", "Yellow"]
const DRAW_VALUES := {"DRAW2": 2, "WILD4": 4, "WILD6": 6, "WILD10": 10}
const HARD_CATCH_DELAY_SEC := 1.60
const EXPERT_CATCH_DELAY_SEC := 1.25


static func normalize_difficulty(raw: String) -> String:
	var low := raw.strip_edges().to_lower()
	return low if DIFFICULTIES.has(low) else "normal"


static func get_label(difficulty: String) -> String:
	return str(DIFFICULTY_LABELS.get(normalize_difficulty(difficulty), "Normal"))


static func next_difficulty(current: String) -> String:
	var norm := normalize_difficulty(current)
	var idx := DIFFICULTIES.find(norm)
	return DIFFICULTIES[(idx + 1) % DIFFICULTIES.size()]


static func choose_catch(context: Dictionary, rng: RandomNumberGenerator = null) -> int:
	var diff := normalize_difficulty(str(context.get("difficulty", "normal")))
	if diff != "hard" and diff != "expert":
		return 0
	var min_delay := EXPERT_CATCH_DELAY_SEC if diff == "expert" else HARD_CATCH_DELAY_SEC
	var bot_pid := int(context.get("bot_pid", 0))
	var rules: Dictionary = context.get("rules", {})
	if not bool(rules.get("uno_penalty", true)):
		return 0
	var team_mode := bool(rules.get("team_mode", false))
	var my_team := _player_team(context.get("players", []), bot_pid)
	var candidates: Array = []
	for item in context.get("catchable", []):
		var tpid := int(item.get("pid", 0))
		if tpid == 0 or tpid == bot_pid:
			continue
		if team_mode and not my_team.is_empty() and _player_team(context.get("players", []), tpid) == my_team:
			continue
		if float(item.get("exposed_sec", 0.0)) >= min_delay:
			candidates.append(item)
	if candidates.is_empty():
		return 0
	if diff == "expert":
		var next_pid := _next_active_pid(context.get("players", []), bot_pid, int(context.get("direction", 1)))
		for c in candidates:
			if int(c.get("pid", 0)) == next_pid:
				return next_pid
	if rng != null and candidates.size() > 1:
		return int(candidates[rng.randi_range(0, candidates.size() - 1)].get("pid", 0))
	return int(candidates[0].get("pid", 0))


static func choose_action(context: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	var r := rng if rng != null else _make_default_rng()
	var diff := normalize_difficulty(str(context.get("difficulty", "normal")))
	var legal_moves: Array = context.get("legal_moves", [])
	var drew := bool(context.get("drew_this_turn", false))

	if legal_moves.is_empty():
		return {"type": "pass_turn" if drew else "draw_card"}

	var hand: Array = context.get("hand", [])
	var chosen_move: Dictionary
	var chosen_color := ""
	var swap_target := 0

	match diff:
		"easy":
			chosen_move = legal_moves[r.randi_range(0, legal_moves.size() - 1)]
			chosen_color = COLORS[r.randi_range(0, COLORS.size() - 1)]
			swap_target = _pick_swap_target_easy(context, r)
		"normal":
			chosen_move = _pick_move_normal(hand, legal_moves)
			chosen_color = _strongest_color(_hand_without_uid(hand, int(chosen_move.get("card_uid", 0))))
			swap_target = _pick_swap_target_lowest(context)
		"hard":
			chosen_move = _pick_move_hard(context, hand, legal_moves)
			chosen_color = _pick_color_hard(context, _hand_without_uid(hand, int(chosen_move.get("card_uid", 0))))
			swap_target = _pick_swap_target_lowest(context)
		"expert":
			var beliefs := estimate_color_weights(context.get("public_history", []), context.get("players", []))
			chosen_move = _pick_move_expert(context, hand, legal_moves, beliefs)
			chosen_color = _pick_color_expert(context, _hand_without_uid(hand, int(chosen_move.get("card_uid", 0))), beliefs)
			swap_target = _pick_swap_target_lowest(context)
		_:
			chosen_move = _pick_move_normal(hand, legal_moves)
			chosen_color = _strongest_color(_hand_without_uid(hand, int(chosen_move.get("card_uid", 0))))
			swap_target = _pick_swap_target_lowest(context)

	var call_uno := false
	var rules: Dictionary = context.get("rules", {})
	if hand.size() == 2 and bool(rules.get("uno_penalty", true)):
		match diff:
			"easy":
				call_uno = r.randf() < 0.65
			"normal":
				call_uno = r.randf() < 0.80
			"hard":
				call_uno = r.randf() < 0.95
			"expert":
				call_uno = true

	return {
		"type": "play_card",
		"card_index": int(chosen_move.get("card_index", -1)),
		"card_uid": int(chosen_move.get("card_uid", 0)),
		"chosen_color": chosen_color,
		"swap_target_pid": swap_target,
		"call_uno": call_uno,
	}


## Estimates per-player likelihood weights for each of the 4 colors using ONLY public play history.
## Values > 1.0 indicate likely strength (e.g. declared Wild color); values < 1.0 indicate likely void (drew on that color).
static func estimate_color_weights(public_history: Array, players: Array) -> Dictionary:
	var weights: Dictionary = {}
	for p in players:
		var pid := int(p.get("pid", 0))
		weights[pid] = {"Red": 1.0, "Blue": 1.0, "Green": 1.0, "Yellow": 1.0}
	for ev in public_history:
		var ev_type := str(ev.get("type", ""))
		var actor := int(ev.get("actor_pid", 0))
		if not weights.has(actor):
			continue
		var w: Dictionary = weights[actor]
		if ev_type == "draw_card" and not bool(ev.get("penalty", false)):
			var col := str(ev.get("active_color", ""))
			if w.has(col):
				w[col] = maxf(0.15, float(w[col]) * 0.42)
		elif ev_type == "play_card":
			var card_col := str(ev.get("card_color", ""))
			var declared := str(ev.get("color", ""))
			if card_col == "Wild" and w.has(declared):
				w[declared] = minf(2.5, float(w[declared]) + 0.75)
			elif w.has(card_col):
				w[card_col] = clampf(float(w[card_col]) + 0.12, 0.25, 2.0)
	return weights


static func _make_default_rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r


static func _color_counts(hand: Array) -> Dictionary:
	var counts := {"Red": 0, "Blue": 0, "Green": 0, "Yellow": 0}
	for c in hand:
		var col := str(c.get("color", ""))
		if counts.has(col):
			counts[col] = int(counts[col]) + 1
	return counts


static func _strongest_color(hand: Array) -> String:
	var counts := _color_counts(hand)
	var best := "Red"
	var best_n := -1
	for col in COLORS:
		if int(counts[col]) > best_n:
			best_n = int(counts[col])
			best = col
	return best


static func _hand_without_uid(hand: Array, uid: int) -> Array:
	var rem: Array = []
	for c in hand:
		if int(c.get("uid", 0)) != uid:
			rem.append(c)
	return rem


static func _card_points(card: Dictionary) -> int:
	var val := str(card.get("value", "0"))
	if val.is_valid_int():
		return int(val)
	if str(card.get("color", "")) == "Wild":
		return 50
	return 20


static func _player_team(players: Array, pid: int) -> String:
	for p in players:
		if int(p.get("pid", 0)) == pid:
			return str(p.get("team", ""))
	return ""


static func _player_card_count(players: Array, pid: int) -> int:
	for p in players:
		if int(p.get("pid", 0)) == pid:
			return int(p.get("card_count", 7))
	return 7


static func _next_active_pid(players: Array, bot_pid: int, direction: int) -> int:
	var active: Array = []
	for p in players:
		if not bool(p.get("eliminated", false)):
			active.append(int(p.get("pid", 0)))
	if active.size() < 2:
		return bot_pid
	var idx := active.find(bot_pid)
	if idx == -1:
		return int(active[0])
	var step := 1 if direction >= 0 else -1
	return int(active[(idx + step + active.size()) % active.size()])


static func _is_teammate(context: Dictionary, other_pid: int) -> bool:
	var rules: Dictionary = context.get("rules", {})
	if not bool(rules.get("team_mode", false)):
		return false
	var bot_pid := int(context.get("bot_pid", 0))
	if other_pid == bot_pid:
		return false
	var players: Array = context.get("players", [])
	var my_team := _player_team(players, bot_pid)
	return not my_team.is_empty() and my_team == _player_team(players, other_pid)


static func _min_opponent_cards(context: Dictionary) -> int:
	var bot_pid := int(context.get("bot_pid", 0))
	var lowest := 999
	for p in context.get("players", []):
		var pid := int(p.get("pid", 0))
		if pid == bot_pid or bool(p.get("eliminated", false)):
			continue
		if _is_teammate(context, pid):
			continue
		lowest = mini(lowest, int(p.get("card_count", 7)))
	return lowest


static func _pick_swap_target_easy(context: Dictionary, rng: RandomNumberGenerator) -> int:
	var bot_pid := int(context.get("bot_pid", 0))
	var opponents: Array = []
	var others: Array = []
	for p in context.get("players", []):
		var pid := int(p.get("pid", 0))
		if pid == bot_pid or bool(p.get("eliminated", false)):
			continue
		others.append(pid)
		if not _is_teammate(context, pid):
			opponents.append(pid)
	var pool := opponents if not opponents.is_empty() else others
	if pool.is_empty():
		return bot_pid
	return int(pool[rng.randi_range(0, pool.size() - 1)])


static func _pick_swap_target_lowest(context: Dictionary) -> int:
	var bot_pid := int(context.get("bot_pid", 0))
	var best_pid := bot_pid
	var min_cards := 999
	for p in context.get("players", []):
		var pid := int(p.get("pid", 0))
		if pid == bot_pid or bool(p.get("eliminated", false)):
			continue
		if _is_teammate(context, pid):
			continue
		var cnt := int(p.get("card_count", 7))
		if cnt < min_cards:
			min_cards = cnt
			best_pid = pid
	return best_pid


static func _pick_move_normal(hand: Array, legal_moves: Array) -> Dictionary:
	var counts := _color_counts(hand)
	var strongest := _strongest_color(hand)
	var best_move: Dictionary = legal_moves[0]
	var best_score := -100000.0
	for mv in legal_moves:
		var card: Dictionary = mv.get("card", {})
		var col := str(card.get("color", ""))
		var val := str(card.get("value", ""))
		var score := 0.0
		if col == "Wild":
			score -= 30.0
		else:
			score += float(int(counts.get(col, 0))) * 10.0
			if col == strongest:
				score += 18.0
		if val == "DISCARD_ALL":
			score += float(int(counts.get(col, 0))) * 8.0
		score += float(_card_points(card)) * 0.2
		if score > best_score:
			best_score = score
			best_move = mv
	return best_move


static func _pick_move_hard(context: Dictionary, hand: Array, legal_moves: Array) -> Dictionary:
	var counts := _color_counts(hand)
	var rules: Dictionary = context.get("rules", {})
	var players: Array = context.get("players", [])
	var bot_pid := int(context.get("bot_pid", 0))
	var next_pid := _next_active_pid(players, bot_pid, int(context.get("direction", 1)))
	var next_is_ally := _is_teammate(context, next_pid)
	var next_cards := _player_card_count(players, next_pid)
	var min_opp := _min_opponent_cards(context)
	var seven_zero := bool(rules.get("seven_zero", false))
	var pending_draw := int(context.get("pending_draw", 0))

	var best_move: Dictionary = legal_moves[0]
	var best_score := -100000.0
	for mv in legal_moves:
		var card: Dictionary = mv.get("card", {})
		var col := str(card.get("color", ""))
		var val := str(card.get("value", ""))
		var is_wild := (col == "Wild")
		var is_draw := DRAW_VALUES.has(val)
		var score := 0.0

		# Going out wins immediately!
		if hand.size() == 1:
			score += 500.0

		# Conserve Wild cards unless forced, stacking, or opponent is threatening UNO
		if is_wild:
			if pending_draw > 0:
				score += 20.0
			elif min_opp <= 2 and is_draw and not next_is_ally:
				score += 35.0
			else:
				score -= 85.0 if val == "WILD" else 105.0
		else:
			score += float(int(counts.get(col, 0))) * 9.0
			score += float(_card_points(card)) * 0.35

		# Pressure next opponent near UNO!
		if not next_is_ally and next_cards <= 2:
			if is_draw:
				score += 58.0 + float(int(DRAW_VALUES[val])) * 4.0
			elif val in ["SKIP", "SKIP_ALL", "REVERSE"]:
				score += 42.0
		elif next_is_ally:
			if is_draw or val == "SKIP":
				score -= 48.0
			elif val == "REVERSE" and next_cards <= 2:
				score -= 22.0

		if val == "DISCARD_ALL":
			score += float(maxi(0, int(counts.get(col, 0)) - 1)) * 24.0
		elif val == "SKIP_ALL":
			score += 28.0

		if seven_zero and val == "7":
			var target_cards := min_opp
			score += float(hand.size() - 1 - target_cards) * 14.0
		elif seven_zero and val == "0":
			score += float(hand.size() - 1 - min_opp) * 6.0

		if score > best_score:
			best_score = score
			best_move = mv
	return best_move


static func _pick_color_hard(context: Dictionary, rem_hand: Array) -> String:
	var counts := _color_counts(rem_hand)
	var active_col := str(context.get("active_color", "Red"))
	var min_opp := _min_opponent_cards(context)
	var best := "Red"
	var best_score := -10000.0
	for col in COLORS:
		var s := float(int(counts[col])) * 12.0
		if min_opp <= 2 and col != active_col:
			s += 3.5
		if s > best_score:
			best_score = s
			best = col
	return best


static func _pick_move_expert(context: Dictionary, hand: Array, legal_moves: Array, beliefs: Dictionary) -> Dictionary:
	var rules: Dictionary = context.get("rules", {})
	var players: Array = context.get("players", [])
	var bot_pid := int(context.get("bot_pid", 0))
	var direction := int(context.get("direction", 1))
	var next_pid := _next_active_pid(players, bot_pid, direction)
	var next_is_ally := _is_teammate(context, next_pid)
	var next_cards := _player_card_count(players, next_pid)
	var min_opp := _min_opponent_cards(context)
	var seven_zero := bool(rules.get("seven_zero", false))
	var pending_draw := int(context.get("pending_draw", 0))
	var next_weights: Dictionary = beliefs.get(next_pid, {"Red": 1.0, "Blue": 1.0, "Green": 1.0, "Yellow": 1.0})

	var best_move: Dictionary = legal_moves[0]
	var best_score := -100000.0
	for mv in legal_moves:
		var card: Dictionary = mv.get("card", {})
		var col := str(card.get("color", ""))
		var val := str(card.get("value", ""))
		var uid := int(mv.get("card_uid", card.get("uid", 0)))
		var is_wild := (col == "Wild")
		var is_draw := DRAW_VALUES.has(val)
		var rem_hand := _simulate_remaining_hand(hand, uid, col, val)
		var resulting_col := _pick_color_expert(context, rem_hand, beliefs) if is_wild else col

		var score := 0.0
		# Immediate win is unbeatable
		if rem_hand.is_empty():
			score += 1000.0

		# Follow-up move scoring on remaining hand
		score += _score_followup_hand(rem_hand, resulting_col, val)

		# Conserve Wild cards unless needed for pressure, stacking, or winning
		if is_wild:
			if rem_hand.size() <= 1 or pending_draw > 0:
				score += 25.0
			elif min_opp <= 2 and is_draw and not next_is_ally:
				score += 40.0
			else:
				score -= 90.0 if val == "WILD" else 110.0

		# Exploit estimated opponent color voids / support ally's strong color
		var next_w := float(next_weights.get(resulting_col, 1.0))
		if next_is_ally:
			score += (next_w - 1.0) * 18.0
			if is_draw or val == "SKIP":
				score -= 55.0
		else:
			var pressure_mult := 34.0 if next_cards <= 2 else (20.0 if next_cards <= 4 else 11.0)
			score += (1.0 - next_w) * pressure_mult
			if next_cards <= 2:
				if is_draw:
					score += 65.0 + float(int(DRAW_VALUES[val])) * 5.0
				elif val in ["SKIP", "SKIP_ALL", "REVERSE"]:
					score += 46.0

		# High-value special plays
		if val == "DISCARD_ALL":
			var dumped := hand.size() - rem_hand.size() - 1
			score += float(dumped) * 28.0
		elif val == "SKIP_ALL":
			score += 36.0
		if seven_zero and val == "7":
			score += float(rem_hand.size() - min_opp) * 16.0
		elif seven_zero and val == "0":
			score += float(rem_hand.size() - min_opp) * 8.0

		# Mild preference for shedding higher-point cards early
		score += float(_card_points(card)) * 0.25

		if score > best_score:
			best_score = score
			best_move = mv
	return best_move


static func _simulate_remaining_hand(hand: Array, played_uid: int, played_col: String, played_val: String) -> Array:
	var rem: Array = []
	for c in hand:
		if int(c.get("uid", 0)) == played_uid:
			continue
		if played_val == "DISCARD_ALL" and str(c.get("color", "")) == played_col:
			continue
		rem.append(c)
	return rem


static func _score_followup_hand(rem_hand: Array, top_color: String, top_value: String) -> float:
	if rem_hand.is_empty():
		return 100.0
	var score := 0.0
	var playable_next := 0
	var color_counts := _color_counts(rem_hand)
	var value_counts: Dictionary = {}
	for c in rem_hand:
		var cc := str(c.get("color", ""))
		var cv := str(c.get("value", ""))
		if cc == "Wild" or cc == top_color or cv == top_value:
			playable_next += 1
		value_counts[cv] = int(value_counts.get(cv, 0)) + 1
	# Follow-up coverage of the resulting color/value
	score += float(playable_next) * 12.0
	# Connected pairs / chains let the bot pivot colors later
	for cnt in color_counts.values():
		var n := int(cnt)
		if n >= 2:
			score += float(n - 1) * 6.0
	for cnt in value_counts.values():
		var n := int(cnt)
		if n >= 2:
			score += float(n - 1) * 5.0
	# Slight penalty for stranded single-color orphans
	var distinct_colors := 0
	for cnt in color_counts.values():
		if int(cnt) > 0:
			distinct_colors += 1
	if distinct_colors > 1:
		score -= float(distinct_colors - 1) * 2.5
	return score


static func _pick_color_expert(context: Dictionary, rem_hand: Array, beliefs: Dictionary) -> String:
	var counts := _color_counts(rem_hand)
	var players: Array = context.get("players", [])
	var bot_pid := int(context.get("bot_pid", 0))
	var next_pid := _next_active_pid(players, bot_pid, int(context.get("direction", 1)))
	var next_is_ally := _is_teammate(context, next_pid)
	var next_cards := _player_card_count(players, next_pid)
	var next_weights: Dictionary = beliefs.get(next_pid, {"Red": 1.0, "Blue": 1.0, "Green": 1.0, "Yellow": 1.0})

	var best := "Red"
	var best_score := -10000.0
	for col in COLORS:
		var s := float(int(counts[col])) * 14.0
		var w := float(next_weights.get(col, 1.0))
		if next_is_ally:
			s += (w - 1.0) * 12.0
		else:
			var mult := 24.0 if next_cards <= 2 else 11.0
			s += (1.0 - w) * mult
		if s > best_score:
			best_score = s
			best = col
	return best
