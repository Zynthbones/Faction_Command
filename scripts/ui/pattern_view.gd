class_name PatternView
extends Control
## Small 5x5 diagram of a unit's movement pattern, like the hand drawings:
## blue = move, red = attack, both = purple. Squares are jumps, arrows are slides.

const MOVE := Color("2f6fd6")
const ATTACK := Color("d0453a")
const BOTH := Color("8a3fc2")

var pattern: Array = []

func _draw() -> void:
	var cs := minf(size.x, size.y) / 5.0
	var o := (size - Vector2(cs * 5, cs * 5)) / 2.0
	for y in 5:
		for x in 5:
			draw_rect(Rect2(o + Vector2(x * cs, y * cs), Vector2(cs, cs)), Color("e9dfc9") if (x + y) % 2 == 0 else Color("b69e7a"))
	var center := o + Vector2(2.5 * cs, 2.5 * cs)
	draw_circle(center, cs * 0.3, Color("ffd400"))
	for e in pattern:
		var col: Color = MOVE if e[0] == "m" else (ATTACK if e[0] == "a" else BOTH)
		var d := Vector2(e[2], -e[3])
		if e[1] == "j":
			var p := center + d * cs
			if e[0] == "a":
				draw_line(p - Vector2(cs, cs) * 0.25, p + Vector2(cs, cs) * 0.25, col, 4.0)
				draw_line(p + Vector2(-cs, cs) * 0.25, p + Vector2(cs, -cs) * 0.25, col, 4.0)
			else:
				draw_arc(p, cs * 0.28, 0, TAU, 24, col, 4.0)
				if e[0] == "b":
					draw_line(p - Vector2(cs, cs) * 0.2, p + Vector2(cs, cs) * 0.2, ATTACK, 3.0)
		else:
			var a := center + d * cs * 0.6
			var b := center + d * cs * 2.2
			draw_line(a, b, col, 4.0)
			var dir := (b - a).normalized()
			draw_line(b, b - dir.rotated(0.5) * cs * 0.3, col, 4.0)
			draw_line(b, b - dir.rotated(-0.5) * cs * 0.3, col, 4.0)
