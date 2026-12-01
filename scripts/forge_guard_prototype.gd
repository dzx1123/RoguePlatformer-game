extends "res://scripts/forge_caster_prototype.gd"

enum ChargeState { WAIT, WINDUP, CHARGE, RECOVER }
var charge_state := ChargeState.WAIT
var state_time := 0.8
var charge_facing := 1.0
var hit_this_charge := false
var lane_left := 490.0
var lane_right := 630.0
const CHARGE_SPEED := 300.0
const CHARGE_CONTACT_REACH := Vector2(40.0, 44.0)
const WINDUP_DURATION := 0.8
const CHARGE_DURATION := 0.4
const RECOVERY_DURATION := 1.1

func get_charge_warning_rect() -> Rect2:
	var endpoint := clampf(position.x + charge_facing * CHARGE_SPEED * CHARGE_DURATION, lane_left, lane_right)
	# Include the contact reach beyond the body's travel, in local draw coordinates.
	var start := minf(position.x, endpoint) - position.x - CHARGE_CONTACT_REACH.x
	return Rect2(start, -CHARGE_CONTACT_REACH.y, absf(endpoint - position.x) + CHARGE_CONTACT_REACH.x * 2, CHARGE_CONTACT_REACH.y * 2)

func _physics_process(delta: float) -> void:
	if _is_defeated:
		super._physics_process(delta)
		return
	if _consume_forge_hitstop(delta):
		return
	_hurt_remaining = maxf(0, _hurt_remaining - delta)
	_hurt_invulnerability_remaining = maxf(0, _hurt_invulnerability_remaining - delta)
	velocity.y += 1800 * delta
	velocity.x = 0
	if not is_instance_valid(_target) or _target.is_dead():
		charge_state = ChargeState.WAIT
		state_time = 0.8
	else:
		state_time -= delta
		match charge_state:
			ChargeState.WAIT:
				velocity.x = _walk_velocity(lane_left, lane_right, 72)
				if state_time <= 0 and absf(_target.position.y - position.y) < 90 and absf(_target.position.x - position.x) < 240:
					charge_facing = 1.0 if _target.position.x >= position.x else -1.0
					charge_state = ChargeState.WINDUP
					velocity.x = 0
					state_time = WINDUP_DURATION
			ChargeState.WINDUP:
				if _hurt_remaining > 0:
					_begin_recovery()
				elif state_time <= 0:
					charge_state = ChargeState.CHARGE
					sound_requested.emit(&"goblin_attack", is_boss())
					state_time = CHARGE_DURATION
					hit_this_charge = false
			ChargeState.CHARGE:
				velocity.x = charge_facing * CHARGE_SPEED
				if state_time <= 0 or (charge_facing < 0 and position.x <= lane_left) or (charge_facing > 0 and position.x >= lane_right):
					_begin_recovery()
			ChargeState.RECOVER:
				if state_time <= 0:
					charge_state = ChargeState.WAIT
					state_time = 0.8
	velocity.x = clampf(velocity.x, (lane_left - position.x) / maxf(delta, 0.001), (lane_right - position.x) / maxf(delta, 0.001))
	move_and_slide()
	if charge_state == ChargeState.CHARGE and not hit_this_charge and is_instance_valid(_target):
		var offset := (_target.position - position).abs()
		if offset.x < CHARGE_CONTACT_REACH.x and offset.y < CHARGE_CONTACT_REACH.y:
			hit_this_charge = true
			_target.receive_enemy_attack(position, _get_scaled_damage(16), &"forge_guard_charge")
	queue_redraw()

func _begin_recovery() -> void:
	charge_state = ChargeState.RECOVER
	state_time = RECOVERY_DURATION
	velocity.x = 0

func _visual_state() -> Dictionary:
	if _is_defeated:
		return _action_visual(3, MOTION.Clip.IDLE, 0.0, charge_facing)
	match charge_state:
		ChargeState.WINDUP:
			return _action_visual(1, MOTION.Clip.SHIELD_LIFT, 1.0 - state_time / WINDUP_DURATION, charge_facing)
		ChargeState.CHARGE:
			return _action_visual(2, MOTION.Clip.SHIELD_DRIVE, 1.0 - state_time / CHARGE_DURATION, charge_facing)
		ChargeState.RECOVER:
			var elapsed := RECOVERY_DURATION - state_time
			var pose := 2 if elapsed < 0.14 else 0
			return _action_visual(pose, MOTION.Clip.SHIELD_BRAKE, elapsed / 0.36, charge_facing)
	return _action_visual(0, MOTION.Clip.IDLE, 0.0, _art_facing())

func _draw() -> void:
	if charge_state == ChargeState.WINDUP and not _is_defeated:
		_draw_charge_warning(get_charge_warning_rect(), charge_facing, 1.0 - state_time / WINDUP_DURATION)
	_draw_actor(1)
	_draw_forge_health()
	if charge_state == ChargeState.RECOVER and not _is_defeated:
		var color := Color.WHITE if _hurt_remaining > 0 else Color("#8ddbcc")
		draw_string(ThemeDB.fallback_font, Vector2(-30, -75), "反击窗口", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)

func get_impact_height() -> float:
	return 106.0
