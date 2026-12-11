extends "res://tests/chapter2_late_campaign_combat_smoke.gd"

const ANTECHAMBER := 38


func run_test() -> void:
	create_timer(180.0).timeout.connect(func(): fail("Antechamber combat timed out"); quit(1))
	for weapon in WeaponCatalog.all_weapon_ids():
		for upper in [false, true]:
			if not await complete_route(weapon, upper):
				quit(1)
				return
	print("chapter2_antechamber_combat_smoke: PASS")
	quit()


func complete_route(weapon: StringName, upper: bool) -> bool:
	var run := await start_campaign(weapon, ANTECHAMBER)
	if run.is_empty():
		return false
	var scene: Node = run.journey
	var order: Array[int] = []
	for enemy: RogueEnemy in scene.living_enemies():
		var enemy_id := enemy.get_instance_id()
		enemy.defeated.connect(func(): order.append(enemy_id))
	var first_id: int = scene.caster.get_instance_id() if upper else scene.guard.get_instance_id()
	await create_timer(1.8).timeout
	if upper:
		if not await take_upper_route(scene):
			return fail("Room 38: the high route could not reach the caster's tier")
	elif not await counter_from_refuge(scene):
		return false
	if not await clear_encounter(scene, true):
		return false
	if order.is_empty() or order[0] != first_id:
		return fail("Room 38: the chosen approach did not isolate its first foe")
	var health := await enter_portal(scene)
	if health < 1 or scene.room_index != ANTECHAMBER + 1 - 21:
		return fail("Room 38: the exit did not reach the supply room")
	if int(run.store.get_snapshot().gold) != INITIAL_GOLD + 12:
		return fail("Room 38: the encounter did not deposit its original reward once")
	print("Room 38 / %s / %s: cleared with %d health" % [weapon, "upper" if upper else "lower", health])
	current_scene = null
	scene.queue_free()
	await settle_scene()
	return cleanup_profiles(run.store)


func counter_from_refuge(scene: Node) -> bool:
	var player: RoguePlayer = scene.player
	var guard: RogueEnemy = scene.guard
	var shelf: Rect2 = scene.platforms[1]
	if not await walk_to_x(player, guard.lane_left - 13.0) or guard.charge_state != GUARD.ChargeState.WINDUP:
		return fail("Room 38: did not provoke a ground charge before the refuge")
	release_inputs()
	Input.action_press(&"jump")
	await physics_frame
	await physics_frame
	Input.action_release(&"jump")
	await create_timer(0.70).timeout
	if not player.is_on_floor() or absf(player.position.y - (shelf.position.y - 28.0)) > 4.0 or guard.charge_state != GUARD.ChargeState.RECOVER:
		return fail("Room 38: jumping above the charge did not land on the refuge during recovery")
	var guard_health := guard.get_current_health()
	Input.action_press(&"aim_down")
	Input.action_press(&"jump")
	await physics_frame
	await physics_frame
	Input.action_release(&"jump")
	Input.action_press(&"attack")
	await physics_frame
	await physics_frame
	release_inputs()
	await create_timer(0.28).timeout
	if guard.get_current_health() >= guard_health or player.get_current_health() != INITIAL_HEALTH:
		return fail("Room 38: the drop-through counter could not hit the guard safely")
	print("Room 38 / %s: landed above the charge and countered without damage" % player.get_weapon_id())
	return true
