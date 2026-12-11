extends "res://tests/chapter2_late_campaign_combat_smoke.gd"

const BRANCH_ROOM := 37


func run_test() -> void:
	create_timer(180.0).timeout.connect(func(): fail("Branch combat timed out"); quit(1))
	for weapon in WeaponCatalog.all_weapon_ids():
		for branch in [0, 1]:
			if not await complete_branch(weapon, branch):
				quit(1)
				return
	print("chapter2_branch_combat_smoke: PASS")
	quit()


func complete_branch(weapon: StringName, branch: int) -> bool:
	var run := await start_campaign(weapon, BRANCH_ROOM)
	if run.is_empty():
		return false
	var journey: Node = run.journey
	await create_timer(1.8).timeout
	if journey._branch_sign_text() != "靠近路标选择路线":
		return fail("Room 37: sign did not advertise its approach at the entrance")
	await press_interact_event()
	if journey.ritual_open or is_instance_valid(journey.room_portal):
		return fail("Room 37: distant interaction bypassed the route sign")
	if not await walk_to_x(journey.player, journey.BRANCH_SIGN.x):
		return fail("Room 37: player could not reach the sign")
	journey.using_controller = true
	var interact_button: String = journey.input_settings.get_action_prompt(&"interact", true)
	if not journey._branch_sign_text().begins_with(interact_button):
		return fail("Room 37: sign did not display the active device binding")
	var activate := InputEventJoypadButton.new()
	activate.button_index = JOY_BUTTON_RIGHT_SHOULDER
	activate.pressed = true
	Input.parse_input_event(activate)
	await physics_frame
	await physics_frame
	var release := activate.duplicate() as InputEventJoypadButton
	release.pressed = false
	Input.parse_input_event(release)
	if journey.choice_kind != &"branch" or not journey.reward_cards[0].description.contains("登上中台") or not journey.reward_cards[1].description.contains("灼烧圈"):
		return fail("Room 37: route cards did not explain the two actual encounters")
	await choose_card(KEY_1 + branch)
	if journey.reward_feedback.visible or not journey.route_hint_panel.visible:
		return fail("Room 37: the selected route must appear without a reward banner covering the ground")
	var disk := STORE.new(continue_path, true, "")
	if not disk.load_snapshot():
		return fail("Room 37: the route choice did not write the entry checkpoint")
	var saved := disk.get_snapshot()
	if journey.branch_choices.get(BRANCH_ROOM, -1) != branch or int(saved.branches.get(str(BRANCH_ROOM), -1)) != branch:
		return fail("Room 37: the branch was not committed to the entry checkpoint")
	if int(saved.gold) != INITIAL_GOLD or int(saved.health) != INITIAL_HEALTH or is_instance_valid(journey.room_portal):
		return fail("Room 37: choosing a route must start combat before any reward")
	if branch == 0:
		if journey.living_enemies().size() != 1 or not is_instance_valid(journey.guard) or not await take_upper_route(journey, 2):
			return fail("Room 37: the documented stair route did not reach the guard")
	elif journey.living_enemies().size() != 2:
		return fail("Room 37: the lower route did not spawn two beetles")
	if not await clear_encounter(journey, true):
		return false
	var exit_health := await enter_portal(journey)
	if exit_health < 1 or journey.room_index != BRANCH_ROOM - 20:
		return fail("Room 37: a genuine clear did not lead to the next room")
	if journey.gold != INITIAL_GOLD + 12 or not disk.load_snapshot() or int(disk.get_snapshot().gold) != journey.gold:
		return fail("Room 37: the branch reward did not reach the same continue file exactly once")
	print("Room 37 / %s / %s: finished with %d HP and the original 12 gold" % [weapon, "upper" if branch == 0 else "lower", exit_health])
	current_scene = null
	journey.queue_free()
	await settle_scene()
	return cleanup_profiles(run.store)
