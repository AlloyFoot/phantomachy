extends Node2D

const PLAYER_SCENE := preload("res://player/player.tscn")

var players: Array = []


func _ready() -> void:
	Game.match_started = false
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
	$HUD.run_countdown(players.size())


func _on_player_eliminated(_player) -> void:
	var alive := players.filter(func(x): return not x.is_out)
	if alive.size() <= 1:
		$HUD.show_results(alive[0] if alive.size() == 1 else null)
