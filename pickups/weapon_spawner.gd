extends Node2D

const CRATE_SCENE = preload("res://pickups/weapon_crate.tscn")

@export var pool: Array[WeaponData] = []
@export var min_interval: float = 5.0
@export var max_interval: float = 9.0
@export var max_crates: int = 2
@export var spawn_x_min: float = 150.0
@export var spawn_x_max: float = 1000.0
@export var spawn_y: float = -40.0

var countdown: float = 0.0

func _ready() -> void:
	countdown = randf_range(min_interval, max_interval)

func _process(delta: float) -> void:
	countdown -= delta
	if countdown > 0:
		return
	countdown = randf_range(min_interval, max_interval)
	if pool.is_empty() or get_tree().get_nodes_in_group("crates").size() >= max_crates:
		return
	var crate: WeaponCrate = CRATE_SCENE.instantiate()
	crate.weapon_data = pool.pick_random()
	crate.position = get_parent().to_local(Vector2(randf_range(spawn_x_min, spawn_x_max), spawn_y))
	get_parent().add_child(crate)
