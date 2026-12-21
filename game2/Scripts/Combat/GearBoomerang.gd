extends Node2D

## Thrown Gear Boomerang projectile. Flies out to max_range, then homes back
## to the player. Each enemy can be hit once per throw.

var player: CharacterBody2D
var combat_manager: Node
var source_pos := Vector2.ZERO
var direction := Vector2.RIGHT
var speed := 230.0
var max_range := 130.0
var radius := 18.0
var damage := 2
var knockback := 45.0

var traveled := 0.0
var returning := false
var angle := 0.0
var lifetime := 3.0
var hit_targets := {}

const OUTLINE := Color("#29283B")
const GOLD := Color("#FFD881")
const COPPER := Color("#C97542")
const METAL := Color("#C6CDD4")


func _ready() -> void:
	z_index = 40
	global_position = source_pos


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return

	angle += delta * 15.0
	var step := speed * delta
	if not returning:
		global_position += direction * step
		traveled += step
		if traveled >= max_range:
			returning = true
	else:
		if not is_instance_valid(player):
			queue_free()
			return
		var target: Vector2 = player.global_position + Vector2(0, -8)
		var to_player := global_position.direction_to(target)
		global_position += to_player * step * 1.15
		if global_position.distance_to(target) <= 16.0:
			queue_free()
			return

	_check_hits()
	queue_redraw()


func _check_hits() -> void:
	if not is_instance_valid(combat_manager):
		return
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		var id := enemy.get_instance_id()
		if hit_targets.has(id):
			continue
		var ep: Vector2 = enemy.global_position + Vector2(0, -8)
		if ep.distance_to(global_position) <= radius + 10.0:
			hit_targets[id] = true
			combat_manager.call("on_boomerang_hit", enemy, damage, knockback, global_position)


func _draw() -> void:
	# Soft golden trail ring
	draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 16, Color(1.0, 0.85, 0.5, 0.22), 1.5)

	# Spinning gear teeth
	for i in 8:
		var a := angle + i * TAU / 8.0
		var p := Vector2(cos(a), sin(a)) * 10.0
		draw_rect(Rect2(p - Vector2(2.5, 2.5), Vector2(5, 5)), OUTLINE)
		draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), COPPER)

	draw_circle(Vector2.ZERO, 9.0, OUTLINE)
	draw_circle(Vector2.ZERO, 7.0, GOLD)
	draw_circle(Vector2.ZERO, 3.2, OUTLINE)
	draw_circle(Vector2.ZERO, 1.7, METAL)
