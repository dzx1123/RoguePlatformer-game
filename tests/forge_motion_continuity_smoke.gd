extends SceneTree

const MOTION := preload("res://scripts/forge_actor_motion.gd")
const C := MOTION.Clip
var failed := false

func _initialize() -> void:
	call_deferred("run_test")

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func run_test() -> void:
	create_timer(30).timeout.connect(func(): push_error("Motion test timed out"); quit(1))
	var scene = load("res://scenes/Chapter2Journey.tscn").instantiate()
	scene.persistence_enabled = false
	root.add_child(scene)
	for room in [2, 5, 10, 19]:
		scene._load_layout(room)
		await create_timer(0.5).timeout
		var enemy = scene.overseer if room == 19 else scene.living_enemies()[0]
		if room == 19:
			enemy.engaged = true
			enemy.remaining = 10
		var phase_before: float = enemy.actor_motion.phase
		await create_timer(0.3).timeout
		check(enemy.actor_motion.weight > 0.5 and enemy.actor_motion.phase != phase_before, "Room %d: walking must animate feet, including the boss" % (room + 21))
		if "capture" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_png("D:/Godot/RoguePlatformer-game/test_output/forge_motion_room_%d.png" % (room + 21)) == OK, "Save room capture")
		scene._toggle_pause()
		var frozen: Array = [enemy.actor_motion.phase, enemy.actor_motion.weight, enemy.actor_motion.shape, enemy.position]
		await create_timer(0.15).timeout
		check(frozen == [enemy.actor_motion.phase, enemy.actor_motion.weight, enemy.actor_motion.shape, enemy.position], "Pause must freeze gait and body")
		scene._toggle_pause()
		enemy._hitstop_remaining = 0.3
		await create_timer(0.1).timeout
		check(frozen == [enemy.actor_motion.phase, enemy.actor_motion.weight, enemy.actor_motion.shape, enemy.position], "Hitstop must freeze gait and body")
	# A cast must remain aimed in its initial direction when the player crosses behind.
	scene._load_layout(2)
	await create_timer(0.5).timeout
	scene.set_physics_process(false)
	scene.player.set_physics_process(false)
	scene.player.position = scene.caster.position + Vector2(100, 0)
	scene.caster.cast_pose_time = 1.52
	await create_timer(0.05).timeout
	var direction: float = scene.caster._visual_state().facing
	scene.player.position.x = scene.caster.position.x - 100
	await create_timer(0.1).timeout
	check(direction == 1 and scene.caster._visual_state().facing == direction, "Caster windup must not flip when crossed")
	# The projectile and the release pose share the cast phase and the hand anchor.
	scene._spawn_ember()
	var ember = scene.embers.get_child(0)
	check(scene.caster._visual_state().clip == C.CAST_DRAW, "The caster must draw back its lantern before lifting")
	ember.advance(ember.WARNING - 0.01)
	scene.caster._physics_process(0.01)
	check(scene.caster._visual_state().pose == 1 and scene.caster._visual_state().clip == C.CAST_AIM, "The lantern must stay in its aimed pose before projectile release")
	scene.caster._hitstop_remaining = 0.05
	ember.advance(0.02)
	check(ember.age < ember.WARNING, "Caster hitstop must delay an unreleased projectile")
	scene.caster._hitstop_remaining = 0.0
	ember.advance(0.02)
	scene.caster._physics_process(0.01)
	check(scene.caster._visual_state().pose == 2, "Release must select the extended hand pose")
	check(ember.origin.is_equal_approx(scene.caster.get_ember_release_point()), "Fireball must begin at the extended hand")
	ember.advance(0.11)
	scene.caster._physics_process(0.01)
	check(scene.caster._visual_state().clip == C.CAST_FOLLOW, "The lantern must follow through before dropping to idle")
	ember.advance(0.14)
	scene.caster._physics_process(0.01)
	check(scene.caster._visual_state().clip == C.CAST_RETURN, "The caster must lower the lantern separately from its throw")
	# Stop and change posture: shape eases toward its target without changing hit geometry.
	var bounds: Rect2 = scene.caster.get_impact_bounds()
	var before_shape: Vector2 = scene.caster.actor_motion.shape
	scene.caster.actor_motion.advance(1.0 / 60.0, 0, true, false, Vector2(1.08, 0.92), 1, 60)
	check(scene.caster.actor_motion.shape.distance_to(before_shape) < 0.08, "Body shape must ease across pose changes")
	check(scene.caster.get_impact_bounds() == bounds, "Visual gait must not change impact bounds")
	for i in range(30):
		scene.caster.actor_motion.advance(1.0 / 60.0, 0, true, false, Vector2.ONE, 1, 60)
	check(is_zero_approx(scene.caster.actor_motion.weight), "Stopped actor must settle its feet")
	check_contact_gait()
	check_guard_clips(scene)
	check_beetle_clips(scene)
	scene.queue_free()
	await process_frame
	if not failed: print("forge_motion_continuity_smoke: PASS")
	quit(1 if failed else 0)


func check_contact_gait() -> void:
	for row in range(3):
		var planted_foot := Vector2(0.2, 1.0)
		var stance_start := MOTION.gait_offset(planted_foot, 0.13 * TAU, 1.0, 100.0, row)
		var stance_end := MOTION.gait_offset(planted_foot, 0.27 * TAU, 1.0, 100.0, row)
		var distance := 0.14 * 100.0 * MOTION.STRIDE_FACTOR
		check(is_zero_approx(stance_start.y) and is_zero_approx(stance_end.y) and is_equal_approx(stance_start.x - stance_end.x, distance), "The planted foot must travel against the body's exact world-space step")
		var swing_foot := MOTION.gait_offset(planted_foot, 0.75 * TAU, 1.0, 100.0, row)
		check(swing_foot.y < -3.0, "The released foot must lift above the support line")
	var beetle_center := MOTION.gait_offset(Vector2(0.5, 1.0), 0.75 * TAU, 1.0, 100.0, 2)
	var beetle_foreleg := MOTION.gait_offset(Vector2(0.8, 1.0), 0.75 * TAU, 1.0, 100.0, 2)
	check(is_zero_approx(beetle_center.y) and beetle_foreleg.y < -3.0, "The beetle's middle legs must carry the shell while the outer legs swing")


func check_guard_clips(scene: Node) -> void:
	scene._load_layout(5)
	var guard = scene.guard
	guard.charge_state = guard.ChargeState.WINDUP
	guard.state_time = guard.WINDUP_DURATION
	check(guard._visual_state().clip == C.SHIELD_SET, "The guard must plant a boot before raising the shield")
	guard.state_time = 0.30
	check(guard._visual_state().clip == C.SHIELD_LIFT, "A planted guard must hold the shield up for the charge tell")
	guard.charge_state = guard.ChargeState.CHARGE
	guard.state_time = guard.CHARGE_DURATION * 0.5
	check(guard._visual_state().clip == C.SHIELD_DRIVE, "The real charge clock must drive the stride")
	guard._begin_recovery()
	check(guard._visual_state().clip == C.SHIELD_BRAKE, "Charge recovery must start immediately in the braced pose")
	guard.state_time -= guard.BRAKE_POSE_DURATION + 0.01
	check(guard._visual_state().clip == C.SHIELD_RESET, "The shield should return after its braking pose")


func check_beetle_clips(scene: Node) -> void:
	scene._load_layout(10)
	var beetle = scene.beetle
	beetle.state = beetle.State.WARN
	beetle.remaining = beetle.CROUCH_DURATION
	check(beetle._visual_state().clip == C.BEETLE_GATHER, "The beetle must draw in the claws before its pounce")
	beetle.remaining -= beetle.GATHER_POSE_DURATION + 0.01
	check(beetle._visual_state().clip == C.BEETLE_CROUCH, "The shell should stay coiled in the pounce tell")
	beetle.state = beetle.State.BURN
	beetle.remaining = beetle.BURN_DURATION + beetle.LANDING_WARNING
	check(beetle._visual_state().clip == C.BEETLE_LAND, "The beetle must absorb the landing before opening its stance")
	beetle.remaining -= beetle.LAND_POSE_DURATION + 0.01
	check(beetle._visual_state().clip == C.BEETLE_SPREAD, "The beetle must spread its claws during the burn warning")
	beetle.remaining = beetle.BURN_DURATION
	check(beetle._visual_state().clip == C.IDLE, "The stance must settle when the burn becomes active")
