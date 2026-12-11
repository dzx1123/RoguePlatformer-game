extends "res://tests/chapter2_late_campaign_combat_smoke.gd"

const LIGHT_BUILD := {
	"health": 90, "max_health": 100, "gold": 40, "seed": 762211,
	"upgrades": {&"tempered_edge": 1, &"extended_guard": 1, &"resonant_focus": 1},
}
const VITALITY_BUILD := {
	"health": 110, "max_health": 140, "gold": 32, "seed": 762337,
	"upgrades": {&"vitality_rune": 2, &"battle_rhythm": 2, &"swift_step": 1},
}

func run_test() -> void:
	create_timer(600.0).timeout.connect(func(): fail("Full chapter combat timed out"); quit(1))
	var weapons := WeaponCatalog.all_weapon_ids()
	for argument in OS.get_cmdline_user_args():
		if StringName(argument) in weapons:
			weapons = [StringName(argument)]
			break
	var fixture: Dictionary = {}
	if "light_build" in OS.get_cmdline_user_args():
		fixture = LIGHT_BUILD
	elif "vitality_build" in OS.get_cmdline_user_args():
		fixture = VITALITY_BUILD
	if "hard" in OS.get_cmdline_user_args():
		fixture = fixture.duplicate()
		fixture.difficulty = CombatBudget.HARD
	elif "easy" in OS.get_cmdline_user_args():
		fixture = fixture.duplicate()
		fixture.difficulty = CombatBudget.EASY
	for weapon in weapons:
		if not await play_chapter(weapon, fixture):
			quit(1)
			return
	print("chapter2_whole_combat_smoke: PASS")
	quit()


func play_chapter(weapon: StringName, fixture: Dictionary) -> bool:
	var run := await start_campaign(weapon, 21, fixture)
	if run.is_empty():
		return false
	var journey: Node = run.journey
	var store: RunContinueStore = run.store
	var progression: ProgressionStore = run.progression
	var telemetry: RunTelemetry = run.telemetry
	var completed_before: int = telemetry.get_current_run_snapshot().rooms.size()
	var run_number := int(journey.campaign.run_number)
	var expected_choices: Dictionary = {}
	var expected_shards := 0
	for room in range(21, 41):
		await create_timer(1.8).timeout
		var starting_health: int = journey.player.get_current_health()
		if room in [30, 35] and (not journey.wave_status_panel.visible or not journey.wave_status_label.text.begins_with("第 1/2 波")):
			return fail("Room %d: the first wave is not shown in the HUD" % room)
		if room in [23, 25, 27, 32, 36, 38] and not await take_upper_route(journey):
			return fail("Room %d: high route to the caster failed" % room)
		if room == 33:
			if await enter_portal(journey) < 1 or journey.choice_kind != &"trial":
				return fail("Room 33: trial could not be opened through its portal")
			await choose_card(KEY_1)
			await process_frame
			if not journey.wave_status_panel.visible or not journey.wave_status_label.text.begins_with("第 1/2 波"):
				return fail("Room 33: accepting the trial did not show the first wave")
		if room == 37 and not await choose_branch(journey, int(weapon != WeaponCatalog.SWORD)):
			return false
		if room == 40:
			expected_shards = int(journey.campaign.run_shards) + journey.overseer.get_essence_reward() + 8
			if not await BOSS_COMBAT.clear_boss(journey):
				return false
		elif not await clear_encounter(journey, true):
			return false
		if room == 29 and not await claim_side_chest(journey, store):
			return false
		var health_at_exit := await enter_portal(journey)
		if health_at_exit < 1:
			return fail("Room %d: player did not reach the real exit" % room)
		if room in [30, 33, 35] and journey.wave_status_panel.visible:
			return fail("Room %d: the HUD still shows a wave after combat" % room)
		if room == 40:
			print("Whole chapter room 40 / %s: health %d -> %d" % [weapon, starting_health, health_at_exit])
			break
		var before: Dictionary = journey.player.get_run_upgrade_counts()
		if not await choose_room_reward(journey):
			return fail("Room %d: unhandled reward %s" % [room, journey.choice_kind])
		var next_health: int = journey.player.get_current_health()
		var build: Dictionary = journey.player.get_run_upgrade_counts()
		for upgrade in build:
			if int(build[upgrade]) > int(before.get(upgrade, 0)):
				expected_choices[room] = str(upgrade)
		if not check_room_checkpoint(journey, store, room + 1, weapon, next_health, build):
			return false
		if int(store.get_snapshot().gold) != journey.gold or int(store.get_snapshot().campaign.run_shards) != int(journey.campaign.run_shards):
			return fail("Room %d: checkpoint did not carry gold and shards" % room)
		print("Whole chapter room %d / %s: health %d -> %d, gold %d" % [room, weapon, starting_health, next_health, journey.gold])
	await settle_scene()
	var main := current_scene
	if not is_instance_valid(main) or not main.scene_file_path.ends_with("Main.tscn") or not main._flow_state.run_complete:
		return fail("The final exit did not reach official settlement")
	if main._lives_remaining != INITIAL_LIVES or main.player.get_weapon_id() != weapon or main._run_seed != starting_seed or main._run_number != run_number:
		return fail("The chapter did not preserve lives, weapon, seed, and run number through victory")
	if main._selected_difficulty != starting_difficulty:
		return fail("Victory did not preserve the saved difficulty")
	var finished_slot := STORE.new(continue_path, true, "")
	var disk_progression := ProgressionStore.new(progression_path)
	if finished_slot.load_snapshot() or not disk_progression.load_progress():
		return fail("Victory left a continue file or did not write progression")
	if progression.get_runs_completed() != 1 or disk_progression.get_runs_completed() != 1:
		return fail("Victory was not recorded exactly once")
	if disk_progression.get_meta_shards() != expected_shards:
		return fail("Victory banked %d shards instead of %d" % [disk_progression.get_meta_shards(), expected_shards])
	var history := telemetry.get_history()
	if history.size() != 1 or not history[0].victory or history[0].rooms.size() != completed_before + 20:
		return fail("Telemetry did not record one victory with all 20 rooms")
	for index in range(20):
		if int(history[0].rooms[completed_before + index].room_number) != index + 21:
			return fail("Second chapter telemetry lost the room order")
	if not check_reward_telemetry(history[0], expected_choices):
		return false
	print("Whole chapter / %s: official victory, %d damage, %d lives remaining" % [weapon, history[0].damage_taken, main._lives_remaining])
	current_scene = null
	main.queue_free()
	await settle_scene()
	return cleanup_profiles(store)


func check_reward_telemetry(result: Dictionary, expected: Dictionary) -> bool:
	if result.upgrade_choices.size() != expected.size():
		return fail("Upgrade telemetry lost or duplicated a choice")
	for room: Dictionary in result.rooms:
		var choice := str(expected.get(int(room.room_number), ""))
		if room.upgrade_choice != choice or (not choice.is_empty() and not room.upgrade_offers.has(choice)):
			return fail("Room %d did not record its upgrade offer and choice" % int(room.room_number))
	return true


func choose_room_reward(journey: Node) -> bool:
	match journey.choice_kind:
		&"":
			return true
		&"ritual":
			var missing: int = journey.player.get_max_health() - journey.player.get_current_health()
			await choose_card(KEY_2 if missing >= 15 else KEY_1)
		&"toll":
			await choose_card(KEY_1 + journey.offered.size())
		&"upgrade", &"rare":
			var index := 0
			for card in journey.reward_cards:
				if card.id in [&"vitality_rune", &"second_wind"]:
					index = journey.reward_cards.find(card)
					break
			await choose_card(KEY_1 + index)
		&"shop":
			for index in journey.reward_cards.size():
				var card: Dictionary = journey.reward_cards[index]
				if card.id in [&"vitality_rune", &"second_wind"] and int(card.cost) <= journey.gold:
					await choose_card(KEY_1 + index)
					return journey.choice_kind == &""
			await press_interact_event()
		&"supply":
			await choose_card(KEY_1 if journey.player.get_current_health() < journey.player.get_max_health() else KEY_2)
		_:
			return false
	return journey.choice_kind == &""
