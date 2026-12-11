extends "res://tests/chapter2_late_campaign_combat_smoke.gd"

func run_test() -> void:
	create_timer(90.0).timeout.connect(func(): fail("Victory presentation timed out"); quit(1))
	var capture := "capture" in OS.get_cmdline_user_args()
	for input_mode in (["esc"] if capture else ["esc", "controller", "focus"]):
		if not await play_and_check_victory(input_mode, capture):
			quit(1)
			return
	print("chapter2_victory_presentation_smoke: PASS")
	quit()


func play_and_check_victory(input_mode: String, capture: bool) -> bool:
	var run := await start_campaign(WeaponCatalog.SWORD, 40)
	if run.is_empty():
		return false
	var journey: Node = run.journey
	var base_shards: int = journey.campaign.run_shards + journey.overseer.get_essence_reward()
	await create_timer(1.8).timeout
	if not await BOSS_COMBAT.clear_boss(journey):
		return false
	var final_health := await enter_portal(journey)
	if final_health < 1:
		return fail("The room 40 exit could not be reached after the boss")
	await settle_scene()
	var main := current_scene
	if not is_instance_valid(main) or not main._flow_state.run_complete:
		return fail("The real exit did not reach the victory screen")
	var summary: Control = main._upgrade_victory_summary
	var result: Label = summary.get_node("VictoryResult")
	var restart: Button = main._victory_restart_button
	var title: Button = main._victory_title_button
	if root.gui_get_focus_owner() != restart or not title.is_visible_in_tree():
		return fail("Victory did not focus its visible primary action")
	if not result.text.contains("生命 %d / %d" % [final_health, INITIAL_MAX_HEALTH]) or not result.text.contains("剩余命数 2 / 3"):
		return fail("Victory lost final health or lives")
	if summary.get_node("VictoryStat_1/Value").text != "+%d" % (base_shards + 8) or run.progression.get_meta_shards() != base_shards + 8:
		return fail("Reported victory shards did not match the actual payout")
	if summary.get_node("VictoryStat_1/Detail").text != "旅程 %d + 通关 8" % base_shards:
		return fail("Victory did not separate journey shards from the completion bonus")
	var recorded_weapon: StringName = main.player.get_weapon_id()
	var selected_weapon: StringName = run.progression.get_selected_weapon()
	var weapon_switch := InputEventKey.new()
	weapon_switch.keycode = KEY_Q
	await tap(weapon_switch)
	if main.player.get_weapon_id() != recorded_weapon or run.progression.get_selected_weapon() != selected_weapon:
		return fail("The weapon switch shortcut mutated the finished run")
	if capture and not await capture_victory(main):
		return false
	match input_mode:
		"controller":
			var cancel := InputEventJoypadButton.new()
			cancel.button_index = JOY_BUTTON_B
			await tap(cancel)
		"focus":
			var right := InputEventKey.new()
			right.keycode = KEY_RIGHT
			await tap(right)
			if root.gui_get_focus_owner() != title:
				return fail("Directional navigation could not focus the title button")
			var confirm := InputEventKey.new()
			confirm.keycode = KEY_ENTER
			await tap(confirm)
		_:
			var cancel := InputEventKey.new()
			cancel.keycode = KEY_ESCAPE
			await tap(cancel)
	if not main._entry_flow_active or summary.is_visible_in_tree() or root.gui_get_focus_owner() != main._start_button:
		return fail("The %s input did not return to the title and restore focus" % input_mode)
	if run.progression.get_runs_completed() != 1 or FileAccess.file_exists(continue_path):
		return fail("Returning to title affected the settled campaign")
	print("Room 40 victory / %s: health=%d, lives=2, shards=%d, title focused" % [input_mode, final_health, base_shards + 8])
	current_scene = null
	main.queue_free()
	await settle_scene()
	return cleanup_profiles(run.store)


func tap(event: InputEvent) -> void:
	event.set("pressed", true)
	Input.parse_input_event(event)
	await process_frame
	var release := event.duplicate() as InputEvent
	release.set("pressed", false)
	Input.parse_input_event(release)
	await process_frame


func capture_victory(main: Node) -> bool:
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.size = Vector2i(1280, 720)
	await create_timer(0.6).timeout
	if not await save_victory_image("victory_settlement_720p", Vector2i(1280, 720)):
		return false
	root.size = Vector2i(1920, 1080)
	main._settings.set("_large_text_enabled", true)
	main._settings.set("_high_contrast_enabled", true)
	main._apply_accessibility_presentation()
	await create_timer(0.2).timeout
	return await save_victory_image("victory_settlement_1080p", Vector2i(1920, 1080))


func save_victory_image(filename: String, size: Vector2i) -> bool:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != size or image.save_png("res://test_output/" + filename + ".png") != OK:
		return fail("Victory screenshot did not render at %s" % size)
	return true
