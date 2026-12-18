class_name Enemy
extends CharacterBody2D
## Patrols a platform, turns at walls and ledges. Stomping from above squashes
## it and bounces the hero; touching it any other way hurts the hero.

signal defeated(pos: Vector2)

const SPEED := 24.0
const GRAVITY := 780.0
const MAX_FALL := 330.0

var dir: int = -1
var dead: bool = false

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var sensor: Area2D = $Sensor
@onready var edge_ray: RayCast2D = $EdgeRay


func _ready() -> void:
	add_to_group("enemy")
	sensor.body_entered.connect(_on_sensor_body_entered)
	sprite.play("walk")
	_apply_dir()


func _apply_dir() -> void:
	sprite.flip_h = dir < 0
	edge_ray.position.x = dir * 9.0


func _flip() -> void:
	dir = -dir
	_apply_dir()


func _physics_process(delta: float) -> void:
	if dead:
		return
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
	velocity.x = dir * SPEED
	move_and_slide()
	if is_on_floor():
		if is_on_wall():
			_flip()
		else:
			edge_ray.force_raycast_update()
			if not edge_ray.is_colliding():
				_flip()
	elif is_on_wall():
		_flip()


func _on_sensor_body_entered(body: Node2D) -> void:
	if dead or body == null or not is_instance_valid(body):
		return
	if not body.is_in_group("player"):
		return
	var p := body as CharacterBody2D
	if p == null:
		return
	var feet := p.global_position.y + 12.0
	if p.velocity.y > 20.0 and feet < global_position.y - 1.0:
		_squash(p)
	elif p.has_method("hurt"):
		p.hurt(global_position)


func _squash(p: CharacterBody2D) -> void:
	if dead:
		return
	dead = true
	velocity = Vector2.ZERO
	sensor.set_deferred("monitoring", false)
	edge_ray.enabled = false
	sprite.play("squash")
	if p.has_method("bounce"):
		p.bounce()
	var g := _game()
	if g != null and g.has_method("play_sfx"):
		g.play_sfx("stomp")
	defeated.emit(global_position)
	# little squash pop
	sprite.scale = Vector2(1.25, 0.72)
	var tw := create_tween()
	tw.tween_interval(0.26)
	tw.tween_property(sprite, "scale", Vector2(1.05, 0.9), 0.08)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.22)
	tw.tween_callback(queue_free)


func _game() -> Node:
	return get_tree().get_first_node_in_group("game")
