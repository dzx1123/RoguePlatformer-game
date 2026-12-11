extends Node2D

signal sound_requested(cue: StringName, is_boss: bool)

const WARNING := 0.72
const FLIGHT := 0.80
const BLAST_RADIUS := 44.0
const IMPACT_LINGER := 0.25
const SURFACE_OFFSET := 12.0
var origin := Vector2.ZERO
var landing := Vector2.ZERO
var landing_surface_y := INF
var target: Node2D
var caster: Node2D:
	set(value):
		caster = value
		_has_caster = value != null
var age := 0.0
var impacted := false
var damage := 12
var fired_by_boss := false
var _has_caster := false

func _ready() -> void:
	sound_requested.emit(&"forge_ember_warning", fired_by_boss)

func set_landing_on_surface(surface_point: Vector2) -> void:
	landing_surface_y = surface_point.y
	landing = surface_point - Vector2(0, SURFACE_OFFSET)

func _blast_contains(point: Vector2) -> bool:
	return point.y <= landing_surface_y and point.distance_squared_to(landing) <= BLAST_RADIUS * BLAST_RADIUS

func advance(delta: float) -> void:
	if is_queued_for_deletion():
		return
	# The warning belongs to its caster. After release, the ember keeps its flight.
	# Boss embers have no attached caster and are cleared by the boss's phase logic.
	if age < WARNING and _has_caster:
		if not is_instance_valid(caster) or caster.is_queued_for_deletion() or caster._is_defeated or caster.get_current_health() <= 0:
			hide()
			queue_free()
			return
		if caster.get_hitstop_remaining() > 0.0:
			return
		if age + delta >= WARNING:
			origin = to_local(caster.get_ember_release_point())
	if age < WARNING and age + delta >= WARNING:
		sound_requested.emit(&"forge_ember_release", fired_by_boss)
	age += delta
	if age >= WARNING + FLIGHT and not impacted:
		impacted = true
		sound_requested.emit(&"forge_ember_impact", fired_by_boss)
		if is_instance_valid(target) and _blast_contains(to_local(target.global_position)):
			target.receive_enemy_attack(to_global(landing), damage, &"ember_impact")
	if age >= WARNING + FLIGHT + IMPACT_LINGER:
		queue_free()
	queue_redraw()

func _draw() -> void:
	if impacted:
		var remaining := 1.0 - clampf((age - WARNING - FLIGHT) / IMPACT_LINGER, 0.0, 1.0)
		draw_ground_danger(self, landing, landing_surface_y, BLAST_RADIUS, Color("#ff8856", remaining), 1.0, 0.28)
		return

	var flight_started := age >= WARNING
	var color := Color("#fff0b3") if flight_started else Color("#ffcf78")
	var progress := clampf(age / (WARNING + FLIGHT), 0.0, 1.0)
	draw_ground_danger(self, landing, landing_surface_y, BLAST_RADIUS, color, progress, 0.09)
	for axis in [Vector2.UP, Vector2.RIGHT, Vector2.LEFT]:
		draw_line(landing + axis * (BLAST_RADIUS - 7.0), landing + axis * BLAST_RADIUS, color, 2.0, true)
	var cross := PackedVector2Array([landing + Vector2(-8, 0), landing + Vector2(0, -8), landing + Vector2(8, 0), landing + Vector2(0, 8), landing + Vector2(-8, 0)])
	draw_polyline(cross, color, 2.0, true)
	if flight_started:
		var t := clampf((age - WARNING) / FLIGHT, 0.0, 1.0)
		var ball := origin.lerp(landing, t) + Vector2(0, -130 * sin(PI * t))
		draw_circle(ball, 10, Color("#ff7534"))
		draw_circle(ball, 5, Color("#ffe2a0"))

static func draw_ground_danger(canvas: Node2D, center: Vector2, floor_y: float, radius: float, color: Color, progress: float, fill: float) -> void:
	var below_center := asin(clampf((floor_y - center.y) / radius, -1.0, 1.0))
	var start := PI - below_center
	var end := TAU + below_center
	var outline := PackedVector2Array()
	for index in range(41):
		outline.append(center + Vector2.from_angle(lerpf(start, end, index / 40.0)) * radius)
	canvas.draw_colored_polygon(outline, Color(color, color.a * fill))
	canvas.draw_polyline(outline, Color(0.19, 0.10, 0.09, color.a * 0.85), 5.0, true)
	canvas.draw_polyline(outline, Color(color, color.a * 0.60), 1.5, true)
	canvas.draw_line(outline[0], outline[-1], Color(color, color.a * 0.65), 1.5, true)
	if progress > 0.0:
		canvas.draw_arc(center, radius, start, lerpf(start, end, progress), 40, color, 3.0, true)
