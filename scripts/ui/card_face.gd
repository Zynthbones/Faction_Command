class_name CardFace
extends Control
## One card in the hand. At rest: a regular octagon with the piece icon and title.
## Hovered: pops up, slides a little toward the hand's centre and stretches into a tall
## octagon (more height than width), icon unchanged, with offense and defense added.

signal pressed

const REST := 150.0          # resting width and height
const GROW_W := 40.0
const GROW_H := 170.0
const LIFT := 150.0          # how far a hovered card pops up
const PULL := 0.25           # share of the way toward the hand's centre
const ICON := 72.0
const FACE := Color(0.36, 0.36, 0.37)
const EDGE := Color(0.85, 0.85, 0.85)
const TILT := 0.07           # radians at the card's edge (about 4 degrees)
const TILT_LIFT := 10.0      # extra lift while popped out and tilting

var card_id := ""
var index := 0
var archive := false
var selected := false
var player := 0
var icon: Texture2D
var pull_x := 0.0            # set by HandView: distance from this card to the hand's centre
var hover_t := 0.0:          # 0 resting, 1 fully popped out
	set(v):
		hover_t = v
		z_index = 10 if v > 0.01 else (1 if selected else 0)
		queue_redraw()

var tilt := 0.0              # -1..1, eased toward the pointer's side while popped out
var _tween: Tween
var _shadow: ShadowEdge
var _on := false                 # hover target (the tween may still be on its way)
static var _hovered: CardFace    # the one popped-out card; others ignore the pointer meanwhile
var _font: Font = preload("res://fonts/Outfit.ttf")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))
	z_index = 1 if selected else 0
	var se := ShadowEdge.new()
	se.player = player
	se.shimmer = CardDB.get_card(card_id).type == "action"
	_shadow = se
	se.shape_fn = func() -> Array:
		var r := _shape_rect()
		return [octagon(r.get_center(), r.size.x, r.size.y)]
	add_child(se)


func _process(delta: float) -> void:
	var target := 0.0
	if _on and hover_t > 0.3:
		var r := _shape_rect()
		target = clampf((get_local_mouse_position().x - r.get_center().x) / (r.size.x / 2.0), -1.0, 1.0)
	var before := tilt
	tilt = lerpf(tilt, target, 1.0 - exp(-12.0 * delta))
	if absf(tilt - before) > 0.0005:
		queue_redraw()
	if _shadow:
		_shadow.transform = _tilt_xform()


## Tilt and extra lift around the card's centre while it is popped out.
func _tilt_xform() -> Transform2D:
	if absf(tilt) < 0.0005 and hover_t < 0.01:
		return Transform2D.IDENTITY
	var pivot := _shape_rect().get_center()
	var lift := Vector2(0, -TILT_LIFT * hover_t * absf(tilt))
	return Transform2D(0.0, pivot + lift) * Transform2D(tilt * TILT, Vector2.ZERO) * Transform2D(0.0, -pivot)


func _hover(on: bool) -> void:
	if on == _on:
		return
	_on = on
	if on:
		_hovered = self
	elif _hovered == self:
		_hovered = null
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "hover_t", 1.0 if on else 0.0, 0.18 if on else 0.14)


## Show this card popped out at once (used when the hand is rebuilt under the pointer).
func pop_now() -> void:
	_on = true
	_hovered = self
	hover_t = 1.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit()
		accept_event()


## The card's shape in local coordinates at hover amount t (default: now).
func _shape_rect(t := -1.0) -> Rect2:
	if t < 0.0:
		t = hover_t
	var w := REST + GROW_W * t
	var h := REST + GROW_H * t
	var lift := LIFT * t + (14.0 if selected else 0.0)
	var cx := REST / 2.0 + pull_x * PULL * t
	var bottom := REST - lift
	return Rect2(cx - w / 2.0, bottom - h, w, h)


## Dead zone against flicker: a card pops out only when the pointer is well inside its resting
## octagon, then stays out while the pointer is anywhere over its resting spot or its fully
## popped shape (and the gap between them). While one card is out, the others ignore the pointer.
func _has_point(point: Vector2) -> bool:
	if _hovered != null and _hovered != self and is_instance_valid(_hovered):
		return false
	var rest := Rect2(Vector2.ZERO, size)
	if not _on:
		return rest.grow(-12.0).has_point(point)
	return rest.merge(_shape_rect(1.0)).grow(6.0).has_point(point)


func _exit_tree() -> void:
	if _hovered == self:
		_hovered = null


## Octagon with corners cut so that a square box gives a regular octagon.
static func octagon(centre: Vector2, w: float, h: float) -> PackedVector2Array:
	var c := minf(w, h) / (2.0 + sqrt(2.0))
	var x0 := centre.x - w / 2.0
	var x1 := centre.x + w / 2.0
	var y0 := centre.y - h / 2.0
	var y1 := centre.y + h / 2.0
	return PackedVector2Array([Vector2(x0 + c, y0), Vector2(x1 - c, y0), Vector2(x1, y0 + c), Vector2(x1, y1 - c),
		Vector2(x1 - c, y1), Vector2(x0 + c, y1), Vector2(x0, y1 - c), Vector2(x0, y0 + c)])


func _draw() -> void:
	var card := CardDB.get_card(card_id)
	var r := _shape_rect()
	var pts := octagon(r.get_center(), r.size.x, r.size.y)
	var accent := Session.accent(player)
	draw_set_transform_matrix(_tilt_xform())
	draw_colored_polygon(pts, FACE.lightened(0.06 * hover_t))
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, Color.BLACK, 9.0)   # distinct black outline outside the edge line
	var edge_col := accent if (selected or hover_t > 0.5) else EDGE
	draw_polyline(loop, edge_col, 5.0 if selected else (2.0 + 2.0 * hover_t))
	# Icon stays the same size; it rides at the top of the card.
	var icon_y := r.position.y + 14.0 + 10.0 * hover_t
	if icon:
		draw_texture_rect(icon, Rect2(r.get_center().x - ICON / 2.0, icon_y, ICON, ICON), false)
	var fs := 18 + int(4 * hover_t)
	var name_y := icon_y + ICON + 22.0
	draw_string(_font, Vector2(r.position.x, name_y), card.name, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, UiTheme.SOFT_WHITE)
	if archive:
		draw_string(_font, Vector2(r.position.x, name_y + 20.0), "Archive", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, Color(0.75, 0.75, 0.75))
	if hover_t <= 0.4:
		return
	# Popped out: offense and defense (or the card type) fade in.
	var a := clampf((hover_t - 0.4) / 0.6, 0.0, 1.0)
	var stats_y := r.end.y - 78.0
	if card.type == "unit":
		_stat_box(Vector2(r.get_center().x - 38.0, stats_y), "OFF", card.off, a)
		_stat_box(Vector2(r.get_center().x + 38.0, stats_y), "DEF", card.def, a)
	else:
		draw_string(_font, Vector2(r.position.x, stats_y + 6.0), card.type.capitalize(), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, Color(UiTheme.SOFT_WHITE, a))


func _stat_box(c: Vector2, label: String, value: int, a: float) -> void:
	var pts := octagon(c, 62.0, 62.0)
	draw_colored_polygon(pts, Color(UiTheme.SOFT_WHITE, a))
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, Color(0, 0, 0, a), 3.0)
	draw_string(_font, Vector2(c.x - 31.0, c.y - 6.0), label, HORIZONTAL_ALIGNMENT_CENTER, 62.0, 15, Color(0.1, 0.1, 0.1, a))
	draw_string(_font, Vector2(c.x - 31.0, c.y + 20.0), str(value), HORIZONTAL_ALIGNMENT_CENTER, 62.0, 26, Color(0.1, 0.1, 0.1, a))
