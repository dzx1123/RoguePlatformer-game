extends SceneTree

const CAMPAIGN_SAVE := "res://test_output/chapter2_weapon_switch_campaign.json"
const PROFILE_SAVE := "res://test_output/chapter2_weapon_switch_profile.json"
const TELEMETRY_SAVE := "res://test_output/chapter2_weapon_switch_telemetry.json"

func _initialize() -> void:
	call_deferred("run_test")

func press_switch() -> void:
	Input.action_press(&"cycle_weapon")
	await process_frame
	await process_frame
	Input.action_release(&"cycle_weapon")
	await process_frame

func run_test() -> void:
	create_timer(25.0).timeout.connect(func(): quit(1))
	var scene = load("res://scenes/Chapter2Journey.tscn").instantiate()
	scene.persistence_enabled = false
	root.add_child(scene)
	await create_timer(1.8).timeout
	assert(scene.campaign_hud.get_node("BottomHUD/WeaponPanel/WeaponSwitch").visible)
	var lives_label: Label = scene.campaign_hud.get_node("BottomHUD/VitalsPanel/Lives")
	var room_label: Label = scene.campaign_hud.get_node("RoomCard/RoomProgress")
	assert(lives_label.text == "命数 ●●●   中等" and not lives_label.text.contains("普通"))
	assert(room_label.text == "余烬铸庭  ·  21/40 房")
	scene.player.configure_weapon(WeaponCatalog.TWIN_BLADES)
	var seen: Array[StringName] = []
	for index in range(3):
		await press_switch()
		seen.append(scene.player.get_weapon_id())
		assert(scene.checkpoint.weapon_id == str(scene.player.get_weapon_id()))
	for weapon in WeaponCatalog.all_weapon_ids():
		assert(seen.has(weapon))
	scene._toggle_pause()
	var before: StringName = scene.player.get_weapon_id()
	await press_switch()
	assert(scene.player.get_weapon_id() == before)
	scene._toggle_pause()
	# Formal campaign availability must remain restricted to actual unlocks.
	scene.campaign_runtime.telemetry = RunTelemetry.new()
	scene.campaign = {"seed": 1, "difficulty": 1, "lives": 3, "run_shards": 0, "run_number": 1}
	for difficulty_case in [["简单", 0], ["中等", 1], ["困难", 2]]:
		scene.campaign.difficulty = difficulty_case[1]
		await process_frame
		assert(lives_label.text.ends_with(str(difficulty_case[0])))
	scene.campaign.difficulty = 1
	var unlocked: Array[StringName] = [WeaponCatalog.SWORD]
	scene.campaign_runtime.progression._unlocked_weapons = unlocked
	scene.player.configure_weapon(WeaponCatalog.SWORD)
	await press_switch()
	assert(scene.player.get_weapon_id() == WeaponCatalog.SWORD)
	scene.queue_free()
	await process_frame
	if not await verify_mixed_campaign():
		quit(1)
		return
	print("chapter2_weapon_switch_smoke: PASS")
	quit()


func verify_mixed_campaign() -> bool:
	_clear_campaign_fixtures()
	var main := _open_main(false)
	main.save_enabled = true
	main._continue_store = CampaignContinueStore.new(CAMPAIGN_SAVE, true, "")
	main._progression.bank_run(6, false)
	assert(main._progression.save_progress() == OK)
	var base_moon_range: Vector2 = main.player.get_skill_hit_radii()
	assert(main.player.apply_run_upgrade(&"moon_expansion"))
	var boosted_moon_range: Vector2 = main.player.get_skill_hit_radii()
	assert(boosted_moon_range.x > base_moon_range.x)
	await press_switch()
	assert(main.player.get_weapon_id() == WeaponCatalog.TWIN_BLADES)
	assert(not main.player.apply_run_upgrade(&"moon_expansion"), "Rewards still require their own weapon to be equipped")
	assert(main.player.apply_run_upgrade(&"threaded_edge"))
	main._persist_continue_snapshot()
	assert(main._continue_store.can_resume())
	await _close_current_scene()

	main = _open_main(true)
	assert(main._continue_button.visible)
	main._continue_button.pressed.emit()
	assert(main.player.get_weapon_id() == WeaponCatalog.TWIN_BLADES)
	assert(main.player.get_run_upgrade_count(&"moon_expansion") == 1 and main.player.get_run_upgrade_count(&"threaded_edge") == 1)
	await press_switch()
	assert(main.player.get_weapon_id() == WeaponCatalog.SWORD)
	assert(main.player.get_skill_hit_radii().is_equal_approx(boosted_moon_range), "The restored Moon bonus must resume when re-equipped")
	await press_switch()
	main._current_room_index = 19
	main._run_shards = 37
	main._advance_to_next_room()
	await _settle_frames()
	var journey := current_scene
	assert(journey.scene_file_path.ends_with("Chapter2Journey.tscn") and journey.room_index == 0)
	assert(journey.player.get_weapon_id() == WeaponCatalog.TWIN_BLADES and journey.save_error == OK)
	assert(journey.player.get_run_upgrade_count(&"moon_expansion") == 1 and journey.player.get_run_upgrade_count(&"threaded_edge") == 1)
	journey.player.position = journey.EXIT_POSITION
	assert(journey.try_exit() and journey.room_index == 1)
	assert(journey.checkpoint_store.get_snapshot().room_index == 1)
	print("Mixed weapon stacks survive first-chapter Continue and rooms 20 to 22")

	journey._load_layout(8, true)
	var entry_shards := int(journey.campaign.run_shards)
	var entry_gold := int(journey.gold)
	var entry_health: int = journey.player.get_current_health()
	journey.player.set_current_health(entry_health - 10)
	journey.player.position = journey.rooms[8].chest
	assert(journey.try_exit())
	var chest_save: Dictionary = journey.checkpoint_store.get_snapshot()
	assert(chest_save.claimed.has("chain_chest") and chest_save.gold == entry_gold + journey.CHEST_GOLD)
	assert(int(chest_save.campaign.run_shards) == entry_shards and chest_save.health == entry_health)
	assert(journey.restore_checkpoint(chest_save))

	journey._load_layout(19, true)
	var boss_shards: int = journey.overseer.get_essence_reward()
	await _defeat(journey.overseer)
	assert(journey.campaign.run_shards == entry_shards + boss_shards and not journey.route_complete)
	journey.player.set_current_health(entry_health - 10)
	await press_switch()
	assert(journey.player.get_weapon_id() == WeaponCatalog.SWORD)
	await _close_current_scene()

	main = _open_main(true)
	assert(main._continue_button.visible)
	set_meta(&"campaign_runtime", {"progression": main._progression, "telemetry": main._telemetry, "save_enabled": true})
	main._continue_button.pressed.emit()
	await _settle_frames()
	journey = current_scene
	assert(journey.room_index == 19 and journey.player.get_weapon_id() == WeaponCatalog.SWORD)
	assert(journey.player.get_run_upgrade_count(&"threaded_edge") == 1)
	assert(journey.player.get_skill_hit_radii().is_equal_approx(boosted_moon_range))
	assert(journey.player.get_current_health() == entry_health and journey.campaign.run_shards == entry_shards)
	assert(journey.overseer.get_current_health() == journey.overseer.get_max_health())
	await _defeat(journey.overseer)
	assert(journey.campaign.run_shards == entry_shards + boss_shards, "A reloaded boss must grant its shards once")
	print("Side chest and weapon preference save without banking replayed enemies")
	await _close_current_scene()
	_clear_campaign_fixtures()
	return true


func _open_main(load_saved_run: bool) -> Node:
	var main := (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	main.save_enabled = load_saved_run
	main.continue_save_path = CAMPAIGN_SAVE
	main.progress_save_path = PROFILE_SAVE
	main.telemetry_save_path = TELEMETRY_SAVE
	root.add_child(main)
	current_scene = main
	if load_saved_run:
		main._show_start_screen(false)
	return main


func _defeat(enemy: RogueEnemy) -> void:
	enemy.receive_player_attack(enemy.position, 1, 99999)
	enemy._physics_process(2.0)
	await _settle_frames()


func _settle_frames() -> void:
	for frame in range(5):
		await process_frame


func _close_current_scene() -> void:
	current_scene.queue_free()
	current_scene = null
	await _settle_frames()


func _clear_campaign_fixtures() -> void:
	for path in [CAMPAIGN_SAVE, PROFILE_SAVE, TELEMETRY_SAVE]:
		assert(SafeJsonStore.remove_dictionary(path) == OK)
