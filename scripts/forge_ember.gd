extends Node2D

const WARNING := 0.72
const FLIGHT := 0.80
const BLAST_RADIUS := 44.0
const IMPACT_LINGER := 0.25
var origin := Vector2.ZERO
var landing := Vector2.ZERO
var target: Node2D
var caster: Node2D:
	set(value):
		caster = value
		_has_caster = value != null
var age := 0.0
var impacted := false
var damage := 12
var _has_caster := false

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
			origin = caster.get_ember_release_point()
			caster.sound_requested.emit(&"spit", caster.is_boss())
	age += delta
	if age >= WARNING + FLIGHT and not impacted:
		impacted = true
		if is_instance_valid(target) and target.global_position.distance_to(landing) <= BLAST_RADIUS:
			target.receive_enemy_attack(landing, damage, &"ember_impact")
	if age >= WARNING + FLIGHT + IMPACT_LINGER:
		queue_free()
	queue_redraw()

func _draw() -> void:
	if impacted:
		var remaining := 1.0 - clampf((age - WARNING - FLIGHT) / IMPACT_LINGER, 0.0, 1.0)
		var impact := Color("#ff8856")
		draw_circle(landing, BLAST_RADIUS, Color(impact, remaining * 0.28), true, -1, true)
		draw_arc(landing, BLAST_RADIUS, 0, TAU, 40, Color(impact, remaining), 3.0, true)
		return

	var flight_started := age >= WARNING
	var color := Color("#fff0b3") if flight_started else Color("#ffcf78")
	var progress := clampf(age / (WARNING + FLIGHT), 0.0, 1.0)
	draw_circle(landing, BLAST_RADIUS, Color(color, 0.07), true, -1, true)
	draw_arc(landing, BLAST_RADIUS, 0, TAU, 40, Color("#301a17"), 5.0, true)
	draw_arc(landing, BLAST_RADIUS, 0, TAU, 40, Color(color, 0.55), 1.5, true)
	if progress > 0.0:
		draw_arc(landing, BLAST_RADIUS, -PI * 0.5, -PI * 0.5 + TAU * progress, 40, color, 3.0, true)
	for axis in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		draw_line(landing + axis * (BLAST_RADIUS - 7.0), landing + axis * BLAST_RADIUS, color, 2.0, true)
	var cross := PackedVector2Array([landing + Vector2(-8, 0), landing + Vector2(0, -8), landing + Vector2(8, 0), landing + Vector2(0, 8), landing + Vector2(-8, 0)])
	draw_polyline(cross, color, 2.0, true)
	if flight_started:
		var t := clampf((age - WARNING) / FLIGHT, 0.0, 1.0)
		var ball := origin.lerp(landing, t) + Vector2(0, -130 * sin(PI * t))
		draw_circle(ball, 10, Color("#ff7534"))
		draw_circle(ball, 5, Color("#ffe2a0"))
