extends SceneTree

var player: RoguePlayer
var counts := {}
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run_test")

func frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func press(action: StringName) -> void:
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)
	await frames(2)

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func reset(weapon: StringName) -> void:
	for action in [&"attack", &"skill", &"dash", &"jump", &"move_left", &"move_right", &"aim_down"]:
		Input.action_release(action)
	player._facing = 1.0
	player.respawn()
	player.configure_weapon(weapon)
	await frames(15)
	counts.clear()

func run_test() -> void:
	for action in [&"restart", &"attack", &"skill", &"dash", &"jump", &"move_left", &"move_right", &"aim_down"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	create_timer(55).timeout.connect(func(): push_error("Rhythm test timeout"); quit(1))
	var floor_body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(10000, 100)
	shape.shape = rectangle
	floor_body.position = Vector2(0, 550)
	floor_body.add_child(shape)
	root.add_child(floor_body)
	player = load("res://scenes/Player.tscn").instantiate()
	player.position = Vector2(400, 470)
	root.add_child(player)
	player.action_started.connect(func(action): counts[action] = int(counts.get(action, 0)) + 1)
	for weapon in WeaponCatalog.all_weapon_ids():
		await reset(weapon)
		await press(&"attack")
		while player.get_attack_cooldown_remaining() > 0.10:
			await physics_frame
		await press(&"attack")
		await frames(20)
		check(counts.get(&"attack", 0) == 2, "%s: early follow-up press lost" % weapon)
		await reset(weapon)
		Input.action_press(&"attack")
		await frames(65)
		Input.action_release(&"attack")
		check(counts.get(&"attack", 0) == 1, "%s: holding attack repeated" % weapon)
		await reset(weapon)
		await press(&"attack")
		while player._attack_remaining > 0.10:
			await physics_frame
		await press(&"skill")
		await frames(16)
		check(counts.get(&"skill", 0) == 1, "%s: attack-to-skill press lost" % weapon)
		while player._skill_remaining > 0.10:
			await physics_frame
		await press(&"attack")
		await frames(15)
		check(counts.get(&"attack", 0) == 2, "%s: skill-to-attack press lost" % weapon)
		await reset(weapon)
		await press(&"attack")
		player.apply_hitstop(0.09)
		var pose := player.hero_sprite.transform
		Input.action_press(&"move_left")
		Input.action_press(&"skill")
		await frames(2)
		Input.action_release(&"skill")
		Input.action_release(&"move_left")
		check(player.hero_sprite.transform == pose, "%s: pose drifted during hitstop" % weapon)
		check(player._facing == 1.0, "%s: blocked skill turned active swing" % weapon)
		await reset(weapon)
		await press(&"attack")
		await press(&"dash")
		await frames(20)
		check(counts.get(&"dash", 0) == 1, "%s: dash pressed before impact was lost" % weapon)
		await reset(weapon)
		await check_dash(weapon)
		await reset(weapon)
		Input.action_press(&"move_right")
		await frames(4)
		var start_pose := player.hero_sprite.texture.resource_path.get_file()
		check(start_pose.begins_with("hero_run_") or start_pose == "hero_sprint_push.png", "%s: idle pose slides at run start" % weapon)
		await press(&"attack")
		while player._attack_remaining > 0.0:
			await physics_frame
		await frames(2)
		check(player._visual_state == RoguePlayer.VisualState.RUN, "%s: moving attack has extra static recovery" % weapon)
		await press(&"skill")
		while player._skill_remaining > 0.0:
			await physics_frame
		await frames(2)
		check(player._visual_state == RoguePlayer.VisualState.RUN, "%s: moving skill has extra static recovery" % weapon)
		Input.action_release(&"move_right")
	# A short cooldown press expires; menu suspension must discard queued intent.
	await reset(WeaponCatalog.SWORD)
	player._skill_cooldown_remaining = 1.0
	await press(&"skill")
	await frames(70)
	check(counts.get(&"skill", 0) == 0, "Expired skill request fired much later")
	player._skill_cooldown_remaining = 0.10
	await press(&"skill")
	player.set_input_enabled(false)
	await frames(3)
	player.set_input_enabled(true)
	await frames(12)
	check(counts.get(&"skill", 0) == 0, "Disabled input retained queued skill")
	# Landing buffer, tested with air jumps exhausted to avoid consuming one.
	await check_room_entry()
	await reset(WeaponCatalog.SWORD)
	player.extra_jumps = 0
	player.position.y = 450
	player.velocity.y = 200
	await frames(2)
	await press(&"jump")
	await frames(10)
	check(counts.get(&"jump", 0) == 1 and player.velocity.y < 0, "Pre-landing jump was lost")
	# Step off actual geometry; coyote jump must not consume the aerial jump.
	await reset(WeaponCatalog.SWORD)
	player.extra_jumps = 1
	floor_body.position.x = -4490
	player.position = Vector2(490, 472)
	await frames(4)
	Input.action_press(&"move_right")
	for i in range(50):
		await physics_frame
		if not player.is_on_floor():
			break
	await press(&"jump")
	Input.action_release(&"move_right")
	check(counts.get(&"jump", 0) == 1 and player._air_jumps_used == 0, "Ledge grace jump consumed aerial jump")
	floor_body.position.x = 0
	for weapon in WeaponCatalog.all_weapon_ids():
		await reset(weapon)
		await check_moving_slash(weapon)
		await check_airborne_motion(weapon)
		await check_reversal_cancel(weapon)
		await reset(weapon)
		Input.action_press(&"move_right")
		await frames(20)
		Input.action_release(&"move_right")
		await frames(5)
		check(player._visual_state == RoguePlayer.VisualState.BRAKE, "%s: stop missed its bracing pose" % weapon)
		if weapon == WeaponCatalog.SWORD:
			check(player.hero_sprite.texture == RoguePlayer.HERO_SPRINT_BRACE, "Moon sword stop missed its authored frame")
		else:
			var brace_pose := player.hero_sprite.texture.resource_path
			check(brace_pose.begins_with(RoguePlayer.WEAPON_POSE_DIRECTORIES[weapon]) and brace_pose.get_file() in ["hero_run_0.png", "hero_run_6.png"], "%s: stop missed its own contact frame" % weapon)
		await frames(4)
		check(absf(player.velocity.x) < 1, "%s: ground braking exceeds 150 ms" % weapon)
		Input.action_press(&"move_right")
		await frames(20)
		Input.action_release(&"move_right")
		Input.action_press(&"move_left")
		await frames(9)
		check(player.velocity.x < 0, "%s: reversal did not change travel direction within 150 ms" % weapon)
		var turn_contact_frame := 0 if weapon == WeaponCatalog.SWORD else 6
		check(player._visual_state == RoguePlayer.VisualState.TURN, "%s: reversal missed the pivot" % weapon)
		var previous_head := player._pose_head_position(player.hero_sprite) + player.global_position
		var previous_facing := player.hero_sprite.flip_h
		var checked_flip := false
		while player._visual_state == RoguePlayer.VisualState.TURN:
			check(is_equal_approx(player._run_cycle, float(turn_contact_frame)), "%s: walk phase advanced during the planted turn" % weapon)
			await physics_frame
			var head := player._pose_head_position(player.hero_sprite) + player.global_position
			if player.hero_sprite.flip_h != previous_facing:
				check(head.distance_to(previous_head) < 15.0, "%s: head jumped across the collision body on the mirrored frame" % weapon)
				checked_flip = true
			previous_facing = player.hero_sprite.flip_h
			previous_head = head
		check(checked_flip, "%s: pivot never showed the next direction" % weapon)
		check(player._visual_state == RoguePlayer.VisualState.RUN and player.hero_sprite.texture == player._run_texture(turn_contact_frame), "%s: turn did not resume at its planted run frame" % weapon)
		check(not player._pose_transition.visible, "%s: pivot exit overlaid an outgoing player pose" % weapon)
		Input.action_release(&"move_left")
	player.queue_free()
	floor_body.queue_free()
	await process_frame
	for failure in failures:
		push_error(failure)
	print("player_action_rhythm_smoke: ", "PASS" if failures.is_empty() else "FAIL")
	quit(0 if failures.is_empty() else 1)


func check_room_entry() -> void:
	for action in [&"jump", &"dash"]:
		await reset(WeaponCatalog.SWORD)
		player.enter_room(Vector2(400, 470), 0)
		var origin := player.position.x
		Input.action_press(&"move_right")
		while player._arrival_remaining > 0.09:
			await physics_frame
		check(is_equal_approx(origin, player.position.x) and counts.get(action, 0) == 0, "Room entry let the player act before spawning")
		await press(action)
		await frames(9)
		check(counts.get(action, 0) == 1 and player.position.x > origin, "Room entry swallowed a late %s" % action)
		check(player._hurt_invulnerability_remaining > 1.8, "Faster entry lost the original spawn protection")
		Input.action_release(&"move_right")
	await reset(WeaponCatalog.SWORD)
	player.enter_room(Vector2(400, 470), 0)
	await press(&"jump")
	await frames(38)
	check(counts.get(&"jump", 0) == 0, "Room entry kept an expired jump request")


func check_dash(weapon: StringName) -> void:
	Input.action_press(&"move_right")
	await frames(16)
	# Isolate the dash's own immunity from the protection granted by reset().
	player._hurt_invulnerability_remaining = 0.0
	Input.action_press(&"dash")
	for tick in range(4):
		await physics_frame
		if player._dash_remaining > 0.0:
			break
	Input.action_release(&"dash")
	check(counts.get(&"dash", 0) == 1, "%s: dash input did not start the action" % weapon)
	var launch_texture := player.hero_sprite.texture
	var launch_file := "hero_sprint_push.png" if weapon == WeaponCatalog.SWORD else "hero_jump_takeoff.png"
	check(launch_texture.resource_path.get_file() == launch_file, "%s: dash launch skipped its loaded pose" % weapon)
	check(not player.receive_enemy_attack(player.position, 7, &"test"), "%s: dash lost its invulnerability" % weapon)
	var echo_found := false
	for node in root.get_children():
		if node.get_script() == RoguePlayer.DASH_ECHO_SCRIPT and node.texture == launch_texture:
			echo_found = true
	check(echo_found, "%s: world-space echo did not capture the launch pose" % weapon)
	var shown_poses := {}
	var single_silhouette := true
	var at_dash_speed := true
	var feet_respect_ground := true
	var launch_boot: Vector2 = RoguePlayer.POSE_ANCHORS.DASH_LAUNCH_BOOTS[weapon]
	var extend_boot: Vector2 = RoguePlayer.POSE_ANCHORS.DASH_EXTEND_BOOTS[weapon]
	var first_dash_x := player.position.x
	var last_dash_x := first_dash_x
	var physics_step := player.get_physics_process_delta_time()
	var ground_duration := 0.0
	for tick in range(30):
		if player._dash_remaining <= 0.0:
			break
		var texture_path := player.hero_sprite.texture.resource_path
		var pose_file := texture_path.get_file()
		shown_poses[pose_file] = true
		if pose_file == launch_file:
			feet_respect_ground = feet_respect_ground and absf(player._pose_boot_position(launch_boot).y + player.position.y - 500.0) < 0.25
		elif pose_file == "hero_jump_fall.png":
			feet_respect_ground = feet_respect_ground and player._pose_boot_position(extend_boot).y + player.position.y < 500.25
		if weapon != WeaponCatalog.SWORD:
			check(texture_path.begins_with(RoguePlayer.WEAPON_POSE_DIRECTORIES[weapon]), "%s: dash displayed another weapon" % weapon)
		single_silhouette = single_silhouette and not player._pose_transition.visible
		at_dash_speed = at_dash_speed and is_equal_approx(player.velocity.x, player.dash_speed)
		last_dash_x = player.position.x
		ground_duration += physics_step
		await physics_frame
	var travel_file := "hero_jump_apex_v2.png" if weapon == WeaponCatalog.SWORD else "hero_jump_apex.png"
	check(shown_poses.has(travel_file) and shown_poses.has("hero_jump_fall.png"), "%s: dash missed its travel or extension silhouette" % weapon)
	check(feet_respect_ground, "%s: grounded dash launch or extension clipped through the floor" % weapon)
	check(at_dash_speed and absf(ground_duration - player.dash_duration) < 0.018, "%s: dash speed or duration changed" % weapon)
	check(absf(last_dash_x - first_dash_x - (ground_duration - physics_step) * player.dash_speed) < 0.05, "%s: dash travel no longer matches its velocity" % weapon)
	check(single_silhouette, "%s: dash blended a second player outline" % weapon)
	check(player._visual_state == RoguePlayer.VisualState.DASH_RECOVERY, "%s: ground dash skipped its recovery contact" % weapon)
	var recovery_file := "hero_sprint_brace.png" if weapon == WeaponCatalog.SWORD else "hero_land.png"
	check(player.hero_sprite.texture.resource_path.get_file() == recovery_file and not player._pose_transition.visible, "%s: dash exit did not show a clean catch pose" % weapon)
	await frames(9)
	check(player._visual_state == RoguePlayer.VisualState.RUN and not player._pose_transition.visible, "%s: dash recovery did not return cleanly to running" % weapon)
	check(player.receive_enemy_attack(player.position, 7, &"test"), "%s: dash invulnerability outlasted the action" % weapon)
	await reset(weapon)
	await press(&"dash")
	while player._dash_remaining > 0.0:
		await physics_frame
	await frames(7)
	check(player._visual_state == RoguePlayer.VisualState.DASH_RECOVERY and player.hero_sprite.texture.resource_path.get_file() == recovery_file, "%s: a dash without move input lost its skid posture" % weapon)
	await frames(15)
	check(is_zero_approx(player.velocity.x) and player._visual_state == RoguePlayer.VisualState.IDLE, "%s: dash without move input did not settle to idle" % weapon)
	await reset(weapon)
	Input.action_press(&"move_left")
	await press(&"jump")
	await frames(5)
	await press(&"dash")
	check(not player.is_on_floor() and player.hero_sprite.flip_h and is_equal_approx(player.velocity.x, -player.dash_speed), "%s: air dash lost its leftward travel" % weapon)
	while player._dash_remaining > 0.0:
		await physics_frame
	check(player._visual_state in [RoguePlayer.VisualState.JUMP_RISE, RoguePlayer.VisualState.JUMP_FALL] and not player._pose_transition.visible, "%s: air dash exit showed a ground pose or duplicate outline" % weapon)
	Input.action_release(&"move_left")


func check_moving_slash(weapon: StringName) -> void:
	var hit_progress: Array[float] = []
	var capture_hit := func(_origin: Vector2, _facing: float) -> void:
		hit_progress.append(player._attack_elapsed / player.attack_duration)
	player.attack_hit.connect(capture_hit)
	Input.action_press(&"move_right")
	await frames(22)
	Input.action_press(&"attack")
	await frames(1)
	Input.action_release(&"attack")
	check(player._moving_ground_slash, "%s: moving attack did not select the grounded slash" % weapon)
	var exit_frame := player._moving_slash_exit_frame()
	var visible_poses := {}
	var minimum_speed := player.velocity.x
	var planted_positions: Array[Vector2] = []
	var follow_heights: Array[float] = []
	while player._attack_remaining > 0.0:
		visible_poses[player.hero_sprite.texture] = true
		minimum_speed = minf(minimum_speed, player.velocity.x)
		if weapon != WeaponCatalog.SWORD and player._is_planted_strike(player.hero_sprite.texture):
			var boot: Vector2 = RoguePlayer.POSE_ANCHORS.FORWARD_STRIKE_BOOTS[weapon]
			var sprite := player.hero_sprite
			planted_positions.append(sprite.transform * (boot + sprite.offset) + player.global_position)
		elif weapon != WeaponCatalog.SWORD and player.hero_sprite.texture.resource_path.get_file() == "hero_attack_forward_follow.png":
			var boot: Vector2 = RoguePlayer.POSE_ANCHORS.FORWARD_FOLLOW_BOOTS[weapon]
			follow_heights.append(player._pose_boot_position(boot).y + player.global_position.y)
		await physics_frame
	match weapon:
		WeaponCatalog.SWORD:
			check(visible_poses.has(RoguePlayer.HERO_MOVING_SLASH_LOAD), "Moon sword missed its loading pose")
			check(visible_poses.has(RoguePlayer.HERO_MOVING_SLASH_RELEASE), "Moon sword missed its release pose")
			check(visible_poses.has(RoguePlayer.HERO_SLASH), "Moon sword missed its hit pose")
			check(visible_poses.has(RoguePlayer.HERO_MOVING_SLASH_STEP), "Moon sword missed its recovery step")
		_:
			var strike_pose := player._weapon_pose_texture(&"hero_attack_forward_strike", RoguePlayer.HERO_SLASH)
			check(visible_poses.has(strike_pose), "%s: running swing missed its hit pose" % weapon)
			check(visible_poses.has(player._run_texture(exit_frame)), "%s: running swing missed its recovery step" % weapon)
			check(not planted_positions.is_empty(), "%s: running swing never planted a boot" % weapon)
			if not planted_positions.is_empty():
				for contact in planted_positions:
					check(absf(contact.y - 500.0) < 0.25 and absf(contact.x - planted_positions[0].x) < 1.0, "%s: the planted boot moved during the hit pose (start %s, now %s)" % [weapon, planted_positions[0], contact])
			check(not follow_heights.is_empty(), "%s: running swing skipped its follow-through" % weapon)
			for height in follow_heights:
				check(absf(height - 500.0) < 0.25, "%s: recovery foot missed the floor at y=%.2f" % [weapon, height])
	var minimum_ratio := minimum_speed / player.run_speed
	if weapon == WeaponCatalog.TWIN_BLADES:
		check(minimum_ratio > 0.24 and minimum_ratio < 0.50, "Twin blades should carry some speed through the cut")
	elif weapon == WeaponCatalog.GREATSWORD:
		check(minimum_ratio < 0.14, "Greatsword should plant for the hit")
	else:
		check(minimum_ratio < 0.36, "Moon sword should brake for the hit")
	check(player.velocity.x > player.run_speed * 0.66, "%s: running swing did not reaccelerate on recovery" % weapon)
	check(hit_progress.size() == 1 and absf(hit_progress[0] - RoguePlayer.ATTACK_HIT_PROGRESS) < 0.065, "%s: running swing changed the attack timing" % weapon)
	check(player._run_cycle >= float(exit_frame) and player._run_cycle < float(exit_frame + 2), "%s: running swing did not return to the matching stride" % weapon)
	player.attack_hit.disconnect(capture_hit)
	Input.action_release(&"move_right")


func check_airborne_motion(weapon: StringName) -> void:
	await reset(weapon)
	Input.action_press(&"move_right")
	await frames(20)
	var run_speed := player.velocity.x
	var floor_y := player.position.y + RoguePlayer.BODY_FLOOR_OFFSET
	await press(&"jump")
	check(counts.get(&"jump", 0) == 1 and not player.is_on_floor(), "%s: running jump did not leave the floor" % weapon)
	var saw_rise := false
	var saw_fall := false
	var kept_speed := true
	var single_silhouette := true
	var boot: Vector2 = RoguePlayer.POSE_ANCHORS.LANDING_BOOTS[weapon]
	for tick in range(60):
		if player.is_on_floor():
			break
		kept_speed = kept_speed and is_equal_approx(player.velocity.x, run_speed)
		single_silhouette = single_silhouette and not player._pose_transition.visible
		saw_rise = saw_rise or player._visual_state == RoguePlayer.VisualState.JUMP_RISE
		saw_fall = saw_fall or player._visual_state == RoguePlayer.VisualState.JUMP_FALL
		await physics_frame
	check(player.is_on_floor() and saw_rise and saw_fall, "%s: running jump missed ascent, descent or floor contact" % weapon)
	check(kept_speed and single_silhouette, "%s: running jump slowed or drew an outgoing body" % weapon)
	check(player._visual_state == RoguePlayer.VisualState.LAND and player.hero_sprite.texture.resource_path.get_file() == "hero_land.png" and not player._pose_transition.visible, "%s: first contact did not show the landing silhouette alone" % weapon)
	check(absf(player._pose_boot_position(boot).y + player.position.y - floor_y) < 0.25, "%s: the landing boot missed the floor" % weapon)
	var hard_duration := player._landing_recovery_duration
	var first_run_pose: Texture2D
	for tick in range(20):
		var texture := player.hero_sprite.texture
		if first_run_pose == null and texture.resource_path.get_file().begins_with("hero_run_"):
			first_run_pose = texture
		if player._visual_state == RoguePlayer.VisualState.RUN:
			break
		await physics_frame
	check(player._visual_state == RoguePlayer.VisualState.RUN and first_run_pose == player._run_texture(0), "%s: the first step after landing skipped its contact pose" % weapon)
	check(is_equal_approx(player.velocity.x, run_speed), "%s: visual landing altered horizontal speed" % weapon)

	await reset(weapon)
	Input.action_press(&"move_right")
	await frames(20)
	# A short fall isolates impact speed while the player carries the same run momentum.
	player.position.y -= 12.0
	await physics_frame
	for tick in range(24):
		if player.is_on_floor() and player._visual_state == RoguePlayer.VisualState.LAND:
			break
		await physics_frame
	check(player.is_on_floor() and player._visual_state == RoguePlayer.VisualState.LAND and player._landing_recovery_duration < hard_duration, "%s: a small drop needs a shorter recovery than a running jump" % weapon)

	await reset(weapon)
	await press(&"jump")
	await frames(8)
	await press(&"jump")
	check(counts.get(&"jump", 0) == 2 and player._air_jumps_used == 1 and player.velocity.y < 0.0, "%s: the second jump was lost" % weapon)
	check(player.hero_sprite.texture.resource_path.get_file() == "hero_jump_takeoff.png" and not player._pose_transition.visible, "%s: the second jump did not show one fresh takeoff pose" % weapon)
	for tick in range(80):
		if player.is_on_floor():
			break
		await physics_frame
	check(player._visual_state == RoguePlayer.VisualState.LAND, "%s: standing jump did not return to a landing pose" % weapon)
	var standing_duration := player._landing_recovery_duration
	Input.action_press(&"move_right")
	await frames(2)
	check(player.velocity.x > 0.0 and player._landing_recovery_duration < standing_duration, "%s: moving during a standing landing kept the long crouch" % weapon)
	Input.action_release(&"move_right")


func check_reversal_cancel(weapon: StringName) -> void:
	await reset(weapon)
	Input.action_press(&"move_right")
	await frames(20)
	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	for tick in range(16):
		if player._visual_state == RoguePlayer.VisualState.TURN:
			break
		await physics_frame
	check(player._visual_state == RoguePlayer.VisualState.TURN and not player.hero_sprite.flip_h, "%s: reversal flipped before the planted pivot" % weapon)
	Input.action_release(&"move_left")
	Input.action_press(&"move_right")
	var never_flipped := true
	for tick in range(10):
		await physics_frame
		never_flipped = never_flipped and not player.hero_sprite.flip_h
	check(never_flipped and player._turn_remaining <= 0.0 and player.velocity.x > 0.0, "%s: canceling the turn flashed the opposite facing or stalled" % weapon)
	Input.action_release(&"move_right")
