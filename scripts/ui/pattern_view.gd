class_name PatternView
extends Control
## Small 5x5 diagram of a unit's pattern, using the board icons:
## hexagon = move, triangle = attack, six-point star = both. Slides are lines ending in the icon.

var pattern: Array = []
var accent := Color("00f0ff")
var team := 0      # whose colour the move hexagons use (white or black)


static func shape(kind: String, center: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if kind == "b":
		for i in 12:
			var a := PI * i / 6.0 - PI / 2
			pts.append(center + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.55))
	else:
		var n := 6 if kind == "m" else 3
		for i in n:
			var a := TAU * i / n - PI / 2
			pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts


func _draw() -> void:
	var cs := minf(size.x, size.y) / 5.0
	var o := (size - Vector2(cs * 5, cs * 5)) / 2.0
	for y in 5:
		for x in 5:
			draw_rect(Rect2(o + Vector2(x * cs, y * cs), Vector2(cs, cs)), Color(0.93, 0.92, 0.9) if (x + y) % 2 == 0 else Color(0.78, 0.78, 0.78))
	var center := o + Vector2(2.5 * cs, 2.5 * cs)
	var sq := PackedVector2Array([center + Vector2(-1, -1) * cs * 0.2, center + Vector2(1, -1) * cs * 0.2,
		center + Vector2(1, 1) * cs * 0.2, center + Vector2(-1, 1) * cs * 0.2])
	draw_colored_polygon(sq, Color.BLACK)
	var sq_loop := sq.duplicate()
	sq_loop.append(sq[0])
	draw_polyline(sq_loop, Color.WHITE, 2.0)
	# Outline around the whole grid.
	draw_rect(Rect2(o, Vector2(cs * 5, cs * 5)), Color.BLACK, false, 3.0)
	for e in pattern:
		var d := Vector2(e[2], -e[3])
		var p := center + d * cs
		if e[1] == "s":
			p = center + d * cs * 2.0
			draw_line(center + d * cs * 0.45, p, Color.BLACK, 3.0)
		var pts := shape(e[0], p, cs * 0.3)
		var fill := Board3D._team(team)
		var edge := Board3D._team(1 - team)
		draw_colored_polygon(pts, fill)
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, edge, 2.5)
