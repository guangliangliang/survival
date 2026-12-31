extends Node2D

const QuicksandField := preload("res://scripts/components/QuicksandField.gd")

@export var base_damage_per_tick: float = 7.0
@export var base_cooldown: float = 8.0
@export var field_radius: float = 92.0
@export var field_lifetime: float = 4.0
@export var field_tick_interval: float = 0.3
@export var field_slow_factor: float = 0.5
@export var max_concurrent_fields: int = 3
@export var cast_range: float = 520.0

var upgrade_level: int = 0
var cooldown_remaining: float = 0.0
var is_targeting: bool = false
var target_position: Vector2 = Vector2.ZERO
var is_virtual_targeting: bool = false
var active_fields: Array[Area2D] = []
var _player: Node2D = null

func _ready() -> void:
	_player = get_parent().get_parent() as Node2D
	InputAdapter.virtual_inputs_cleared.connect(_cancel_targeting)
	InputAdapter.set_quicksand_cooldown(cooldown_remaining, _get_cooldown())

func _process(delta: float) -> void:
	cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
	InputAdapter.set_quicksand_cooldown(cooldown_remaining, _get_cooldown())
	_update_virtual_targeting()
	if is_targeting and not is_virtual_targeting:
		target_position = get_global_mouse_position()
		queue_redraw()
	if InputAdapter.consume_quicksand_requested():
		if is_targeting:
			_confirm_cast()
		else:
			_start_targeting()

func apply_upgrade(stat_key: StringName, amount: float) -> void:
	if stat_key == &"quicksand_level":
		upgrade_level += int(amount)
		cooldown_remaining = minf(cooldown_remaining, _get_cooldown())
		InputAdapter.set_quicksand_cooldown(cooldown_remaining, _get_cooldown())

func _input(event: InputEvent) -> void:
	if is_targeting and not is_virtual_targeting:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			target_position = get_global_mouse_position()
			_confirm_cast()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("toggle_pause"):
			_cancel_targeting()

func _update_virtual_targeting() -> void:
	var offset := InputAdapter.get_virtual_quicksand_aim_offset()
	if InputAdapter.consume_virtual_quicksand_cast():
		is_virtual_targeting = false
		target_position = global_position + offset
		_confirm_cast()
	elif InputAdapter.is_virtual_quicksand_aiming():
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
	var offset := target_position - origin
	if offset.length() > cast_range:
		offset = offset.normalized() * cast_range
	var spawn_pos := origin + offset
	_spawn_field(spawn_pos)
	cooldown_remaining = _get_cooldown()
	InputAdapter.set_quicksand_cooldown(cooldown_remaining, _get_cooldown())
	AudioManager.play_sfx_by_key(&"sand_quicksand", -2.5)

func _spawn_field(spawn_position: Vector2) -> void:
	while active_fields.size() >= max_concurrent_fields:
		var oldest: Area2D = active_fields.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var world := get_tree().get_first_node_in_group("game_world")
	if world == null:
		world = get_tree().current_scene
	var field := QuicksandField.new()
	field.collision_layer = 0
	field.collision_mask = 2
	world.add_child(field)
	field.tree_exited.connect(_on_field_exited.bind(field))
	field.activate(spawn_position, _get_damage_per_tick(), field_radius, field_lifetime, field_tick_interval, field_slow_factor)
	active_fields.append(field)

func _on_field_exited(field: Area2D) -> void:
	var idx := active_fields.find(field)
	if idx >= 0:
		active_fields.remove_at(idx)

func _draw() -> void:
	if not is_targeting:
		return
	var origin := to_local(_player.global_position) if _player != null else Vector2.ZERO
	var offset := to_local(target_position) - origin
	if offset.length() > cast_range:
		offset = offset.normalized() * cast_range
	var preview_pos := origin + offset
	draw_arc(origin, cast_range, 0.0, TAU, 96, Color("ffe29888"), 2.0)
	var size := Vector2.ONE * field_radius * 2.0
	draw_texture_rect(QuicksandField.TEXTURE, Rect2(preview_pos - size * 0.5, size), false, Color(1, 1, 1, 0.45))
	draw_arc(preview_pos, field_radius, 0.0, TAU, 64, Color("ffedaf"), 2.0)
	for i in 4:
		draw_set_transform(preview_pos, i * PI * 0.5)
		draw_rect(Rect2(field_radius - 5, -10, 10, 20), Color("4b2819"))
		draw_rect(Rect2(field_radius - 2, -7, 4, 14), Color("ffde86"))
	draw_set_transform(preview_pos, PI * 0.25)
	draw_rect(Rect2(-8, -8, 16, 16), Color("442317"))
	draw_rect(Rect2(-5, -5, 10, 10), Color("55eeed"))

func _get_damage_per_tick() -> float:
	return base_damage_per_tick * pow(1.18, float(upgrade_level))

func _get_cooldown() -> float:
	return maxf(5.0, base_cooldown - 0.4 * float(upgrade_level))
