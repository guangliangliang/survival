extends Area2D

const TEXTURE := preload("res://assets/images/effects/fx_quicksand.png")

var radius: float
var lifetime: float
var tick_interval: float
var damage_per_tick: float
var slow_factor: float
var elapsed := 0.0
var tick_accumulator := 0.0
var enemies_inside := {}

func activate(center: Vector2, damage: float, rad: float, life: float, tick: float, slow: float) -> void:
	global_position = center
	damage_per_tick = damage
	radius = rad
	lifetime = life
	tick_interval = tick
	slow_factor = slow
	z_index = -3
	modulate.a = 0.0
	var shape := CircleShape2D.new()
	shape.radius = radius
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _physics_process(delta: float) -> void:
	elapsed += delta
	tick_accumulator += delta
	rotation -= delta * 0.65
	modulate.a = clampf(minf(elapsed * 9.0, (lifetime - elapsed) * 3.0), 0.0, 0.88)
	if floori(elapsed * 20.0) != floori((elapsed - delta) * 20.0):
		queue_redraw()
	if tick_accumulator >= tick_interval:
		tick_accumulator -= tick_interval
		for enemy: Node2D in enemies_inside.keys():
			if is_instance_valid(enemy) and enemy.get("is_alive") and global_position.distance_squared_to(enemy.global_position) <= radius * radius:
				enemy.call("receive_hit", damage_per_tick, Vector2.DOWN)
	if elapsed >= lifetime:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("enemy") and body.get("is_alive"):
		enemies_inside[body] = true
		body.call("add_slow", get_instance_id(), slow_factor)

func _on_body_exited(body: Node2D) -> void:
	if enemies_inside.erase(body):
		body.call("remove_slow", get_instance_id())

func _exit_tree() -> void:
	for enemy in enemies_inside:
		if is_instance_valid(enemy):
			enemy.call("remove_slow", get_instance_id())

func _draw() -> void:
	var size := Vector2.ONE * radius * 2.0
	draw_texture_rect(TEXTURE, Rect2(-size * 0.5, size), false)
	# 砂粒随旋臂向内收拢，中心亮点跟随每次伤害脉冲。
	for i in 12:
		var t := fmod(elapsed * 0.75 + i / 12.0, 1.0)
		var pos := (Vector2.from_angle(i * 2.4 + t * 4.0) * radius * (1.0 - t)).round()
		var grain := Vector2.ONE * (4.0 if t < 0.65 else 2.0)
		draw_rect(Rect2(pos - Vector2.ONE, grain + Vector2.ONE * 2), Color("5c2e16bd"))
		draw_rect(Rect2(pos, grain), Color("ffe79c"))
	var pulse := 1.0 - tick_accumulator / tick_interval
	var spark := 2.0 + 6.0 * pulse
	draw_rect(Rect2(-spark, -2, spark * 2, 4), Color("4ce9d7"))
	draw_rect(Rect2(-2, -spark, 4, spark * 2), Color("4ce9d7"))
	draw_rect(Rect2(-2, -2, 4, 4), Color("fff9cd"))
