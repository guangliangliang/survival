extends Node2D

const IMPACT := preload("res://assets/images/effects/fx_lightning_impact.png")
const GLOW := preload("res://resources/effects/lightning_glow.tres")
const LIFETIME := 0.34
const BOLT_DURATION := 0.18

var mobile_performance_mode := false
var elapsed := 0.0
var bolt_width: float
var impact_scale: float
var radius: float
var bolt := PackedVector2Array()
var forks: Array[PackedVector2Array] = []
var sparks: Array[PackedVector2Array] = []
var rng := RandomNumberGenerator.new()

func activate(point: Vector2, scale_factor: float, flash_scale: float, hit_radius: float) -> void:
	global_position = point
	z_index = 12
	elapsed = 0.0
	bolt_width = 3.2 * scale_factor / 0.12
	impact_scale = flash_scale
	radius = hit_radius
	# 固定这一击的电弧形状，不消耗战斗逻辑使用的随机序列。
	rng.seed = hash(point)
	var sky := (get_canvas_transform().affine_inverse() * Vector2.ZERO).y - 64.0
	var height := maxf(150.0, point.y - sky)
	var top := Vector2(height * rng.randf_range(-0.24, 0.24), -height)
	# 每轮将线段二分，让不同高度的闪电保留相近的折点间距。
	var depth := clampi(ceili(log(height / 11.0) / log(2.0)), 4, 6)
	bolt = _arc(Vector2.ZERO, top, depth)
	forks.clear()
	var fork_count := clampi(ceili(height / 110.0), 2, 3 if mobile_performance_mode else 6)
	for i in fork_count:
		var t := (i + rng.randf_range(0.45, 0.94)) / fork_count
		var start := bolt[roundi(t * (bolt.size() - 1))]
		var side := 1.0 if (i + rng.seed) % 2 == 0 else -1.0
		var end := start + Vector2(side * rng.randf_range(40.0, 96.0), rng.randf_range(48.0, 136.0))
		end.y = minf(end.y, -10.0)
		forks.append(_arc(start, end, 3))
	sparks.clear()
	var count := 5 if mobile_performance_mode else 8
	for i in count:
		var dir := Vector2.from_angle((i + rng.randf()) * TAU / count)
		sparks.append(_arc(Vector2.ZERO, dir * radius * rng.randf_range(0.68, 1.12), 2))
	visible = true
	set_process(true)
	queue_redraw()

func _arc(start: Vector2, end: Vector2, depth: int) -> PackedVector2Array:
	var points := PackedVector2Array([start, end])
	var normal := start.direction_to(end).orthogonal()
	for _level in depth:
		var split := PackedVector2Array([start])
		for i in range(1, points.size()):
			var segment := points[i] - points[i - 1]
			var offset := minf(44.0, segment.length() * 0.36) * rng.randf_range(-1.0, 1.0)
			split.append(points[i - 1] + segment * rng.randf_range(0.32, 0.68) + normal * offset)
			split.append(points[i])
		points = split
	return points

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= LIFETIME:
		visible = false
		set_process(false)
	else:
		queue_redraw()

func _draw() -> void:
	var t := elapsed / LIFETIME
	var fade := 1.0 - t
	var spread := 1.0 - pow(1.0 - t, 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.64))
	var wave := radius * lerpf(0.46, 1.0, spread)
	var halo := Vector2.ONE * radius * 1.65
	draw_texture_rect(GLOW, Rect2(-halo, halo * 2.0), false, Color(1, 1, 1, fade))
	draw_arc(Vector2.ZERO, wave, 0, TAU, 40, Color(0.17, 0.47, 1.0, fade * fade * 0.6), 6.0, true)
	draw_arc(Vector2.ZERO, wave, 0, TAU, 40, Color(0.55, 1.0, 1.0, fade * fade), 1.8, true)
	for spark in sparks:
		draw_polyline(spark, Color(0.09, 0.38, 1.0, fade * fade), 3.5)
		draw_polyline(spark, Color(0.8, 1.0, 1.0, fade * fade), 1.4, true)
		var tip := spark[-1] * (0.45 + spread) - Vector2(0.0, 64.0 * t)
		var tail := tip - (spark[-1] * 0.3 - Vector2(0, 14)) * fade
		draw_line(tail, tip, Color(0.19, 0.67, 1.0, fade), 3.0, true)
		draw_line(tail, tip, Color(0.84, 1.0, 1.0, fade), 1.3, true)
	draw_set_transform(Vector2.ZERO)

	if elapsed < BOLT_DURATION:
		_draw_bolt()

	# 原图的白色爆心位于每帧的 (192, 178)，低于帧中心。
	var frame := mini(3, 1 + floori(t * 6.0))
	var size := Vector2(384, 272)
	var scale_px := impact_scale * (0.45 + 0.88 * fade)
	var dest := Rect2(-Vector2(192, 178) * scale_px, size * scale_px)
	draw_texture_rect_region(IMPACT, dest, Rect2(Vector2(frame * size.x, 0), size), Color(1, 1, 1, minf(1.0, fade * 1.35)))

func _draw_bolt() -> void:
	var energy := 1.0 - elapsed / BOLT_DURATION
	var pulse := energy * (0.8 + 0.2 * cos(elapsed * 74.0))
	var width := bolt_width * (0.36 + pulse)
	var core := PackedColorArray()
	var rim := PackedColorArray()
	var segments := forks[0].size() - 1
	for i in segments + 1:
		var alpha := energy * (1.0 - float(i) / segments)
		core.append(Color(0.63, 0.98, 1.0, minf(1.0, alpha * 1.7)))
		rim.append(Color(0.09, 0.37, 1.0, alpha * 0.85))
	for fork in forks:
		draw_polyline_colors(fork, rim, width * 1.18, true)
		draw_polyline_colors(fork, core, width * 0.48, true)
	var glow_size := Vector2.ONE * width * 9.0
	for i in range(1, bolt.size(), 5 if mobile_performance_mode else 3):
		draw_texture_rect(GLOW, Rect2(bolt[i] - glow_size, glow_size * 2.0), false, Color(1, 1, 1, pulse * 0.85))
	draw_polyline(bolt, Color(0.22, 0.12, 1.0, pulse * 0.16), width * 5.6, true)
	draw_polyline(bolt, Color(0.08, 0.28, 1.0, pulse * 0.46), width * 3.7, true)
	draw_polyline(bolt, Color(0.0, 0.54, 1.0, energy * 0.78), width * 2.6, true)
	draw_polyline(bolt, Color(0.26, 0.94, 1.0, energy), width * 1.7, true)
	draw_polyline(bolt, Color(0.95, 1.0, 1.0, minf(1.0, energy * 1.8)), width, true)
