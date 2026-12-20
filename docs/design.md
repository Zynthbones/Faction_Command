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
1. Draw a card. If you cannot draw, you lose.
2. Take 1 action. Discard up to 2 cards from hand for 1 extra action each.
3. The turn ends when you are out of actions (or you press End turn).

An action can:
- move a unit
- attack with a unit
- draw a card
- play a card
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
- Same-device pass-and-play (built) and online (later). Crossplay not a priority yet.

## Decks and menu
- Main menu: Play (pick a deck for each player) and Deck builder.
- Deck builder: pick cards from the pool (filter by type), add or remove copies, name and save. A deck must have exactly 30 cards, at most 3 copies of each, and at least one unit. Unfinished decks can still be saved; they just cannot be played.
- Built-in decks (cannot be edited or deleted; edit opens a copy): Vanguard, Skirmishers, Swarm. Units only until building and action effects exist.
- Player decks are saved on the device (user://decks.json).

## Built so far (milestone 1)
- Board, decks, hands, draw, setup, actions, discard-for-action, end turn.
- Movement and attacks for the 19 drawn units. Wounds, kills and winning.
- Playing units on resource spaces. Pass-and-play screen with placeholder visuals.
- Test decks are random units only. Abilities, buildings and action effects are not built yet.

## Confirmed (2026-12-19)
- Cards go by their title only (no personal names). Flygal is renamed Aviator.
- Mercenary attacks further than it moves. Corrupted attacks backward (from behind the opponent). Cryptid has no offense and moves along the outer columns.

## Assumptions made (please confirm or correct)
1. Legend: blue = move, red = attack, both = both; O/X squares are jumps; arrows are slides blocked by pieces.
2. "Adjacent" includes diagonals when playing a card next to a resource space.
3. "As close as possible" after a non-kill: the nearest empty square to the target, preferring the one nearest where the attacker started. Any square counts, even ones it could not normally reach.
4. There is an End turn button to give up leftover actions.
5. Setup allows 1 to 3 cards (the doc says "may play any 3"). Action cards cannot be placed in setup.
6. The first player also draws on turn 1.
7. Buildings have no defense in the doc, so how they are destroyed is open.

## Open questions
- Some buildings say "Action -" (Canon, Ballista, Nest). Read as "Ability -" unless told otherwise.
- The Hero has no movement drawing. Four more units in the old doc have only placeholder names and no stats or text.
- Do buildings have defense or hit points?
- Balance pass after the basics are playable.
