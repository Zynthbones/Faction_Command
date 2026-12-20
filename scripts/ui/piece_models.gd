class_name PieceModels
extends RefCounted
## Builds the low-poly origami piece for each card from a few flat-faced parts.
## Every part is a frustum (n-sided prism, pyramid or cone) or a box, centred on its own origin
## so the border shader can push it outwards. See docs/visual-design.md.
##
## Stats on the model: a unit's base has DEF + 2 sides (buildings have none); the shading dots show OFF
## (0 tiny points, 1 dots, 2 lines, 3 triangles, 4+ stars with that many points).

const HALFTONE := preload("res://shaders/halftone.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")

const WHITE_BODY := Color(0.93, 0.92, 0.89)
const WHITE_BASE := Color(0.74, 0.74, 0.74)
const BLACK_BODY := Color(0.13, 0.13, 0.14)
const BLACK_BASE := Color(0.32, 0.32, 0.33)

static var _mesh_cache := {}


## A whole piece. owner 0 is white, 1 is black.
static func build(card_id: String, owner: int, accent: Color, token := false) -> Node3D:
	var card := CardDB.get_card(card_id)
	var root := Node3D.new()
	root.name = card_id
	var body_mat := material(WHITE_BODY if owner == 0 else BLACK_BODY, accent, card.off)
	var base_mat := material(WHITE_BASE if owner == 0 else BLACK_BASE, accent, card.off)
	var edge := Color.BLACK if owner == 0 else Color.WHITE
	body_mat.set_shader_parameter("crack_color", edge)
	body_mat.set_shader_parameter("crack_seed", float(card_id.hash() % 97))
	# Units stand on a base with defense + 2 sides; buildings have none and sit lower by its height.
	var drop := Vector3.ZERO
	if card.type == "unit":
		var sides := maxi(1, card.def) + 2
		# Forward is +z in piece space. Turn the base so an odd-sided base points a corner forward.
		var turn := -(90.0 - 180.0 / sides) if sides % 2 == 1 else 0.0
		_add(root, frustum(sides, 0.4, 0.37, 0.09), Vector3(0, 0.045, 0), Vector3(0, turn, 0), Vector3.ONE, base_mat, edge, token)
	else:
		drop = Vector3(0, -0.09, 0)
	for part in parts(card_id, card.type):
		var mesh: Mesh = frustum(part[1], part[2], part[3], part[4]) if part[0] == "f" else box(part[1])
		var pos: Vector3 = part[-3] + drop
		var rot: Vector3 = part[-2]
		var scl: Vector3 = part[-1]
		_add(root, mesh, pos, rot, scl, body_mat, edge, token)
	return root


static func material(base: Color, accent: Color, off: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = HALFTONE
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("dot_color", accent)
	m.set_shader_parameter("dot_points", off)
	return m


static func outline_material(color: Color, dotted: bool, width := 0.022) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = OUTLINE
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("dotted", dotted)
	m.set_shader_parameter("width", width)
	return m


static func _add(root: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3, scl: Vector3, mat: ShaderMaterial, edge: Color, dotted: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := mat.duplicate() as ShaderMaterial
	m.next_pass = outline_material(edge, dotted)
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	m.set_shader_parameter("part_xform", Projection(mi.transform))
	root.add_child(mi)


## Wounded pieces show cracks (see halftone.gdshader).
static func set_wounded(root: Node3D, wounded: bool) -> void:
	for mi in root.get_children():
		if mi is MeshInstance3D and mi.material_override is ShaderMaterial:
			(mi.material_override as ShaderMaterial).set_shader_parameter("wounded", wounded)


# ---------------------------------------------------------------- meshes

## n-sided frustum along y, centred. rt = 0 makes a pyramid (a "cone" with flat faces).
static func frustum(n: int, rb: float, rt: float, h: float) -> Mesh:
	var key := "f%d_%.3f_%.3f_%.3f" % [n, rb, rt, h]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var y0 := -h / 2.0
	var y1 := h / 2.0
	var bot := []
	var top := []
	for i in n:
		var a := TAU * i / n + PI / n
		bot.append(Vector3(cos(a) * rb, y0, sin(a) * rb))
		top.append(Vector3(cos(a) * rt, y1, sin(a) * rt))
	for i in n:
		var j := (i + 1) % n
		if rt > 0.0:
			_tri(st, bot[i], top[i], top[j])
			_tri(st, bot[i], top[j], bot[j])
		else:
			_tri(st, bot[i], Vector3(0, y1, 0), bot[j])
		_tri(st, Vector3(0, y0, 0), bot[i], bot[j])
		if rt > 0.0:
			_tri(st, Vector3(0, y1, 0), top[j], top[i])
	st.generate_normals()
	var mesh := st.commit()
	_mesh_cache[key] = mesh
	return mesh


static func box(size: Vector3) -> Mesh:
	var key := "b%s" % size
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var bm := BoxMesh.new()
	bm.size = size
	_mesh_cache[key] = bm
	return bm


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	# Godot's front faces are clockwise seen from outside.
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)


# ---------------------------------------------------------------- piece shapes

## Part helpers: f(n, r_bottom, r_top, height, pos, rot, scale) and b(size, pos, rot, scale).
static func f(n: int, rb: float, rt: float, h: float, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> Array:
	return ["f", n, rb, rt, h, pos, rot, scl]

static func b(size: Vector3, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> Array:
	return ["b", size, pos, rot, scl]

static func V(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func parts(id: String, type: String) -> Array:
	match id:
		# ---------------- units
		"mercenary":   # paper dagger point-up in a cone
			return [f(4, 0.17, 0.0, 0.24, V(0, 0.21, 0)),
				b(V(0.24, 0.045, 0.06), V(0, 0.36, 0)),
				b(V(0.07, 0.34, 0.025), V(0, 0.55, 0)),
				f(4, 0.05, 0.0, 0.12, V(0, 0.78, 0), Vector3.ZERO, V(1, 1, 0.4))]
		"bulwark":     # wide creased tower shield
			return [b(V(0.5, 0.5, 0.1), V(0, 0.34, 0)),
				f(3, 0.08, 0.08, 0.5, V(0, 0.34, 0.05), V(0, 90, 0)),
				f(4, 0.36, 0.0, 0.12, V(0, 0.65, 0), V(0, 45, 0), V(1, 1, 0.2))]
		"imperator":   # triangle figure with a three-point crown
			return [f(3, 0.24, 0.06, 0.5, V(0, 0.34, 0)),
				f(3, 0.1, 0.1, 0.07, V(0, 0.62, 0)),
				f(3, 0.04, 0.0, 0.16, V(0.07, 0.73, 0)),
				f(3, 0.04, 0.0, 0.16, V(-0.035, 0.73, 0.06)),
				f(3, 0.04, 0.0, 0.16, V(-0.035, 0.73, -0.06))]
		"demon":       # cone with two swept-back horns
			return [f(5, 0.22, 0.0, 0.55, V(0, 0.36, 0)),
				f(3, 0.05, 0.0, 0.26, V(0.12, 0.56, -0.02), V(-20, 0, -40)),
				f(3, 0.05, 0.0, 0.26, V(-0.12, 0.56, -0.02), V(-20, 0, 40))]
		"archivist":   # open book on its spine
			return [b(V(0.26, 0.34, 0.025), V(0.1, 0.27, 0.03), V(0, -35, 0)),
				b(V(0.26, 0.34, 0.025), V(-0.1, 0.27, 0.03), V(0, 35, 0)),
				b(V(0.03, 0.34, 0.06), V(0, 0.27, -0.04))]
		"corrupted":   # crumpled, jagged shape
			return [f(3, 0.22, 0.0, 0.4, V(0, 0.32, 0), V(12, 20, 8)),
				f(3, 0.2, 0.0, 0.36, V(0.03, 0.34, 0), V(170, 70, -15)),
				f(4, 0.14, 0.0, 0.42, V(-0.02, 0.36, 0.02), V(-30, 10, 35))]
		"gambler":     # a die balanced on one corner
			return [b(V(0.32, 0.32, 0.32), V(0, 0.37, 0), V(45, 0, 35.26))]
		"templar":     # tall bishop shape with a cross fold
			return [f(4, 0.19, 0.1, 0.6, V(0, 0.39, 0), V(0, 45, 0)),
				f(4, 0.1, 0.0, 0.14, V(0, 0.76, 0), V(0, 45, 0)),
				b(V(0.05, 0.24, 0.03), V(0, 0.48, 0.12)),
				b(V(0.17, 0.05, 0.03), V(0, 0.52, 0.12))]
		"mariner":     # paper boat
			return [f(4, 0.2, 0.34, 0.14, V(0, 0.17, 0), V(0, 45, 0), V(1, 1, 0.45)),
				f(3, 0.2, 0.0, 0.38, V(0, 0.42, 0), V(0, 90, 0), V(0.25, 1, 1))]
		"saint":       # slim cone with a floating halo
			return [f(6, 0.17, 0.0, 0.56, V(0, 0.37, 0)),
				f(6, 0.15, 0.15, 0.025, V(0, 0.74, -0.02), V(-18, 0, 0))]
		"jester":      # body with a floppy three-point hat
			return [f(4, 0.18, 0.11, 0.34, V(0, 0.26, 0), V(0, 45, 0)),
				b(V(0.15, 0.15, 0.15), V(0, 0.5, 0)),
				f(3, 0.05, 0.0, 0.22, V(0.1, 0.64, 0), V(0, 0, -45)),
				f(3, 0.05, 0.0, 0.22, V(-0.1, 0.64, 0), V(0, 0, 45)),
				f(3, 0.05, 0.0, 0.22, V(0, 0.64, -0.1), V(-45, 0, 0))]
		"broodlord":   # lumpy egg-sac dome
			return [f(6, 0.3, 0.17, 0.2, V(0, 0.19, 0)),
				f(6, 0.17, 0.0, 0.14, V(0, 0.36, 0)),
				b(V(0.11, 0.11, 0.11), V(0.2, 0.3, 0.08), V(20, 30, 10)),
				b(V(0.09, 0.09, 0.09), V(-0.17, 0.3, 0.13), V(10, 50, 30)),
				b(V(0.1, 0.1, 0.1), V(0.02, 0.3, -0.2), V(35, 15, 5))]
		"hero":        # pawn with a cape fold behind
			return [f(6, 0.17, 0.1, 0.36, V(0, 0.27, 0)),
				b(V(0.16, 0.16, 0.16), V(0, 0.52, 0), V(0, 45, 0)),
				f(3, 0.22, 0.04, 0.42, V(0, 0.3, -0.12), V(-8, 0, 0), V(1, 1, 0.3))]
		"machine":     # boxy turret with a long barrel
			return [b(V(0.36, 0.24, 0.36), V(0, 0.21, 0)),
				b(V(0.22, 0.14, 0.22), V(0, 0.4, 0)),
				b(V(0.06, 0.06, 0.36), V(0, 0.4, 0.26))]
		"aviator":     # paper aeroplane
			return [f(3, 0.34, 0.34, 0.03, V(0, 0.38, 0), V(0, 90, 0), V(1, 1, 0.55)),
				f(3, 0.2, 0.2, 0.025, V(0, 0.32, -0.02), V(0, 90, 90), V(1, 1, 0.35)),
				f(4, 0.05, 0.0, 0.25, V(0, 0.2, 0))]
		"iterator":    # abstract knight's head
			return [b(V(0.2, 0.38, 0.2), V(0, 0.28, -0.04)),
				b(V(0.18, 0.14, 0.32), V(0, 0.47, 0.06), V(-20, 0, 0)),
				f(3, 0.05, 0.0, 0.12, V(0, 0.6, -0.08))]
		"architect":   # set-square triangle with a cut-out
			return [f(3, 0.32, 0.32, 0.06, V(0, 0.3, 0), V(90, 0, 0)),
				f(3, 0.12, 0.12, 0.08, V(0, 0.27, 0), V(90, 0, 0))]
		"siege_engineer":   # block with a crane arm
			return [b(V(0.3, 0.26, 0.3), V(0, 0.22, 0)),
				b(V(0.05, 0.38, 0.05), V(0.06, 0.5, 0), V(0, 0, -30)),
				b(V(0.07, 0.1, 0.07), V(0.18, 0.56, 0))]
		"hermit":      # hooded cone
			return [f(4, 0.2, 0.0, 0.56, V(0, 0.37, 0), V(0, 45, 0)),
				f(4, 0.12, 0.05, 0.16, V(0, 0.56, 0.04), V(25, 45, 0))]
		"hornet":      # diamond body with folded wings and a stinger
			return [f(4, 0.12, 0.0, 0.3, V(0, 0.36, 0.14), V(90, 0, 0)),
				f(4, 0.12, 0.0, 0.34, V(0, 0.36, -0.16), V(-90, 0, 0)),
				b(V(0.3, 0.02, 0.12), V(0.15, 0.46, 0), V(0, 0, 25)),
				b(V(0.3, 0.02, 0.12), V(-0.15, 0.46, 0), V(0, 0, -25)),
				f(4, 0.05, 0.0, 0.14, V(0, 0.2, 0))]
		"cursed":      # cracked faceted ball
			return [f(5, 0.18, 0.18, 0.16, V(0, 0.3, 0)),
				f(5, 0.18, 0.0, 0.14, V(0, 0.45, 0)),
				f(5, 0.18, 0.0, 0.14, V(0, 0.15, 0), V(180, 0, 0)),
				b(V(0.07, 0.07, 0.03), V(0, 0.32, 0.17))]
		"anomaly":     # impossible triangle
			return [b(V(0.42, 0.07, 0.07), V(0, 0.2, 0)),
				b(V(0.42, 0.07, 0.07), V(0.1, 0.38, 0.0), V(0, 0, 60)),
				b(V(0.42, 0.07, 0.07), V(-0.1, 0.38, 0.0), V(0, 0, -60))]
		"bombardier":  # short mortar tube angled up
			return [b(V(0.3, 0.12, 0.3), V(0, 0.15, 0)),
				f(6, 0.1, 0.13, 0.32, V(0, 0.35, 0.04), V(30, 0, 0))]
		"warrior":     # pawn with a spear point
			return [f(5, 0.14, 0.08, 0.36, V(0, 0.27, 0)),
				b(V(0.13, 0.13, 0.13), V(0, 0.51, 0)),
				b(V(0.03, 0.56, 0.03), V(0.16, 0.39, 0)),
				f(4, 0.04, 0.0, 0.1, V(0.16, 0.72, 0))]
		"bug":         # tiny folded beetle
			return [f(4, 0.14, 0.0, 0.14, V(0, 0.16, 0), V(0, 45, 0), V(1, 1, 1.4))]
		# ---------------- buildings (lower and squarer)
		"bricks_roads":
			return [b(V(0.3, 0.1, 0.16), V(-0.08, 0.14, 0)), b(V(0.3, 0.1, 0.16), V(0.12, 0.14, 0.02)),
				b(V(0.3, 0.1, 0.16), V(0.02, 0.24, 0))]
		"library":
			return [b(V(0.08, 0.36, 0.24), V(-0.15, 0.27, 0)), b(V(0.08, 0.3, 0.24), V(-0.05, 0.24, 0)),
				b(V(0.08, 0.38, 0.24), V(0.05, 0.28, 0)), b(V(0.08, 0.32, 0.24), V(0.17, 0.25, 0), V(0, 0, -14))]
		"canon":
			return [b(V(0.34, 0.14, 0.3), V(0, 0.16, 0)),
				f(6, 0.08, 0.07, 0.42, V(0, 0.28, 0.12), V(70, 0, 0))]
		"ballista":
			return [b(V(0.1, 0.1, 0.5), V(0, 0.15, 0)),
				b(V(0.54, 0.05, 0.06), V(0, 0.22, 0.12)),
				b(V(0.04, 0.04, 0.46), V(0, 0.25, 0.02))]
		"camp":        # tent
			return [f(3, 0.28, 0.28, 0.5, V(0, 0.2, 0), V(0, 0, 90), V(1, 1, 1))]
		"mine":        # tunnel arch
			return [b(V(0.09, 0.3, 0.2), V(-0.16, 0.24, 0)), b(V(0.09, 0.3, 0.2), V(0.16, 0.24, 0)),
				b(V(0.44, 0.09, 0.22), V(0, 0.43, 0))]
		"nest":        # bowl of woven strips
			return [f(6, 0.18, 0.3, 0.16, V(0, 0.17, 0)),
				b(V(0.5, 0.03, 0.05), V(0, 0.26, 0), V(0, 30, 8)),
				b(V(0.5, 0.03, 0.05), V(0, 0.26, 0), V(0, -40, -6))]
		"guild_hall":
			return [b(V(0.5, 0.24, 0.34), V(0, 0.21, 0)),
				f(3, 0.22, 0.22, 0.52, V(0, 0.38, 0), V(0, 0, 90), V(0.6, 1, 1.0)),
				b(V(0.12, 0.16, 0.02), V(0.12, 0.25, 0.18))]
		"graveyard":   # tombstone
			return [b(V(0.26, 0.34, 0.08), V(0, 0.26, 0)),
				f(4, 0.13, 0.0, 0.1, V(0, 0.48, 0), V(0, 45, 0), V(1.4, 1, 0.4))]
		"farm":        # barn
			return [b(V(0.42, 0.28, 0.34), V(0, 0.23, 0)),
				f(3, 0.22, 0.22, 0.42, V(0, 0.43, 0), V(0, 0, 90), V(0.9, 1, 1.0))]
		"temple":      # stepped pyramid
			return [b(V(0.5, 0.1, 0.5), V(0, 0.14, 0)), b(V(0.36, 0.1, 0.36), V(0, 0.24, 0)),
				b(V(0.22, 0.1, 0.22), V(0, 0.34, 0))]
		"fire":        # folded flame
			return [f(3, 0.12, 0.0, 0.42, V(0, 0.3, 0)), f(3, 0.08, 0.0, 0.3, V(0.1, 0.24, 0.04), V(0, 40, -12)),
				f(3, 0.08, 0.0, 0.26, V(-0.09, 0.22, -0.03), V(0, 10, 14))]
		"stronghold":  # crenellated tower
			return [b(V(0.4, 0.36, 0.4), V(0, 0.27, 0)),
				b(V(0.1, 0.09, 0.1), V(0.15, 0.49, 0.15)), b(V(0.1, 0.09, 0.1), V(-0.15, 0.49, 0.15)),
				b(V(0.1, 0.09, 0.1), V(0.15, 0.49, -0.15)), b(V(0.1, 0.09, 0.1), V(-0.15, 0.49, -0.15))]
		"ammo":        # stacked crates
			return [b(V(0.22, 0.18, 0.22), V(-0.11, 0.18, 0)), b(V(0.22, 0.18, 0.22), V(0.12, 0.18, 0.02), V(0, 15, 0)),
				b(V(0.2, 0.17, 0.2), V(0, 0.36, 0), V(0, -10, 0))]
		"dark_altar":  # slab with candle points
			return [b(V(0.46, 0.15, 0.3), V(0, 0.16, 0)),
				f(4, 0.035, 0.0, 0.2, V(0.16, 0.33, 0)), f(4, 0.035, 0.0, 0.2, V(-0.16, 0.33, 0))]
		"observatory": # dome with a telescope
			return [b(V(0.38, 0.16, 0.38), V(0, 0.17, 0)),
				f(6, 0.2, 0.08, 0.16, V(0, 0.33, 0)),
				b(V(0.06, 0.06, 0.34), V(0, 0.42, 0.08), V(-35, 0, 0))]
	# Anything new: a plain pyramid until it gets its own shape.
	if type == "building":
		return [b(V(0.34, 0.26, 0.34), V(0, 0.22, 0))]
	return [f(4, 0.2, 0.0, 0.5, V(0, 0.34, 0))]
