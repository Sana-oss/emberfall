extends Node2D
class_name EnergyPulse

const ENERGY := Color("#65E8D6")
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")

var direction := Vector2.RIGHT
var speed := 250.0
var maximum_distance := 190.0
var travelled := 0.0
var damage := 2

var pierce := false
var radius := 5.0
var color := Color("#65E8D6")
var secondary := Color("#D6FFF9")
var hit_targets := {}

var source_body: CharacterBody2D

var elapsed := 0.0
var exploded := false

var trail: Array[Vector2] = []


func configure(
	start_position: Vector2,
	attack_direction: Vector2,
	attack_damage: int,
	attacker: CharacterBody2D,
	options: Dictionary = {}
) -> void:
	global_position = start_position
	direction = attack_direction.normalized()
	damage = attack_damage
	source_body = attacker
	speed = float(options.get("speed", speed))
	maximum_distance = float(options.get("maximum_distance", maximum_distance))
	pierce = bool(options.get("pierce", pierce))
	radius = float(options.get("radius", radius))
	color = options.get("color", color)
	secondary = options.get("secondary", secondary)


func _physics_process(delta: float) -> void:
	if exploded:
		return

	elapsed += delta

	var distance := minf(
		speed * delta,
		maximum_distance - travelled
	)

	var start := global_position
	var destination := start + direction * distance

	var query := PhysicsRayQueryParameters2D.create(
		start,
		destination
	)

	query.collision_mask = 3

	if is_instance_valid(source_body):
		query.exclude = [source_body.get_rid()]

	var result := get_world_2d().direct_space_state.intersect_ray(
		query
	)

	if not result.is_empty():
		var target = result["collider"]
		var is_enemy_hit: bool = is_instance_valid(target) and target.is_in_group("enemies")

		if pierce and is_enemy_hit:
			# Piercing beams damage each enemy once and keep flying.
			_hit_target(target, start - direction * 12.0)
			trail.push_front(start)
			if trail.size() > 8:
				trail.pop_back()
			global_position = destination
			travelled += distance
			if travelled >= maximum_distance:
				explode()
				return
			queue_redraw()
			return

		global_position = result["position"]

		if not pierce and is_enemy_hit:
			_hit_target(target, start - direction * 12.0)

		explode()
		return

	trail.push_front(start)

	if trail.size() > 8:
		trail.pop_back()

	global_position = destination
	travelled += distance

	if travelled >= maximum_distance:
		explode()
		return

	queue_redraw()


## Applies damage to an enemy once per projectile (piercing beams reuse this).
func _hit_target(target: Node, from_position: Vector2) -> void:
	if not is_instance_valid(target) or not target.is_in_group("enemies"):
		return
	var target_id: int = target.get_instance_id()
	if hit_targets.has(target_id):
		return
	hit_targets[target_id] = true
	if target.has_method("take_damage"):
		target.call("take_damage", damage, from_position)


func explode() -> void:
	if exploded:
		return

	exploded = true
	AudioFX.sfx(get_tree(), "pulse_explode", 0.82 if pierce else 1.0, 0.08)

	var parent_node := get_parent()

	var particles := CPUParticles2D.new()

	parent_node.add_child(particles)

	particles.global_position = global_position
	particles.amount = 12
	particles.lifetime = 0.26
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.spread = 180.0
	particles.gravity = Vector2.ZERO
	particles.initial_velocity_min = 25.0
	particles.initial_velocity_max = 72.0
	particles.scale_amount_min = 1.0
	particles.scale_amount_max = 2.0
	particles.color = color
	particles.finished.connect(particles.queue_free)
	particles.emitting = true

	queue_free()


func _draw() -> void:
	for i in range(trail.size()):
		var alpha := 1.0 - float(i) / 8.0

		draw_circle(
			to_local(trail[i]),
			maxf(0.6, alpha * 3.0),
			Color(color.r, color.g, color.b, alpha * 0.5)
		)

	if pierce:
		draw_line(Vector2.ZERO, -direction * 20.0, Color(secondary.r, secondary.g, secondary.b, 0.7), 3.0)
		draw_line(Vector2.ZERO, -direction * 32.0, Color(color.r, color.g, color.b, 0.3), 2.0)

	draw_circle(
		Vector2.ZERO,
		10.0 + maxf(0.0, radius - 5.0),
		Color(color.r, color.g, color.b, 0.15)
	)

	draw_circle(
		Vector2.ZERO,
		radius,
		color
	)

	draw_circle(
		Vector2.ZERO,
		maxf(1.5, radius * 0.5),
		secondary
	)

	draw_arc(
		Vector2.ZERO,
		radius + 2.0,
		elapsed * 8.0,
		elapsed * 8.0 + 3.5,
		12,
		color,
		1.0
	)

