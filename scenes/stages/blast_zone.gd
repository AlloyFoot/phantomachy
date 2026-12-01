extends Area2D

func _ready() -> void:
	body_exited.connect(_on_body_exited)


func _on_body_exited(body: Node2D) -> void:
	if not Game.match_started: return
	if body.has_method("ko"):
		body.ko()
