extends "res://scripts/forge_caster_prototype.gd"

enum State { WAIT, WARN, POUNCE, BURN, REST }
var state := State.WAIT
var remaining := 1.0
var direction := 1.0
var burn_spent := false
const LEFT := 500.0
const RIGHT := 780.0
const CROUCH_DURATION := 0.45
const POUNCE_DURATION := 0.45
const POUNCE_LIFT := 385.0
const POUNCE_DESCENT := 0.34
var lane_left := LEFT
var lane_right := RIGHT
const LANDING_WARNING := 0.30
const BURN_DURATION := 0.60
const BURN_RADIUS := 48.0
const BODY_FLOOR_OFFSET := 22.0
const GATHER_POSE_DURATION := 0.12
const LAND_POSE_DURATION := 0.13

func _ready() -> void:
	super._ready()
	_max_health = 36
	_current_health = 36

func _physics_process(delta: float) -> void:
	if _is_defeated:
		super._physics_process(delta)
		return
	if _consume_forge_hitstop(delta):
		return
	_hurt_remaining = maxf(0, _hurt_remaining - delta)
	_hurt_invulnerability_remaining = maxf(0, _hurt_invulnerability_remaining - delta)
	var previous_remaining := remaining
	remaining -= delta
	velocity.x = 0
	velocity.y += 1800 * delta
	if not is_instance_valid(_target) or _target.is_dead():
		state = State.WAIT
		remaining = 1.0
	else:
		match state:
			State.WAIT:
				velocity.x = _walk_velocity(lane_left, lane_right, 90)
				if absf(velocity.x) > 1:
					direction = signf(velocity.x)
				if remaining <= 0 and is_on_floor() and absf(_target.position.y - position.y) < 80 and absf(_target.position.x - position.x) < 240:
					direction = 1.0 if _target.position.x >= position.x else -1.0
					state = State.WARN
					velocity.x = 0
					remaining = CROUCH_DURATION
			State.WARN:
				if _hurt_remaining > 0:
					state = State.REST
					remaining = 0.9
				elif remaining <= 0:
					state = State.POUNCE
					sound_requested.emit(&"bite", is_boss())
					remaining = POUNCE_DURATION
					velocity.y = -POUNCE_LIFT
			State.POUNCE:
				velocity.x = direction * 340
			State.BURN:
				if remaining <= 0:
					state = State.REST
					remaining = 1.0
				else:
					if previous_remaining > BURN_DURATION and remaining <= BURN_DURATION:
						sound_requested.emit(&"forge_beetle_burn", false)
					_try_burn()
			State.REST:
				if remaining <= 0:
					state = State.WAIT
	velocity.x = clampf(velocity.x, (lane_left - position.x) / maxf(delta, 0.001), (lane_right - position.x) / maxf(delta, 0.001))
	move_and_slide()
	if state == State.POUNCE and is_on_floor():
		state = State.BURN
		velocity.x = 0
		remaining = LANDING_WARNING + BURN_DURATION
		burn_spent = false
		sound_requested.emit(&"forge_beetle_landing", false)
	queue_redraw()

func _try_burn() -> void:
	if state != State.BURN or remaining > BURN_DURATION or remaining <= 0 or _is_defeated or burn_spent or not is_instance_valid(_target) or _target.is_dead():
		return
	var target_point := to_local(_target.global_position)
	if target_point.y <= BODY_FLOOR_OFFSET and target_point.length_squared() < BURN_RADIUS * BURN_RADIUS:
		burn_spent = true
		_target.receive_enemy_attack(global_position, _get_scaled_damage(8), &"ember_beetle_burn")

func _visual_state() -> Dictionary:
	if _is_defeated:
		return _action_visual(3, MOTION.Clip.IDLE, 0.0, direction)
	match state:
		State.WARN:
			var elapsed := CROUCH_DURATION - remaining
			if elapsed < GATHER_POSE_DURATION:
				return _action_visual(0, MOTION.Clip.BEETLE_GATHER, elapsed / GATHER_POSE_DURATION, direction)
			return _action_visual(1, MOTION.Clip.BEETLE_CROUCH, inverse_lerp(GATHER_POSE_DURATION, CROUCH_DURATION, elapsed), direction)
		State.POUNCE:
			var elapsed := POUNCE_DURATION - remaining
			if elapsed >= POUNCE_DESCENT:
				return _action_visual(2, MOTION.Clip.BEETLE_TOUCHDOWN, inverse_lerp(POUNCE_DESCENT, POUNCE_DURATION, elapsed), direction)
			return _action_visual(2, MOTION.Clip.BEETLE_POUNCE, elapsed / POUNCE_DESCENT, direction)
		State.BURN:
			if remaining <= BURN_DURATION:
				return _action_visual(0, MOTION.Clip.IDLE, 0.0, direction)
			var elapsed := LANDING_WARNING + BURN_DURATION - remaining
			if elapsed < LAND_POSE_DURATION:
				return _action_visual(2, MOTION.Clip.BEETLE_LAND, elapsed / LAND_POSE_DURATION, direction)
			return _action_visual(2, MOTION.Clip.BEETLE_SPREAD, inverse_lerp(LAND_POSE_DURATION, LANDING_WARNING, elapsed), direction)
	return _action_visual(0, MOTION.Clip.IDLE, 0.0, direction)

func _draw() -> void:
	_draw_actor(2)
	if state == State.BURN and not _is_defeated:
		var warning := remaining > BURN_DURATION
		var ring_color := Color("#ffdf85") if warning else Color("#ff743c")
		if burn_spent:
			ring_color.a = 0.34
		var progress := clampf((LANDING_WARNING + BURN_DURATION - remaining) / LANDING_WARNING, 0.0, 1.0)
		EMBER.draw_ground_danger(self, Vector2.ZERO, BODY_FLOOR_OFFSET, BURN_RADIUS, ring_color, progress, 0.08 if warning else 0.20)
		if warning:
			draw_string(ThemeDB.fallback_font, Vector2(-30, -58), "即将灼烧", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ring_color)
	_draw_forge_health()

func get_impact_height() -> float:
	return 48.0
