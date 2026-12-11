class_name Bullet
extends Area2D

var direction: Vector2 = Vector2.RIGHT
var speed: float = 900.0
var damage: float = 5.0
var knockback_strength: float = 0.0
var shooter: Node = null
var shot_id: int = -1
var shot_pellets: int = 1
var pierce: bool = false    # true = passes through players
var already_hit: Array = [] # players this bullet already hit
var min_hitstun := 0.0      # > 0 = victim stays stunned at least this long (Frost Wave combos)
var builds_meter := true    # false = hits don't fill the shooter's super meter (Frost Wave)

@export var lifetime: float = 1.5


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	min_hitstun = maxf(min_hitstun - delta, 0.0)
	lifetime -= delta
	if lifetime <= 0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body == shooter:
		return
	if body.has_method("take_hit"):
		if body.is_invulnerable():
			return
		if body in already_hit:
			return
		already_hit.append(body)
		if body.take_hit(damage, direction, knockback_strength, shot_id, shot_pellets):
			body.hitstun_timer = maxf(body.hitstun_timer, min_hitstun)
			if builds_meter and is_instance_valid(shooter):
				shooter.add_super(damage * shooter.super_gain_dealt)
		if not pierce:
			queue_free()
		return
	queue_free()
