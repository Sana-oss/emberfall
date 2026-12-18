class_name SpikeHazard
extends Area2D
## Damage zone spawned on top of every spike tile. Hurts the hero on touch.

func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body == null or not is_instance_valid(body):
		return
	if body.is_in_group("player") and body.has_method("hurt"):
		body.hurt(global_position + Vector2(0, 8))
