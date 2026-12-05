extends RefCounted

const LAYOUTS := preload("res://scripts/chapter2_slice_catalog.gd").LAYOUTS
const WALL := Color("#211c23")
const IRON := Color("#38323b")
const RIM := Color("#6d5a56")

static var warm: Texture2D
static var cool: Texture2D

static func draw_background(canvas: Node2D, layout: StringName, exit_x: float) -> void:
	if warm == null:
		warm = load("res://assets/chapter2/forge_background_v1.png") as Texture2D
		cool = load("res://assets/chapter2/cooling_court_v1.png") as Texture2D
	var tint := Color.WHITE
	match layout:
		&"bridge", &"chain", &"walkway":
			tint = Color("#c6c6d9")
		&"cross_bridge":
			tint = Color("#afbdc5")
		&"tribute_altar":
			tint = Color("#ba8da1")
		&"boss_threshold":
			tint = Color("#ae9ba0")
	var backdrop := cool if layout in [&"court", &"water_market"] else warm
	canvas.draw_texture_rect(backdrop, Rect2(0, 0, 1280, 720), false, tint)
	match layout:
		&"cross_bridge":
			_draw_bridge_ironwork(canvas)
		&"tribute_altar":
			_draw_tribute_altar(canvas)
		&"water_market":
			_draw_market_stall(canvas)
		&"boss_threshold":
			_draw_threshold(canvas, exit_x)

static func _draw_bridge_ironwork(canvas: Node2D) -> void:
	for surface: Rect2 in (LAYOUTS[&"cross_bridge"] as Array).slice(1):
		for x: float in [surface.position.x + 20.0, surface.end.x - 20.0]:
			canvas.draw_line(Vector2(x, 0), Vector2(x, surface.position.y), Color("#2b272d"), 5.0)
			canvas.draw_line(Vector2(x + 1.0, 0), Vector2(x + 1.0, surface.position.y), Color("#56505a"), 1.0)
			for y in range(42, int(surface.position.y), 44):
				canvas.draw_rect(Rect2(x - 4.0, y, 8.0, 6.0), Color("#534b52"), false, 1.5)
		# Iron braces stop at the platform face and never look like another tread.
		var center := surface.get_center().x
		var joint := Vector2(center, surface.end.y + 26.0)
		canvas.draw_polyline(PackedVector2Array([surface.position + Vector2(26.0, 22.0), joint, Vector2(surface.end.x - 26.0, surface.position.y + 22.0)]), IRON, 7.0, true)
		canvas.draw_circle(joint, 5.0, RIM)

static func _draw_tribute_altar(canvas: Node2D) -> void:
	var origin := Vector2(886.0, 545.0)
	var silhouette := PackedVector2Array([
		origin + Vector2(-105.0, 0.0), origin + Vector2(-92.0, -44.0),
		origin + Vector2(-58.0, -58.0), origin + Vector2(-58.0, -144.0),
		origin + Vector2(0.0, -185.0), origin + Vector2(58.0, -144.0),
		origin + Vector2(58.0, -58.0), origin + Vector2(92.0, -44.0),
		origin + Vector2(105.0, 0.0),
	])
	canvas.draw_colored_polygon(silhouette, WALL)
	silhouette.append(silhouette[0])
	canvas.draw_polyline(silhouette, RIM, 2.0, true)
	var medallion := origin + Vector2(0.0, -102.0)
	canvas.draw_circle(medallion, 32.0, Color("#513339"))
	canvas.draw_arc(medallion, 32.0, 0.0, TAU, 36, Color("#9b6763"), 2.0, true)
	var rune := PackedVector2Array([
		medallion + Vector2(0.0, -20.0), medallion + Vector2(11.0, -5.0),
		medallion + Vector2(0.0, 19.0), medallion + Vector2(-11.0, -5.0),
	])
	canvas.draw_colored_polygon(rune, Color("#bf8273"))
	for direction in [-1.0, 1.0]:
		var lamp := origin + Vector2(120.0 * direction, -29.0)
		canvas.draw_circle(lamp, 27.0, Color(0.72, 0.26, 0.28, 0.12))
		canvas.draw_line(lamp + Vector2(-6.0, 0.0), lamp + Vector2(6.0, 0.0), Color("#af6a56"), 3.0)
		canvas.draw_line(lamp + Vector2(0.0, 2.0), lamp + Vector2(0.0, 25.0), IRON, 5.0)

static func _draw_market_stall(canvas: Node2D) -> void:
	var canopy := PackedVector2Array([
		Vector2(808.0, 461.0), Vector2(836.0, 426.0), Vector2(1020.0, 426.0),
		Vector2(1048.0, 461.0), Vector2(1042.0, 472.0), Vector2(814.0, 472.0),
	])
	for x in [825.0, 1032.0]:
		canvas.draw_line(Vector2(x, 450.0), Vector2(x, 550.0), Color("#2a373d"), 8.0)
		canvas.draw_line(Vector2(x + 2.0, 461.0), Vector2(x + 2.0, 550.0), Color("#6c7171"), 1.5)
	canvas.draw_colored_polygon(canopy, Color("#2b4953"))
	canvas.draw_polyline(PackedVector2Array([canopy[0], canopy[1], canopy[2], canopy[3]]), Color("#799091"), 2.0, true)
	for column in range(5):
		var x := 826.0 + float(column) * 45.0
		canvas.draw_line(Vector2(x + 15.0, 428.0), Vector2(x, 463.0), Color("#50717b"), 2.0)
		canvas.draw_line(Vector2(x, 470.0), Vector2(x + 20.0, 470.0), Color("#a48a67"), 2.0)
	for x in [869.0, 986.0]:
		var lamp := Vector2(x, 491.0)
		canvas.draw_line(lamp - Vector2(0.0, 20.0), lamp, Color("#615d55"), 2.0)
		canvas.draw_circle(lamp, 21.0, Color(0.83, 0.6, 0.34, 0.15))
		canvas.draw_rect(Rect2(lamp - Vector2(4.0, 4.0), Vector2(8.0, 12.0)), Color("#b09563"))

static func _draw_threshold(canvas: Node2D, exit_x: float) -> void:
	var foot := Vector2(exit_x, 620.0)
	var stone := PackedVector2Array([
		foot + Vector2(-58, 0), foot + Vector2(-58, -182), foot + Vector2(-49, -216),
		foot + Vector2(-29, -239), foot + Vector2(0, -263), foot + Vector2(29, -239),
		foot + Vector2(49, -216), foot + Vector2(58, -182), foot + Vector2(58, 0),
	])
	var recess := PackedVector2Array([
		foot + Vector2(-40, 0), foot + Vector2(-40, -176), foot + Vector2(-31, -204),
		foot + Vector2(0, -236), foot + Vector2(31, -204), foot + Vector2(40, -176),
		foot + Vector2(40, 0),
	])
	canvas.draw_colored_polygon(stone, Color("#2e2727"))
	canvas.draw_colored_polygon(recess, Color("#171419"))
	canvas.draw_polyline(stone, Color("#4b3b34"), 3.0, true)
	canvas.draw_polyline(recess, Color("#645043"), 2.0, true)
	for row in range(1, 8):
		var y := -24.0 * row
		for side: float in [-1.0, 1.0]:
			canvas.draw_line(foot + Vector2(57.0 * side, y), foot + Vector2(41.0 * side, y - 2.0), Color("#191418"), 2.0)
			canvas.draw_line(foot + Vector2(53.0 * side, y + 2.0), foot + Vector2(42.0 * side, y + 1.0), Color("#503b32"), 1.0)
	for x: float in [-29.0, -14.0, 0.0, 14.0, 29.0]:
		canvas.draw_line(foot + Vector2(x, -175.0), foot + Vector2(x, 0.0), Color("#272126"), 3.0)
	var seal := foot + Vector2(0.0, -157.0)
	canvas.draw_circle(seal, 22.0, WALL)
	canvas.draw_arc(seal, 22.0, 0.0, TAU, 36, Color("#725747"), 2.0, true)
	for angle in [PI / 4.0, PI * 0.75]:
		var arm := Vector2.from_angle(angle) * 11.0
		canvas.draw_line(seal - arm, seal + arm, Color("#a07a5a"), 3.0, true)
