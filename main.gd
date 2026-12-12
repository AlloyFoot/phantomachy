extends Node2D

const PLAYER_SCENE := preload("res://player/player.tscn")
const PAUSE_MENU := preload("res://ui/pause_menu.gd")

var players: Array = []
var match_over := false  # so the results screen only opens once
var stage: Stage


func _ready() -> void:
	Game.match_started = false
	stage = get_tree().get_first_node_in_group("stage") as Stage
	assert(stage != null, "No stage found. Does the stage's root node have stage.gd attached?")
	if Game.setup.is_empty():
		Game.setup = [
			{"player_number": 1, "fighter": Game.FIGHTERS[0]},
			{"player_number": 2, "fighter": Game.FIGHTERS[1]},
		]
	for entry in Game.setup:
		var p = PLAYER_SCENE.instantiate()
		p.player_number = entry["player_number"]
		p.fighter = entry["fighter"]
		p.stocks = Game.stocks
		add_child(p)
		p.eliminated.connect(_on_player_eliminated)
		players.append(p)
	$HUD.setup(players)
	$HUD.run_countdown(players.size(), stage.stage_name)
	add_child(PAUSE_MENU.new())


func _on_player_eliminated(_player) -> void:
	call_deferred("check_match_end")  # wait until every KO this frame has happened before counting


func check_match_end() -> void:
	if match_over:
		return
	var alive := players.filter(func(x): return not x.is_out)
	if alive.size() <= 1:
		match_over = true
		$HUD.show_results(alive[0] if alive.size() == 1 else null)


# ---------------- DEV HOTKEYS (debug builds only) ----------------
# Only work when running from the editor / a debug build.
# Exported release builds ignore them (OS.is_debug_build() is false).
#   F1  fill every living player's super meter
#   F2  +20% damage to every living player
#   F3  reset every player's damage to 0
#   F4  give every living player the next weapon in the spawner pool
#   F5  toggle infinite super
#   F6  toggle slow motion (0.3x speed)
#   F7  restart the match
#   F8  test screen shake (0.6 trauma)
# They don't fire during a super's freeze or while the pause menu is open,
# because the tree is paused (and Main with it).

var infinite_super := false
var dev_weapon_index := 0


func _process(_delta: float) -> void:
	if infinite_super:
		for p in living_players():
			p.super_meter = p.super_max


func _exit_tree() -> void:
	Engine.time_scale = 1.0  # don't let slow-mo leak into menus or rematches


func living_players() -> Array:
	return players.filter(func(x): return not x.is_out)


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_F1:
			for p in living_players():
				p.super_meter = p.super_max
			print("[DEV] F1: super meters full")
		KEY_F2:
			for p in living_players():
				p.damage_percent += 20.0
			print("[DEV] F2: +20% damage")
		KEY_F3:
			for p in players:
				p.damage_percent = 0.0
			print("[DEV] F3: damage reset to 0")
		KEY_F4:
			var pool: Array[WeaponData] = $WeaponSpawner.pool
			if pool.is_empty():
				print("[DEV] F4: weapon pool is empty")
				return
			var data: WeaponData = pool[dev_weapon_index % pool.size()]
			dev_weapon_index += 1
			for p in living_players():
				p.pick_up_weapon(data)
			print("[DEV] F4: gave everyone %s" % data.resource_path.get_file().get_basename())
		KEY_F5:
			infinite_super = not infinite_super
			print("[DEV] F5: infinite super %s" % ("ON" if infinite_super else "OFF"))
		KEY_F6:
			Engine.time_scale = 1.0 if Engine.time_scale < 1.0 else 0.3
			print("[DEV] F6: time scale %.1f" % Engine.time_scale)
		KEY_F7:
			print("[DEV] F7: restarting match")
			get_tree().paused = false
			Engine.time_scale = 1.0
			Game.match_started = false  # so the blast zone doesn't count the teardown as KOs
			get_tree().reload_current_scene()
		KEY_F8:
			$Camera2D.shake(0.6)
			print("[DEV] F8: screen shake 0.6")
		_:
			return  # not a dev key: let other nodes have it
	get_viewport().set_input_as_handled()
