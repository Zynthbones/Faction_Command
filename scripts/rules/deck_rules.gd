class_name DeckRules
extends RefCounted
## What makes a deck legal.

const DECK_SIZE := 30
const MAX_COPIES := 3

## Cards a player may put in a deck (tokens and undrawn units are left out).
static func pool() -> Array:
	var out := []
	for id in CardDB.all():
		var c: Dictionary = CardDB.get_card(id)
		if id == "bug":
			continue
		if c.type == "unit" and c.pattern.is_empty():
			continue
		out.append(id)
	return out

## Returns "" if legal, otherwise the first problem found.
static func validate(cards: Array) -> String:
	if cards.size() != DECK_SIZE:
		return "A deck needs exactly %d cards (this one has %d)." % [DECK_SIZE, cards.size()]
	var counts := count(cards)
	var legal := pool()
	var units := 0
	for id in counts:
		if not legal.has(id):
			return "%s cannot go in a deck." % id
		if counts[id] > MAX_COPIES:
			return "At most %d copies of %s." % [MAX_COPIES, CardDB.get_card(id).name]
		if CardDB.get_card(id).type == "unit":
			units += counts[id]
	if units == 0:
		return "A deck needs at least one unit."
	return ""

static func count(cards: Array) -> Dictionary:
	var c := {}
	for id in cards:
		c[id] = c.get(id, 0) + 1
	return c
