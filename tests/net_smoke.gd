extends SceneTree
## Two real game processes talking over ENet on this computer, each with an AI player.
## Run both (the host first):
##   godot --headless --path . -s res://tests/net_smoke.gd -- host
##   godot --headless --path . -s res://tests/net_smoke.gd -- join
## Each prints "net smoke: P1 wins" (or P2) when the game ends, the same on both sides.

var game := GameState.new()
var seat := 0
var frames := 0
var role := ""

func _init() -> void:
	role = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "host"
	var mp := get_multiplayer() as SceneMultiplayer
	mp.peer_packet.connect(_on_packet)
	if role == "host":
		var code := Net.host(self)
		print("hosting, code for 127.0.0.1: ", Net.code_for("127.0.0.1"), " (LAN code ", code, ")")
		mp.peer_connected.connect(func(_id): print("guest connected"))
	else:
		var err := Net.join(self, Net.code_for("127.0.0.1"))
		if err != "":
			print(err)
			quit(1)
		mp.connected_to_server.connect(func(): Net.send(self, {"t": "hello", "protocol": Net.PROTOCOL, "deck_size": 30}))


func _process(_delta: float) -> bool:
	frames += 1
	if frames > 60 * 600:
		print("net smoke: timed out")
		quit(1)
	if game.local_player < 0 or game.phase == GameState.Phase.OVER:
		return false
	if game.controller() != seat:
		return false
	var cmd := AI.next_command(game, seat)
	if cmd.is_empty() or not game.submit(cmd):
		if game.phase == GameState.Phase.PLAY and game.pending.is_empty():
			game.submit({"t": "end"})
		elif game.phase == GameState.Phase.SETUP and game.pending.is_empty():
			game.submit({"t": "setup_done"})
		else:
			game.submit({"t": "skip"})
	Net.send(self, {"t": "snap", "s": game.snapshot()})
	_check_over()
	return false


func _on_packet(_id: int, bytes: PackedByteArray) -> void:
	var msg := Net.decode(bytes)
	match msg.get("t", ""):
		"hello":
			var first := 0
			Net.send(self, {"t": "start", "first": first, "deck_size": 30})
			_start(0, first)
		"start":
			_start(1, int(msg.first))
		"snap":
			if game.apply_snapshot(msg.s) and game.resume():
				Net.send(self, {"t": "snap", "s": game.snapshot()})
			_check_over()


func _start(s: int, first: int) -> void:
	seat = s
	var decks := DeckStore.all_decks()
	game.new_online_game(seat, decks[seat % decks.size()].cards, 30, first)
	print("game started as P%d" % (seat + 1))


func _check_over() -> void:
	if game.phase == GameState.Phase.OVER:
		print("net smoke: P%d wins on turn %d" % [game.winner + 1, game.turn_number])
		# Give the last packet time to leave before quitting.
		create_timer(1.0).timeout.connect(func(): quit(0))
