class_name PieceIcons
extends Node
## Flat 2D icons for hand cards (visual rule 4): the piece's silhouette as an edge line in the
## owner's colour, with a semi-transparent opposite-colour inside. Action cards share one icon.
## Icons render once in a hidden viewport, on demand; icons_ready fires when new ones are done.

signal icons_ready

const SIZE := 96
const EDGE := 3            # edge line width in pixels

static var _cache := {}    # "card_id:owner" -> Texture2D

var _queue: Array = []
var _busy := false
var _vp: SubViewport
var _cam: Camera3D


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(SIZE, SIZE)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_vp.add_child(_cam)


## The icon if it is ready; otherwise null, and it is queued.
func icon(card_id: String, owner: int) -> Texture2D:
	var card := CardDB.get_card(card_id)
	var key := ("action" if card.type == "action" else card_id) + ":%d" % owner
	if _cache.has(key):
		return _cache[key]
	if not _queue.has(key):
		_queue.append(key)
		_run.call_deferred()
	return null


func _run() -> void:
	if _busy:
		return
	_busy = true
	while not _queue.is_empty():
		var key: String = _queue.pop_front()
		var parts := key.split(":")
		var owner := int(parts[1])
		var mask: Image
		if parts[0] == "action":
			mask = _action_mask()
		else:
			var node := PieceModels.build(parts[0], owner, Color.WHITE)
			node.rotation_degrees.y = 200
			_vp.add_child(node)
			_frame(node)
			_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			mask = _vp.get_texture().get_image()
			node.queue_free()
		_cache[key] = ImageTexture.create_from_image(_outline(mask, owner))
	_busy = false
	icons_ready.emit()


## Points the camera at the piece so it fills the icon.
func _frame(node: Node3D) -> void:
	var box := AABB()
	var first := true
	for mi in node.get_children():
		if mi is MeshInstance3D:
			var b: AABB = mi.transform * mi.mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
	var centre := node.transform * box.get_center()
	_cam.size = maxf(box.size.x, box.size.y) * 1.25
	_cam.look_at_from_position(centre + Vector3(0, 1.2, 3.0), centre, Vector3.UP)


## Turns any opaque pixels into the icon: edge pixels in the owner's colour, inside half see-through.
static func _outline(src: Image, owner: int) -> Image:
	var line := Color(0.96, 0.96, 0.94) if owner == 0 else Color(0.06, 0.06, 0.07)
	var inside := Color(0.06, 0.06, 0.07, 0.45) if owner == 0 else Color(0.96, 0.96, 0.94, 0.45)
	var w := src.get_width()
	var h := src.get_height()
	var solid := PackedByteArray()
	solid.resize(w * h)
	for y in h:
		for x in w:
			solid[y * w + x] = 1 if src.get_pixel(x, y).a > 0.5 else 0
	var out := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			if solid[y * w + x] == 0:
				continue
			var edge := false
			for dy in range(-EDGE, EDGE + 1):
				for dx in range(-EDGE, EDGE + 1):
					var nx := x + dx
					var ny := y + dy
					if nx < 0 or ny < 0 or nx >= w or ny >= h or solid[ny * w + nx] == 0:
						edge = true
						break
				if edge:
					break
			out.set_pixel(x, y, line if edge else inside)
	return out


## Shared action icon: a four-point burst.
static func _action_mask() -> Image:
	var img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var pts := PackedVector2Array()
	var c := Vector2(SIZE, SIZE) / 2.0
	for i in 8:
		var a := PI * i / 4.0 - PI / 2
		pts.append(c + Vector2(cos(a), sin(a)) * (SIZE * 0.42 if i % 2 == 0 else SIZE * 0.14))
	for y in SIZE:
		for x in SIZE:
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pts):
				img.set_pixel(x, y, Color.WHITE)
	return img
