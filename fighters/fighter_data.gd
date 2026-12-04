class_name FighterData
extends Resource

@export var fighter_name: String = "Flint"
@export var role: String = "All-rounder"

@export_group("Look")
@export var sprite_frames: SpriteFrames
@export var sprite_scale: float = 0.6
@export var sprite_offset: Vector2 = Vector2.ZERO

@export_group("Movement")
@export var move_speed: float = 350.0
@export var jump_velocity: float = -600.0
@export var max_jumps: int = 2
@export var gravity: float = 1600.0
@export var max_fall_speed: float = 700.0

@export_group("Combat")
@export var knockback_taken: float = 1.0
@export var shove_damage: float = 3.0
@export var shove_knockback: float = 250.0

@export_group("Hitbox")
@export var capsule_radius: float = 20.0
@export var capsule_height: float = 60.0
@export var melee_reach: float = 40.0

@export_group("Super")
@export var super_name: String = "Super"
@export var super_windup_frames: int = 4
