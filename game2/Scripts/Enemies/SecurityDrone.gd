extends CharacterBody2D
class_name SecurityDrone

signal defeated(
	death_position: Vector2,
	xp_reward: int,
	loot_type: String
)

signal damage_received(
	hit_position: Vector2,
	damage_amount: int
)

@export var player: CharacterBody2D

@export var maximum_health := 12
@export var movement_speed := 48.0
@export var detection_range := 180.0

var health := 12

var home_position := Vector2.ZERO
var attack_timer := 1.2
var hurt_timer := 0.0
var stun_timer := 0.0
var stun_lockout := 0.0
var warning_timer := 0.0
var elapsed := 0.0

var dead := false

var shot_direction := Vector2.RIGHT

const OUTLINE := Color("#29283B")
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")
const STEEL := Color("#466479")
const HIGHLIGHT := Color("#86A0AD")
const RED := Color("#F37362")
const ENERGY := Color("#65E8D6")


func _ready() -> void:
	add_to_group("enemies")

	health = maximum_health

	home_position = global_position

	collision_layer = 2
	collision_mask = 1

	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	var collision := CollisionShape2D.new()

	var shape := CircleShape2D.new()
	shape.radius = 9.0

	collision.shape = shape
	collision.position = Vector2(0, -7)

	add_child(collision)


func _physics_process(delta: float) -> void:
	if dead or get_tree().paused:
		return

	if not is_instance_valid(player):
		return

	elapsed += delta

	hurt_timer = maxf(
		0.0,
		hurt_timer - delta
	)

	attack_timer = maxf(
		0.0,
		attack_timer - delta
	)

	stun_timer = maxf(0.0, stun_timer - delta)
	stun_lockout = maxf(0.0, stun_lockout - delta)
	if stun_timer > 0.0:
		velocity = Vector2.ZERO
		queue_redraw()
		return

	var distance := global_position.distance_to(
		player.global_position
	)

	var direction := global_position.direction_to(
		player.global_position
	)

	if warning_timer > 0.0:
		warning_timer -= delta

		velocity = Vector2.ZERO

		if warning_timer <= 0.0:
			fire_projectile()
			attack_timer = 2.0

	elif distance < detection_range:
		if distance > 120.0:
			velocity = direction * movement_speed

		elif distance < 65.0:
			velocity = -direction * movement_speed

		else:
			velocity = (
				direction.orthogonal()
				* sin(elapsed * 1.6)
				* movement_speed
				* 0.55
			)

		if attack_timer <= 0.0 and has_line_of_sight():
			warning_timer = 0.55
			AudioFX.sfx(get_tree(), "drone_alert", 1.0, 0.06)

			shot_direction = direction

	else:
		var home_distance := global_position.distance_to(
			home_position
		)

		if home_distance > 6.0:
			velocity = global_position.direction_to(
				home_position
			) * movement_speed
		else:
			velocity = Vector2.ZERO

	if hurt_timer > 0.0:
		velocity *= 0.2

	move_and_slide()

	queue_redraw()


func has_line_of_sight() -> bool:
	var query := PhysicsRayQueryParameters2D.create(
		global_position - Vector2(0, 5),
		player.global_position - Vector2(0, 4)
	)

	query.collision_mask = 1
	query.exclude = [get_rid()]

	var result := get_world_2d().direct_space_state.intersect_ray(
		query
	)

	return (
		result.is_empty()
		or result["collider"] == player
	)


func fire_projectile() -> void:
	AudioFX.sfx(get_tree(), "drone_shot", 1.0, 0.08)
	var projectile := DroneProjectile.new()

	get_parent().add_child(projectile)

	projectile.global_position = (
		global_position - Vector2(0, 5)
	)

	projectile.direction = shot_direction
	projectile.player = player
	projectile.source = self


func take_damage(amount: int, attack_origin: Vector2, knockback: float = -1.0) -> void:
	if dead:
		return

	health = maxi(0, health - amount)

	hurt_timer = 0.18

	damage_received.emit(
		global_position - Vector2(0, 20),
		amount
	)

	var force := 75.0 if knockback < 0.0 else knockback * 0.8
	velocity = attack_origin.direction_to(
		global_position
	) * force

	if health <= 0:
		die()

	queue_redraw()


func apply_stun(duration: float) -> void:
	if dead or duration <= 0.0:
		return
	if stun_timer > 0.0 or stun_lockout > 0.0:
		return
	var applied := duration * 0.7
	stun_timer = applied
	stun_lockout = applied + 1.8


func die() -> void:
	if dead:
		return

	dead = true

	defeated.emit(
		global_position,
		40,
		"Metal Scrap"
	)

	queue_free()


func _draw() -> void:
	var bob := sin(elapsed * 3.0) * 2.0

	var body_color := STEEL

	if hurt_timer > 0.0:
		body_color = Color.WHITE

	draw_set_transform(
		Vector2(0, -1),
		0.0,
		Vector2(1.0, 0.35)
	)

	draw_circle(
		Vector2.ZERO,
		12.0,
		Color(0.05, 0.06, 0.1, 0.35)
	)

	draw_set_transform(Vector2(0, bob - 8))

	draw_rect(
		Rect2(-12, -12, 24, 18),
		OUTLINE
	)

	draw_rect(
		Rect2(-10, -10, 20, 14),
		body_color
	)

	draw_rect(
		Rect2(-8, -9, 16, 3),
		HIGHLIGHT
	)

	draw_rect(
		Rect2(-18, -8, 6, 10),
		OUTLINE
	)

	draw_rect(
		Rect2(12, -8, 6, 10),
		OUTLINE
	)

	draw_rect(
		Rect2(-17, -7, 4, 7),
		STEEL
	)

	draw_rect(
		Rect2(13, -7, 4, 7),
		STEEL
	)

	draw_circle(
		Vector2(0, -3),
		6.0,
		OUTLINE
	)

	draw_circle(
		Vector2(0, -3),
		4.0,
		RED
	)

	draw_circle(
		Vector2(-1, -4),
		1.5,
		Color.WHITE
	)

	for side in [-1, 1]:
		var flame_height := 3.0 + absf(
			sin(elapsed * 14.0)
		) * 4.0

		draw_rect(
			Rect2(
				side * 15 - 1,
				1,
				3,
				flame_height
			),
			ENERGY
		)

	draw_set_transform(Vector2.ZERO)

	if warning_timer > 0.0:
		draw_line(
			Vector2(0, -5),
			Vector2(0, -5) + shot_direction * 150.0,
			Color(1.0, 0.25, 0.2, 0.6),
			1.0
		)

	if health < maximum_health:
		draw_rect(
			Rect2(-13, -32, 26, 4),
			OUTLINE
		)

		var ratio := float(health) / maximum_health

		draw_rect(
			Rect2(-12, -31, 24 * ratio, 2),
			RED
		)


class DroneProjectile:
	extends Node2D

	var direction := Vector2.RIGHT
	var speed := 145.0
	var lifetime := 2.0

	var player: CharacterBody2D
	var source: CharacterBody2D

	func _physics_process(delta: float) -> void:
		if get_tree().paused:
			return
		lifetime -= delta

		if lifetime <= 0.0:
			queue_free()
			return

		var destination := (
			global_position + direction * speed * delta
		)

		var query := PhysicsRayQueryParameters2D.create(
			global_position,
			destination
		)

		query.collision_mask = 1

		if is_instance_valid(source):
			query.exclude = [source.get_rid()]

		var result := (
			get_world_2d()
			.direct_space_state
			.intersect_ray(query)
		)

		if not result.is_empty():
			if result["collider"] == player:
				player.call("take_damage", 1)

			queue_free()
			return

		global_position = destination

		queue_redraw()

	func _draw() -> void:
		draw_circle(
			Vector2.ZERO,
			7.0,
			Color(1.0, 0.25, 0.15, 0.2)
		)

		draw_circle(
			Vector2.ZERO,
			3.5,
			Color("#F37362")
		)

		draw_circle(
			Vector2.ZERO,
			1.5,
			Color("#FFD881")
		)

