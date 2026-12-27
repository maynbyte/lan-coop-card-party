class_name CardData
extends RefCounted
## Utility helpers for loading JSON decks and shuffling card arrays.


static func load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("CardData: JSON file not found: %s" % path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if parsed == null:
		push_error("CardData: Failed to parse JSON: %s" % path)
		return {}
	return parsed


static func shuffled_copy(items: Array) -> Array:
	var copy := items.duplicate(true)
	copy.shuffle()
	return copy


static func draw_cards(deck: Array, discard: Array, count: int) -> Array:
	var drawn: Array = []
	for i in range(count):
		if deck.is_empty():
			if discard.is_empty():
				break
			deck.append_array(discard)
			discard.clear()
			deck.shuffle()
		drawn.append(deck.pop_back())
	return drawn
