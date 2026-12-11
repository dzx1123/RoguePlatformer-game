extends RefCounted

const MID := preload("res://scripts/chapter2_mid_catalog.gd")
const BASE := preload("res://scripts/chapter2_slice_catalog.gd")

static func rooms() -> Array[Dictionary]:
	var result := MID.rooms()
	result.append_array([
		MID._room(36, "停炉栈道", &"walkway", &"clear", &"gold", [MID._caster(950, 480), BASE._directional_slime(550, 720), BASE._directional_slime(1040, 1180)], "沿左侧台阶先清投掷者 · 从台面左侧向下穿落，逐个处理史莱姆"),
		MID._room(37, "逆火环廊", &"ring", &"branch", &"gold", [], "在左侧路标选择路线 · 上台战守卫，走地面战双甲虫"),
		MID._room(38, "铸庭前室", &"antechamber", &"clear", &"gold", [MID._guard(620), MID._caster(975, 452), MID._beetle(1040)], "走高台先清投掷者 · 走地面可跳上左侧矮台躲冲撞"),
		MID._room(39, "监炉门前", &"boss_threshold", &"event", &"supply", [], "前往出口领取战前补给 · 下一房对阵铸庭监炉者"),
		MID._room(40, "监炉核心", &"core", &"boss", &"chapter", [BASE._enemy(&"forge_overseer", Vector2(870, 590))], "锤击和冲撞后可反击 · 炉心震荡时跳起或站进安全区"),
	])
	var walkway := BASE.room_by_number(result, 36)
	# Leave a landing strip between the right vent and the eastern slime's reach.
	walkway.heat = [Rect2(400, 580, 110, 40), Rect2(730, 580, 110, 40)]
	walkway.heat_damage = true
	for enemy: Dictionary in walkway.enemies:
		if enemy.get("directional_melee", false):
			enemy.defend_patrol_lane = true
	BASE.room_by_number(result, 37)["branches"] = [
		[BASE._enemy(&"forge_sentinel", Vector2(650, 392), 575, 725)],
		[MID._beetle(660), MID._beetle(1020)],
	]
	var core := BASE.room_by_number(result, 40)
	core.heat = [Rect2(290, 580, 190, 40), Rect2(860, 580, 190, 40)]
	core.heat_damage = true
	return result
