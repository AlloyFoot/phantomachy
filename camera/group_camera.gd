extends Camera2D

@export var min_zoom: float = 0.65
@export var max_zoom: float = 1.4

@export var spread_scale: float = 1.5
@export var padding: Vector2 = Vector2(300, 200)

@export var move_speed: float = 5.0
@export var zoom_speed: float = 3.0

@export var bounds: Rect2 = Rect2(-349, -350, 1850, 1200)

@export_group("Screen shake")
@export var shake_strength: float = 1.0
@export var max_shake_offset: Vector2 = Vector2(32, 24)
@export var max_shake_roll: float = 1.0
@export var shake_decay: float = 1.2
@export var shake_speed: float = 25.0

var trauma: float = 0.0
var noise := FastNoiseLite.new()
var noise_time: float = 0.0


func _ready() -> void:
	noise.seed = randi()
	noise.frequency = 1.0
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	ignore_rotation = false


func _process(delta: float) -> void:
	update_shake(delta)
	var living: Array = []
	for p in get_tree().get_nodes_in_group("players"):
		if not p.is_out:
			living.append(p)
	
	if living.is_empty():
		return
	
	var avg := Vector2.ZERO
	for p in living:
		avg += p.global_position
	avg /= living.size()
	
	var target_zoom := max_zoom
	if living.size() > 1:
		var variance := Vector2.ZERO
		for p in living:
			var d: Vector2 = p.global_position - avg
			variance += d * d
		variance /= living.size()
		var spread := Vector2(sqrt(variance.x), sqrt(variance.y))
		
		var needed := spread * 2.0 * spread_scale + padding
		var screen := get_viewport_rect().size
		target_zoom = minf(screen.x / needed.x, screen.y / needed.y)

	target_zoom = clampf(target_zoom, min_zoom, max_zoom)
	
	var z := lerpf(zoom.x, target_zoom, 1.0 - exp(-zoom_speed * delta))
	zoom = Vector2(z, z)
	global_position = global_position.lerp(avg, 1.0 - exp(-move_speed * delta))
	global_position = clamp_to_bounds(global_position)


func clamp_to_bounds(pos: Vector2) -> Vector2:
	var half := get_viewport_rect().size / (2.0 * zoom.x)
	var lo := bounds.position + half
	var hi := bounds.end - half
	
	if lo.x > hi.x:
		pos.x = bounds.get_center().x
	else:
		pos.x = clampf(pos.x, lo.x, hi.x)
	
	if lo.y > hi.y:
		pos.y = bounds.get_center().y
	else:
		pos.y = clampf(pos.y, lo.y, hi.y)
		
	return pos


func shake(amount: float) -> void:
	trauma = minf(trauma + amount, 1.0)


func shake_at_least(amount: float) -> void:
	trauma = maxf(trauma, minf(amount, 1.0))


func update_shake(delta: float) -> void:
	trauma = maxf(trauma - shake_decay * delta, 0.0)
	noise_time += shake_speed * delta
	var s := trauma * trauma * shake_strength * Game.screen_shake()
	offset = Vector2(max_shake_offset.x * s * noise.get_noise_2d(0.0, noise_time), max_shake_offset.y * s * noise.get_noise_2d(100.0, noise_time)) / zoom.x
	rotation = deg_to_rad((max_shake_roll) * s * noise.get_noise_2d(200.0, noise_time))
