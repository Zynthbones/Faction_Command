class_name HelpText
extends RefCounted
## Words for the rulebook, tooltips and the tutorial. Keep in step with docs/design.md.

## Short tooltip for each game term. Keys are lower case.
const GLOSSARY := {
	"offense": "Offense: how hard a unit hits. If it is higher than the target's defense, the target dies. Otherwise the target is wounded. Hover over a unit to see it on the sword icon above it.",
	"defense": "Defense: how hard a unit is to kill. An attack must have higher offense to kill it in one hit. Hover over a unit to see it on the shield icon above it.",
	"wounded": "Wounded: the unit survived an attack. Any further attack kills it, whatever the offense. Healing removes the wound.",
	"heal": "Heal: a wounded unit stops being wounded.",
	"action": "Action: you get 1 per turn. Move, attack, draw, play a card, Activate, or use one Ability. Discard up to 2 cards for 1 extra action each (those extra actions cannot draw).",
	"ability": "Ability: costs 1 action to use, one card at a time.",
	"active": "Active: fires for all your cards at once when you spend 1 action on Activate.",
	"passive": "Passive: always on, or triggers by itself. Costs nothing.",
	"resource space": "Resource space: one of the 4 raised squares (B2, B6, F2, F6). A unit of yours standing on one lets you play cards next to it, and draw 2 instead of 1.",
	"archive": "Archive: cards kept face up beside your hand. With a Library, Observatory or Archivist on the board, you can play them like hand cards.",
	"token": "Created piece: made by an effect (bugs, extra warriors, canons, fire). It has a dotted border, never goes to the discard pile, and does not count for winning or for resource spaces.",
	"unit": "Unit: moves and attacks. Has offense and defense. At most 5 played units on the board.",
	"building": "Building: cannot move or attack. Has abilities, actives or passives. Any attack destroys it unless its text says otherwise. At most 3 played buildings on the board.",
	"action card": "Action card: a one-off effect, then it goes to the discard pile.",
	"jump": "Jump: the unit goes straight to that square, ignoring pieces in between.",
	"slide": "Slide: any distance in that direction, stopped by the first piece. A slide can attack that first piece if it is an enemy.",
	"discard": "Discard: put a card from your hand on your discard pile. Up to 2 per turn give you 1 extra action each.",
}

## Words in card text that become tappable links, longest first so "action card" wins over "action".
const LINK_WORDS := [
	["action card", "action card"], ["resource space", "resource space"], ["Offense", "offense"], ["offense", "offense"],
	["Defense", "defense"], ["defense", "defense"], ["wounded", "wounded"], ["Wounded", "wounded"],
	["Heals", "heal"], ["Heal", "heal"], ["heal", "heal"], ["Ability", "ability"], ["Active", "active"],
	["Passive", "passive"], ["archive", "archive"],
]


## Wraps game terms in [url] tags so a tap (or hover) shows their tooltip.
static func linkify(text: String) -> String:
	var out := ""
	var i := 0
	while i < text.length():
		var hit := false
		for w in LINK_WORDS:
			var word: String = w[0]
			if text.substr(i, word.length()) == word and _word_edge(text, i - 1) and _word_edge(text, i + word.length()):
				out += "[url=%s]%s[/url]" % [w[1], word]
				i += word.length()
				hit = true
				break
		if not hit:
			out += text[i]
			i += 1
	return out


static func _word_edge(text: String, i: int) -> bool:
	if i < 0 or i >= text.length():
		return true
	var ch := text[i]
	return not (ch.to_lower() != ch.to_upper() or ch.is_valid_int())


static func tip(term: String) -> String:
	return GLOSSARY.get(term.to_lower(), "")


## Rulebook: [title, body (BBCode, terms get linked)].
const SECTIONS := [
	["Goal", """[b]Win[/b] when your opponent has no unit cards left on the board (created bugs do not count), or when they have to draw from an empty deck.

Each player has a 30-card deck of units, buildings and action cards. You start with 5 cards in hand."""],

	["The board", """A 7 by 7 board. Columns A to G, rows 1 to 7. White starts on rows 1 and 2, black on rows 6 and 7.

The 4 raised squares (B2, B6, F2, F6) are [b]resource spaces[/b]. Hold them to play new cards and draw faster.

At the start, players take turns placing one unit or building from their hand anywhere in their first two rows, the coin-flip winner first. Each places 1 to 3, at least one of them a unit. Press Done placing to stop; the other player then places alone until they are done too.

[b]Mulligan[/b]: before placing your first card you may shuffle your hand into your deck and draw again. The first mulligan is free; each later one draws 1 card fewer. A hand with no unit is redrawn automatically, for free.

Decks have 30 cards, at most 3 copies of a card, and at least one unit."""],

	["Your turn", """You get [b]1 action[/b] each turn. There is no draw at the start of the turn.

You may discard up to 2 cards from your hand for 1 extra action each. Extra actions from discarding cannot be used to draw, and are used up first.

The turn ends when you run out of actions, or when you press End turn."""],

	["Actions", """Each of these costs 1 action:
- [b]Move[/b] a unit.
- [b]Attack[/b] with a unit.
- [b]Draw[/b] a card, or 2 if you have a unit on a resource space. If you hold 2 resource spaces, the bottom card of your discard pile is also shuffled into your deck.
- [b]Play[/b] a card from your hand. After playing a unit, discard a card.
- [b]Activate[/b]: every Active on your units and buildings fires at once.
- Use one card's [b]Ability[/b].
- With 2 or more resource spaces: put the bottom 2 cards of your discard pile into your deck and shuffle."""],

	["Attacking", """Compare the attacker's [b]offense[/b] with the target's [b]defense[/b].
- Offense higher than defense, or the target is already wounded: the target dies and goes to its owner's discard pile.
- Otherwise the target is [b]wounded[/b].

After a kill, the attacker moves into the target's square. After a wound, it moves as close to the target as it can (it stays put if it is already next to it).

Buildings have no defense: any attack destroys one unless its text says otherwise."""],

	["Playing cards", """To play a unit or building you need one of your units on a resource space. Place the card on an empty square next to that unit (diagonals count). A Camp also makes the squares next to it resource spaces for your units.

You can have at most 5 played units and 3 played buildings on the board. Created pieces do not count.

Action cards take effect, then go to your discard pile."""],

	["Card words", """- [b]Ability[/b]: costs 1 action to use, one card at a time.
- [b]Active[/b]: all your Actives fire together when you spend 1 action on Activate.
- [b]Passive[/b]: always on, or triggers by itself.
- [b]Created[/b] pieces (bugs, extra warriors, canons, fire) have a dotted border. They never go to the discard pile and do not count for winning.
- Effects hit friendly pieces too, unless the card says "enemy" or "hostile".
- Only effects that say "may" can be skipped. "Up to" effects can stop early with Done."""],

	["Reading pieces", """- Hover over (or select) a unit to see its numbers above it: the [b]sword[/b] is its [b]offense[/b], the [b]shield[/b] its [b]defense[/b].
- A [b]dotted border[/b] means a created piece.
- A wounded piece is shown damaged.
- Select a piece to see its card, moves and text on the left."""],

	["Moves and highlights", """Select a unit to see where it can go:
- [b]Hexagon[/b]: move there.
- [b]Triangle[/b]: attack there.
- [b]Six-point star[/b]: move or attack.
Hover (or select) a piece to see its whole pattern. A line ending in a hexagon is a slide: any distance, stopped by the first piece.

Each unit's card shows its 5 by 5 pattern. Forward is toward the opponent."""],

	["Controls", """- Tap a card or piece to select it.
- Tap a highlighted square to aim, then tap it again to confirm. On a computer, right click confirms at once.
- [b]Touch and hold[/b] any button or card to see what it does. On a computer, rest the pointer on it.
- Underlined words in card text explain themselves when tapped."""],
]
