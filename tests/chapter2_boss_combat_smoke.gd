extends SceneTree

const BOSS := preload("res://scripts/forge_overseer_prototype.gd")

func _initialize() -> void:
	call_deferred("run_test")

static func release_inputs() -> void:
	for action in [&"move_left", &"move_right", &"jump", &"aim_down", &"attack", &"skill", &"dash", &"interact"]:
		Input.action_release(action)

func run_test() -> void:
	create_timer(180).timeout.connect(func(): push_error("Boss combat timeout"); quit(1))
	var scene = load("res://scenes/Chapter2Journey.tscn").instantiate()
	scene.persistence_enabled = false
	root.add_child(scene)
	for weapon in WeaponCatalog.all_weapon_ids():
		scene._load_layout(19)
		scene.player.configure_weapon(weapon)
		await create_timer(1.8).timeout
		var boss = scene.overseer
		assert(boss.is_on_floor() and absf(boss.get_impact_bounds().end.y - 620.0) < 1.0, "Boss art feet must meet physical floor")
		if not await clear_boss(scene):
			quit(1)
			return
		await create_timer(0.8).timeout
		assert(is_instance_valid(scene.room_portal) and scene.embers.get_child_count() == 0 and not scene.overheat, "Boss defeat must clear hazards and create portal")
		if weapon == WeaponCatalog.all_weapon_ids().back():
			Input.action_press(&"move_right")
			for frame in range(360):
				await physics_frame
				if scene.room_portal.is_in_range(scene.player.global_position):
					break
			Input.action_release(&"move_right")
			assert(scene.room_portal.is_in_range(scene.player.global_position), "Must walk to final portal")
			Input.action_press(&"interact")
			await physics_frame
			await physics_frame
			Input.action_release(&"interact")
			await create_timer(0.4).timeout
			assert(scene.route_complete, "Final portal input must complete the developer journey")
	scene.queue_free()
	await process_frame
	if not await check_pulse_on_player():
		quit(1)
		return
	print("chapter2_boss_combat_smoke: PASS")
	quit()


func check_pulse_on_player() -> bool:
	var settings_path := "res://test_output/forge_pulse_settings_%d.json" % OS.get_process_id()
	var settings := RogueSettingsStore.new(settings_path)
	settings.set_reduced_effects_enabled(true)
	var scene = load("res://scenes/Chapter2Journey.tscn").instantiate()
	scene.input_settings = settings
	scene.persistence_enabled = false
	root.add_child(scene)
	var passed: bool = scene.player.get_reduced_effects_enabled()
	if passed:
		# Probe a real side platform, the marked center of the room, and both lower lanes.
		var lanes := [
			[Vector2(350, 480), false], [Vector2(640, 580), false],
			[Vector2(561, 580), true], [Vector2(563, 580), false],
			[Vector2(717, 580), false], [Vector2(719, 580), true],
			[Vector2(360, 580), true], [Vector2(970, 580), true],
		]
		for lane: Array in lanes:
			if not await check_pulse_lane(scene, lane[0], lane[1]):
				passed = false
				break
	else:
		push_error("Room 40 must preserve the saved reduced-effects setting")
	scene.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_path))
	return passed


func check_pulse_lane(scene: Node, point: Vector2, should_hit: bool) -> bool:
	scene._load_layout(19)
	var boss: BOSS = scene.overseer
	boss.set_physics_process(false)
	await create_timer(1.8).timeout
	scene.player.position = point
	scene.player.velocity = Vector2.ZERO
	await create_timer(0.45).timeout
	if not scene.player.is_on_floor():
		push_error("Room 40 pulse probe did not land on its surface at %s" % point)
		return false
	scene.player.set_current_health(1)
	boss._current_health = floori(boss.get_max_health() * 0.5)
	boss.set_physics_process(true)
	for frame in range(330):
		if boss.state == BOSS.State.PULSE_WARNING and scene.player.get_current_health() != 1:
			push_error("Room 40 warning must leave player health unchanged")
			return false
		if boss.state == BOSS.State.PULSE_HIT:
			if scene.player.is_dead() != should_hit or (should_hit and scene.player.get_last_death_reason() != &"forge_boss_pulse"):
				push_error("Room 40 pulse did not resolve correctly at %s" % point)
				return false
			print("Room 40 reduced effects: surface %s, pulse %s" % [point, "fatal" if should_hit else "safe"])
			return true
		await physics_frame
	push_error("Room 40 pulse did not begin after the phase transition")
	return false


static func clear_boss(scene: Node) -> bool:
	var tree := scene.get_tree()
	var boss: BOSS = scene.overseer
	var weapon: StringName = scene.player.get_weapon_id()
	var saw_second_phase := false
	var saw_core_pulse_impact := false
	var states_seen := {}
	for step in range(2400):
		release_inputs()
		if not is_instance_valid(scene) or scene.player.is_dead():
			push_error("Boss / %s: player died" % weapon)
			return false
		if not is_instance_valid(boss) or boss.get_current_health() <= 0:
			if not saw_second_phase or not saw_core_pulse_impact:
				push_error("Boss / %s: both phases and the pulse impact must run through actual inputs" % weapon)
				return false
			print("Boss / %s: cleared, health=%d, states=%s" % [weapon, scene.player.get_current_health(), states_seen.keys()])
			return true
		states_seen[boss.state] = true
		saw_second_phase = saw_second_phase or boss.phase == 2
		saw_core_pulse_impact = saw_core_pulse_impact or boss.state == BOSS.State.PULSE_HIT
		if "diagnose" in OS.get_cmdline_user_args() and step % 300 == 0:
			print(weapon, " step=", step, " player=", scene.player.position, " hp=", scene.player.get_current_health(), " boss=", boss.position, " hp=", boss.get_current_health(), " state=", boss.state)
		var offset: Vector2 = boss.position - scene.player.position
		if absf(offset.x) > 48 or step % 30 == 0:
			Input.action_press(&"move_right" if offset.x > 0 else &"move_left")
		if offset.y > 65 and scene.player.is_on_floor() and step % 12 == 0:
			Input.action_press(&"aim_down")
			Input.action_press(&"jump")
		var danger := false
		if boss.state == BOSS.State.HAMMER_WARNING and boss.remaining < 0.40:
			danger = boss.hammer_rect.grow(20).has_point(scene.player.position)
		if boss.state == BOSS.State.CHARGE_WARNING and boss.remaining < 0.30:
			danger = boss.get_charge_warning_rect().has_point(scene.player.position - boss.position)
		if boss.state == BOSS.State.PULSE_WARNING and boss.remaining < 0.35:
			danger = boss.core_pulse_hits(scene.player.position)
		for ember in scene.embers.get_children():
			if not ember.impacted and ember.age > 1.10 and scene.player.position.distance_to(ember.landing) < 80:
				danger = true
		for heat: Rect2 in scene.heat_zones:
			if scene.player.position.y > heat.position.y - 35 and scene.player.position.x > heat.position.x - 35 and scene.player.position.x < heat.end.x + 35:
				danger = true
		if danger and scene.player.is_on_floor() and step % 3 == 0:
			Input.action_release(&"aim_down")
			Input.action_press(&"jump")
		# Wait for the signature to resolve once before finishing the boss.
		if (boss.phase == 1 or saw_core_pulse_impact) and absf(offset.x) < 110 and absf(offset.y) < 65:
			if step % 6 == 0:
				Input.action_press(&"attack")
			if step % 60 == 0:
				Input.action_press(&"skill")
		await tree.physics_frame
		await tree.physics_frame
	release_inputs()
	push_error("Boss / %s: combat timed out" % weapon)
	return false
