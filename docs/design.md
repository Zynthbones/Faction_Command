# Design doc

The single source of truth for the rules. Change this first, then the code.
Source: the original "Faction Command" rules doc. Card list and text: `scripts/rules/card_db.gd`. Looks and art rules: `docs/visual-design.md`.

Cards go by their title only (no personal names). Flygal is renamed Aviator.

## Board
- 7x7 grid. Columns A to G, rows 1 to 7. Player 1 sits on rows 1 and 2, Player 2 on rows 6 and 7.
- Resource spaces: B2, B6, F2, F6.

## Cards
- Three types: **unit** (moves and attacks; offense and defense), **building** (cannot move or attack; passive and/or active abilities), **action** (one-off effect, then discarded).
- Deck: 30 cards, up to 3 copies of any card, at least one unit.
- Card wording: "Ability" costs one action to use, one card at a time. Buildings that say "Action -" (Canon, Ballista) are abilities too. Graveyard's Exhume is the one ability that costs no action. "Active" fires for every friendly card together when you spend an action to activate. "Passive" is always on or triggers by itself.
- Only effects that say "may" can be skipped (Shadow Rebirth, Warband, Bricks and Roads, Dark Altar, Swap, the Warrior's Active, Observatory's Active). "Up to" effects can stop early with Done.

## Movement patterns
Each unit has a 5x5 pattern centred on itself. "Forward" is toward the opponent, so Player 2's patterns are flipped.
- In the original drawings, blue = move, red = attack, both = both. On screen these are hexagons, triangles and six-point stars (see `docs/visual-design.md`).
- An O or X square is a jump: the unit goes straight there, ignoring pieces in between.
- An arrow is a slide: any distance in that direction, stopped by the first piece. A slide can attack that first piece if it is an enemy.

## Setup
- Who goes first is random (coin flip).
- Starting hand: 5. Each player places 1 to 3 unit or building cards from hand anywhere in their first two rows, **at least one of them a unit** (changed 2026-12-20). Action cards cannot be placed in setup.
- Players take turns placing one card at a time, the coin-flip winner first. Instead of placing, a player who has placed a unit may press Done; from then on the other player places alone. A player stops automatically after 3 (the third card must be a unit if none is placed yet). Play starts when both are done.
- **Mulligan** (added 2026-12-20): before placing their first card, a player may shuffle their hand into their deck and draw a new one. The first mulligan is free (5 cards); each later one draws one card fewer (4, 3, 2, 1). A mulligan does not end their setup turn.
- **Automatic mulligan**: an opening hand (or a mulligan) with no unit is reshuffled and redrawn at the same size, for free. Decks always hold at least one unit, so this ends.

## Turn structure
There is no draw at the start of the turn.
1. You get 1 action. You may also discard up to 2 cards from hand for 1 extra action each.
2. The turn ends when you are out of actions, or when you press End turn.

Actions gained by discarding cannot be used to draw. Any non-draw action uses those discard actions up first, so your normal action stays free for drawing.

An action can:
- **move** a unit
- **attack** with a unit
- **draw** a card, or two if you have a unit on a resource space. If your deck runs out after the first card, you just get one. Then, if you control two resource spaces, the bottom card of your discard pile is shuffled into your deck (no pick).
- **play** a card from hand. After playing a unit, discard a card from your hand (skipped if your hand is empty; this counts as a discard for Temple, but not toward the 2-per-turn limit, and gives no action).
- **recycle**: put the two bottom cards of your discard pile into your deck, then shuffle (only while you control 2 or more resource spaces)
- **activate**: trigger every "Active" effect on all your units and buildings at once. They fire one card at a time in board order; a piece moved by an earlier one fires from where it now is, and a piece killed by an earlier one does not fire.
- use one unit's or building's **ability** (each ability costs its own action)

## Playing units and buildings
- You need one of your units on a resource space. You place the card on an empty space next to that resource space (diagonals count).
- Board limits: at most 5 played units and 3 played buildings per player. Created pieces do not count.

## Attacks
- Offense higher than the target's defense, or the target is already wounded: the target dies and goes to its owner's discard pile.
- Otherwise the target is wounded.
- After a kill, the attacker moves into the target's space.
- After a non-kill, it moves as close to the target as it can. An attacker already adjacent to the target does not move. Otherwise it moves to the empty square nearest the target, choosing first from squares it passed through (line attacks), then squares it could attack, then squares it could move to. Ties go to the square nearest where it started.
- Ability attacks say when the unit does not move.
- Buildings have no defense unless their text says otherwise: any attack destroys one unless an effect protects it. Buildings are never wounded.

## Winning
- The opponent has no unit cards on the board (created pieces do not count), or the opponent has to draw from an empty deck (including through Gambler).

## General effect rules
- Abilities hit every piece in their area, friendly ones included, unless the card says "enemy" or "hostile".
- "Cardinal direction" includes diagonals everywhere it appears: Sky Charge, Hellish Scream, Charge Gun, Bombing Run, Loose! and Slide.
- Created pieces (bugs, Siege Engineer's canon or ballista, new fires, Warband warriors) are tokens: they never go to the discard pile, do not count for winning or board limits, and do not count as being on a resource space.
- An ability whose choices all disappear gives its action back. Cancel also gives it back before anything is picked.
- When an effect asks the other player (Corrupted rebirth), the prompt says which player decides. In pass-and-play that shows the card names in their hand to the person holding the device.
- Keep pace up: avoid deck searches and picks from piles.

## Card readings
Confirmed: Mercenary attacks further than it moves. Corrupted attacks backward (from behind the opponent). Hermit (formerly Cryptid) has no offense and moves along the outer columns.

The rest are readings of the card text that have not been confirmed yet. Correct any that are wrong.

Units
- Mercenary Sky Charge: exactly 4 squares in a straight line, landing on an empty square. Love of the Game: a kill on a target 2 or fewer squares away leaves it in place; any kill while wounded heals it.
- Bulwark: defense becomes 1 until the start of your next turn.
- Imperator Forward March: you pick the units, then they step forward front-first, so a column can advance together.
- Demon Hellish Scream: hits the first piece in the chosen direction, friend or foe.
- Archivist Dark Magic and Canon Fire!: pick any square straight ahead in the same column.
- Corrupted Shadow Rebirth: offered when it would die and its owner has a card in hand; it comes back unwounded. The attacker still counts it as a kill.
- Mariner Making Waves (confirmed): after any move it makes itself, every unit next to the squares it moved through is pushed one square straight away, if the square behind it is empty. No choice. A unit is pushed diagonally only if it is not next to the path in a straight line.
- Saint: heals only wounded friendly units within 2 squares.
- Hero: Save the Day and Sweeping Attack target enemy pieces only, up to 3 different ones. Moves exactly 2 squares in any direction (jumping); attacks in a line straight ahead, left and right.
- Machine Charge Gun: fires from wherever the Machine is when the shot goes off; if the Machine is gone, it fizzles.
- Aviator Bombing Run: lands on the last empty square before the board edge in the chosen direction.
- Hornet Feed the Swarm: the bug takes the killed target's square, so the Hornet stays where it was.
- Hermit Arcane Interest: triggers only on your own action cards.
- Cursed: protects nothing from itself; units next to it that would be wounded die instead, and they cannot be healed. Whenever you discard a card (including for an action, for playing a unit, or a wrong Gambler guess), you must kill one unit next to your Cursed, friend or foe, if there is one. Cursed Step lists the 9 named squares that are empty.
- Anomaly: Shift swaps with any unit on the board, friend or foe.
- Bombardier: a "Shell an empty square" button switches its attacks to empty squares on its diagonals. Every unit next to the target square (straight, not diagonal) is hit at 1, friends included.
- Broodlord: if no adjacent square is free, the ability cannot be used. Each adjacent bug must move or attack, one at a time, in board order.
- Warrior: Warband triggers when played from hand, including at setup. Warriors never count as being on a resource space (also when next to a Camp). Active: pick any warrior you control, created ones included; it moves or attacks. Once per activation, however many warriors you have.

Buildings
- Bricks and Roads: the step after moving next to it is optional and does not chain.
- Library: "Activate" puts the top card of your deck into your archive. Archivist doubles it. With a library type on the board (Library, Observatory, Archivist), archive cards are playable like hand cards.
- Camp: units next to a friendly Camp count as being on a resource space.
- Guild Hall: when it triggers, choose to draw a card or play an action card free.
- Dark Altar: its sacrifice is an Active, and can be skipped ("may").
- Temple: asks for one wounded friendly unit each time you discard.
- Nest: Spawning is an Active.
- Graveyard: discarding two archive cards to draw one is free, can be done any number of times on your turn while you have an action left, and does not need a library. Those count as discards (Temple, Cursed).
- Farm: created units count too (bugs, extra warriors), but not during setup.
- Observatory: its Active plays one action card from your archive free, and can be skipped ("may").
- Fire: only one Fire effect per Activate, however many fires you have.
- Stronghold: +1 defense to adjacent friendly units; ignores attacks of offense 1 or 2.
- Ammo Stockpile: +1 offense to friendly attacks made from within 1 square; its explosion is an attack at 3 on every adjacent piece.

Action cards
- Playing an action card costs the action up front; cancelling before the last pick returns the card and the action.
- Swap rotates the picked units' positions. Transform replaces a unit with a same-type card from your hand.
- Arson places fire on the square nearest a destroyed building. Banish returns non-created units to their owner's hand.
- Blast: the discard is part of the effect, so it needs another card in hand. Friendly pieces and buildings in the area are hit too.
- Shield covers up to 3 units or buildings, and lasts until the caster's next turn.

## Players, decks and menu
- Main menu: Play, Play online, How to play, Rulebook and Deck builder.
- Play opens "Choose players and decks": Human or AI, a deck and a neon accent for each player.
- Deck builder: pick cards from the pool (filter by type), add or remove copies, name and save. Unfinished decks can be saved but not played.
- Built-in decks (cannot be edited or deleted; edit opens a copy): Vanguard, Skirmishers, Swarm. Each has about 16 units, 6 buildings and 8 actions.
- Player decks are saved on the device (user://decks.json).

## Online play
- Same-device pass-and-play, and online with join codes (desktop). Crossplay is not a priority yet.
- Online is player-hosted: Play online > Host a game shows a 7-character code; the other player types it under Join. The host's coin flip decides who goes first.
- Each player's hand, deck and archive stay on their own computer; the other computer only knows how many cards there are. Played, discarded and revealed cards become public as usual.
- Whoever must act (their turn, or their pending choice) runs the rules on their computer and sends the result. Draws and archive effects that trigger for the other player (Dark Altar, Graveyard) are done by that player's computer, right after the effect that caused them.
- For now codes only work on the same computer or home network, or over the internet with port 47317 forwarded to the host. A join-code server comes next.
- Cheating is not a priority (friends play). A modified game could lie about its own draws; a check can be added before ranked play.
- If the other player disconnects, the game ends with a message. There is no Restart online.

## Computer opponent
- AI vs AI shows Pause/Resume and a speed button (Slow, Normal, Fast).
- The AI is basic: it tries every legal action one step ahead and picks the best-scoring board (material, threats, resource spaces, cards). It can see its own deck order, a small cheat to fix later.
- Balance runs: `godot --headless --path . -s res://tests/ai_match.gd -- 20 Vanguard Swarm` prints wins and average game length.
- Card balance: `tests/balance_run.gd -- <games> <seed> <out.jsonl>` plays random legal decks against each other; `python3 tests/balance_report.py <files>` ranks cards by win-rate impact per copy and shows how the AI used each one.

## Help for new players
- Tutorial ("How to play" on the main menu): a scripted 15-step first game on a fixed board. Black passes while you learn; only the highlighted spot can be tapped. It covers reading pieces, the pattern diagram (hexagon move, triangle attack, star both, lines for slides), moving, wounding then killing, discarding for an action, drawing 2 from a resource space, and playing a unit. Back shows earlier steps' text again (it does not undo moves, and nothing can be tapped while looking back); Next walks forward to the current step. After the last step the normal AI plays black.
- Tooltips: rest the pointer on (or touch and hold) any button, hand card, piece, highlighted square or resource space. Board tips explain offense and defense and say whether an attack would wound or kill. Underlined words in card text show their meaning when tapped.
- Rulebook: from the main menu and the Rules button in a game. Text lives in `scripts/ui/help_text.gd`; keep it in step with this doc.

## Settings
- Settings page on the main menu and the Settings button in a game. Saved on the device (`user://settings.cfg`).
- Animation speed: Slow, Normal (default), Fast or Off. Off shows every change at once. Animations never change the rules: the game records what happened (`GameState.fx`) and the screen plays it afterwards. Headless runs (tests, AI balance runs) skip them; the AI waits for them to finish before its next step.

## Built so far
- All rules above, including every unit, building and action card effect.
- Pass-and-play, AI opponent, deck builder, tutorial, tooltips and rulebook, online play with join codes, visual passes 1 and 2, action animations and a settings page (see `docs/visual-design.md`).

## Open questions
- Balance pass now that the basics are playable.
