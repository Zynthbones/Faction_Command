# Faction Command

A card game like Magic: The Gathering, but units fight on a chess-like grid board (3D board, flat 2D cards and UI). Godot 4.8, GDScript.

## Who and how
- Start by reading `docs/project-notes.md`: shared memory across Claude accounts and machines. Save lasting decisions there, not only in Claude memory.
- Built by Jackson, mostly by vibe coding. Explain choices briefly and flag anything that looks off.
- Rules live in `docs/design.md`, looks in `docs/visual-design.md`. Change the doc first, then the code.

## Architecture
- `scripts/rules/`: pure game logic (state, moves, validation). No nodes, no drawing. It must run headless so pass-and-play, online play and a computer opponent can share it.
- `scenes/` and other `scripts/`: presentation and input only. They read state from the rules layer and send it player actions.
- Mobile first (iOS), then Windows, Linux and Steam. Touch input; mouse emulates touch. Mobile renderer.

## Checks
- Headless load check: `godot --headless --path . --quit` must print no errors.
- Rules tests: `godot --headless --path . -s res://tests/test_rules.gd` must print "all passed".
- Screenshot (needs xvfb): `xvfb-run godot --path . --rendering-method gl_compatibility --resolution 1920x1080 -s res://tests/screenshot.gd -- /tmp/shot.png`.
- Animation frames (needs xvfb): `xvfb-run godot --path . --rendering-method gl_compatibility --resolution 1920x1080 -s res://tests/screenshot_anims.gd -- /tmp/anims` saves slow-motion frames of each animation.
- Polish frames (needs xvfb): `xvfb-run godot --path . --rendering-method gl_compatibility --resolution 1920x1080 -s res://tests/screenshot_polish.gd -- /tmp/polish` saves attack icons over pieces, a tilted card, the win flash and screen, and the settings sliders.
- Online sync test (two half-blind copies, no network): `godot --headless --path . -s res://tests/test_online.gd -- [games]` must print "all passed".
- Online over real ENet: run `-s res://tests/net_smoke.gd -- host` in the background, then `-- join`; both print the same winner.
- Hand hover dead zone (needs xvfb, not --headless): `xvfb-run godot --path . --rendering-method gl_compatibility --resolution 1920x1080 -s res://tests/test_hand_hover.gd` must print "all passed".
- AI balance run: `godot --headless --path . -s res://tests/ai_match.gd -- <games> <deckA> <deckB>`.
- Card balance data: `godot --headless --path . -s res://tests/balance_run.gd -- <games> <seed> /tmp/run.jsonl` (random decks, about 1 s per game), then `python3 tests/balance_report.py /tmp/run*.jsonl`.
