extends SceneTree

const CAMPAIGN_STORE := preload("res://scripts/campaign_continue_store.gd")
const SAVE := "res://test_output/chapter2_game_entry_official.json"
const SEED := 438271

func _initialize() -> void:
	call_deferred("run_test")

func capture(name: String) -> void:
	if "capture" not in OS.get_cmdline_user_args():
		return
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = Vector2i(1280, 720)
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://test_output/" + name + ".png") == OK)

func run_test() -> void:
	var store := CAMPAIGN_STORE.new(SAVE, true, "")
	assert(store.clear_snapshot() == OK)
	var main = load("res://scenes/Main.tscn").instantiate()
	main.save_enabled = false
	main.continue_save_path = SAVE
	main.set_next_run_seed(SEED)
	root.add_child(main)
	current_scene = main
	main._continue_store = store
	main.player.set_current_health(67)
	main.player.apply_run_upgrade(&"tempered_edge")
	main._gold = 81
	main._persist_continue_snapshot()
	var saved_story := FileAccess.get_file_as_bytes(SAVE)
	assert(not saved_story.is_empty() and store.can_resume() and not store.has_chapter2())
	main._show_start_screen(false)
	assert(main._chapter2_menu_button.is_visible_in_tree() and main._continue_button.is_visible_in_tree())
	await capture("chapter2_direct_menu")
	main._chapter2_menu_button.pressed.emit()
	await process_frame
	await process_frame
	var journey = current_scene
	assert(journey.scene_file_path.ends_with("Chapter2Journey.tscn"))
	assert(journey.campaign_hud.has_node("BottomHUD"), "Development entry must use chapter-one HUD")
	assert(journey.campaign_presenter.attack_slot.visible and journey.campaign_presenter.skill_slot.visible)
	assert(not journey.return_panel.visible, "Legacy corner button must not replace the shared HUD")
	assert(not journey.persistence_enabled and journey.save_path.is_empty() and journey.campaign.is_empty())
	var first_test_store: RunContinueStore = journey.checkpoint_store
	assert(first_test_store != store)
	assert(not paused, "Chapter 2 inherited the main menu's paused SceneTree")
	await create_timer(1.7).timeout
	assert(journey.player.modulate.a > 0.95, "Hero must finish arrival and become visible")
	var start_x: float = journey.player.position.x
	Input.action_press(&"move_right")
	await create_timer(0.4).timeout
	Input.action_release(&"move_right")
	assert(journey.player.position.x > start_x + 20, "Hero must respond to movement after menu entry")
	assert(journey.room_index == 0 and journey.player.get_current_health() == 100)
	journey.player.position = journey.EXIT_POSITION
	assert(journey.try_exit() and journey.room_index == 1)
	assert(first_test_store.get_snapshot().room_index == 1)
	assert(FileAccess.get_file_as_bytes(SAVE) == saved_story, "Playing the test must leave the official slot unchanged")
	journey._load_layout(17, true)
	journey.set_physics_process(false)
	journey.player.set_physics_process(false)
	for enemy in journey.living_enemies():
		enemy.set_physics_process(false)
	await capture("chapter2_playable_art")
	journey.return_to_menu()
	await process_frame
	await process_frame
	main = current_scene
	assert(main.scene_file_path.ends_with("Main.tscn"))
	assert(main.continue_save_path == SAVE and main._continue_store.can_resume())
	main._show_start_screen(false)
	assert(main._chapter2_menu_button.is_visible_in_tree())
	main._chapter2_menu_button.pressed.emit()
	await process_frame
	await process_frame
	journey = current_scene
	assert(not paused, "Restarting a test must resume gameplay physics")
	assert(journey.room_index == 0 and journey.player.get_current_health() == 100)
	assert(journey.checkpoint_store != first_test_store and journey.checkpoint_store.get_snapshot().room_index == 0)
	journey.return_to_menu()
	await process_frame
	await process_frame
	main = current_scene
	assert(FileAccess.get_file_as_bytes(SAVE) == saved_story, "Returning from the test must leave the official slot unchanged")
	var picker: MenuButton = main._chapter2_room_picker
	main._show_start_screen(false)
	picker.grab_focus()
	picker.show_popup()
	await process_frame
	var popup := picker.get_popup()
	var room_choice := popup.get_item_index(38)
	assert(popup.visible and room_choice >= 0 and popup.get_item_text(room_choice).contains("铸庭前室"))
	popup.hide()
	popup.id_pressed.emit(38)
	await process_frame
	await process_frame
	journey = current_scene
	assert(journey.room_index == 17 and journey.campaign.is_empty() and not journey.persistence_enabled)
	assert(FileAccess.get_file_as_bytes(SAVE) == saved_story, "Room selection must not update the official slot")
	await verify_failed_test(journey)
	await process_frame
	await process_frame
	main = current_scene
	assert(main.scene_file_path.ends_with("Main.tscn"))
	assert(FileAccess.get_file_as_bytes(SAVE) == saved_story, "Retry or B from a failed test must preserve the formal save")
	main._show_start_screen(false)
	main._chapter2_room_picker.get_popup().id_pressed.emit(40)
	await process_frame
	await process_frame
	journey = current_scene
	assert(journey.room_index == 19 and journey.campaign.is_empty())
	await verify_completed_test(journey)
	await process_frame
	await process_frame
	assert(FileAccess.get_file_as_bytes(SAVE) == saved_story, "Completed room replay and return must preserve the formal save")
	main = current_scene
	assert(main._continue_button.is_visible_in_tree())
	assert(root.gui_get_focus_owner() == main._continue_button)
	main._continue_button.pressed.emit()
	assert(not paused and main.get_run_seed() == SEED and main._current_room_index == 0)
	assert(main.player.get_current_health() == 67 and main._gold == 81)
	assert(main.player.get_run_upgrade_count(&"tempered_edge") == 1)
	main.queue_free()
	await process_frame
	assert(store.clear_snapshot() == OK)
	print("chapter2_game_entry_smoke: PASS")
	quit()

func verify_failed_test(journey: Node) -> void:
	journey.input_settings._bindings["restart"] = [KEY_T]
	journey.input_settings.apply()
	journey.player.set_current_health(26)
	journey.player._die(Vector2.ZERO, &"test")
	assert(journey._test_result_visible() and journey._test_result_heading.text == "第 38 房测试失败")
	assert(root.gui_get_focus_owner() == journey._test_result_retry)
	await capture("dec10_chapter2_test_failure")
	var retry := InputEventKey.new()
	retry.keycode = KEY_T
	await tap(retry)
	assert(not journey.player.is_dead() and journey.player.get_current_health() == 100)
	assert(not journey._test_result_visible() and journey.room_index == 17)
	journey.player._die(Vector2.ZERO, &"test")
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	await tap(back)

func verify_completed_test(journey: Node) -> void:
	var entry_gold: int = journey.gold
	var boss_id: int = journey.overseer.get_instance_id()
	await finish_test_boss(journey)
	assert(journey._test_result_visible() and journey._test_result_heading.text == "第 40 房测试完成")
	assert(journey.checkpoint_store.get_snapshot().completed)
	await capture("dec10_chapter2_test_completion")
	var replay := InputEventJoypadButton.new()
	replay.button_index = JOY_BUTTON_A
	await tap(replay)
	assert(journey.room_index == 19 and not journey.route_complete and not journey._test_result_visible(), "A must replay the completed room from the focused button")
	assert(journey.gold == entry_gold and journey.overseer.get_instance_id() != boss_id)
	assert(not journey.checkpoint_store.get_snapshot().completed)
	await finish_test_boss(journey)
	var back := InputEventKey.new()
	back.keycode = KEY_ESCAPE
	await tap(back)

func finish_test_boss(journey: Node) -> void:
	journey.overseer.receive_player_attack(journey.overseer.position, 1.0, 99999)
	journey.overseer._physics_process(2.0)
	await process_frame
	await physics_frame
	journey.player.position = journey.EXIT_POSITION
	assert(journey.try_exit() and journey.route_complete)

func tap(event: InputEvent) -> void:
	event.set("pressed", true)
	Input.parse_input_event(event)
	await physics_frame
	await physics_frame
	var release := event.duplicate() as InputEvent
	release.set("pressed", false)
	Input.parse_input_event(release)
	await process_frame
