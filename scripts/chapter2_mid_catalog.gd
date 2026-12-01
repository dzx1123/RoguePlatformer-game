extends RefCounted

const BASE := preload("res://scripts/chapter2_slice_catalog.gd")

static func rooms() -> Array[Dictionary]:
	var result := BASE.rooms()
	result.append_array([
		_room(26, "守桥者", &"bridge", &"clear", &"gold", [_guard(740)], "守卫抬盾即锁定冲撞方向 · 跳过冲撞，等守卫停下再反击"),
		_room(27, "错层铸桥", &"bridge", &"clear", &"gold", [_guard(650), _caster(970, 490)], "上层可绕行接近投掷者 · 地面躲开守卫冲撞再反击"),
		_room(28, "铸火代价", &"court", &"event", &"toll", [], "出口可用 20 生命换取稀有强化 · 也可免费离开"),
		_room(29, "链架侧道", &"chain", &"clear", &"gold", [_basic(760), _basic(1040)], "高台宝箱可额外领取金币 · 清敌后右侧出口开放"),
		_room(30, "炉门守阵", &"bastion", &"clear", &"upgrade", [_guard(730), BASE._directional_slime(920, 1100)], "守卫冲撞后有反击窗口 · 跳过史莱姆咬击，留意增援落点"),
		_room(31, "灰烬孵场", &"hatchery", &"clear", &"gold", [_beetle(760)], "甲虫蜷缩后会短扑 · 避开落地灼烧圈再反击"),
		_room(32, "余烬夹道", &"ember_pass", &"clear", &"gold", [_beetle(660), _caster(980, 412)], "沿左侧三级台阶上行 · 从最高台落到右台接近投掷者"),
		_room(33, "熔流试炼", &"ring", &"trial", &"rare", [], "在出口选择是否挑战 · 击败两波敌人可获稀有武器强化"),
		_room(34, "冷却水庭", &"court", &"shop", &"shop", [], "从出口打开商店 · 最多购买一项，也可直接离开"),
		_room(35, "三炉联动", &"furnace_bank", &"clear", &"upgrade", [_guard(700), _beetle(1050)], "左右炉口交替排热 · 跳上中台避开首波冲撞"),
	])
	result[8]["chest"] = Vector2(650, 388)
	result[9]["waves"] = [[_guard(690), BASE._directional_slime(900, 1080)]]
	result[12]["waves"] = [[_beetle(670), _beetle(1020)], [_guard(700), _caster(960, 490)]]
	result[14]["waves"] = [[_caster(980, 497), _beetle(700)]]
	result[14]["heat"] = [Rect2(390, 580, 120, 40), Rect2(810, 580, 120, 40)]
	result[14]["heat_damage"] = true
	return result

static func _room(number: int, title: String, layout: StringName, goal: StringName, reward: StringName, enemies: Array, hint: String) -> Dictionary:
	return {"id": StringName("forge_%d" % number), "chapter": 2, "number": number, "title": title, "layout": layout, "goal": goal, "reward": reward, "enemies": enemies, "heat": [], "heat_damage": false, "hint": hint, "waves": []}

static func _basic(x: float) -> Dictionary:
	return BASE._enemy(&"basic", Vector2(x, 590), x - 90, x + 90)

static func _guard(x: float) -> Dictionary:
	return BASE._enemy(&"forge_sentinel", Vector2(x, 590), x - 160, x + 160)

static func _beetle(x: float) -> Dictionary:
	return BASE._enemy(&"ember_beetle", Vector2(x, 598), x - 140, x + 140)

static func _caster(x: float, y: float) -> Dictionary:
	return BASE._enemy(&"ember_caster", Vector2(x, y))
