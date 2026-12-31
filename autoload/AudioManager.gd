extends Node

const MUSIC := {
	&"menu": "res://assets/audio/music/music_menu_village.ogg",
	&"battle": "res://assets/audio/music/music_battle_patrol.ogg",
	&"boss": "res://assets/audio/music/music_boss_last_defense.ogg",
}

const SFX := {
	&"player_rifle": [
		"res://assets/audio/sfx/sfx_player_rifle.wav",
	],
	&"sand_cannon": ["res://assets/audio/sfx/sfx_sand_cannon.wav"],
	&"sand_blade": ["res://assets/audio/sfx/sfx_sand_blade.wav"],
	&"sand_crystal_hit": ["res://assets/audio/sfx/sfx_sand_crystal_hit.wav"],
	&"sand_blade_hit": ["res://assets/audio/sfx/sfx_sand_blade_hit.wav"],
	&"sand_switch_melee": ["res://assets/audio/sfx/sfx_sand_switch_melee.wav"],
	&"sand_switch_ranged": ["res://assets/audio/sfx/sfx_sand_switch_ranged.wav"],
	&"sand_ground_crack": ["res://assets/audio/sfx/sfx_sand_ground_crack.wav"],
	&"sand_tornado": ["res://assets/audio/sfx/sfx_sand_tornado.wav"],
	&"sand_quicksand": ["res://assets/audio/sfx/sfx_sand_quicksand.wav"],
	&"bullet_hit": [
		"res://assets/audio/sfx/sfx_bullet_hit.wav",
	],
	&"enemy_death": [
		"res://assets/audio/sfx/sfx_enemy_death.wav",
	],
	&"player_hurt": [
		"res://assets/audio/sfx/sfx_player_hurt.wav",
	],
	&"enemy_rifle": [
		"res://assets/audio/sfx/sfx_enemy_rifle.wav",
	],
	&"enemy_projectile_pass": [
		"res://assets/audio/sfx/sfx_enemy_projectile_pass.wav",
	],
	&"enemy_melee_swing": [
		"res://assets/audio/sfx/sfx_enemy_melee_swing.wav",
	],
	&"porcupine_thorn": [
		"res://assets/audio/sfx/sfx_porcupine_thorn_shot.wav",
	],
	&"wizard_orb": [
		"res://assets/audio/sfx/sfx_wizard_orb_cast.wav",
	],
	&"laser_sweep": [
		"res://assets/audio/sfx/sfx_laser_sweep.wav",
	],
	&"lightning_storm": [
		"res://assets/audio/sfx/sfx_lightning_storm.wav",
	],
	&"sword_rain": [
		"res://assets/audio/sfx/sfx_sword_rain.wav",
	],
	&"heal_cast": [
		"res://assets/audio/sfx/sfx_heal_cast.wav",
	],
	&"dash_cast": [
		"res://assets/audio/sfx/sfx_dash_cast.wav",
	],
	&"enemy_projectile_land": [
		"res://assets/audio/sfx/sfx_enemy_projectile_land.wav",
	],
	&"flywheel_loop": [
		"res://assets/audio/sfx/sfx_flywheel_loop.wav",
	],
	&"flywheel_hit": [
		"res://assets/audio/sfx/sfx_flywheel_hit.wav",
	],
	&"exp_pickup": [
		"res://assets/audio/sfx/sfx_exp_pickup.wav",
	],
	&"level_up": ["res://assets/audio/sfx/sfx_level_up.wav"],
	&"upgrade_select": ["res://assets/audio/sfx/sfx_upgrade_select.wav"],
	&"upgrade_panel_open": ["res://assets/audio/sfx/sfx_upgrade_panel_open.wav"],
	&"weapon_unlock": ["res://assets/audio/sfx/sfx_weapon_unlock.wav"],
	&"boss_warning": ["res://assets/audio/sfx/sfx_boss_warning.wav"],
	&"boss_hit": [
		"res://assets/audio/sfx/sfx_boss_hit.wav",
	],
	&"boss_death": ["res://assets/audio/sfx/sfx_boss_death.wav"],
	&"victory": ["res://assets/audio/music/sfx_victory.ogg"],
	&"defeat": ["res://assets/audio/music/sfx_defeat.ogg"],
}

const UI := {
	&"invalid": "res://assets/audio/sfx/ui_invalid.wav",
}

const SFX_POOL_SIZE := 18
const UI_POOL_SIZE := 6
const MOBILE_SFX_THROTTLE := {
	&"bullet_hit": 0.05,
	&"sand_crystal_hit": 0.05,
	&"enemy_death": 0.08,
	&"enemy_melee_swing": 0.12,
	&"enemy_rifle": 0.1,
	&"porcupine_thorn": 0.1,
	&"wizard_orb": 0.1,
	&"enemy_projectile_land": 0.12,
	&"flywheel_hit": 0.08,
	&"exp_pickup": 0.05,
	&"boss_hit": 0.08,
}

var music_player: AudioStreamPlayer
var sfx_pool: Array[AudioStreamPlayer] = []
var ui_pool: Array[AudioStreamPlayer] = []
var stream_cache: Dictionary = {}
var missing_paths: Dictionary = {}
var current_music_key: StringName = &""
var mobile_performance_mode: bool = false
var sfx_next_play_time: Dictionary = {}

func _ready() -> void:
	mobile_performance_mode = GameManager.is_mobile_performance_profile()
	music_player = AudioStreamPlayer.new()
	music_player.bus = &"Music"
	add_child(music_player)
	_build_pool(sfx_pool, SFX_POOL_SIZE, &"SFX")
	_build_pool(ui_pool, UI_POOL_SIZE, &"UI")

func play_music_by_key(key: StringName) -> void:
	if current_music_key == key and music_player.playing:
		return
	var path := String(MUSIC.get(key, ""))
	if path.is_empty():
		return
	play_music(_get_stream(path))
	current_music_key = key

func play_music(stream: AudioStream) -> void:
	if stream == null:
		return
	if music_player.stream == stream and music_player.playing:
		return
	music_player.stream = stream
	music_player.play()

func play_sfx_by_key(key: StringName, volume_db: float = 0.0) -> void:
	if _is_sfx_throttled(key):
		return
	var paths: Array = SFX.get(key, [])
	if paths.is_empty():
		return
	play_sfx(_get_stream(String(paths.pick_random())), volume_db)

func play_ui_by_key(key: StringName, volume_db: float = 0.0) -> void:
	var path := String(UI.get(key, ""))
	if path.is_empty():
		return
	_play_on_pool(ui_pool, _get_stream(path), volume_db)

func play_sfx(stream: AudioStream, volume_db: float = 0.0) -> void:
	if stream == null:
		return
	_play_on_pool(sfx_pool, stream, volume_db)

func stop_music() -> void:
	music_player.stop()
	current_music_key = &""

func _build_pool(pool: Array[AudioStreamPlayer], size: int, bus_name: StringName) -> void:
	for index in size:
		var player := AudioStreamPlayer.new()
		player.bus = bus_name
		add_child(player)
		pool.append(player)

func _play_on_pool(pool: Array[AudioStreamPlayer], stream: AudioStream, volume_db: float) -> void:
	if stream == null:
		return
	var player := _get_available_player(pool)
	player.stop()
	player.stream = stream
	player.volume_db = volume_db
	player.play()

func _get_available_player(pool: Array[AudioStreamPlayer]) -> AudioStreamPlayer:
	for player in pool:
		if not player.playing:
			return player
	return pool[0]

func _is_sfx_throttled(key: StringName) -> bool:
	if not mobile_performance_mode or not MOBILE_SFX_THROTTLE.has(key):
		return false
	var now := float(Time.get_ticks_msec()) * 0.001
	var next_time := float(sfx_next_play_time.get(key, 0.0))
	if now < next_time:
		return true
	sfx_next_play_time[key] = now + float(MOBILE_SFX_THROTTLE[key])
	return false

func _get_stream(path: String) -> AudioStream:
	if stream_cache.has(path):
		return stream_cache[path]
	if not ResourceLoader.exists(path):
		if not missing_paths.has(path):
			missing_paths[path] = true
			push_warning("Audio resource not found: %s" % path)
		return null
	var stream := load(path) as AudioStream
	stream_cache[path] = stream
	return stream
