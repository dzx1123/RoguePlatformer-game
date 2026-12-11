extends RefCounted

## Independent playable slice; no persistent run rewards are written.
const LAYOUTS := {
	&"hatchery": [Rect2(-40, 620, 1360, 100), Rect2(220, 540, 170, 34), Rect2(430, 460, 190, 36), Rect2(660, 460, 180, 36), Rect2(880, 540, 220, 34)],
	&"ember_pass": [Rect2(-40, 620, 1360, 100), Rect2(200, 530, 180, 34), Rect2(420, 440, 180, 36), Rect2(640, 350, 190, 38), Rect2(870, 440, 220, 36)],
	&"core": [Rect2(-40, 620, 1360, 100), Rect2(250, 528, 246, 32), Rect2(844, 516, 220, 32)],
	&"entry": [Rect2(-40, 620, 1360, 100), Rect2(210, 550, 160, 32), Rect2(390, 480, 160, 32), Rect2(570, 410, 240, 38), Rect2(830, 480, 160, 32), Rect2(1010, 550, 140, 32)],
	&"practice": [Rect2(-40, 620, 1360, 100), Rect2(240, 520, 220, 32), Rect2(480, 420, 180, 32), Rect2(690, 520, 220, 32)],
	&"hall": [Rect2(-40, 620, 1360, 100), Rect2(250, 520, 240, 36), Rect2(540, 420, 220, 36), Rect2(830, 520, 250, 36)],
	&"trial_gate": [Rect2(-40, 620, 1360, 100), Rect2(192, 532, 200, 34), Rect2(420, 449, 248, 32), Rect2(710, 422, 150, 32), Rect2(889, 510, 232, 36)],
	&"court": [Rect2(-40, 620, 1360, 100), Rect2(240, 540, 200, 34), Rect2(480, 460, 300, 38), Rect2(820, 540, 200, 34)],
	&"bridge": [Rect2(-40, 620, 1360, 100), Rect2(250, 520, 240, 26), Rect2(560, 420, 210, 26), Rect2(860, 520, 240, 26)],
	&"cross_bridge": [Rect2(-40, 620, 1360, 100), Rect2(220, 548, 205, 30), Rect2(453, 477, 175, 27), Rect2(663, 421, 178, 29), Rect2(878, 518, 225, 30)],
	&"tribute_altar": [Rect2(-40, 620, 1360, 100), Rect2(745, 545, 282, 34)],
	&"water_market": [Rect2(-40, 620, 1360, 100), Rect2(247, 558, 220, 32), Rect2(510, 506, 260, 32), Rect2(824, 550, 210, 34)],
	&"boss_threshold": [Rect2(-40, 620, 1360, 100), Rect2(198, 546, 264, 35), Rect2(813, 546, 265, 35)],
	&"bastion": [Rect2(-40, 620, 1360, 100), Rect2(200, 530, 210, 36), Rect2(450, 440, 200, 36), Rect2(700, 440, 180, 36), Rect2(920, 530, 190, 36)],
	&"chain": [Rect2(-40, 620, 1360, 100), Rect2(260, 520, 210, 26), Rect2(540, 420, 230, 26), Rect2(850, 520, 230, 26)],
	&"walkway": [Rect2(-40, 620, 1360, 100), Rect2(202, 540, 188, 32), Rect2(426, 460, 222, 32), Rect2(693, 410, 132, 30), Rect2(876, 510, 234, 34)],
	&"ring": [Rect2(-40, 620, 1360, 100), Rect2(240, 520, 260, 26), Rect2(550, 420, 200, 26), Rect2(800, 520, 270, 26)],
	&"furnace_bank": [Rect2(-40, 620, 1360, 100), Rect2(268, 527, 223, 34), Rect2(516, 456, 238, 32), Rect2(838, 525, 232, 36)],
	&"antechamber": [Rect2(-40, 620, 1360, 100), Rect2(216, 538, 284, 34), Rect2(426, 454, 220, 34), Rect2(714, 400, 154, 32), Rect2(908, 480, 210, 34)],
}

static func rooms() -> Array[Dictionary]:
	return [
		{"id": &"forge_21", "chapter": 2, "number": 21, "title": "铸庭入口", "layout": &"entry", "goal": &"reach", "enemies": [], "heat": [Rect2(590, 580, 120, 40)], "heat_damage": false, "reward": &"none", "hint": "沿台阶练习换层，出口在右侧 · 地面斜纹预告排热，本房不伤人"},
		{"id": &"forge_22", "chapter": 2, "number": 22, "title": "排热走廊", "layout": &"practice", "goal": &"clear", "enemies": [_directional_slime(750, 970, 830), _directional_slime(930, 1110, 1040)], "heat": [Rect2(340, 580, 120, 40)], "heat_damage": true, "reward": &"gold", "hint": "炉口排热时可走石台绕过 · 史莱姆缩身后只咬前方"},
		{"id": &"forge_23", "chapter": 2, "number": 23, "title": "第一炉火", "layout": &"hall", "goal": &"clear", "enemies": [_enemy(&"ember_caster", Vector2(950, 492))], "heat": [], "heat_damage": false, "reward": &"gold", "hint": "熔火弹锁定落点后不再追踪 · 走出预警圈或跳上石台"},
		{"id": &"forge_24", "chapter": 2, "number": 24, "title": "冷却仪式", "layout": &"court", "goal": &"event", "enemies": [], "heat": [], "heat_damage": false, "reward": &"ritual", "hint": "在出口选择回血或冷却下一房炉口 · 冷却后仍需躲避熔火弹"},
		{"id": &"forge_25", "chapter": 2, "number": 25, "title": "炉口试炼", "layout": &"trial_gate", "goal": &"clear", "enemies": [_enemy(&"ember_caster", Vector2(950, 482)), _directional_slime(560, 745, 645), _directional_slime(950, 1110, 1040)], "heat": [Rect2(380, 580, 108, 40), Rect2(782, 580, 108, 40)], "heat_damage": true, "reward": &"upgrade", "hint": "走左侧台阶，先处理投掷者 · 地面等炉口冷却后逐个接敌"},
	]

static func _enemy(kind: StringName, position: Vector2, left: float = 0, right: float = 0) -> Dictionary:
	return {"kind": kind, "position": position, "left": left, "right": right}

static func _directional_slime(left: float, right: float, spawn_x: float = INF) -> Dictionary:
	var x := (left + right) * 0.5 if is_inf(spawn_x) else spawn_x
	var spec := _enemy(&"basic", Vector2(x, 590), left, right)
	spec["directional_melee"] = true
	return spec

static func room_by_number(data: Array[Dictionary], number: int) -> Dictionary:
	for room in data:
		if int(room.get("number", -1)) == number:
			return room
	push_error("Chapter 2 catalog is missing room %d" % number)
	return {}

static func validate(data: Array[Dictionary]) -> PackedStringArray:
	var errors := PackedStringArray()
	var ids := {}
	for i in data.size():
		var room := data[i]
		if ids.has(room.get("id")) or str(room.get("id", "")).is_empty():
			errors.append("Missing or duplicate room ID")
		ids[room.get("id")] = true
		if room.get("chapter") != 2 or room.get("number") != 21 + i:
			errors.append("Invalid room sequence")
		if not LAYOUTS.has(room.get("layout")):
			errors.append("Unknown layout")
		if room.get("goal") not in [&"reach", &"clear", &"event", &"trial", &"shop", &"branch", &"boss"] or room.get("reward") not in [&"none", &"gold", &"ritual", &"upgrade", &"toll", &"rare", &"shop", &"supply", &"chapter"]:
			errors.append("Unknown goal or reward")
		_validate_room_setup(room, errors)
		var specs: Array = room.get("enemies", []).duplicate()
		for wave: Array in room.get("waves", []):
			specs.append_array(wave)
		for branch: Array in room.get("branches", []):
			specs.append_array(branch)
		for enemy: Dictionary in specs:
			if enemy.get("kind") not in [&"basic", &"ember_caster", &"forge_sentinel", &"ember_beetle", &"forge_overseer"]:
				errors.append("Enemy outside slice roster")
			var first_room := int({&"basic": 21, &"ember_caster": 23, &"forge_sentinel": 26, &"ember_beetle": 31, &"forge_overseer": 40}.get(enemy.get("kind"), 21))
			if int(room.get("number", 0)) < first_room:
				errors.append("Enemy introduced too early")
			_validate_enemy_seat(room, enemy, errors)
	return errors

static func _validate_room_setup(room: Dictionary, errors: PackedStringArray) -> void:
	var number := int(room.get("number", 0))
	match number:
		29:
			if not (room.get("chest") is Vector2):
				errors.append("Room 29 side chest is not set")
		30:
			var reinforcement: Array = room.get("waves", [])
			if reinforcement.size() != 1 or not (reinforcement[0] is Array) or (reinforcement[0] as Array).size() != 2:
				errors.append("Room 30 reinforcement wave is not set")
		33:
			if room.get("waves", []).size() != 2:
				errors.append("Room 33 trial waves are not set")
		35, 36, 40:
			if room.get("heat", []).size() != 2 or not bool(room.get("heat_damage", false)):
				errors.append("Room %d alternating floor heat is not set" % number)
		37:
			var branches: Array = room.get("branches", [])
			if branches.size() != 2 or not (branches[0] is Array) or not (branches[1] is Array) or (branches[0] as Array).size() != 1 or (branches[1] as Array).size() != 2:
				errors.append("Room 37 routes are not set")
	for heat in room.get("heat", []):
		var zone := heat as Rect2
		if not is_equal_approx(zone.position.y, 580.0) or not is_equal_approx(zone.size.y, 40.0):
			errors.append("Room %d heat zone is not seated on the floor" % number)

static func _validate_enemy_seat(room: Dictionary, enemy: Dictionary, errors: PackedStringArray) -> void:
	if not LAYOUTS.has(room.get("layout")) or not (enemy.get("position") is Vector2):
		return
	var spawn: Vector2 = enemy.get("position")
	var feet_y := spawn.y + (24.0 if enemy.get("kind") == &"forge_overseer" else 22.0)
	var support := _floor_top(room.get("layout"), spawn.x, feet_y)
	if support < 0.0 or support - feet_y > 16.0:
		errors.append("Room %d enemy is not seated on its platform" % int(room.get("number", 0)))
		return
	var left := float(enemy.get("left", 0.0))
	var right := float(enemy.get("right", 0.0))
	if right <= left:
		return
	for edge in [left, right]:
		if absf(_floor_top(room.get("layout"), edge, feet_y) - support) > 4.0:
			errors.append("Room %d enemy patrol leaves its platform" % int(room.get("number", 0)))
			return

static func _floor_top(layout: Variant, x: float, feet_y: float) -> float:
	var best := -1.0
	if not LAYOUTS.has(layout):
		return best
	for rect: Rect2 in LAYOUTS[layout]:
		if x < rect.position.x + 8.0 or x > rect.end.x - 8.0:
			continue
		if rect.position.y < feet_y - 4.0:
			continue
		if best < 0.0 or rect.position.y < best:
			best = rect.position.y
	return best
