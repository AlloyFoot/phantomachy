class_name WeaponCrate
extends CharacterBody2D

@export var weapon_data: WeaponData
@export var gravity: float = 1200.0
@export var max_fall_speed: float = 600.0
@export var lifetime: float = 10.0
@export var blink_time: float = 2.0
@export var fall_out_y: float = 800.0

@onready var pickup_area: Area2D = $PickupArea
@onready var name_label: Label = $NameLabel

func _ready() -> void:
	add_to_group("crates")
	pickup_area.body_entered.connect(_on_body_entered)
	if weapon_data != null:
		name_label.text = weapon_data.weapon_name

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y = min(velocity.y + gravity * delta, max_fall_speed)
	move_and_slide()
	
	lifetime -= delta
	if lifetime <= blink_time:
		visible = int(lifetime * 10) % 2 == 0
	if lifetime <= 0 or global_position.y > fall_out_y:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if weapon_data == null or not body.has_method("pick_up_weapon"):
		return
	if body.is_out:
		return
	body.pick_up_weapon(weapon_data)
	queue_free()
