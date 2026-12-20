class_name ShadowEdge
extends Node2D
## A second border offset down-right, drawn behind its parent so only the part where a
## shadow would fall shows. It is filled with a slowly drifting two-colour checker.

const OFFSET := Vector2(4, 4)
const WIDTH := 3.0
const SHADER := preload("res://shaders/shadow_edge.gdshader")

## Returns an Array of PackedVector2Array outlines in the parent's local coordinates.
## Empty: use the parent's HexStyleBox shape.
var shape_fn: Callable
## -1: both players' accents (UI). 0 or 1: that player's accent and soft white (cards).
var player := -1
## Special cards: a wider border with a bright band sweeping along it now and then.
var shimmer := false


func _init() -> void:
	show_behind_parent = true
	material = ShaderMaterial.new()
	material.shader = SHADER


func _ready() -> void:
	var p := get_parent()
	if p is CanvasItem:
		(p as CanvasItem).draw.connect(queue_redraw)
	_set_colors()


func _process(_dt: float) -> void:
	_set_colors()


func _set_colors() -> void:
	var m := material as ShaderMaterial
	if player < 0:
		m.set_shader_parameter("col_a", Session.accent(0))
		m.set_shader_parameter("col_b", Session.accent(1))
	else:
		m.set_shader_parameter("col_a", Session.accent(player))
		m.set_shader_parameter("col_b", UiTheme.SOFT_WHITE)
	m.set_shader_parameter("shimmer", 1.0 if shimmer else 0.0)


func _draw() -> void:
	var shapes: Array = shape_fn.call() if shape_fn.is_valid() else _box_shape()
	for pts: PackedVector2Array in shapes:
		var loop := PackedVector2Array()
		for v in pts:
			loop.append(v + OFFSET)
		if loop.is_empty():
			continue
		loop.append(loop[0])
		draw_polyline(loop, Color.WHITE, WIDTH + (3.0 if shimmer else 0.0))


## The parent's cut-corner box, if it draws one.
func _box_shape() -> Array:
	var c := get_parent() as Control
	if c == null or not c.visible:
		return []
	var sb: StyleBox = null
	if c is Button:
		var b := c as Button
		if b.flat or b.disabled:
			return []
		sb = b.get_theme_stylebox("normal")
	elif c is PanelContainer or c is Panel:
		sb = c.get_theme_stylebox("panel")
	if not (sb is HexStyleBox):
		return []
	var hs := sb as HexStyleBox
	if hs.fill.a < 0.9:
		return []
	return [HexStyleBox.points(Rect2(Vector2.ZERO, c.size), hs.cut)]
