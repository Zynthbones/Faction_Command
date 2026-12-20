# Faction Command

A card game where units fight on a chess-like board. Build a 30-card deck of units, buildings and actions, then play cards onto a 7x7 board and wipe out your opponent's units. Built with Godot 4.8 (GDScript), mobile first.

## Run it
1. Install Godot 4.8 from https://godotengine.org/download.
2. Open Godot, choose Import, and pick this folder's `project.godot`.
3. Press Play (F5, or Cmd+B on Mac).

## Play
- **New here?** Pick "How to play" on the main menu for a short tutorial. The Rules button (main menu or in a game) opens the rulebook, and holding the pointer or a finger on anything shows a tooltip.
- **Main menu**: Play, Play online, or Deck builder to make your own decks.
- **Play online**: one player picks Host a game and sends the code; the other types it under Join. For now this works on the same home network, or over the internet if port 47317 is forwarded to the host.
- **Choose players and decks**: pick Human or AI, a deck and a neon accent colour for each player. A coin flip decides who goes first.
- **Select and confirm**: tap (or left click) to select, then tap the same target again (or right click) to confirm.
- **Play a card**: select a card in your hand, then a grey hexagon on the board. You need a unit on a resource space (the raised tiles) to play cards next to it.
- **Move and attack**: select one of your units. Hexagons are moves, triangles are attacks, six-point stars are both. Hovering a piece shows its pattern.
- **Read a piece**: hover over a unit to see its offense (sword) and defense (shield) above it.
- **Setup**: players take turns placing 1 to 3 starting cards (at least one unit). Before your first card you may mulligan: the first is free, each later one draws 1 fewer. A hand with no unit is redrawn for free.
- **Pass-and-play**: the view flips to the player whose turn it is.

Full rules: [docs/design.md](docs/design.md). Look and art rules: [docs/visual-design.md](docs/visual-design.md).

## Checks
- Load check: `godot --headless --path . --quit` (no errors)
- Rules tests: `godot --headless --path . -s res://tests/test_rules.gd` (prints "all passed")
- AI balance run: `godot --headless --path . -s res://tests/ai_match.gd -- 20 Vanguard Swarm`
- Online sync test: `godot --headless --path . -s res://tests/test_online.gd` (prints "all passed")
