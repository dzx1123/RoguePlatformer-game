extends "res://tests/chapter2_late_campaign_combat_smoke.gd"

const ROOM := 35
const ROOM_ENTRY := {
	"health": 48, "max_health": 160, "gold": 91, "seed": 762337,
	"upgrades": {&"vitality_rune": 3, &"swift_step": 1, &"battle_rhythm": 3, &"fault_line": 1},
}


func run_test() -> void:
	create_timer(60.0).timeout.connect(func(): fail("Furnace counterplay timed out"); quit(1))
	if not await verify_furnace():
		quit(1)
		return
	print("chapter2_furnace_counters_smoke: PASS")
	quit()


func verify_furnace() -> bool:
	var run := await start_campaign(WeaponCatalog.GREATSWORD, ROOM, ROOM_ENTRY)
	if run.is_empty():
		return false
	var journey: Node = run.journey
	var player: RoguePlayer = journey.player
	var guard_enemy = journey.guard
	await create_timer(1.8).timeout
	if not await take_upper_route(journey, 1):
		return fail("The entrance step could not be reached")
	var waiting_lane: Vector2 = journey.MID.FURNACE_WAITING_LANE
	# Let aerial momentum carry the player onto the plate after crossing the ledge.
	if not await walk_to_x(player, waiting_lane.x - 16.0):
		return fail("The marked waiting lane could not be reached from the entrance step")
	release_inputs()
	for frame in range(220):
		await physics_frame
		if guard_enemy.charge_state == GUARD.ChargeState.WINDUP and guard_enemy.state_time <= 0.45 and player.is_on_floor():
			break
	if guard_enemy.charge_state != GUARD.ChargeState.WINDUP or guard_enemy.charge_facing != -1.0:
		return fail("The player could not draw a visible charge from the waiting lane")
	if player.position.x < waiting_lane.x or player.position.x > waiting_lane.y:
		return fail("The player drifted outside the visual marker at %s" % player.position)
	if "capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png("res://test_output/room35_charge_waiting_lane.png") != OK:
			return fail("Furnace waiting lane screenshot failed")
	for frame in range(120):
		await physics_frame
		if guard_enemy.charge_state == GUARD.ChargeState.RECOVER:
			break
	if guard_enemy.charge_state != GUARD.ChargeState.RECOVER or player.get_current_health() != ROOM_ENTRY.health:
		return fail("Waiting on the marked plate did not avoid the full charge and left vent")
	if journey.beetle.state != journey.beetle.State.WAIT:
		return fail("The eastern beetle joined the guard's opening attack")
	if not await clear_encounter(journey, true):
		return false
	var health := await enter_portal(journey)
	if health < 1 or journey.next_wave != 1 or journey.choice_kind != &"upgrade":
		return fail("Clearing the two waves did not open the expected reward")
	var build := player.get_run_upgrade_counts()
	var offer: Dictionary = journey.reward_cards[0]
	var expected_health := preview_offer_health(journey, health, offer)
	record_offer(build, offer)
	await choose_card(KEY_1)
	if not check_room_checkpoint(journey, run.store, ROOM + 1, WeaponCatalog.GREATSWORD, expected_health, build):
		return false
	print("Room 35: avoided the guard's charge from the marked lane and cleared both waves, health at exit=%d" % health)
	current_scene = null
	journey.queue_free()
	await settle_scene()
	return cleanup_profiles(run.store)
