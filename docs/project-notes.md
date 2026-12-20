# Project notes

Shared memory for any Claude, on any account or machine. Read this at the start of a session. When something lasting is decided or learned, update this file and push it to `main`, instead of relying on one account's Claude memory.

Rules live in `design.md`, looks in `visual-design.md`, commands in `../CLAUDE.md`. Do not repeat them here.

## Working with Jackson
- Jackson is the game's developer (GitHub: Zynthbones). Some sessions borrow Jackson's dad Eric's Claude account and Mac. Those stay Eric's: do not rename the account or save Jackson as its user. There, touch only this game.
- New to coding: keep answers brief, explain choices simply, and flag anything that looks off.
- Show a plan or mockup before a big visual change.
- Wants finished work merged to `main`.
- Change the doc first, then the code. State each rule once.

## Setup
- Godot 4.8, GDScript. Played on a Mac so far (Cmd+B).
- On Eric's Mac the synced copy is `~/Personal/Jackson/Faction Command/card-board-game`. Open that one in Godot. Anything in `old/` next to it is an outdated download.
- After adding a script with `class_name`, run `godot --headless --path . --import`.
- Targets: iOS landscape first, then Windows, Linux and Steam. Online play grows later.

## Art rules in short (details in `visual-design.md`)
- Neon for accents only. No curves. Halftone dots are the only shading.
- Cut-corner UI boxes. Most things get a distinct outline.
- Background: noise halftone with slow accent sweeps in opposite directions.
- Hand: octagon cards that pop out on hover. Borders: drop shadow with a drifting checker.
- Sword and shield badges show on hover.
- Reference pictures: `screens/`.

## Balance (as of 2026-12-20)
Tools: `tests/balance_run.gd`, `tests/balance_report.py`. Jackson edits balance in his "Faction Command" Google Doc, then Claude brings the changes into `design.md`, `card_db.gd` and the tests.
- **Pass 1 (in the game)**: Bombardier offense 3 to 1. Warrior gets an Active. Cursed kills a neighbour when its owner discards. Nest is an Active. Farm counts created units. Graveyard can trade 2 archive cards for a draw. Observatory gets an Active. Shield covers 3 units or buildings. New card: Blast.
- Jackson is not finished with unit balance.
- Before pass 1 (7,368 AI games, random decks): strongest were Bombardier, Demon, Ballista, Machine, Archivist, Mariner; weakest were Ammo Stockpile, Observatory, Shield, Graveyard, Nest, Warrior.
- After pass 1 (900 AI games, so rough, about 2 to 3.5 points either way): strongest Demon (+9 win-rate points per copy), Machine (+7), Siege Engineer (+7), Bombardier (+5). Weakest Ammo Stockpile, Bricks and Roads, Dark Altar, Camp, Temple. Observatory is now average. Nest, Graveyard and Warrior are still a little below average. The AI only looks one action ahead, so it undervalues setup cards.
- Other ranged fixes tested before pass 1, not used: reload helped most, range 3 did little. Their test-only switches are on the unmerged branch `ranged-options`.

## Online multiplayer plan
- Player-hosted, peer to peer: ENet plus netfox.noray, with join codes.
- Today it works on the same home network, or with port 47317 forwarded.
- Next step: a noray server, which needs a hosting account.
