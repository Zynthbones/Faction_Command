class_name HexStyleBox
extends StyleBox
## A box with its corners cut off (a long hexagon / octagon), per the visual rules:
## no plain rectangles and no curves.

var fill := Color(0.12, 0.12, 0.13)
var edge := Color(0.9, 0.9, 0.9)
var edge_width := 2.0
var cut := 12.0


func _init(p_fill := Color(0.12, 0.12, 0.13), p_edge := Color(0.9, 0.9, 0.9), p_width := 2.0, p_cut := 12.0, margin := 14.0) -> void:
	fill = p_fill
	edge = p_edge
	edge_width = p_width
	cut = p_cut
	content_margin_left = margin + 4
	content_margin_right = margin + 4
	content_margin_top = margin * 0.6
	content_margin_bottom = margin * 0.6


static func points(rect: Rect2, p_cut: float) -> PackedVector2Array:
	var c := minf(p_cut, minf(rect.size.x, rect.size.y) / 2.0)
	var p := rect.position
	var s := rect.size
	return PackedVector2Array([
		p + Vector2(c, 0), p + Vector2(s.x - c, 0), p + Vector2(s.x, c), p + Vector2(s.x, s.y - c),
		p + Vector2(s.x - c, s.y), p + Vector2(c, s.y), p + Vector2(0, s.y - c), p + Vector2(0, c)])


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var pts := points(rect, cut)
	if fill.a > 0.0:
		RenderingServer.canvas_item_add_polygon(to_canvas_item, pts, PackedColorArray([fill]))
	if edge_width > 0.0 and edge.a > 0.0:
		var loop := pts.duplicate()
		loop.append(pts[0])
		RenderingServer.canvas_item_add_polyline(to_canvas_item, loop, PackedColorArray([edge]), edge_width, true)
