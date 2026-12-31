extends Area2D

@export var damage: float = 24.0
@export var attack_range: float = 92.0
@export var attack_arc_degrees: float = 90.0
@export var attack_cooldown: float = 0.55
@export var swing_active_time: float = 0.18
@export var swing_recovery_time: float = 0.18

var cooldown_remaining: float = 0.0
var swing_timer: float = 0.0
var swing_phase: int = 0  # 0=idle, 1=active, 2=recovery
var sector := ConvexPolygonShape2D.new()
var hit_ids: Dictionary = {}

func _ready() -> void:
	_update_swing_shape()
	var swing_collision := CollisionShape2D.new()
	swing_collision.shape = sector
	add_child(swing_collision)
	monitoring = false
	monitorable = false
	z_index = 3
	body_entered.connect(_on_body_entered)

func _update_swing_shape() -> void:
	var half_arc := deg_to_rad(attack_arc_degrees) * 0.5
	var points := PackedVector2Array([Vector2.ZERO])
	for index in 13:
		var angle := lerpf(-half_arc, half_arc, float(index) / 12.0)
		points.append(Vector2.from_angle(angle) * attack_range)
	sector.points = points

func _process(delta: float) -> void:
	cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
	if swing_phase == 0:
		return
	swing_timer -= delta
	if swing_phase == 1:
		if swing_timer <= 0.0:
			monitoring = false
			swing_phase = 2
			swing_timer = swing_recovery_time
		queue_redraw()
	elif swing_timer <= 0.0:
		swing_phase = 0

func try_attack(origin_direction: Vector2) -> bool:
	if swing_phase != 0 or cooldown_remaining > 0.0:
		return false
	rotation = origin_direction.angle()
	swing_phase = 1
	swing_timer = swing_active_time
	cooldown_remaining = attack_cooldown
	hit_ids.clear()
	monitoring = true
	queue_redraw()
	AudioManager.play_sfx_by_key(&"sand_blade", -3.0)
	return true

func cancel_attack() -> void:
	monitoring = false
	swing_phase = 0
	swing_timer = 0.0
	queue_redraw()

func _on_body_entered(body: Node2D) -> void:
	if swing_phase != 1 or not body.is_in_group("enemy") or not body.get("is_alive") or hit_ids.has(body.get_instance_id()):
		return
	hit_ids[body.get_instance_id()] = true
	var effects := get_tree().get_first_node_in_group("visual_effects")
	if effects != null:
		effects.call("play_sand_blade_hit", body.global_position, rotation)
	if hit_ids.size() == 1:
		AudioManager.play_sfx_by_key(&"sand_blade_hit")
	body.call("receive_hit", damage, global_position.direction_to(body.global_position))

func apply_upgrade(stat_key: StringName, amount: float) -> void:
	match stat_key:
		&"damage_multiplier":
			damage *= 1.0 + amount
		&"fire_rate_multiplier":
			attack_cooldown /= 1.0 + amount
			swing_active_time /= 1.0 + amount
			swing_recovery_time /= 1.0 + amount
		&"range_multiplier":
			attack_range *= 1.0 + amount
			_update_swing_shape()

func get_swing_angle() -> float:
	var half_arc := deg_to_rad(attack_arc_degrees) * 0.5
	if swing_phase == 2:
		return half_arc
	var progress := clampf(1.0 - swing_timer / swing_active_time, 0.0, 1.0)
	return lerpf(-half_arc, half_arc, progress)

func _draw() -> void:
	if swing_phase != 1:
		return
	var half_arc := deg_to_rad(attack_arc_degrees) * 0.5
	draw_colored_polygon(sector.points, Color(1.0, 0.68, 0.22, 0.18))
	draw_arc(Vector2.ZERO, attack_range, -half_arc, get_swing_angle(), 16, Color(1.0, 0.8, 0.37), 4.0)
