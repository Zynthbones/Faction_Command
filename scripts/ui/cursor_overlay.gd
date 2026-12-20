class_name CursorOverlay
extends Control
## Desktop cursor: two short bars above and below a centre dot, drawn twice on top of each other.
## On select, the two copies turn 90 degrees in opposite directions (briefly an X of four bars)
## and meet again left and right of the dot. Deselect or confirm turns them back.

var team := 0              # 0 white bars with black outline, 1 the reverse
var selected := false:
	set(v):
		if v != selected:
			selected = v
			var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(self, "angle", PI / 2 if v else 0.0, 0.22)
var angle := 0.0:
	set(v):
		angle = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	z_index = 100
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(_d: float) -> void:
	position = get_global_mouse_position()
	queue_redraw()


func _draw() -> void:
	var fill := Color.WHITE if team == 0 else Color.BLACK
	var edge := Color.BLACK if team == 0 else Color.WHITE
	for a in [angle, -angle]:
		for side in [-1.0, 1.0]:
			_bar(Vector2(0, 11 * side).rotated(a), a, fill, edge)
	var dot := PackedVector2Array([Vector2(-2.5, -2.5), Vector2(2.5, -2.5), Vector2(2.5, 2.5), Vector2(-2.5, 2.5)])
	_poly(dot, fill, edge)


func _bar(center: Vector2, a: float, fill: Color, edge: Color) -> void:
	var pts := PackedVector2Array()
	for p in [Vector2(-2, -6), Vector2(2, -6), Vector2(2, 6), Vector2(-2, 6)]:
		pts.append(center + p.rotated(a))
	_poly(pts, fill, edge)


func _poly(pts: PackedVector2Array, fill: Color, edge: Color) -> void:
	draw_colored_polygon(pts, fill)
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, edge, 1.5)
