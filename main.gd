extends Node2D

const PLAYER_SCENE := preload("res://player/player.tscn")

var players: Array = []


func _ready() -> void:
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


func _on_player_eliminated(_player) -> void:
	var alive := players.filter(func(x): return not x.is_out)
	if alive.size() == 1:
		print("Player %d wins!" % alive[0].player_number)
