# Design doc

The single source of truth for the rules. Change this first, then the code.
Source: the original "Faction Command" rules doc. Card list and text: `scripts/rules/card_db.gd`.

## Board
- 7x7 grid. Columns A to G, rows 1 to 7. Player 1 sits on rows 1 and 2, Player 2 on rows 6 and 7.
- Resource spaces: B2, B6, F2, F6.

## Cards
- Three types: **unit** (moves and attacks; offense and defense), **building** (cannot move or attack; passive and/or active abilities), **action** (one-off effect, then discarded).
- Deck: 30 cards, up to 3 copies of any card.

## Movement patterns (from the hand drawings)
Each unit has a 5x5 pattern centred on itself. "Forward" is toward the opponent, so Player 2's patterns are flipped.
- Blue = move, red = attack, blue and red together = both.
- An O or X square is a jump: the unit goes straight there, ignoring pieces in between.
- An arrow is a slide: any distance in that direction, stopped by the first piece. A slide can attack that first piece if it is an enemy.

## Turn structure
(Updated 2026-12-20: there is no draw at the start of the turn.)
1. Take 1 action. Discard up to 2 cards from hand for 1 extra action each. Actions gained by discarding cannot be used to draw.
2. The turn ends when you are out of actions (or you press End turn).

An action can:
- move a unit
- attack with a unit
- draw a card, or two if you have a unit on a resource space. Then, if you control two resource spaces, pick a card from your discard pile and shuffle it into your deck
- play a card; after playing a unit, discard a card from your hand
- put the two bottom cards of your discard pile into your deck, then shuffle (only while you control 2+ resource spaces)

Board limits (2026-12-20): at most 5 played units and 3 played buildings per player on the board. Created units and buildings (bugs, warband warriors, canons from More Dakka, fire) do not count.
- **activate**: trigger every "Active" effect on all your units and buildings at once
- use one unit's or building's **ability** (each ability costs its own action)

Card wording: "Ability" = costs one action to use, one card at a time. "Active" = fires for every friendly card together when you spend an action to activate. "Passive" = always on or triggers by itself.

## Attacks
- Offense higher than the target's defense, or the target is already wounded: the target dies and goes to its owner's discard pile.
- Otherwise the target is wounded.
- After a kill, the attacker moves into the target's space. After a non-kill, it moves as close to the target as it can.
- Ability attacks say when the unit does not move.

## Playing units and buildings
- You need one of your units on a resource space. You place the card on an empty space next to that resource space (diagonals count).

## Setup
- Starting hand: 5. Each player places up to 3 unit or building cards from hand anywhere in their first two rows.

## Winning
- The opponent has no unit cards on the board (bug tokens do not count), or the opponent has to draw from an empty deck.

## Multiplayer
- Same-device pass-and-play (built) and online with join codes (built 2026-12-20, desktop). Crossplay not a priority yet.
- Online is player-hosted: Play online > Host a game shows a 7-character code; the other player types it under Join. The host's coin flip decides who goes first.
- Each player's hand, deck and archive stay on their own computer; the other computer only knows how many cards there are. Played, discarded and revealed cards become public as usual.
- Whoever must act (their turn, or their pending choice) runs the rules on their computer and sends the result. Draws and archive effects that trigger for the other player (Dark Altar, Graveyard) are done by that player's computer, right after the effect that caused them.
- For now codes only work on the same computer or home network, or over the internet with port 47317 forwarded to the host. A join-code server comes next.
- Cheating is not a priority (friends play). A modified game could lie about its own draws; a check can be added before ranked play.
- If the other player disconnects, the game ends with a message. There is no Restart online.

## Decks and menu
- Main menu: Play (pick a deck for each player) and Deck builder.
- Deck builder: pick cards from the pool (filter by type), add or remove copies, name and save. A deck must have exactly 30 cards, at most 3 copies of each, and at least one unit. Unfinished decks can still be saved; they just cannot be played.
- Built-in decks (cannot be edited or deleted; edit opens a copy): Vanguard, Skirmishers, Swarm. Units only until building and action effects exist.
- Player decks are saved on the device (user://decks.json).

## Built so far (milestone 1)
- Board, decks, hands, draw, setup, actions, discard-for-action, end turn.
- Movement and attacks for the 19 drawn units. Wounds, kills and winning.
- Playing units on resource spaces. Pass-and-play screen with placeholder visuals.
- Abilities, actives and passives for every unit and building are built. Action card effects are not built yet.

## Confirmed (2026-12-19)
- Cards go by their title only (no personal names). Flygal is renamed Aviator.
- Mercenary attacks further than it moves. Corrupted attacks backward (from behind the opponent). Cryptid has no offense and moves along the outer columns.

## Effects (built 2026-12-19): my readings, please correct
General
- Buildings have no defense: any attack destroys one unless an effect protects it. Buildings are never wounded.
- Abilities hit every piece in their area, friendly ones included, unless the card says "enemy" or "hostile".
- Created pieces (bugs, Siege Engineer's canon or ballista, new fires, Warband warriors) are tokens: they never go to the discard pile, do not count for winning, and do not count as being on a resource space. On the board they have a dotted border; cards have a solid one.
- An ability whose choices all disappear gives its action back. Cancel also gives it back before anything is picked.
- When an effect asks the other player (Corrupted rebirth), the prompt says which player decides. In pass-and-play that shows the card names in their hand to the person holding the device.

Units
- Mercenary Sky Charge: exactly 4 squares in a straight line, landing on an empty square. Love of the Game: a kill on a target 2 or fewer squares away leaves it in place; any kill while wounded heals it.
- Bulwark: defense becomes 1 until the start of your next turn.
- Imperator Forward March: you pick the units, then they step forward front-first, so a column can advance together.
- Demon Hellish Scream: hits the first piece in the chosen direction, friend or foe.
- Archivist Dark Magic and Canon Fire!: pick any square straight ahead in the same column.
- Corrupted Shadow Rebirth: offered when it would die and its owner has a card in hand; it comes back unwounded. The attacker still counts it as a kill.
- Gambler: drawing from an empty deck loses, like any draw.
- Mariner Making Waves: after any move it makes itself, you pick units next to the squares it moved through and each is pushed one square straight away (diagonally only if not next to the path in a straight line).
- Saint: heals only wounded friendly units within 2 squares.
- Hero: Save the Day and Sweeping Attack target enemy pieces only, up to 3 different ones. Moves exactly 2 squares in any direction (jumping); attacks in a line straight ahead, left and right.
- Machine Charge Gun: fires from wherever the Machine is when the shot goes off; if the Machine is gone, it fizzles.
- Aviator Bombing Run: lands on the last empty square before the board edge in the chosen direction.
- Hornet Feed the Swarm: the bug takes the killed target's square, so the Hornet stays where it was.
- Hermit Arcane Interest: waits for action cards to be built.
- Cursed: protects nothing from itself; units next to it that would be wounded die instead, and they cannot be healed. Cursed Step lists the 9 named squares that are empty.
- Anomaly: Shift swaps with any unit on the board, friend or foe.
- Bombardier: a "Shell an empty square" button switches its attacks to empty squares on its diagonals. Every unit next to the target square (straight, not diagonal) is hit at 3, friends included.
- Warrior: Warband triggers when played from hand, including at setup. Warriors never count as being on a resource space (also when next to a Camp).

Buildings
- Bricks and Roads: the step after moving next to it is optional and does not chain.
- Library: "Activate" puts the top card of your deck into your archive. Archivist doubles it. With a library type on the board (Library, Observatory, Archivist), archive cards are playable like hand cards.
- Camp: units next to a friendly Camp count as being on a resource space.
- Guild Hall: draws a card for now; "or play an action card" waits for action cards.
- Graveyard, Dark Altar, Farm, Observatory: as written. Temple asks for one wounded friendly unit each time you discard.
- Fire: only one Fire effect per Activate, however many fires you have.
- Stronghold: +1 defense to adjacent friendly units; ignores attacks of offense 1 or 2.
- Ammo Stockpile: +1 offense to friendly attacks made from within 1 square; its explosion is an attack at 3 on every adjacent piece.

## Assumptions (confirmed 2026-12-19)
1. Legend: blue = move, red = attack, both = both; O/X squares are jumps; arrows are slides blocked by pieces.
2. "Adjacent" includes diagonals when playing a card next to a resource space.
3. "As close as possible" after a non-kill (updated 2026-12-20): an attacker already adjacent to the target does not move. Otherwise it moves to the empty square nearest the target, choosing first from squares it passed through (line attacks), then squares it could attack, then squares it could move to. Ties go to the square nearest where it started.
4. There is an End turn button to give up leftover actions.
5. Setup allows 1 to 3 cards (the doc says "may play any 3"). Action cards cannot be placed in setup.
6. Replaced 2026-12-20: there is no start-of-turn draw at all.
7. Buildings have no defense in the doc, so how they are destroyed is open.

## Action cards (built 2026-12-20): my readings, please correct
- Playing an action card costs the action up front; cancelling before the last pick returns the card and the action.
- Swap rotates the picked units' positions. Transform replaces a unit with a same-type card from your hand.
- Arson places fire on the square nearest a destroyed building. Banish returns non-created units to their owner's hand.
- Shield lasts until the caster's next turn. Hermit triggers only on your own action cards.
- Guild Hall: when it triggers, choose to draw a card or play an action card free.

## Computer opponent (built 2026-12-20)
- Pick Human or AI for each player on the "Choose players and decks" screen. AI vs AI shows Pause/Resume and a speed button (Slow, Normal, Fast).
- The AI is basic: it tries every legal action one step ahead and picks the best-scoring board (material, threats, resource spaces, cards). It can see its own deck order, a small cheat to fix later.
- Balance runs: `godot --headless --path . -s res://tests/ai_match.gd -- 20 Vanguard Swarm` prints wins and average game length.

## Confirmed (2026-12-20)
- Buildings that say "Action -" (Canon, Ballista, Nest) are abilities.
- Buildings have no defense unless their text says otherwise.
- Only effects that say "may" can be skipped (Shadow Rebirth, Warband, Bricks and Roads, Dark Altar, Swap). "Up to" effects can stop early with Done. Making Waves must push at least one unit when any can be pushed.

## Readings for the 2026-12-20 update (please correct)
- "Cardinal direction" includes diagonals everywhere it appears: Sky Charge, Hellish Scream, Charge Gun, Bombing Run, Loose! and Slide.
- Making Waves pushes every adjacent unit it can, no choice.
- Drawing two: if your deck runs out after the first card, you just get one (you only lose when you cannot draw the first).
- Control two resource spaces: the bottom card of your discard pile is shuffled into your deck (no pick; confirmed). Avoid deck searches and picks for pace.
- Discard actions (confirmed): when you discard for actions, any non-draw action uses those up first, so your normal action stays free for drawing.
- Discard after playing a unit: skipped if your hand is empty. It counts as a discard for Temple, but not toward the 2-per-turn limit and gives no action.
- Broodlord: if no adjacent square is free, the ability cannot be used. Each adjacent bug must move or attack, one at a time, in board order.
- Dark Altar: now an Active, and can be skipped ("may").

## Open questions
- Balance pass after the basics are playable.
