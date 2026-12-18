class_name GemPickup
extends Area2D
## Spinning gem. Emits `picked` once when the hero touches it, then pops.

signal picked(pos: Vector2)

var taken: bool = false
var _phase: float = 0.0

@onready var sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	add_to_group("gem")
	sprite.play("spin")
	_phase = fposmod(global_position.x * 0.07, TAU)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if taken:
		return
	_phase += delta * 3.2
	sprite.position.y = sin(_phase) * 1.5


func _on_body_entered(body: Node2D) -> void:
	if taken or body == null or not is_instance_valid(body):
		return
	if not body.is_in_group("player"):
		return
	taken = true
	set_deferred("monitoring", false)
	picked.emit(global_position)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(sprite, "scale", Vector2(1.7, 1.7), 0.16)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.16)
	tw.chain().tween_callback(queue_free)
