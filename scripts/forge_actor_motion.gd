extends RefCounted

enum Clip {
	IDLE, CAST_LIFT, CAST_RELEASE, CAST_RETURN, SHIELD_LIFT, SHIELD_DRIVE,
	SHIELD_BRAKE, BEETLE_CROUCH, BEETLE_POUNCE, BEETLE_LAND, HAMMER_LIFT,
	HAMMER_DROP, HAMMER_RETURN, CORE_PULSE, OVERLOAD, HAMMER_SWING,
	CAST_DRAW, CAST_AIM, CAST_FOLLOW, SHIELD_SET, SHIELD_RESET,
	BEETLE_GATHER, BEETLE_TOUCHDOWN, BEETLE_SPREAD,
}

# Keyframes move the active limb, shift the torso, and load the leading leg.
# The source atlas supplies the held, extended, and fallen silhouettes.
const KEYS := {
	Clip.CAST_DRAW: [Vector4.ZERO, Vector4(0.05, -0.08, -0.03, 0.02), Vector4(0.03, -0.16, -0.07, 0.025)],
	Clip.CAST_LIFT: [Vector4(0.10, 0.22, -0.07, 0.025), Vector4(0.07, 0.12, -0.08, 0.02), Vector4(0.0, 0.0, -0.06, 0.04)],
	Clip.CAST_AIM: [Vector4(0.0, 0.0, -0.06, 0.04), Vector4(-0.07, -0.035, -0.09, 0.02), Vector4(0.0, 0.02, 0.0, 0.0)],
	Clip.CAST_RELEASE: [Vector4(-0.03, 0.01, 0.04, 0.03), Vector4(0.03, -0.02, 0.07, 0.0), Vector4(0.00, 0.01, 0.04, 0.0)],
	Clip.CAST_FOLLOW: [Vector4(0.0, 0.01, 0.04, 0.0), Vector4(-0.035, 0.10, 0.10, 0.03), Vector4(-0.10, 0.14, 0.08, 0.0)],
	Clip.CAST_RETURN: [Vector4(0.09, -0.14, 0.08, 0.00), Vector4(0.03, -0.045, 0.02, 0.025), Vector4.ZERO],
	Clip.SHIELD_SET: [Vector4.ZERO, Vector4(0.035, -0.07, -0.025, 0.03), Vector4(0.05, -0.12, -0.06, 0.0)],
	Clip.SHIELD_LIFT: [Vector4(0.05, -0.02, -0.06, 0.0), Vector4(0.025, -0.08, -0.075, 0.025), Vector4(-0.04, -0.11, -0.12, 0.0)],
	Clip.SHIELD_DRIVE: [Vector4(-0.06, 0.03, 0.02, 0.06), Vector4(0.09, -0.02, 0.1, -0.03), Vector4(0.06, 0.01, 0.08, 0.04)],
	Clip.SHIELD_BRAKE: [Vector4(0.06, 0.01, 0.08, 0.0), Vector4(0.14, -0.015, 0.10, 0.0), Vector4(0.02, -0.07, -0.04, 0.0)],
	Clip.SHIELD_RESET: [Vector4(0.02, -0.08, -0.04, 0.06), Vector4(-0.03, -0.025, -0.045, 0.025), Vector4.ZERO],
	Clip.BEETLE_GATHER: [Vector4.ZERO, Vector4(-0.025, 0.015, -0.025, -0.05), Vector4(-0.07, 0.045, -0.035, -0.07)],
	Clip.BEETLE_CROUCH: [Vector4.ZERO, Vector4(-0.06, 0.04, -0.02, -0.04), Vector4(-0.1, 0.06, -0.05, -0.10)],
	Clip.BEETLE_POUNCE: [Vector4(-0.02, -0.04, 0.05, 0.08), Vector4(0.09, -0.09, 0.08, 0.16), Vector4(0.15, 0.05, 0.07, 0.0)],
	Clip.BEETLE_TOUCHDOWN: [Vector4(0.15, 0.05, 0.07, 0.0), Vector4(0.115, 0.05, 0.03, 0.0), Vector4(0.07, 0.02, 0.0, 0.0)],
	Clip.BEETLE_LAND: [Vector4(0.07, 0.02, 0.0, 0.0), Vector4(0.17, 0.12, 0.035, 0.0), Vector4(0.11, 0.09, 0.0, 0.0)],
	Clip.BEETLE_SPREAD: [Vector4(0.11, 0.09, 0.0, 0.0), Vector4(0.155, 0.07, 0.04, 0.0), Vector4.ZERO],
	Clip.HAMMER_LIFT: [Vector4.ZERO, Vector4(0.0, 0.0, -0.035, 0.0), Vector4(0.0, 0.0, -0.055, 0.025)],
	Clip.HAMMER_SWING: [Vector4(0.0, 0.0, -0.055, 0.025), Vector4(0.0, 0.0, -0.015, 0.015), Vector4(0.0, 0.0, 0.035, 0.0)],
	Clip.HAMMER_DROP: [Vector4(0.0, 0.0, 0.035, 0.0), Vector4(0.0, 0.0, 0.055, 0.0), Vector4(0.0, 0.0, 0.035, 0.0)],
	Clip.HAMMER_RETURN: [Vector4(0.0, 0.0, 0.035, 0.0), Vector4(0.0, 0.0, -0.02, 0.02), Vector4.ZERO],
	Clip.CORE_PULSE: [Vector4(-0.02, 0.06, -0.03, 0.0), Vector4(0.05, -0.16, 0.04, 0.0), Vector4.ZERO],
	Clip.OVERLOAD: [Vector4(0.03, 0.09, 0.0, 0.0), Vector4(-0.08, 0.05, -0.04, -0.05), Vector4(0.07, -0.14, 0.0, 0.04), Vector4.ZERO],
}

const CONTACT_FRACTION := 0.56
const STRIDE_FACTOR := 0.42
const GAIT_LIFT := [0.11, 0.07, 0.15, 0.09]

## Visual gait is measured in travelled pixels rather than wall-clock time.
var phase := 0.0
var weight := 0.0
var shape := Vector2.ONE
var facing := 1.0

func advance(delta: float, horizontal_speed: float, grounded: bool, walking: bool, target_shape: Vector2, target_facing: float, stride_length: float) -> void:
	var moving := walking and grounded and absf(horizontal_speed) > 10.0
	weight = move_toward(weight, 1.0 if moving else 0.0, delta * 9.0)
	if moving:
		phase = fposmod(phase + absf(horizontal_speed) * delta * TAU / stride_length, TAU)
	shape = shape.lerp(target_shape, 1.0 - exp(-delta * 22.0))
	if absf(target_facing) > 0.1:
		facing = signf(target_facing)

static func _step(cycle: float) -> Vector2:
	var progress := fposmod(cycle / TAU, 1.0)
	if progress < CONTACT_FRACTION:
		return Vector2(lerpf(0.5, -0.5, progress / CONTACT_FRACTION), 0.0)
	var swing := (progress - CONTACT_FRACTION) / (1.0 - CONTACT_FRACTION)
	return Vector2(lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, swing)), -sin(swing * PI))

static func gait_offset(uv: Vector2, cycle: float, amount: float, height: float, row: int) -> Vector2:
	var insect := row == 2
	var sole := 1.0 if row == 3 else (0.92 if insect else 0.95)
	var lower := smoothstep(0.47 if insect else 0.56, sole, uv.y)
	var side := smoothstep(0.38, 0.62, uv.x)
	if insect:
		# The outer visible legs move together, while the middle pair braces.
		side = smoothstep(0.28, 0.46, uv.x) * (1.0 - smoothstep(0.58, 0.74, uv.x))
	var step := _step(cycle).lerp(_step(cycle + PI), side)
	# During stance, the boot's mesh travel cancels the actor's horizontal travel.
	var stride := height * (0.22 if row == 3 else STRIDE_FACTOR * CONTACT_FRACTION)
	var lift: float = height * GAIT_LIFT[row]
	var bob := Vector2(sin(cycle) * 0.018, -absf(sin(cycle)) * 0.025) if row == 3 else Vector2(sin(cycle) * 0.021, -absf(sin(cycle * 2.0 - 0.4)) * 0.022)
	var body := bob * (1.0 - lower) * height
	var feet := step * Vector2(stride, lift) * lower
	if row == 1:
		# The shield is a rigid prop, even where it overlaps the moving boots.
		var shield := smoothstep(0.66, 0.78, uv.x) * smoothstep(0.17, 0.28, uv.y)
		feet = feet.lerp(Vector2(sin(cycle) * height * 0.025, 0.0), shield)
	return (feet + body) * amount


static func articulated_offset(uv: Vector2, joint: Vector2, keys: Vector4, height: float, row: int, clip: Clip, progress: float) -> Vector2:
	if row == 3 or clip == Clip.CAST_RELEASE:
		return action_offset(uv, joint, keys, height, false)
	var lower := smoothstep(0.50 if row == 2 else 0.56, 0.94, uv.y)
	var side := smoothstep(0.38, 0.62, uv.x) * 2.0 - 1.0
	var part_weight := 1.0 - smoothstep(0.14, 0.49, uv.distance_to(joint))
	var body := Vector2(keys.z, absf(keys.z) * 0.25) * (1.0 - lower)
	var part := Vector2(keys.x, keys.y) * part_weight * (1.0 - lower)
	var foot := Vector2(keys.z * side * 0.38, -maxf(0.0, keys.w * side)) * lower
	if row == 1:
		# The plate stays rigid while the torso and exposed boot catch its weight.
		var shield := smoothstep(0.59, 0.76, uv.x) * smoothstep(0.18, 0.34, uv.y)
		if clip == Clip.SHIELD_DRIVE:
			var step := _step(progress * TAU).lerp(_step(progress * TAU + PI), (side + 1.0) * 0.5)
			foot += step * Vector2(0.11, 0.085) * lower
		var shield_motion := Vector2(keys.x, minf(keys.y, 1.0 - uv.y))
		return (body + part + foot).lerp(shield_motion, shield) * height
	if row == 2:
		# Spread planted claws laterally while the shell compresses above them.
		var spread := absf(keys.x) * (2.0 * uv.x - 1.0)
		foot.x += spread * lower
		body.y += maxf(0.0, keys.y - 0.01) * (1.0 - lower) * 0.55
	return (body + part + foot) * height

static func sample_clip(clip: Clip, progress: float) -> Vector4:
	if clip == Clip.IDLE:
		return Vector4.ZERO
	var keys: Array = KEYS[clip]
	var cursor := clampf(progress, 0.0, 1.0) * (keys.size() - 1)
	var index := mini(int(cursor), keys.size() - 2)
	var first: Vector4 = keys[index]
	return first.lerp(keys[index + 1], smoothstep(0.0, 1.0, cursor - index))

static func action_offset(uv: Vector2, joint: Vector2, keys: Vector4, height: float, insect: bool) -> Vector2:
	# The wrist moves farther than the elbow. Bottom vertices stay on or above
	# the sole line, including during the insect's landing compression.
	var joint_weight := 1.0 - smoothstep(0.07, 0.53, uv.distance_to(joint))
	var lower := smoothstep(0.48 if insect else 0.56, 1.0, uv.y)
	var front := smoothstep(0.39, 0.69, uv.x)
	var arm := Vector2(keys.x, keys.y) * joint_weight * (1.0 - lower)
	var lean := Vector2(keys.z, absf(keys.z) * 0.24) * (1.0 - lower)
	var leg := Vector2(keys.z * 0.55 * (front * 2.0 - 1.0), -maxf(0.0, keys.w * (front * 2.0 - 1.0))) * lower
	return (arm + lean + leg) * height
