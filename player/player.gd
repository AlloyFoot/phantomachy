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
@export var flinch_hitstun: float = 0.0  # stun from weak gunfire (minigun, SMG); above ~0.02 the minigun lock comes back
@export var flinch_push: float = 1.0     # multiplies weak gunfire's push; raise this if the minigun feels too weak
@export var flinch_push_cap: float = 0.8  # flinch push can't beat this fraction of the victim's move speed, so you can always walk/jump out of a bullet stream
@export var tag_height := 30.0
@export var hit_shake_min_power: float = 700.0
@export var hit_shake_full_power: float = 1800.0
@export var hit_shake_min: float = 0.35
@export var hit_shake_max: float = 0.6
@export var ko_shake: float = 0.8
@export var tomb_quake_shake: float = 0.5
@export var hit_flash_time: float = 0.08
@export var hit_flash_color: Color = Color(3, 3, 3)


var facing: int = 1
var jumps_left: int = 0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var knockback_velocity: Vector2 = Vector2.ZERO
var damage_percent: float = 0.0

@export var super_max: float = 100.0
@export var super_gain_dealt: float = 1.0
@export var super_gain_taken: float = 0.33
@export var combo_window: float = 0.35  # how long a super's victim stays stunned after the attacker can move again
@export var tomb_ground_hop: float = 120.0    # Shield Quake on the ground: how high (px) Tomb hops before slamming
@export var tomb_hop_speed: float = 900.0      # upward speed (px/s) of that hop
@export var tomb_quake_base_kb: float = 300.0  # quake knockback with no fall
@export var tomb_quake_kb_per_px: float = 1.0  # extra knockback per px Tomb fell during the slam
@export var tomb_quake_max_kb: float = 800.0   # quake knockback cap, however far he fell
@export var tomb_quake_angle: float = 65.0     # quake launch angle in degrees (sends enemies up and away from Tomb)
@export var rush_dive_speed: float = 1200.0     # Blitz Slash off-stage: Rush's constant fall speed (px/s) from the dash stop to the end
@export var rush_offstage_angle: float = 10.0   # off-stage burst launch angle in degrees (low, so it looks accidental)
@export var rush_offstage_stun: float = 0.55    # off-stage burst: minimum hitstun (s) for the victim
@export var rush_hang_time: float = 0.15        # off-stage: how long Rush hangs after the burst before falling again
@export var stage_center_x: float = 576.0       # off-stage burst sends enemies away from this x
var super_meter: float = 0.0
var is_super: bool = false
var super_attack_done: bool = false
var last_super_frame := -1          # last super anim frame we've run events for
var super_velocity := Vector2.ZERO  # movement during a super (Rush dash, Tomb slam)
var slash_hits: Array = []          # enemies Rush's slash already hit this super
var slam_timer := 0.0               # > 0 while Tomb is hopping up or slamming down (also the safety cap)
var tomb_hopping := false           # true while Tomb's ground super is hopping up before the slam
var tomb_hop_start_y := 0.0         # global y where the hop started
var tomb_slam_start_y := 0.0        # global y where the slam started (the fall is measured from here)
var rush_diving := false            # true while Rush's off-stage Blitz Slash is dragging both fighters down
var rush_hang_timer := 0.0          # > 0 while Rush hangs in the air after the off-stage burst
var root_timer := 0.0               # > 0 while rooted by Snare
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
	if root_timer > 0:  # rooted: hang in place, can't move, jump, shoot or super
		root_timer -= delta
		velocity = Vector2.ZERO
		knockback_velocity = Vector2.ZERO
		if root_timer <= 0:
			end_root()
		return
	if is_super:
		if not super_attack_done and visual.frame >= fighter.super_windup_frames:
			super_attack_done = true
			end_freeze()
			do_super_attack()
		var cur := visual.frame
		if cur != last_super_frame:
			for f in range(last_super_frame + 1, cur + 1):  # run every frame we passed, even after a lag spike
				super_frame_events(f, true, delta)
		else:
			super_frame_events(cur, false, delta)
		last_super_frame = cur
		velocity = super_velocity  # normally zero = locked in place, no gravity
		if velocity != Vector2.ZERO:
			move_and_slide()
		if fighter.fighter_name == "Rush" and visual.frame < 6:
			carry_slash_hits()  # after moving, so they line up with where Rush is now
		return  # skip movement, shooting, everything else
	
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
	
	# jump buffer
	# presses count down normally, so only a press in the last jump_buffer_time of hitstun carries over
	if Game.match_started and Input.is_action_just_pressed(jump_action):
		jump_buffer_timer = jump_buffer_time
	else:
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
	await get_tree().create_timer(0.3, false).timeout
	if is_instance_valid(platform):  # still exists?
		remove_collision_exception_with(platform)


func ko() -> void:
	if is_out:
		return
	stocks -= 1
	print("Player %d KO'd! Stocks left: %d" % [player_number, stocks])
	shake_camera(ko_shake)
	
	if stocks <= 0:
		is_out = true
		end_freeze()
		end_root()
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
	reset_super_state()
	end_root()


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


# angle_override >= 0: launch at that angle (degrees) instead of launch_angle, even if the hit is weak.
func take_hit(damage: float, direction: Vector2, knockback_strength: float, shot_id: int = -1, shot_pellets: int = -1, angle_override: float = -1.0) -> bool:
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
	# weak gunfire (minigun, SMG) only flinches: damage + push, but the victim keeps control.
	# shot_id == -1 means melee or a super, which always stun.
	var flinch := angle_override < 0 and shot_id != -1 and knockback_strength * pellets < weak_hit_threshold and root_timer <= 0
	if angle_override >= 0:
		angle = deg_to_rad(angle_override)
	elif knockback_strength * pellets < weak_hit_threshold:
		angle = 0.0
	var launch_up := -sin(angle) * power
	var launch_side := Vector2(cos(angle) * side * power, 0)
	if flinch:
		# keep their own movement; only push if it's stronger than what's already pushing them
		var flinch_power := minf(power * flinch_push, move_speed * flinch_push_cap)
		if knockback_velocity.length() < flinch_power:
			knockback_velocity = Vector2(side * flinch_power, 0)
	elif shot_id != -1 and shot_id == last_shot_id:
		velocity.y += launch_up
		knockback_velocity += launch_side
	else:
		velocity.x = 0.0
		velocity.y = launch_up
		knockback_velocity = launch_side
	last_shot_id = shot_id

	var stun: float = flinch_hitstun if flinch else hitstun_base + damage_percent * hitstun_scaling
	hitstun_timer = maxf(hitstun_timer, stun)  # max: a weak hit never cuts a longer stun short
	launched = true
	if root_timer > 0:
		end_root()  # a hit breaks the root, so follow-ups launch them
	if not flinch:  # flinches don't refill jumps, or getting shot would give infinite jumps
		is_jumping = false
		jumps_left = max_jumps
		jump_buffer_timer = 0.0
	print("P%d hit! Damage: %.0f%%  launch power: %.0f" % [player_number, damage_percent, power])
	# flinches never shake: their velocity.y is the victim's own jump/fall speed, not a launch
	var shake_power := Vector2(knockback_velocity.x, velocity.y).length()  # whole launch, so shotgun pellets add up
	if not flinch and shake_power >= hit_shake_min_power:
		var t := clampf(inverse_lerp(hit_shake_min_power, hit_shake_full_power, shake_power), 0.0, 1.0)
		shake_camera(lerpf(hit_shake_min, hit_shake_max, t), false)
	hit_flash()
	return true


func shake_camera(amount: float, stack: bool = true) -> void:
	var cam = get_viewport().get_camera_2d()
	if not (cam and cam.has_method("shake_at_least")):
		return
	if stack:
		cam.shake(amount)
	else: 
		cam.shake_at_least(amount)


var flash_tween: Tween

func hit_flash() -> void:
	if flash_tween:
		flash_tween.kill()
	visual.modulate = hit_flash_color
	flash_tween = create_tween()
	flash_tween.tween_interval(hit_flash_time)
	flash_tween.tween_callback(end_hit_flash)


func end_hit_flash() -> void:
	if root_timer <= 0:
		visual.modulate = Color.WHITE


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
		end_freeze()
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
	var sf := visual.sprite_frames
	if sf == null or not sf.has_animation("super") or sf.get_animation_loop("super"):
		push_warning("%s has no non-looping 'super' animation" % fighter.fighter_name)
		return
	jump_buffer_timer = 0.0
	super_meter = 0.0
	is_super = true
	get_tree().current_scene.get_node("HUD").show_super_banner(self)
	super_attack_done = false
	reset_super_state()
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


# Enemies whose centre is inside a box. offset = box centre relative to me (x is flipped by facing).
func get_enemies_in_box(offset: Vector2, size: Vector2) -> Array:
	var center := global_position + Vector2(offset.x * facing, offset.y)
	var box := Rect2(center - size / 2, size)
	var found := []
	for p in get_tree().get_nodes_in_group("players"):
		if p != self and not p.is_out and not p.is_invulnerable() and box.has_point(p.global_position):
			found.append(p)
	return found


# Seconds left in my super animation, counted from the start of the given frame.
func super_time_left(frame: int) -> float:
	var frames := visual.sprite_frames
	if frames == null or not frames.has_animation("super"):
		return 0.0
	return (frames.get_frame_count("super") - frame) / frames.get_animation_speed("super")


# Keeps a super's victim stunned until combo_window seconds after my super ends, so there's time to follow up.
func combo_hitstun(target, frame: int) -> void:
	target.hitstun_timer = maxf(target.hitstun_timer, super_time_left(frame) + combo_window)


func reset_super_state() -> void:
	last_super_frame = -1
	super_velocity = Vector2.ZERO
	slash_hits.clear()
	slam_timer = 0.0
	tomb_hopping = false
	tomb_hop_start_y = 0.0
	tomb_slam_start_y = 0.0
	visual.speed_scale = 1.0
	rush_diving = false
	rush_hang_timer = 0.0


func apply_root(time: float) -> void:
	root_timer = time
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	hitstun_timer = 0.0  # so they can act right when the root ends
	jump_buffer_timer = 0.0
	visual.modulate = Color(0.4, 1.0, 0.9)  # teal tint


func end_root() -> void:
	root_timer = 0.0
	visual.modulate = Color.WHITE


# Runs every physics tick during a super. new_frame is true on the first tick of each anim frame.
func super_frame_events(frame: int, new_frame: bool, delta: float) -> void:
	match fighter.fighter_name:
		"Rush":
			rush_super(frame, new_frame, delta)
		"Tomb":
			tomb_super(frame, new_frame, delta)
		"Snare":
			snare_super(frame, new_frame)


func rush_super(frame: int, new_frame: bool, delta: float) -> void:
	if rush_hang_timer > 0:  # hanging after the off-stage burst: count down, then fall again
		rush_hang_timer -= delta
		if rush_hang_timer <= 0:
			visual.speed_scale = 1.0  # let the animation finish (the super ends with it)
			super_velocity = Vector2(0, rush_dive_speed)
		return
	if rush_diving and is_on_floor():  # landed during the off-stage drag: cancel it, use the normal burst
		rush_diving = false
		super_velocity = Vector2.ZERO
	if new_frame and frame == 1:
		super_velocity = Vector2(facing * 1650.0, 0)  # ~275px over frames 1-2 at 12fps
	if new_frame and frame == 3:
		super_velocity = Vector2.ZERO
	if frame >= 1 and frame <= 4:  # slash hitbox (starts on the dash so he can't zip through someone)
		for target in get_enemies_in_box(Vector2(60, -5), Vector2(130, 90)):
			if target in slash_hits:
				continue
			slash_hits.append(target)
			if target.take_hit(3, Vector2(facing, 0), 60):
				target.hitstun_timer = maxf(target.hitstun_timer, 0.5)  # stunned until the burst
				combo_hitstun(target, frame)
	if new_frame and frame == 3:  # dash over: carried enemies stop where they are, inside the burst box
		var carrying := false
		for target in slash_hits:
			if is_instance_valid(target):
				target.knockback_velocity = Vector2.ZERO
				if not target.is_out:
					carrying = true
		# Off-stage check, decided once: no ground under Rush or under the enemy he's carrying
		if carrying and not has_ground_below(0.0) and not has_ground_below(facing * 70.0):
			rush_diving = true
			super_velocity = Vector2(0, rush_dive_speed)  # constant speed: supers have no gravity
	if new_frame and frame == 6:  # explosion burst = the finisher
		for target in get_enemies_in_box(Vector2(85, -5), Vector2(170, 110)):
			if rush_diving:  # off-stage: low launch away from the stage centre
				var away := Vector2(signf(target.global_position.x - stage_center_x), 0)
				if target.take_hit(14, away, 350, -1, -1, rush_offstage_angle):
					target.hitstun_timer = maxf(target.hitstun_timer, rush_offstage_stun)
			elif target.take_hit(14, Vector2(facing, 0), 350):
				target.hitstun_timer = maxf(target.hitstun_timer, 0.7)
		if rush_diving and rush_hang_time > 0:  # off-stage: hang a moment so the victim starts falling first
			rush_hang_timer = rush_hang_time
			super_velocity = Vector2.ZERO
			visual.speed_scale = 0.0  # hold the burst frame (same trick as Tomb's slam)


# Drags enemies hit by Rush's slash along so they stay ~70px in front of him during the dash.
# move_and_collide (instead of setting position) means walls still stop them.
func carry_slash_hits() -> void:
	for target in slash_hits:
		if not is_instance_valid(target) or target.is_out:
			continue
		var dx: float = global_position.x + facing * 70.0 - target.global_position.x
		var dy: float = global_position.y - target.global_position.y
		target.move_and_collide(Vector2(dx, dy))
		target.velocity.y = 0.0


# True if there's world (physics layer 1) within 1500px straight below me. x_offset moves the ray sideways.
func has_ground_below(x_offset: float) -> bool:
	var from := global_position + Vector2(x_offset, 0)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 1500), 1, [get_rid()])
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func tomb_super(frame: int, new_frame: bool, delta: float) -> void:
	if new_frame and frame == 2:
		slam_timer = 1.5  # safety cap for hop + slam so he can't be stuck forever
		visual.speed_scale = 0.0  # hold the slam frame until he lands
		tomb_slam_start_y = global_position.y
		if is_on_floor() and tomb_ground_hop > 0:  # on the ground: hop up first
			tomb_hopping = true
			tomb_hop_start_y = global_position.y
			super_velocity = Vector2(0, -minf(tomb_hop_speed, tomb_ground_hop / delta))
		else:  # in the air: slam straight away
			tomb_start_slam()
		return  # he hasn't moved yet this tick, so there's nothing to check
	if slam_timer > 0:
		slam_timer -= delta
		if slam_timer <= 0 or (not tomb_hopping and is_on_floor()):
			tomb_end_slam()  # landed (or timed out): resume -> frame 3 = quake if he's on the floor
		elif tomb_hopping:
			var risen := tomb_hop_start_y - global_position.y
			# get_position_delta() = how far the last move_and_slide() moved him; not going up = blocked
			if risen >= tomb_ground_hop - 0.5 or is_on_ceiling() or get_position_delta().y > -0.5:
				tomb_start_slam()  # top of the hop
			else:  # shorten the last step so he stops right at the hop height instead of overshooting
				super_velocity.y = -minf(tomb_hop_speed, (tomb_ground_hop - risen) / delta)
	if new_frame and frame == 3 and is_on_floor():
		var kb := tomb_quake_knockback()
		shake_camera(tomb_quake_shake)
		# "On the ground" approximation: centre within 60px vertically of Tomb's centre, 220px each side
		for target in get_enemies_in_box(Vector2.ZERO, Vector2(440, 120)):
			var dir := Vector2(signf(target.global_position.x - global_position.x), 0)  # away from Tomb
			if target.take_hit(8, dir, kb, -1, -1, tomb_quake_angle):
				combo_hitstun(target, frame)


func tomb_start_slam() -> void:
	tomb_hopping = false
	tomb_slam_start_y = global_position.y  # top of the hop, or where the air slam began
	super_velocity = Vector2(0, 1400)


func tomb_end_slam() -> void:
	slam_timer = 0.0
	tomb_hopping = false
	super_velocity = Vector2.ZERO
	visual.speed_scale = 1.0


# Quake knockback grows with how far Tomb fell during the slam.
# He doesn't move between landing and frame 3, so his position now is where he landed.
func tomb_quake_knockback() -> float:
	var fall := maxf(global_position.y - tomb_slam_start_y, 0.0)
	var kb := minf(tomb_quake_base_kb + fall * tomb_quake_kb_per_px, tomb_quake_max_kb)
	print("P%d Shield Quake: fell %.0fpx, knockback %.0f" % [player_number, fall, kb])
	return kb


func snare_super(frame: int, new_frame: bool) -> void:
	if not (new_frame and frame == 4):
		return
	var nearest = null  # first enemy along the whip
	for target in get_enemies_in_box(Vector2(190, 0), Vector2(380, 50)):
		if nearest == null or absf(target.global_position.x - global_position.x) < absf(nearest.global_position.x - global_position.x):
			nearest = target
	var whip_end := global_position + Vector2(380 * facing, 0)
	if nearest:
		whip_end = Vector2(nearest.global_position.x, global_position.y)
		if nearest.take_hit(4, Vector2(facing, 0), 0):  # 0 knockback, the root zeroes it anyway
			nearest.apply_root(1.5)
	var whip := Line2D.new()  # quick whip line, removed after 0.15s
	whip.top_level = true  # draw in world coordinates, ignore any flipping
	whip.width = 4.0
	whip.default_color = Color(0.3, 0.9, 0.75)
	whip.points = PackedVector2Array([global_position, whip_end])
	add_child(whip)
	get_tree().create_timer(0.15).timeout.connect(whip.queue_free)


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


# If this player is removed while the super freeze is on (e.g. scene change), unpause the game.
func _exit_tree() -> void:
	if is_freezing:
		get_tree().paused = false


func frost_wave() -> void:
	var bullet: Bullet = BULLET_SCENE.instantiate()
	var dir := Vector2(facing, 0)
	bullet.direction = dir
	bullet.rotation = dir.angle()
	bullet.speed = 500.0              # slow and big (sniper is 2200)
	bullet.damage = 12.0              # a bit weaker than the sniper's 14-18
	bullet.knockback_strength = 425.0 # sniper is 600, can KO
	bullet.lifetime = 1.0
	bullet.modulate = Color(0.4, 1.0, 1.0) # cyan
	bullet.scale = Vector2(3, 2)
	bullet.shooter = self
	bullet.pierce = true
	bullet.builds_meter = false  # a super shouldn't refill the meter
	bullet.min_hitstun = super_time_left(visual.frame) + combo_window  # comboable: stunned until after Flint can move
	bullet.position = get_parent().to_local(global_position + Vector2(facing * 30, 0))
	get_parent().add_child(bullet)
