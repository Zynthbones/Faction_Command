class_name CardDB
extends RefCounted
## All card data, transcribed from the original rules doc ("Faction Command").
##
## Movement patterns come from the hand-drawn 5x5 diagrams. Each pattern entry is
## [use, kind, dx, dy]:
##   use  "m" = move only (blue), "a" = attack only (red), "b" = both (blue + red)
##   kind "j" = jump straight to that offset (an O or X square)
##        "s" = slide in that direction any distance, blocked by pieces (an arrow)
## dy > 0 is "forward" (toward the opponent). Player 2's patterns are flipped.

const KING := [[1,0],[-1,0],[0,1],[0,-1],[1,1],[1,-1],[-1,1],[-1,-1]]
const KNIGHT := [[1,2],[-1,2],[2,1],[-2,1],[2,-1],[-2,-1],[1,-2],[-1,-2]]
const ORTHO := [[1,0],[-1,0],[0,1],[0,-1]]
const DIAG := [[1,1],[1,-1],[-1,1],[-1,-1]]

static func _p(use: String, kind: String, offsets: Array) -> Array:
	var out := []
	for o in offsets:
		out.append([use, kind, o[0], o[1]])
	return out

static func _pat(parts: Array) -> Array:
	var out := []
	for part in parts:
		out.append_array(part)
	return out

static var _cards: Dictionary = {}

static func all() -> Dictionary:
	if _cards.is_empty():
		_build()
	return _cards

static func get_card(id: String) -> Dictionary:
	return all()[id]

static func unit_ids_with_patterns() -> Array:
	var ids := []
	for id in all():
		var c: Dictionary = _cards[id]
		if c.type == "unit" and not c.pattern.is_empty():
			ids.append(id)
	return ids

static func _unit(id: String, name: String, title: String, def: int, off: int, text: String, pattern: Array, notes := "") -> void:
	_cards[id] = {"id": id, "type": "unit", "name": name, "title": title, "def": def, "off": off,
		"text": text, "pattern": pattern, "notes": notes}

static func _building(id: String, name: String, text: String) -> void:
	_cards[id] = {"id": id, "type": "building", "name": name, "title": "Building", "def": 0, "off": 0,
		"text": text, "pattern": [], "notes": ""}

static func _action(id: String, name: String, text: String) -> void:
	_cards[id] = {"id": id, "type": "action", "name": name, "title": "Action", "def": 0, "off": 0,
		"text": text, "pattern": [], "notes": ""}

static func _build() -> void:
	# ---------------- Units ----------------
	_unit("zynth", "Zynth", "Mercenary", 2, 3,
		"Ability - Sky Charge: Move 4 tiles in any cardinal direction, jumping any pieces.\nPassive - Love of the Game: on kill within 2 spaces, do not move. On kill while wounded, this unit loses wounded.",
		_pat([_p("m","j",ORTHO), _p("m","j",[[2,2],[2,-2],[-2,2],[-2,-2]]), _p("a","s",DIAG)]),
		"Drawing unclear: red diagonal arrows end on blue O squares. Read as diagonal attack slides plus 2-square diagonal jump moves.")
	_unit("frog", "Frog", "Bulwark", 4, 1,
		"Ability - Clumsy Reposition: move one space right or left, and set this unit's toughness to 1 until your next turn.",
		_pat([_p("a","j",[[1,1],[-1,1],[1,0],[-1,0],[1,-1],[-1,-1]]), _p("b","s",[[0,1],[0,-1]])]))
	_unit("igneo", "Igneo", "Imperator", 2, 2,
		"Ability - Forward March!: move any number of friendly units one space forward.",
		_pat([_p("a","j",DIAG), _p("b","j",[[0,1],[0,-1]]), _p("b","s",[[1,0],[-1,0]])]))
	_unit("arsenic", "Arsenic", "Demon", 2, 3,
		"Ability - Warden Scream: Pick a cardinal direction. The first unit or building along that direction takes an attack at 1 Offense. This does not move the Demon.",
		_pat([_p("a","j",KING), _p("m","j",KNIGHT)]))
	_unit("brand", "Brand", "Archivist", 2, 1,
		"Ability - Dark Magic: select a space in front of this unit. That space and every orthogonally adjacent space take an attack at 1 offense. This does not move the Archivist.\nPassive - Librarian: when you would add a card to your archive, instead add two. This card is also a library, but doesn't add cards to your archive at the start of your turn.",
		_pat([_p("a","j",[[0,1],[0,-1]]), _p("m","j",DIAG), _p("b","j",[[2,0],[-2,0]])]))
	_unit("doc", "Doc", "Corrupted", 1, 3,
		"Passive - Skulk Rebirth: when this unit would die, you may instead discard a card to place this unit on any space on the first rank of your side of the board.",
		_pat([_p("m","s",[[0,1],[-1,1],[1,1]]), _p("m","j",[[-1,0],[1,0],[0,-1]]), _p("a","s",[[-1,-1],[0,-1],[1,-1]])]),
		"Drawing unclear: the three red arrows point straight down. Read as attack slides backward (back-left, back, back-right).")
	_unit("figus", "Figus", "Gambler", 1, 1,
		"Active - Roll the Dice: Name a card type (action, building, unit). Then draw a card. If it matches, gain an action and keep it. If not, discard it.",
		_pat([_p("m","j",[[0,1],[0,-1],[2,1],[-2,1],[2,0],[-2,0],[2,-1],[-2,-1]]), _p("a","j",[[1,1],[-1,1],[1,0],[-1,0],[1,-1],[-1,-1]])]))
	_unit("deus", "Deus", "Templar", 3, 2,
		"Passive - The Crusade Train Has No Brakes: on kill with this unit, gain an action.",
		_pat([_p("m","j",[[0,2],[0,1],[0,-1],[0,-2],[1,0],[-1,0],[2,0],[-2,0]]), _p("a","j",DIAG)]))
	_unit("hado", "Hado", "Mariner", 3, 2,
		"Passive - Making Waves: when this piece moves, any chosen units adjacent to a space moved through are moved one space away.",
		_pat([_p("b","s",ORTHO)]))
	_unit("dawn", "Dawn", "Saint", 2, 1,
		"Active - Soothing Snowfall: choose up to 3 friendly units within 2 spaces. These units are Healed.",
		_pat([_p("b","s",DIAG)]))
	_unit("goob", "Goob", "Jester", 2, 2,
		"Active - Practical Joke: target unit within 3 spaces moves one space in any direction.",
		_pat([_p("a","s",[[-1,1],[1,1],[0,-1]]), _p("m","s",[[0,1],[-1,-1],[1,-1]])]))
	_unit("youun", "Youun", "Broodlord", 2, 3,
		"Active - Go, My Creatures: create two bugs in spaces adjacent to this unit.",
		_pat([_p("m","j",KNIGHT), _p("a","j",ORTHO)]))
	_unit("megabee", "MegaBee", "Hero", 2, 2,
		"Passive - Save the Day: when played or killed, this unit activates Sweeping Attack for free.\nActive - Sweeping Attack: make up to 3 attacks at 1 offense against any target within 1 space. This does not move the hero.",
		[], "No movement drawing in the doc. Left out of test decks until one is given.")
	_unit("red", "Red", "Machine", 3, 1,
		"Active - Railgun: pick a cardinal direction. At the end of your opponent's next turn, the first unit or building in that direction takes an attack at 4 offense.",
		_pat([_p("b","s",KING)]))
	_unit("kanski", "Kanski", "Flygal", 1, 1,
		"Active - Bombing Run: activate while on an edge of the board. Move in a cardinal direction until stopped by a board edge, jumping pieces. Any hostile piece moved over is attacked at 1 offense. This attack does not move the Flygal.",
		_pat([_p("m","j",[[2,2],[0,2],[-2,2],[2,0],[-2,0],[2,-2],[0,-2],[-2,-2]]), _p("b","j",DIAG)]))
	_unit("adam", "Adam", "Iterator", 1, 2,
		"Passive - Well-Calculated Advice: adjacent friendly units can choose to move and attack as though they were a chess knight.",
		_pat([_p("a","j",[[2,2],[0,2],[-2,2],[2,0],[-2,0],[2,-2],[0,-2],[-2,-2]]), _p("b","j",KING)]))
	_unit("cor", "Cor", "Radiant", 3, 1,
		"Passive - Visionary: adjacent buildings cannot be destroyed.\nActive - Architect: play up to 3 building cards from your hand in spaces adjacent to this unit.",
		_pat([_p("m","j",[[0,2],[0,-2],[2,0],[-2,0],[0,-1]]), _p("a","j",DIAG), _p("b","j",[[0,1],[1,0],[-1,0]])]))
	_unit("mind", "Mind", "Engineer", 2, 1,
		"Active - More Dakka: create a canon or ballista within 2 spaces of this unit.",
		_pat([_p("m","j",[[1,1],[-1,1],[2,1],[-2,1],[1,-1],[-1,-1],[2,-1],[-2,-1]]), _p("a","j",[[1,0],[-1,0]])]))
	_unit("zote", "Zote", "Cryptid", 3, 0,
		"Ability - Arcane Interest: when an action card targets a unit, space or building within 2 spaces of this unit, gain an action.",
		_pat([_p("m","j",[[1,0],[-1,0],[2,0],[-2,0],[2,1],[-2,1],[2,2],[-2,2],[2,-1],[-2,-1],[2,-2],[-2,-2]])]),
		"Doc gives no offense. Drawing unclear: blue arrows run up and down the outer columns. Read as moves to those outer-column squares.")
	_unit("curious", "Curious", "Hornet", 1, 3,
		"Ability - Bug Bomb: target friendly bug dies, and every orthogonally adjacent target takes an attack at 1 offense. If this kills a bug, they repeat this attack from their space.\nPassive - Feed the Swarm: on kill, this unit spawns a friendly bug in the killed target's space.",
		_pat([_p("m","j",KNIGHT), _p("a","j",[[0,1],[0,2],[0,-1],[0,-2]]), _p("b","j",DIAG)]))
	_unit("bug", "Bug", "Token", 1, 1,
		"Token. Moves orthogonally one space and attacks diagonally one space.",
		_pat([_p("m","j",ORTHO), _p("a","j",DIAG)]))

	# ---------------- Buildings ----------------
	_building("bricks_roads", "Bricks and Roads", "Ignores the first attack made against it each turn. When a friendly unit moves into a space adjacent to this building, it may move one space in any direction.")
	_building("library", "Library", "Active: draw a card and place it face up in your archive. Archive cards may be played as though in your hand, but cannot be discarded. With no libraries on the board, you cannot play from your archive.")
	_building("canon", "Canon", "Action - Fire!: choose a space in front of this building. That space and every orthogonally adjacent space take an attack at 2 offense.")
	_building("ballista", "Ballista", "Action - Loose!: pick a cardinal direction. The first enemy unit or building along that direction takes an attack at 3 offense.")
	_building("camp", "Camp", "Active: any wounded friendly unit adjacent to this building Heals. Spaces adjacent to this building are resource spaces for friendly units.")
	_building("mine", "Mine", "Active: place the bottom 3 cards of your discard pile on the bottom of your deck.")
	_building("nest", "Nest", "Action - Spawning: create 2 bugs in spaces adjacent to this building.")
	_building("guild_hall", "Guild Hall", "When a friendly unit kills an enemy, draw a card or play an action card.")
	_building("graveyard", "Graveyard", "When a friendly unit dies, put a card in your archive from your deck.")
	_building("farm", "Farm", "When you play a unit in a space adjacent to this card, draw a card.")
	_building("temple", "Temple", "When you discard a card, heal 1 target friendly unit.")
	_building("fire", "Fire", "Active: choose one: create one fire in a space adjacent to this building, or 1 target unit adjacent to this building is attacked at 1 offense. Only once per activation, however many fires you control.")
	_building("stronghold", "Stronghold", "Ignores attacks of 1 or 2 offense. Adjacent friendly units have +1 defense.")
	_building("ammo", "Ammo Stockpile", "Attacks made by a friendly unit or building within one space of this building have +1 offense. When destroyed, every adjacent unit or building takes an attack at 3 offense.")
	_building("dark_altar", "Dark Altar", "At the start of your turn, you may kill a friendly unit adjacent to this building. When a unit adjacent to this building dies, draw a card.")
	_building("observatory", "Observatory", "Counts as a library for playing cards from the archive. Whenever an action card is played, put a card in your archive from your deck.")

	# ---------------- Actions ----------------
	_action("smite", "Smite", "Target unit takes an attack at 1 offense.")
	_action("quake", "Quake", "Target up to two buildings. They are destroyed.")
	_action("heal", "Heal", "Up to 3 target wounded units are Healed.")
	_action("swap", "Swap", "Target up to three units. You may swap their positions as you choose.")
	_action("mugging", "Mugging", "Play only in a turn in which a unit has been destroyed. Opponent discards a card, and you draw two cards.")
	_action("slide", "Slide", "Up to 3 target units all move as far as possible in one cardinal direction, stopping at a unit, building or board edge.")
	_action("transform", "Transform", "Return target friendly building or unit to your hand, and replace it with another card of the same type.")
	_action("explode", "Explode", "Target friendly unit dies. Choose 1: every diagonally adjacent, or every orthogonally adjacent, unit or building takes an attack at 3 offense.")
	_action("arson", "Arson", "Play only in a turn in which a building has been destroyed. Draw a card and create a fire in the destroyed building's space, or as close as possible.")
	_action("banish", "Banish", "Up to 2 target units or buildings adjacent to any friendly units are returned to their controller's hand.")
	_action("shield", "Shield", "Up to 2 target units ignore all attacks until the start of your next turn.")
