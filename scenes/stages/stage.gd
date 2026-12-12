class_name Stage
extends Node2D


@export var stage_name: String = "Colosseum"

@export_group("Camera")
@export var camera_bounds: Rect2 = Rect2(-349, -350, 1850, 1200)

@export_group("Weapon crates")
@export var crate_spawn_x_min: float = 250.0
@export var crate_spawn_x_max: float = 900.0
@export var crate_spawn_y: float = -40.0
@export var crate_fall_out_y: float = 800.0

@export_group("Players")
@export var center_x: float = 576.0


func _enter_tree() -> void:
	add_to_group("stage")
