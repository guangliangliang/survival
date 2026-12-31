extends Area2D

const TEXTURE := preload("res://assets/images/effects/fx_ground_crack.png")

var beam_length: float
var beam_width: float
var beam_thickness: float
var beam_speed: float
var damage: float
var lifetime: float
var elapsed := 0.0
var reach := 0.0
var hit_ids := {}
var collision := CollisionShape2D.new()
var shape := RectangleShape2D.new()

func activate(origin: Vector2, direction: Vector2, amount: float, length: float, width: float, thickness: float, speed: float, life: float) -> void:
	global_position = origin
	rotation = direction.angle()
	beam_length = length
	beam_width = width
	beam_thickness = thickness
	beam_speed = speed
	damage = amount
	lifetime = life
	z_index = -2
	shape.size = Vector2(1.0, beam_width)
	collision.shape = shape
	add_child(collision)
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	elapsed += delta
	if elapsed >= lifetime:
		queue_free()
		return
	if reach < beam_length:
		reach = minf(beam_speed * elapsed, beam_length)
		shape.size = Vector2(reach, beam_width)
		collision.position.x = reach * 0.5
	queue_redraw()
	modulate.a = clampf((lifetime - elapsed) * 8.0, 0.0, 1.0)

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("enemy") or hit_ids.has(body.get_instance_id()):
		return
	hit_ids[body.get_instance_id()] = true
	body.call("receive_hit", damage, Vector2.from_angle(rotation))

func _draw() -> void:
	if reach <= 0.0:
		return
	# 裂口留在原地，保留贴图末端的尖角作为推进的前沿。
	var tex_size := TEXTURE.get_size()
	var tip_length := minf(reach, beam_width * 0.6)
	var body_length := reach - tip_length
	var body_uv := Vector2(tex_size.x * body_length / beam_length, tex_size.y)
	var tip_uv := Vector2(tex_size.x * tip_length / beam_length, tex_size.y)
	if body_length > 0.0:
		draw_texture_rect_region(TEXTURE, Rect2(0, -beam_width * 0.5, body_length, beam_width), Rect2(Vector2.ZERO, body_uv))
	draw_texture_rect_region(TEXTURE, Rect2(body_length, -beam_width * 0.5, tip_length, beam_width), Rect2(tex_size - tip_uv, tip_uv))
	var spacing := beam_width * 0.6
	var last := floori(reach / spacing)
	for i in range(maxi(1, last - 7), last + 1):
		var x := i * spacing
		var t := (elapsed - x / beam_speed) / 0.2
		if t >= 1.0:
			continue
		var side := 1.0 if i % 2 == 0 else -1.0
		var pos := Vector2(x - t * 12.0, side * beam_width * (0.13 + 0.44 * sin(t * PI)))
		var size := Vector2.ONE * beam_thickness * (1.5 - t)
		draw_rect(Rect2(pos - Vector2.ONE, size + Vector2.ONE * 2), Color("532813"))
		draw_rect(Rect2(pos, size), Color("ffc957"))
	if reach < beam_length:
		var tip := Vector2(reach, 0)
		var ray := Vector2(beam_thickness, beam_width * 0.35)
		draw_rect(Rect2(tip - ray * 0.5, ray), Color("ffbf42"))
		draw_rect(Rect2(tip - Vector2(ray.y, ray.x) * 0.5, Vector2(ray.y, ray.x)), Color("fff4c2"))
