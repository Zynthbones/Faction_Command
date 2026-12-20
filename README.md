# Card Board Game

A 2D card game played on a chess-like board. Built with Godot 4.8.

## Run it
1. Install Godot 4.8 from https://godotengine.org/download.
2. Open Godot, choose Import, and pick this folder's `project.godot`.
3. Press Play (F5).

Rules: see `docs/design.md`.

## Play (pass-and-play)
- Tap a card in your hand, then a green square to place or play it.
- Tap one of your units to see its pattern and its moves (blue) and attacks (red). Tap a highlighted square to act.
- Hand the device over when the "Pass to Player" screen appears.

## Tests
`godot --headless --path . -s res://tests/test_rules.gd`
