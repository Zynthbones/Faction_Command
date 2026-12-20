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

## Online play: the id of a card this copy of the game cannot see (the opponent's hand and deck).
const HIDDEN := "?"
const HIDDEN_CARD := {"id": HIDDEN, "type": "hidden", "name": "Hidden card", "title": "", "def": 0, "off": 0,
	"text": "", "pattern": [], "effects": [], "notes": "", "token": false}

static func get_card(id: String) -> Dictionary:
	if id == HIDDEN:
		return HIDDEN_CARD
	return all()[id]

static func unit_ids_with_patterns() -> Array:
	var ids := []
	for id in all():
		var c: Dictionary = _cards[id]
		if c.type == "unit" and not c.pattern.is_empty():
			ids.append(id)
	return ids

## effects: [[kind, id, name], ...] where kind is "ability" (one action each),
## "active" (fires with Activate) or "passive" (always on / triggers itself).
static func _unit(id: String, name: String, def: int, off: int, text: String, pattern: Array, effects := [], notes := "", token := false) -> void:
	_cards[id] = {"id": id, "type": "unit", "name": name, "title": "Unit", "def": def, "off": off,
		"text": text, "pattern": pattern, "effects": effects, "notes": notes, "token": token}

static func _building(id: String, name: String, text: String, effects := [], token := false) -> void:
	_cards[id] = {"id": id, "type": "building", "name": name, "title": "Building", "def": 0, "off": 0,
		"text": text, "pattern": [], "effects": effects, "notes": "", "token": token}

static func _action(id: String, name: String, text: String) -> void:
	_cards[id] = {"id": id, "type": "action", "name": name, "title": "Action", "def": 0, "off": 0,
		"text": text, "pattern": [], "effects": [], "notes": "", "token": false}

## Effects of a given kind on a card: [[kind, id, name], ...]
static func effects_of(id: String, kind: String) -> Array:
	return get_card(id).effects.filter(func(e): return e[0] == kind)

static func has_effect(id: String, effect_id: String) -> bool:
	for e in get_card(id).effects:
		if e[1] == effect_id:
			return true
	return false

const EDGE_MIDS := [[0, 2], [0, -2], [2, 0], [-2, 0]]

static func _build() -> void:
	# ---------------- Units ----------------
	_unit("mercenary", "Mercenary", 2, 3,
		"Ability - Sky Charge: move 4 tiles in any direction, including diagonals, jumping any pieces.\nPassive - Love of the Game: on kill within 2 spaces, do not move. On kill while wounded, this unit loses wounded.",
		_pat([_p("m","j",ORTHO), _p("m","j",[[2,2],[2,-2],[-2,2],[-2,-2]]), _p("a","s",DIAG)]),
		[["ability", "sky_charge", "Sky Charge"], ["passive", "love_of_the_game", "Love of the Game"]])
	_unit("bulwark", "Bulwark", 4, 1,
		"Ability - Clumsy Reposition: move one space right or left, and set this unit's defense to 1 until your next turn.",
		_pat([_p("a","j",[[1,1],[-1,1],[1,0],[-1,0],[1,-1],[-1,-1]]), _p("b","s",[[0,1],[0,-1]])]),
		[["ability", "clumsy_reposition", "Clumsy Reposition"]])
	_unit("imperator", "Imperator", 2, 2,
		"Ability - Forward March!: move any number of friendly units one space forward.",
		_pat([_p("a","j",DIAG), _p("b","j",[[0,1],[0,-1]]), _p("b","s",[[1,0],[-1,0]])]),
		[["ability", "forward_march", "Forward March!"]])
	_unit("demon", "Demon", 2, 3,
		"Ability - Hellish Scream: pick a direction, including diagonals. The first unit or building along that direction takes an attack at 1 offense. This does not move this unit.",
		_pat([_p("a","j",KING), _p("m","j",KNIGHT)]),
		[["ability", "hellish_scream", "Hellish Scream"]])
	_unit("archivist", "Archivist", 2, 1,
		"Ability - Dark Magic: select a space in front of this unit. That space and every orthogonally adjacent space take an attack at 1 offense. This does not move this unit.\nPassive - Librarian: when you would add a card to your archive, instead add two. This card is also a library, but doesn't add cards to your archive at the start of your turn.",
		_pat([_p("a","j",[[0,1],[0,-1]]), _p("m","j",DIAG), _p("b","j",[[2,0],[-2,0]])]),
		[["ability", "dark_magic", "Dark Magic"], ["passive", "librarian", "Librarian"]])
	_unit("corrupted", "Corrupted", 1, 3,
		"Passive - Shadow Rebirth: when this unit would die, you may instead discard a card to place this unit on any space on the first rank of your side of the board.",
		_pat([_p("m","s",[[0,1],[-1,1],[1,1]]), _p("m","j",[[-1,0],[1,0],[0,-1]]), _p("a","s",[[-1,-1],[0,-1],[1,-1]])]),
		[["passive", "shadow_rebirth", "Shadow Rebirth"]])
	_unit("gambler", "Gambler", 1, 1,
		"Active - Roll the Dice: name a card type (action, building, unit). Then draw a card. If it matches, gain an action and keep it. If not, discard it.",
		_pat([_p("m","j",[[0,1],[0,-1],[2,1],[-2,1],[2,0],[-2,0],[2,-1],[-2,-1]]), _p("a","j",[[1,1],[-1,1],[1,0],[-1,0],[1,-1],[-1,-1]])]),
		[["active", "roll_the_dice", "Roll the Dice"]])
	_unit("templar", "Templar", 3, 2,
		"Passive - The Crusade Train Has No Brakes: on kill with this unit, gain an action.",
		_pat([_p("m","j",[[0,2],[0,1],[0,-1],[0,-2],[1,0],[-1,0],[2,0],[-2,0]]), _p("a","j",DIAG)]),
		[["passive", "crusade_train", "The Crusade Train Has No Brakes"]])
	_unit("mariner", "Mariner", 3, 2,
		"Passive - Making Waves: when this piece moves, every unit adjacent to a space it moved through is pushed one space away, if that space is empty.",
		_pat([_p("b","s",ORTHO)]),
		[["passive", "making_waves", "Making Waves"]])
	_unit("saint", "Saint", 2, 1,
		"Ability - Soothing Snowfall: choose up to 3 friendly units within 2 spaces. These units are Healed.",
		_pat([_p("b","s",DIAG)]),
		[["ability", "soothing_snowfall", "Soothing Snowfall"]])
	_unit("jester", "Jester", 2, 2,
		"Active - Practical Joke: target unit within 3 spaces moves one space in any direction.",
		_pat([_p("a","s",[[-1,1],[1,1],[0,-1]]), _p("m","s",[[0,1],[-1,-1],[1,-1]])]),
		[["active", "practical_joke", "Practical Joke"]])
	_unit("broodlord", "Broodlord", 2, 3,
		"Ability - Go, My Creatures: create a bug in an adjacent space, then move or attack with every bug adjacent to this unit.",
		_pat([_p("m","j",KNIGHT), _p("a","j",ORTHO)]),
		[["ability", "go_my_creatures", "Go, My Creatures"]])
	_unit("hero", "Hero", 2, 2,
		"Passive - Save the Day: when played or killed, this unit uses Sweeping Attack for free.\nAbility - Sweeping Attack: make up to 3 attacks at 1 offense against any targets within 1 space. This does not move this unit.",
		_pat([_p("m","j",[[2,0],[-2,0],[0,2],[0,-2],[2,2],[2,-2],[-2,2],[-2,-2]]), _p("a","s",[[0,1],[1,0],[-1,0]])]),
		[["ability", "sweeping_attack", "Sweeping Attack"], ["passive", "save_the_day", "Save the Day"]])
	_unit("machine", "Machine", 3, 1,
		"Ability - Charge Gun: pick a direction, including diagonals. At the end of your opponent's next turn, the first unit or building in that direction takes an attack at 4 offense.",
		_pat([_p("b","s",KING)]),
		[["ability", "charge_gun", "Charge Gun"]])
	_unit("aviator", "Aviator", 1, 1,
		"Ability - Bombing Run: use while on an edge of the board. Move in a direction, including diagonals until stopped by a board edge, jumping pieces. Any hostile piece moved over is attacked at 1 offense. This attack does not move this unit.",
		_pat([_p("m","j",[[2,2],[0,2],[-2,2],[2,0],[-2,0],[2,-2],[0,-2],[-2,-2]]), _p("b","j",DIAG)]),
		[["ability", "bombing_run", "Bombing Run"]])
	_unit("iterator", "Iterator", 1, 2,
		"Passive - Well-Calculated Advice: adjacent friendly units can choose to move and attack as though they were a chess knight.",
		_pat([_p("a","j",[[2,2],[0,2],[-2,2],[2,0],[-2,0],[2,-2],[0,-2],[-2,-2]]), _p("b","j",KING)]),
		[["passive", "well_calculated", "Well-Calculated Advice"]])
	_unit("architect", "Architect", 3, 1,
		"Passive - Visionary: adjacent buildings cannot be destroyed.\nActive - Radiant Vision: play a building card from your hand in a space adjacent to this unit.",
		_pat([_p("m","j",[[0,2],[0,-2],[2,0],[-2,0],[0,-1]]), _p("a","j",DIAG), _p("b","j",[[0,1],[1,0],[-1,0]])]),
		[["passive", "visionary", "Visionary"], ["active", "radiant_vision", "Radiant Vision"]])
	_unit("siege_engineer", "Siege Engineer", 2, 1,
		"Ability - More Dakka: create a canon or ballista within 2 spaces of this unit.",
		_pat([_p("m","j",[[1,1],[-1,1],[2,1],[-2,1],[1,-1],[-1,-1],[2,-1],[-2,-1]]), _p("a","j",[[1,0],[-1,0]])]),
		[["ability", "more_dakka", "More Dakka"]])
	_unit("hermit", "Hermit", 3, 0,
		"Passive - Arcane Interest: when an action card targets a unit, space or building within 2 spaces of this unit, gain an action.",
		_pat([_p("m","j",[[1,0],[-1,0],[2,0],[-2,0],[2,1],[-2,1],[2,2],[-2,2],[2,-1],[-2,-1],[2,-2],[-2,-2]])]),
		[["passive", "arcane_interest", "Arcane Interest"]])
	_unit("hornet", "Hornet", 1, 3,
		"Ability - Bug Bomb: target friendly bug dies, and every orthogonally adjacent target takes an attack at 1 offense. If this kills a bug, it repeats this attack from its space.\nPassive - Feed the Swarm: on kill, this unit spawns a friendly bug in the killed target's space.",
		_pat([_p("m","j",KNIGHT), _p("a","j",[[0,1],[0,2],[0,-1],[0,-2]]), _p("b","j",DIAG)]),
		[["ability", "bug_bomb", "Bug Bomb"], ["passive", "feed_the_swarm", "Feed the Swarm"]])
	_unit("cursed", "Cursed", 1, 0,
		"Passive: adjacent units cannot heal, and die whenever they would be wounded. When you discard a card, kill one adjacent unit.\nActive: move to the center, a corner, or the middle of an edge.",
		_pat([_p("m","j",KING)]),
		[["passive", "curse", "Curse"], ["active", "cursed_step", "Cursed Step"]])
	_unit("anomaly", "Anomaly", 2, 2,
		"Passive: when this unit attacks and wounds a unit, swap places with it.\nActive: swap places with any unit.",
		_pat([_p("b","j",KNIGHT)]),
		[["passive", "anomaly_swap", "Displace"], ["active", "anomaly_shift", "Shift"]])
	_unit("bombardier", "Bombardier", 1, 1,
		"Passive: this unit doesn't move when attacking, can attack empty spaces, and hits all units orthogonally adjacent to the targeted space.",
		_pat([_p("b","s",DIAG)]),
		[["passive", "bombard", "Bombard"]])
	_unit("warrior", "Warrior", 2, 2,
		"Passive: when this unit is played from your hand, you may create up to two additional warriors in your first two rows. This unit never counts as being on a resource space.\nActive: pick a warrior you control. It may move or attack. Only once per activation, however many warriors you control.",
		_pat([_p("m","j",[[0,1]]), _p("a","j",[[1,1],[-1,1]])]),
		[["passive", "warband", "Warband"], ["active", "warrior_drill", "Drill"]])
	_unit("bug", "Bug", 1, 1,
		"Token. Moves orthogonally one space and attacks diagonally one space.",
		_pat([_p("m","j",ORTHO), _p("a","j",DIAG)]), [], "", true)

	# ---------------- Buildings ----------------
	_building("bricks_roads", "Bricks and Roads", "Ignores the first attack made against it each turn. When a friendly unit moves into a space adjacent to this building, it may move one space in any direction.", [["passive", "bricks", "Bricks and Roads"]])
	_building("library", "Library", "Active: draw a card and place it face up in your archive. Archive cards may be played as though in your hand, but cannot be discarded. With no libraries on the board, you cannot play from your archive.", [["active", "library", "Library"]])
	_building("canon", "Canon", "Ability - Fire!: choose a space in front of this building. That space and every orthogonally adjacent space take an attack at 2 offense.", [["ability", "fire_canon", "Fire!"]])
	_building("ballista", "Ballista", "Ability - Loose!: pick a direction, including diagonals. The first enemy unit or building along that direction takes an attack at 3 offense.", [["ability", "loose", "Loose!"]])
	_building("camp", "Camp", "Active: any wounded friendly unit adjacent to this building Heals. Spaces adjacent to this building are resource spaces for friendly units.", [["active", "camp_heal", "Camp"], ["passive", "camp_resource", "Supply"]])
	_building("mine", "Mine", "Active: place the bottom 3 cards of your discard pile on the bottom of your deck.", [["active", "mine", "Mine"]])
	_building("nest", "Nest", "Active - Spawning: create 2 bugs in spaces adjacent to this building.", [["active", "spawning", "Spawning"]])
	_building("guild_hall", "Guild Hall", "When a friendly unit kills an enemy, draw a card or play an action card.", [["passive", "guild_hall", "Guild Hall"]])
	_building("graveyard", "Graveyard", "When a friendly unit dies, put a card in your archive from your deck.\nAbility - Exhume: discard two cards from your archive to draw a card. This costs no action.", [["passive", "graveyard", "Graveyard"], ["ability", "exhume", "Exhume"]])
	_building("farm", "Farm", "When you play or create a unit in a space adjacent to this card, draw a card.", [["passive", "farm", "Farm"]])
	_building("temple", "Temple", "When you discard a card, heal 1 target friendly unit.", [["passive", "temple", "Temple"]])
	_building("fire", "Fire", "Active: choose one: create one fire in a space adjacent to this building, or 1 target unit adjacent to this building is attacked at 1 offense. Only once per activation, however many fires you control.", [["active", "fire", "Fire"]])
	_building("stronghold", "Stronghold", "Ignores attacks of 1 or 2 offense. Adjacent friendly units have +1 defense.", [["passive", "stronghold", "Stronghold"]])
	_building("ammo", "Ammo Stockpile", "Attacks made by a friendly unit or building within one space of this building have +1 offense. When destroyed, every adjacent unit or building takes an attack at 3 offense.", [["passive", "ammo", "Ammo Stockpile"]])
	_building("dark_altar", "Dark Altar", "Active: you may kill a friendly unit adjacent to this building. When a unit adjacent to this building dies, draw a card.", [["active", "dark_altar", "Sacrifice"], ["passive", "dark_altar_draw", "Dark Altar"]])
	_building("observatory", "Observatory", "Counts as a library for playing cards from the archive. Whenever an action card is played, put a card in your archive from your deck.\nActive: you may play an action card from your archive.", [["passive", "observatory", "Observatory"], ["active", "stargaze", "Stargaze"]])

	# ---------------- Actions ----------------
	_action("smite", "Smite", "Target unit takes an attack at 1 offense.")
	_action("blast", "Blast", "Discard a card. Select a space. It and all orthogonally adjacent spaces take an attack at 1 offense.")
	_action("quake", "Quake", "Target up to two buildings. They are destroyed.")
	_action("heal", "Heal", "Up to 3 target wounded units are Healed.")
	_action("swap", "Swap", "Target up to three units. You may swap their positions as you choose.")
	_action("mugging", "Mugging", "Play only in a turn in which a unit has been destroyed. Opponent discards a card, and you draw two cards.")
	_action("slide", "Slide", "Up to 3 target units all move as far as possible in one direction, including diagonals, stopping at a unit, building or board edge.")
	_action("transform", "Transform", "Return target friendly building or unit to your hand, and replace it with another card of the same type.")
	_action("explode", "Explode", "Target friendly unit dies. Choose 1: every diagonally adjacent, or every orthogonally adjacent, unit or building takes an attack at 3 offense.")
	_action("arson", "Arson", "Play only in a turn in which a building has been destroyed. Draw a card and create a fire in the destroyed building's space, or as close as possible.")
	_action("banish", "Banish", "Up to 2 target units or buildings adjacent to any friendly units are returned to their controller's hand.")
	_action("shield", "Shield", "Up to 3 target units or buildings ignore all attacks until the start of your next turn.")
