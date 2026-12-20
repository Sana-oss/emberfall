extends Node2D
class_name EnergyPulse

const ENERGY := Color("#65E8D6")
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")

var direction := Vector2.RIGHT
var speed := 250.0
var maximum_distance := 190.0
var travelled := 0.0
var damage := 2

var source_body: CharacterBody2D

var elapsed := 0.0
var exploded := false

var trail: Array[Vector2] = []


func configure(
	start_position: Vector2,
	attack_direction: Vector2,
	attack_damage: int,
	attacker: CharacterBody2D
) -> void:
	global_position = start_position
	direction = attack_direction.normalized()
	damage = attack_damage
	source_body = attacker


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
		global_position = result["position"]

		var target = result["collider"]

		if is_instance_valid(target):
			if target.is_in_group("enemies"):
				if target.has_method("take_damage"):
					target.call(
						"take_damage",
						damage,
						start - direction * 12.0
					)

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


func explode() -> void:
	if exploded:
		return

	exploded = true
	AudioFX.sfx(get_tree(), "pulse_explode", 1.0, 0.08)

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
	particles.color = ENERGY
	particles.finished.connect(particles.queue_free)
	particles.emitting = true

	queue_free()


func _draw() -> void:
	for i in range(trail.size()):
		var alpha := 1.0 - float(i) / 8.0

		draw_circle(
			to_local(trail[i]),
			maxf(0.6, alpha * 3.0),
			Color(0.3, 1.0, 0.9, alpha * 0.5)
		)

	draw_circle(
		Vector2.ZERO,
		10.0,
		Color(0.2, 1.0, 0.9, 0.15)
	)

	draw_circle(
		Vector2.ZERO,
		5.0,
		ENERGY
	)

	draw_circle(
		Vector2.ZERO,
		2.5,
		Color.WHITE
	)

	draw_arc(
		Vector2.ZERO,
		7.0,
		elapsed * 8.0,
		elapsed * 8.0 + 3.5,
		12,
		ENERGY,
		1.0
	)

