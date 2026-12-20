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
From 7,368 AI games with random decks. Tools: `tests/balance_run.gd`, `tests/balance_report.py`.
- Strongest: Bombardier, Demon, Ballista, Machine, Archivist, Mariner.
- Weakest: Ammo Stockpile, Observatory, Shield, Graveyard, Nest, Warrior.
- Ranged fixes tested: reload helped most, range 3 did little. Bombardier's edge comes from offense 3 and not being exposed to a counterattack.
- Proposed, **not decided**: reload, softer splash, and a Bombardier change (offense 2, or skip its next attack).
- The test-only switches for these (range3, blocked, reload, soft) are on the unmerged branch `ranged-options`.
- Jackson is partway through a unit balance pass.

## Online multiplayer plan
- Player-hosted, peer to peer: ENet plus netfox.noray, with join codes.
- Today it works on the same home network, or with port 47317 forwarded.
- Next step: a noray server, which needs a hosting account.
