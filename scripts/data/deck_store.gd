class_name DeckStore
extends RefCounted
## Saved decks. Built-in decks come from code; the player's own decks are saved
## on the device at user://decks.json (works on iOS, desktop and Steam builds).

const SAVE_PATH := "user://decks.json"

static func _mono(id: String, n: int) -> Array:
	var a := []
	for i in n:
		a.append(id)
	return a

static func _deck(parts: Array) -> Array:
	var cards := []
	for p in parts:
		cards.append_array(_mono(p[0], p[1]))
	return cards

## Built-in decks: about 16 units, 6 buildings and 8 actions each.
static func default_decks() -> Array:
	return [
		{"name": "Vanguard", "builtin": true, "cards": _deck([
			["templar", 3], ["bulwark", 3], ["imperator", 3], ["mercenary", 3], ["hero", 2], ["architect", 2],
			["stronghold", 2], ["camp", 2], ["ammo", 2],
			["smite", 2], ["heal", 2], ["shield", 2], ["explode", 2]])},
		{"name": "Skirmishers", "builtin": true, "cards": _deck([
			["aviator", 3], ["mariner", 3], ["machine", 2], ["siege_engineer", 2], ["jester", 2], ["saint", 2], ["bombardier", 2],
			["canon", 2], ["ballista", 2], ["bricks_roads", 2],
			["slide", 2], ["swap", 2], ["banish", 2], ["smite", 2]])},
		{"name": "Swarm", "builtin": true, "cards": _deck([
			["broodlord", 3], ["hornet", 3], ["warrior", 3], ["corrupted", 2], ["iterator", 2], ["demon", 2], ["gambler", 2],
			["nest", 3], ["dark_altar", 2], ["graveyard", 2],
			["mugging", 2], ["explode", 2], ["arson", 2]])},
	]

static func load_user_decks() -> Array:
	if not FileAccess.file_exists(SAVE_PATH):
		return []
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return []
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_ARRAY:
		return []
	var out := []
	var known := CardDB.all()
	for d in data:
		if typeof(d) == TYPE_DICTIONARY and d.has("name") and d.has("cards"):
			# Drop cards that no longer exist (e.g. after a rename).
			var cards := []
			for id in d.cards:
				if known.has(id):
					cards.append(id)
			out.append({"name": str(d.name), "builtin": false, "cards": cards})
	return out

static func all_decks() -> Array:
	return default_decks() + load_user_decks()

static func _write(decks: Array) -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	var plain := []
	for d in decks:
		plain.append({"name": d.name, "cards": d.cards})
	f.store_string(JSON.stringify(plain, "  "))
	return true

## Saves (or replaces, by name) one of the player's decks.
static func save_deck(name: String, cards: Array) -> String:
	name = name.strip_edges()
	if name == "":
		return "Give the deck a name."
	for d in default_decks():
		if d.name.to_lower() == name.to_lower():
			return "\"%s\" is a built-in deck. Pick another name." % name
	var decks := load_user_decks()
	var replaced := false
	for d in decks:
		if d.name.to_lower() == name.to_lower():
			d.cards = cards.duplicate()
			d.name = name
			replaced = true
	if not replaced:
		decks.append({"name": name, "builtin": false, "cards": cards.duplicate()})
	return "" if _write(decks) else "Could not save."

static func delete_deck(name: String) -> void:
	var decks := load_user_decks().filter(func(d): return d.name != name)
	_write(decks)
