extends "res://scripts/forge_caster_prototype.gd"

## The overseer owns the phase and attack clocks used by both damage and its poses.
signal ember_requested(origin: Vector2, target_position: Vector2)
signal hazards_cleared
signal overheat_started

enum State { IDLE, HAMMER_WARNING, HAMMER_HIT, BARRAGE, CHARGE_WARNING, CHARGE, RECOVER, SHIFT }
var state := State.IDLE
var remaining := 1.2
var phase := 1
var engaged := false
var attack_index := 0
var locked_facing := -1.0
var hammer_rect := Rect2()
var hit_spent := false
var second_ember := false
const LEFT := 180.0
const RIGHT := 1100.0
const CHARGE_SPEED := 420.0
const CHARGE_DURATION := 0.65
const CHARGE_CONTACT_REACH := 58.0
const CHARGE_CONTACT_HEIGHT := 52.0
const HAMMER_WINDUP := 0.9
const HAMMER_IMPACT := 0.15
const BARRAGE_DURATION := 2.2
const SECOND_EMBER_DELAY := 0.45
const CHARGE_WINDUP := 0.8
const RECOVERY_DURATION := 1.1
const OVERLOAD_DURATION := 1.2
var recovery_from := State.IDLE

func get_charge_warning_rect() -> Rect2:
	var endpoint := clampf(position.x + locked_facing * CHARGE_SPEED * CHARGE_DURATION, LEFT, RIGHT)
	var left := minf(position.x, endpoint) - position.x - CHARGE_CONTACT_REACH
	# Same player-origin envelope as the real charge contact check, including height.
	return Rect2(left, -CHARGE_CONTACT_HEIGHT, absf(endpoint - position.x) + CHARGE_CONTACT_REACH * 2, CHARGE_CONTACT_HEIGHT * 2)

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
		phase = 2
		state = State.SHIFT
		remaining = OVERLOAD_DURATION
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
				_begin_attack(attack_index % 3)
				velocity.x = 0
				attack_index += 1
		State.HAMMER_WARNING:
			if remaining <= 0:
				state = State.HAMMER_HIT
				sound_requested.emit(&"goblin_attack", true)
				remaining = HAMMER_IMPACT
				hit_spent = true
				if hammer_rect.intersects(Rect2(_target.position - Vector2(18, 28), Vector2(36, 56))):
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
				sound_requested.emit(&"goblin_attack", true)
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
		0:
			state = State.HAMMER_WARNING
			remaining = HAMMER_WINDUP
			var x := clampf(_target.position.x, position.x - 200, position.x + 200)
			hammer_rect = Rect2(clampf(x - 80, 120, 1000), 545, 160, 75)
		1:
			state = State.BARRAGE
			remaining = BARRAGE_DURATION
			second_ember = false
			ember_requested.emit(position, _target.position)
		2:
			state = State.CHARGE_WARNING
			remaining = CHARGE_WINDUP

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
			const SWING_TIME := 0.15
			if remaining < SWING_TIME:
				return _action_visual(2, MOTION.Clip.HAMMER_DROP, (1.0 - remaining / SWING_TIME) * 0.5, locked_facing)
			return _action_visual(1, MOTION.Clip.HAMMER_LIFT, (HAMMER_WINDUP - remaining) / (HAMMER_WINDUP - SWING_TIME), locked_facing)
		State.HAMMER_HIT:
			return _action_visual(2, MOTION.Clip.HAMMER_DROP, 1.0 - 0.5 * remaining / HAMMER_IMPACT, locked_facing)
		State.BARRAGE:
			var age := BARRAGE_DURATION - remaining
			var shot_age := age - SECOND_EMBER_DELAY if age >= EMBER.WARNING + 0.18 else age
			return _action_visual(0, MOTION.Clip.CORE_PULSE, (shot_age - EMBER.WARNING + 0.20) / 0.40, locked_facing)
		State.CHARGE_WARNING:
			return _action_visual(1, MOTION.Clip.SHIELD_LIFT, 1.0 - remaining / CHARGE_WINDUP, locked_facing)
		State.CHARGE:
			return _action_visual(2, MOTION.Clip.SHIELD_DRIVE, 1.0 - remaining / CHARGE_DURATION, locked_facing)
		State.SHIFT:
			var progress := 1.0 - remaining / OVERLOAD_DURATION
			return _action_visual(1 if progress > 0.3 and progress < 0.80 else 0, MOTION.Clip.OVERLOAD, progress, locked_facing)
		State.RECOVER:
			var elapsed := RECOVERY_DURATION - remaining
			if recovery_from == State.HAMMER_HIT:
				return _action_visual(2 if elapsed < 0.14 else 0, MOTION.Clip.HAMMER_RETURN, elapsed / 0.35, locked_facing)
			if recovery_from == State.CHARGE:
				return _action_visual(2 if elapsed < 0.14 else 0, MOTION.Clip.SHIELD_BRAKE, elapsed / 0.4, locked_facing)
	return _action_visual(0, MOTION.Clip.IDLE, 0.0, locked_facing)

func _draw() -> void:
	if not _is_defeated:
		if state == State.CHARGE_WARNING:
			_draw_charge_warning(get_charge_warning_rect(), locked_facing, 1.0 - remaining / CHARGE_WINDUP)
		elif state in [State.HAMMER_WARNING, State.HAMMER_HIT]:
			_draw_hammer_area()
	_draw_actor(3)
	_draw_forge_health()
	if _is_defeated:
		return
	if state == State.SHIFT:
		var progress := 1.0 - remaining / OVERLOAD_DURATION
		var core := Vector2(locked_facing * 12, -66)
		var band := Color(1.0, 0.62, 0.28, sin(progress * PI) * 0.85)
		draw_arc(core, 20.0 + 22.0 * progress, 0.0, TAU, 24, band, 2.0, true)
	if state in [State.SHIFT, State.RECOVER]:
		var tint := Color("#ffcb76") if state == State.SHIFT else Color("#83d9d3")
		if _hurt_remaining > 0:
			tint = Color.WHITE
		draw_string(ThemeDB.fallback_font, Vector2(-60, -112), "核心过载 · 换位" if state == State.SHIFT else "反击窗口", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, tint)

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
