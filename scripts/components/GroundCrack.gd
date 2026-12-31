extends Node2D

const GroundCrackBeam := preload("res://scripts/components/GroundCrackBeam.gd")

@export var base_damage: float = 32.0
@export var base_cooldown: float = 6.5
@export var beam_length: float = 640.0
@export var beam_width: float = 44.0
@export var beam_thickness: float = 4.0
@export var beam_speed: float = 880.0
@export var beam_lifetime: float = 0.85

var upgrade_level: int = 0
var cooldown_remaining: float = 0.0
var is_targeting: bool = false
var target_position: Vector2 = Vector2.ZERO
var is_virtual_targeting: bool = false
var _player: Node2D = null

func _ready() -> void:
	_player = get_parent().get_parent() as Node2D
	InputAdapter.virtual_inputs_cleared.connect(_cancel_targeting)
	InputAdapter.set_ground_crack_cooldown(cooldown_remaining, _get_cooldown())

func _process(delta: float) -> void:
	cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
	InputAdapter.set_ground_crack_cooldown(cooldown_remaining, _get_cooldown())
	_update_virtual_targeting()
	if is_targeting and not is_virtual_targeting:
		target_position = get_global_mouse_position()
		queue_redraw()
	if InputAdapter.consume_ground_crack_requested():
		if is_targeting:
			_confirm_cast()
		else:
			_start_targeting()

func apply_upgrade(stat_key: StringName, amount: float) -> void:
	if stat_key == &"ground_crack_level":
		upgrade_level += int(amount)
		cooldown_remaining = minf(cooldown_remaining, _get_cooldown())
		InputAdapter.set_ground_crack_cooldown(cooldown_remaining, _get_cooldown())

func _input(event: InputEvent) -> void:
	if is_targeting and not is_virtual_targeting:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			target_position = get_global_mouse_position()
			_confirm_cast()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("toggle_pause"):
			_cancel_targeting()

func _update_virtual_targeting() -> void:
	var offset := InputAdapter.get_virtual_ground_crack_aim_offset()
	if InputAdapter.consume_virtual_ground_crack_cast():
		is_virtual_targeting = false
		target_position = global_position + offset
		_confirm_cast()
	elif InputAdapter.is_virtual_ground_crack_aiming():
		is_virtual_targeting = true
		is_targeting = true
		target_position = global_position + offset
		queue_redraw()
	elif is_virtual_targeting:
		_cancel_targeting()

func _start_targeting() -> void:
	if cooldown_remaining > 0.0:
		return
	is_targeting = true
	target_position = get_global_mouse_position()
	queue_redraw()

func _cancel_targeting() -> void:
	is_virtual_targeting = false
	is_targeting = false
	queue_redraw()

func _confirm_cast() -> void:
	if cooldown_remaining > 0.0:
		return
	is_targeting = false
	queue_redraw()
	var origin := _player.global_position if _player != null else global_position
	var direction := (target_position - origin)
	if direction.length_squared() < 1.0:
		direction = Vector2.RIGHT
	direction = direction.normalized()
	_spawn_beam(origin, direction)
	cooldown_remaining = _get_cooldown()
	InputAdapter.set_ground_crack_cooldown(cooldown_remaining, _get_cooldown())
	AudioManager.play_sfx_by_key(&"sand_ground_crack", -2.0)
	var controller := get_tree().get_first_node_in_group("game_controller")
	if controller != null and controller.has_method("shake_camera"):
		controller.call("shake_camera", 4.5)

func _spawn_beam(origin: Vector2, direction: Vector2) -> void:
	var world := get_tree().get_first_node_in_group("game_world")
	if world == null:
		world = get_tree().current_scene
	var beam := GroundCrackBeam.new()
	beam.collision_layer = 0
	beam.collision_mask = 2
	world.add_child(beam)
	beam.activate(origin, direction, _get_damage(), beam_length, beam_width, beam_thickness, beam_speed, beam_lifetime)

func _draw() -> void:
	if not is_targeting:
		return
	var origin := to_local(_player.global_position) if _player != null else Vector2.ZERO
	var end := to_local(target_position)
	var direction := (end - origin)
	if direction.length() < 1.0:
		direction = Vector2.RIGHT
	direction = direction.normalized()
	draw_set_transform(origin, direction.angle())
	var half_width := beam_width * 0.5
	draw_rect(Rect2(0, -half_width, beam_length, beam_width), Color("57280e59"))
	for y in [-half_width, half_width]:
		draw_dashed_line(Vector2(0, y), Vector2(beam_length, y), Color("ffe298"), 2.0, 12.0)
	for x in range(64, int(beam_length), 80):
		for step in 3:
			var offset := step * 4.0
			draw_rect(Rect2(x - offset, -offset - 2, 5, 4), Color("fff2c1"))
			draw_rect(Rect2(x - offset, offset - 2, 5, 4), Color("fff2c1"))
	draw_set_transform(origin + direction * beam_length, PI * 0.25)
	draw_rect(Rect2(-8, -8, 16, 16), Color("442317"))
	draw_rect(Rect2(-5, -5, 10, 10), Color("55eeed"))

func _get_damage() -> float:
	return base_damage * pow(1.18, float(upgrade_level))

func _get_cooldown() -> float:
	return maxf(4.0, base_cooldown - 0.3 * float(upgrade_level))
