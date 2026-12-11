extends SceneTree

func _initialize() -> void:
	call_deferred("run_test")

func run_test() -> void:
	create_timer(35.0).timeout.connect(func(): fail("Chapter two audio timed out"); quit(1))
	var settings_path := "res://test_output/chapter2_audio_%d.json" % OS.get_process_id()
	var scene = load("res://scenes/Chapter2Journey.tscn").instantiate()
	scene.persistence_enabled = false
	scene.input_settings = RogueSettingsStore.new(settings_path)
	root.add_child(scene)
	await create_timer(1.8).timeout
	var sound: RogueSoundscape = scene.portal_sound
	assert(sound.get_music_state() == RogueSoundscape.MusicState.EXPLORE, "Chapter entrance must not keep menu music")
	assert(scene.player.action_started.is_connected(scene._on_shared_player_action))
	assert(scene.player.vocal_requested.is_connected(sound.handle_player_vocal))
	for weapon in WeaponCatalog.all_weapon_ids():
		scene.player.configure_weapon(weapon)
		Input.action_press(&"attack")
		await physics_frame
		await physics_frame
		Input.action_release(&"attack")
		assert(sound._swing_player.playing and sound._swing_player.stream != null)
		assert(sound._swing_player.stream in (sound._greatsword_swing_sfx if weapon == WeaponCatalog.GREATSWORD else sound._sword_swing_sfx))
		await create_timer(1.0).timeout
	scene._load_layout(2)
	await create_timer(1.8).timeout
	assert(scene.caster.sound_requested.is_connected(sound.handle_enemy_sound))
	assert(sound.get_music_state() == RogueSoundscape.MusicState.COMBAT)
	scene.player.position = scene.caster.position - Vector2(45, 0)
	Input.action_press(&"move_right")
	await physics_frame
	Input.action_release(&"move_right")
	var before: int = sound._last_impact_msec
	Input.action_press(&"attack")
	await create_timer(0.6).timeout
	Input.action_release(&"attack")
	assert(sound._last_impact_msec > before and sound._hit_player.stream != null)
	scene.player.vocal_requested.emit(&"hurt")
	assert(not sound.get_current_player_voice_path().is_empty())
	scene._load_layout(19)
	await process_frame
	await process_frame
	assert(sound.get_music_state() == RogueSoundscape.MusicState.BOSS)
	var boss = scene.overseer
	boss.engaged = true
	boss.set_physics_process(false)
	var warning_channel := sound._sfx_players[sound._next_sfx_player]
	boss._begin_attack(boss.Attack.CORE_PULSE)
	assert(warning_channel.playing and warning_channel.stream in sound._skill_sfx)
	var impact_channel := sound._sfx_players[sound._next_sfx_player]
	boss.remaining = 0.0
	boss._physics_process(1.0 / 60.0)
	assert(impact_channel.playing and impact_channel.stream in RogueSoundscape.FORGE_TREMOR_SFX)
	if not await verify_ember_cues(scene, sound) or not await verify_beetle_cues(scene, sound):
		quit(1)
		return
	scene.queue_free()
	await process_frame
	SafeJsonStore.remove_dictionary(settings_path)
	print("chapter2_audio_smoke: PASS")
	quit()

func verify_ember_cues(scene: Node, sound: RogueSoundscape) -> bool:
	scene._load_layout(2, true)
	await create_timer(1.5).timeout
	scene.player.position = Vector2(880, 592)
	scene.cast_timer = 9.0
	var index := sound._next_sfx_player
	scene._spawn_ember()
	if not has_cue(sound, index, RogueSoundscape.FORGE_EMBER_WARNING_SFX):
		return fail("The caster must announce the ember when it marks the landing point")
	var ember = scene.embers.get_child(0)
	scene._toggle_pause()
	var age: float = ember.age
	index = sound._next_sfx_player
	await create_timer(0.9).timeout
	if ember.age != age or sound._next_sfx_player != index:
		return fail("A paused ember must not advance or play the launch cue")
	scene._toggle_pause()
	index = sound._next_sfx_player
	ember.advance(ember.WARNING - age + 0.01)
	if not has_cue(sound, index, sound._enemy_spit_sfx):
		return fail("The ember release must sound when it leaves the caster")
	scene.caster.defeat()
	scene.player.position.x = 250.0
	var player_health: int = scene.player.get_current_health()
	index = sound._next_sfx_player
	ember.advance(ember.FLIGHT)
	if not has_cue(sound, index, RogueSoundscape.FORGE_EMBER_IMPACT_SFX) or scene.player.get_current_health() != player_health:
		return fail("A missed ember must still sound on impact after its caster is defeated")
	index = sound._next_sfx_player
	ember.advance(0.01)
	if sound._next_sfx_player != index:
		return fail("An ember cannot play its impact again while fading")

	scene._load_layout(2, true)
	await create_timer(1.5).timeout
	scene.player.position.x = 880.0
	scene._spawn_ember()
	ember = scene.embers.get_child(0)
	scene.caster.defeat()
	index = sound._next_sfx_player
	ember.advance(2.0)
	if not ember.is_queued_for_deletion() or sound._next_sfx_player != index:
		return fail("Cancelling an unreleased ember must not play a release or an impact")

	scene._load_layout(19, true)
	scene.overseer.set_physics_process(false)
	await create_timer(1.5).timeout
	scene.input_settings.set_effects_volume(0.0)
	index = sound._next_sfx_player
	scene._spawn_boss_ember(scene.overseer.position, Vector2(345, 592))
	scene._spawn_boss_ember(scene.overseer.position, Vector2(955, 592))
	if not has_cue(sound, index, RogueSoundscape.FORGE_EMBER_WARNING_SFX) or sound._next_sfx_player != (index + 1) % sound._sfx_players.size():
		return fail("Boss ember warnings must play and coalesce when simultaneous")
	var sfx_bus := AudioServer.get_bus_index(&"SFX")
	if sfx_bus < 0 or AudioServer.get_bus_volume_db(sfx_bus) >= -59.0:
		return fail("Boss hazard cues must follow the SFX volume setting")
	scene.input_settings.set_effects_volume(0.85)
	index = sound._next_sfx_player
	for boss_ember in scene.embers.get_children():
		boss_ember.advance(boss_ember.WARNING)
	if not has_cue(sound, index, sound._enemy_spit_sfx):
		return fail("Boss embers must sound when launched")
	index = sound._next_sfx_player
	for boss_ember in scene.embers.get_children():
		boss_ember.advance(boss_ember.FLIGHT + 0.01)
	if not has_cue(sound, index, RogueSoundscape.FORGE_EMBER_IMPACT_SFX) or sound._next_sfx_player != (index + 1) % sound._sfx_players.size():
		return fail("Boss ember impacts must play and coalesce when simultaneous")
	await create_timer(scene.overseer.SECOND_EMBER_DELAY).timeout
	index = sound._next_sfx_player
	scene._spawn_boss_ember(scene.overseer.position, Vector2(650, 592))
	if not has_cue(sound, index, RogueSoundscape.FORGE_EMBER_WARNING_SFX):
		return fail("A later warning in a boss volley must be audible")
	return true

func verify_beetle_cues(scene: Node, sound: RogueSoundscape) -> bool:
	scene._load_layout(10, true)
	await create_timer(1.5).timeout
	var beetle = scene.beetle
	var landing: Array[AudioStream] = []
	var burn: Array[AudioStream] = []
	beetle.sound_requested.connect(func(cue: StringName, _boss: bool) -> void:
		var index := posmod(sound._next_sfx_player - 1, sound._sfx_players.size())
		var channel := sound._sfx_players[index]
		if cue == &"forge_beetle_landing" and channel.playing:
			landing.append(channel.stream)
		elif cue == &"forge_beetle_burn" and channel.playing:
			burn.append(channel.stream)
	)
	beetle.state = beetle.State.WARN
	beetle.remaining = 0.0
	await create_timer(0.61).timeout
	if landing.size() != 1 or landing[0] not in sound._land_sfx or not burn.is_empty():
		return fail("Touchdown must sound once and leave the burn cue for the end of its warning")
	await create_timer(0.8).timeout
	if burn.size() != 1 or burn[0] not in sound._enemy_spit_sfx:
		return fail("The burn must sound once as it becomes dangerous even if it misses the player")
	return true

func has_cue(sound: RogueSoundscape, index: int, streams: Array) -> bool:
	var channel := sound._sfx_players[index]
	return sound._next_sfx_player != index and channel.bus == &"SFX" and channel.playing and channel.stream in streams

func fail(message: String) -> bool:
	push_error(message)
	return false
