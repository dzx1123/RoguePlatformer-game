extends "res://scripts/forge_caster_prototype.gd"

## The overseer owns the phase and attack clocks used by both damage and its poses.
signal ember_requested(origin: Vector2, target_position: Vector2)
signal hazards_cleared
signal overheat_started

enum State { IDLE, HAMMER_WARNING, HAMMER_HIT, BARRAGE, CHARGE_WARNING, CHARGE, RECOVER, SHIFT, PULSE_WARNING, PULSE_HIT }
enum Attack { HAMMER, BARRAGE, CHARGE, CORE_PULSE }
var state := State.IDLE
var remaining := 1.2
var phase := 1
var engaged := false
var attack_index := 0
var locked_facing := -1.0
var hammer_rect := Rect2()
var hit_spent := false
var second_ember := false
var show_world_health_bar := true
var display_settings: RogueSettingsStore
const LEFT := 180.0
const RIGHT := 1100.0
const CHARGE_SPEED := 420.0
const CHARGE_DURATION := 0.65
const CHARGE_CONTACT_REACH := 58.0
const CHARGE_CONTACT_HEIGHT := 52.0
const HAMMER_WINDUP := 0.9
const HAMMER_IMPACT := 0.15
const HAMMER_BRACE_TIME := 0.12
const HAMMER_SWING_TIME := 0.23
const HAMMER_LOWER_ANGLE := -2.04
const HAMMER_LIFT_ANGLE := 0.72
const HAMMER_OVERHEAD_ANGLE := -2.02
const HAMMER_FLOOR_ANGLE := 1.035
const BARRAGE_DURATION := 2.2
const SECOND_EMBER_DELAY := 0.45
const CHARGE_WINDUP := 0.8
const RECOVERY_DURATION := 1.1
const OVERLOAD_DURATION := 1.2
const PULSE_WARNING_DURATION := 1.25
const PULSE_IMPACT_DURATION := 0.24
const PULSE_DAMAGE := 19
const TARGET_HALF_SIZE := Vector2(18, 28)
const PULSE_SAFE_AREA := Rect2(544, 555, 192, 65)
const PULSE_SAFE_FOOTING := Rect2(
	PULSE_SAFE_AREA.position.x + TARGET_HALF_SIZE.x, PULSE_SAFE_AREA.position.y,
	PULSE_SAFE_AREA.size.x - TARGET_HALF_SIZE.x * 2.0, PULSE_SAFE_AREA.size.y
)
const PULSE_AREAS: Array[Rect2] = [
	Rect2(0, PULSE_SAFE_AREA.position.y, PULSE_SAFE_AREA.position.x, PULSE_SAFE_AREA.size.y),
	Rect2(PULSE_SAFE_AREA.end.x, PULSE_SAFE_AREA.position.y, 1280.0 - PULSE_SAFE_AREA.end.x, PULSE_SAFE_AREA.size.y),
]
const FIRST_PHASE_ATTACKS := [Attack.HAMMER, Attack.BARRAGE, Attack.CHARGE]
const SECOND_PHASE_ATTACKS := [Attack.CORE_PULSE, Attack.HAMMER, Attack.BARRAGE, Attack.CHARGE]
var recovery_from := State.IDLE
var shift_entry_visual: Dictionary = {}

func get_charge_warning_rect() -> Rect2:
	var endpoint := clampf(position.x + locked_facing * CHARGE_SPEED * CHARGE_DURATION, LEFT, RIGHT)
	var left := minf(position.x, endpoint) - position.x - CHARGE_CONTACT_REACH
	# Same player-origin envelope as the real charge contact check, including height.
	return Rect2(left, -CHARGE_CONTACT_HEIGHT, absf(endpoint - position.x) + CHARGE_CONTACT_REACH * 2, CHARGE_CONTACT_HEIGHT * 2)

func is_core_pulse_active() -> bool:
	return not _is_defeated and state in [State.PULSE_WARNING, State.PULSE_HIT]

func holds_vents() -> bool:
	return is_core_pulse_active() or (not _is_defeated and state == State.RECOVER and recovery_from == State.PULSE_HIT)

func core_pulse_hits(target_position: Vector2) -> bool:
	var target_body := _target_body_at(target_position)
	for area in PULSE_AREAS:
		if area.intersects(target_body):
			return true
	return false

func _target_body_at(target_position: Vector2) -> Rect2:
	return Rect2(target_position - TARGET_HALF_SIZE, TARGET_HALF_SIZE * 2.0)

func status_window_fraction() -> float:
	if _is_defeated:
		return 0.0
	match state:
		State.SHIFT: return clampf(remaining / OVERLOAD_DURATION, 0.0, 1.0)
		State.RECOVER: return clampf(remaining / RECOVERY_DURATION, 0.0, 1.0)
	return 0.0

func _ready() -> void:
	super._ready()
	# Forge art uses local y=24 as its sole. The inherited boss capsule has
	# half-height 52; leaving it centered suspends the visible feet 28 px above ground.
	for child in get_children():
		if child is CollisionShape2D and child.shape is CapsuleShape2D:
			child.position.y = 24.0 - child.shape.height * 0.5
	_max_health = 520
	_current_health = 520

func is_boss() -> bool:
	return true

func _update_boss_phase() -> void:
	# This boss owns its two phases, not the chapter-one 70%/35% phase machine.
	pass

func get_hurtbox_rect() -> Rect2:
	return Rect2(global_position - Vector2(35, 60), Vector2(70, 88))

func defeat() -> void:
	if not _is_defeated:
		hazards_cleared.emit()
	super.defeat()

func _physics_process(delta: float) -> void:
	if _is_defeated:
		super._physics_process(delta)
		return
	if _consume_forge_hitstop(delta):
		return
	_hurt_remaining = maxf(0, _hurt_remaining - delta)
	_hurt_invulnerability_remaining = maxf(0, _hurt_invulnerability_remaining - delta)
	velocity.x = 0
	velocity.y += 1800 * delta
	if not is_instance_valid(_target) or _target.is_dead():
		move_and_slide()
		return
	if phase == 1 and _current_health <= _max_health / 2:
		shift_entry_visual = _visual_state()
		phase = 2
		state = State.SHIFT
		remaining = OVERLOAD_DURATION
		attack_index = 0
		hazards_cleared.emit()
		queue_redraw()
		return
	if not engaged:
		engaged = absf(_target.position.x - position.x) < 600
		if not engaged:
			move_and_slide()
			return
	remaining -= delta
	match state:
		State.IDLE:
			velocity.x = _walk_velocity(LEFT, RIGHT, 62)
			if absf(velocity.x) > 1:
				locked_facing = signf(velocity.x)
			if remaining <= 0:
				var attacks := FIRST_PHASE_ATTACKS if phase == 1 else SECOND_PHASE_ATTACKS
				_begin_attack(attacks[attack_index % attacks.size()])
				velocity.x = 0
				attack_index += 1
		State.HAMMER_WARNING:
			if remaining <= 0:
				state = State.HAMMER_HIT
				sound_requested.emit(&"forge_hammer", true)
				remaining = HAMMER_IMPACT
				hit_spent = true
				if hammer_rect.intersects(_target_body_at(_target.position)):
					_target.receive_enemy_attack(hammer_rect.get_center(), _get_scaled_damage(20), &"forge_boss_hammer")
		State.HAMMER_HIT:
			if remaining <= 0:
				_recover()
		State.BARRAGE:
			if not second_ember and remaining <= BARRAGE_DURATION - SECOND_EMBER_DELAY:
				second_ember = true
				ember_requested.emit(position, _target.position)
			if remaining <= 0:
				_recover()
		State.CHARGE_WARNING:
			if remaining <= 0:
				state = State.CHARGE
				sound_requested.emit(&"forge_charge", true)
				remaining = CHARGE_DURATION
		State.CHARGE:
			velocity.x = locked_facing * CHARGE_SPEED
			if remaining <= 0 or (locked_facing < 0 and position.x <= LEFT) or (locked_facing > 0 and position.x >= RIGHT):
				_recover()
		State.RECOVER:
			if remaining <= 0:
				state = State.IDLE
				remaining = 0.45
		State.SHIFT:
			if remaining <= 0:
				overheat_started.emit()
				_recover()
		State.PULSE_WARNING:
			if remaining <= 0:
				state = State.PULSE_HIT
				remaining = PULSE_IMPACT_DURATION
				sound_requested.emit(&"forge_pulse_hit", true)
				if core_pulse_hits(_target.position):
					_target.receive_enemy_attack(position, _get_scaled_damage(PULSE_DAMAGE), &"forge_boss_pulse")
		State.PULSE_HIT:
			if remaining <= 0:
				_recover()
	velocity.x = clampf(velocity.x, (LEFT - position.x) / maxf(delta, 0.001), (RIGHT - position.x) / maxf(delta, 0.001))
	move_and_slide()
	if state == State.CHARGE and not hit_spent and absf(_target.position.x - position.x) < CHARGE_CONTACT_REACH and absf(_target.position.y - position.y) < CHARGE_CONTACT_HEIGHT:
		hit_spent = true
		_target.receive_enemy_attack(position, _get_scaled_damage(18), &"forge_boss_charge")
	queue_redraw()

func _begin_attack(kind: int) -> void:
	locked_facing = 1.0 if _target.position.x >= position.x else -1.0
	hit_spent = false
	match kind:
		Attack.HAMMER:
			state = State.HAMMER_WARNING
			remaining = HAMMER_WINDUP
			var x := clampf(_target.position.x, position.x - 200, position.x + 200)
			hammer_rect = Rect2(clampf(x - 80, 120, 1000), 545, 160, 75)
		Attack.BARRAGE:
			state = State.BARRAGE
			remaining = BARRAGE_DURATION
			second_ember = false
			ember_requested.emit(position, _target.position)
		Attack.CHARGE:
			state = State.CHARGE_WARNING
			remaining = CHARGE_WINDUP
		Attack.CORE_PULSE:
			state = State.PULSE_WARNING
			remaining = PULSE_WARNING_DURATION
			sound_requested.emit(&"forge_pulse_warning", true)

func _recover() -> void:
	recovery_from = state
	state = State.RECOVER
	remaining = RECOVERY_DURATION
	velocity.x = 0

func _visual_state() -> Dictionary:
	if _is_defeated:
		return _action_visual(3, MOTION.Clip.IDLE, 0.0, locked_facing)
	match state:
		State.HAMMER_WARNING:
			return _hammer_warning_visual(HAMMER_WINDUP, 0.68)
		State.HAMMER_HIT:
			return _hammer_contact_visual(HAMMER_IMPACT)
		State.BARRAGE:
			var age := BARRAGE_DURATION - remaining
			var shot_age := age - SECOND_EMBER_DELAY if age >= EMBER.WARNING + 0.18 else age
			return _action_visual(0, MOTION.Clip.CORE_PULSE, (shot_age - EMBER.WARNING + 0.20) / 0.40, locked_facing)
		State.CHARGE_WARNING:
			return _action_visual(1, MOTION.Clip.SHIELD_LIFT, 1.0 - remaining / CHARGE_WINDUP, locked_facing)
		State.CHARGE:
			return _action_visual(2, MOTION.Clip.SHIELD_DRIVE, 1.0 - remaining / CHARGE_DURATION, locked_facing)
		State.SHIFT:
			return _overload_visual(OVERLOAD_DURATION - remaining)
		State.PULSE_WARNING:
			return _hammer_warning_visual(PULSE_WARNING_DURATION, 0.48)
		State.PULSE_HIT:
			return _hammer_contact_visual(PULSE_IMPACT_DURATION)
		State.RECOVER:
			var elapsed := RECOVERY_DURATION - remaining
			if recovery_from in [State.HAMMER_HIT, State.PULSE_HIT]:
				return _hammer_return_visual(elapsed)
			if recovery_from == State.CHARGE:
				return _action_visual(2 if elapsed < 0.14 else 0, MOTION.Clip.SHIELD_BRAKE, elapsed / 0.4, locked_facing)
	return _action_visual(0, MOTION.Clip.IDLE, 0.0, locked_facing)

func _hammer_visual(pose: int, clip: MOTION.Clip, progress: float, angle: float) -> Dictionary:
	var visual := _action_visual(pose, clip, progress, locked_facing)
	visual.hammer_angle = angle
	return visual

func _hammer_warning_visual(duration: float, lift_finish: float) -> Dictionary:
	var elapsed := duration - remaining
	if elapsed < HAMMER_BRACE_TIME:
		var brace := smoothstep(0.0, HAMMER_BRACE_TIME, elapsed)
		return _hammer_visual(0, MOTION.Clip.HAMMER_LIFT, brace, 0.40 * brace)
	if remaining > HAMMER_SWING_TIME:
		var progress := inverse_lerp(HAMMER_BRACE_TIME, duration - HAMMER_SWING_TIME, elapsed)
		var lift := smoothstep(0.0, lift_finish, progress)
		return _hammer_visual(1, MOTION.Clip.HAMMER_LIFT, lift, lerpf(HAMMER_LOWER_ANGLE, HAMMER_LIFT_ANGLE, lift))
	var swing := clampf(1.0 - remaining / HAMMER_SWING_TIME, 0.0, 1.0)
	var angle := lerpf(HAMMER_OVERHEAD_ANGLE, HAMMER_FLOOR_ANGLE, pow(swing, 1.25))
	return _hammer_visual(2, MOTION.Clip.HAMMER_SWING, swing, angle)

func _hammer_contact_visual(duration: float) -> Dictionary:
	var progress := clampf(1.0 - remaining / duration, 0.0, 1.0)
	# The first contact pose is also the last windup endpoint. The hammer rebounds
	# a few degrees only after the physics update that deals damage.
	return _hammer_visual(2, MOTION.Clip.HAMMER_DROP, progress, HAMMER_FLOOR_ANGLE - 0.12 * smoothstep(0.32, 1.0, progress))

func _hammer_return_visual(elapsed: float) -> Dictionary:
	if elapsed < 0.30:
		var return_progress := smoothstep(0.0, 0.30, elapsed)
		return _hammer_visual(2, MOTION.Clip.HAMMER_RETURN, return_progress, lerpf(HAMMER_FLOOR_ANGLE - 0.12, HAMMER_OVERHEAD_ANGLE, return_progress))
	if elapsed < 0.58:
		var lower := smoothstep(0.30, 0.58, elapsed)
		return _hammer_visual(1, MOTION.Clip.HAMMER_RETURN, 1.0, lerpf(HAMMER_LIFT_ANGLE, HAMMER_LOWER_ANGLE, lower))
	var settle := smoothstep(0.58, 0.75, elapsed)
	return _hammer_visual(0, MOTION.Clip.IDLE, 0.0, 0.40 * (1.0 - settle))

func _overload_visual(elapsed: float) -> Dictionary:
	if elapsed < 0.12 and not shift_entry_visual.is_empty():
		# Losing half the health can interrupt a swing or rush. Keep its last pose
		# during the arrest, then plant the feet for the new phase.
		return shift_entry_visual
	if elapsed < 0.25:
		var brace := smoothstep(0.12, 0.25, elapsed)
		return _hammer_visual(0, MOTION.Clip.OVERLOAD, brace * 0.28, 0.40 * brace)
	if elapsed < 0.98:
		var lift := smoothstep(0.25, 0.60, elapsed) * (1.0 - smoothstep(0.75, 0.98, elapsed))
		return _hammer_visual(1, MOTION.Clip.OVERLOAD, inverse_lerp(0.25, 0.98, elapsed), lerpf(HAMMER_LOWER_ANGLE, HAMMER_LIFT_ANGLE, lift))
	var settle := smoothstep(0.98, OVERLOAD_DURATION, elapsed)
	return _hammer_visual(0, MOTION.Clip.OVERLOAD, 1.0, 0.40 * (1.0 - settle))

func _draw_overseer() -> void:
	var visual := _visual_state()
	# Keep the hammer's reach and feet stable through contact and recovery.
	var shape := Vector2.ONE if visual.has("hammer_angle") else actor_motion.shape
	ART.draw_actor(self, 3, visual.pose, visual.facing, get_impact_height(), _hurt_remaining > 0, _art_alpha(), shape, actor_motion.phase, actor_motion.weight, visual.clip, visual.progress, visual.get("hammer_angle", 0.0))

func _draw() -> void:
	if not _is_defeated:
		if state == State.CHARGE_WARNING:
			_draw_charge_warning(get_charge_warning_rect(), locked_facing, 1.0 - remaining / CHARGE_WINDUP)
		elif state in [State.HAMMER_WARNING, State.HAMMER_HIT]:
			_draw_hammer_area()
	_draw_overseer()
	if show_world_health_bar:
		_draw_forge_health()
	if _is_defeated:
		return
	if state == State.SHIFT and not (display_settings != null and display_settings.get_reduced_effects_enabled()):
		var progress := 1.0 - remaining / OVERLOAD_DURATION
		var core := Vector2(locked_facing * 12, -66)
		var band := Color(1.0, 0.62, 0.28, sin(progress * PI) * 0.85)
		draw_arc(core, 20.0 + 22.0 * progress, 0.0, TAU, 24, band, 2.0, true)
	if state in [State.SHIFT, State.RECOVER]:
		_draw_status_window()

func _draw_status_window() -> void:
	var shifting := state == State.SHIFT
	var contrast := display_settings != null and display_settings.get_high_contrast_enabled()
	var large_text := display_settings != null and display_settings.get_large_text_enabled()
	var accent := Color("#ffcb76") if shifting else Color("#9ce8e2")
	var panel := Rect2(-86, -184, 172, 38)
	draw_rect(panel, Color("#111921") if contrast else Color("#161e25"))
	draw_rect(panel, accent, false, 2.0 if contrast else 1.5)
	var text_color := Color.WHITE if contrast else accent
	var cue := "核心过载 · 换位" if shifting else "反击窗口"
	draw_string(ThemeDB.fallback_font, panel.position + Vector2(0, 24), cue, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 20 if large_text else 17, text_color)
	var rail := Rect2(panel.position + Vector2(6, 31), Vector2(panel.size.x - 12, 3))
	draw_rect(rail, Color(accent, 0.24))
	rail.size.x *= status_window_fraction()
	draw_rect(rail, accent)

func _draw_hammer_area() -> void:
	var area := Rect2(hammer_rect.position - position, hammer_rect.size)
	var color := Color("#ffd085")
	var inner := area.grow(-4.0)
	if state == State.HAMMER_WARNING:
		draw_rect(area, Color(color, 0.15))
		draw_rect(area, Color("#301e1b"), false, 4.0)
		draw_rect(area, color, false, 1.5)
		for x in range(int(inner.position.x), int(inner.end.x - 16.0), 20):
			draw_line(Vector2(x, inner.end.y), Vector2(x + 16.0, inner.position.y), Color(color, 0.46), 1.5)
		var center := Vector2(inner.get_center().x, inner.end.y - 3.0)
		var half_width := inner.size.x * 0.5 * clampf(1.0 - remaining / HAMMER_WINDUP, 0.0, 1.0)
		draw_line(center - Vector2(half_width, 0), center + Vector2(half_width, 0), color, 3.0)
	else:
		var opacity := clampf(remaining / HAMMER_IMPACT, 0.0, 1.0)
		var impact := Color("#ff8755")
		draw_rect(area, Color(impact, 0.28 * opacity))
		draw_rect(area, Color(impact, opacity), false, 2.0)
		var center := Vector2(inner.get_center().x, inner.end.y - 2.0)
		var half_width := inner.size.x * 0.5 * lerpf(0.25, 1.0, 1.0 - opacity)
		draw_line(center - Vector2(half_width, 0), center + Vector2(half_width, 0), Color(color, opacity), 4.0)

func get_impact_height() -> float:
	return 140.0
