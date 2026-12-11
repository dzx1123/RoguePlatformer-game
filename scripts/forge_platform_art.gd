extends RefCounted

const BASALT := {
	"frame": Color("#171315"), "body": Color("#332522"), "tread": Color("#625047"),
	"edge": Color("#c69a6d"), "seam": Color("#877060"),
	"even": Color("#40302a"), "odd": Color("#2a2223"),
	"underside": Color("#241d1e"), "brace": Color("#583528"),
}
const COOL := {
	"frame": Color("#121b24"), "body": Color("#243945"), "tread": Color("#41606d"),
	"edge": Color("#94b3ab"), "seam": Color("#637c84"),
	"even": Color("#2b414c"), "odd": Color("#233642"),
	"underside": Color("#202f39"), "brace": Color("#4a6673"),
}
const IRON := {
	"frame": Color("#19191e"), "body": Color("#303139"), "tread": Color("#545359"),
	"edge": Color("#c1a58a"), "seam": Color("#847971"),
	"even": Color("#37373d"), "odd": Color("#2a2a31"),
	"underside": Color("#26272d"), "brace": Color("#6b5c53"),
}

## Chapter-two basalt masonry. Decoration never changes the walkable surface.
static func draw_platform(canvas: Node2D, rect: Rect2, style: StringName = &"basalt") -> void:
	var height := minf(rect.size.y, 720.0 - rect.position.y)
	if height <= 0.0:
		return
	var palette := BASALT
	match style:
		&"cool": palette = COOL
		&"iron", &"walkway_descent": palette = IRON
	var p := rect.position
	var width := rect.size.x
	canvas.draw_rect(Rect2(p, Vector2(width, height)), palette.frame)
	canvas.draw_rect(Rect2(p + Vector2(2, 7), Vector2(width - 4, maxf(0, height - 7))), palette.body)
	# Broad, cooled tread reads as solid footing above the ember seams.
	canvas.draw_rect(Rect2(p, Vector2(width, minf(7, height))), palette.tread)
	canvas.draw_line(p + Vector2(0, 1), p + Vector2(width, 1), palette.edge, 2)
	canvas.draw_line(p + Vector2(2, 7), p + Vector2(width - 2, 7), Color("#100f12"), 2)
	for i in range(int(ceil(width / 46.0))):
		var x := float(i) * 46.0
		var span := minf(43.0, width - x - 3.0)
		if span <= 0:
			continue
		var shade: Color = palette.even if i % 2 == 0 else palette.odd
		canvas.draw_rect(Rect2(p + Vector2(x + 2, 10), Vector2(span, maxf(1, height - 13))), shade)
		canvas.draw_line(p + Vector2(x + 8, 3), p + Vector2(minf(width - 2, x + 30), 3), palette.seam, 1)
		if height >= 20 and span >= 25:
			if style == &"basalt":
				_draw_crack(canvas, p + Vector2(x, 0), height)
			else:
				canvas.draw_circle(p + Vector2(x + 24, 15), 2.0, Color(palette.edge, 0.65))
	if style == &"walkway_descent":
		# Keep the drop-through tread visible after the tutorial arrow fades.
		canvas.draw_rect(Rect2(p + Vector2(14, 0), Vector2(40, 7)), Color("#526669"))
		canvas.draw_line(p + Vector2(14, 1), p + Vector2(54, 1), Color("#a7c0ba"), 2.0)
	if rect.size.y < 100:
		# Irregular cooled-rock underside replaces the blue ornamental corbels.
		for i in range(int(ceil(width / 38.0))):
			var x := float(i) * 38.0
			var right := minf(width, x + 38)
			var depth := 9.0 + float((i * 7 + int(p.x)) % 13)
			var points := PackedVector2Array([
				p + Vector2(x, height - 1), p + Vector2(right, height - 1),
				p + Vector2(lerpf(x, right, 0.72), height + depth * 0.7),
				p + Vector2(lerpf(x, right, 0.30), height + depth),
			])
			canvas.draw_colored_polygon(points, palette.underside)
			canvas.draw_line(points[0] + Vector2(5, 0), points[3], palette.brace, 1)

static func draw_furnace_waiting_lane(canvas: Node2D, edges: Vector2, floor_y: float) -> void:
	var rail := Rect2(edges.x, floor_y, edges.y - edges.x, 10.0)
	var edge := Color("#91b7af")
	canvas.draw_rect(rail, Color("#2c3d40"))
	canvas.draw_line(rail.position, Vector2(rail.end.x, floor_y), edge, 2.0)
	for x in [rail.position.x + 5.0, rail.end.x - 5.0]:
		canvas.draw_circle(Vector2(x, floor_y + 5.0), 2.0, edge)

static func _draw_crack(canvas: Node2D, p: Vector2, height: float) -> void:
	var crack := PackedVector2Array([
		p + Vector2(18, 10), p + Vector2(25, 15),
		p + Vector2(20, minf(height - 3, 23)), p + Vector2(29, height - 2),
	])
	canvas.draw_polyline(crack, Color(0.85, 0.20, 0.035, 0.18), 7, true)
	canvas.draw_polyline(crack, Color("#9c3920"), 3, true)
	canvas.draw_polyline(crack, Color("#e57b35"), 1, true)
