extends "res://tests/chapter2_whole_combat_smoke.gd"

const BOSS_ROOM_INDEX := 19
const CROSS_CHAPTER_BUILD := {&"tempered_edge": 3, &"vitality_rune": 3, &"battle_rhythm": 2}
const BOSS_ENTRY_HEALTH := 150
const BOSS_ENTRY_GOLD := 70
const FIXTURE_RUN_NUMBER := 4

func run_test() -> void:
	create_timer(300.0).timeout.connect(func(): fail("Cross-chapter combat timed out"); quit(1))
	if not await play_chapter(WeaponCatalog.SWORD, {}):
		quit(1)
		return
	print("campaign_boss_to_boss_smoke: PASS")
	quit()


func start_campaign(weapon: StringName, first_room: int, _fixture: Dictionary = {}) -> Dictionary:
	var store := STORE.new(continue_path, true, "")
	if not cleanup_profiles(store):
		return {}
	var main = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	main.save_enabled = false
	main.set_next_run_seed(starting_seed)
	root.add_child(main)
	current_scene = main
	# Author a plausible room-20 entry fixture through Main's own room setup.
	main._continue_store = store
	main._run_number = FIXTURE_RUN_NUMBER
	main._selected_difficulty = CombatBudget.MEDIUM
	main._lives_remaining = INITIAL_LIVES
	main._gold = BOSS_ENTRY_GOLD
	main._run_shards = INITIAL_SHARDS
	main.player.configure_weapon(weapon)
	main.player.restore_run_progression(CROSS_CHAPTER_BUILD, BOSS_ENTRY_HEALTH - main.ROOM_ENTRY_RECOVERY)
	main._telemetry = RunTelemetry.new(telemetry_path)
	main._telemetry.begin_run(starting_seed, main.get_selected_difficulty_name(), weapon)
	main._current_room_index = BOSS_ROOM_INDEX
	main._load_room(main._room_sequence[BOSS_ROOM_INDEX])
	current_scene = null
	main.queue_free()
	await settle_scene()

	main = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	main.continue_save_path = continue_path
	main.progress_save_path = progression_path
	main.telemetry_save_path = telemetry_path
	root.add_child(main)
	current_scene = main
	main._show_start_screen(false)
	if not main._continue_button.visible:
		fail("The generated first-chapter boss checkpoint did not open through title Continue")
		return {}
	main._continue_button.pressed.emit()
	await create_timer(1.6).timeout
	if main._current_room_index != BOSS_ROOM_INDEX or main.player.get_current_health() != BOSS_ENTRY_HEALTH or not is_instance_valid(main._boss_enemy):
		fail("Title Continue did not restore a live first-chapter boss encounter")
		return {}
	if main._run_number != FIXTURE_RUN_NUMBER:
		fail("Title Continue changed the saved run number from %d to %d" % [FIXTURE_RUN_NUMBER, main._run_number])
		return {}
	var telemetry: RunTelemetry = main._telemetry
	var progression: ProgressionStore = main._progression
	var finished_room := {}
	for enemy: RogueEnemy in main._enemies:
		enemy.defeated.connect(func() -> void:
			if main._enemies.is_empty():
				finished_room.merge({"health": main.player.get_current_health(), "gold": main._gold, "shards": main._run_shards})
		)
	if not await clear_first_boss(main):
		return {}

	await settle_scene()
	var journey := current_scene
	if not is_instance_valid(journey) or not journey.scene_file_path.ends_with("Chapter2Journey.tscn"):
		fail("Clearing the first boss and its escorts did not open the second chapter")
		return {}
	if finished_room.is_empty() or not store.load_snapshot():
		fail("The final combat state or its replacement checkpoint was missing")
		return {}
	if not check_room_checkpoint(journey, store, first_room, weapon, finished_room.health, CROSS_CHAPTER_BUILD):
		return {}
	var room_results: Array = telemetry.get_current_run_snapshot().rooms
	if room_results.size() != 1 or room_results[0].room_number != 20 or float(room_results[0].boss_kill_time) <= 0.0 or room_results[0].outcome != "chapter_complete":
		fail("The two boss encounters did not share one telemetry record")
		return {}
	if progression.get_runs_completed() != 0 or journey.campaign_runtime.telemetry != telemetry:
		fail("The first boss settled progression before the final boss")
		return {}
	if journey.gold != finished_room.gold or int(journey.campaign.run_shards) != finished_room.shards or int(journey.campaign.run_number) != FIXTURE_RUN_NUMBER:
		fail("The chapter checkpoint changed inherited spoils or the run number")
		return {}
	print("First boss and escorts cleared with normal input, entered room 21 with %d health and %d gold" % [journey.player.get_current_health(), journey.gold])
	return {"journey": journey, "store": journey.checkpoint_store, "progression": progression, "telemetry": telemetry}


func clear_first_boss(main: Node) -> bool:
	var player: RoguePlayer = main.player
	var boss: RogueEnemy = main._boss_enemy
	var phases: Array[int] = [boss.get_boss_phase()]
	boss.boss_phase_changed.connect(func(phase: int): phases.append(phase))
	for step in range(1800):
		release_inputs()
		if not is_instance_valid(main):
			return phases == [1, 2, 3] or fail("The first boss did not enter all three phases")
		if player.is_dead():
			return fail("Player died in the first boss room")
		if not main._enemies.is_empty():
			var target: RogueEnemy = main._enemies[0]
			for enemy: RogueEnemy in main._enemies:
				if enemy.position.distance_squared_to(player.position) < target.position.distance_squared_to(player.position):
					target = enemy
			var offset := target.position - player.position
			if absf(offset.x) > 40.0 or step % 24 == 0:
				Input.action_press(&"move_right" if offset.x > 0 else &"move_left")
			if offset.y < -60.0 and step % 9 == 0:
				Input.action_press(&"jump")
			elif offset.y > 60.0 and player.is_on_floor() and step % 12 == 0:
				Input.action_press(&"aim_down")
				Input.action_press(&"jump")
			if absf(offset.x) < 125.0 and absf(offset.y) < 70.0:
				if step % 5 == 0:
					Input.action_press(&"attack")
				if step % 36 == 0:
					Input.action_press(&"skill")
		await physics_frame
		await physics_frame
	return fail("First boss encounter timed out")
