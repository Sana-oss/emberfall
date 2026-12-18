class_name GoalFlag
extends Area2D
## The Mosslight banner at the end of the level. Emits `reached` once.

signal reached

var done: bool = false
var _t: float = 0.0

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_t = randf() * TAU


func _process(delta: float) -> void:
	_t += delta
	if not done and sprite != null:
		sprite.rotation = sin(_t * 1.7) * 0.028


func _on_body_entered(body: Node2D) -> void:
	if done or body == null or not is_instance_valid(body):
		return
	if not body.is_in_group("player"):
		return
	done = true
	reached.emit()
	if sprite != null:
		var tw := create_tween()
		tw.tween_property(sprite, "scale", Vector2(1.12, 1.12), 0.1)
		tw.tween_property(sprite, "scale", Vector2.ONE, 0.2)
