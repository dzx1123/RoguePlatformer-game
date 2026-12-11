extends SceneTree

var settings_path := "res://test_output/chapter2_rewards_%d.settings.json" % OS.get_process_id()

func _initialize():
	call_deferred("run_test")
func run_test():
	create_timer(25.0).timeout.connect(func(): push_error("Chapter 2 rewards timed out"); quit(1))
	var settings := RogueSettingsStore.new(settings_path)
	settings.set_reduced_effects_enabled(true)
	var scene = load("res://scenes/Chapter2Journey.tscn").instantiate()
	scene.persistence_enabled = false
	scene.input_settings = RogueSettingsStore.new(settings_path)
	root.add_child(scene)
	assert(scene.player.get_reduced_effects_enabled(), "Chapter 2 must apply the persisted player preference on entry")
	await create_timer(1.8).timeout
	scene._load_layout(3)
	scene.player.set_current_health(90)
	scene._open_choice(&"ritual")
	await create_timer(0.6).timeout
	var left: Button = scene.reward_view._upgrade_buttons[0]
	var right: Button = scene.reward_view._upgrade_buttons[1]
	assert(not scene.reward_view._upgrade_buttons[2].visible)
	assert(is_equal_approx((left.position.x + right.get_rect().end.x) / 2.0, left.get_parent().size.x / 2.0))
	assert(left.get_node(left.focus_neighbor_right) == right and right.get_node(right.focus_neighbor_right) == left)
	assert(right.get_node("CardTitle").text == "恢复生命")
	assert(right.get_node("CardDescription").text == "当前可恢复 10 生命")
	await verify_accessible_ritual(scene, left, right)
	right.pressed.emit()
	assert(scene.room_index == 4 and scene.player.get_current_health() == 100)
	await verify_full_health_ritual(scene)
	for weapon in WeaponCatalog.all_weapon_ids():
		scene._load_layout(4)
		scene.claimed.erase(scene.rooms[4].id)
		scene.player.configure_weapon(weapon)
		scene._open_choice(&"upgrade")
		assert(scene.reward_cards.size() == 3)
		assert(not scene.ritual_panel.visible)
		for card in scene.reward_cards:
			assert(str(card.get("weapon", "")).is_empty() or card.weapon == weapon)
		var before: int = scene.player.get_total_run_upgrade_count()
		if "capture" in OS.get_cmdline_user_args():
			await create_timer(0.7).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://test_output/chapter2_shared_cards.png")
		scene.reward_view._upgrade_buttons[0].pressed.emit()
		assert(scene.player.get_total_run_upgrade_count() == before + 1)
		assert(scene.room_index == 5 and not scene.ritual_open)
		scene._select_reward_card(0)
		assert(scene.player.get_total_run_upgrade_count() == before + 1)
	scene._load_layout(13)
	scene.claimed.erase(scene.rooms[13].id)
	scene.gold = 0
	scene._open_choice(&"shop")
	assert(scene.reward_cards.size() == 3)
	for button in scene.reward_view._upgrade_buttons:
		assert(button.disabled)
	assert(scene.choose_mid_option(scene.offered.size()))
	assert(scene.room_index == 14)
	scene._load_layout(19)
	await process_frame
	assert(not scene.overseer.show_world_health_bar and scene.campaign_presenter.boss_health_background.visible)
	if not verify_healing_preview(scene):
		quit(1)
		return
	if not await verify_maxed_clear_reward(scene):
		quit(1)
		return
	scene.queue_free()
	await process_frame
	settings.set_reduced_effects_enabled(false)
	var default_scene = load("res://scenes/Chapter2Journey.tscn").instantiate()
	default_scene.persistence_enabled = false
	default_scene.input_settings = RogueSettingsStore.new(settings_path)
	root.add_child(default_scene)
	assert(not default_scene.player.get_reduced_effects_enabled(), "Chapter 2 must respect a disabled preference")
	default_scene.queue_free()
	await process_frame
	SafeJsonStore.remove_dictionary(settings_path)
	print("chapter2_reward_cards_smoke: PASS")
	quit()

func verify_healing_preview(scene: Node) -> bool:
	var capped := maxed_build()
	capped.erase(&"second_wind")
	for room in [4, 13]:
		var shop: bool = room == 13
		scene._load_layout(room, true)
		scene.claimed.erase(scene.rooms[room].id)
		var maximum := 180
		scene.player.restore_run_progression(capped, maximum - 10)
		scene.gold = 40
		scene._open_choice(&"shop" if shop else &"upgrade")
		var button: Button = scene.reward_view._upgrade_buttons[0]
		if scene.reward_cards.size() != 1 or scene.reward_cards[0].id != &"second_wind" or button.get_node("CardDescription").text != "恢复 10 点生命\n选择后 180 / 180 生命":
			push_error("The healing card did not preview the capped recovery")
			return false
		button.pressed.emit()
		var expected_gold: int = 24 if shop else 40
		if scene.room_index != room + 1 or scene.player.get_current_health() != maximum or scene.gold != expected_gold:
			push_error("The healing card did not apply the previewed recovery and price")
			return false
	return true

func maxed_build() -> Dictionary:
	var capped := {}
	for upgrade in UpgradeCatalog.all_upgrades():
		capped[upgrade.id] = upgrade.max_stacks
	return capped

func verify_maxed_clear_reward(scene: Node) -> bool:
	scene._load_layout(4, true)
	scene.claimed.erase(&"forge_25")
	var capped := maxed_build()
	scene.player.restore_run_progression(capped, 72)
	for enemy: RogueEnemy in scene.living_enemies():
		enemy.defeat()
	await create_timer(0.80).timeout
	scene.player.position = scene.EXIT_POSITION
	if not scene.try_exit() or scene.reward_cards.size() != 1:
		push_error("A maxed build opened an empty reward screen after clearing the room")
		return false
	var carry_health: int = scene.player.get_current_health()
	var carry_gold: int = scene.gold
	var button: Button = scene.reward_view._upgrade_buttons[0]
	if not button.has_focus() or button.disabled or button.get_node("CardTitle").text != "继续旅程":
		push_error("A maxed build must have a focused and usable Continue card")
		return false
	button.pressed.emit()
	scene._select_reward_card(0)
	if scene.room_index != 5 or scene.ritual_open or scene.player.get_current_health() != carry_health or scene.gold != carry_gold or scene.player.get_run_upgrade_counts() != capped:
		push_error("Continuing after the upgrade pool was exhausted changed the build or resources")
		return false
	return true


func verify_accessible_ritual(scene: Node, left: Button, right: Button) -> void:
	var view: RewardChoiceView = scene.reward_view
	var labels: Array[Label] = [left.get_node("CardRarity"), left.get_node("CardTitle"), left.get_node("CardDescription"), left.get_node("CardCost"), left.get_node("CardFooter"), view._upgrade_hint]
	var original_fonts: Array[int] = []
	for label in labels:
		original_fonts.append(label.get_theme_font_size("font_size"))
	var original_focus := left.get_theme_stylebox("focus") as StyleBoxFlat
	right.grab_focus()
	scene._toggle_pause()
	scene.input_settings.set_large_text_enabled(true)
	scene.input_settings.set_high_contrast_enabled(true)
	scene._toggle_pause()
	await process_frame
	assert(right.has_focus(), "Accessibility changes during pause must preserve the selected card")
	for index in labels.size():
		assert(labels[index].get_theme_font_size("font_size") > original_fonts[index])
	var contrast_focus := left.get_theme_stylebox("focus") as StyleBoxFlat
	assert(contrast_focus.border_color == Color.WHITE and contrast_focus.border_width_left > original_focus.border_width_left)
	assert(view._upgrade_hint.get_theme_color("font_color") == Color.WHITE)
	scene.input_settings.set_large_text_enabled(false)
	scene.input_settings.set_high_contrast_enabled(false)
	view.apply_accessibility()
	for index in labels.size():
		assert(labels[index].get_theme_font_size("font_size") == original_fonts[index])


func verify_full_health_ritual(scene: Node) -> void:
	var keyboard := InputEventKey.new()
	keyboard.keycode = KEY_2
	var controller := InputEventJoypadButton.new()
	controller.button_index = JOY_BUTTON_Y
	for shortcut: InputEvent in [keyboard, controller]:
		scene._load_layout(3)
		scene.claimed.erase(&"forge_24")
		scene._open_choice(&"ritual")
		var right: Button = scene.reward_view._upgrade_buttons[1]
		assert(not right.disabled and right.get_node("CardTitle").text == "保留炉口")
		assert(scene.reward_cards[1].id == "leave")
		assert(right.get_node("CardDescription").text.contains("保留第 25 房的环境热区"))
		shortcut.set("pressed", true)
		Input.parse_input_event(shortcut)
		await process_frame
		shortcut.set("pressed", false)
		Input.parse_input_event(shortcut)
		await process_frame
		assert(scene.room_index == 4 and scene.claimed.has(&"forge_24") and not scene.ritual_open)
		assert(scene.player.get_current_health() == scene.player.get_max_health() and not scene.heat_disabled)
