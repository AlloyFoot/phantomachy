extends CharacterBody2D

signal eliminated(player)
const BULLET_SCENE = preload("res://weapons/bullet.tscn")

@export var player_number: int = 1
@export var fighter: FighterData
@export var knockback_taken: float = 1.0

@export var move_speed: float = 350.0
@export var ground_accel: float = 2500.0
@export var ground_decel: float = 3000.0
@export var air_accel: float = 1500.0
@export var air_decel: float = 800.0
@export var jump_velocity: float = -600.0
@export var jump_cut: float = 0.5
@export var gravity: float = 1600.0
@export var fast_fall_gravity: float = 3200.0
@export var max_fall_speed: float = 700.0
@export var fast_fall_max_speed: float = 1000.0
@export var max_jumps: int = 2
@export var coyote_time: float = 0.1
@export var jump_buffer_time: float = 0.1
@export var stocks: int = 3
@export var respawn_invuln_time: float = 2.0
@export var start_with_pistol: bool = true
@export var pistol: WeaponData 
@export var shove_damage: float = 3.0
@export var shove_knockback: float = 250.0 
@export var melee_cooldown: float = 0.4
@export var knockback_base: float = 1.0
@export var knockback_scaling: float = 0.03
@export var launch_angle: float = 35.0
@export var knockback_air_friction: float = 600.0
@export var knockback_ground_friction: float = 2500.0
@export var weak_hit_threshold: float = 100.0
@export var air_steering: float = 0.4
@export var hitstun_base: float = 0.1
@export var hitstun_scaling: float = 0.004
@export var tag_height := 30.0


var facing: int = 1
var jumps_left: int = 0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var damage_percent: float = 0.0

@export var super_max: float = 100.0
@export var super_gain_dealt: float = 1.0
@export var super_gain_taken: float = 0.33
var super_meter: float = 0.0
var is_super: bool = false
var super_attack_done: bool = false
var is_freezing: bool = false
var super_dim: ColorRect = null
var saved_z: int = 0

func add_super(amount: float) -> void:
	super_meter = min(super_meter + amount, super_max)

var invuln_timer: float = 0.0
var is_out: bool = false
var weapon: WeaponData = null
var ammo: int = 0
var attack_cooldown: float = 0.0
var shoot_action: String
var hitstun_timer: float = 0.0
var is_jumping: bool = false
var launched: bool = false
var attack_anim: String = ""
var reload_timer: float = 0.0
var last_shot_id: int = -1

const DUPLICATE_TINTS = [Color(1.0, 0.75, 0.75), Color(0.75, 1.0, 0.75), Color(0.8, 0.8, 1.0)]

var left_action: String
var right_action: String
var jump_action: String
var down_action: String

@onready var visual: AnimatedSprite2D = $AnimatedSprite2D
@onready var melee_area: Area2D = $MeleeArea


func _ready() -> void:
	apply_fighter()
	add_to_group("players") 
	add_player_tag()
	left_action = "p%d_left" % player_number
	right_action = "p%d_right" % player_number
	jump_action = "p%d_jump" % player_number
	down_action = "p%d_down" % player_number
	shoot_action = "p%d_shoot" % player_number
	equip_starting_weapon()
	visual.animation_finished.connect(_on_animation_finished)
	global_position = get_spawn_position()
	
	
func _physics_process(delta: float) -> void:
	# invuln blink
	if invuln_timer > 0:
		invuln_timer -= delta
		visual.visible = int(invuln_timer * 10) % 2 == 0
	else:
		visual.visible = true
	
	# hitstun
	if hitstun_timer > 0:
		hitstun_timer -= delta
	var can_act := hitstun_timer <= 0 and Game.match_started
	if is_super:
		velocity = Vector2.ZERO
		if not super_attack_done and visual.frame >=fighter.super_windup_frames:
			super_attack_done = true
			end_freeze()
			do_super_attack()
		return
	
	# jump counter & coyote time
	# is_on_floor() is stale right after a hit (from last frame's move_and_slide),
	# so don't count as grounded while moving upward or launched gets cleared
	if is_on_floor() and velocity.y >= 0:
		jumps_left = max_jumps
		coyote_timer = coyote_time
		is_jumping = false
		launched = false
	else:
		coyote_timer -= delta
		if coyote_timer <= 0 and jumps_left == max_jumps and not launched:
			jumps_left = max_jumps - 1
	
	# jump buffer
	# presses during hitstun are remembered (timer paused) and fire when hitstun ends
	if Game.match_started and Input.is_action_just_pressed(jump_action):
		jump_buffer_timer = jump_buffer_time
	elif hitstun_timer <= 0:
		jump_buffer_timer -= delta
	
	# gravity
	var falling := velocity.y > 0
	if can_act and not is_on_floor() and falling and Input.is_action_pressed(down_action):
		velocity.y += fast_fall_gravity * delta
		velocity.y = min(velocity.y, fast_fall_max_speed)
	else:
		velocity.y += gravity * delta
		velocity.y = min(velocity.y, max_fall_speed)
	
	# one way platform
	if can_act and is_on_floor() and Input.is_action_just_pressed(down_action):
		var platform := get_one_way_floor()
		if platform:
			drop_through(platform)
	
	# jump
	if can_act and jump_buffer_timer > 0 and jumps_left > 0:
		velocity.y = jump_velocity
		is_jumping = true
		jumps_left -= 1
		jump_buffer_timer = 0
		coyote_timer = 0
		
	# variable jump hieght
	if can_act and is_jumping and Input.is_action_just_released(jump_action) and velocity.y < 0:
		velocity.y *= jump_cut
		is_jumping = false  # only cut once per jump
	
	# left right
	var direction := 0.0
	if can_act:
		direction = Input.get_axis(left_action, right_action)
	if direction != 0:
		var accel := ground_accel if is_on_floor() else air_accel
		if knockback_velocity.length() > 100.0:
			accel *= air_steering
		velocity.x = move_toward(velocity.x, direction * move_speed, accel * delta)
		facing = int(sign(direction))
	else:
		var decel := ground_decel if is_on_floor() else air_decel
		velocity.x = move_toward(velocity.x, 0, decel * delta)
	
	visual.scale.x = abs(visual.scale.x) * facing
	melee_area.position.x = abs(melee_area.position.x) * facing

	# attack
	attack_cooldown -= delta
	if reload_timer > 0:
		reload_timer -= delta
		if reload_timer <= 0 and weapon != null:
			ammo = weapon.max_ammo
			print("P%d reloaded!" % player_number)
	var wants_attack := Input.is_action_just_pressed(shoot_action)
	if weapon != null and weapon.automatic:
		wants_attack = Input.is_action_pressed(shoot_action)
	if can_act and wants_attack and attack_cooldown <= 0:
		attack()
	if can_act and Input.is_action_just_pressed("p%d_super" % player_number) and super_meter >= super_max:
		start_super()
		return
	
	var kb_friction := knockback_ground_friction if is_on_floor() else knockback_air_friction
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, kb_friction * delta)
	
	velocity.x += knockback_velocity.x
	move_and_slide()
	if is_on_wall():
		knockback_velocity.x = 0
	velocity.x -= knockback_velocity.x
	
	update_animation()


func get_one_way_floor() -> Node:
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_normal().y < -0.5:
			var shape = collision.get_collider_shape()
			if shape is CollisionShape2D and shape.one_way_collision:
				return collision.get_collider()
	return null


func drop_through(platform: Node) -> void:
	add_collision_exception_with(platform)
	position.y += 2 
	await get_tree().create_timer(0.3).timeout
	if is_instance_valid(platform):  # still exists?
		remove_collision_exception_with(platform)


func ko() -> void:
	if is_out:
		return
	stocks -= 1
	print("Player %d KO'd! Stocks left: %d" % [player_number, stocks])

	if stocks <= 0:
		is_out = true
		hide()
		set_physics_process(false) 
		$CollisionShape2D.set_deferred("disabled", true)
		eliminated.emit(self)
	else:
		call_deferred("respawn")


func respawn() -> void:
	global_position = get_spawn_position()
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	damage_percent = 0.0
	jumps_left = max_jumps
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	invuln_timer = respawn_invuln_time
	attack_cooldown = 0.0
	equip_starting_weapon()
	hitstun_timer = 0.0
	is_jumping = false
	launched = false
	facing = 1
	attack_anim = ""
	visual.play("idle")
	reload_timer = 0.0
	last_shot_id = -1
	is_super = false
	super_attack_done = false
	end_freeze()


func is_invulnerable() -> bool:
	return invuln_timer > 0 or is_super


func get_spawn_position() -> Vector2:
	var points := get_tree().get_nodes_in_group("spawn_points")
	if points.is_empty():
		return Vector2(576, 100) 
	return points[(player_number - 1) % points.size()].global_position


func equip_starting_weapon() -> void:
	if start_with_pistol and pistol != null:
		weapon = pistol
		ammo = pistol.max_ammo
	else:
		weapon = null
		ammo = 0


func pick_up_weapon(data: WeaponData) -> void:
	weapon = data
	ammo = data.max_ammo
	reload_timer = 0.0
	attack_cooldown = 0.0


func attack() -> void:
	if weapon == null:
		melee(get_enemies_in_reach(), shove_damage, shove_knockback, "shove")
	elif reload_timer <= 0:
		shoot()


func get_enemies_in_reach() -> Array:
	var result := []
	for body in melee_area.get_overlapping_bodies():
		if body == self or not body.is_in_group("players"):
			continue  # skip ourselves and anything that isn't a player
		if body.is_invulnerable():
			continue
		# Which side is the body on? -1 = left, 1 = right, 0 = exactly on top of us
		var side := signf(body.global_position.x - global_position.x)
		if side != 0 and side != facing:
			continue  # behind us: don't hit it
		result.append(body)
	return result


func melee(targets: Array, damage: float, knockback_strength: float, attack_name: String) -> void:
	attack_cooldown = melee_cooldown
	start_attack_anim("punch")
	print("P%d used %s (%d target(s))" % [player_number, attack_name, targets.size()])
	for target in targets:
		if target.take_hit(damage, Vector2(facing, 0), knockback_strength):
			add_super(damage * super_gain_dealt)



func shoot() -> void:
	attack_cooldown = weapon.cooldown
	start_attack_anim("shoot")
	var this_shot := randi()
	for i in weapon.pellets:
		var angle := 0.0
		if weapon.pellets > 1:
			angle = lerp(-weapon.spread_degrees / 2.0, weapon.spread_degrees / 2.0, i / (weapon.pellets - 1.0))
		else: 
			angle = randf_range(-weapon.spread_degrees / 2.0, weapon.spread_degrees / 2.0)
		angle += randf_range(-weapon.angle_jitter, weapon.angle_jitter)
		var dir := Vector2(facing, 0).rotated(deg_to_rad(angle))
		var bullet: Bullet = BULLET_SCENE.instantiate()
		bullet.direction = dir
		bullet.rotation = dir.angle()
		bullet.speed = weapon.bullet_speed * randf_range(1.0 - weapon.speed_variance, 1.0 + weapon.speed_variance)
		bullet.damage = weapon.damage
		bullet.knockback_strength = weapon.knockback_strength
		bullet.lifetime = weapon.bullet_lifetime
		bullet.modulate = weapon.bullet_color
		bullet.scale = Vector2.ONE * weapon.bullet_scale
		bullet.shooter = self
		bullet.shot_id = this_shot
		bullet.shot_pellets = weapon.pellets
		bullet.position = get_parent().to_local(global_position + Vector2(facing * 30, 0))
		get_parent().add_child(bullet)
	knockback_velocity.x -= facing * weapon.recoil
	ammo -= 1
	if ammo <= 0:
		if weapon.infinite_ammo:
			reload_timer = weapon.reload_time
		else: 
			equip_starting_weapon()


func take_hit(damage: float, direction: Vector2, knockback_strength: float, shot_id: int = -1, shot_pellets: int = -1) -> bool:
	if is_invulnerable() or is_out:
		return false
	damage_percent += damage
	add_super(damage * super_gain_taken)	
	
	var power := knockback_strength * (knockback_base + damage_percent * knockback_scaling) * knockback_taken
	
	var side := signf(direction.x)
	if side == 0:
		side = 1.0

	var angle := deg_to_rad(launch_angle)
	var pellets := maxi(shot_pellets, 1)
	if knockback_strength * pellets < weak_hit_threshold:
		angle = 0.0
	var launch_up := -sin(angle) * power
	var launch_side := Vector2(cos(angle) * side * power, 0)
	if shot_id != -1 and shot_id == last_shot_id:
		velocity.y += launch_up
		knockback_velocity += launch_side
	else:
		velocity.x = 0.0
		velocity.y = launch_up
		knockback_velocity = launch_side
	last_shot_id = shot_id

	hitstun_timer = hitstun_base + damage_percent * hitstun_scaling
	is_jumping = false
	launched = true
	jumps_left = max_jumps
	print("P%d hit! Damage: %.0f%%  launch power: %.0f" % [player_number, damage_percent, power])
	return true


func update_animation() -> void:
	var anim := ""
	if hitstun_timer > 0:
		anim = "hurt"
		attack_anim = ""
	elif attack_anim != "":
		return
	elif not is_on_floor():
		anim = "jump" if velocity.y < 0 else "fall"
	elif abs(velocity.x) > 10.0:
		anim = "run"
	else:
		anim = "idle"
		
	if visual.animation != anim:
		visual.play(anim)
	
	if anim == "run":
		visual.speed_scale = clamp(abs(velocity.x) / move_speed, 0.5, 1.5)
	else:
		visual.speed_scale = 1.0


func start_attack_anim(anim_name: String) -> void:
	attack_anim = anim_name
	visual.speed_scale = 1.0
	visual.play(anim_name)
	visual.frame = 0 


func _on_animation_finished() -> void:
	if visual.animation == "super":
		is_super = false
	if visual.animation == attack_anim:
		attack_anim = "" 

func apply_fighter() -> void:
	if fighter == null:
		return
	
	move_speed = fighter.move_speed
	jump_velocity = fighter.jump_velocity
	max_jumps = fighter.max_jumps
	gravity = fighter.gravity
	max_fall_speed = fighter.max_fall_speed
	knockback_taken = fighter.knockback_taken
	shove_damage = fighter.shove_damage
	shove_knockback = fighter.shove_knockback
	
	if fighter.sprite_frames != null:
		visual.sprite_frames = fighter.sprite_frames
		visual.play("idle")
	visual.scale = Vector2(fighter.sprite_scale, fighter.sprite_scale)
	visual.position = fighter.sprite_offset
	
	var body_shape: CollisionShape2D = $CollisionShape2D
	var capsule := body_shape.shape.duplicate() as CapsuleShape2D
	capsule.radius = fighter.capsule_radius
	capsule.height = fighter.capsule_height
	body_shape.shape = capsule
	
	var melee_shape: CollisionShape2D = $MeleeArea/CollisionShape2D
	var rect := melee_shape.shape.duplicate() as RectangleShape2D
	rect.size = Vector2(fighter.melee_reach, fighter.capsule_height - 10.0)
	melee_shape.shape = rect
	melee_area.position.x = fighter.capsule_radius - 10.0 + fighter.melee_reach / 2.0
	
	call_deferred("apply_duplicate_tint")
	
func apply_duplicate_tint() -> void:
	var copies_before := 0
	for other in get_tree().get_nodes_in_group("players"):
		if other != self and other.fighter == fighter and other.player_number < player_number:
			copies_before += 1
	if copies_before > 0:
		visual.self_modulate = DUPLICATE_TINTS[(copies_before - 1) % DUPLICATE_TINTS.size()]


func add_player_tag() -> void:
	var color: Color = Game.PLAYER_COLORS[player_number - 1]
	var tag := Node2D.new()
	tag.position = Vector2(0, -tag_height)
	add_child(tag)
	var label := Label.new()
	label.text = "P%d" % player_number
	label.position = Vector2(-12, -26)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	tag.add_child(label)
	var arrow := Polygon2D.new()   # small downward triangle
	arrow.polygon = PackedVector2Array([Vector2(-6, 0), Vector2(6, 0), Vector2(0, 8)])
	arrow.color = color
	tag.add_child(arrow)


func start_super() -> void:
	super_meter = 0.0
	is_super = true
	super_attack_done = false
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	start_attack_anim("super")
	start_freeze()


func do_super_attack() -> void:
	match fighter.fighter_name:
		"Flint":
			frost_wave()
		"Rush":
			pass
		"Tomb":
			pass
		"Snare":
			pass


func start_freeze() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - Game.last_freeze_time < 1.0 or fighter.super_windup_frames <= 0:
		return
	Game.last_freeze_time = now
	is_freezing = true
	process_mode = Node.PROCESS_MODE_ALWAYS 
	saved_z = z_index
	z_index = 101
	super_dim = ColorRect.new()
	super_dim.color = Color(0, 0, 0, 0)
	super_dim.size = Vector2(20000, 20000)
	super_dim.position = Vector2(-10000, -10000)
	super_dim.z_index = 100
	super_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_parent().add_child(super_dim)
	var t := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(super_dim, "color:a", 0.5, 0.1)
	get_tree().paused = true


func end_freeze() -> void:
	if not is_freezing:
		return
	is_freezing = false
	get_tree().paused = false
	process_mode = Node.PROCESS_MODE_INHERIT
	z_index = saved_z
	if is_instance_valid(super_dim):
		var dim := super_dim
		var t := create_tween()
		t.tween_property(dim, "color:a", 0.0, 0.15)
		t.tween_callback(dim.queue_free)
	super_dim = null


func frost_wave() -> void:
	var bullet: Bullet = BULLET_SCENE.instantiate()
	var dir := Vector2(facing, 0)
	bullet.direction = dir
	bullet.rotation = dir.angle()
	bullet.speed = 500.0              # slow and big (sniper is 2200)
	bullet.damage = 12.0              # stronger than sniper's 18
	bullet.knockback_strength = 425.0 # sniper is 600, can KO
	bullet.lifetime = 1.0
	bullet.modulate = Color(0.4, 1.0, 1.0) # cyan
	bullet.scale = Vector2(3, 2)
	bullet.shooter = self
	bullet.pierce = true
	bullet.position = get_parent().to_local(global_position + Vector2(facing * 30, 0))
	get_parent().add_child(bullet)
