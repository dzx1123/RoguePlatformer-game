extends "res://scripts/chapter2_mid_slice.gd"

const FINAL := preload("res://scripts/chapter2_final_catalog.gd")
const BOSS := preload("res://scripts/forge_overseer_prototype.gd")
const SUPPLY_HEAL := 40
const SUPPLY_GOLD := 15
var overseer: RogueEnemy
var branch_choices: Dictionary = {}
var overheat := false
const BRANCH_SIGN := Vector2(300, 585)
const BRANCH_SIGN_REACH := 75.0
const BRANCH_GOLD := 12

func _init() -> void:
	rooms = FINAL.rooms()

func _load_layout(index: int, carry_health: bool = false) -> void:
	overseer = null
	overheat = false
	if index == 16:
		rooms[16].enemies = rooms[16].branches[int(branch_choices[37])] if branch_choices.has(37) else []
	super._load_layout(index, carry_health)
	if index == 19:
		heat_zones = []

func _spawn_enemy(spec: Dictionary) -> void:
	if spec.kind != &"forge_overseer":
		super._spawn_enemy(spec)
		return
	overseer = BOSS.new()
	overseer.position = spec.position
	overseer.display_settings = input_settings
	add_child(overseer)
	overseer.set_target(player)
	overseer.set_physics_process(not paused)
	overseer.ember_requested.connect(_spawn_boss_ember)
	overseer.hazards_cleared.connect(_clear_boss_hazards)
	overseer.overheat_started.connect(_start_overheat)
	encounter.append(overseer)

func _clear_boss_hazards() -> void:
	overheat = false
	heat_zones = []
	if is_instance_valid(embers):
		for ember in embers.get_children():
			embers.remove_child(ember)
			ember.queue_free()

func _start_overheat() -> void:
	overheat = true
	elapsed = 0
	cycle = 0

func _spawn_boss_ember(origin: Vector2, target_position: Vector2) -> void:
	if paused or player.is_dead() or not is_instance_valid(overseer) or overseer.get_current_health() <= 0:
		return
	var x := clampf(target_position.x, 100, 1180)
	var y := 620.0
	for surface: Rect2 in platforms:
		if x >= surface.position.x and x <= surface.end.x and surface.position.y >= target_position.y + 16:
			y = minf(y, surface.position.y)
	var ember := EMBER_SCRIPT.new()
	ember.origin = origin
	ember.set_landing_on_surface(Vector2(x, y))
	ember.target = player
	ember.fired_by_boss = true
	_add_ember(ember)

func _physics_process(delta: float) -> void:
	if room_index == 19 and not paused and not ritual_open:
		if overheat and is_instance_valid(overseer) and overseer.get_current_health() > 0 and not player.is_dead():
			if overseer.holds_vents():
				# Re-enter the idle portion of this vent cycle after the pulse recovery.
				elapsed = floorf(elapsed / HEAT_PERIOD) * HEAT_PERIOD
				heat_zones = []
			else:
				heat_zones = [rooms[19].heat[int(floor((elapsed + delta) / HEAT_PERIOD)) % 2]]
		else:
			heat_zones = []
	super._physics_process(delta)

func try_exit() -> bool:
	if paused or ritual_open or route_complete or player.is_dead():
		return false
	if room_index == 16 and not branch_choices.has(37):
		if _at_branch_sign():
			_open_choice(&"branch")
			return true
		return false
	if _at_exit() and living_enemies().is_empty():
		var room := rooms[room_index]
		if room_index == 18 and not claimed.has(room.id):
			_open_choice(&"supply")
			return true
		if room_index in [16, 19] and not claimed.has(room.id):
			gold += BRANCH_GOLD if room_index == 16 else 30
			claimed[room.id] = true
			last_reward = "支路奖励：金币 +%d" % BRANCH_GOLD if room_index == 16 else "首领奖励：金币 +30 · 第二章试玩完成 · 第三章待开放"
	return super.try_exit()

func _choice_title(kind: StringName) -> String:
	if kind == &"branch":
		return "选择路线 · 清场后奖励 %d 金币" % BRANCH_GOLD
	if kind == &"supply":
		return "战前补给 · 当前生命 %d / %d" % [player.get_current_health(), player.get_max_health()]
	return super._choice_title(kind)

func _choice_options(kind: StringName) -> Array:
	if kind == &"branch":
		return [
			"高台上路 · 经左侧台阶登上中台迎战守卫\n躲过冲撞，等收招再反击",
			"地面下路 · 沿地面迎战 2 只甲虫\n避开落地灼烧圈，逐个反击",
		]
	if kind == &"supply":
		return ["恢复 %d 生命（实际 %d）" % [SUPPLY_HEAL, _supply_recovery()], "生命铸纹 · 最大生命及当前生命 +20（满层改领 %d 金币）" % SUPPLY_GOLD]
	return super._choice_options(kind)

func _supply_recovery() -> int:
	return mini(SUPPLY_HEAL, player.get_max_health() - player.get_current_health())

func _select_option(index: int) -> void:
	if choice_kind in [&"branch", &"supply"]:
		choose_final_option(index)
	else:
		super._select_option(index)

func choose_final_option(index: int) -> bool:
	var kind := choice_kind
	if index not in [0, 1] or kind not in [&"branch", &"supply"] or not _can_claim(kind):
		return false
	if kind == &"branch":
		branch_choices[37] = index
		rooms[16].enemies = rooms[16].branches[index]
		for spec: Dictionary in rooms[16].enemies:
			_spawn_enemy(spec)
		_close_choice()
		player.set_physics_process(true)
		last_reward = ""
		if not tutorial_enabled:
			last_reward = "已选择高台上路" if index == 0 else "已选择地面下路"
	else:
		if index == 0:
			last_reward = "战前补给 · 恢复 %d 点生命" % player.heal(SUPPLY_HEAL)
		elif not _grant_room_upgrade(&"vitality_rune"):
			gold += SUPPLY_GOLD
			last_reward = "战前补给 · 金币 +%d" % SUPPLY_GOLD
		else:
			last_reward = "战前补给 · 当前生命和上限 +20"
		claimed[rooms[room_index].id] = true
		_close_choice()
		_advance_room()
	return true

func restart_slice() -> void:
	branch_choices.clear()
	rooms = FINAL.rooms()
	super.restart_slice()

func _objective_text() -> String:
	if route_complete:
		return "第二章独立试玩已结算 · F2 可重新开始"
	if room_index == 16:
		return "在左侧路标交互，选择路线" if not branch_choices.has(37) else ("清理上路守卫，再前往出口" if branch_choices[37] == 0 else "清理下路两只甲虫，再前往出口")
	if room_index == 18:
		return "出口领取一次补给；下一房为章节首领"
	if room_index == 19:
		return "击败铸庭监炉者后前往出口" + (" · 核心过载，左右交替排热" if overheat else "")
	return super._objective_text()

func _completion_text() -> String:
	return "第二章试玩完成 · 第三章待开放"

func _branch_interaction_prompt() -> String:
	return "交互：上路 / 下路"

func _at_branch_sign() -> bool:
	return player.position.distance_squared_to(BRANCH_SIGN) < BRANCH_SIGN_REACH * BRANCH_SIGN_REACH

func _branch_sign_text() -> String:
	return _branch_interaction_prompt() if _at_branch_sign() else "靠近路标选择路线"

func _draw_branch_wayfinding() -> void:
	var high_contrast := input_settings.get_high_contrast_enabled()
	var accent := Color.WHITE if high_contrast else Color("#8ce1d5")
	if not branch_choices.has(37):
		var sign_face := Rect2(BRANCH_SIGN - Vector2(108, 95), Vector2(216, 38))
		var frame := accent if _at_branch_sign() else Color("#8ca8ad")
		draw_line(BRANCH_SIGN + Vector2(0, 33), sign_face.get_center(), frame.darkened(0.40), 5)
		draw_rect(sign_face, Color("#132a30"))
		draw_rect(sign_face, frame, false, 2.0 if high_contrast else 1.5)
		var font_size := 19 if input_settings.get_large_text_enabled() else 17
		draw_string(ThemeDB.fallback_font, sign_face.position + Vector2(6, 25), _branch_sign_text(), HORIZONTAL_ALIGNMENT_CENTER, sign_face.size.x - 12, font_size, frame)
	elif tutorial_enabled and player.position.x < platforms[2].position.x:
		var high_route: bool = branch_choices[37] == 0
		var step: Rect2 = platforms[1]
		var marker := step.position + Vector2(48, 14) if high_route else Vector2(430, platforms[0].position.y - 14)
		var direction := Vector2.UP if high_route else Vector2.RIGHT
		var wing := direction.orthogonal() * 6.0
		var panel := Rect2(marker - Vector2(14, 9), Vector2(28, 18))
		draw_rect(panel, Color("#132a30"))
		draw_polyline(PackedVector2Array([marker - direction * 3.0 - wing, marker + direction * 4.0, marker - direction * 3.0 + wing]), accent, 2.0, true)

func _draw() -> void:
	super._draw()
	if is_instance_valid(overseer) and overseer.is_core_pulse_active() and not player.is_dead():
		_draw_core_pulse()
	if room_index == 16 and not ritual_open and not player.is_dead():
		_draw_branch_wayfinding()
	if route_complete:
		_draw_completion_panel()

func _draw_completion_panel() -> void:
	draw_rect(Rect2(300, 240, 680, 190), Color("#19212b"))
	draw_string(ThemeDB.fallback_font, Vector2(380, 295), "余烬铸庭 · 20 房独立试玩已完成", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#ffce92"))
	draw_string(ThemeDB.fallback_font, Vector2(380, 338), "金币 %d · 强化 %d · 第三章待开放" % [gold, player.get_total_run_upgrade_count()], HORIZONTAL_ALIGNMENT_LEFT, -1, 21)
	draw_string(ThemeDB.fallback_font, Vector2(380, 390), "F2 重新试玩 · 当前未写入正式通关进度", HORIZONTAL_ALIGNMENT_LEFT, -1, 18)

func _draw_core_pulse() -> void:
	var warning: bool = overseer.state == BOSS.State.PULSE_WARNING
	var progress := clampf(1.0 - overseer.remaining / BOSS.PULSE_WARNING_DURATION, 0.0, 1.0) if warning else 1.0
	var intensity := 1.0 if warning else clampf(overseer.remaining / BOSS.PULSE_IMPACT_DURATION, 0.0, 1.0)
	var fill_opacity := 0.13
	if not warning:
		fill_opacity = 0.17 if input_settings.get_reduced_effects_enabled() else 0.36
	var color := Color("#ffca86") if warning else Color("#ff8155")
	var contrast := input_settings.get_high_contrast_enabled()
	var safe := BOSS.PULSE_SAFE_FOOTING
	for area in BOSS.PULSE_AREAS:
		draw_rect(area, Color(color, fill_opacity * intensity))
		draw_rect(area, Color(color, intensity), false, 2.0)
		for x in range(int(area.position.x) + 20, int(area.end.x) - 22, 48):
			var base := Vector2(x, area.end.y - 16.0)
			draw_polyline(PackedVector2Array([base - Vector2(10, 0), base - Vector2(0, 10), base + Vector2(10, 0)]), Color(color, 0.72 * intensity), 2.0, true)
	# Keep the body clearance visible on both sides of the center footing.
	var left_buffer := Rect2(BOSS.PULSE_SAFE_AREA.position, Vector2(BOSS.TARGET_HALF_SIZE.x, safe.size.y))
	var right_buffer := Rect2(Vector2(safe.end.x, safe.position.y), left_buffer.size)
	for buffer in [left_buffer, right_buffer]:
		draw_rect(buffer, Color(color, 0.10 * intensity))
		for y in range(int(buffer.position.y) + 5, int(buffer.end.y) - 4, 10):
			draw_line(Vector2(buffer.position.x + 2, y + 3), Vector2(buffer.end.x - 2, y - 3), Color(color, 0.65 * intensity), 1.5)
	var safe_color := Color("#77d9ff") if input_settings.get_color_blind_enabled() else Color("#9bf0e6")
	draw_rect(safe, Color(safe_color, 0.12 * intensity))
	draw_rect(safe, Color(safe_color, intensity), false, 3.0 if contrast else 2.0)
	var plate := Rect2(Vector2(safe.get_center().x - 144.0, safe.position.y - 44.0), Vector2(288.0, 34.0))
	draw_rect(plate, Color("#18252c"))
	draw_rect(plate, safe_color, false, 1.5)
	draw_rect(Rect2(plate.position + Vector2(4.0, 29.0), Vector2((plate.size.x - 8.0) * progress, 2.0)), color)
	var cue := "炉心震荡 · 跳起或进中央安全区" if warning else "中央安全区"
	var size := 18 if input_settings.get_large_text_enabled() else 16
	draw_string(ThemeDB.fallback_font, plate.position + Vector2(0.0, 22.0), cue, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, size, Color.WHITE if contrast else safe_color)

func _draw_forge_background() -> void:
	super._draw_forge_background()
	if room_index == 15:
		# Dim the back wall uniformly, before drawing treads, actors and warnings.
		draw_rect(Rect2(Vector2.ZERO, ROOM_SIZE), Color(0.02, 0.025, 0.05, 0.30))
