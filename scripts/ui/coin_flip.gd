class_name CoinFlip
extends Control
## Start-of-match coin flip: a hexagonal coin spins (white and black faces), lands on the
## player who goes first, then fades. Emits finished.

signal finished

var result := 0
var _t := 0.0
var _label := ""
const SPIN := 1.6


func play(first: int) -> void:
	result = first
	_t = 0.0
	visible = true
	modulate.a = 1.0
	_label = ""
	set_process(true)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_process(false)


func _process(d: float) -> void:
	_t += d
	if _t >= SPIN and _label == "":
		_label = "%s goes first" % ("White" if result == 0 else "Black")
	if _t >= SPIN + 1.0:
		set_process(false)
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.3)
		tw.tween_callback(func(): visible = false; finished.emit())
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.05, 0.85))
	var c := size / 2.0
	var r := 120.0
	# Spin slows down and stops on the result's face.
	var k := clampf(_t / SPIN, 0.0, 1.0)
	var turns := 6.0 + (0.5 if result == 1 else 0.0)
	var phase := (1.0 - pow(1.0 - k, 3.0)) * turns * TAU
	var w := cos(phase)
	var face_white := w >= 0.0
	var pts := PackedVector2Array()
	for i in 6:
		var a := TAU * i / 6.0
		pts.append(c + Vector2(cos(a) * r * absf(w), sin(a) * r - (1.0 - absf(w)) * 0.0))
	if absf(w) > 0.02:
		draw_colored_polygon(pts, Color.WHITE if face_white else Color.BLACK)
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, Color.BLACK if face_white else Color.WHITE, 4.0)
	if _label != "":
		var f := get_theme_default_font()
		draw_string(f, Vector2(0, c.y + r + 90), _label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 52, Color.WHITE)
