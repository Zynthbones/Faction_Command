class_name Board3D
extends SubViewportContainer
## The 3D board: raised tiles, origami pieces, and flat highlight icons.
## Same job as the old 2D BoardView: main.gd fills in the highlight lists and calls refresh().
## Left click / tap reports cell_tapped; right click reports cell_confirmed.

signal cell_tapped(cell: Vector2i)
signal cell_confirmed(cell: Vector2i)
## The game's last kill is about to play: where on screen, and seconds from now.
signal winning_kill(screen_pos: Vector2, delay: float)

const TILE_LIGHT := Color(0.93, 0.92, 0.9)
const TILE_GREY := Color(0.78, 0.78, 0.78)
const RESOURCE_H := 0.09
const PIECE_SCALE := 1.3     # how far resource tiles stand above the others
const BOARD_SHADER := preload("res://shaders/board.gdshader")
const LIGHT_SPEED := 0.6     # degrees per second the light orbits (a full turn in 10 minutes)
const LIGHT_NUDGE := 8.0     # extra degrees at each turn end
const LIGHT_PITCH := -40.0
const TILT_YAW := 4.0        # degrees the view turns toward the cursor at the board's edge
const TILT_PITCH := 3.0
const BADGE_OUTLINE := 0.035  # black outline around the sword and shield badges
# Draw order for overlay marks that skip depth testing (higher draws on top).
const PRIO_LINE_UNDER := 0
const PRIO_LINE := 1
const PRIO_FILL := 2
const PRIO_RING := 3
const PRIO_BADGE := 5

var game: GameState
var viewer := 0                   # whose side the camera sits on
var selected := Vector2i(-1, -1)
var armed := Vector2i(-1, -1)     # target picked once, waiting for confirm
var moves: Array = []
var attacks: Array = []
var places: Array = []
var choices: Array = []
var picked: Array = []
var source := Vector2i(-1, -1)
var acting := 0                   # whose accent colours the highlights

var _vp: SubViewport
var _cam: Camera3D
var _marks: Node3D
var _hover_marks: Node3D
var _stats: Node3D
var _pieces := {}                 # piece id -> {"node", "card", "wounded"}
var _hover := Vector2i(-1, -1)
var _font: Font = preload("res://fonts/Outfit.ttf")
var _light: DirectionalLight3D
var _light_yaw := 35.0
var _light_extra := 0.0           # tweened up by LIGHT_NUDGE at each turn end
var _last_turn := -1
var _tilt := Vector2.ZERO         # -1..1, eased toward _tilt_target
var _tilt_target := Vector2.ZERO
var _jolt_off := Vector3.ZERO     # camera kick on kills (Settings: Screen shake)
var _jolt_left := 0.0             # seconds of the kick still to play
var _jolt_amp := 0.0
var _quiver: Array = []           # piece nodes quivering: threatened by the hovered or selected piece
var _quiver_t := 0.0
var _quiver_src := Vector2i(-1, -1)
var _last_selected := Vector2i(-1, -1)
const QUIVER_TIME := 0.45         # seconds the threat quiver takes to fade out
const QUIVER_AMP := 0.014

# Animations (see _plan_fx). Times are seconds before Settings' speed is applied.
const T_FLY := 0.26       # card from hand to board
const T_FOLD := 0.3       # polygon ball resolving into a piece
const T_SLIDE := 0.24     # attacker sliding in
const T_STRIKE := 0.16    # projectile flight
const T_SHAKE := 0.2      # wounded shake
const T_SHATTER := 0.4
const T_TUCK := 0.42      # piece folding back to a card and tucking under the board
var cards: FxCards        # 2D card flights (hand, draw, discard); set by main.gd
var _fx_seen := 0
var _synced_once := false
var _move_delay := {}     # piece id -> seconds to wait before sliding
var _fold_delay := {}
var _shake_delay := {}
var _death := {}          # piece id -> [style, delay]
var _death_default := 0.0
var _busy_until := 0      # Time.get_ticks_msec() when the current animations end


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.handle_input_locally = false
	add_child(_vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	_vp.transparent_bg = true      # the moving Backdrop shows through around the board
	# No ambient light: the board shader uses the light only to find shadows.
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.BLACK
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_vp.add_child(env)
	_light = DirectionalLight3D.new()
	_light.shadow_enabled = true
	_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_light.directional_shadow_max_distance = 22.0
	_light.shadow_blur = 0.0
	_vp.add_child(_light)
	_aim_light()
	_cam = Camera3D.new()
	_cam.fov = 36.0
	_vp.add_child(_cam)
	_build_board()
	_marks = Node3D.new()
	_vp.add_child(_marks)
	_hover_marks = Node3D.new()
	_vp.add_child(_hover_marks)
	_stats = Node3D.new()
	_vp.add_child(_stats)
	_place_camera()


# ---------------------------------------------------------------- coordinates

static func cell_pos(c: Vector2i) -> Vector3:
	return Vector3(c.x - 3, 0.0, 3 - c.y)


func top_y(c: Vector2i) -> float:
	return RESOURCE_H if GameState.RESOURCE_SPACES.has(c) else 0.0


func _place_camera() -> void:
	var s := 1.0 if viewer == 0 else -1.0
	var target := Vector3(0, 0, 0.55 * s)
	var offset := Vector3(0, 10.2, 7.4 * s) - target
	# Tilt toward the cursor: turn around the board's vertical axis, then tip up or down.
	offset = offset.rotated(Vector3.UP, deg_to_rad(-_tilt.x * TILT_YAW * s))
	var right := offset.cross(Vector3.UP).normalized()
	offset = offset.rotated(right, deg_to_rad(_tilt.y * TILT_PITCH))
	_cam.position = target + offset + _jolt_off
	_cam.look_at(target + _jolt_off, Vector3.UP)


func _process(delta: float) -> void:
	if _cam == null:
		return
	_light_yaw = fmod(_light_yaw + LIGHT_SPEED * delta, 360.0)
	_aim_light()
	var before := _tilt
	_tilt = _tilt.lerp(_tilt_target, 1.0 - exp(-3.0 * delta))
	var moved := before.distance_squared_to(_tilt) > 0.0000001
	if _jolt_left > 0.0 or _jolt_off != Vector3.ZERO:
		_jolt_left = maxf(0.0, _jolt_left - delta)
		var a := _jolt_amp * (_jolt_left / 0.3)
		_jolt_off = Vector3(randf_range(-a, a), randf_range(-a, a) * 0.5, randf_range(-a, a)) if _jolt_left > 0.0 else Vector3.ZERO
		moved = true
	if moved:
		_place_camera()
	_run_quiver(delta)


## A short camera kick after delay seconds (scaled by Settings' screen shake).
func _jolt(delay: float, amp: float) -> void:
	var s := Settings.shake_scale()
	if s <= 0.0:
		return
	get_tree().create_timer(maxf(delay, 0.0)).timeout.connect(func():
		_jolt_amp = maxf(amp * s, _jolt_amp if _jolt_left > 0.0 else 0.0)
		_jolt_left = 0.3)


## Threat quiver: a short tremble on every piece the hovered or newly selected one could hurt,
## fading out over QUIVER_TIME. Moves the model's parts (see _set_quiver), so slides stay exact.
func _run_quiver(delta: float) -> void:
	if _quiver.is_empty():
		return
	_quiver_t += delta
	var fade := 1.0 - _quiver_t / QUIVER_TIME
	if fade <= 0.0:
		_stop_quiver()
		return
	var amp := QUIVER_AMP * Settings.shake * fade
	var right := _cam.global_transform.basis.x
	# Snap between a few offsets (no smooth curve) so it reads as a nervous tremble.
	var phase := int(_quiver_t * 28.0)
	var off := right * amp * (1.0 if phase % 2 == 0 else -1.0) * (0.6 if phase % 4 >= 2 else 1.0)
	for node in _quiver:
		if is_instance_valid(node):
			_set_quiver(off, node)


## Moves the model's parts, not the piece node, so slides and shakes on the node stay exact.
func _set_quiver(v: Vector3, node: Node3D) -> void:
	var local := node.global_transform.basis.inverse() * v if v != Vector3.ZERO else Vector3.ZERO
	var prev: Vector3 = node.get_meta("quiver", Vector3.ZERO)
	for ch in node.get_children():
		if ch is Node3D:
			ch.position += local - prev
	node.set_meta("quiver", local)


## Starts the quiver for the pieces src threatens. Hovering or selecting the same piece again
## does not restart it; a different piece (or none) does.
func _quiver_from(src: Vector2i) -> void:
	if src == _quiver_src:
		return
	_quiver_src = src
	_stop_quiver()
	if game == null or not GameState.in_bounds(src) or not game.board.has(src) or game.phase == GameState.Phase.OVER:
		return
	_quiver_t = 0.0
	for c in game.threats_from(src):
		for id in _pieces:
			if _pieces[id].cell == c:
				_quiver.append(_pieces[id].node)


func _stop_quiver() -> void:
	for node in _quiver:
		if is_instance_valid(node):
			_set_quiver(Vector3.ZERO, node)
	_quiver = []


## The light only steers the shadows. It orbits slowly and swings a few degrees more at each turn end.
func _aim_light() -> void:
	_light.rotation_degrees = Vector3(LIGHT_PITCH, _light_yaw + _light_extra, 0)
	# Piece shading follows the same light (basis.z points back toward the light).
	RenderingServer.global_shader_parameter_set("piece_light_dir", _light.transform.basis.z)


func _nudge_light() -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "_light_extra", _light_extra + LIGHT_NUDGE, 1.4)


func cell_at(screen: Vector2) -> Vector2i:
	var from := _cam.project_ray_origin(screen)
	var dir := _cam.project_ray_normal(screen)
	if absf(dir.y) < 0.0001:
		return Vector2i(-1, -1)
	var t := (0.05 - from.y) / dir.y
	var p := from + dir * t
	return Vector2i(roundi(p.x + 3), roundi(3 - p.z))


# ---------------------------------------------------------------- input

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_aim_tilt(event.position)
		var c := cell_at(event.position)
		if not GameState.in_bounds(c):
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			cell_tapped.emit(c)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cell_confirmed.emit(c)
	elif event is InputEventMouseMotion:
		_aim_tilt(event.position)
		var c := cell_at(event.position)
		if c != _hover:
			_hover = c
			_draw_hover()


## Cursor (or last tap) position as -1..1 from the board's centre.
func _aim_tilt(pos: Vector2) -> void:
	if size.x > 0 and size.y > 0:
		_tilt_target = ((pos / size) - Vector2(0.5, 0.5)) * 2.0
		_tilt_target = _tilt_target.clamp(Vector2(-1, -1), Vector2(1, 1))


# ---------------------------------------------------------------- board

func _build_board() -> void:
	var under := MeshInstance3D.new()
	under.mesh = PieceModels.box(Vector3(7.3, 0.3, 7.3))
	under.position = Vector3(0, -0.22, 0)
	under.material_override = _flat(Color(0.06, 0.06, 0.06))
	_vp.add_child(under)
	for y in GameState.SIZE:
		for x in GameState.SIZE:
			var c := Vector2i(x, y)
			var col := TILE_LIGHT if (x + y) % 2 == 1 else TILE_GREY
			var t := MeshInstance3D.new()
			var res := GameState.RESOURCE_SPACES.has(c)
			var h := 0.14 + (RESOURCE_H if res else 0.0)
			t.mesh = PieceModels.box(Vector3(0.9 if res else 1.0, h, 0.9 if res else 1.0))
			t.position = cell_pos(c) + Vector3(0, top_y(c) - h / 2.0, 0)
			var m := ShaderMaterial.new()
			m.shader = BOARD_SHADER
			m.set_shader_parameter("base_color", col)
			if res:
				m.next_pass = PieceModels.outline_material(Color.BLACK, false, 0.03)
			t.material_override = m
			_vp.add_child(t)


func _flat(col: Color, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# ---------------------------------------------------------------- refresh

func refresh() -> void:
	if _vp == null or game == null:
		return
	_plan_fx()
	_sync_pieces()
	if game.turn_number != _last_turn:
		if _last_turn >= 0:
			_nudge_light()
		_last_turn = game.turn_number
	for ch in _marks.get_children():
		ch.queue_free()
	var accent := Session.accent(acting)
	for c in places:
		_mark(_marks, c, _poly(6, 0.34), Color(0.5, 0.5, 0.5), 0.55)
	var both := []
	for c in moves:
		if attacks.has(c):
			both.append(c)
	for c in moves:
		if not both.has(c):
			_mark(_marks, c, _poly(6, 0.32), _team(acting), 0.55, 0.0, _team(1 - acting))
	for c in attacks:
		if not both.has(c):
			_attack_mark(c, _poly(3, 0.36), _poly(3, 0.3))
	for c in both:
		_attack_mark(c, _star(6, 0.38, 0.2), _star(6, 0.3, 0.16))
	for c in choices:
		_mark(_marks, c, _poly(6, 0.34), accent, 0.4)
	for i in picked.size():
		_mark(_marks, picked[i], _star(6, 0.4, 0.22), accent, 0.85)
		_label(_marks, cell_pos(picked[i]) + Vector3(0, top_y(picked[i]) + 0.9, 0), str(i + 1), 64)
	if GameState.in_bounds(source):
		_mark(_marks, source, _poly(4, 0.66, PI / 4), accent, 0.0)
	if GameState.in_bounds(selected):
		_mark(_marks, selected, _poly(4, 0.66, PI / 4), accent, 0.0)
	if GameState.in_bounds(armed):
		var shape: PackedVector2Array = _poly(6, 0.4)
		if attacks.has(armed) and not moves.has(armed):
			shape = _poly(3, 0.44)
		if game.board.has(armed):
			_flat_icon(_marks, _over_piece(armed), _poly(3, 0.36) if shape.size() == 3 else _poly(6, 0.34), accent, 0.9, 0.045, Color(0, 0, 0, 0), true)
		else:
			_mark(_marks, armed, shape, accent, 0.9, 0.02)
	_draw_stats()
	if selected != _last_selected:
		_last_selected = selected
		_quiver_src = Vector2i(-2, -2)    # a new selection replays the threat quiver
	_draw_hover()


## An attack icon. On a square with a piece it floats at the piece's middle and draws over
## it, so the piece never hides it; on an empty square (Bombardier shelling) it lies flat.
func _attack_mark(c: Vector2i, flat: PackedVector2Array, raised: PackedVector2Array) -> void:
	if game.board.has(c):
		_flat_icon(_marks, _over_piece(c), raised, _team(acting), 0.75, 0.04, _team(1 - acting), true)
	else:
		_mark(_marks, c, flat, _team(acting), 0.55, 0.0, _team(1 - acting))


## A point at a piece's middle height, for icons drawn over it.
func _over_piece(c: Vector2i) -> Vector3:
	return cell_pos(c) + Vector3(0, top_y(c) + 0.55, 0)


## Pieces keep their node between refreshes so moves can slide.
func _sync_pieces() -> void:
	var k := Settings.anim_scale()
	var seen := {}
	for c in game.board:
		var p: Dictionary = game.board[c]
		seen[p.id] = true
		var entry: Dictionary = _pieces.get(p.id, {})
		if entry.is_empty() or entry.card != p.card:
			if not entry.is_empty():
				entry.node.queue_free()
			var node := PieceModels.build(p.card, p.owner, Session.accent(p.owner), p.get("token", false))
			node.scale = Vector3.ONE * PIECE_SCALE
			node.set_meta("owner", p.owner)
			_vp.add_child(node)
			entry = {"node": node, "card": p.card, "cell": c}
			_pieces[p.id] = entry
			PieceModels.set_wounded(node, p.wounded)
			node.position = _piece_pos(c, p)
			node.rotation_degrees = _piece_rot(p)
			if k > 0.0:
				_fold_in(node, p.owner, _fold_delay.get(p.id, 0.0), k)
		else:
			if entry.get("wounded", false) != p.wounded:
				if p.wounded and k > 0.0:
					_shake(entry.node, _shake_delay.get(p.id, 0.0), k, true)
				else:
					PieceModels.set_wounded(entry.node, p.wounded)
			elif _shake_delay.has(p.id) and k > 0.0:
				_shake(entry.node, _shake_delay[p.id], k, false)   # hit but not hurt
			if entry.cell != c:
				var node: Node3D = entry.node
				var wait: float = _move_delay.get(p.id, 0.0)
				var dur := maxf(T_SLIDE * k, 0.01) if k > 0.0 else 0.0
				if dur == 0.0:
					node.position = _piece_pos(c, p)
					node.rotation_degrees = _piece_rot(p)
				else:
					var tw := node.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
					tw.tween_property(node, "position", _piece_pos(c, p), dur).set_delay(wait)
					tw.tween_property(node, "rotation_degrees", _piece_rot(p), dur).set_delay(wait)
		entry.cell = c
		entry.wounded = p.wounded
	for id in _pieces.keys():
		if not seen.has(id):
			var node: Node3D = _pieces[id].node
			var cell: Vector2i = _pieces[id].cell
			_pieces.erase(id)
			if k <= 0.0:
				node.queue_free()
				continue
			var d: Array = _death.get(id, ["tuck", _death_default])
			if d[0] == "shatter":
				_shatter(node, d[1], k)
			else:
				_tuck(node, cell, d[1], k)
	_synced_once = true


# ---------------------------------------------------------------- animations

## Seconds until the current animations finish (the AI waits for them).
func busy_left() -> float:
	return maxf(0.0, (_busy_until - Time.get_ticks_msec()) / 1000.0)


## Reads the game's new events and works out when each piece should animate, in order.
func _plan_fx() -> void:
	_move_delay.clear()
	_fold_delay.clear()
	_shake_delay.clear()
	_death.clear()
	_death_default = 0.0
	if game.fx.size() < _fx_seen:
		_fx_seen = 0      # a new game
	var events: Array = game.fx.slice(_fx_seen)
	_fx_seen = game.fx.size()
	var k := Settings.anim_scale()
	# Nothing to play when animations are off, on the first look at a game, or after a long gap.
	if k <= 0.0 or not _synced_once or events.size() > 40:
		return
	# The game's last kill gets its own sound, flash and a harder jolt.
	var win_hit := -1
	if game.phase == GameState.Phase.OVER:
		for i in events.size():
			if events[i].k == "hit" and events[i].res == "killed":
				win_hit = i
	var t := 0.0
	var step := 0          # rising note per step of the chain
	for i in events.size():
		var e: Dictionary = events[i]
		var t0 := t
		match e.k:
			"play":
				var arrive := t
				if cards:
					cards.fly_play(e.p, e.card, screen_of(cell_pos(e.at) + Vector3(0, top_y(e.at) + 0.3, 0)), t, T_FLY * k)
					arrive = t + T_FLY * k
				_fold_delay[e.id] = arrive
				t = arrive + T_FOLD * k * 0.5
			"play_action":
				if cards:
					cards.fly_action(e.p, e.card, screen_of(Vector3(0, 0.6, 0)), t, T_FLY * k * 1.5)
				t += T_FLY * k * 1.2
			"hit":
				var from: Vector2i = e.from
				var shooter: bool = GameState.in_bounds(from) and from != e.at
				if e.res == "killed":
					if e.by >= 0 and not _move_delay.has(e.by):
						_move_delay[e.by] = t
					var moving := false
					for c in game.board:
						if game.board[c].id == e.by and c == e.at:
							moving = true     # it slides into the square
					if not moving and shooter:
						_strike(from, e.at, t, k)
						t += T_STRIKE * k
					_death[e.id] = ["shatter", t + (T_SLIDE * k * 0.6 if moving else 0.0)]
					t += (T_SLIDE * k if moving else T_SHATTER * k * 0.4)
				else:
					if shooter:
						_strike(from, e.at, t, k)
						t += T_STRIKE * k
					_shake_delay[e.id] = t
					t += T_SHAKE * k * 0.6
					if e.by >= 0 and not _move_delay.has(e.by):
						_move_delay[e.by] = t
			"draw":
				if cards:
					cards.draw_card(e.p, t, T_TUCK * k)
				t += 0.08 * k
			"discard":
				if cards:
					cards.discard_card(e.p, e.card, t, T_TUCK * k)
				t += 0.08 * k
		# Sound: one note per step, a step higher each time; kills add a thump and a jolt.
		var at := t0
		if e.k == "hit" and _death.has(e.id):
			at = _death[e.id][1]
		elif e.k == "hit" and _shake_delay.has(e.id):
			at = _shake_delay[e.id]
		elif e.k == "play" and _fold_delay.has(e.id):
			at = _fold_delay[e.id]
		if i == win_hit:
			Sfx.play_win(at)
			_jolt(at, 0.16)
			winning_kill.emit(screen_of(cell_pos(e.at) + Vector3(0, top_y(e.at) + 0.4, 0)), at)
		else:
			Sfx.play_note(step, at)
			if e.k == "hit" and e.res == "killed":
				Sfx.play_thump(at)
				_jolt(at, 0.07)
		step += 1
	_death_default = t
	_busy_until = Time.get_ticks_msec() + int((t + 0.35 * k) * 1000.0)


## A point in the 3D world as a position on screen (canvas coordinates).
func screen_of(world: Vector3) -> Vector2:
	if _cam == null or _vp.size.x == 0:
		return get_global_rect().get_center()
	var p := _cam.unproject_position(world)
	p *= size / Vector2(_vp.size)
	return get_global_transform() * p


## Where a player's cards go under the board: [a point under the board, a point just past its edge].
func under_board_path(player: int) -> Array:
	var zs := 1.0 if player == 0 else -1.0
	return [screen_of(Vector3(0, -0.5, zs * 1.2)), screen_of(Vector3(0, -0.2, zs * 4.4))]


func _body_mat(owner: int) -> ShaderMaterial:
	var body := PieceModels.WHITE_BODY if owner == 0 else PieceModels.BLACK_BODY
	var mat := PieceModels.material(body, Session.accent(owner), 3)
	mat.next_pass = PieceModels.outline_material(Color.BLACK if owner == 0 else Color.WHITE, false, 0.012)
	return mat


## Card-to-piece "fold": a ball of shifting polygons that shrinks and resolves into the piece.
func _fold_in(node: Node3D, owner: int, delay: float, k: float) -> void:
	node.scale = Vector3.ONE * 0.01
	var tw := node.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(delay + T_FOLD * k * 0.55)
	tw.tween_property(node, "scale", Vector3.ONE * PIECE_SCALE, T_FOLD * k * 0.6)
	var cloud := Node3D.new()
	cloud.position = node.position + Vector3(0, 0.35, 0)
	cloud.visible = false
	_vp.add_child(cloud)
	var mat := _body_mat(owner)
	for i in 14:
		var shard := MeshInstance3D.new()
		shard.mesh = PieceModels.frustum(3, 0.13, 0.0, 0.1)
		shard.material_override = mat
		var dir := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		shard.position = dir * 0.2
		shard.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		cloud.add_child(shard)
		# Each facet shifts in and out while the ball turns.
		var st := shard.create_tween().set_parallel(true)
		st.tween_property(shard, "position", dir * 0.32, T_FOLD * k * 0.5).set_delay(delay).set_trans(Tween.TRANS_SINE)
		st.tween_property(shard, "rotation", shard.rotation + Vector3(randf_range(-3, 3), randf_range(-3, 3), 0), T_FOLD * k).set_delay(delay)
	var ct := cloud.create_tween()
	ct.tween_interval(delay)
	ct.tween_callback(func(): cloud.visible = true)
	ct.set_parallel(true)
	ct.tween_property(cloud, "rotation", Vector3(1.6, 3.2, 0.8), T_FOLD * k)
	ct.tween_property(cloud, "scale", Vector3.ONE * 0.05, T_FOLD * k).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	ct.chain().tween_callback(cloud.queue_free)


## A strike: a sharp accent-edged dart flies from the attacker to the target.
func _strike(from: Vector2i, to: Vector2i, delay: float, k: float) -> void:
	var a := cell_pos(from) + Vector3(0, top_y(from) + 0.45, 0)
	var b := cell_pos(to) + Vector3(0, top_y(to) + 0.45, 0)
	var owner: int = game.board.get(from, {}).get("owner", game.current)
	var dart := MeshInstance3D.new()
	dart.mesh = PieceModels.frustum(3, 0.07, 0.0, 0.42)
	dart.material_override = _flat(Session.accent(owner))
	dart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dart.visible = false
	_vp.add_child(dart)
	dart.position = a
	# Point the dart's tip (+y) along the flight.
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	dart.basis = Basis(side.normalized(), dir, side.normalized().cross(dir) * -1.0).orthonormalized()
	var tw := dart.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func(): dart.visible = true)
	tw.tween_property(dart, "position", b, maxf(T_STRIKE * k, 0.02)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(dart, "scale", Vector3(2.2, 0.1, 2.2), 0.06 * k)
	tw.tween_callback(dart.queue_free)


## Wounded (or hit but unhurt): a quick side-to-side shake; cracks appear on the first jolt.
func _shake(node: Node3D, delay: float, k: float, wound: bool) -> void:
	var tw := node.create_tween()
	tw.tween_interval(delay)
	if wound:
		tw.tween_callback(PieceModels.set_wounded.bind(node, true))
	var cam_right := _cam.global_transform.basis.x
	var base := Vector3.ZERO
	var amp := (0.09 if wound else 0.05) * Settings.shake
	var step := T_SHAKE * k / 5.0
	for i in 4:
		var off := cam_right * amp * (1.0 if i % 2 == 0 else -1.0) * (1.0 - i * 0.2)
		tw.tween_method(_set_shake.bind(node), base, off, step)
		base = off
	tw.tween_method(_set_shake.bind(node), base, Vector3.ZERO, step)


func _set_shake(v: Vector3, node: Node3D) -> void:
	var prev: Vector3 = node.get_meta("shake", Vector3.ZERO)
	node.position += v - prev
	node.set_meta("shake", v)


## Killed by an attack: the piece bursts into polygon shards.
func _shatter(node: Node3D, delay: float, k: float) -> void:
	var owner: int = node.get_meta("owner", 0)
	var at := node.position + Vector3(0, 0.3, 0)
	var holder := Node3D.new()
	holder.position = at
	holder.visible = false
	_vp.add_child(holder)
	var mat := _body_mat(owner)
	for i in 16:
		var shard := MeshInstance3D.new()
		shard.mesh = PieceModels.frustum(3, randf_range(0.06, 0.13), 0.0, 0.05)
		shard.material_override = mat
		shard.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		holder.add_child(shard)
		var dir := Vector3(randf_range(-1, 1), randf_range(0.1, 1.2), randf_range(-1, 1)).normalized()
		var st := shard.create_tween().set_parallel(true)
		var dur := T_SHATTER * k
		st.tween_property(shard, "position", dir * randf_range(0.5, 0.9) + Vector3(0, -0.25, 0), dur).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		st.tween_property(shard, "rotation", shard.rotation + Vector3(randf_range(-6, 6), randf_range(-6, 6), 0), dur).set_delay(delay)
		st.tween_property(shard, "scale", Vector3.ONE * 0.01, dur).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	var tw := holder.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func(): holder.visible = true; node.queue_free())
	tw.tween_interval(T_SHATTER * k + 0.05)
	tw.tween_callback(holder.queue_free)


## Died some other way: the piece flattens back into a card, flies around the nearest
## side of the board and tucks underneath it.
func _tuck(node: Node3D, cell: Vector2i, delay: float, k: float) -> void:
	var owner: int = node.get_meta("owner", 0)
	var card := Node3D.new()
	var pts := CardFace.octagon(Vector2.ZERO, 0.62, 0.62)
	var flat := PackedVector2Array()
	for q in pts:
		flat.append(q)
	_flat_icon(card, Vector3.ZERO, flat, Color(0.36, 0.36, 0.37), 1.0, 0.04, _team(owner))
	card.position = node.position + Vector3(0, 0.05, 0)
	card.scale = Vector3.ONE * 0.2
	card.visible = false
	_vp.add_child(card)
	# Nearest side: left, right, near (+z) or far (-z).
	var dists := [cell.x, GameState.SIZE - 1 - cell.x, cell.y, GameState.SIZE - 1 - cell.y]
	var side := dists.find(dists.min())
	var out := card.position
	var under := Vector3.ZERO
	match side:
		0: out = Vector3(-4.3, 0.5, card.position.z); under = Vector3(-1.5, -0.7, card.position.z)
		1: out = Vector3(4.3, 0.5, card.position.z); under = Vector3(1.5, -0.7, card.position.z)
		2: out = Vector3(card.position.x, 0.5, 4.3); under = Vector3(card.position.x, -0.7, 1.5)
		_: out = Vector3(card.position.x, 0.5, -4.3); under = Vector3(card.position.x, -0.7, -1.5)
	var tw := node.create_tween().set_parallel(true)
	tw.tween_interval(delay)
	tw.chain().tween_property(node, "scale", Vector3(PIECE_SCALE * 1.3, 0.02, PIECE_SCALE * 1.3), 0.1 * k)
	tw.chain().tween_callback(func(): card.visible = true; node.queue_free())
	var ct := card.create_tween()
	ct.tween_interval(delay + 0.1 * k)
	ct.tween_property(card, "scale", Vector3.ONE, 0.06 * k)
	ct.tween_property(card, "position", card.position + Vector3(0, 0.5, 0), 0.06 * k)
	ct.tween_property(card, "position", out, 0.14 * k).set_trans(Tween.TRANS_SINE)
	ct.tween_property(card, "position", Vector3(out.x, -0.7, out.z), 0.07 * k)
	ct.tween_property(card, "position", under, 0.1 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	ct.tween_callback(card.queue_free)


func _piece_pos(c: Vector2i, p: Dictionary) -> Vector3:
	return cell_pos(c) + Vector3(0, top_y(c), 0)


func _piece_rot(p: Dictionary) -> Vector3:
	return Vector3(0, 180 if p.owner == 0 else 0, 0)


# ---------------------------------------------------------------- highlight icons

func _poly(n: int, r: float, rot := 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := rot + TAU * i / n - PI / 2
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


func _star(n: int, ro: float, ri: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n * 2:
		var a := PI * i / n - PI / 2
		pts.append(Vector2(cos(a), sin(a)) * (ro if i % 2 == 0 else ri))
	return pts


## A flat icon on a cell: semi-transparent fill plus a solid edge.
func _mark(parent: Node3D, c: Vector2i, pts: PackedVector2Array, col: Color, fill_alpha: float, lift := 0.0, edge_col := Color(0, 0, 0, 0)) -> void:
	var at := cell_pos(c) + Vector3(0, top_y(c) + 0.012 + lift, 0)
	_flat_icon(parent, at, pts, col, fill_alpha, 0.045, edge_col)


## A player's own colour: white for player 1, black for player 2.
static func _team(player: int) -> Color:
	return Color(0.96, 0.96, 0.94) if player == 0 else Color(0.06, 0.06, 0.07)


## edge_col: colour of the edge ring; transparent means the same as col.
## overlay: draw on top of everything in a fixed order (fill, then edge) instead of depth testing,
## so overlapping hover marks can't Z-fight and flicker.
func _flat_icon(parent: Node3D, at: Vector3, pts: PackedVector2Array, col: Color, fill_alpha: float, edge: float, edge_col := Color(0, 0, 0, 0), overlay := false) -> void:
	if viewer == 1:
		var flipped := PackedVector2Array()
		for p in pts:
			flipped.append(-p)
		pts = flipped
	var st := SurfaceTool.new()
	if fill_alpha > 0.0:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for idx in Geometry2D.triangulate_polygon(pts):
			st.add_vertex(Vector3(pts[idx].x, 0, pts[idx].y))
		var fill := MeshInstance3D.new()
		fill.mesh = st.commit()
		fill.material_override = _flat(col, fill_alpha)
		if overlay:
			_on_top(fill.material_override, PRIO_FILL)
		fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fill.position = at
		parent.add_child(fill)
	# Edge ring: each side becomes a thin quad.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var ai := a * (1.0 - edge / maxf(a.length(), 0.01))
		var bi := b * (1.0 - edge / maxf(b.length(), 0.01))
		for p in [a, b, bi, a, bi, ai]:
			st.add_vertex(Vector3(p.x, 0.002, p.y))
	var ring := MeshInstance3D.new()
	ring.mesh = st.commit()
	ring.material_override = _flat(col if edge_col.a == 0.0 else edge_col)
	if overlay:
		_on_top(ring.material_override, PRIO_RING)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = at
	parent.add_child(ring)


func _label(parent: Node3D, at: Vector3, text: String, px := 48) -> void:
	var l := Label3D.new()
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.text = text
	l.font = _font
	l.font_size = px
	l.outline_size = px / 4
	l.modulate = Color.WHITE
	l.outline_modulate = Color.BLACK
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.004
	l.position = at
	parent.add_child(l)


# ---------------------------------------------------------------- hover preview

## Hovering a unit projects its pattern: hexagons for moves, triangles for attacks,
## six-point stars where a square is both. Slides show as a line ending in the icon.
func _draw_hover() -> void:
	if _hover_marks == null:
		return
	for ch in _hover_marks.get_children():
		ch.queue_free()
	var p := game.piece_at(_hover) if game != null and GameState.in_bounds(_hover) else {}
	# Hovering a piece quivers what it threatens; off any piece, the selected one's threats count.
	_quiver_from(_hover if not p.is_empty() else selected)
	if p.is_empty() or _hover == selected:
		return
	_stat_badges(_hover_marks, _hover)
	if game.card_of(p).type != "unit":
		return
	var card := game.card_of(p)
	var flip := 1 if p.owner == 0 else -1
	var kinds := {}     # cell -> "m" / "a" / "b"
	var lines := []     # [from, to]
	for e in card.pattern:
		var dir := Vector2i(e[2], e[3] * flip)
		var can_m: bool = e[0] != "a"
		var can_a: bool = e[0] != "m" and card.off > 0
		var c := _hover + dir
		var last := _hover
		while GameState.in_bounds(c):
			var other := game.piece_at(c)
			var k := ""
			if other.is_empty():
				k = "b" if (can_m and can_a) else ("m" if can_m else "a")
			elif other.owner != p.owner and can_a:
				k = "b" if can_m else "a"
			if k != "":
				var prev: String = kinds.get(c, "")
				kinds[c] = k if prev == "" or prev == k else "b"
				last = c
			if not other.is_empty() or e[1] == "j":
				break
			c += dir
		if e[1] == "s" and last != _hover and GameState._dist(last, _hover) > 1:
			lines.append([_hover, last])
	for ln in lines:
		_line(_hover_marks, ln[0], ln[1], _team(p.owner), _team(1 - p.owner))
	for c in kinds:
		var k: String = kinds[c]
		var pts: PackedVector2Array = _poly(6, 0.2) if k == "m" else (_poly(3, 0.22) if k == "a" else _star(6, 0.24, 0.12))
		var at := cell_pos(c) + Vector3(0, top_y(c) + 0.3, 0)
		_flat_icon(_hover_marks, at, pts, _team(p.owner), 0.7, 0.035, _team(1 - p.owner), true)


## Slide line: a bar in col with a slightly wider bar in edge_col under it. Both draw on top
## in a fixed order (under bar, bar, then the icons) so nothing Z-fights.
func _line(parent: Node3D, a: Vector2i, b: Vector2i, col: Color, edge_col: Color) -> void:
	var pa := cell_pos(a) + Vector3(0, 0.3, 0)
	var pb := cell_pos(b) + Vector3(0, 0.3, 0)
	var len := pa.distance_to(pb)
	var under := MeshInstance3D.new()
	under.mesh = PieceModels.box(Vector3(0.075, 0.008, len - 0.22))
	under.material_override = _on_top(_flat(edge_col), PRIO_LINE_UNDER)
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.position = (pa + pb) / 2.0
	under.look_at_from_position(under.position, pb, Vector3.UP)
	parent.add_child(under)
	var mi := MeshInstance3D.new()
	mi.mesh = PieceModels.box(Vector3(0.04, 0.01, len - 0.25))
	mi.material_override = _on_top(_flat(col), PRIO_LINE)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = under.position
	mi.look_at_from_position(mi.position, pb, Vector3.UP)
	parent.add_child(mi)


## Draw a material after the scene without depth testing; higher priority draws later (on top).
func _on_top(m: StandardMaterial3D, prio: int) -> StandardMaterial3D:
	m.no_depth_test = true
	m.render_priority = prio
	return m


# ---------------------------------------------------------------- stats

## Selected piece: offense and defense as numbers on a sword and a shield floating above it.
func _draw_stats() -> void:
	for ch in _stats.get_children():
		ch.queue_free()
	if GameState.in_bounds(selected):
		_stat_badges(_stats, selected)


## Sword (offense, units only) and shield (defense) badges above the piece on a cell.
## Used for the selected piece and the hovered one.
func _stat_badges(parent: Node3D, cell: Vector2i) -> void:
	var p := game.piece_at(cell)
	if p.is_empty():
		return
	var card := game.card_of(p)
	var holder := Node3D.new()
	holder.position = cell_pos(cell) + Vector3(0, top_y(cell) + 1.15, 0)
	parent.add_child(holder)
	var cam_right := _cam.global_transform.basis.x
	if card.type == "unit":
		_badge(holder, -cam_right * 0.28, _sword(), str(card.off))
	_badge(holder, cam_right * 0.28 if card.type == "unit" else Vector3.ZERO, _shield(), str(game.effective_def(cell)))


func _badge(parent: Node3D, offset: Vector3, pts: PackedVector2Array, text: String) -> void:
	# Black outline: the same shape grown outward with sharp (mitred) corners, drawn behind.
	var grown := Geometry2D.offset_polygon(pts, BADGE_OUTLINE, Geometry2D.JOIN_MITER)
	if not grown.is_empty():
		_badge_shape(parent, offset, grown[0], Color.BLACK, PRIO_BADGE)
	_badge_shape(parent, offset, pts, Color.WHITE, PRIO_BADGE + 1)
	var l := Label3D.new()
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.text = text
	l.font = _font
	l.font_size = 56
	l.outline_size = 0
	l.modulate = Color.BLACK
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = PRIO_BADGE + 2
	l.pixel_size = 0.004
	l.position = offset
	parent.add_child(l)


func _badge_shape(parent: Node3D, offset: Vector3, pts: PackedVector2Array, col: Color, priority: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx in Geometry2D.triangulate_polygon(pts):
		st.add_vertex(Vector3(pts[idx].x, pts[idx].y, 0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _flat(col)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	m.render_priority = priority
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = offset
	parent.add_child(mi)


func _sword() -> PackedVector2Array:
	# Blade with a pointed tip and a crossguard, as one outline.
	return PackedVector2Array([Vector2(0, 0.3), Vector2(0.09, 0.2), Vector2(0.09, -0.12), Vector2(0.18, -0.12),
		Vector2(0.18, -0.18), Vector2(0.05, -0.18), Vector2(0.05, -0.3), Vector2(-0.05, -0.3), Vector2(-0.05, -0.18),
		Vector2(-0.18, -0.18), Vector2(-0.18, -0.12), Vector2(-0.09, -0.12), Vector2(-0.09, 0.2)])


func _shield() -> PackedVector2Array:
	return PackedVector2Array([Vector2(-0.2, 0.22), Vector2(0.2, 0.22), Vector2(0.2, -0.04), Vector2(0, -0.28), Vector2(-0.2, -0.04)])
