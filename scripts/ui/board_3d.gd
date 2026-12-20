class_name Board3D
extends SubViewportContainer
## The 3D board: raised tiles, origami pieces, and flat highlight icons.
## Same job as the old 2D BoardView: main.gd fills in the highlight lists and calls refresh().
## Left click / tap reports cell_tapped; right click reports cell_confirmed.

signal cell_tapped(cell: Vector2i)
signal cell_confirmed(cell: Vector2i)

const TILE_LIGHT := Color(0.93, 0.92, 0.9)
const TILE_GREY := Color(0.78, 0.78, 0.78)
const RESOURCE_H := 0.09
const PIECE_SCALE := 1.3     # how far resource tiles stand above the others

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
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.14, 0.14, 0.15)
	_vp.add_child(env)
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
	_cam.position = Vector3(0, 10.2, 7.4 * s)
	_cam.look_at(Vector3(0, 0, 0.55 * s), Vector3.UP)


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
		var c := cell_at(event.position)
		if not GameState.in_bounds(c):
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			cell_tapped.emit(c)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cell_confirmed.emit(c)
	elif event is InputEventMouseMotion:
		var c := cell_at(event.position)
		if c != _hover:
			_hover = c
			_draw_hover()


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
			var m := PieceModels.material(col, Color.BLACK, 0)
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
	_sync_pieces()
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
			_mark(_marks, c, _poly(6, 0.32), accent, 0.4)
	for c in attacks:
		if not both.has(c):
			_mark(_marks, c, _poly(3, 0.36), accent, 0.4)
	for c in both:
		_mark(_marks, c, _star(6, 0.38, 0.2), accent, 0.4)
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
		_mark(_marks, armed, shape, accent, 0.9, 0.02)
	_draw_stats()
	_draw_hover()


## Pieces keep their node between refreshes so moves can slide.
func _sync_pieces() -> void:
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
			_vp.add_child(node)
			entry = {"node": node, "card": p.card, "cell": c}
			_pieces[p.id] = entry
			node.position = _piece_pos(c, p)
			node.rotation_degrees = _piece_rot(p)
			_fold_in(node, p.owner)
		elif entry.cell != c or entry.get("wounded", false) != p.wounded:
			var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(entry.node, "position", _piece_pos(c, p), 0.28)
			tw.tween_property(entry.node, "rotation_degrees", _piece_rot(p), 0.28)
		entry.cell = c
		entry.wounded = p.wounded
	for id in _pieces.keys():
		if not seen.has(id):
			_pieces[id].node.queue_free()
			_pieces.erase(id)


func _piece_pos(c: Vector2i, p: Dictionary) -> Vector3:
	var pos := cell_pos(c) + Vector3(0, top_y(c), 0)
	if p.wounded:
		pos += Vector3(0.1, 0.14, 0)     # tipped onto its side
	return pos


func _piece_rot(p: Dictionary) -> Vector3:
	var r := Vector3(0, 180 if p.owner == 0 else 0, 0)
	if p.wounded:
		r.z = 72
	return r


## Card-to-piece "fold": a ball of shifting polygons shrinks away as the piece grows in.
func _fold_in(node: Node3D, owner: int) -> void:
	node.scale = Vector3.ONE * 0.01
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.18)
	tw.tween_property(node, "scale", Vector3.ONE * PIECE_SCALE, 0.32)
	var cloud := Node3D.new()
	cloud.position = node.position + Vector3(0, 0.35, 0)
	_vp.add_child(cloud)
	var body := PieceModels.WHITE_BODY if owner == 0 else PieceModels.BLACK_BODY
	var mat := PieceModels.material(body, Session.accent(owner), 3)
	mat.next_pass = PieceModels.outline_material(Color.BLACK if owner == 0 else Color.WHITE, false, 0.012)
	for i in 12:
		var shard := MeshInstance3D.new()
		shard.mesh = PieceModels.frustum(3, 0.12, 0.0, 0.1)
		shard.material_override = mat
		shard.position = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * 0.18
		shard.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		cloud.add_child(shard)
	var ct := create_tween().set_parallel(true)
	ct.tween_property(cloud, "rotation", Vector3(1.6, 3.2, 0.8), 0.5)
	ct.tween_property(cloud, "scale", Vector3.ONE * 0.05, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	ct.chain().tween_callback(cloud.queue_free)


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
func _mark(parent: Node3D, c: Vector2i, pts: PackedVector2Array, col: Color, fill_alpha: float, lift := 0.0) -> void:
	var at := cell_pos(c) + Vector3(0, top_y(c) + 0.012 + lift, 0)
	_flat_icon(parent, at, pts, col, fill_alpha, 0.045)


func _flat_icon(parent: Node3D, at: Vector3, pts: PackedVector2Array, col: Color, fill_alpha: float, edge: float) -> void:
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
	ring.material_override = _flat(col)
	ring.position = at
	parent.add_child(ring)


func _label(parent: Node3D, at: Vector3, text: String, px := 48) -> void:
	var l := Label3D.new()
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
	if game == null or not GameState.in_bounds(_hover) or _hover == selected:
		return
	var p := game.piece_at(_hover)
	if p.is_empty() or game.card_of(p).type != "unit":
		return
	var card := game.card_of(p)
	var accent := Session.accent(p.owner)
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
		_line(_hover_marks, ln[0], ln[1], accent)
	for c in kinds:
		var k: String = kinds[c]
		var pts: PackedVector2Array = _poly(6, 0.2) if k == "m" else (_poly(3, 0.22) if k == "a" else _star(6, 0.24, 0.12))
		var at := cell_pos(c) + Vector3(0, top_y(c) + 0.3, 0)
		_flat_icon(_hover_marks, at, pts, accent, 0.5, 0.035)


func _line(parent: Node3D, a: Vector2i, b: Vector2i, col: Color) -> void:
	var pa := cell_pos(a) + Vector3(0, 0.3, 0)
	var pb := cell_pos(b) + Vector3(0, 0.3, 0)
	var mi := MeshInstance3D.new()
	var len := pa.distance_to(pb)
	mi.mesh = PieceModels.box(Vector3(0.04, 0.01, len - 0.25))
	mi.material_override = _flat(col)
	mi.position = (pa + pb) / 2.0
	mi.look_at_from_position(mi.position, pb, Vector3.UP)
	parent.add_child(mi)


# ---------------------------------------------------------------- stats

## Selected piece: offense and defense as numbers on a sword and a shield floating above it.
func _draw_stats() -> void:
	for ch in _stats.get_children():
		ch.queue_free()
	if not GameState.in_bounds(selected):
		return
	var p := game.piece_at(selected)
	if p.is_empty():
		return
	var card := game.card_of(p)
	var at := cell_pos(selected) + Vector3(0, top_y(selected) + 1.15, 0)
	var holder := Node3D.new()
	holder.position = at
	_stats.add_child(holder)
	var cam_right := _cam.global_transform.basis.x
	if card.type == "unit":
		_badge(holder, -cam_right * 0.28, _sword(), str(card.off))
	_badge(holder, cam_right * 0.28 if card.type == "unit" else Vector3.ZERO, _shield(), str(game.effective_def(selected)))


func _badge(parent: Node3D, offset: Vector3, pts: PackedVector2Array, text: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx in Geometry2D.triangulate_polygon(pts):
		st.add_vertex(Vector3(pts[idx].x, pts[idx].y, 0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _flat(Color.WHITE)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	m.render_priority = 1
	mi.material_override = m
	mi.position = offset
	parent.add_child(mi)
	var l := Label3D.new()
	l.text = text
	l.font = _font
	l.font_size = 56
	l.outline_size = 0
	l.modulate = Color.BLACK
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 2
	l.pixel_size = 0.004
	l.position = offset
	parent.add_child(l)


func _sword() -> PackedVector2Array:
	# Blade with a pointed tip and a crossguard, as one outline.
	return PackedVector2Array([Vector2(0, 0.3), Vector2(0.09, 0.2), Vector2(0.09, -0.12), Vector2(0.18, -0.12),
		Vector2(0.18, -0.18), Vector2(0.05, -0.18), Vector2(0.05, -0.3), Vector2(-0.05, -0.3), Vector2(-0.05, -0.18),
		Vector2(-0.18, -0.18), Vector2(-0.18, -0.12), Vector2(-0.09, -0.12), Vector2(-0.09, 0.2)])


func _shield() -> PackedVector2Array:
	return PackedVector2Array([Vector2(-0.2, 0.22), Vector2(0.2, 0.22), Vector2(0.2, -0.04), Vector2(0, -0.28), Vector2(-0.2, -0.04)])
