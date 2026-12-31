extends Node2D

const SandTornado := preload("res://scripts/components/SandTornado.gd")

@export var base_damage_per_tick: float = 14.0
@export var base_cooldown: float = 9.5
@export var tornado_count: int = 8
@export var tornado_speed: float = 290.0
@export var tornado_distance: float = 540.0
@export var tornado_radius: float = 34.0
@export var tornado_lifetime: float = 1.9
@export var tornado_rotation_speed: float = 7.0

var upgrade_level: int = 0
var cooldown_remaining: float = 0.0
var _player: Node2D = null

func _ready() -> void:
	_player = get_parent().get_parent() as Node2D
	InputAdapter.set_eight_tornado_cooldown(cooldown_remaining, _get_cooldown())

func _process(delta: float) -> void:
	cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
	InputAdapter.set_eight_tornado_cooldown(cooldown_remaining, _get_cooldown())
	if InputAdapter.consume_eight_tornado_requested():
		_try_cast()

func apply_upgrade(stat_key: StringName, amount: float) -> void:
	if stat_key == &"eight_tornado_level":
		upgrade_level += int(amount)
		cooldown_remaining = minf(cooldown_remaining, _get_cooldown())
		InputAdapter.set_eight_tornado_cooldown(cooldown_remaining, _get_cooldown())

func _try_cast() -> void:
	if cooldown_remaining > 0.0:
		return
	var origin := _player.global_position if _player != null else global_position
	_spawn_all_tornadoes(origin)
	cooldown_remaining = _get_cooldown()
	InputAdapter.set_eight_tornado_cooldown(cooldown_remaining, _get_cooldown())
	AudioManager.play_sfx_by_key(&"sand_tornado", -2.0)
	var controller := get_tree().get_first_node_in_group("game_controller")
	if controller != null and controller.has_method("shake_camera"):
		controller.call("shake_camera", 4.0)

func _spawn_all_tornadoes(origin: Vector2) -> void:
	var world := get_tree().get_first_node_in_group("game_world")
	if world == null:
		world = get_tree().current_scene
	var step := TAU / float(tornado_count)
	for i in tornado_count:
		var angle := step * float(i)
		var direction := Vector2(cos(angle), sin(angle))
		var tornado := SandTornado.new()
		tornado.collision_layer = 0
		tornado.collision_mask = 2
		world.add_child(tornado)
		tornado.activate(origin, direction, _get_damage_per_tick(), tornado_speed, tornado_distance, tornado_radius, tornado_lifetime, tornado_rotation_speed)

func _get_damage_per_tick() -> float:
	return base_damage_per_tick * pow(1.16, float(upgrade_level))

func _get_cooldown() -> float:
	return maxf(6.5, base_cooldown - 0.5 * float(upgrade_level))
