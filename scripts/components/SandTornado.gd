extends Area2D

const TEXTURE := preload("res://assets/images/effects/fx_sand_tornado.png")
const FRAME_COUNT := 4

var direction: Vector2
var move_speed: float
var max_distance: float
var radius: float
var lifetime: float
var damage: float
var rotation_speed: float
var elapsed := 0.0
var distance_traveled := 0.0
var hit_ids := {}
var spin := 0.0
var frame := 0

func activate(origin: Vector2, dir: Vector2, amount: float, speed: float, dist: float, rad: float, life: float, rot_speed: float) -> void:
	global_position = origin
	direction = dir
	damage = amount
	move_speed = speed
	max_distance = dist
	radius = rad
	lifetime = life
	rotation_speed = rot_speed
	spin = dir.angle()
	z_index = -1
	modulate.a = 0.0
	var shape := CircleShape2D.new()
	shape.radius = radius
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	elapsed += delta
	var step := minf(move_speed * delta, max_distance - distance_traveled)
	distance_traveled += step
	global_position += direction * step
	# 用帧动画表现旋转，让八个方向的风柱始终直立。
	spin += rotation_speed * delta
	var next_frame := posmod(floori(spin * 2.0), FRAME_COUNT)
	if frame != next_frame or distance_traveled < radius * 3.0:
		frame = next_frame
		queue_redraw()
	var fade_out := minf((lifetime - elapsed) * 5.0, (max_distance - distance_traveled) / radius)
	modulate.a = clampf(minf(elapsed * 7.5, fade_out), 0.0, 1.0)
	if elapsed >= lifetime or distance_traveled >= max_distance:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("enemy") or hit_ids.has(body.get_instance_id()):
		return
	hit_ids[body.get_instance_id()] = true
	var hit_direction := global_position.direction_to(body.global_position)
	body.call("receive_hit", damage, direction if hit_direction.is_zero_approx() else hit_direction)

func _draw() -> void:
	var frame_size := TEXTURE.get_size() / Vector2(FRAME_COUNT, 1)
	# 风柱离开施法者时逐渐展开，避免八道龙卷风在起点重叠。
	var spread := clampf(distance_traveled / (radius * 2.6), 0.25, 1.0)
	var size := Vector2.ONE * roundf(radius * 2.35 * spread)
	var source := Rect2(Vector2(frame * frame_size.x, 0), frame_size)
	draw_texture_rect_region(TEXTURE, Rect2(-size * 0.5, size), source)
