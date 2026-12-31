extends Node2D

const ATTACK_MODE_RANGED := 0
const ATTACK_MODE_MELEE := 1
const SAND_BULLET := preload("res://assets/images/effects/fx_sand_bullet.png")
const SAND_BLADE := preload("res://assets/images/weapons/weapon_sand_blade_right.png")
const BLADE_GRIP := Vector2(12, 14)
const SWITCH_DURATION := 0.36

@onready var ranged_weapon = $"../RangedWeapon"
@onready var melee_weapon = $"../MeleeWeapon"

var attack_mode: int = ATTACK_MODE_RANGED
var switch_remaining := 0.0

func _ready() -> void:
	if GameManager.selected_character == null or GameManager.selected_character.character_id != &"sand_person":
		set_process(false)
		return
	# 先切换模式，避免按住普攻切到近战时远程武器在同一帧抢先发射。
	process_priority = -1
	z_index = 4
	ranged_weapon.follow_facing_when_idle = true
	ranged_weapon.fire_sfx = &"sand_cannon"
	# 炮身在选角头像中靠右，战斗时绕握柄旋转。
	ranged_weapon.arms_rifle_sprite.offset = Vector2(-101, -88)
	InputAdapter.attack_mode = attack_mode
	for bullet in ranged_weapon.bullet_pool:
		bullet.is_sand_crystal = true
		var sprite: Sprite2D = bullet.get_node("Sprite2D")
		sprite.texture = SAND_BULLET
		sprite.scale = Vector2.ONE

func _process(delta: float) -> void:
	if switch_remaining > 0.0 or attack_mode == ATTACK_MODE_MELEE:
		switch_remaining = maxf(0.0, switch_remaining - delta)
		queue_redraw()
	if InputAdapter.consume_toggle_attack_mode_requested():
		toggle_mode()
	if attack_mode != ATTACK_MODE_MELEE:
		return
	var manual := InputAdapter.consume_attack_requested() or InputAdapter.is_attack_held()
	if not manual and not InputAdapter.is_auto_attack_enabled():
		return
	if melee_weapon.cooldown_remaining > 0.0:
		return
	ranged_weapon.refresh_aim_direction()
	if ranged_weapon.has_aim_target():
		var target: Node2D = ranged_weapon.cached_target
		if global_position.distance_to(target.global_position) <= melee_weapon.attack_range:
			melee_weapon.try_attack(global_position.direction_to(target.global_position))
			return
	if manual:
		var direction := InputAdapter.get_move_vector()
		melee_weapon.try_attack(ranged_weapon.get_aim_direction() if direction.is_zero_approx() else direction)

func toggle_mode() -> void:
	attack_mode = ATTACK_MODE_MELEE if attack_mode == ATTACK_MODE_RANGED else ATTACK_MODE_RANGED
	InputAdapter.attack_mode = attack_mode
	var is_ranged := attack_mode == ATTACK_MODE_RANGED
	ranged_weapon.firing_enabled = is_ranged
	ranged_weapon.visible = is_ranged
	if is_ranged:
		melee_weapon.cancel_attack()
	var sound := &"sand_switch_ranged" if is_ranged else &"sand_switch_melee"
	AudioManager.play_sfx_by_key(sound, lerpf(-2.0, -12.0, switch_remaining / SWITCH_DURATION))
	switch_remaining = SWITCH_DURATION
	queue_redraw()

func _draw() -> void:
	if attack_mode != ATTACK_MODE_MELEE and switch_remaining <= 0.0:
		return
	var pivot: Node2D = ranged_weapon.aim_pivot
	var angle := pivot.rotation
	if melee_weapon.swing_phase != 0:
		var swing: float = melee_weapon.rotation + melee_weapon.get_swing_angle()
		var arc_tip: Vector2 = Vector2.from_angle(swing) * melee_weapon.attack_range
		angle = pivot.position.angle_to_point(arc_tip)
		if melee_weapon.swing_phase == 2:
			var recovery: float = 1.0 - melee_weapon.swing_timer / melee_weapon.swing_recovery_time
			angle = lerp_angle(angle, pivot.rotation, recovery)
	if attack_mode == ATTACK_MODE_MELEE:
		var blade_scale := Vector2(1.0, -1.0 if pivot.position.x < 0.0 else 1.0)
		draw_set_transform(pivot.position, angle, blade_scale * ranged_weapon.VISUAL_SCALE)
		draw_texture(SAND_BLADE, -BLADE_GRIP)
	if switch_remaining <= 0.0:
		return

	draw_set_transform(Vector2.ZERO)
	var t := 1.0 - switch_remaining / SWITCH_DURATION
	var ranged := attack_mode == ATTACK_MODE_RANGED
	var facing := signf(pivot.position.x)
	var accent := Color("53eade") if ranged else Color("ffe391")
	# 收沙时汇入炮芯，拔刀时亮点沿着当前刀锋掠过。
	var along_weapon := 12.0 if ranged else lerpf(5.0, 66.0, smoothstep(0.0, 0.68, t))
	var focus := (pivot.position + Vector2.from_angle(angle) * along_weapon).round()
	var spread := 1.0 - smoothstep(0.0, 0.72, t) if ranged else 1.0 - pow(1.0 - t, 3.0)
	var center := Vector2(0, -5).lerp(focus, 1.0 - spread if ranged else t * 0.68)
	var spin := facing * t * (-5.5 if ranged else 5.5)
	var fade := 1.0 - (smoothstep(0.4, 0.72, t) if ranged else smoothstep(0.52, 1.0, t))
	if spread > 0.18:
		for i in 2:
			var trail := PackedVector2Array()
			for j in 16:
				var angle_offset := spin + PI * i + j * 0.14
				var offset := Vector2.from_angle(angle_offset) * Vector2(59, 21) * spread
				offset.y += (j - 8) * 0.65 * spread
				trail.append((center + offset).round())
			var crest := trail.slice(3, 13)
			draw_polyline(trail, Color("64341b", fade * 0.88), 4.0)
			draw_polyline(crest, Color("64341b", fade), 7.0)
			draw_polyline(trail.slice(1), Color("f2aa40", fade), 2.0)
			draw_polyline(crest, Color("f2aa40", fade), 5.0)
			draw_polyline(trail.slice(4, 11), Color("fff2bf", fade), 2.0)
		for i in 16:
			var grain_offset := Vector2.from_angle(i * 2.4 + spin) * Vector2(73, 30)
			var point := (center + grain_offset * spread * (0.65 + 0.12 * (i % 4))).round()
			if point.y < -29.0 and absf(point.x) < 22.0:
				continue
			var size := Vector2.ONE * (4 if i % 3 == 0 else 2)
			draw_rect(Rect2(point - Vector2.ONE, size + Vector2.ONE * 2), Color("532813", fade))
			draw_rect(Rect2(point, size), Color(accent if i % 4 == 0 else Color("ffca58"), fade))
	var spark := roundf(13.0 * (1.0 - absf(t - (0.46 if ranged else 0.23)) * 3.0))
	if spark > 1.0:
		draw_rect(Rect2(focus - Vector2(spark, 1), Vector2(spark * 2, 2)), accent)
		draw_rect(Rect2(focus - Vector2(1, spark), Vector2(2, spark * 2)), accent)
		draw_set_transform(focus, PI * 0.25, Vector2.ONE * spark / 12.0)
		draw_rect(Rect2(-5, -5, 10, 10), accent)
		draw_rect(Rect2(-3, -3, 6, 6), Color("ffffee"))
