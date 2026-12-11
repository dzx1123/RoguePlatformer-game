extends SceneTree

class Target extends Node2D:
	var hits := 0
	var last_cause := &""
	func is_dead() -> bool:
		return false
	func receive_enemy_attack(_origin: Vector2, _damage: int, cause: StringName) -> bool:
		hits += 1
		last_cause = cause
		return true

func _initialize() -> void:
	call_deferred("run_test")

func run_test() -> void:
	var scene = load("res://scenes/Chapter2FullSlice.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene._load_layout(19)
	scene.player.set_physics_process(false)
	var boss = scene.overseer
	boss.set_physics_process(false)
	var target := Target.new()
	scene.add_child(target)
	boss.set_target(target)
	target.position = Vector2(100, 590)
	await physics_frame
	boss._physics_process(1)
	assert(not boss.engaged and scene.embers.get_child_count() == 0, "Safe entrance")
	boss.engaged = true
	target.position = Vector2(800, 590)
	boss._begin_attack(0)
	var locked: Rect2 = boss.hammer_rect
	var hammer_facing: float = boss.locked_facing
	boss._physics_process(0.5)
	assert(target.hits == 0 and boss.state == boss.State.HAMMER_WARNING)
	target.position = Vector2(1000, 590)
	boss._physics_process(0.41)
	assert(boss.hammer_rect == locked and boss._visual_state().facing == hammer_facing and target.hits == 0, "Hammer must lock the impact area and visual direction when the player dodges behind")
	boss._physics_process(0.16)
	assert(boss.state == boss.State.RECOVER and boss.remaining >= 1.1)
	target.position = Vector2(800, 590)
	boss._begin_attack(0)
	target.position = boss.hammer_rect.get_center()
	boss._physics_process(0.80)
	var swing: Dictionary = boss._visual_state()
	assert(swing.clip == boss.MOTION.Clip.HAMMER_SWING and swing.pose == 2 and target.hits == 0, "The raised hammer must descend before contact without dealing damage")
	boss._physics_process(0.099)
	var pre_contact: Dictionary = boss._visual_state()
	assert(pre_contact.hammer_angle > swing.hammer_angle and pre_contact.hammer_angle < boss.HAMMER_FLOOR_ANGLE and target.hits == 0)
	boss._physics_process(0.002)
	var impact: Dictionary = boss._visual_state()
	assert(impact.pose == pre_contact.pose and is_equal_approx(impact.hammer_angle, boss.HAMMER_FLOOR_ANGLE) and target.hits == 1, "The same hammer rig should reach the ground on the damage update")
	boss._physics_process(0.01)
	assert(target.hits == 1, "Hammer hits once")
	boss.position = Vector2(870, 590)
	target.position = Vector2(700, 590)
	boss._begin_attack(2)
	var warning: Rect2 = boss.get_charge_warning_rect()
	var start_x: float = boss.position.x
	var end_x: float = clampf(start_x + boss.locked_facing * boss.CHARGE_SPEED * boss.CHARGE_DURATION, boss.LEFT, boss.RIGHT)
	assert(warning.position.x <= minf(start_x, end_x) - start_x - boss.CHARGE_CONTACT_REACH)
	assert(warning.end.x >= maxf(start_x, end_x) - start_x + boss.CHARGE_CONTACT_REACH)
	var facing: float = boss.locked_facing
	target.position = Vector2(1000, 590)
	boss._physics_process(0.79)
	assert(target.hits == 1 and boss.locked_facing == facing)
	boss._physics_process(0.02)
	assert(boss.state == boss.State.CHARGE)
	target.position = boss.position + Vector2(-5, 0)
	boss._physics_process(0.01)
	assert(target.hits == 2)
	boss._physics_process(0.01)
	assert(target.hits == 2)
	boss.position.x = boss.LEFT
	boss._physics_process(0.01)
	assert(boss.state == boss.State.RECOVER and boss.position.x >= boss.LEFT)
	for x in [boss.LEFT + 10, 640.0, boss.RIGHT - 10]:
		for direction in [-1.0, 1.0]:
			boss.position.x = x
			boss.locked_facing = direction
			var area: Rect2 = boss.get_charge_warning_rect()
			for sample in range(40):
				var future_x: float = clampf(x + direction * boss.CHARGE_SPEED * minf(float(sample) / 60, boss.CHARGE_DURATION), boss.LEFT, boss.RIGHT)
				assert(area.has_point(Vector2(future_x - x - 57.9, 0)) and area.has_point(Vector2(future_x - x + 57.9, 0)), "Warning must cover the complete charge, including edge clamping")
	boss._begin_attack(1)
	assert(scene.embers.get_child_count() == 1)
	boss._physics_process(0.46)
	assert(scene.embers.get_child_count() == 2)
	var before_shift: Dictionary = boss._visual_state()
	boss._current_health = 260
	boss._physics_process(0.01)
	assert(boss.state == boss.State.SHIFT and scene.embers.get_child_count() == 0)
	assert(boss._visual_state() == before_shift, "The overload should arrest the current motion before lifting the hammer")
	assert(not scene.overheat and boss.phase == 2)
	var vents: Array = scene._display_vents()
	assert(vents.size() == 2 and scene._vent_phase(vents[0]) == scene.VentPhase.IDLE and scene._vent_phase(vents[1]) == scene.VentPhase.IDLE)
	boss._physics_process(1.21)
	assert(scene.overheat and scene.cycle == 0 and boss.state == boss.State.RECOVER)
	assert(is_equal_approx(boss.status_window_fraction(), 1.0), "The recovery cue starts full")
	boss._physics_process(0.55)
	assert(is_equal_approx(boss.status_window_fraction(), 0.5), "The recovery cue runs on the attack clock")
	scene.elapsed = 1.8
	scene._physics_process(0.01)
	assert(scene._vent_phase(vents[0]) == scene.VentPhase.WARNING and scene._vent_phase(vents[1]) == scene.VentPhase.IDLE)
	scene.elapsed = 2.5
	scene._physics_process(0.01)
	assert(scene.heat_zones.size() == 1 and scene.heat_zones[0].position.x == 290)
	scene.elapsed = 5.5
	scene._physics_process(0.01)
	assert(scene.heat_zones.size() == 1 and scene.heat_zones[0].position.x == 860)
	assert(scene._vent_phase(vents[0]) == scene.VentPhase.IDLE and scene._vent_phase(vents[1]) == scene.VentPhase.ACTIVE)
	# Scene pause must freeze boss as well as projectiles and heat.
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_P
	scene._unhandled_key_input(key)
	assert(scene.paused and not boss.is_physics_processing())
	var before: float = scene.elapsed
	var cue_before: float = boss.status_window_fraction()
	scene._physics_process(10)
	assert(scene.elapsed == before and boss.status_window_fraction() == cue_before)
	scene._unhandled_key_input(key)
	boss.set_physics_process(false)
	verify_core_pulse(scene, boss, target)
	boss._begin_attack(1)
	assert(scene.embers.get_child_count() == 1)
	boss.receive_player_attack(boss.position, 1, 9999)
	assert(boss.get_current_health() == 0 and scene.embers.get_child_count() == 0 and not scene.overheat)
	assert(scene._vent_phase(vents[0]) == scene.VentPhase.IDLE and scene._vent_phase(vents[1]) == scene.VentPhase.IDLE)
	boss._physics_process(2)
	await process_frame
	assert(scene.living_enemies().is_empty())
	scene.queue_free()
	await process_frame
	print("forge_overseer_smoke: PASS")
	quit()

func verify_core_pulse(scene: Node, boss: Variant, target: Target) -> void:
	assert(boss.phase == 2 and boss.attack_index == 0)
	var hits_before := target.hits
	target.position = Vector2(300, 592)
	boss._physics_process(1.11)
	boss._physics_process(0.46)
	assert(boss.state == boss.State.PULSE_WARNING and boss.attack_index == 1, "The signature attack must open phase two's rotation")
	assert(boss.status_window_fraction() == 0.0, "The counter cue must disappear when the next attack starts")
	scene.elapsed = 2.5
	scene._physics_process(0.01)
	assert(scene.overheat and scene.heat_zones.is_empty(), "Alternating vents must yield to the signature warning")
	assert(boss.core_pulse_hits(Vector2(300, 592)) and boss.core_pulse_hits(Vector2(1000, 592)))
	assert(not boss.core_pulse_hits(Vector2(640, 592)), "The marked center is safe even on the floor")
	var footing: Rect2 = boss.PULSE_SAFE_FOOTING
	for x in range(int(boss.PULSE_SAFE_AREA.position.x), int(boss.PULSE_SAFE_AREA.end.x) + 1):
		var in_footing: bool = x >= footing.position.x and x <= footing.end.x
		assert(boss.core_pulse_hits(Vector2(x, 592)) != in_footing, "The drawn footing must account for the player's full body at both edges")
	assert(not boss.core_pulse_hits(Vector2(300, 500)) and not boss.core_pulse_hits(Vector2(950, 488)), "Both side platforms and high jumps must be safe")
	boss._physics_process(boss.PULSE_WARNING_DURATION - 0.12)
	assert(target.hits == hits_before and boss.state == boss.State.PULSE_WARNING, "The signature warning must not deal damage")
	assert(boss._visual_state().hammer_angle < boss.HAMMER_FLOOR_ANGLE)
	target.position = Vector2(640, 592)
	boss._physics_process(0.13)
	assert(target.hits == hits_before and boss.state == boss.State.PULSE_HIT, "The player can leave a danger lane before impact")
	assert(is_equal_approx(boss._visual_state().hammer_angle, boss.HAMMER_FLOOR_ANGLE), "The pulse must reach its ground pose on its impact tick")
	target.position = Vector2(300, 592)
	boss._physics_process(0.01)
	assert(target.hits == hits_before, "The impact flash must not hit late entrants")
	boss._begin_attack(boss.Attack.CORE_PULSE)
	boss._physics_process(boss.PULSE_WARNING_DURATION + 0.01)
	assert(target.hits == hits_before + 1 and target.last_cause == &"forge_boss_pulse", "The pulse must hit a grounded player in a marked lane")
	boss._physics_process(boss.PULSE_IMPACT_DURATION + 0.01)
	assert(boss.state == boss.State.RECOVER and boss.holds_vents() and is_equal_approx(boss.remaining, boss.RECOVERY_DURATION), "The pulse gives a clear counterattack window")
	scene._physics_process(0.01)
	assert(scene.heat_zones.is_empty())
	boss._physics_process(boss.RECOVERY_DURATION + 0.01)
	scene._physics_process(0.01)
	assert(scene.heat_zones.size() == 1 and scene._vent_phase(scene.heat_zones[0]) == scene.VentPhase.IDLE, "Vents resume from a safe cycle and warn again before damaging")
