extends Node2D

const WORLD_SIZE := Vector2(1280.0, 720.0)
const DISPLAY_SIZE := Vector2(1280.0, 720.0)
const ENEMY_SCRIPT := preload("res://scripts/rogue_enemy.gd")
const ENEMY_PROJECTILE_SCRIPT := preload("res://scripts/enemy_projectile.gd")
const ROOM_CATALOG_SCRIPT := preload("res://scripts/run_room_catalog.gd")
const CHEST_SCRIPT := preload("res://scripts/reward_chest.gd")
const ROOM_EXIT_PORTAL_SCRIPT := preload("res://scripts/room_exit_portal.gd")
const COMBAT_VFX_SCRIPT := preload("res://scripts/combat_vfx.gd")
const DAMAGE_NUMBER_SCRIPT := preload("res://scripts/damage_number.gd")
const SOUNDSCAPE_SCRIPT := preload("res://scripts/soundscape.gd")
const SETTINGS_STORE_SCRIPT := preload("res://scripts/settings_store.gd")
const RUN_TELEMETRY_SCRIPT := preload("res://scripts/run_telemetry.gd")
const COMBAT_BUDGET_SCRIPT := preload("res://scripts/combat_budget.gd")
const PAUSE_INPUT_HANDLER_SCRIPT := preload("res://scripts/pause_input_handler.gd")
const ENCOUNTER_DIRECTOR_SCRIPT := preload("res://scripts/run_encounter_director.gd")
const UPGRADE_SERVICE_SCRIPT := preload("res://scripts/run_upgrade_service.gd")
const RUN_FLOW_STATE_SCRIPT := preload("res://scripts/run_flow_state.gd")
const RUN_HUD_BUILDER_SCRIPT := preload("res://scripts/run_hud_builder.gd")
const RUN_HUD_PRESENTER_SCRIPT := preload("res://scripts/run_hud_presenter.gd")
const RUN_BUILD_OVERVIEW_SCRIPT := preload("res://scripts/run_build_overview.gd")
const EVENT_CATALOG_SCRIPT := preload("res://scripts/event_catalog.gd")
const CONTINUE_STORE_SCRIPT := preload("res://scripts/campaign_continue_store.gd")
const DEATH_RECAP_SCRIPT := preload("res://scripts/death_recap.gd")
const TUTORIAL_SCRIPT := preload("res://scripts/run_tutorial.gd")
const REWARD_FEEDBACK_SCRIPT := preload("res://scripts/reward_feedback.gd")
const OPENING_INTRO_SCRIPT := preload("res://scripts/opening_intro.gd")
const ROOM_ENTRY_BEAM_SCRIPT := preload("res://scripts/room_entry_beam.gd")
const MOONLIT_GOTHIC_BRIDGE_BACKGROUND := preload("res://assets/backgrounds/moonlit_gothic_bridge.png")
const MENU_MOONLIT_SANCTUM_BACKGROUND := preload("res://assets/backgrounds/menu_moonlit_sanctum_v1.png")
const BUILD_LABEL := "月蚀混战测试版 0.4.1 · 2026.09.03"
const UI := preload("res://scripts/ui_theme.gd")
const ROOMS_PER_RUN := 20
const GOBLIN_CHAPTER_START := 5
const MIXED_CHAPTER_START := 10
const FINAL_CHAPTER_START := 15
const ROOM_PLAYER_SPAWN := Vector2(150.0, 580.0)
const ROOM_LEFT_SAFE_MARGIN := 220.0
const ROOM_ENTRY_RECOVERY := 10
const MAX_RUN_LIVES := 3
const ENEMY_ROLE_MELEE := 0
const ENEMY_ROLE_RANGED := 1
const ENEMY_RANK_NORMAL := 0
const ENEMY_RANK_ELITE := 1
const ENEMY_RANK_BOSS := 2
const ENEMY_FAMILY_SLIME := 0
const ENEMY_FAMILY_GOBLIN := 1
const ENEMY_FAMILY_NIGHT_BAT := 2
const ENEMY_ARCHETYPE_STANDARD := 0
const ENEMY_ARCHETYPE_SHIELD_GUARD := 1
const ENEMY_ARCHETYPE_FLYER := 2
const ENEMY_ARCHETYPE_CASTER := 3
const ENEMY_ARCHETYPE_AMBUSHER := 4
const CHOICE_ACTIONS: Array[StringName] = [&"choice_1", &"choice_2", &"choice_3"]
const CHOICE_CONTROLLER_LABELS: Array[String] = ["X", "Y", "B"]

enum EncounterType {
	NORMAL,
	TREASURE,
	ELITE,
	SHOP,
	BOSS,
	EVENT,
	CHALLENGE,
	RISK_CHEST,
	HOLDOUT,
}

enum Difficulty {
	EASY,
	MEDIUM,
	HARD,
}

enum RoomObjective {
	CLEAR_ALL,
	TIME_TRIAL,
	HOLDOUT,
	ELITE_HUNT,
	BRANCH_REWARD,
}

enum RewardLayerMode {
	RELIC,
	SHOP,
	EVENT,
	VICTORY,
}

@export var save_enabled: bool = true

@onready var player: RoguePlayer = $Player
@onready var controls_label: Label = $HUD/Controls
@onready var title_label: Label = $HUD/Title
@onready var hud: CanvasLayer = $HUD

var platform_rects: Array[Rect2] = []
var _platform_bodies: Array[StaticBody2D] = []
var _rng := RandomNumberGenerator.new()
var _visual_rng := RandomNumberGenerator.new()
var _seed_rng := RandomNumberGenerator.new()
var _enemies: Array[RogueEnemy] = []
var _projectiles: Array[Area2D] = []
var _room_pool: Array[Dictionary] = []
var _room_sequence: Array[int] = []
var _encounter_sequence: Array[int] = []
var _run_seed: int = 0
var _next_run_seed: int = -1
var _current_room_index: int = -1
var _current_room_data: Dictionary = {}
var _run_generation: int = 0
var _run_number: int = 0
var _flow_state: RunFlowState = RUN_FLOW_STATE_SCRIPT.new() as RunFlowState
var _hud_presenter: RunHUDPresenter
var _last_upgrade_name: String = ""
var _current_encounter: int = EncounterType.NORMAL
var _current_combat_profile: Dictionary = {}
var _chest: RewardChest
var _room_exit_portal: RoomExitPortal
var _pending_risk_gold: int = 0
var _pending_risk_heal: int = 0
var _pending_encounter_override: int = -1
var _challenge_reward_granted: bool = false
var _current_objective: int = RoomObjective.CLEAR_ALL
var _objective_timer_remaining: float = 0.0
var _objective_hold_progress: float = 0.0
var _objective_hold_duration: float = 0.0
var _objective_resolved: bool = false
var _objective_failed: bool = false
var _objective_reward_granted: bool = false
var _objective_anchor: Vector2 = Vector2.ZERO
var _objective_radius: float = 0.0
var _objective_trap_zones: Array[Rect2] = []
var _objective_trap_pulse_remaining: float = 0.0
var _objective_trap_flash_remaining: float = 0.0
var _hunt_target: RogueEnemy
var _gold: int = 10
var _run_shards: int = 0
var _progression: ProgressionStore
var _telemetry: RunTelemetry
var _boss_enemy: RogueEnemy

var _reward_view: RewardChoiceView
var _upgrade_overlay: Control
var _upgrade_dimmer: ColorRect
var _upgrade_panel: Panel
var _upgrade_rule: ColorRect
var _upgrade_kicker: Label
var _upgrade_title: Label
var _upgrade_hint: Label
var _upgrade_buttons: Array[Button] = []
var _upgrade_choices: Array[Dictionary] = []
var _reward_focus_before_pause: Button
var _skip_reward_shortcuts_on_resume := false
var _upgrade_victory_summary: Control
var _victory_restart_button: Button
var _victory_title_button: Button
var _chapter2_button: Button
var _chapter2_menu_button: Button
var _chapter2_room_picker: MenuButton
const CHAPTER2_STORE := preload("res://scripts/chapter2_continue_store.gd")
var continue_save_path := RunContinueStore.DEFAULT_SAVE_PATH
var progress_save_path := ""
var telemetry_save_path := ""
var _settlement_retry_required := false
var _pending_victory := false
var _settlement_recovered_notice := false
var _settlement_ticket := ""
var _campaign_transitioning := false
var _chapter_transition_pending := false
var _reward_layer_mode: int = RewardLayerMode.RELIC
var _reward_feedback: RewardFeedback
var _entry_overlay: Control
var _entry_title: Label
var _entry_subtitle: Label
var _entry_progress_panel: Panel
var _start_button: Button
var _continue_button: Button
var _difficulty_buttons: Array[Button] = []
var _death_recap
var _tutorial
var _continue_store: CampaignContinueStore
var _entry_flow_active: bool = false
var _enemy_entry_lock_remaining: float = 0.0
var _entry_tween: Tween
var _opening_intro: Control
var _selected_difficulty: int = Difficulty.MEDIUM
var _camera_base_position := Vector2.ZERO
var _camera_shake_remaining: float = 0.0
var _camera_shake_duration: float = 0.0
var _camera_shake_strength: float = 0.0
var _lives_remaining: int = MAX_RUN_LIVES
var _settings: RefCounted
var _pause_overlay: Control
var _pause_overview_button: Button
var _settings_overlay: Control
var _build_overview: RunBuildOverview
var _settings_key_buttons: Dictionary = {}
var _settings_volume_slider: HSlider
var _settings_music_slider: HSlider
var _settings_effects_slider: HSlider
var _settings_voice_slider: HSlider
var _settings_resolution_selector: OptionButton
var _settings_fullscreen_toggle: CheckButton
var _settings_vsync_toggle: CheckButton
var _settings_reduced_effects_toggle: CheckButton
var _settings_large_text_toggle: CheckButton
var _settings_high_contrast_toggle: CheckButton
var _settings_color_blind_toggle: CheckButton
var _settings_hud_scale_selector: OptionButton
var _settings_damage_numbers_toggle: CheckButton
var _settings_tutorial_toggle: CheckButton
var _settings_guide_label: RichTextLabel
var _settings_combat_guide_label: RichTextLabel
var _settings_controller_status_label: Label
var _settings_display_status_label: Label
var _settings_from_pause: bool = false
var _awaiting_rebind_action: StringName = &""
var _is_game_paused: bool = false
var _build_overview_opened_from_pause: bool = false
var _using_controller_input: bool = false
var _display_apply_generation: int = 0
var _pause_input_handler: Node
var _soundscape: RogueSoundscape


func _set_run_phase(next_phase: int) -> void:
	_flow_state.transition_to(next_phase)
	_update_music_state()
	queue_redraw()


func _ready() -> void:
	if get_tree().has_meta(&"title_continue_path"):
		continue_save_path = str(get_tree().get_meta(&"title_continue_path"))
		get_tree().remove_meta(&"title_continue_path")
	if get_tree().has_meta(&"campaign_result"):
		var result: Dictionary = get_tree().get_meta(&"campaign_result")
		save_enabled = bool(result.runtime.save_enabled)
		if not str(result.path).is_empty():
			continue_save_path = str(result.path)
	# The gameplay root must be pausable. HUD owns the always-processing input bridge.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_visual_rng.randomize()
	_seed_rng.randomize()
	_settings = SETTINGS_STORE_SCRIPT.new() as RefCounted
	_settings.call(&"load_settings")
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_tree().root.content_scale_size = Vector2i(int(DISPLAY_SIZE.x), int(DISPLAY_SIZE.y))
	get_tree().root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	player.set_reduced_effects_enabled(
		bool(_settings.call(&"get_reduced_effects_enabled"))
	)
	_soundscape = SOUNDSCAPE_SCRIPT.new() as RogueSoundscape
	add_child(_soundscape)
	_configure_inputs()
	_pause_input_handler = PAUSE_INPUT_HANDLER_SCRIPT.new() as Node
	hud.add_child(_pause_input_handler)
	_pause_input_handler.key_pressed.connect(_on_always_key_pressed)
	_pause_input_handler.input_device_changed.connect(_on_input_device_changed)
	_pause_input_handler.controller_pause_pressed.connect(_on_controller_pause_pressed)
	_pause_input_handler.controller_cancel_pressed.connect(_on_controller_cancel_pressed)
	_pause_input_handler.controller_overview_pressed.connect(_on_controller_overview_pressed)
	_pause_input_handler.controller_action_pressed.connect(_on_always_controller_button_pressed)
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_configure_camera()
	RUN_HUD_BUILDER_SCRIPT.build(hud, title_label, controls_label)
	_hud_presenter = RUN_HUD_PRESENTER_SCRIPT.new() as RunHUDPresenter
	if not _hud_presenter.bind(hud):
		push_error("Combat HUD presenter could not bind the expected node contract")
	_apply_accessibility_presentation()
	_update_ability_hud()
	_create_upgrade_ui()
	_create_entry_ui()
	_create_opening_intro()
	_create_pause_ui()
	_create_settings_ui()
	_create_build_overview()
	_create_death_recap()
	_create_tutorial()
	_create_reward_feedback()
	_create_viewport_fill()
	if not get_viewport().size_changed.is_connected(_fit_to_viewport):
		get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	for overlay: Control in [_entry_overlay, _upgrade_overlay, _pause_overlay, _settings_overlay,
		_build_overview, _death_recap, _reward_feedback]:
		overlay.visibility_changed.connect(_sync_combat_hud_visibility)
	_sync_combat_hud_visibility()
	_using_controller_input = not Input.get_connected_joypads().is_empty()
	_pause_input_handler.call(&"set_initial_device", _using_controller_input)
	_refresh_input_prompts()
	player.auto_respawn = false
	player.attack_hit.connect(_on_player_attack_hit)
	player.skill_hit.connect(_on_player_skill_hit)
	player.action_started.connect(_on_player_action_started)
	player.vocal_requested.connect(_on_player_vocal_requested)
	player.health_changed.connect(_on_player_health_changed)
	player.damage_received.connect(_on_player_damage_received)
	player.died.connect(_on_player_died)
	var progress_path := progress_save_path if not progress_save_path.is_empty() else ProgressionStore.DEFAULT_SAVE_PATH
	var telemetry_path := telemetry_save_path if not telemetry_save_path.is_empty() else RUN_TELEMETRY_SCRIPT.DEFAULT_SAVE_PATH
	_progression = ProgressionStore.new(progress_path)
	_continue_store = CONTINUE_STORE_SCRIPT.new(
		continue_save_path,
		save_enabled,
		CHAPTER2_STORE.CHAPTER2_PATH if continue_save_path == RunContinueStore.DEFAULT_SAVE_PATH else ""
	)
	_telemetry = RUN_TELEMETRY_SCRIPT.new(
		telemetry_path,
		save_enabled
	)
	if save_enabled:
		_progression.load_progress()
		_continue_store.load_snapshot()
		var telemetry_loaded = _telemetry.load_data()
		# The in-process campaign handoff settles itself. A later launch must finish a sealed file.
		if not get_tree().has_meta(&"campaign_result"):
			_recover_pending_settlement()
		if telemetry_loaded and _telemetry.is_run_active() and not _continue_matches_telemetry():
			var interrupted_run: Dictionary = _telemetry.get_current_run_snapshot()
			var interrupted_weapon := StringName(String(
				interrupted_run.get("ending_weapon_id", WeaponCatalog.SWORD)
			))
			_telemetry.finish_run(false, interrupted_weapon, &"interrupted")
	_room_pool = ROOM_CATALOG_SCRIPT.create_room_pool()
	_lives_remaining = MAX_RUN_LIVES
	if get_tree().has_meta(&"campaign_result"):
		call_deferred("_restore_campaign_result")
		return
	if save_enabled:
		_show_start_screen(_should_play_opening_intro())
	else:
		_start_new_run()


func _process(_delta: float) -> void:
	if _settlement_retry_required and Input.is_action_just_pressed(&"interact"):
		_retry_pending_settlement()
		return
	if _chapter_transition_pending and Input.is_action_just_pressed(&"interact"):
		_start_chapter2_journey()
	_update_camera_shake(_delta)
	if _enemy_entry_lock_remaining > 0.0:
		_enemy_entry_lock_remaining = maxf(0.0, _enemy_entry_lock_remaining - _delta)
		if _enemy_entry_lock_remaining <= 0.0:
			for enemy in _enemies:
				if is_instance_valid(enemy):
					enemy.set_physics_process(true)
	if _is_game_paused:
		return
	if _telemetry != null:
		_telemetry.tick(_delta)
	if _flow_state.run_active:
		_update_room_objective(_delta)
	var accept_reward_shortcuts := not _skip_reward_shortcuts_on_resume
	_skip_reward_shortcuts_on_resume = false
	if _flow_state.choosing_upgrade and accept_reward_shortcuts and _process_choice_shortcuts():
		return
	if not _entry_flow_active and Input.is_action_just_pressed(&"restart"):
		_start_new_run()
		return
	if Input.is_action_just_pressed(&"interact"):
		if _flow_state.awaiting_exit:
			_activate_room_exit()
		elif _flow_state.awaiting_chest:
			_open_current_chest()
		elif _flow_state.shopping and accept_reward_shortcuts:
			_leave_shop()
	if Input.is_action_just_pressed(&"cycle_weapon"):
		_cycle_weapon()
	if is_instance_valid(_chest):
		_chest.set_opener_position(player.global_position)
	if is_instance_valid(_room_exit_portal):
		_room_exit_portal.set_opener_position(player.global_position)
	_update_equipment_hud()
	_update_ability_hud()
	_update_lives_hud()
	_update_music_state()


func _process_choice_shortcuts() -> bool:
	for choice_index in range(CHOICE_ACTIONS.size()):
		if Input.is_action_just_pressed(CHOICE_ACTIONS[choice_index]):
			choose_upgrade(choice_index)
			return true
	return false


func _on_player_action_started(action: StringName) -> void:
	if is_instance_valid(_tutorial):
		_tutorial.notify_action(action)
	if is_instance_valid(_soundscape):
		_soundscape.handle_player_action(action, player.get_weapon_id())


func _on_player_vocal_requested(cue: StringName) -> void:
	if is_instance_valid(_soundscape):
		_soundscape.handle_player_vocal(cue)


func _on_enemy_sound_requested(cue: StringName, is_boss: bool) -> void:
	if is_instance_valid(_soundscape):
		_soundscape.handle_enemy_sound(cue, is_boss)


func _configure_inputs() -> void:
	_register_action(&"move_left", [KEY_A, KEY_LEFT])
	_register_action(&"move_right", [KEY_D, KEY_RIGHT])
	_register_action(&"jump", [KEY_SPACE])
	_register_action(&"aim_up", [KEY_W, KEY_UP])
	_register_action(&"aim_down", [KEY_S, KEY_DOWN])
	_register_action(&"attack", [KEY_J])
	_register_action(&"dash", [KEY_K])
	_register_action(&"skill", [KEY_L])
	_register_action(&"interact", [KEY_E])
	_register_action(&"cycle_weapon", [KEY_Q])
	_register_action(&"restart", [KEY_R])
	_register_action(&"pause", [KEY_ESCAPE])
	_register_action(&"build_overview", [KEY_TAB])
	_settings.call(&"apply")


func _register_action(action: StringName, key_codes: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)

	for key_code in key_codes:
		var event_already_registered: bool = false
		for existing_event in InputMap.action_get_events(action):
			if existing_event is InputEventKey and existing_event.keycode == key_code:
				event_already_registered = true
				break
		if event_already_registered:
			continue
		var event := InputEventKey.new()
		event.keycode = key_code
		InputMap.action_add_event(action, event)


func _on_always_key_pressed(event: InputEventKey) -> void:
	if _settlement_retry_required and event.is_action_pressed(&"interact"):
		_retry_pending_settlement()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_death_recap) and _death_recap.visible:
		if event.is_action_pressed(&"pause"):
			_on_death_title_requested()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"restart"):
			_on_death_retry_requested()
			get_viewport().set_input_as_handled()
		return
	if not _awaiting_rebind_action.is_empty():
		if event.keycode == KEY_ESCAPE:
			_awaiting_rebind_action = &""
			_refresh_settings_key_buttons()
		else:
			_settings.call(&"rebind", _awaiting_rebind_action, event.keycode)
			_awaiting_rebind_action = &""
			_refresh_settings_key_buttons()
		get_viewport().set_input_as_handled()
		return
	if _flow_state.awaiting_exit and event.is_action_pressed(&"interact") and not _is_game_paused:
		_activate_room_exit()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_build_overview) and _build_overview.visible:
		if event.keycode == KEY_ESCAPE or event.is_action_pressed(&"build_overview"):
			_close_build_overview()
			get_viewport().set_input_as_handled()
		return
	if _flow_state.run_complete and event.keycode == KEY_ESCAPE:
		_on_victory_title_pressed()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"build_overview"):
		if not _entry_flow_active and not _settings_overlay.visible:
			_open_build_overview(_is_game_paused)
			get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed(&"pause"):
		return
	if _settings_overlay.visible:
		_close_settings()
	elif _entry_flow_active:
		if (_entry_overlay.get_node("DifficultyBack") as Button).visible:
			_show_start_screen()
		else:
			return
	elif _is_game_paused:
		_resume_game()
	else:
		_pause_game()
	get_viewport().set_input_as_handled()


func _on_controller_pause_pressed() -> void:
	if is_instance_valid(_death_recap) and _death_recap.visible:
		return
	if _settings_overlay.visible:
		_close_settings()
	elif _build_overview.visible:
		_close_build_overview()
	elif _entry_flow_active:
		return
	elif _is_game_paused:
		_resume_game()
	else:
		_pause_game()
	get_viewport().set_input_as_handled()


func _on_controller_cancel_pressed() -> void:
	if is_instance_valid(_death_recap) and _death_recap.visible:
		_on_death_title_requested()
	elif _settings_overlay.visible:
		_close_settings()
	elif _build_overview.visible:
		_close_build_overview()
	elif _flow_state.run_complete:
		_on_victory_title_pressed()
	elif _entry_flow_active and (_entry_overlay.get_node("DifficultyBack") as Button).visible:
		_show_start_screen()
	elif _is_game_paused:
		_resume_game()
	else:
		return
	get_viewport().set_input_as_handled()


func _on_controller_overview_pressed() -> void:
	if _entry_flow_active or _settings_overlay.visible or _flow_state.death_restart_pending:
		return
	if is_instance_valid(_build_overview) and _build_overview.visible:
		_close_build_overview()
	else:
		_open_build_overview(_is_game_paused)
	get_viewport().set_input_as_handled()


func _on_always_controller_button_pressed(event: InputEventJoypadButton) -> void:
	if _settlement_retry_required and event.is_action_pressed(&"interact"):
		_retry_pending_settlement()
		get_viewport().set_input_as_handled()
		return
	if not _flow_state.awaiting_exit or not event.is_action_pressed(&"interact") or _is_game_paused:
		return
	_activate_room_exit()
	get_viewport().set_input_as_handled()


func _on_input_device_changed(using_controller: bool) -> void:
	_using_controller_input = using_controller
	_refresh_input_prompts()


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if connected:
		_using_controller_input = true
	elif Input.get_connected_joypads().is_empty():
		_using_controller_input = false
	_refresh_input_prompts()


func _refresh_input_prompts() -> void:
	_update_ability_hud()
	_refresh_settings_key_buttons()
	_refresh_choice_overlay_prompts()
	if is_instance_valid(_pause_overview_button):
		_pause_overview_button.text = "构筑总览  [%s]" % _get_action_prompt(&"build_overview")
	if is_instance_valid(_chest):
		_chest.set_interaction_prompt(_get_action_prompt(&"interact"))
	if is_instance_valid(_room_exit_portal):
		_room_exit_portal.set_prompt_text(
			"%s 进入下一房" % _get_action_prompt(&"interact")
		)
	if is_instance_valid(_settings_controller_status_label):
		var connected_count: int = Input.get_connected_joypads().size()
		if connected_count > 0:
			_settings_controller_status_label.text = (
				"手柄：已连接 · 当前显示 Xbox 键位"
				if _using_controller_input
				else "手柄：已连接 · 按任意手柄键切换提示"
			)
		else:
			_settings_controller_status_label.text = "手柄：未连接 · Xbox 映射已启用"
	_ensure_context_focus()


func _ensure_context_focus() -> void:
	if is_instance_valid(_death_recap) and _death_recap.visible:
		_death_recap.ensure_focus()
		return
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	if is_instance_valid(_opening_intro) and bool(_opening_intro.call(&"is_playing")):
		if focus_owner != _opening_intro:
			_opening_intro.grab_focus()
		return
	if is_instance_valid(_settings_overlay) and _settings_overlay.visible:
		if focus_owner == null or not _settings_overlay.is_ancestor_of(focus_owner):
			preload("res://scripts/settings_page_layout.gd").focus_active_tab(_settings_overlay)
		return
	if is_instance_valid(_build_overview) and _build_overview.visible:
		if focus_owner == null or not _build_overview.is_ancestor_of(focus_owner):
			_build_overview.focus_close_button()
		return
	if is_instance_valid(_pause_overlay) and _pause_overlay.visible:
		if focus_owner == null or not _pause_overlay.is_ancestor_of(focus_owner):
			(_pause_overlay.get_node("Resume") as Button).grab_focus()
		return
	if is_instance_valid(_upgrade_overlay) and _upgrade_overlay.visible:
		if _flow_state.run_complete and is_instance_valid(_victory_restart_button):
			if focus_owner != _victory_restart_button and focus_owner != _victory_title_button:
				_victory_restart_button.grab_focus()
			return
		if _reward_view.is_choice_action(focus_owner) and focus_owner.is_visible_in_tree() and not (focus_owner as Button).disabled:
			return
		if _reward_view.focus_choice(_reward_focus_before_pause):
			return
	if is_instance_valid(_entry_overlay) and _entry_overlay.visible:
		if is_instance_valid(_chapter2_room_picker) and _chapter2_room_picker.get_popup().visible:
			return
		if focus_owner != null and _entry_overlay.is_ancestor_of(focus_owner) and focus_owner.visible:
			return
		if is_instance_valid(_continue_button) and _continue_button.visible:
			_continue_button.grab_focus()
		elif _start_button.visible:
			_start_button.grab_focus()
		else:
			for button in _difficulty_buttons:
				if button.visible:
					button.grab_focus()
					return


func _game_view_zoom() -> float:
	return RUN_HUD_BUILDER_SCRIPT.HUD_DOCK_TOP / WORLD_SIZE.y


func _configure_camera() -> void:
	var camera: Camera2D = player.get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return
	camera.position_smoothing_enabled = false
	camera.ignore_rotation = true
	camera.limit_left = 0
	camera.limit_top = -240
	camera.limit_right = int(WORLD_SIZE.x)
	camera.limit_bottom = int(WORLD_SIZE.y) + 240
	_camera_base_position = Vector2.ZERO
	_apply_game_camera(camera, Vector2.ZERO)


func _apply_game_camera(camera: Camera2D, shake: Vector2) -> void:
	var zoom_factor: float = _game_view_zoom()
	camera.zoom = Vector2(zoom_factor, zoom_factor)
	var center_y: float = DISPLAY_SIZE.y * 0.5 / zoom_factor
	camera.global_position = Vector2(player.global_position.x, center_y) + shake


func _update_camera_shake(delta: float) -> void:
	var camera: Camera2D = player.get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return
	var shake := Vector2.ZERO
	if _camera_shake_remaining > 0.0:
		_camera_shake_remaining = maxf(0.0, _camera_shake_remaining - delta)
		var intensity: float = _camera_shake_strength * (_camera_shake_remaining / _camera_shake_duration)
		shake = Vector2(
			_visual_rng.randf_range(-intensity, intensity),
			_visual_rng.randf_range(-intensity, intensity)
		)
		if _camera_shake_remaining <= 0.0:
			_camera_shake_strength = 0.0
	_apply_game_camera(camera, shake)


func _create_viewport_fill() -> void:
	var layer := CanvasLayer.new()
	layer.name = "ViewportFill"
	layer.layer = -20
	add_child(layer)
	var night := ColorRect.new()
	night.name = "FillColor"
	night.color = Color("#050b14")
	night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(night)
	var art := TextureRect.new()
	art.name = "FillArt"
	art.texture = MENU_MOONLIT_SANCTUM_BACKGROUND
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(art)


func _fit_to_viewport() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var fill := get_node_or_null("ViewportFill") as CanvasLayer
	if fill != null:
		for child in fill.get_children():
			if child is Control:
				(child as Control).position = Vector2.ZERO
				(child as Control).size = vp
		var fill_art := fill.get_node_or_null("FillArt") as CanvasItem
		if fill_art != null:
			var settings_open: bool = is_instance_valid(_settings_overlay) and _settings_overlay.visible
			fill_art.visible = _entry_flow_active and not settings_open
			fill_art.texture = MENU_MOONLIT_SANCTUM_BACKGROUND
	var overlays: Array = [
		_entry_overlay, _upgrade_overlay, _pause_overlay, _settings_overlay,
		_build_overview, _death_recap, _reward_feedback, _opening_intro,
	]
	for overlay_value in overlays:
		var overlay: Control = overlay_value as Control
		if not is_instance_valid(overlay):
			continue
		var gutter := Vector2(
			maxf(0.0, (vp.x - DISPLAY_SIZE.x) * 0.5),
			maxf(0.0, (vp.y - DISPLAY_SIZE.y) * 0.5)
		)
		overlay.position = gutter
		overlay.size = DISPLAY_SIZE
		for child in overlay.get_children():
			var child_name := String(child.name)
			if child_name.ends_with("Dimmer") or child_name.begins_with("Menu"):
				(child as Control).position = Vector2.ZERO
				(child as Control).size = DISPLAY_SIZE
	if is_instance_valid(_entry_overlay):
		var fade := _entry_overlay.get_node_or_null("BottomGradient") as Control
		if fade != null:
			fade.position = Vector2(0.0, 440.0)
			fade.size = Vector2(DISPLAY_SIZE.x, 280.0)
	queue_redraw()


func _trigger_camera_shake(_strength: float, _duration: float = 0.09) -> void:
	# Screen shake is disabled: it made combat and death feel nauseating.
	return


func _create_upgrade_ui() -> void:
	_reward_view = RewardChoiceView.new()
	hud.add_child(_reward_view)
	_reward_view.build(_settings, _soundscape)
	_reward_view._flow_state = _flow_state
	_reward_view.selected.connect(_on_upgrade_button_pressed)
	_reward_view.shop_exit_requested.connect(_leave_shop)
	_upgrade_overlay = _reward_view._upgrade_overlay
	_upgrade_dimmer = _reward_view._upgrade_dimmer
	_upgrade_panel = _reward_view._upgrade_panel
	_upgrade_rule = _reward_view._upgrade_rule
	_upgrade_kicker = _reward_view._upgrade_kicker
	_upgrade_title = _reward_view._upgrade_title
	_upgrade_hint = _reward_view._upgrade_hint
	_upgrade_buttons = _reward_view._upgrade_buttons
	_create_victory_summary()
	_reward_view._upgrade_victory_summary = _upgrade_victory_summary
	_configure_reward_layer(RewardLayerMode.RELIC)
	_hide_upgrade_overlay()


func _create_victory_summary() -> void:
	_upgrade_victory_summary = Control.new()
	_upgrade_victory_summary.name = "VictorySummary"
	_upgrade_victory_summary.position = Vector2(50.0, 180.0)
	_upgrade_victory_summary.size = Vector2(1020.0, 320.0)
	_upgrade_victory_summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_panel.add_child(_upgrade_victory_summary)

	var headings: Array[String] = ["房间进度", "获得星屑", "最终武器"]
	for stat_index: int in range(3):
		var card := Panel.new()
		card.name = "VictoryStat_%d" % stat_index
		card.position = Vector2(10.0 + float(stat_index) * 340.0, 0.0)
		card.size = Vector2(320.0, 190.0)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_upgrade_victory_summary.add_child(card)

		var rule := ColorRect.new()
		rule.position = Vector2(24.0, 18.0)
		rule.size = Vector2(272.0, 3.0)
		rule.color = Color(0.56, 0.96, 0.76, 0.88)
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(rule)

		var heading := Label.new()
		heading.name = "Heading"
		heading.position = Vector2(20.0, 34.0)
		heading.size = Vector2(280.0, 28.0)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.text = headings[stat_index]
		heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(heading)

		var value := Label.new()
		value.name = "Value"
		value.position = Vector2(18.0, 70.0)
		value.size = Vector2(284.0, 52.0)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(value)

		var detail := Label.new()
		detail.name = "Detail"
		detail.position = Vector2(18.0, 132.0)
		detail.size = Vector2(284.0, 36.0)
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(detail)

	var result_label := Label.new()
	result_label.name = "VictoryResult"
	result_label.position = Vector2(20.0, 198.0)
	result_label.size = Vector2(980.0, 48.0)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_victory_summary.add_child(result_label)

	_victory_restart_button = Button.new()
	_victory_restart_button.name = "VictoryRestart"
	_victory_restart_button.position = Vector2(200.0, 258.0)
	_victory_restart_button.size = Vector2(280.0, 54.0)
	_victory_restart_button.focus_mode = Control.FOCUS_ALL
	_victory_restart_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_victory_restart_button.pressed.connect(_on_victory_restart_pressed)
	_upgrade_victory_summary.add_child(_victory_restart_button)

	_victory_title_button = Button.new()
	_victory_title_button.name = "VictoryTitleReturn"
	_victory_title_button.position = Vector2(540.0, 258.0)
	_victory_title_button.size = Vector2(280.0, 54.0)
	_victory_title_button.focus_mode = Control.FOCUS_ALL
	_victory_title_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_victory_title_button.pressed.connect(_on_victory_title_pressed)
	_upgrade_victory_summary.add_child(_victory_title_button)
	_chapter2_button = Button.new()
	_chapter2_button.text = "第二章已完成"
	_chapter2_button.hide()
	_chapter2_button.position = Vector2(340, 308)
	_chapter2_button.size = Vector2(340, 44)
	_chapter2_button.pressed.connect(_start_chapter2_journey)
	_upgrade_victory_summary.add_child(_chapter2_button)
	_configure_horizontal_focus([_victory_restart_button, _victory_title_button])
	_victory_restart_button.focus_next = _victory_restart_button.get_path_to(_victory_title_button)
	_victory_restart_button.focus_previous = _victory_restart_button.focus_next
	_victory_title_button.focus_next = _victory_title_button.get_path_to(_victory_restart_button)
	_victory_title_button.focus_previous = _victory_title_button.focus_next

	_upgrade_victory_summary.visible = false


func _style_victory_restart_button(button: Button) -> void:
	var contrast: bool = _settings.get_high_contrast_enabled()
	button.add_theme_stylebox_override("normal", UI.surface(UI.ACCENT_SEAL, UI.ACCENT_SEAL))
	button.add_theme_stylebox_override("hover", UI.surface(UI.ACCENT_SEAL.lightened(0.12), UI.TEXT_PRIMARY))
	button.add_theme_stylebox_override("pressed", UI.surface(UI.ACCENT_SEAL.darkened(0.14), UI.ACCENT_SEAL))
	var focus := UI.surface(Color.TRANSPARENT, Color.WHITE if contrast else UI.TEXT_PRIMARY, UI.CARD_RADIUS, 3 if contrast else 2, 8)
	focus.shadow_color = Color(UI.ACCENT_SEAL, 0.35)
	button.add_theme_stylebox_override("focus", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, UI.BG_DEEP)


func _on_victory_restart_pressed() -> void:
	if not _flow_state.run_complete:
		return
	if _settlement_retry_required:
		_retry_pending_settlement()
		return
	if is_instance_valid(_soundscape):
		_soundscape.play_ui()
	_start_new_run()


func _style_victory_title_button(button: Button) -> void:
	var contrast: bool = _settings.get_high_contrast_enabled()
	button.add_theme_stylebox_override(
		"normal",
		UI.surface(UI.BG_PANEL_ELEV, Color(UI.TEXT_SECONDARY, 0.5), UI.CARD_RADIUS, 1)
	)
	var quiet_seal := Color(UI.ACCENT_SEAL, 0.55)
	button.add_theme_stylebox_override(
		"hover",
		UI.surface(UI.BG_PANEL_ELEV, quiet_seal, UI.CARD_RADIUS, 1)
	)
	button.add_theme_stylebox_override(
		"pressed",
		UI.surface(UI.BG_DEEP, UI.TEXT_SECONDARY, UI.CARD_RADIUS, 1)
	)
	var focus := UI.surface(UI.BG_PANEL_ELEV, Color.WHITE if contrast else quiet_seal, UI.CARD_RADIUS, 3 if contrast else 2, 8)
	focus.shadow_color = Color(UI.ACCENT_SEAL, 0.20)
	button.add_theme_stylebox_override("focus", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, UI.TEXT_PRIMARY)


func _on_victory_title_pressed() -> void:
	if not _flow_state.run_complete:
		return
	if is_instance_valid(_soundscape):
		_soundscape.play_ui()
	_return_to_main_menu()


func _configure_victory_summary(earned_shards: int, unlock_summary: String) -> void:
	if not is_instance_valid(_upgrade_victory_summary):
		return
	var route_card: Panel = _upgrade_victory_summary.get_node("VictoryStat_0") as Panel
	var shards_card: Panel = _upgrade_victory_summary.get_node("VictoryStat_1") as Panel
	var weapon_card: Panel = _upgrade_victory_summary.get_node("VictoryStat_2") as Panel
	(route_card.get_node("Value") as Label).text = "40 / 40"
	(route_card.get_node("Detail") as Label).text = "%s难度 · S%d" % [
		get_selected_difficulty_name(),
		_run_seed,
	]
	(shards_card.get_node("Value") as Label).text = "+%d" % maxi(0, earned_shards)
	(shards_card.get_node("Detail") as Label).text = "旅程 %d + 通关 8" % maxi(0, earned_shards - 8)
	(weapon_card.get_node("Value") as Label).text = player.get_weapon_name()
	(weapon_card.get_node("Detail") as Label).text = "本局共获 %d 层强化" % player.get_total_run_upgrade_count()
	_update_victory_result(unlock_summary)
	_apply_victory_accessibility()


func _update_victory_result(unlock_summary: String) -> void:
	var result_label: Label = _upgrade_victory_summary.get_node("VictoryResult") as Label
	var result := "生命 %d / %d · 剩余命数 %d / %d" % [player.get_current_health(), player.get_max_health(), _lives_remaining, MAX_RUN_LIVES]
	if _settlement_retry_required:
		result_label.text = "结算待完成 · %s" % result
	elif unlock_summary.is_empty():
		result_label.text = "星屑已入账 · %s" % result
	else:
		result_label.text = "%s\n星屑已入账 · %s" % [unlock_summary, result]


func _apply_victory_accessibility() -> void:
	var increment := 3 if _settings.get_large_text_enabled() else 0
	var contrast: bool = _settings.get_high_contrast_enabled()
	for index in range(3):
		var card: Panel = _upgrade_victory_summary.get_node("VictoryStat_%d" % index)
		var heading: Label = card.get_node("Heading")
		var value: Label = card.get_node("Value")
		var detail: Label = card.get_node("Detail")
		heading.add_theme_font_size_override("font_size", 14 + increment)
		value.add_theme_font_size_override("font_size", 28 + increment)
		detail.add_theme_font_size_override("font_size", 13 + increment)
		heading.add_theme_color_override("font_color", Color.WHITE if contrast else Color("#9ee0c2"))
		value.add_theme_color_override("font_color", Color.WHITE if contrast else Color("#f0fff5"))
		detail.add_theme_color_override("font_color", Color.WHITE if contrast else Color("#a8ccc2"))
		var fill := UI.BG_DEEP if contrast else Color(0.018, 0.068, 0.086, 0.94)
		var stroke := Color.WHITE if contrast else Color(0.50, 0.92, 0.72, 0.72)
		card.add_theme_stylebox_override("panel", UI.surface(fill, stroke, 14, 2, 10))
	var result: Label = _upgrade_victory_summary.get_node("VictoryResult")
	result.add_theme_font_size_override("font_size", 16 + increment)
	result.add_theme_color_override("font_color", Color.WHITE if contrast else Color("#c2ebd1"))
	for button: Button in [_victory_restart_button, _victory_title_button]:
		button.add_theme_font_size_override("font_size", 18 + increment)
	_style_victory_restart_button(_victory_restart_button)
	_style_victory_title_button(_victory_title_button)


func _configure_reward_layer(mode: int) -> void:
	_reward_layer_mode = clampi(mode, RewardLayerMode.RELIC, RewardLayerMode.VICTORY)
	var accent: Color = _get_reward_layer_accent()
	var background: Color = UI.BG_PANEL
	var kicker_text := "月弧遗物 · 三选一"
	var veil_color: Color = UI.BG_VEIL
	match _reward_layer_mode:
		RewardLayerMode.SHOP:
			background = UI.BG_PANEL.lerp(UI.ACCENT_GOLD, 0.025)
			kicker_text = "星尘旅商 · 购入一项"
		RewardLayerMode.EVENT:
			background = UI.BG_PANEL.lerp(UI.ACCENT_OMEN, 0.025)
			kicker_text = "月蚀奇遇 · 皆有代价"
		RewardLayerMode.VICTORY:
			background = UI.BG_PANEL.lerp(UI.ACCENT_SEAL, 0.025)
			kicker_text = "月蚀封印 · 路线已净化"
	_upgrade_dimmer.color = veil_color
	_upgrade_panel.add_theme_stylebox_override(
		"panel",
		UI.surface(background, UI.STROKE_QUIET, UI.PANEL_RADIUS, 1, 18)
	)
	_upgrade_rule.color = accent
	_upgrade_rule.position = Vector2(16.0, 0.0)
	_upgrade_rule.size = Vector2(1088.0, 3.0)
	_upgrade_kicker.text = kicker_text
	_upgrade_kicker.add_theme_color_override("font_color", Color(accent, 0.94))
	var is_victory: bool = _reward_layer_mode == RewardLayerMode.VICTORY
	_upgrade_victory_summary.visible = is_victory
	if is_instance_valid(_victory_restart_button):
		_victory_restart_button.visible = is_victory
		_victory_restart_button.disabled = not is_victory
	if is_instance_valid(_victory_title_button):
		_victory_title_button.visible = is_victory
		_victory_title_button.disabled = not is_victory
	var sigil_text := "◇"
	if _reward_layer_mode == RewardLayerMode.SHOP:
		sigil_text = "✦"
	elif _reward_layer_mode == RewardLayerMode.EVENT:
		sigil_text = "◐"
	for button: Button in _upgrade_buttons:
		var sigil: Label = button.get_node_or_null("CardSigil") as Label
		if sigil != null:
			sigil.text = sigil_text
			sigil.add_theme_color_override("font_color", Color(accent, 0.82))


func _get_reward_layer_accent() -> Color:
	match _reward_layer_mode:
		RewardLayerMode.SHOP:
			return UI.ACCENT_GOLD
		RewardLayerMode.EVENT:
			return UI.ACCENT_OMEN
		RewardLayerMode.VICTORY:
			return UI.ACCENT_SEAL
		_:
			return UI.ACCENT_MOON


func _create_surface_style(
	background_color: Color,
	border_color: Color,
	corner_radius: int = 12,
	border_width: int = 1,
	shadow_size: int = 0
) -> StyleBoxFlat:
	return preload("res://scripts/run_menu_view.gd")._create_surface_style(self, background_color, border_color, corner_radius, border_width, shadow_size)


func _style_upgrade_card(button: Button, choice: Dictionary) -> void:
	_reward_view._style_upgrade_card(button, choice)


func _create_upgrade_card_content(button: Button) -> void:
	_reward_view._create_upgrade_card_content(button)


func _set_upgrade_card_content(
	button: Button,
	shortcut: String,
	rarity_name: String,
	card_name: String,
	description: String,
	footer_text: String
) -> void:
	_reward_view._set_upgrade_card_content(button, shortcut, rarity_name, card_name, description, footer_text)


func _play_upgrade_overlay_intro() -> void:
	_reward_view._play_upgrade_overlay_intro()


func _create_entry_ui() -> void:
	_entry_overlay = Control.new()
	_entry_overlay.name = "EntryFlow"
	_entry_overlay.size = DISPLAY_SIZE
	_entry_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(_entry_overlay)

	var artwork := TextureRect.new()
	artwork.name = "MenuArtwork"
	artwork.size = DISPLAY_SIZE
	artwork.texture = MENU_MOONLIT_SANCTUM_BACKGROUND
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_entry_overlay.add_child(artwork)
	var scrim := Gradient.new()
	scrim.offsets = PackedFloat32Array([0.0, 0.34, 0.66, 1.0])
	scrim.colors = PackedColorArray([Color(UI.BG_DEEP, 0.94), Color(UI.BG_DEEP, 0.69), Color(UI.BG_DEEP, 0.15), Color(UI.BG_DEEP, 0.02)])
	var scrim_texture := GradientTexture2D.new()
	scrim_texture.gradient = scrim
	scrim_texture.fill_to = Vector2.RIGHT
	var vignette := TextureRect.new()
	vignette.name = "MenuVignette"
	vignette.size = DISPLAY_SIZE
	vignette.texture = scrim_texture
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_entry_overlay.add_child(vignette)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(UI.BG_DEEP, 0.0), Color(UI.BG_DEEP, 0.85)])
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill_from = Vector2(0, 0)
	gradient_texture.fill_to = Vector2(0, 1)
	var fade := TextureRect.new()
	fade.name = "BottomGradient"
	fade.position = Vector2(0, 440)
	fade.size = Vector2(1280, 280)
	fade.texture = gradient_texture
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_entry_overlay.add_child(fade)

	# Retain the existing node contract but remove the old box around all CTAs.
	var frame := Panel.new()
	frame.name = "EntryFrame"
	frame.visible = false
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_entry_overlay.add_child(frame)
	_entry_title = _entry_label(_entry_overlay, "EntryTitle", "月蚀回廊",
		Vector2(104, 132), Vector2(780, 76), UI.DISPLAY, UI.TEXT_PRIMARY)
	_entry_subtitle = _entry_label(_entry_overlay, "EntrySubtitle", "月桥与铸庭 · 四十房连续旅程",
		Vector2(106, 208), Vector2(740, 36), UI.BODY, UI.TEXT_SECONDARY)

	_start_button = _create_menu_button("StartGame", "开启新局", Vector2(432, 318), Vector2(416, 68))
	_entry_overlay.add_child(_start_button)
	_start_button.pressed.connect(_show_difficulty_selection)
	_chapter2_menu_button = _create_menu_button("Chapter2Direct", "第二章测试", Vector2(1028, 652), Vector2(132, 40))
	_entry_overlay.add_child(_chapter2_menu_button)
	_style_entry_button(_chapter2_menu_button, UI.ACCENT_GOLD, false)
	_chapter2_menu_button.tooltip_text = "从第 21 房开始临时试玩"
	_chapter2_menu_button.pressed.connect(_open_chapter2_direct)
	_chapter2_room_picker = MenuButton.new()
	_chapter2_room_picker.name = "Chapter2RoomPicker"
	_chapter2_room_picker.text = "选房"
	_chapter2_room_picker.tooltip_text = "从指定房间开始临时试玩"
	_chapter2_room_picker.position = Vector2(1168, 652)
	_chapter2_room_picker.size = Vector2(64, 40)
	_chapter2_room_picker.focus_mode = Control.FOCUS_ALL
	_entry_overlay.add_child(_chapter2_room_picker)
	_style_entry_button(_chapter2_room_picker, UI.ACCENT_GOLD, false)
	var room_picker_popup := _chapter2_room_picker.get_popup()
	room_picker_popup.add_theme_stylebox_override("panel", UI.surface(UI.BG_PANEL, UI.STROKE_QUIET, 8, 1, 8))
	room_picker_popup.add_theme_stylebox_override("hover", UI.surface(UI.BG_PANEL_ELEV, UI.ACCENT_GOLD, 5))
	room_picker_popup.add_theme_color_override("font_color", UI.TEXT_PRIMARY)
	room_picker_popup.add_theme_color_override("font_hover_color", UI.ACCENT_GOLD)
	room_picker_popup.add_theme_constant_override("v_separation", 10)
	room_picker_popup.add_theme_font_size_override("font_size", UI.BODY)
	room_picker_popup.about_to_popup.connect(func(): _place_chapter2_room_picker.call_deferred())
	var catalog := preload("res://scripts/chapter2_final_catalog.gd").rooms()
	for room_number in [23, 25, 26, 30, 32, 35, 36, 38, 40]:
		room_picker_popup.add_item("第 %d 房 · %s" % [room_number, catalog[room_number - 21].title], room_number)
	room_picker_popup.id_pressed.connect(_open_chapter2_direct)
	_continue_button = _create_menu_button("ContinueRun", "继续旅程", Vector2(432, 318), Vector2(416, 68))
	_entry_overlay.add_child(_continue_button)
	_continue_button.pressed.connect(_continue_saved_run)
	_continue_button.visible = false
	_style_entry_button(_continue_button, UI.ACCENT_GOLD, true)
	var settings_button := _create_menu_button("EntrySettings", "设置", Vector2(480, 400), Vector2(320, 40))
	_entry_overlay.add_child(settings_button)
	settings_button.pressed.connect(_open_settings.bind(false))
	_style_entry_button(settings_button, UI.TEXT_SECONDARY, false)
	var quit_button := _create_menu_button("EntryQuit", "退出", Vector2(480, 448), Vector2(320, 40))
	_entry_overlay.add_child(quit_button)
	quit_button.pressed.connect(_quit_game)
	_style_entry_button(quit_button, UI.TEXT_SECONDARY, false)
	for button: Button in [_continue_button, _start_button, settings_button, quit_button, _chapter2_menu_button, _chapter2_room_picker]:
		button.gui_input.connect(_on_entry_button_input.bind(button))
	_entry_label(_entry_overlay, "EntryFooter", "", Vector2(240, 588),
		Vector2(800, 24), UI.CAPTION, UI.TEXT_SECONDARY)

	_entry_progress_panel = Panel.new()
	_entry_progress_panel.name = "ProfileSummary"
	_entry_progress_panel.position = Vector2(104, 610)
	_entry_progress_panel.size = Vector2(738, 82)
	_entry_progress_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_entry_progress_panel.add_theme_stylebox_override("panel",
		UI.surface(Color(UI.BG_PANEL, 0.78), Color(UI.STROKE_QUIET, 0.50), UI.PANEL_RADIUS))
	_entry_overlay.add_child(_entry_progress_panel)
	_entry_label(_entry_progress_panel, "Value", "星屑 0",
		Vector2(22, 14), Vector2(106, 54), UI.BODY, UI.ACCENT_MOON)
	var divider := ColorRect.new()
	divider.position = Vector2(144, 14)
	divider.size = Vector2(1, 54)
	divider.color = UI.STROKE_QUIET
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_entry_progress_panel.add_child(divider)
	_entry_label(_entry_progress_panel, "Progress", "", Vector2(164, 8),
		Vector2(554, 24), UI.CAPTION, UI.TEXT_SECONDARY, HORIZONTAL_ALIGNMENT_LEFT)
	for index in range(3):
		var chip := Panel.new()
		chip.name = "Weapon_%d" % index
		chip.position = Vector2(164 + index * 186, 40)
		chip.size = Vector2(174, 29)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", UI.surface(UI.BG_DEEP, UI.STROKE_QUIET, UI.CHIP_RADIUS))
		_entry_progress_panel.add_child(chip)
		_entry_label(chip, "Name", "", Vector2(4, 1), Vector2(166, 27), UI.CAPTION, UI.TEXT_SECONDARY)

	var difficulty_data := [
		["简单", "敌人攻击欲望较低\n预警更充分\n适合初次探索", "前五房熟悉操作 · 后续逐步加压", UI.ACCENT_MOON],
		["中等", "敌人攻势适中\n攻守节奏均衡\n适合完整挑战", "随房间深入 · 稳步增加压力", UI.ACCENT_MOON],
		["困难", "敌人追击更积极\n攻击间隔更短\n适合熟悉构筑的玩家", "前期仍有过渡 · 后段压力更强", UI.ACCENT_OMEN],
	]
	for index in range(difficulty_data.size()):
		var data: Array = difficulty_data[index]
		var button := preload("res://scripts/entry_difficulty_card.gd").new()
		button.name = "Difficulty_%d" % index
		button.position = Vector2(100 + index * 368, 250)
		button.size = Vector2(344, 306)
		_entry_overlay.add_child(button)
		button.configure(data[0], data[1], data[2], data[3])
		button.pressed.connect(_start_game_with_difficulty.bind(index))
		button.visible = false
		_difficulty_buttons.append(button)
	var back := _create_menu_button("DifficultyBack", "返回", Vector2(480, 572), Vector2(320, 44))
	_entry_overlay.add_child(back)
	_style_entry_button(back, UI.ACCENT_MOON, false)
	back.pressed.connect(_show_start_screen)
	back.gui_input.connect(_on_entry_button_input.bind(back))
	back.visible = false
	_configure_horizontal_focus(_difficulty_buttons)
	for index in range(_difficulty_buttons.size()):
		var button: Button = _difficulty_buttons[index]
		button.focus_neighbor_bottom = button.get_path_to(back)
		button.focus_next = button.get_path_to(_difficulty_buttons[index + 1] if index < 2 else back)
		button.focus_previous = button.get_path_to(_difficulty_buttons[index - 1] if index > 0 else back)
	back.focus_neighbor_top = back.get_path_to(_difficulty_buttons[0])
	back.focus_next = back.get_path_to(_difficulty_buttons[0])
	back.focus_previous = back.get_path_to(_difficulty_buttons[2])
	_entry_overlay.visible = false


func _on_entry_button_input(event: InputEvent, button: Button) -> void:
	# A stationary pointer must not steal the default focus during entrance.
	if event is InputEventMouseMotion and event.relative.length_squared() > 0.0:
		button.grab_focus()


func _entry_label(parent: Control, node_name: String, value: String, pos: Vector2,
	extent: Vector2, font_size: int, color: Color, alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = value
	label.position = pos
	label.size = extent
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _style_entry_button(button: Button, accent: Color, prominent: bool) -> void:
	var base: Color = UI.BG_PANEL.lerp(accent, 0.10) if prominent else Color(UI.BG_DEEP, 0.12)
	button.add_theme_font_size_override("font_size", UI.HEADLINE if prominent else 20)
	button.add_theme_stylebox_override("normal",
		UI.surface(base, Color(accent, 0.64 if prominent else 0.12), UI.CHIP_RADIUS, 1, 6 if prominent else 0))
	var focused := UI.surface(UI.BG_PANEL_ELEV.lerp(accent, 0.10), accent, UI.CHIP_RADIUS, 1, 14)
	focused.shadow_color = Color(accent, 0.30)
	focused.shadow_offset = Vector2.ZERO
	focused.border_width_top = 3
	button.add_theme_stylebox_override("hover", focused)
	button.add_theme_stylebox_override("focus", focused)
	button.add_theme_stylebox_override("pressed", UI.surface(UI.BG_PANEL_ELEV.lerp(accent, 0.20), accent, UI.CHIP_RADIUS))
	button.add_theme_color_override("font_color", accent if prominent else UI.TEXT_SECONDARY)
	button.add_theme_color_override("font_hover_color", UI.TEXT_PRIMARY)
	button.add_theme_color_override("font_focus_color", UI.TEXT_PRIMARY)
	button.add_theme_color_override("font_pressed_color", UI.TEXT_PRIMARY)


func _reset_entry_layout() -> void:
	_entry_title.position = Vector2(104, 132)
	_entry_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_entry_title.add_theme_font_size_override("font_size", UI.DISPLAY)
	_entry_subtitle.position = Vector2(106, 208)
	_entry_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var footer := _entry_overlay.get_node("EntryFooter") as Label
	footer.position = Vector2(106, 353)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var has_continue: bool = is_instance_valid(_continue_button) and _continue_button.visible
	footer.visible = has_continue
	_start_button.position = Vector2(104, 386 if has_continue else 282)
	_start_button.size = Vector2(352, 52 if has_continue else 66)
	_style_entry_button(_start_button, UI.ACCENT_MOON, not has_continue)
	_continue_button.position = Vector2(104, 282)
	_continue_button.size = Vector2(352, 66)
	var settings_button: Button = _entry_overlay.get_node("EntrySettings") as Button
	var quit_button: Button = _entry_overlay.get_node("EntryQuit") as Button
	_chapter2_menu_button.position = Vector2(1028, 652)
	_chapter2_menu_button.show()
	_chapter2_room_picker.position = Vector2(1168, 652)
	_chapter2_room_picker.show()
	settings_button.position = Vector2(104, 458 if has_continue else 368)
	settings_button.size = Vector2(168, 42)
	quit_button.position = Vector2(288, settings_button.position.y)
	quit_button.size = Vector2(168, 42)
	(_entry_overlay.get_node("EntryFrame") as Panel).visible = false
	_entry_progress_panel.position = Vector2(104, 610)
	var focus_buttons: Array = [_start_button, settings_button, quit_button]
	if _chapter2_menu_button.visible:
		focus_buttons.append(_chapter2_menu_button)
		focus_buttons.append(_chapter2_room_picker)
	if has_continue:
		focus_buttons.push_front(_continue_button)
	_configure_vertical_focus(focus_buttons)
	for index in range(focus_buttons.size()):
		var button: Button = focus_buttons[index]
		button.focus_next = button.get_path_to(focus_buttons[(index + 1) % focus_buttons.size()])
		button.focus_previous = button.get_path_to(focus_buttons[posmod(index - 1, focus_buttons.size())])
	settings_button.focus_neighbor_right = settings_button.get_path_to(quit_button)
	quit_button.focus_neighbor_left = quit_button.get_path_to(settings_button)
	_chapter2_menu_button.focus_neighbor_right = _chapter2_menu_button.get_path_to(_chapter2_room_picker)
	_chapter2_room_picker.focus_neighbor_left = _chapter2_room_picker.get_path_to(_chapter2_menu_button)
	for index in range(_difficulty_buttons.size()):
		_difficulty_buttons[index].position = Vector2(100 + index * 368, 250)


func _play_entry_transition(showing_difficulty: bool) -> void:
	if _entry_tween != null and _entry_tween.is_valid():
		_entry_tween.kill()
	var reduced: bool = _settings != null and _settings.get_reduced_effects_enabled()
	var offset: float = 0.0 if reduced else 8.0
	var controls: Array[Control] = [_entry_title, _entry_subtitle, _entry_overlay.get_node("EntryFooter")]
	if showing_difficulty:
		for button in _difficulty_buttons:
			button.call(&"set_reduced_motion", reduced)
			# Card focus owns the 6px lift; entrance fades only to avoid fighting it.
			button.modulate = Color(1, 1, 1, 0)
			button.scale = Vector2.ONE
		controls.append(_entry_overlay.get_node("DifficultyBack"))
	else:
		if _continue_button.visible:
			controls.append(_continue_button)
		controls.append(_start_button)
		controls.append(_chapter2_menu_button)
		controls.append(_chapter2_room_picker)
		controls.append(_entry_overlay.get_node("EntrySettings"))
		controls.append(_entry_overlay.get_node("EntryQuit"))
		controls.append(_entry_progress_panel)
	_entry_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	for index in range(controls.size()):
		var control: Control = controls[index]
		if not control.visible:
			continue
		control.modulate = Color(1, 1, 1, 0)
		control.scale = Vector2.ONE
		var resting_y: float = control.position.y
		control.position.y += offset
		var delay: float = float(index) * 0.04
		_entry_tween.tween_property(control, "modulate:a", 1.0, 0.20).set_delay(delay)
		_entry_tween.tween_property(control, "position:y", resting_y, 0.20).set_delay(delay)
	if showing_difficulty:
		for index in range(_difficulty_buttons.size()):
			_entry_tween.tween_property(_difficulty_buttons[index], "modulate:a", 1.0, 0.20).set_delay(0.08 + index * 0.04)


func _create_pause_ui() -> void:
	preload("res://scripts/run_menu_view.gd")._create_pause_ui(self)


func _create_build_overview() -> void:
	_build_overview = RUN_BUILD_OVERVIEW_SCRIPT.new() as RunBuildOverview
	_build_overview.name = "BuildOverview"
	_build_overview.close_requested.connect(_close_build_overview)
	hud.add_child(_build_overview)


func _refresh_build_overview() -> void:
	if not is_instance_valid(_build_overview) or _settings == null:
		return
	_build_overview.refresh(player, _get_action_prompt(&"build_overview"))


func _open_build_overview(from_pause: bool = false) -> void:
	if (
		not is_instance_valid(_build_overview)
		or _entry_flow_active
		or _flow_state.run_complete
		or _build_overview.visible
	):
		return
	_build_overview_opened_from_pause = from_pause
	if not from_pause:
		_suspend_reward_focus()
	player.clear_action_buffer()
	_refresh_build_overview()
	_build_overview.visible = true
	if from_pause:
		_pause_overlay.visible = false
	else:
		_is_game_paused = true
		get_tree().paused = true
	_build_overview.focus_close_button()


func _close_build_overview() -> void:
	if not is_instance_valid(_build_overview) or not _build_overview.visible:
		return
	var return_to_pause: bool = _build_overview_opened_from_pause
	_build_overview.visible = false
	_build_overview_opened_from_pause = false
	if return_to_pause:
		_pause_overlay.visible = true
		_ensure_context_focus()
	else:
		_resume_game()


func _create_settings_ui() -> void:
	preload("res://scripts/run_menu_view.gd")._create_settings_ui(self)


func _create_settings_glass_card(
	card_name: String,
	card_position: Vector2,
	card_size: Vector2,
	accent: Color
) -> Panel:
	return preload("res://scripts/run_menu_view.gd")._create_settings_glass_card(self, card_name, card_position, card_size, accent)


func _create_settings_card_heading(card: Panel, heading_text: String, accent: Color) -> void:
	preload("res://scripts/run_menu_view.gd")._create_settings_card_heading(self, card, heading_text, accent)


func _style_settings_action_button(button: BaseButton) -> void:
	preload("res://scripts/run_menu_view.gd")._style_settings_action_button(self, button)


func _create_settings_knob_texture(accent: Color) -> ImageTexture:
	return preload("res://scripts/run_menu_view.gd")._create_settings_knob_texture(self, accent)


func _create_settings_switch_texture(is_enabled: bool, accent: Color) -> ImageTexture:
	return preload("res://scripts/run_menu_view.gd")._create_settings_switch_texture(self, is_enabled, accent)


func _create_settings_audio_slider(
	node_name: String,
	label_text: String,
	group_position: Vector2,
	slider_width: float,
	changed_callback: Callable
) -> HSlider:
	return preload("res://scripts/run_menu_view.gd")._create_settings_audio_slider(self, node_name, label_text, group_position, slider_width, changed_callback)


func _create_settings_toggle(
	node_name: String,
	button_text: String,
	button_position: Vector2,
	toggled_callback: Callable
) -> CheckButton:
	return preload("res://scripts/run_menu_view.gd")._create_settings_toggle(self, node_name, button_text, button_position, toggled_callback)


func _create_menu_button(node_name: String, button_text: String, button_position: Vector2, button_size: Vector2) -> Button:
	return preload("res://scripts/run_menu_view.gd")._create_menu_button(self, node_name, button_text, button_position, button_size)


func _configure_horizontal_focus(buttons: Array) -> void:
	if buttons.size() < 2:
		return
	for button_index in range(buttons.size()):
		var button: Control = buttons[button_index] as Control
		var previous: Control = buttons[posmod(button_index - 1, buttons.size())] as Control
		var next: Control = buttons[(button_index + 1) % buttons.size()] as Control
		button.focus_neighbor_left = button.get_path_to(previous)
		button.focus_neighbor_right = button.get_path_to(next)


func _configure_vertical_focus(controls: Array) -> void:
	preload("res://scripts/run_menu_view.gd")._configure_vertical_focus(self, controls)


func _pause_game() -> void:
	if _entry_flow_active or _flow_state.run_complete or _flow_state.death_restart_pending:
		return
	_suspend_reward_focus()
	player.clear_action_buffer()
	_is_game_paused = true
	_pause_overlay.visible = true
	get_tree().paused = true
	_ensure_context_focus()


func _resume_game() -> void:
	if _is_game_paused and _flow_state.choosing_upgrade:
		# B closes the pause menu and is also the third reward shortcut.
		_skip_reward_shortcuts_on_resume = true
	get_tree().paused = false
	_is_game_paused = false
	_pause_overlay.visible = false
	_settings_overlay.visible = false
	if is_instance_valid(_build_overview):
		_build_overview.visible = false
	_build_overview_opened_from_pause = false
	_awaiting_rebind_action = &""
	for button in _upgrade_buttons:
		button.focus_mode = Control.FOCUS_ALL
	_reward_view.shop_exit_button.disabled = false
	_ensure_context_focus()
	_reward_focus_before_pause = null


func _suspend_reward_focus() -> void:
	var focus_owner := get_viewport().gui_get_focus_owner() as Button
	_reward_focus_before_pause = focus_owner if _reward_view.is_choice_action(focus_owner) else null
	for button in _upgrade_buttons:
		button.focus_mode = Control.FOCUS_NONE
	_reward_view.shop_exit_button.disabled = true


func _return_to_main_menu() -> void:
	_persist_continue_snapshot()
	_resume_game()
	if is_instance_valid(_reward_feedback):
		_reward_feedback.hide_feedback()
	_set_run_phase(RunFlowState.Phase.IDLE)
	_hide_upgrade_overlay()
	_clear_chest()
	_clear_room_exit_portal()
	_clear_projectiles()
	_clear_enemies()
	_clear_platform_colliders()
	_entry_flow_active = true
	player.set_input_enabled(false)
	_show_start_screen()


func _open_settings(from_pause: bool) -> void:
	preload("res://scripts/run_menu_view.gd")._open_settings(self, from_pause)


func _close_settings() -> void:
	preload("res://scripts/run_menu_view.gd")._close_settings(self)


func _begin_rebind(action_name: StringName) -> void:
	preload("res://scripts/run_menu_view.gd")._begin_rebind(self, action_name)


func _refresh_settings_key_buttons() -> void:
	preload("res://scripts/run_menu_view.gd")._refresh_settings_key_buttons(self)


func _refresh_settings_operation_guide() -> void:
	preload("res://scripts/run_menu_view.gd")._refresh_settings_operation_guide(self)


func _get_action_prompt(action_name: StringName) -> String:
	return preload("res://scripts/run_menu_view.gd")._get_action_prompt(self, action_name)


func _queue_display_apply() -> void:
	preload("res://scripts/run_menu_view.gd")._queue_display_apply(self)


func _apply_display_after_frame(expected_generation: int) -> void:
	preload("res://scripts/run_menu_view.gd")._apply_display_after_frame(self, expected_generation)


func _refresh_display_status() -> void:
	preload("res://scripts/run_menu_view.gd")._refresh_display_status(self)


func _on_master_volume_changed(value: float) -> void:
	preload("res://scripts/run_menu_view.gd")._on_master_volume_changed(self, value)


func _on_music_volume_changed(value: float) -> void:
	preload("res://scripts/run_menu_view.gd")._on_music_volume_changed(self, value)


func _on_effects_volume_changed(value: float) -> void:
	preload("res://scripts/run_menu_view.gd")._on_effects_volume_changed(self, value)


func _on_voice_volume_changed(value: float) -> void:
	preload("res://scripts/run_menu_view.gd")._on_voice_volume_changed(self, value)


func _on_damage_numbers_toggled(enabled: bool) -> void:
	preload("res://scripts/run_menu_view.gd")._on_damage_numbers_toggled(self, enabled)


func _on_tutorial_toggled(enabled: bool) -> void:
	_settings.call(&"set_tutorial_enabled", enabled)
	if not enabled and is_instance_valid(_tutorial):
		_tutorial.hide_lesson()


func _on_resolution_selected(option_index: int) -> void:
	preload("res://scripts/run_menu_view.gd")._on_resolution_selected(self, option_index)


func _on_fullscreen_toggled(enabled: bool) -> void:
	preload("res://scripts/run_menu_view.gd")._on_fullscreen_toggled(self, enabled)


func _on_vsync_toggled(enabled: bool) -> void:
	preload("res://scripts/run_menu_view.gd")._on_vsync_toggled(self, enabled)


func _on_reduced_effects_toggled(enabled: bool) -> void:
	_settings.call(&"set_reduced_effects_enabled", enabled)
	player.set_reduced_effects_enabled(enabled)
	if is_instance_valid(_reward_feedback):
		_reward_feedback.set_reduced_motion(enabled)
	if enabled:
		_camera_shake_remaining = 0.0
		var camera: Camera2D = player.get_node_or_null("Camera2D") as Camera2D
		if camera != null:
			_apply_game_camera(camera, Vector2.ZERO)


func _on_large_text_toggled(enabled: bool) -> void:
	preload("res://scripts/run_menu_view.gd")._on_large_text_toggled(self, enabled)


func _on_high_contrast_toggled(enabled: bool) -> void:
	preload("res://scripts/run_menu_view.gd")._on_high_contrast_toggled(self, enabled)


func _on_color_blind_toggled(enabled: bool) -> void:
	preload("res://scripts/run_menu_view.gd")._on_color_blind_toggled(self, enabled)


func _on_hud_scale_selected(option_index: int) -> void:
	preload("res://scripts/run_menu_view.gd")._on_hud_scale_selected(self, option_index)


func _apply_accessibility_presentation() -> void:
	if _hud_presenter == null or _settings == null:
		return
	_hud_presenter.apply_accessibility(
		bool(_settings.call(&"get_large_text_enabled")),
		bool(_settings.call(&"get_high_contrast_enabled")),
		bool(_settings.call(&"get_color_blind_enabled")),
		float(_settings.call(&"get_hud_scale_factor"))
	)
	if is_instance_valid(_reward_view):
		_reward_view.apply_accessibility()
	if is_instance_valid(_upgrade_victory_summary) and _upgrade_victory_summary.is_visible_in_tree():
		_apply_victory_accessibility()

func _reset_bindings() -> void:
	preload("res://scripts/run_menu_view.gd")._reset_bindings(self)


func _quit_game() -> void:
	get_tree().quit()


func _show_start_screen(play_opening: bool = false) -> void:
	_entry_flow_active = true
	_set_entry_gameplay_suspended(true)
	if is_instance_valid(_reward_feedback):
		_reward_feedback.hide_feedback()
	player.set_input_enabled(false)
	_entry_overlay.visible = true
	(_entry_overlay.get_node("EntryFrame") as Panel).visible = false
	(_entry_overlay.get_node("DifficultyBack") as Button).visible = false
	_entry_title.text = "月蚀回廊"
	_entry_subtitle.text = "月桥与铸庭 · 四十房连续旅程"
	if _settlement_recovered_notice:
		_entry_subtitle.text = "上次中断的结算已补记星屑"
		_settlement_recovered_notice = false
	elif _settlement_pending():
		_entry_subtitle.text = "上次星屑尚未写入，按交互键重试"
	_start_button.text = "重试结算" if _settlement_retry_required else "开启新局"
	_start_button.visible = true
	_refresh_continue_button()
	_fit_to_viewport()
	_reset_entry_layout()
	var entry_settings: Button = _entry_overlay.get_node("EntrySettings") as Button
	var entry_quit: Button = _entry_overlay.get_node("EntryQuit") as Button
	entry_settings.visible = true
	entry_quit.visible = true
	_entry_progress_panel.visible = true
	_refresh_entry_progress_summary()
	for button in _difficulty_buttons:
		button.visible = false
	if play_opening and is_instance_valid(_opening_intro):
		_hold_entry_chrome()
		var reduced: bool = _settings != null and _settings.get_reduced_effects_enabled()
		_opening_intro.call(&"play", reduced)
		_opening_intro.grab_focus()
	else:
		_play_entry_transition(false)
		(_continue_button if _continue_button.visible else _start_button).grab_focus()
	_ensure_context_focus()
	_update_music_state()


func _should_play_opening_intro() -> bool:
	return DisplayServer.get_name() != "headless"


func _create_opening_intro() -> void:
	_opening_intro = OPENING_INTRO_SCRIPT.new() as Control
	hud.add_child(_opening_intro)
	_opening_intro.connect("finished", Callable(self, "_on_opening_intro_finished"))
	_opening_intro.connect("slash_struck", Callable(self, "_on_opening_slash_struck"))


func _hold_entry_chrome() -> void:
	var chrome: Array[Control] = [
		_entry_title,
		_entry_subtitle,
		_entry_overlay.get_node("EntryFooter") as Control,
		_start_button,
		_chapter2_menu_button,
		_chapter2_room_picker,
		_entry_overlay.get_node("EntrySettings") as Control,
		_entry_overlay.get_node("EntryQuit") as Control,
		_entry_progress_panel,
	]
	if is_instance_valid(_continue_button) and _continue_button.visible:
		chrome.append(_continue_button)
	for control: Control in chrome:
		if control == null:
			continue
		control.modulate = Color(1, 1, 1, 0)


func _on_opening_intro_finished() -> void:
	if not _entry_flow_active:
		return
	_play_entry_transition(false)
	(_continue_button if _continue_button.visible else _start_button).grab_focus()
	_ensure_context_focus()


func _on_opening_slash_struck() -> void:
	if _soundscape == null:
		return
	if _settings != null and _settings.get_reduced_effects_enabled():
		return
	_soundscape.play_skill(WeaponCatalog.SWORD)


func _show_difficulty_selection() -> void:
	if _settlement_retry_required:
		_retry_pending_settlement()
		return
	_entry_flow_active = true
	_set_entry_gameplay_suspended(true)
	_entry_overlay.visible = true
	_reset_entry_layout()
	(_entry_overlay.get_node("EntryFrame") as Panel).visible = false
	_entry_title.text = "选择难度"
	_entry_title.position = Vector2(250, 100)
	_entry_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_entry_title.add_theme_font_size_override("font_size", UI.TITLE)
	_entry_subtitle.position = Vector2(270, 182)
	_entry_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_entry_subtitle.text = "选择适合你的挑战节奏 · 三种难度均随房间深入逐步加强"
	var footer := _entry_overlay.get_node("EntryFooter") as Label
	footer.text = "Enter / A 确认 · Esc / B 返回"
	footer.position = Vector2(240, 628)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.show()
	(_entry_overlay.get_node("DifficultyBack") as Button).visible = true
	_start_button.visible = false
	_chapter2_menu_button.hide()
	_chapter2_room_picker.hide()
	if is_instance_valid(_continue_button):
		_continue_button.visible = false
	(_entry_overlay.get_node("EntrySettings") as Button).visible = false
	(_entry_overlay.get_node("EntryQuit") as Button).visible = false
	_entry_progress_panel.visible = false
	for button in _difficulty_buttons:
		button.visible = true
	_play_entry_transition(true)
	_difficulty_buttons[0].grab_focus()
	_ensure_context_focus()


func _refresh_entry_progress_summary() -> void:
	if not is_instance_valid(_entry_progress_panel):
		return
	var value_label: Label = _entry_progress_panel.get_node("Value") as Label
	if _progression == null:
		value_label.text = "正在读取局外进度…"
		return
	var snapshot: Dictionary = _progression.get_snapshot()
	var shards: int = int(snapshot.get("meta_shards", 0))
	var completed: int = int(snapshot.get("runs_completed", 0))
	var bosses: int = int(snapshot.get("bosses_defeated", 0))
	var unlocked: Array = snapshot.get("unlocked_weapons", []) as Array
	var next_goal := "武器库已全部解锁"
	if not unlocked.has(WeaponCatalog.TWIN_BLADES):
		next_goal = "再获得 %d 星屑解锁影织双刃" % maxi(
			0,
			ProgressionStore.TWIN_BLADES_UNLOCK_SHARDS - shards
		)
	elif not unlocked.has(WeaponCatalog.GREATSWORD):
		next_goal = "再完成 %d 次路线解锁坠星巨刃" % maxi(
			0,
			ProgressionStore.GREATSWORD_UNLOCK_WINS - completed
		)
	value_label.text = "星屑  %d" % shards
	var progress_label: Label = _entry_progress_panel.get_node("Progress") as Label
	progress_label.text = "通关 %d · 首领 %d  /  %s" % [completed, bosses, next_goal]
	var weapon_ids: Array[StringName] = WeaponCatalog.all_weapon_ids()
	for index in range(weapon_ids.size()):
		var chip: Panel = _entry_progress_panel.get_node("Weapon_%d" % index) as Panel
		var label: Label = chip.get_node("Name") as Label
		var available: bool = unlocked.has(weapon_ids[index])
		label.text = WeaponCatalog.get_weapon_name(weapon_ids[index]) + (" · 已解锁" if available else " · 未解锁")
		label.add_theme_color_override("font_color", UI.ACCENT_MOON if available else UI.TEXT_DISABLED)
		chip.add_theme_stylebox_override("panel", UI.surface(UI.BG_PANEL_ELEV if available else UI.BG_DEEP,
			Color(UI.ACCENT_MOON, 0.38) if available else Color(UI.STROKE_QUIET, 0.4), UI.CHIP_RADIUS))


func _start_game_with_difficulty(difficulty: int) -> void:
	if _settlement_pending():
		_set_status("上次星屑尚未写入，按交互键重试")
		return
	_selected_difficulty = clampi(difficulty, Difficulty.EASY, Difficulty.HARD)
	_lives_remaining = MAX_RUN_LIVES
	_entry_flow_active = false
	if _entry_tween != null and _entry_tween.is_valid():
		_entry_tween.kill()
	_entry_overlay.visible = false
	_fit_to_viewport()
	_start_new_run()


func _get_difficulty_health_multiplier() -> float:
	return float(_get_combat_profile().get("health_multiplier", 1.0))


func _get_difficulty_damage_multiplier() -> float:
	return float(_get_combat_profile().get("damage_multiplier", 1.0))


func _get_difficulty_speed_multiplier() -> float:
	return float(_get_combat_profile().get("speed_multiplier", 1.0))


func _get_difficulty_aggression_multiplier() -> float:
	return float(_get_combat_profile().get("awareness_multiplier", 1.0))


func _get_combat_profile() -> Dictionary:
	return COMBAT_BUDGET_SCRIPT.create_profile(
		_selected_difficulty,
		maxi(_current_room_index, 0),
		_current_encounter
	)


func get_selected_difficulty_name() -> String:
	return COMBAT_BUDGET_SCRIPT.difficulty_name(_selected_difficulty)


func _start_new_run() -> void:
	if _settlement_pending():
		_set_status("上次星屑尚未写入，按交互键重试")
		return
	if _telemetry != null and _telemetry.is_run_active():
		_telemetry.finish_run(false, player.get_weapon_id(), &"manual_restart")
	_clear_continue_snapshot()
	if is_instance_valid(_death_recap):
		_death_recap.hide_recap()
	if is_instance_valid(_tutorial):
		_tutorial.hide_lesson()
	if is_instance_valid(_reward_feedback):
		_reward_feedback.hide_feedback()
	_run_generation += 1
	_run_number += 1
	_settlement_ticket = ""
	if _next_run_seed >= 0:
		_run_seed = clampi(absi(_next_run_seed), 1, 999999)
		_next_run_seed = -1
	else:
		_run_seed = _seed_rng.randi_range(1, 999999)
	_rng.seed = _run_seed
	_set_run_phase(RunFlowState.Phase.ROOM_LOADING)
	_last_upgrade_name = ""
	_pending_encounter_override = -1
	_current_encounter = EncounterType.NORMAL
	_current_combat_profile.clear()
	_gold = 10
	_run_shards = 0
	_hide_upgrade_overlay()
	_clear_chest()
	_clear_room_exit_portal()
	_clear_projectiles()
	_clear_enemies()
	_clear_platform_colliders()
	_set_entry_gameplay_suspended(false)
	player.set_input_enabled(false)
	player.configure_weapon(_progression.get_selected_weapon())
	player.reset_run_progression()
	_hud_presenter.set_boss_visible(false)
	_encounter_sequence = ENCOUNTER_DIRECTOR_SCRIPT.build_sequence(ROOMS_PER_RUN, _rng)
	_room_sequence = ROOM_CATALOG_SCRIPT.build_room_sequence(
		_room_pool.size(),
		ROOMS_PER_RUN,
		_rng
	)
	_current_room_index = -1
	_current_room_data = {}
	if _telemetry != null:
		_telemetry.begin_run(
			_run_seed,
			get_selected_difficulty_name(),
			player.get_weapon_id()
		)
	_update_economy_hud()
	_advance_to_next_room()


func _advance_to_next_room() -> void:
	if _telemetry != null:
		_telemetry.complete_room(&"advanced")
	_current_room_index += 1
	if _current_room_index >= _room_sequence.size():
		_complete_run()
		return
	_load_room(_room_sequence[_current_room_index])


func _load_room(pool_index: int) -> void:
	if pool_index < 0 or pool_index >= _room_pool.size():
		push_error("Invalid room pool index: %d" % pool_index)
		return

	_set_run_phase(RunFlowState.Phase.ROOM_LOADING)
	_pending_risk_gold = 0
	_pending_risk_heal = 0
	_challenge_reward_granted = false
	_reset_room_objective()
	_clear_chest()
	_clear_room_exit_portal()
	_clear_projectiles()
	_clear_enemies()
	_clear_platform_colliders()
	_current_room_data = ROOM_CATALOG_SCRIPT.build_room_variant(
		_room_pool[pool_index],
		_rng,
		_current_room_index + 1
	)
	_current_encounter = _get_encounter_for_room(_current_room_index)
	if _pending_encounter_override >= 0:
		if _current_encounter != EncounterType.BOSS:
			_current_encounter = _pending_encounter_override
		_pending_encounter_override = -1
	_current_objective = _get_room_objective(_current_encounter)
	_current_combat_profile = _get_combat_profile()
	if _telemetry != null:
		_telemetry.begin_room(
			_current_room_index + 1,
			StringName(String(_current_room_data.get("id", "unknown_room"))),
			String(_current_room_data.get("title", "未知房间")),
			_get_encounter_name(_current_encounter)
		)
	platform_rects.clear()
	var room_platforms: Array = _current_room_data.get("platforms", []) as Array
	for platform_value in room_platforms:
		var platform_rect: Rect2 = platform_value
		platform_rects.append(platform_rect)
	_create_platform_colliders()
	if not platform_rects.is_empty():
		player.set_base_ground_surface_y(platform_rects[0].position.y)

	var recovery: int = 0 if _current_room_index == 0 else ROOM_ENTRY_RECOVERY
	player.enter_room(ROOM_PLAYER_SPAWN, recovery)
	_spawn_room_entry_beam()
	_enemy_entry_lock_remaining = 1.15
	_configure_room_objective()
	_spawn_room_enemies()
	if _current_encounter == EncounterType.SHOP:
		player.set_input_enabled(false)
		_show_shop()
	elif _current_encounter == EncounterType.EVENT:
		player.set_input_enabled(false)
		_show_event_choice()
	else:
		player.set_input_enabled(true)
		if _current_encounter == EncounterType.RISK_CHEST:
			_set_run_phase(RunFlowState.Phase.CHEST)
			_set_status("风险宝箱已出现——开启后击败伏兵才能领取奖励")
		else:
			_set_run_phase(RunFlowState.Phase.COMBAT)
			if _current_objective in [RoomObjective.TIME_TRIAL, RoomObjective.HOLDOUT]:
				_set_status(_get_objective_status_text())
			elif _current_encounter == EncounterType.CHALLENGE:
				_set_status("挑战房 · 击败敌群可获得额外金币与星屑")
			elif _last_upgrade_name.is_empty():
				_set_status("%s · 清除全部敌人" % _get_encounter_name(_current_encounter))
			else:
				_set_status("已获得「%s」" % _last_upgrade_name)
				_last_upgrade_name = ""
	_maybe_begin_tutorial()
	_update_controls()
	_update_music_state()
	_persist_continue_snapshot()
	_update_room_label()


func _get_chapter_title(room_index: int) -> String:
	# 当前 20 房路线完整覆盖第一章；后续章节预留给扩展路线。
	if room_index < 20:
		return "第一章·月影门廊"
	if room_index < 40:
		return "第二章·余烬铸庭"
	if room_index < 60:
		return "第三章·苍蓝高廊"
	return "终章·蚀月深渊"


func _get_chapter_phase(room_index: int) -> String:
	var local_room := posmod(maxi(room_index, 0), 20)
	if local_room < 5:
		return "探索段"
	if local_room < 10:
		return "试炼段"
	if local_room < 15:
		return "压迫段"
	return "终局段"
	queue_redraw()


func _reset_room_objective() -> void:
	_current_objective = RoomObjective.CLEAR_ALL
	_objective_timer_remaining = 0.0
	_objective_hold_progress = 0.0
	_objective_hold_duration = 0.0
	_objective_resolved = false
	_objective_failed = false
	_objective_reward_granted = false
	_objective_anchor = Vector2.ZERO
	_objective_radius = 0.0
	_objective_trap_zones.clear()
	_objective_trap_pulse_remaining = 0.0
	_objective_trap_flash_remaining = 0.0
	_hunt_target = null


func _get_room_objective(encounter: int) -> int:
	match encounter:
		EncounterType.CHALLENGE:
			return RoomObjective.TIME_TRIAL
		EncounterType.HOLDOUT:
			return RoomObjective.HOLDOUT
		EncounterType.ELITE:
			return RoomObjective.ELITE_HUNT
		EncounterType.RISK_CHEST:
			return RoomObjective.BRANCH_REWARD
	return RoomObjective.CLEAR_ALL


func _configure_room_objective() -> void:
	if _current_objective in [RoomObjective.CLEAR_ALL, RoomObjective.BRANCH_REWARD]:
		return
	if platform_rects.is_empty():
		return
	var objective_surface: Rect2 = _get_objective_surface()
	if objective_surface.size.x <= 0.0:
		return
	var anchor_x: float = clampf(
		WORLD_SIZE.x * 0.5,
		objective_surface.position.x + 40.0,
		objective_surface.end.x - 40.0
	)
	_objective_anchor = Vector2(anchor_x, objective_surface.position.y - 18.0)
	if _current_objective == RoomObjective.TIME_TRIAL:
		_objective_timer_remaining = maxf(
			18.0,
			31.0 - float(maxi(_current_room_index, 0)) * 0.40 - float(_selected_difficulty) * 2.0
		)
		_configure_objective_traps(objective_surface)
	elif _current_objective == RoomObjective.HOLDOUT:
		_objective_hold_duration = 7.5 + float(_selected_difficulty) * 0.75
		_objective_radius = 92.0
		_configure_objective_traps(objective_surface)
	queue_redraw()


func _get_objective_surface() -> Rect2:
	var best_surface: Rect2 = platform_rects[0]
	var best_score: float = INF
	for surface: Rect2 in platform_rects:
		var elevated_platform_penalty: float = 0.0 if surface.size.y >= 100.0 else 420.0
		var center_distance: float = absf(surface.get_center().x - WORLD_SIZE.x * 0.5)
		var width_bonus: float = minf(surface.size.x, 280.0) * 0.10
		var score: float = center_distance + elevated_platform_penalty - width_bonus
		if score < best_score:
			best_score = score
			best_surface = surface
	return best_surface


func _configure_objective_traps(surface: Rect2) -> void:
	_objective_trap_zones.clear()
	if surface.size.x < 140.0:
		return
	var minimum_center_x: float = surface.position.x + 44.0
	var maximum_center_x: float = surface.end.x - 44.0
	var trap_offsets: Array[float] = [-0.30, 0.30]
	for offset: float in trap_offsets:
		var center_x: float = clampf(
			_objective_anchor.x + surface.size.x * offset,
			minimum_center_x,
			maximum_center_x
		)
		if absf(center_x - _objective_anchor.x) < 54.0:
			continue
		_objective_trap_zones.append(
			Rect2(center_x - 34.0, surface.position.y - 44.0, 68.0, 58.0)
		)
	_objective_trap_pulse_remaining = 1.65


func _update_room_objective(delta: float) -> void:
	if _current_objective == RoomObjective.TIME_TRIAL and not _objective_failed:
		_objective_timer_remaining = maxf(0.0, _objective_timer_remaining - delta)
		if _objective_timer_remaining <= 0.0:
			_objective_failed = true
			_set_status("限时奖励已失效——仍可清理敌人并继续前进")
			queue_redraw()
		else:
			_set_status(_get_objective_status_text())
	elif _current_objective == RoomObjective.HOLDOUT and not _objective_resolved:
		if _is_player_holding_objective():
			_objective_hold_progress = minf(
				_objective_hold_duration,
				_objective_hold_progress + delta
			)
		if _objective_hold_progress >= _objective_hold_duration:
			_objective_resolved = true
			_grant_objective_reward()
			_set_status("守点完成——清理剩余敌人即可过关")
			if _enemies.is_empty():
				call_deferred(&"_on_room_cleared")
		else:
			_set_status(_get_objective_status_text())
	if not _objective_failed and not _objective_resolved:
		_update_objective_traps(delta)
	queue_redraw()


func _is_player_holding_objective() -> bool:
	if _objective_radius <= 0.0:
		return false
	return (
		absf(player.global_position.x - _objective_anchor.x) <= _objective_radius
		and absf(player.global_position.y - _objective_anchor.y) <= 112.0
	)


func _update_objective_traps(delta: float) -> void:
	if _objective_trap_zones.is_empty() or player.is_dead():
		return
	_objective_trap_flash_remaining = maxf(0.0, _objective_trap_flash_remaining - delta)
	_objective_trap_pulse_remaining = maxf(0.0, _objective_trap_pulse_remaining - delta)
	if _objective_trap_pulse_remaining > 0.0:
		return
	_objective_trap_pulse_remaining = 2.35
	_objective_trap_flash_remaining = 0.34
	var trap_damage: int = 8 + mini(maxi(_current_room_index, 0), 8)
	var player_was_hit: bool = false
	for trap_zone: Rect2 in _objective_trap_zones:
		if trap_zone.grow(18.0).has_point(player.global_position):
			if player.receive_enemy_attack(trap_zone.get_center(), trap_damage, &"arcane_trap"):
				player_was_hit = true
	if player_was_hit:
		_trigger_camera_shake(6.0, 0.10)


func _grant_objective_reward() -> void:
	if _objective_reward_granted:
		return
	var bonus_gold: int = 0
	var bonus_shards: int = 0
	match _current_objective:
		RoomObjective.TIME_TRIAL:
			bonus_gold = 16 + maxi(_current_room_index, 0)
			bonus_shards = 2
		RoomObjective.HOLDOUT:
			bonus_gold = 12 + maxi(_current_room_index, 0)
			bonus_shards = 2
		RoomObjective.ELITE_HUNT:
			bonus_gold = 10 + maxi(_current_room_index, 0)
			bonus_shards = 1
		_:
			return
	_objective_reward_granted = true
	_gold += bonus_gold
	_run_shards += bonus_shards
	_update_economy_hud()


func _get_objective_status_text() -> String:
	match _current_objective:
		RoomObjective.TIME_TRIAL:
			if _objective_failed:
				return "限时奖励失效 · 剩余敌人 %d" % _enemies.size()
			return "限时挑战 %04.1f 秒 · 剩余敌人 %d · 避开地面陷阱" % [
				_objective_timer_remaining,
				_enemies.size(),
			]
		RoomObjective.HOLDOUT:
			var hold_ratio: float = (
				0.0
				if _objective_hold_duration <= 0.0
				else _objective_hold_progress / _objective_hold_duration
			)
			return "守点：站在青色符文范围内 %d%% · 剩余敌人 %d" % [
				roundi(hold_ratio * 100.0),
				_enemies.size(),
			]
		RoomObjective.ELITE_HUNT:
			return "精英追猎——优先击败金色标记的队长"
		RoomObjective.BRANCH_REWARD:
			return "风险宝箱——开启后击败伏兵，获得额外奖励"
	return "清理房间 · 剩余敌人 %d" % _enemies.size()


func _create_platform_colliders() -> void:
	for platform_index in range(platform_rects.size()):
		_create_static_rect(
			platform_rects[platform_index],
			"Platform_%02d" % platform_index,
			platform_index > 0
		)
	_create_static_rect(Rect2(-64.0, 0.0, 64.0, WORLD_SIZE.y), "BoundaryLeft")
	_create_static_rect(Rect2(WORLD_SIZE.x, 0.0, 64.0, WORLD_SIZE.y), "BoundaryRight")


func _create_static_rect(rect: Rect2, body_name: String, is_drop_through: bool = false) -> void:
	var body := StaticBody2D.new()
	body.name = body_name
	body.collision_layer = 1
	body.collision_mask = 2
	body.position = rect.get_center()

	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	collision.shape = shape
	collision.one_way_collision = is_drop_through
	collision.one_way_collision_margin = 8.0 if is_drop_through else 0.0
	body.add_child(collision)
	if is_drop_through:
		body.add_to_group(&"drop_through_platform")
	add_child(body)
	_platform_bodies.append(body)


func _clear_platform_colliders() -> void:
	for body in _platform_bodies:
		if is_instance_valid(body):
			body.queue_free()
	_platform_bodies.clear()
	platform_rects.clear()


func _spawn_room_enemies() -> void:
	if _current_encounter == EncounterType.SHOP or _current_encounter == EncounterType.EVENT:
		return
	if _current_encounter == EncounterType.RISK_CHEST:
		_spawn_risk_chest()
		return
	if _current_encounter == EncounterType.BOSS:
		_spawn_boss()
		return
	var base_spawn_values: Array = _current_room_data.get("enemies", []) as Array
	var spawn_candidates: Array[Dictionary] = []
	for spawn_value: Variant in base_spawn_values:
		spawn_candidates.append((spawn_value as Dictionary).duplicate(true))
	var reinforcement_count: int = _get_room_reinforcement_count(_current_room_index)
	for reinforcement_index in range(reinforcement_count):
		if platform_rects.is_empty():
			break
		var random_surface: int = _rng.randi_range(0, platform_rects.size() - 1)
		spawn_candidates.append({
			"surface": random_surface,
			"ratio": _rng.randf_range(0.22, 0.78),
			"role": (
				ENEMY_ROLE_RANGED
				if posmod(reinforcement_index + _current_room_index, 3) == 1
				else ENEMY_ROLE_MELEE
			),
		})
	var spawn_values: Array[Dictionary] = COMBAT_BUDGET_SCRIPT.build_spawn_plan(
		spawn_candidates,
		_current_combat_profile,
		_rng
	)
	for spawn_index in range(spawn_values.size()):
		var descriptor: Dictionary = spawn_values[spawn_index]
		var surface_index: int = int(descriptor.get("surface", 0))
		if surface_index < 0 or surface_index >= platform_rects.size():
			continue
		var surface: Rect2 = platform_rects[surface_index]
		var minimum_x: float = maxf(surface.position.x + 42.0, ROOM_LEFT_SAFE_MARGIN)
		var maximum_x: float = surface.end.x - 42.0
		if maximum_x <= minimum_x:
			continue
		var horizontal_ratio: float = float(descriptor.get("ratio", 0.5))
		var role: int = int(descriptor.get("role", ENEMY_ROLE_MELEE))
		var rank: int = int(descriptor.get("rank", ENEMY_RANK_NORMAL))
		var family: int = _get_enemy_family_for_spawn(_current_room_index, spawn_index)
		var archetype: int = _get_enemy_archetype_for_spawn(
			_current_room_index,
			spawn_index,
			role,
			rank,
			family
		)
		var spawn_y: float = (
			surface.position.y - RogueEnemy.NIGHT_BAT_HOVER_HEIGHT
			if family == ENEMY_FAMILY_NIGHT_BAT
			else surface.position.y - (28.0 if rank == ENEMY_RANK_ELITE else 22.0)
		)
		_spawn_enemy(
			Vector2(lerpf(minimum_x, maximum_x, horizontal_ratio), spawn_y),
			minimum_x,
			maximum_x,
			role,
			rank,
			family,
			spawn_index,
			archetype
		)


func _spawn_enemy(
	spawn_position: Vector2,
	patrol_left: float,
	patrol_right: float,
	role: int,
	rank: int = ENEMY_RANK_NORMAL,
	family: int = ENEMY_FAMILY_SLIME,
	spawn_order: int = -1,
	archetype: int = ENEMY_ARCHETYPE_STANDARD
) -> void:
	var enemy: RogueEnemy = ENEMY_SCRIPT.new() as RogueEnemy
	var variant: int = 1
	if role != ENEMY_ROLE_RANGED:
		variant = 0 if _rng.randi_range(0, 1) == 0 else 2
	if family == ENEMY_FAMILY_NIGHT_BAT:
		enemy.name = (
			"EliteNightBat_%02d" if rank == ENEMY_RANK_ELITE else "NightBat_%02d"
		) % (_enemies.size() + 1)
	elif family == ENEMY_FAMILY_GOBLIN:
		if rank == ENEMY_RANK_BOSS:
			enemy.name = "RedFangWarChief"
		elif rank == ENEMY_RANK_ELITE:
			enemy.name = "EliteRedFangBrute_%02d" % (_enemies.size() + 1)
		else:
			enemy.name = (
				"RedFangArcher_%02d"
				if role == ENEMY_ROLE_RANGED
				else "RedFangClubSoldier_%02d"
			) % (_enemies.size() + 1)
	elif rank == ENEMY_RANK_BOSS:
		enemy.name = "RedCrystalSlimeKing"
	elif rank == ENEMY_RANK_ELITE:
		enemy.name = "EliteRedCrystalSlime_%02d" % (_enemies.size() + 1)
	else:
		enemy.name = (
			"RangedRedCrystalSlime_%02d"
			if role == ENEMY_ROLE_RANGED
			else "MeleeRedCrystalSlime_%02d"
		) % (_enemies.size() + 1)
	if archetype != ENEMY_ARCHETYPE_STANDARD and family != ENEMY_FAMILY_NIGHT_BAT:
		var archetype_prefix := _get_enemy_archetype_node_prefix(archetype)
		if archetype == ENEMY_ARCHETYPE_SHIELD_GUARD and _current_room_index < 20:
			archetype_prefix = "MoonEclipseGuard"
		enemy.name = "%s_%s" % [archetype_prefix, enemy.name]
	enemy.position = spawn_position
	var combat_profile: Dictionary = _get_combat_profile()
	var behavior_profile: Dictionary = (
		combat_profile.get("behavior", {}) as Dictionary
	).duplicate(true)
	var resolved_spawn_order: int = _enemies.size() if spawn_order < 0 else spawn_order
	behavior_profile["engagement_delay"] = (
		float(behavior_profile.get("engagement_stagger", 0.0))
		* float(resolved_spawn_order)
	)
	enemy.setup(
		variant,
		_rng.randf_range(0.0, TAU),
		patrol_left,
		patrol_right,
		role,
		rank,
		_get_difficulty_health_multiplier(),
		_get_difficulty_damage_multiplier(),
		family,
		_get_difficulty_speed_multiplier(),
		_get_difficulty_aggression_multiplier(),
		behavior_profile,
		archetype
	)
	if (
		_current_objective == RoomObjective.ELITE_HUNT
		and rank == ENEMY_RANK_ELITE
		and not is_instance_valid(_hunt_target)
	):
		_hunt_target = enemy
		enemy.name = "HuntCaptain_%s" % enemy.name
	enemy.set_target(player)
	enemy.defeated.connect(_on_enemy_defeated.bind(enemy))
	enemy.projectile_requested.connect(_on_enemy_projectile_requested.bind(enemy))
	enemy.sound_requested.connect(_on_enemy_sound_requested)
	if archetype == ENEMY_ARCHETYPE_SHIELD_GUARD:
		enemy.shield_blocked.connect(_on_shield_blocked)
	if rank == ENEMY_RANK_BOSS:
		enemy.health_changed.connect(_on_boss_health_changed)
		enemy.boss_phase_changed.connect(_on_boss_phase_changed)
		_boss_enemy = enemy
	add_child(enemy)
	if _enemy_entry_lock_remaining > 0.0:
		enemy.set_physics_process(false)
	_enemies.append(enemy)
	if rank == ENEMY_RANK_BOSS:
		_hud_presenter.set_boss_visible(true)
		_on_boss_health_changed(enemy.get_current_health(), enemy.get_max_health())


func _on_shield_blocked() -> void:
	if _current_room_index < 20:
		_set_status("月蚀护卫挡住了正面攻击——绕到身后或使用上劈/下劈")


func _spawn_boss() -> void:
	if platform_rects.is_empty():
		return
	var boss_surface: Rect2 = platform_rects[0]
	for surface in platform_rects:
		if surface.size.x > boss_surface.size.x:
			boss_surface = surface
	# Bosses get a deliberate entrance position: never in the left spawn corner
	# and never within melee range of the player's room-entry point.
	var minimum_x: float = maxf(boss_surface.position.x + 110.0, ROOM_LEFT_SAFE_MARGIN + 180.0)
	var maximum_x: float = minf(boss_surface.end.x - 110.0, WORLD_SIZE.x - 105.0)
	var player_x: float = player.global_position.x
	var preferred_x: float = maxf(player_x + 300.0, minimum_x + 80.0)
	var spawn_x: float = clampf(preferred_x, minimum_x, maximum_x)
	if absf(spawn_x - player_x) < 260.0:
		var left_fallback := minf(player_x - 300.0, maximum_x)
		if left_fallback >= minimum_x:
			spawn_x = left_fallback
	var family: int = _get_primary_enemy_family_for_room(_current_room_index)
	_spawn_enemy(
		Vector2(spawn_x, boss_surface.position.y - 52.0),
		minimum_x,
		maximum_x,
		ENEMY_ROLE_MELEE,
		ENEMY_RANK_BOSS,
		family
	)
	var escort_count: int = int(_current_combat_profile.get("boss_escort_count", 0))
	if escort_count <= 0:
		return
	var escort_family: int = (
		ENEMY_FAMILY_GOBLIN if family == ENEMY_FAMILY_SLIME else ENEMY_FAMILY_SLIME
	)
	var escort_roles: Array[int] = [
		ENEMY_ROLE_MELEE,
		ENEMY_ROLE_RANGED,
		ENEMY_ROLE_MELEE,
	]
	var escort_ratios: Array[float] = [0.24, 0.86, 0.46]
	for escort_index in range(mini(escort_count, escort_roles.size())):
		var escort_rank: int = (
			ENEMY_RANK_ELITE
			if _current_room_index >= FINAL_CHAPTER_START or escort_index == 0
			else ENEMY_RANK_NORMAL
		)
		var escort_x: float = lerpf(
			minimum_x,
			maximum_x,
			escort_ratios[escort_index]
		)
		_spawn_enemy(
			Vector2(escort_x, boss_surface.position.y - 28.0),
			minimum_x,
			maximum_x,
			escort_roles[escort_index],
			escort_rank,
			escort_family,
			escort_index + 1
		)


func _clear_enemies() -> void:
	for enemy in _enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	_enemies.clear()
	_boss_enemy = null
	if _hud_presenter != null:
		_hud_presenter.set_boss_visible(false)


func _on_player_attack_hit(origin: Vector2, facing: float) -> void:
	if not _flow_state.run_active:
		return
	var damage_amount: int = player.get_attack_damage()
	for enemy: RogueEnemy in _enemies.duplicate():
		if not is_instance_valid(enemy):
			_enemies.erase(enemy)
			continue
		if enemy.receive_player_attack(
			origin,
			facing,
			damage_amount,
			player.get_attack_reach(),
			player.get_attack_type(),
			player.get_weapon_id()
		):
			player.confirm_attack_connected()
			_apply_hitstop(enemy, false)
			_spawn_hit_vfx(enemy.global_position, facing, enemy, 1.0, damage_amount)


func _on_player_skill_hit(
	origin: Vector2,
	facing: float,
	damage: int,
	reach_scale: float
) -> void:
	if not _flow_state.run_active:
		return
	for enemy: RogueEnemy in _enemies.duplicate():
		if not is_instance_valid(enemy):
			_enemies.erase(enemy)
			continue
		if enemy.receive_player_weapon_skill(
			origin,
			facing,
			damage,
			reach_scale,
			player.get_weapon_id(),
			player.get_skill_hit_index(),
			player.get_skill_hit_count()
		):
			var impact_facing := signf(enemy.global_position.x - origin.x)
			if is_zero_approx(impact_facing):
				impact_facing = facing
			_apply_hitstop(enemy, true)
			_spawn_hit_vfx(
				enemy.global_position,
				impact_facing,
				enemy,
				player.get_skill_impact_scale(),
				damage
			)


func _on_enemy_defeated(enemy: RogueEnemy) -> void:
	if not _enemies.has(enemy):
		return
	if is_instance_valid(_soundscape):
		_soundscape.play_enemy_defeat(
			enemy.is_boss(),
			enemy.get_enemy_family() == RogueEnemy.EnemyFamily.SLIME
		)
	_spawn_defeat_vfx(enemy.global_position, enemy)
	_gold += enemy.get_gold_reward()
	_run_shards += enemy.get_essence_reward()
	if _current_objective == RoomObjective.ELITE_HUNT and enemy == _hunt_target:
		_objective_resolved = true
		_grant_objective_reward()
		_set_status("追猎精英已击败——清理剩余护卫")
		queue_redraw()
	if enemy.is_boss():
		if _telemetry != null:
			_telemetry.record_boss_defeat()
		_hud_presenter.set_boss_visible(false)
		_boss_enemy = null
	_enemies.erase(enemy)
	_update_economy_hud()
	_update_controls()
	if _enemies.is_empty():
		call_deferred(&"_on_room_cleared")


func _spawn_hit_vfx(
	hit_position: Vector2,
	facing: float,
	enemy: RogueEnemy,
	scale_multiplier: float = 1.0,
	damage_amount: int = 1
) -> void:
	var rank_scale: float = 1.0
	if enemy.is_boss():
		rank_scale = 1.50
	elif enemy.is_elite():
		rank_scale = 1.22
	var effect: Node2D = COMBAT_VFX_SCRIPT.new() as Node2D
	add_child(effect)
	effect.global_position = hit_position + Vector2(0.0, -12.0)
	effect.z_index = 8
	effect.call(&"play_enemy_hit", enemy, facing, scale_multiplier)
	if is_instance_valid(_soundscape):
		_soundscape.play_impact(
			enemy.get_enemy_family() == RogueEnemy.EnemyFamily.SLIME,
			enemy.is_boss(),
			enemy.is_night_bat()
		)
	if bool(_settings.call(&"get_damage_numbers_enabled")):
		_spawn_damage_number(hit_position, damage_amount, scale_multiplier, rank_scale)
	_trigger_camera_shake(8.0 * rank_scale)


func _spawn_damage_number(
	hit_position: Vector2,
	damage_amount: int,
	scale_multiplier: float,
	rank_scale: float
) -> void:
	var number: Node2D = DAMAGE_NUMBER_SCRIPT.new() as Node2D
	var is_skill_hit: bool = scale_multiplier > 1.05
	var color_blind_enabled: bool = bool(_settings.call(&"get_color_blind_enabled"))
	var accent := DamageNumber.hit_color(is_skill_hit, color_blind_enabled)
	number.call(&"setup", damage_amount, accent, hit_position.x * 0.017 + rank_scale)
	add_child(number)
	number.global_position = hit_position + Vector2(0.0, -32.0)


func _spawn_defeat_vfx(defeat_position: Vector2, enemy: RogueEnemy) -> void:
	var scale_multiplier: float = 1.0
	var color_blind_enabled: bool = bool(_settings.call(&"get_color_blind_enabled"))
	var accent := Color("#f28e2b") if color_blind_enabled else Color("#ff364c")
	if enemy.is_boss():
		scale_multiplier = 1.85
		accent = Color("#ffb347") if color_blind_enabled else Color("#ff694f")
	elif enemy.is_elite():
		scale_multiplier = 1.32
		accent = Color("#d896ff")
	elif enemy.is_ranged_enemy():
		accent = Color("#69d9ff")
	var effect: Node2D = COMBAT_VFX_SCRIPT.new() as Node2D
	add_child(effect)
	effect.global_position = defeat_position + Vector2(0.0, -14.0)
	effect.z_index = 8
	effect.call(&"play_defeat", accent, scale_multiplier)
	_trigger_camera_shake(11.0 * scale_multiplier, 0.13)


func _spawn_room_entry_beam() -> void:
	var beam: Node2D = ROOM_ENTRY_BEAM_SCRIPT.new() as Node2D
	add_child(beam)
	beam.global_position = player.global_position + Vector2(0.0, -8.0)
	beam.z_index = 12
	beam.call(&"play", 1.0, _settings != null and _settings.get_reduced_effects_enabled())


func _on_room_cleared() -> void:
	if (
		not _flow_state.run_active
		or _flow_state.choosing_upgrade
		or _flow_state.run_complete
		or not _enemies.is_empty()
	):
		return
	if _current_objective == RoomObjective.HOLDOUT and not _objective_resolved:
		_set_status(_get_objective_status_text())
		return
	var resolved_risk_ambush: bool = _flow_state.risk_ambush_active
	_set_run_phase(RunFlowState.Phase.ROOM_LOADING)
	_clear_projectiles()
	if _current_encounter == EncounterType.TREASURE and not _flow_state.awaiting_chest:
		_spawn_reward_chest()
		return
	if _current_encounter == EncounterType.RISK_CHEST and resolved_risk_ambush:
		_gold += _pending_risk_gold
		var restored_health: int = player.heal(_pending_risk_heal)
		if is_instance_valid(_chest):
			_chest.set_resolved_reward(_pending_risk_gold, restored_health)
		_present_reward_feedback(
			&"risk_reward",
			"风险报酬 · 结算完成",
			"伏兵已肃清",
			"金币 +%d  ·  生命恢复 %d" % [_pending_risk_gold, restored_health],
			UI.ACCENT_SEAL
		)
		_set_status("风险挑战完成：金币 +%d，生命恢复 %d" % [
			_pending_risk_gold,
			restored_health,
		])
		_pending_risk_gold = 0
		_pending_risk_heal = 0
		_update_economy_hud()
	if _current_objective == RoomObjective.TIME_TRIAL and not _objective_failed:
		_grant_objective_reward()
	player.set_input_enabled(false)
	if _current_room_index >= _room_sequence.size() - 1:
		_complete_run()
	else:
		_begin_room_exit()


func _begin_room_exit() -> void:
	if _current_room_index >= _room_sequence.size() - 1:
		_complete_run()
		return
	if _flow_state.awaiting_exit:
		return
	_clear_room_exit_portal()
	var exit_surface: Rect2 = (
		platform_rects[0]
		if not platform_rects.is_empty()
		else Rect2(900.0, 640.0, 220.0, 48.0)
	)
	var best_score: float = 100000.0
	for surface in platform_rects:
		var score: float = (
			absf(surface.get_center().x - 960.0)
			+ absf(surface.position.y - 590.0) * 0.28
		)
		if score < best_score:
			best_score = score
			exit_surface = surface
	var exit_x: float = clampf(exit_surface.get_center().x, 120.0, WORLD_SIZE.x - 120.0)
	_room_exit_portal = ROOM_EXIT_PORTAL_SCRIPT.new() as RoomExitPortal
	_room_exit_portal.name = "RoomExitPortal"
	_room_exit_portal.position = Vector2(exit_x, exit_surface.position.y - 24.0)
	_room_exit_portal.z_index = 3
	_room_exit_portal.setup("%s 进入下一房" % _get_action_prompt(&"interact"))
	add_child(_room_exit_portal)
	_room_exit_portal.set_opener_position(player.global_position)
	_set_run_phase(RunFlowState.Phase.EXIT_PORTAL)
	player.set_input_enabled(true)
	_set_status("清房完成——走近光柱，按 %s 进入下一房" % _get_action_prompt(&"interact"))
	_update_controls()
	_persist_continue_snapshot()


func _activate_room_exit() -> bool:
	if (
		not _flow_state.awaiting_exit or _is_game_paused
		or _settings_overlay.visible or not is_instance_valid(_room_exit_portal)
		or not _room_exit_portal.is_in_range(player.global_position)
	):
		return false
	_set_run_phase(RunFlowState.Phase.ROOM_LOADING)
	player.set_input_enabled(false)
	if is_instance_valid(_room_exit_portal):
		_room_exit_portal.play_activation()
	if is_instance_valid(_soundscape):
		_soundscape.play_portal()
	_set_status("穿过月蚀之门——准备选择强化")
	var expected_generation: int = _run_generation
	get_tree().create_timer(0.22).timeout.connect(_finish_room_exit.bind(expected_generation))
	return true


func _finish_room_exit(expected_generation: int) -> void:
	if expected_generation != _run_generation or _flow_state.phase != RunFlowState.Phase.ROOM_LOADING:
		return
	_clear_room_exit_portal()
	_show_upgrade_choice()


func _show_upgrade_choice() -> void:
	_upgrade_choices = _pick_upgrade_choices()
	if _upgrade_choices.size() < 3:
		push_error("Upgrade pool did not provide three choices")
		return
	if _telemetry != null:
		_telemetry.record_upgrade_offers(_upgrade_choices, player.get_weapon_id())
	_set_run_phase(RunFlowState.Phase.UPGRADE)
	_configure_reward_layer(RewardLayerMode.RELIC)
	_upgrade_overlay.visible = true
	_upgrade_title.text = "房间已清理——选择一项强化"
	_refresh_choice_overlay_prompts()
	_play_upgrade_overlay_intro()
	_ensure_context_focus()
	_update_controls()
	_persist_continue_snapshot()


func _show_shop() -> void:
	_set_run_phase(RunFlowState.Phase.SHOP)
	_upgrade_choices = UPGRADE_SERVICE_SCRIPT.create_shop_offers(
		player.get_weapon_id(),
		player.get_run_upgrade_counts(),
		_rng
	)
	if _telemetry != null:
		_telemetry.record_upgrade_offers(_upgrade_choices, player.get_weapon_id())
	_configure_reward_layer(RewardLayerMode.SHOP)
	_upgrade_overlay.visible = true
	_upgrade_title.text = "星尘旅商——购买一项强化"
	_refresh_choice_overlay_prompts()
	_play_upgrade_overlay_intro()
	_ensure_context_focus()
	_set_status("旅商已抵达——当前拥有 %d 金币" % _gold)
	_update_controls()
	_persist_continue_snapshot()


func _show_event_choice() -> void:
	_set_run_phase(RunFlowState.Phase.EVENT)
	_upgrade_choices = EVENT_CATALOG_SCRIPT.create_choices(_chapter_index())
	_configure_reward_layer(RewardLayerMode.EVENT)
	_upgrade_overlay.visible = true
	_upgrade_title.text = "月蚀奇遇——每项回应都有代价"
	_refresh_choice_overlay_prompts()
	_play_upgrade_overlay_intro()
	_ensure_context_focus()
	_set_status("发现月蚀遗迹——选择一种回应，每项都有代价")
	_update_controls()
	_persist_continue_snapshot()


func _refresh_choice_overlay_prompts() -> void:
	if (
		not is_instance_valid(_upgrade_overlay)
		or not _upgrade_overlay.visible
		or not is_instance_valid(_upgrade_hint)
	):
		return
	if _flow_state.run_complete:
		_victory_restart_button.text = "重试结算" if _settlement_retry_required else "再来一局"
		_victory_title_button.text = "返回标题"
		_upgrade_hint.text = (
			"方向键选择 · %s 确认 · %s 返回标题"
			% (["A", "B"] if _using_controller_input else ["Enter", "Esc"])
		)
		if _settlement_retry_required:
			_upgrade_hint.text = "选择重试结算，或按 %s" % _get_action_prompt(&"interact")
		return
	if not _flow_state.choosing_upgrade or _upgrade_choices.size() < _upgrade_buttons.size():
		return

	var shortcut_labels: Array[String] = []
	for choice_index in range(_upgrade_buttons.size()):
		shortcut_labels.append(
			CHOICE_CONTROLLER_LABELS[choice_index]
			if _using_controller_input
			else str(choice_index + 1)
		)
	if _flow_state.shopping:
		_reward_view.set_shop_exit_prompt(_get_action_prompt(&"interact"))
	elif _using_controller_input:
		_upgrade_hint.text = ("代价预览 · " if _flow_state.event_active else "") + "X / Y / B 直接选牌 · 方向键切换 · A 确认"
	elif _flow_state.event_active:
		_upgrade_hint.text = "代价预览 · 生命恢复不超过上限 · 点击卡片或按 1 / 2 / 3"
	else:
		_upgrade_hint.text = "点击卡片，或按数字键 1 / 2 / 3"
	for choice_index in range(_upgrade_buttons.size()):
		var button: Button = _upgrade_buttons[choice_index]
		var choice: Dictionary = _upgrade_choices[choice_index]
		var shortcut: String = shortcut_labels[choice_index]
		var rarity_name: String = String(choice.get("rarity_name", "普通"))
		var card_name: String = String(choice.get("name", "强化"))
		var description: String = String(choice.get("description", ""))
		var required_weapon: StringName = choice.get("weapon", &"")
		var scope: String = "通用" if required_weapon.is_empty() else WeaponCatalog.get_weapon_name(required_weapon) + "专属"
		var footer_text: String = "%s · %d/%d 层" % [scope, choice.get("current_stacks", 0), choice.get("max_stacks", 1)]
		var cost_label: Label = button.get_node("CardCost") as Label
		cost_label.text = ""
		button.visible = true
		if _flow_state.shopping:
			var cost: int = int(choice.get("cost", 0))
			button.disabled = _gold < cost
			footer_text = "%d 金币" % cost
			cost_label.text = "金币不足" if button.disabled else "购买后立即生效"
		elif _flow_state.event_active:
			button.disabled = false
			rarity_name = "事件"
			footer_text = ""
			var missing_health := player.get_max_health() - player.get_current_health()
			match StringName(choice.get("effect", &"")):
				&"rest":
					description = "收益 · 恢复 %d 生命" % mini(missing_health, int(choice.get("heal", 0)))
					cost_label.text = "代价 · %d 金币" % mini(_gold, absi(int(choice.get("gold", 0))))
				&"gold":
					description = "收益 · 金币 +%d" % int(choice.get("amount", 0))
					cost_label.text = "代价 · 受到 %d 点伤害" % int(choice.get("damage", 0))
				&"shards":
					description = "收益 · 星屑 +%d\n恢复 %d 生命" % [choice.get("amount", 0), mini(missing_health, int(choice.get("heal", 0)))]
					cost_label.text = "代价 · 本局最大生命 %d" % int(choice.get("max_health", 0))
		else:
			button.disabled = false
		_set_upgrade_card_content(
			button,
			shortcut,
			rarity_name,
			card_name,
			description,
			footer_text
		)
		_style_upgrade_card(button, choice)
	if _flow_state.shopping:
		var purchase_hint := "方向键切换 · A 确认" if _using_controller_input else "点击商品或按 1 / 2 / 3 购买"
		if not _upgrade_buttons.any(func(button: Button) -> bool: return not button.disabled):
			purchase_hint = "当前商品均无法购买"
		_upgrade_hint.text = "金币 %d · %s" % [_gold, purchase_hint]


func _pick_upgrade_choices() -> Array[Dictionary]:
	return UPGRADE_SERVICE_SCRIPT.pick_choices(
		player.get_weapon_id(),
		player.get_run_upgrade_counts(),
		_rng
	)


func _on_upgrade_button_pressed(choice_index: int) -> void:
	choose_upgrade(choice_index)


func choose_upgrade(choice_index: int) -> bool:
	if (
		_is_game_paused
		or not _flow_state.choosing_upgrade
		or choice_index < 0
		or choice_index >= _upgrade_choices.size()
	):
		return false
	if _flow_state.event_active:
		if is_instance_valid(_soundscape):
			_soundscape.play_ui()
		return _resolve_event_choice(choice_index)
	var choice: Dictionary = _upgrade_choices[choice_index]
	var was_shopping: bool = _flow_state.shopping
	if was_shopping:
		var cost: int = int(choice.get("cost", 0))
		if _gold < cost:
			if is_instance_valid(_soundscape):
				_soundscape.play_ui_deny()
			_set_status("金币不足：需要 %d，当前 %d" % [cost, _gold])
			return false
		_gold -= cost
	if is_instance_valid(_soundscape):
		_soundscape.play_ui()
	var upgrade_id: StringName = choice.get("id", &"")
	if not player.apply_run_upgrade(upgrade_id):
		return false
	_refresh_build_overview()
	if _telemetry != null:
		_telemetry.record_upgrade_choice(upgrade_id, player.get_weapon_id())
	_last_upgrade_name = String(choice.get("name", "强化"))
	_present_reward_feedback(
		&"shop" if was_shopping else &"relic",
		"购入完成" if was_shopping else "遗物共鸣",
		"已购入「%s」" % _last_upgrade_name if was_shopping else "已获得「%s」" % _last_upgrade_name,
		String(choice.get("description", "强化已写入本局构筑")),
		UI.ACCENT_GOLD if was_shopping else _get_reward_layer_accent()
	)
	_set_run_phase(RunFlowState.Phase.ROOM_LOADING)
	_upgrade_choices.clear()
	_hide_upgrade_overlay()
	_update_economy_hud()
	_advance_to_next_room()
	return true


func _resolve_event_choice(choice_index: int) -> bool:
	if not _flow_state.event_active or choice_index < 0 or choice_index >= _upgrade_choices.size():
		return false
	var choice: Dictionary = _upgrade_choices[choice_index]
	var amount: int = int(choice.get("amount", 0))
	var effect: StringName = choice.get("effect", &"")
	var gold_before: int = _gold
	var shards_before: int = _run_shards
	var health_before: int = player.get_current_health()
	var max_health_before: int = player.get_max_health()
	var requested_heal: int = 0
	var requested_damage: int = 0
	var requested_gold_delta: int = 0
	match effect:
		&"rest", &"heal":
			requested_heal = int(choice.get("heal", amount))
			requested_gold_delta = int(choice.get("gold", 0))
			player.heal(requested_heal)
			_gold = maxi(0, _gold + requested_gold_delta)
			player.apply_max_health_delta(int(choice.get("max_health", 0)))
		&"gold":
			requested_gold_delta = amount
			requested_damage = int(choice.get("damage", 0))
			_gold += amount
			player.apply_event_cost(requested_damage)
		&"shards":
			requested_heal = int(choice.get("heal", 12))
			_run_shards += amount
			player.heal(requested_heal)
			player.apply_max_health_delta(int(choice.get("max_health", 0)))
		_:
			return false
	var next_kind := String(choice.get("next_encounter", ""))
	if next_kind == "elite":
		_pending_encounter_override = EncounterType.ELITE
	var resolution_detail: String = _format_event_resolution_detail(
		effect,
		_gold - gold_before,
		_run_shards - shards_before,
		player.get_current_health() - health_before,
		player.get_max_health() - max_health_before,
		requested_heal,
		requested_damage,
		requested_gold_delta
	)
	if next_kind == "elite":
		if resolution_detail.is_empty():
			resolution_detail = "下一房必出精英"
		else:
			resolution_detail += "；下一房必出精英"
	_last_upgrade_name = String(choice.get("name", "奇遇"))
	_present_reward_feedback(
		&"event",
		"奇遇已铭记",
		"已回应「%s」" % _last_upgrade_name,
		resolution_detail,
		UI.ACCENT_OMEN
	)
	_set_run_phase(RunFlowState.Phase.ROOM_LOADING)
	_upgrade_choices.clear()
	_hide_upgrade_overlay()
	_update_economy_hud()
	_advance_to_next_room()
	return true


func _format_event_resolution_detail(
	effect: StringName,
	gold_delta: int,
	shard_delta: int,
	health_delta: int,
	max_health_delta: int,
	requested_heal: int,
	requested_damage: int,
	requested_gold_delta: int
) -> String:
	var details := PackedStringArray()
	match effect:
		&"rest", &"heal":
			if health_delta > 0:
				details.append("生命恢复 %d" % health_delta)
			elif requested_heal > 0:
				details.append("生命已满")
		&"gold":
			if health_delta < 0:
				details.append("生命 -%d" % absi(health_delta))
			elif requested_damage > 0:
				details.append("生命未扣除（最低保留 1）")
		&"shards":
			var shard_text: String = _format_signed_event_delta("星屑", shard_delta)
			if not shard_text.is_empty():
				details.append(shard_text)
			if health_delta > 0:
				details.append("当前生命 +%d" % health_delta)
			elif health_delta < 0:
				details.append("当前生命 -%d" % absi(health_delta))
			elif requested_heal > 0:
				details.append("当前生命不变")
	var gold_text: String = _format_signed_event_delta("金币", gold_delta)
	if not gold_text.is_empty():
		details.append(gold_text)
	elif requested_gold_delta < 0:
		details.append("金币未扣除（余额为 0）")
	var max_health_text: String = _format_signed_event_delta("最大生命", max_health_delta)
	if not max_health_text.is_empty():
		details.append(max_health_text)
	if details.is_empty():
		return "结果已结算，当前数值未发生变化"
	return " · ".join(details)


func _format_signed_event_delta(label_text: String, delta: int) -> String:
	if delta > 0:
		return "%s +%d" % [label_text, delta]
	if delta < 0:
		return "%s -%d" % [label_text, absi(delta)]
	return ""


func _leave_shop() -> void:
	if _is_game_paused or not _flow_state.shopping:
		return
	_last_upgrade_name = "未购物"
	_present_reward_feedback(
		&"shop_exit",
		"暂别旅商",
		"暂别星尘旅商",
		"未进行交易，金币已保留",
		UI.TEXT_SECONDARY,
		0.46
	)
	_set_run_phase(RunFlowState.Phase.ROOM_LOADING)
	_upgrade_choices.clear()
	_hide_upgrade_overlay()
	_advance_to_next_room()


func _present_reward_feedback(
	kind: StringName,
	kicker_text: String,
	title_text: String,
	detail_text: String,
	accent_color: Color,
	hold_seconds: float = 0.72
) -> void:
	if not is_instance_valid(_reward_feedback):
		return
	_reward_feedback.present(
		kind,
		kicker_text,
		title_text,
		detail_text,
		accent_color,
		hold_seconds
	)


func _start_chapter2_journey() -> void:
	if _campaign_transitioning:
		return
	var data := CHAPTER2_STORE.from_player(player, _gold)
	data.campaign = {"seed": _run_seed, "difficulty": _selected_difficulty, "lives": _lives_remaining, "run_shards": _run_shards, "run_number": _run_number}
	var error: Error = _continue_store.save_snapshot(data)
	if error != OK:
		_chapter_transition_pending = true
		player.set_input_enabled(true)
		_set_status("章节过渡保存失败，按交互键重试：%d" % error)
		return
	_chapter_transition_pending = false
	_campaign_transitioning = true
	_clear_projectiles()
	player.set_input_enabled(false)
	get_tree().set_meta(&"campaign_runtime", {"telemetry": _telemetry, "progression": _progression, "save_enabled": save_enabled})
	if not _launch_chapter2_scene(_continue_store):
		get_tree().remove_meta(&"campaign_runtime")
		_campaign_transitioning = false
		_chapter_transition_pending = true
		player.set_input_enabled(true)
		_set_status("第二章载入失败，按交互键重试")
		return
	if _telemetry != null:
		_telemetry.complete_room(&"chapter_complete")

func _complete_run() -> void:
	# Room 20 ends a chapter, not the run. Settlement belongs to room 40.
	_start_chapter2_journey()

func _open_chapter2_direct(room_number: int = 21) -> void:
	if not _entry_flow_active:
		return
	if _settlement_pending():
		_entry_subtitle.text = "上次星屑尚未写入，按交互键重试"
		return
	var store := CHAPTER2_STORE.new("", false)
	var data := CHAPTER2_STORE.from_player(player, 10)
	data.room_index = room_number - 21
	data.weapon_id = str(_progression.get_selected_weapon())
	data.health = 100
	data.max_health = 100
	data.upgrade_counts = {}
	if store.save_snapshot(data) != OK or not _launch_chapter2_scene(store):
		_entry_subtitle.text = "第二章测试载入失败"

func _place_chapter2_room_picker() -> void:
	var popup := _chapter2_room_picker.get_popup()
	var anchor := _chapter2_room_picker.get_global_transform_with_canvas() * Vector2(_chapter2_room_picker.size.x, 0.0)
	popup.position = Vector2i(maxi(0, int(anchor.x) - popup.size.x), maxi(0, int(anchor.y) - popup.size.y - 8))

func _launch_chapter2_scene(store: RunContinueStore) -> bool:
	var tree := get_tree()
	tree.set_meta(&"chapter2_entry", {"store": store, "title_path": continue_save_path, "persistent": save_enabled and store == _continue_store})
	if tree.change_scene_to_file("res://scenes/Chapter2Journey.tscn") == OK:
		return true
	tree.remove_meta(&"chapter2_entry")
	return false

func _continue_matches_telemetry() -> bool:
	if get_tree().has_meta(&"campaign_result"):
		return true
	if _continue_store == null or not _continue_store.has_snapshot():
		return false
	var saved: Dictionary = _continue_store.get_snapshot()
	return (_continue_store.can_resume() or not _snapshot_outcome(saved).is_empty()) and _telemetry.tracks_seed(_snapshot_seed(saved))

func _restore_campaign_result() -> void:
	var result: Dictionary = get_tree().get_meta(&"campaign_result")
	get_tree().remove_meta(&"campaign_result")
	var data: Dictionary = result.data
	var campaign: Dictionary = data.campaign
	_settlement_ticket = _snapshot_settlement_id(data, "victory" if result.victory else "defeat")
	_progression = result.runtime.progression
	_telemetry = result.runtime.telemetry
	_selected_difficulty = int(campaign.difficulty)
	_lives_remaining = int(campaign.lives)
	_run_seed = int(campaign.seed)
	_run_number = int(campaign.run_number)
	_run_shards = int(campaign.run_shards)
	_gold = int(data.gold)
	_current_room_index = 20 + int(data.room_index)
	_current_room_data = {"title": "余烬铸庭", "id": &"forge_campaign"}
	_entry_flow_active = false
	_entry_overlay.hide()
	_set_entry_gameplay_suspended(false)
	player.configure_weapon(StringName(str(data.weapon_id)))
	var counts := {}
	for key in data.upgrade_counts:
		counts[StringName(str(key))] = int(data.upgrade_counts[key])
	player.restore_run_progression(counts, maxi(1, int(data.health)))
	player.apply_max_health_delta(int(data.max_health) - player.get_max_health())
	player.set_current_health(maxi(1, int(data.health)))
	player.set_physics_process(false)
	_set_run_phase(RunFlowState.Phase.COMBAT)
	if bool(result.victory):
		_finish_campaign_run()
	else:
		player._die(Vector2.ZERO, StringName(str(result.cause)))

func _finish_campaign_run() -> void:
	if _flow_state.run_complete:
		return
	_set_run_phase(RunFlowState.Phase.COMPLETE)
	_clear_projectiles()
	player.set_input_enabled(false)
	if is_instance_valid(_reward_feedback):
		_reward_feedback.hide_feedback()
	var earned_shards: int = _run_shards + 8
	var unlock_summary: String = _bank_run_progress(true)
	_configure_reward_layer(RewardLayerMode.VICTORY)
	_upgrade_overlay.visible = true
	_upgrade_title.text = "月蚀回廊 · 全程通关"
	_refresh_choice_overlay_prompts()
	for button in _upgrade_buttons:
		button.visible = false
	_configure_victory_summary(earned_shards, unlock_summary)
	_play_upgrade_overlay_intro()
	_ensure_context_focus()
	_clear_continue_snapshot()
	if _settlement_retry_required:
		_set_status("胜利画面已保留，但星屑写入失败。按交互键重试")
	else:
		_set_status(
			"胜利——首领已击败，本局星屑已结算%s"
			% _format_unlock_suffix(unlock_summary)
		)
	_update_economy_hud()
	_update_controls()
	_update_room_label()


func _hide_upgrade_overlay() -> void:
	_reward_focus_before_pause = null
	if is_instance_valid(_reward_view):
		_reward_view._hide_upgrade_overlay()
	for button in _upgrade_buttons:
		button.disabled = true
	if is_instance_valid(_victory_restart_button):
		_victory_restart_button.disabled = true
		_victory_restart_button.visible = false
	if is_instance_valid(_victory_title_button):
		_victory_title_button.disabled = true
		_victory_title_button.visible = false


func _spawn_reward_chest() -> void:
	_clear_chest()
	if platform_rects.is_empty():
		_begin_room_exit()
		return
	var chest_surface: Rect2 = platform_rects[0]
	for surface in platform_rects:
		if surface.position.x <= 640.0 and surface.end.x >= 640.0:
			chest_surface = surface
			break
	var chest_x: float = clampf(640.0, chest_surface.position.x + 42.0, chest_surface.end.x - 42.0)
	_chest = CHEST_SCRIPT.new() as RewardChest
	_chest.name = "RewardChest"
	_chest.position = Vector2(chest_x, chest_surface.position.y - 27.0)
	_chest.setup(
		24,
		24,
		_get_action_prompt(&"interact")
	)
	_chest.opened.connect(_on_chest_opened)
	add_child(_chest)
	_set_run_phase(RunFlowState.Phase.CHEST)
	player.set_input_enabled(true)
	_set_status("宝藏已出现——跟随宝箱上方提示")
	_update_controls()


func _spawn_risk_chest() -> void:
	_clear_chest()
	if platform_rects.is_empty():
		_begin_room_exit()
		return
	var chest_surface: Rect2 = platform_rects[0]
	for surface in platform_rects:
		if surface.position.x <= 640.0 and surface.end.x >= 640.0:
			chest_surface = surface
			break
	var chest_x: float = clampf(640.0, chest_surface.position.x + 42.0, chest_surface.end.x - 42.0)
	_chest = CHEST_SCRIPT.new() as RewardChest
	_chest.name = "RiskChest"
	_chest.position = Vector2(chest_x, chest_surface.position.y - 27.0)
	_chest.setup(
		42,
		28,
		_get_action_prompt(&"interact"),
		true
	)
	_chest.opened.connect(_on_chest_opened)
	add_child(_chest)
	_set_run_phase(RunFlowState.Phase.CHEST)
	player.set_input_enabled(true)
	_update_controls()


func _open_current_chest() -> bool:
	if not _flow_state.awaiting_chest or not is_instance_valid(_chest):
		return false
	return _chest.try_open(player.global_position)


func open_current_chest_for_test() -> bool:
	if not _flow_state.awaiting_chest or not is_instance_valid(_chest):
		return false
	return _chest.force_open()


func _on_chest_opened(gold_reward: int, heal_reward: int) -> void:
	if not _flow_state.awaiting_chest:
		return
	if is_instance_valid(_soundscape):
		_soundscape.play_chest()
	if _current_encounter == EncounterType.RISK_CHEST:
		_pending_risk_gold = gold_reward
		_pending_risk_heal = heal_reward
		if is_instance_valid(_reward_feedback):
			_reward_feedback.hide_feedback()
		_set_run_phase(RunFlowState.Phase.RISK_AMBUSH)
		player.set_input_enabled(true)
		_spawn_risk_ambush()
		_set_status("伏兵来袭——肃清后领取报酬")
		_update_controls()
		return
	_gold += gold_reward
	_set_run_phase(RunFlowState.Phase.ROOM_LOADING)
	var restored_health: int = player.heal(heal_reward)
	if is_instance_valid(_chest):
		_chest.set_resolved_reward(gold_reward, restored_health)
	_present_reward_feedback(
		&"chest",
		"月匣开启",
		"月匣开启",
		"金币 +%d  ·  生命恢复 %d" % [gold_reward, restored_health],
		UI.ACCENT_MOON
	)
	player.set_input_enabled(false)
	_set_status("宝箱：金币 +%d，生命恢复 %d" % [gold_reward, restored_health])
	_update_economy_hud()
	call_deferred(&"_begin_room_exit")


func _spawn_risk_ambush() -> void:
	if platform_rects.is_empty():
		call_deferred(&"_on_room_cleared")
		return
	var ambush_count: int = int(_current_combat_profile.get("risk_ambush_count", 4))
	var elite_slots: int = int(_current_combat_profile.get("elite_slots", 1))
	for ambush_index in range(ambush_count):
		var surface_index: int = posmod(ambush_index * 2 + _current_room_index, platform_rects.size())
		var surface: Rect2 = platform_rects[surface_index]
		var minimum_x: float = surface.position.x + 42.0
		var maximum_x: float = surface.end.x - 42.0
		if maximum_x <= minimum_x:
			continue
		var role: int = ENEMY_ROLE_RANGED if ambush_index % 3 == 2 else ENEMY_ROLE_MELEE
		var rank: int = ENEMY_RANK_ELITE if ambush_index < elite_slots else ENEMY_RANK_NORMAL
		var family: int = _get_enemy_family_for_spawn(_current_room_index, ambush_index)
		var ratio: float = 0.22 + float(posmod(ambush_index * 37, 57)) / 100.0
		var spawn_y: float = (
			surface.position.y - RogueEnemy.NIGHT_BAT_HOVER_HEIGHT
			if family == ENEMY_FAMILY_NIGHT_BAT
			else surface.position.y - (28.0 if rank == ENEMY_RANK_ELITE else 22.0)
		)
		_spawn_enemy(
			Vector2(lerpf(minimum_x, maximum_x, ratio), spawn_y),
			minimum_x,
			maximum_x,
			role,
			rank,
			family,
			ambush_index
		)
	if _enemies.is_empty():
		call_deferred(&"_on_room_cleared")


func _clear_chest() -> void:
	if is_instance_valid(_chest):
		_chest.queue_free()
	_chest = null


func _clear_room_exit_portal() -> void:
	if is_instance_valid(_room_exit_portal):
		_room_exit_portal.queue_free()
	_room_exit_portal = null


func _on_enemy_projectile_requested(
	origin: Vector2,
	projectile_velocity: Vector2,
	damage: int,
	projectile_style: int,
	source_enemy: RogueEnemy = null
) -> void:
	if not _flow_state.run_active:
		return
	var projectile: Area2D = ENEMY_PROJECTILE_SCRIPT.new() as Area2D
	add_child(projectile)
	projectile.global_position = origin
	var damage_cause: StringName = &"enemy_projectile"
	if is_instance_valid(source_enemy):
		if source_enemy.is_boss():
			damage_cause = &"boss_volley"
		elif source_enemy.get_enemy_family() == RogueEnemy.EnemyFamily.GOBLIN:
			damage_cause = &"goblin_arrow"
		else:
			damage_cause = &"slime_projectile"
	projectile.call(
		&"setup",
		projectile_velocity,
		damage,
		player,
		projectile_style,
		damage_cause
	)
	projectile.connect(&"removed", _on_projectile_removed)
	_projectiles.append(projectile)


func _on_projectile_removed(projectile: Area2D) -> void:
	_projectiles.erase(projectile)


func _clear_projectiles() -> void:
	for projectile in _projectiles:
		if is_instance_valid(projectile):
			projectile.queue_free()
	_projectiles.clear()


func _on_player_health_changed(current_health: int, maximum_health: int) -> void:
	if _hud_presenter != null:
		_hud_presenter.update_health(current_health, maximum_health, player.get_reduced_effects_enabled())


func _on_player_damage_received(amount: int, cause: StringName) -> void:
	if _telemetry != null:
		_telemetry.record_damage(amount, cause)


func _update_lives_hud() -> void:
	if _hud_presenter != null:
		_hud_presenter.update_lives(
			_lives_remaining,
			MAX_RUN_LIVES,
			get_selected_difficulty_name()
		)


func _set_status(message: String) -> void:
	if _hud_presenter != null:
		_hud_presenter.set_status(message)


func _on_boss_health_changed(current_health: int, maximum_health: int) -> void:
	var boss_name: String = "赤晶史莱姆王"
	if is_instance_valid(_boss_enemy) and _boss_enemy.get_enemy_family() == ENEMY_FAMILY_GOBLIN:
		boss_name = "赤牙战争酋长"
	var boss_role := _get_boss_role(_current_room_index)
	if not boss_role.is_empty():
		boss_name = "%s·%s" % [boss_role, boss_name]
	var boss_phase: int = _boss_enemy.get_boss_phase() if is_instance_valid(_boss_enemy) else 1
	if _hud_presenter != null:
		_hud_presenter.update_boss(current_health, maximum_health, boss_name, boss_phase)


func _get_boss_role(room_index: int) -> String:
	if room_index < 0:
		return ""
	match posmod(room_index, 20):
		4: return "守门人"
		9: return "精英首领"
		14: return "压迫首领"
		19: return "最终首领"
		_: return ""


func _on_boss_phase_changed(phase: int) -> void:
	var phase_name: String = "狂暴阶段" if phase >= 3 else "强化阶段"
	_set_status("首领进入%s——观察地面与瞄准预警" % phase_name)
	_trigger_camera_shake(13.0 if phase >= 3 else 9.0, 0.18)


func _on_player_died() -> void:
	# Entry screens have no gameplay floor. Keep an accidental physics update from
	# turning the title or difficulty screen into a real run death.
	if _entry_flow_active or _flow_state.phase == RunFlowState.Phase.IDLE:
		return
	if _flow_state.death_restart_pending:
		return
	if is_instance_valid(_reward_feedback):
		_reward_feedback.hide_feedback()
	_set_run_phase(RunFlowState.Phase.DEATH_RESTART)
	_lives_remaining = maxi(0, _lives_remaining - 1)
	player.set_input_enabled(false)
	_clear_chest()
	_clear_room_exit_portal()
	_clear_projectiles()
	_hide_upgrade_overlay()
	if is_instance_valid(_tutorial):
		_tutorial.hide_lesson()
	var unlock_summary: String = _bank_run_progress(false)
	_clear_continue_snapshot()
	_present_death_recap(unlock_summary)
	_update_economy_hud()
	_update_controls()
	_update_lives_hud()
	if _settlement_retry_required:
		_set_status("战败结算尚未写入，按交互键重试。剩余命数 %d / %d" % [_lives_remaining, MAX_RUN_LIVES])
	else:
		_set_status("战败 — 剩余命数 %d / %d" % [_lives_remaining, MAX_RUN_LIVES])
	_update_music_state()
	# The recap stays readable until the player explicitly chooses an action.
	get_tree().paused = true


func _restart_run_after_death(expected_generation: int) -> void:
	if not _flow_state.death_restart_pending or expected_generation != _run_generation:
		return
	_start_new_run()


func _finish_death_sequence(expected_generation: int) -> void:
	if not _flow_state.death_restart_pending or expected_generation != _run_generation:
		return
	if _settlement_pending():
		_set_status("上次星屑尚未写入，按交互键重试")
		return
	if is_instance_valid(_death_recap):
		_death_recap.hide_recap()
	if _lives_remaining > 0:
		_start_new_run()
		return
	_set_run_phase(RunFlowState.Phase.IDLE)
	_clear_chest()
	_clear_room_exit_portal()
	_clear_projectiles()
	_clear_enemies()
	_clear_platform_colliders()
	_entry_flow_active = true
	player.set_input_enabled(false)
	_entry_overlay.visible = true
	_show_difficulty_selection()
	_entry_title.text = "命数耗尽"
	_entry_subtitle.text = "本局已结束。选择难度后，将从三条命重新开始。"


func _sync_combat_hud_visibility() -> void:
	if _hud_presenter == null:
		return
	var obscured: bool = false
	for overlay: Control in [_entry_overlay, _upgrade_overlay, _pause_overlay, _settings_overlay,
		_build_overview, _death_recap]:
		if is_instance_valid(overlay) and overlay.visible:
			obscured = true
	_hud_presenter.set_obscured(obscured, is_instance_valid(_reward_feedback) and _reward_feedback.visible)


func _update_controls() -> void:
	# Context prompts are shown where they are used (cards, overlays, and chest bubble).
	# The full control reference remains available in Settings without covering gameplay.
	title_label.visible = false
	controls_label.visible = false


func _update_room_label() -> void:
	if _hud_presenter == null:
		return
	var room_title: String = _current_room_data.get("title", "未知房间")
	var chapter_name := _get_chapter_title(_current_room_index)
	_hud_presenter.update_room(
		not _current_room_data.is_empty(),
		_flow_state.run_complete,
		_run_number,
		_current_room_index + 1,
		40,
		_get_encounter_name(_current_encounter),
		chapter_name,
		room_title
	)


func _update_economy_hud() -> void:
	if _hud_presenter == null or _progression == null:
		return
	_hud_presenter.update_economy(_gold)


func _update_equipment_hud() -> void:
	if _hud_presenter == null or _progression == null:
		return
	_hud_presenter.update_equipment(player, _progression)


func _update_ability_hud() -> void:
	if _hud_presenter == null or _settings == null:
		return
	_hud_presenter.update_abilities(player, {
		"attack": _get_action_prompt(&"attack"),
		"dash": _get_action_prompt(&"dash"),
		"skill": _get_action_prompt(&"skill"),
		"aim_up": _get_action_prompt(&"aim_up"),
		"aim_down": _get_action_prompt(&"aim_down"),
		"cycle_weapon": _get_action_prompt(&"cycle_weapon"),
	})


func _cycle_weapon() -> void:
	if _progression == null or _flow_state.choosing_upgrade or _flow_state.run_complete or player.is_dead():
		return
	var unlocked: Array[StringName] = _progression.get_unlocked_weapons()
	if unlocked.size() <= 1:
		_set_status("尚未解锁其他武器；击败精英并完成更多轮次可解锁")
		return
	var current_index: int = unlocked.find(player.get_requested_weapon_id())
	var next_index: int = posmod(current_index + 1, unlocked.size())
	var next_weapon: StringName = unlocked[next_index]
	if player.request_weapon_switch(next_weapon):
		_progression.select_weapon(next_weapon)
		if save_enabled:
			_progression.save_progress()
		_set_status(("切换武器：%s" if player.get_weapon_id() == next_weapon else "收招后切换：%s") % str(WeaponCatalog.get_weapon(next_weapon).name))
		_update_equipment_hud()
		_refresh_build_overview()


func _bank_run_progress(victory: bool) -> String:
	if _progression == null:
		return ""
	_pending_victory = victory
	if not save_enabled:
		return _apply_memory_bank(victory, false)
	var seal_error := _seal_continue_outcome(victory)
	if seal_error != OK:
		_settlement_retry_required = true
		push_error("Could not seal settlement: %s" % error_string(seal_error))
		_set_status("结算记录保存失败，按交互键重试：%d" % seal_error)
		return ""
	if _continue_store != null and _continue_store.has_snapshot() and not _snapshot_outcome(_continue_store.get_snapshot()).is_empty():
		return _commit_sealed_snapshot()
	return _apply_memory_bank(victory, true)


func _apply_memory_bank(victory: bool, persist: bool) -> String:
	var earned_shards: int = _run_shards + (8 if victory else 0)
	var newly_unlocked: Array
	if persist:
		var bank := _progression.bank_and_save_run(earned_shards, victory, _settlement_id())
		var save_error: Error = bank.error
		if save_error != OK:
			_settlement_retry_required = true
			push_error("Could not save progression: %s" % error_string(save_error))
			_set_status("局外进度写入失败，按交互键重试：%d" % save_error)
			return ""
		newly_unlocked = bank.unlocked
	else:
		newly_unlocked = _progression.bank_run(earned_shards, victory)
	_run_shards = 0
	_settlement_retry_required = false
	if _telemetry != null:
		_telemetry.finish_run(victory, player.get_weapon_id(), _settlement_cause(victory), not victory)
	return _format_unlock_summary(newly_unlocked)


func _capture_terminal_snapshot(victory: bool) -> Dictionary:
	if _run_seed <= 0 or player == null:
		return {}
	var outcome := "victory" if victory else "defeat"
	var room_sequence: Array = _room_sequence.duplicate()
	if room_sequence.is_empty():
		room_sequence = [0]
	var encounter_sequence: Array = _encounter_sequence.duplicate()
	if encounter_sequence.is_empty():
		encounter_sequence = [0]
	return {
		"version": 1,
		"seed": _run_seed,
		"rng_state": str(_rng.state),
		"difficulty": _selected_difficulty,
		"lives": _lives_remaining,
		"gold": _gold,
		"run_shards": maxi(0, _run_shards),
		"run_number": maxi(1, _run_number),
		"weapon_id": String(player.get_weapon_id()),
		"health": maxi(1, player.get_current_health()),
		"max_health": maxi(1, player.get_max_health()),
		"upgrade_counts": _stringify_upgrade_counts(player.get_run_upgrade_counts()),
		"room_index": maxi(_current_room_index, 0),
		"room_sequence": room_sequence,
		"encounter_sequence": encounter_sequence,
		"completed": true,
		"settlement_outcome": outcome,
		"settlement_cause": String(_settlement_cause(victory)),
		"settlement_id": _settlement_id(),
	}


func _seal_continue_outcome(victory: bool) -> Error:
	if _continue_store == null:
		return OK
	if not _continue_store.has_snapshot():
		var captured := _capture_terminal_snapshot(victory)
		if captured.is_empty():
			return OK
		return _continue_store.save_snapshot(captured)
	var snapshot := _continue_store.get_snapshot()
	if not _snapshot_outcome(snapshot).is_empty():
		# A chapter-two handoff or an earlier attempt already sealed this run.
		return OK
	var outcome := "victory" if victory else "defeat"
	snapshot["completed"] = true
	snapshot["settlement_outcome"] = outcome
	snapshot["settlement_cause"] = String(_settlement_cause(victory))
	snapshot["weapon_id"] = String(player.get_weapon_id())
	snapshot["run_number"] = maxi(1, _run_number)
	snapshot["run_shards"] = maxi(0, _run_shards)
	snapshot["settlement_id"] = _settlement_id()
	if int(snapshot.get("chapter", 1)) == 2 and snapshot.get("campaign") is Dictionary:
		var campaign := (snapshot.campaign as Dictionary).duplicate(true)
		campaign["run_shards"] = maxi(0, _run_shards)
		snapshot["campaign"] = campaign
	return _continue_store.save_snapshot(snapshot)


func _commit_sealed_snapshot() -> String:
	if _continue_store == null or _progression == null or not _continue_store.has_snapshot():
		_settlement_retry_required = false
		return ""
	var snapshot = _continue_store.get_snapshot()
	var outcome := _snapshot_outcome(snapshot)
	if outcome.is_empty():
		return ""
	if _snapshot_seed(snapshot) <= 0 or _snapshot_run_number(snapshot) <= 0:
		_settlement_retry_required = true
		_set_status("结算记录不完整，无法入账")
		return ""
	var victory := outcome == "victory"
	var settlement_id := _snapshot_settlement_id(snapshot, outcome)
	var earned_shards := _snapshot_shards(snapshot) + (8 if victory else 0)
	var bank := _progression.bank_and_save_run(earned_shards, victory, settlement_id)
	var save_error: Error = bank.error
	if save_error != OK:
		_settlement_retry_required = true
		push_error("Could not save progression: %s" % error_string(save_error))
		_set_status("局外进度写入失败，按交互键重试：%d" % save_error)
		return ""
	_close_telemetry_for_snapshot(snapshot, victory)
	var clear_error := _continue_store.clear_snapshot()
	if clear_error != OK:
		_settlement_retry_required = true
		_set_status("星屑已入账，继续档尚未关闭，按交互键重试")
	else:
		_settlement_retry_required = false
		_refresh_continue_button()
	_run_shards = 0
	return _format_unlock_summary(bank.unlocked)


func _recover_pending_settlement() -> void:
	if not save_enabled or _continue_store == null or _progression == null or not _continue_store.has_snapshot():
		return
	var snapshot = _continue_store.get_snapshot()
	var outcome := _snapshot_outcome(snapshot)
	if outcome.is_empty():
		return
	var was_banked := _progression.get_last_settlement_id() == _snapshot_settlement_id(snapshot, outcome)
	_commit_sealed_snapshot()
	_settlement_recovered_notice = not was_banked and not _settlement_retry_required


func _retry_pending_settlement() -> void:
	if not _settlement_retry_required:
		return
	var summary := ""
	if save_enabled and _continue_store != null and _continue_store.has_snapshot() and not _snapshot_outcome(_continue_store.get_snapshot()).is_empty():
		summary = _commit_sealed_snapshot()
	else:
		summary = _bank_run_progress(_pending_victory)
	if _settlement_retry_required:
		return
	_set_status("星屑已写入%s" % _format_unlock_suffix(summary))
	if _entry_flow_active:
		_entry_subtitle.text = "上次中断的结算已补记星屑"
		_start_button.text = "开启新局"
	if _flow_state.death_restart_pending and is_instance_valid(_death_recap) and _death_recap.visible:
		_present_death_recap(summary)
	_refresh_choice_overlay_prompts()
	_refresh_entry_progress_summary()
	_update_economy_hud()
	if is_instance_valid(_upgrade_victory_summary) and _upgrade_victory_summary.visible:
		_update_victory_result(summary)


func _settlement_pending() -> bool:
	return _settlement_retry_required or _sealed_settlement_unbanked()


func _sealed_settlement_unbanked() -> bool:
	if not save_enabled or _continue_store == null or _progression == null or not _continue_store.has_snapshot():
		return false
	var snapshot = _continue_store.get_snapshot()
	var outcome := _snapshot_outcome(snapshot)
	if outcome.is_empty():
		return false
	return _progression.get_last_settlement_id() != _snapshot_settlement_id(snapshot, outcome)


func _close_telemetry_for_snapshot(snapshot: Dictionary, victory: bool) -> void:
	if _telemetry == null or not _telemetry.tracks_seed(_snapshot_seed(snapshot)):
		return
	var weapon := StringName(str(snapshot.get("weapon_id", WeaponCatalog.SWORD)))
	var cause := StringName(str(snapshot.get("settlement_cause", "victory" if victory else "defeat")))
	_telemetry.finish_run(victory, weapon, cause, not victory)


func _snapshot_outcome(snapshot: Dictionary) -> String:
	if not bool(snapshot.get("completed", false)):
		return ""
	var direct := str(snapshot.get("settlement_outcome", ""))
	if direct == "victory" or direct == "defeat":
		return direct
	var campaign: Variant = snapshot.get("campaign", null)
	if campaign is Dictionary:
		var nested := str((campaign as Dictionary).get("outcome", ""))
		if nested == "victory" or nested == "defeat":
			return nested
	return ""


func _snapshot_seed(snapshot: Dictionary) -> int:
	if int(snapshot.get("chapter", 1)) == 2 and snapshot.get("campaign") is Dictionary:
		return int((snapshot.campaign as Dictionary).get("seed", 0))
	return int(snapshot.get("seed", 0))


func _snapshot_run_number(snapshot: Dictionary) -> int:
	if int(snapshot.get("chapter", 1)) == 2 and snapshot.get("campaign") is Dictionary:
		return int((snapshot.campaign as Dictionary).get("run_number", 0))
	return int(snapshot.get("run_number", 0))


func _snapshot_shards(snapshot: Dictionary) -> int:
	if int(snapshot.get("chapter", 1)) == 2 and snapshot.get("campaign") is Dictionary:
		return maxi(0, int((snapshot.campaign as Dictionary).get("run_shards", 0)))
	return maxi(0, int(snapshot.get("run_shards", 0)))


func _snapshot_settlement_id(snapshot: Dictionary, outcome: String) -> String:
	var stored := str(snapshot.get("settlement_id", "")).strip_edges()
	if stored.is_empty() and snapshot.get("campaign") is Dictionary:
		stored = str((snapshot.campaign as Dictionary).get("settlement_id", "")).strip_edges()
	if not stored.is_empty():
		return stored
	return "%d:%d:%s" % [_snapshot_seed(snapshot), _snapshot_run_number(snapshot), outcome]


func _settlement_id() -> String:
	if _settlement_ticket.is_empty():
		_settlement_ticket = CampaignContinueStore.new_settlement_id()
	return _settlement_ticket


func _settlement_cause(victory: bool) -> StringName:
	return &"victory" if victory else player.get_last_death_reason()


func _format_unlock_summary(newly_unlocked: Array) -> String:
	if newly_unlocked.is_empty():
		return ""
	var unlocked_names: Array[String] = []
	for weapon_id in newly_unlocked:
		unlocked_names.append(WeaponCatalog.get_weapon_name(weapon_id))
	return "解锁「%s」" % "、".join(unlocked_names)


func _format_unlock_suffix(unlock_summary: String) -> String:
	return "" if unlock_summary.is_empty() else "；%s" % unlock_summary


func _get_encounter_for_room(room_index: int) -> int:
	if room_index >= 0 and room_index < _encounter_sequence.size():
		return _encounter_sequence[room_index]
	match posmod(room_index, 5):
		1:
			return EncounterType.TREASURE
		2:
			return EncounterType.ELITE
		3:
			return EncounterType.SHOP
		4:
			return EncounterType.BOSS
		_:
			return EncounterType.NORMAL


func _get_enemy_family_for_room(room_index: int) -> int:
	return _get_primary_enemy_family_for_room(room_index)


func _get_primary_enemy_family_for_room(room_index: int) -> int:
	if room_index < GOBLIN_CHAPTER_START:
		return ENEMY_FAMILY_SLIME
	if room_index < MIXED_CHAPTER_START:
		return ENEMY_FAMILY_GOBLIN
	if room_index < FINAL_CHAPTER_START:
		return ENEMY_FAMILY_SLIME
	return ENEMY_FAMILY_GOBLIN


func _get_enemy_family_for_spawn(room_index: int, spawn_index: int) -> int:
	if room_index < MIXED_CHAPTER_START:
		return _get_primary_enemy_family_for_room(room_index)
	# One slot in each five-enemy band becomes a night bat without replacing the
	# chapter's guaranteed slime/goblin pairing.
	if posmod(spawn_index, 5) == 2:
		return ENEMY_FAMILY_NIGHT_BAT
	return (
		ENEMY_FAMILY_SLIME
		if posmod(room_index + spawn_index, 2) == 0
		else ENEMY_FAMILY_GOBLIN
	)


func _get_enemy_archetype_for_spawn(
	room_index: int,
	spawn_index: int,
	role: int,
	rank: int,
	family: int
) -> int:
	if rank != ENEMY_RANK_NORMAL or room_index < GOBLIN_CHAPTER_START:
		return ENEMY_ARCHETYPE_STANDARD
	if family == ENEMY_FAMILY_NIGHT_BAT:
		return ENEMY_ARCHETYPE_FLYER
	var pattern: int = posmod(room_index * 17 + spawn_index * 11 + role * 5 + family * 3, 9)
	if (
		room_index >= FINAL_CHAPTER_START
		and role == ENEMY_ROLE_MELEE
		and pattern <= 2
	):
		return ENEMY_ARCHETYPE_AMBUSHER
	if (
		room_index >= MIXED_CHAPTER_START
		and role == ENEMY_ROLE_RANGED
		and family == ENEMY_FAMILY_GOBLIN
		and pattern <= 3
	):
		return ENEMY_ARCHETYPE_CASTER
	if (
		room_index >= MIXED_CHAPTER_START
		and role == ENEMY_ROLE_RANGED
		and family == ENEMY_FAMILY_SLIME
		and pattern <= 3
	):
		return ENEMY_ARCHETYPE_FLYER
	if family == ENEMY_FAMILY_GOBLIN and role == ENEMY_ROLE_MELEE and pattern <= 3:
		return ENEMY_ARCHETYPE_SHIELD_GUARD
	return ENEMY_ARCHETYPE_STANDARD


func _get_enemy_archetype_node_prefix(archetype: int) -> String:
	match archetype:
		ENEMY_ARCHETYPE_SHIELD_GUARD:
			return "ShieldGuard"
		ENEMY_ARCHETYPE_FLYER:
			return "Flyer"
		ENEMY_ARCHETYPE_CASTER:
			return "Caster"
		ENEMY_ARCHETYPE_AMBUSHER:
			return "Ambusher"
	return "Standard"


func _get_room_reinforcement_count(room_index: int) -> int:
	var profile: Dictionary = COMBAT_BUDGET_SCRIPT.create_profile(
		_selected_difficulty,
		room_index,
		_current_encounter
	)
	return int(profile.get("candidate_reinforcements", 0))


func _get_chapter_name(room_index: int) -> String:
	if room_index < GOBLIN_CHAPTER_START:
		return "晶史莱姆巢穴"
	if room_index < MIXED_CHAPTER_START:
		return "赤牙营地"
	if room_index < FINAL_CHAPTER_START:
		return "冲突边境"
	return "月蚀混战区"


func _get_encounter_name(encounter: int) -> String:
	match encounter:
		EncounterType.TREASURE:
			return "宝藏房"
		EncounterType.ELITE:
			return "精英房"
		EncounterType.SHOP:
			return "商店"
		EncounterType.BOSS:
			return "首领房"
		EncounterType.EVENT:
			return "事件房"
		EncounterType.CHALLENGE:
			return "挑战房"
		EncounterType.RISK_CHEST:
			return "风险宝箱"
		EncounterType.HOLDOUT:
			return "Holdout"
		_:
			return "战斗房"


func get_room_sequence_ids() -> Array[StringName]:
	var room_ids: Array[StringName] = []
	for pool_index in _room_sequence:
		var room: Dictionary = _room_pool[pool_index]
		var room_id: StringName = room.get("id", &"")
		room_ids.append(room_id)
	return room_ids


func set_next_run_seed(seed_value: int) -> void:
	_next_run_seed = clampi(absi(seed_value), 1, 999999)


func get_run_seed() -> int:
	return _run_seed


func get_encounter_sequence() -> Array[int]:
	return _encounter_sequence.duplicate()


func get_current_room_number() -> int:
	return _current_room_index + 1


func is_choosing_upgrade() -> bool:
	return _flow_state.choosing_upgrade


func is_run_complete() -> bool:
	return _flow_state.run_complete


func get_upgrade_choices() -> Array[Dictionary]:
	return _upgrade_choices.duplicate(true)


func is_awaiting_chest() -> bool:
	return _flow_state.awaiting_chest


func is_awaiting_exit() -> bool:
	return _flow_state.awaiting_exit


func is_shopping() -> bool:
	return _flow_state.shopping


func is_event_active() -> bool:
	return _flow_state.event_active


func is_risk_ambush_active() -> bool:
	return _flow_state.risk_ambush_active


func get_run_flow_snapshot() -> Dictionary:
	return _flow_state.snapshot()


func get_gold() -> int:
	return _gold


func get_current_encounter_name() -> String:
	return _get_encounter_name(_current_encounter)


func get_current_objective_name() -> String:
	match _current_objective:
		RoomObjective.TIME_TRIAL:
			return "time_trial"
		RoomObjective.HOLDOUT:
			return "holdout"
		RoomObjective.ELITE_HUNT:
			return "elite_hunt"
		RoomObjective.BRANCH_REWARD:
			return "branch_reward"
	return "clear_all"


func get_room_objective_snapshot() -> Dictionary:
	return {
		"objective": get_current_objective_name(),
		"timer_remaining": _objective_timer_remaining,
		"hold_progress": _objective_hold_progress,
		"hold_duration": _objective_hold_duration,
		"resolved": _objective_resolved,
		"failed": _objective_failed,
		"reward_granted": _objective_reward_granted,
		"trap_count": _objective_trap_zones.size(),
		"has_hunt_target": is_instance_valid(_hunt_target),
	}


func complete_room_objective_for_test() -> bool:
	if _current_objective != RoomObjective.HOLDOUT:
		return true
	if _objective_hold_duration <= 0.0:
		return false
	_objective_hold_progress = _objective_hold_duration
	_objective_resolved = true
	_grant_objective_reward()
	if _enemies.is_empty():
		call_deferred(&"_on_room_cleared")
	return true


func get_current_combat_profile() -> Dictionary:
	return _get_combat_profile().duplicate(true)


func open_build_overview_for_test() -> bool:
	_open_build_overview(false)
	return is_instance_valid(_build_overview) and _build_overview.visible


func close_build_overview_for_test() -> bool:
	_close_build_overview()
	return not is_instance_valid(_build_overview) or not _build_overview.visible


func get_build_overview_snapshot() -> Dictionary:
	if not is_instance_valid(_build_overview):
		return {}
	return _build_overview.get_snapshot()


func get_progression_snapshot() -> Dictionary:
	return _progression.get_snapshot() if _progression != null else {}


func get_run_telemetry_snapshot() -> Dictionary:
	return _telemetry.get_current_run_snapshot() if _telemetry != null else {}


func get_run_telemetry_summary() -> Dictionary:
	return _telemetry.get_summary() if _telemetry != null else {}


func get_death_recap_snapshot() -> Dictionary:
	if not is_instance_valid(_death_recap):
		return {}
	return _death_recap.get_snapshot()


func get_tutorial_snapshot() -> Dictionary:
	if not is_instance_valid(_tutorial):
		return {}
	return _tutorial.get_snapshot()


func get_music_state() -> int:
	if not is_instance_valid(_soundscape):
		return RogueSoundscape.MusicState.MENU
	return _soundscape.get_music_state()


func has_continue_snapshot() -> bool:
	return _has_continue_snapshot()


func persist_continue_snapshot_for_test() -> bool:
	_persist_continue_snapshot()
	return _has_continue_snapshot()


func continue_saved_run_for_test() -> bool:
	return _continue_saved_run()


func _create_death_recap() -> void:
	_death_recap = DEATH_RECAP_SCRIPT.new()
	hud.add_child(_death_recap)
	_death_recap.retry_requested.connect(_on_death_retry_requested)
	_death_recap.title_requested.connect(_on_death_title_requested)


func _on_death_retry_requested() -> void:
	if _settlement_retry_required:
		_retry_pending_settlement()
		return
	_finish_death_sequence(_run_generation)


func _on_death_title_requested() -> void:
	if not _flow_state.death_restart_pending:
		return
	_death_recap.hide_recap()
	_return_to_main_menu()


func _create_reward_feedback() -> void:
	_reward_feedback = REWARD_FEEDBACK_SCRIPT.new() as RewardFeedback
	hud.add_child(_reward_feedback)
	_reward_feedback.set_reduced_motion(
		bool(_settings.call(&"get_reduced_effects_enabled"))
	)


func _create_tutorial() -> void:
	_tutorial = TUTORIAL_SCRIPT.new()
	hud.add_child(_tutorial)


func _present_death_recap(unlock_summary: String) -> void:
	if not is_instance_valid(_death_recap):
		return
	var telemetry_snapshot: Dictionary = (
		_telemetry.get_current_run_snapshot() if _telemetry != null else {}
	)
	# finish_run already cleared current telemetry; use the last history entry.
	if telemetry_snapshot.is_empty() and _telemetry != null:
		var history: Array = _telemetry.get_history()
		if not history.is_empty() and history.back() is Dictionary:
			telemetry_snapshot = history.back() as Dictionary
	var current_room: Dictionary = telemetry_snapshot.get("current_room", {}) as Dictionary
	if current_room.is_empty():
		var rooms: Array = telemetry_snapshot.get("rooms", []) as Array
		if not rooms.is_empty() and rooms.back() is Dictionary:
			current_room = rooms.back() as Dictionary
	var reason: String = String(player.get_last_death_reason())
	if reason.is_empty():
		reason = String(current_room.get("death_reason", "unknown"))
	var unlock_suffix: String = _format_unlock_suffix(unlock_summary)
	var hint: String = (
		"命数耗尽。选择「再次挑战」重新选择难度%s"
		% unlock_suffix
		if _lives_remaining <= 0
		else "选择「再次挑战」用剩余 %d 条命重开路线，或返回标题%s" % [_lives_remaining, unlock_suffix]
	)
	if _settlement_retry_required:
		hint += " 星屑尚未写入，按交互键重试。"
	_death_recap.present({
		"reason": reason,
		"room_title": String(current_room.get("room_title", _current_room_data.get("title", "未知房间"))),
		"encounter": String(current_room.get("encounter", _get_encounter_name(_current_encounter))),
		"room_number": int(current_room.get("room_number", _current_room_index + 1)),
		"room_total": 40,
		"seed": _run_seed,
		"lives_remaining": _lives_remaining,
		"retry_text": "重试结算" if _settlement_retry_required else "再次挑战",
		"room_damage": int(current_room.get("damage_taken", 0)),
		"run_damage": int(telemetry_snapshot.get("damage_taken", 0)),
		"elapsed_seconds": float(telemetry_snapshot.get("elapsed_seconds", 0.0)),
		"damage_sources": current_room.get("damage_sources", {}) as Dictionary,
	}, hint)


func _apply_hitstop(enemy: RogueEnemy, is_skill_hit: bool) -> void:
	preload("res://scripts/combat_hit_feedback.gd").apply(player, enemy, _enemies, is_skill_hit)


func _update_music_state() -> void:
	if not is_instance_valid(_soundscape):
		return
	if _entry_flow_active or _flow_state.phase in [
		RunFlowState.Phase.IDLE,
		RunFlowState.Phase.COMPLETE,
		RunFlowState.Phase.DEATH_RESTART,
	]:
		_soundscape.set_music_state(RogueSoundscape.MusicState.MENU)
		return
	if _current_encounter == EncounterType.BOSS and _flow_state.run_active:
		_soundscape.set_music_state(RogueSoundscape.MusicState.BOSS)
		return
	if _flow_state.run_active:
		_soundscape.set_music_state(RogueSoundscape.MusicState.COMBAT)
		return
	_soundscape.set_music_state(RogueSoundscape.MusicState.EXPLORE)


func _maybe_begin_tutorial() -> void:
	if (
		not save_enabled
		or not is_instance_valid(_tutorial)
		or _progression == null
		or _progression.get_runs_completed() > 0
		or _current_room_index != 0
		or not _flow_state.run_active
		or not bool(_settings.call(&"get_tutorial_enabled"))
	):
		if is_instance_valid(_tutorial):
			_tutorial.hide_lesson()
		return
	_tutorial.begin_lesson(
		_get_action_prompt(&"move_left") + " / " + _get_action_prompt(&"move_right"),
		_get_action_prompt(&"jump"),
		_get_action_prompt(&"attack")
	)


func _refresh_continue_button() -> void:
	if not is_instance_valid(_continue_button):
		return
	var snapshot: Dictionary = (
		_continue_store.get_snapshot() if _continue_store != null else {}
	)
	var has_continue: bool = _has_continue_snapshot() and not _settlement_retry_required
	_continue_button.visible = has_continue and _entry_flow_active and _start_button.visible
	_continue_button.tooltip_text = ""
	if has_continue:
		_continue_button.text = "继续旅程"
		var in_chapter2: bool = _continue_store.has_chapter2()
		_continue_button.tooltip_text = "继续第 %d 房 · %s" % [
			int(snapshot.get("room_index", 0)) + (21 if in_chapter2 else 1),
			"余烬铸庭" if in_chapter2 else WeaponCatalog.get_weapon_name(StringName(String(snapshot.get("weapon_id", "")))),
		]
	(_entry_overlay.get_node("EntryFooter") as Label).text = _continue_button.tooltip_text


func _has_continue_snapshot() -> bool:
	return _continue_store != null and _continue_store.can_resume()


func _clear_continue_snapshot() -> void:
	if _settlement_pending():
		return
	if _continue_store != null:
		_continue_store.clear_snapshot()
	_refresh_continue_button()


func _persist_continue_snapshot() -> void:
	if _continue_store == null or _settlement_pending():
		return
	if (
		_entry_flow_active
		or _campaign_transitioning
		or _chapter_transition_pending
		or _flow_state.run_complete
		or _flow_state.death_restart_pending
		or _current_room_index < 0
		or _room_sequence.is_empty()
	):
		return
	var serialized_choices: Array = []
	for choice: Dictionary in _upgrade_choices:
		serialized_choices.append(choice.duplicate(true))
	var snapshot := {
		"version": 1,
		"seed": _run_seed,
		"rng_state": str(_rng.state),
		"difficulty": _selected_difficulty,
		"lives": _lives_remaining,
		"gold": _gold,
		"run_shards": _run_shards,
		"run_number": maxi(1, _run_number),
		"weapon_id": String(player.get_weapon_id()),
		"health": player.get_current_health(),
		"max_health": player.get_max_health(),
		"upgrade_counts": _stringify_upgrade_counts(player.get_run_upgrade_counts()),
		"room_index": _current_room_index,
		"room_sequence": _room_sequence.duplicate(),
		"encounter_sequence": _encounter_sequence.duplicate(),
		"room_data": _serialize_room_data(_current_room_data),
		"resume_phase": _flow_state.phase,
		"last_upgrade_name": _last_upgrade_name,
		"upgrade_choices": serialized_choices,
	}
	_continue_store.save_snapshot(snapshot)


func _stringify_upgrade_counts(counts: Dictionary) -> Dictionary:
	var packed: Dictionary = {}
	for key_value: Variant in counts.keys():
		packed[String(key_value)] = int(counts.get(key_value, 0))
	return packed


func _serialize_room_data(room_data: Dictionary) -> Dictionary:
	var platforms: Array = []
	for platform_value: Variant in room_data.get("platforms", []) as Array:
		var platform: Rect2 = platform_value
		platforms.append({
			"x": platform.position.x,
			"y": platform.position.y,
			"w": platform.size.x,
			"h": platform.size.y,
		})
	var enemies: Array = []
	for enemy_value: Variant in room_data.get("enemies", []) as Array:
		if enemy_value is Dictionary:
			enemies.append((enemy_value as Dictionary).duplicate(true))
	var accent: Color = room_data.get("accent", Color("#78bdc3"))
	return {
		"id": String(room_data.get("id", "unknown_room")),
		"title": String(room_data.get("title", "未知房间")),
		"accent": accent.to_html(false),
		"platforms": platforms,
		"enemies": enemies,
		"mirrored": bool(room_data.get("mirrored", false)),
	}


func _deserialize_room_data(serialized: Dictionary) -> Dictionary:
	var platforms: Array[Rect2] = []
	for platform_value: Variant in serialized.get("platforms", []) as Array:
		if not platform_value is Dictionary:
			continue
		var platform: Dictionary = platform_value as Dictionary
		platforms.append(Rect2(
			float(platform.get("x", 0.0)),
			float(platform.get("y", 0.0)),
			float(platform.get("w", 160.0)),
			float(platform.get("h", 28.0))
		))
	var enemies: Array[Dictionary] = []
	for enemy_value: Variant in serialized.get("enemies", []) as Array:
		if enemy_value is Dictionary:
			enemies.append((enemy_value as Dictionary).duplicate(true))
	return {
		"id": StringName(String(serialized.get("id", "unknown_room"))),
		"title": String(serialized.get("title", "未知房间")),
		"accent": Color("#%s" % String(serialized.get("accent", "78bdc3"))),
		"platforms": platforms,
		"enemies": enemies,
		"mirrored": bool(serialized.get("mirrored", false)),
	}


func _continue_saved_run() -> bool:
	if _settlement_pending():
		_set_status("上次星屑尚未写入，按交互键重试")
		return false
	if not _has_continue_snapshot():
		return false
	if _continue_store.has_chapter2():
		return _launch_chapter2_scene(_continue_store)
	var snapshot: Dictionary = _continue_store.get_snapshot()
	_entry_flow_active = false
	if _entry_tween != null and _entry_tween.is_valid():
		_entry_tween.kill()
	_entry_overlay.visible = false
	_fit_to_viewport()
	if is_instance_valid(_death_recap):
		_death_recap.hide_recap()
	if is_instance_valid(_tutorial):
		_tutorial.hide_lesson()
	_run_generation += 1
	_run_number = maxi(1, int(snapshot.get("run_number", _run_number)))
	_run_seed = int(snapshot.get("seed", 1))
	_rng.seed = _run_seed
	var rng_state_text := String(snapshot.get("rng_state", ""))
	if not rng_state_text.is_empty():
		_rng.state = rng_state_text.to_int()
	_selected_difficulty = clampi(int(snapshot.get("difficulty", Difficulty.MEDIUM)), Difficulty.EASY, Difficulty.HARD)
	_lives_remaining = clampi(int(snapshot.get("lives", MAX_RUN_LIVES)), 1, MAX_RUN_LIVES)
	_gold = maxi(0, int(snapshot.get("gold", 10)))
	_run_shards = maxi(0, int(snapshot.get("run_shards", 0)))
	_last_upgrade_name = String(snapshot.get("last_upgrade_name", ""))
	_room_sequence.clear()
	for room_index_value: Variant in snapshot.get("room_sequence", []) as Array:
		_room_sequence.append(int(room_index_value))
	_encounter_sequence.clear()
	for encounter_value: Variant in snapshot.get("encounter_sequence", []) as Array:
		_encounter_sequence.append(int(encounter_value))
	if _room_sequence.is_empty():
		return false
	_set_entry_gameplay_suspended(false)
	_current_room_index = clampi(
		int(snapshot.get("room_index", 0)),
		0,
		_room_sequence.size() - 1
	)
	_hide_upgrade_overlay()
	_clear_chest()
	_clear_room_exit_portal()
	_clear_projectiles()
	_clear_enemies()
	_clear_platform_colliders()
	var weapon_id := StringName(String(snapshot.get("weapon_id", WeaponCatalog.SWORD)))
	player.set_input_enabled(false)
	player.configure_weapon(weapon_id)
	var restored_counts: Dictionary = {}
	var packed_counts: Dictionary = snapshot.get("upgrade_counts", {}) as Dictionary
	for key_value: Variant in packed_counts.keys():
		restored_counts[StringName(String(key_value))] = int(packed_counts.get(key_value, 0))
	player.restore_run_progression(restored_counts, int(snapshot.get("health", player.get_max_health())))
	var saved_max_health: int = int(snapshot.get("max_health", player.get_max_health()))
	player.apply_max_health_delta(saved_max_health - player.get_max_health())
	_hud_presenter.set_boss_visible(false)
	_current_room_data = _deserialize_room_data(snapshot.get("room_data", {}) as Dictionary)
	_current_encounter = _get_encounter_for_room(_current_room_index)
	_current_objective = _get_room_objective(_current_encounter)
	_current_combat_profile = _get_combat_profile()
	if _telemetry != null:
		if not _telemetry.tracks_seed(_run_seed):
			_telemetry.begin_run(_run_seed, get_selected_difficulty_name(), player.get_weapon_id())
		_telemetry.resume_room(
			_current_room_index + 1,
			StringName(String(_current_room_data.get("id", "unknown_room"))),
			String(_current_room_data.get("title", "未知房间")),
			_get_encounter_name(_current_encounter)
		)
	platform_rects.clear()
	var room_platforms: Array = _current_room_data.get("platforms", []) as Array
	for platform_value in room_platforms:
		platform_rects.append(platform_value as Rect2)
	_create_platform_colliders()
	if not platform_rects.is_empty():
		player.set_base_ground_surface_y(platform_rects[0].position.y)
	player.enter_room(ROOM_PLAYER_SPAWN, 0)
	_spawn_room_entry_beam()
	player.set_current_health(int(snapshot.get("health", player.get_current_health())))
	_configure_room_objective()
	var resume_phase: int = int(snapshot.get("resume_phase", RunFlowState.Phase.COMBAT))
	var saved_choices: Array = snapshot.get("upgrade_choices", []) as Array
	_upgrade_choices.clear()
	for choice_value: Variant in saved_choices:
		if choice_value is Dictionary:
			_upgrade_choices.append((choice_value as Dictionary).duplicate(true))
	if resume_phase == RunFlowState.Phase.UPGRADE and _upgrade_choices.size() >= 3:
		player.set_input_enabled(false)
		_set_run_phase(RunFlowState.Phase.UPGRADE)
		_configure_reward_layer(RewardLayerMode.RELIC)
		_upgrade_overlay.visible = true
		_upgrade_title.text = "房间已清理——选择一项强化"
		_refresh_choice_overlay_prompts()
		_play_upgrade_overlay_intro()
		_ensure_context_focus()
	elif resume_phase == RunFlowState.Phase.SHOP:
		player.set_input_enabled(false)
		if _upgrade_choices.is_empty():
			_show_shop()
		else:
			_set_run_phase(RunFlowState.Phase.SHOP)
			_configure_reward_layer(RewardLayerMode.SHOP)
			_upgrade_overlay.visible = true
			_upgrade_title.text = "星尘旅商——购买一项强化"
			_refresh_choice_overlay_prompts()
			_play_upgrade_overlay_intro()
			_ensure_context_focus()
	elif resume_phase == RunFlowState.Phase.EVENT:
		player.set_input_enabled(false)
		if _upgrade_choices.is_empty():
			_show_event_choice()
		else:
			_set_run_phase(RunFlowState.Phase.EVENT)
			_configure_reward_layer(RewardLayerMode.EVENT)
			_upgrade_overlay.visible = true
			_upgrade_title.text = "月蚀奇遇——每项回应都有代价"
			_refresh_choice_overlay_prompts()
			_play_upgrade_overlay_intro()
			_ensure_context_focus()
	elif resume_phase == RunFlowState.Phase.EXIT_PORTAL:
		_begin_room_exit()
	else:
		_spawn_room_enemies()
		player.set_input_enabled(true)
		if _current_encounter == EncounterType.RISK_CHEST:
			_set_run_phase(RunFlowState.Phase.CHEST)
		else:
			_set_run_phase(RunFlowState.Phase.COMBAT)
		_set_status("已继续本局路线——第 %d 房" % (_current_room_index + 1))
	_update_economy_hud()
	_update_controls()
	_update_room_label()
	_update_lives_hud()
	_refresh_build_overview()
	_update_music_state()
	return true


func _set_entry_gameplay_suspended(suspended: bool) -> void:
	# Entry controls live under the always-processing HUD. Pausing the tree freezes
	# every gameplay actor and Main's input polling while menu tweens keep running.
	get_tree().paused = suspended
	player.set_physics_process(not suspended)
	if suspended:
		player.velocity = Vector2.ZERO
		player.set_input_enabled(false)


func _chapter_index() -> int:
	if _current_room_index < 0:
		return 0
	return clampi(_current_room_index / 5, 0, 3)


func _draw_gothic_platform(rect: Rect2, room_accent: Color) -> void:
	preload("res://scripts/gothic_platform_art.gd").draw_platform(self, rect, room_accent)

func _draw() -> void:
	draw_rect(Rect2(Vector2(-640.0, -240.0), Vector2(2560.0, 1200.0)), Color("#050b14"))
	var room_accent := Color("#78bdc3")
	var room_theme := Color("#78bdc3")
	if not _current_room_data.is_empty():
		room_accent = _current_room_data.get("accent", room_accent)
		room_theme = _room_theme_color(_current_room_index)
	draw_texture_rect(MOONLIT_GOTHIC_BRIDGE_BACKGROUND, Rect2(Vector2.ZERO, WORLD_SIZE), false)
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color(0.015, 0.04, 0.10, 0.12))
	# Each five-room chapter gets a restrained color wash and skyline bands so
	# players can recognize progression without changing collision or balance.
	if not _current_room_data.is_empty():
		draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color(room_theme, 0.10))
		for band_index in range(3):
			var band_y := 108.0 + float(band_index) * 116.0
			draw_rect(Rect2(0.0, band_y, WORLD_SIZE.x, 2.0), Color(room_theme, 0.16 - band_index * 0.03))
	for rect in platform_rects:
		_draw_gothic_platform(rect, room_accent)
	_draw_room_objective_overlay()


func _room_theme_color(room_index: int) -> Color:
	var chapter := clampi(floori(float(maxi(room_index, 0)) / 5.0), 0, 3)
	match chapter:
		0:
			return Color("#6fc8c1") # moonlit approach
		1:
			return Color("#d49a5a") # ember forge
		2:
			return Color("#8b9fe8") # cobalt galleries
		_:
			return Color("#b86fbe") # eclipse depths


func _draw_room_objective_overlay() -> void:
	if not _flow_state.run_active:
		return
	if _current_objective in [RoomObjective.TIME_TRIAL, RoomObjective.HOLDOUT]:
		for trap_zone: Rect2 in _objective_trap_zones:
			if _objective_resolved or _objective_failed:
				continue
			var firing: bool = _objective_trap_flash_remaining > 0.0
			var warning: bool = _objective_trap_pulse_remaining < 0.55
			var trap_color := Color("#ff8054") if firing or warning else Color("#b6795c")
			var floor_y: float = trap_zone.position.y + 44.0
			draw_rect(Rect2(trap_zone.position.x, floor_y - 4.0, trap_zone.size.x, 4.0), trap_color)
			for rune_index in range(4):
				var rune_x: float = trap_zone.position.x + 8.0 + rune_index * 17.0
				var height: float = 40.0 if firing else (14.0 if warning else 7.0)
				draw_colored_polygon(PackedVector2Array([
					Vector2(rune_x - 5.0, floor_y), Vector2(rune_x, floor_y - height),
					Vector2(rune_x + 5.0, floor_y),
				]), Color(trap_color, 0.85 if firing else 0.60))
			draw_string(ThemeDB.fallback_font, Vector2(trap_zone.position.x - 8.0, floor_y + 20.0),
				"周期陷阱", HORIZONTAL_ALIGNMENT_CENTER, trap_zone.size.x + 16.0, 13, Color("#ffc6a4"))
	if _current_objective == RoomObjective.HOLDOUT and _objective_radius > 0.0:
		var hold_ratio: float = (
			0.0
			if _objective_hold_duration <= 0.0
			else _objective_hold_progress / _objective_hold_duration
		)
		var beacon_color: Color = Color(0.34, 0.92, 1.0, 0.72)
		var ground_y: float = _objective_anchor.y + 17.0
		var start_x: float = _objective_anchor.x - _objective_radius
		draw_rect(Rect2(start_x, ground_y - 7.0, _objective_radius * 2.0, 7.0), Color(beacon_color, 0.18))
		draw_rect(Rect2(start_x, ground_y - 4.0, _objective_radius * 2.0 * hold_ratio, 4.0), beacon_color)
		for edge_x: float in [start_x, start_x + _objective_radius * 2.0]:
			draw_line(Vector2(edge_x, ground_y), Vector2(edge_x, ground_y - 12.0), beacon_color, 2.0)
		var caption_rect := Rect2(_objective_anchor + Vector2(-136.0, -112.0), Vector2(272.0, 52.0))
		draw_rect(caption_rect, Color("#071b29"))
		draw_rect(caption_rect, Color("#34758a"), false, 1.0)
		var caption: String = "守点完成 · 清理剩余敌人" if _objective_resolved else "守点符文  %d%%" % roundi(hold_ratio * 100.0)
		draw_string(ThemeDB.fallback_font, caption_rect.position + Vector2(8.0, 20.0), caption,
			HORIZONTAL_ALIGNMENT_CENTER, 256.0, 16, Color("#dbf8ff"))
		draw_string(ThemeDB.fallback_font, caption_rect.position + Vector2(8.0, 41.0),
			"站在青色区域占领 · 离开后暂停", HORIZONTAL_ALIGNMENT_CENTER, 256.0, 14, Color("#a7dfeb"))
	if _current_objective == RoomObjective.ELITE_HUNT and is_instance_valid(_hunt_target):
		var target_marker: Vector2 = to_local(_hunt_target.global_position) + Vector2(0.0, -74.0)
		var marker_color: Color = Color(1.0, 0.74, 0.28, 0.88)
		draw_colored_polygon(
			PackedVector2Array([
				target_marker + Vector2(0.0, -10.0),
				target_marker + Vector2(10.0, 0.0),
				target_marker + Vector2(0.0, 10.0),
				target_marker + Vector2(-10.0, 0.0),
			]),
			marker_color
		)
		draw_arc(target_marker, 15.0, 0.0, TAU, 18, marker_color, 1.8)
