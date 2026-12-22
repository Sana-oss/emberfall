extends CharacterBody2D
class_name FrostWisp

## Hovering ice spirit that guards Whitepeak Quarry. Keeps its distance,
## telegraphs a line, then fires a slow ice shard at the player.

signal defeated(death_position: Vector2, xp_reward: int, loot_type: String)
signal damage_received(hit_position: Vector2, damage_amount: int)

@export var player: CharacterBody2D

var max_health := 4
var health := 4
var damage := 1
var move_speed := 34.0
var detection_range := 190.0
var xp_reward := 25
var loot_type := "Energy Crystal"

var home_position := Vector2.ZERO
var attack_timer := 1.4
var warning_timer := 0.0
var hurt_timer := 0.0
var stun_timer := 0.0
var stun_lockout := 0.0
var elapsed := 0.0
var dead := false
var shot_direction := Vector2.RIGHT

const OUTLINE := Color("#29283B")
const ICE := Color("#7FD3EE")
const ICE_LIGHT := Color("#D9F6FF")
const ICE_DEEP := Color("#3E7FA3")
const SHARD_COLOR := Color("#8FE3F7")
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")


func _ready() -> void:
	add_to_group("enemies")
	home_position = global_position
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 9.0
	col.shape = shape
	col.position = Vector2(0, -18)
	add_child(col)


func _player_available() -> bool:
	if not is_instance_valid(player) or bool(player.get("is_dead")):
		return false
	if bool(player.get_meta("on_title_screen", false)):
		return false
	if bool(player.get_meta("inside_building", false)) or bool(player.get_meta("inside_lab", false)) or bool(player.get_meta("inside_city", false)):
		return false
	return true


func _physics_process(delta: float) -> void:
	if dead or get_tree().paused:
		return

	elapsed += delta
	hurt_timer = maxf(0.0, hurt_timer - delta)
	attack_timer = maxf(0.0, attack_timer - delta)
	stun_timer = maxf(0.0, stun_timer - delta)
	stun_lockout = maxf(0.0, stun_lockout - delta)

	if stun_timer > 0.0:
		velocity = velocity.move_toward(Vector2.ZERO, 160.0 * delta)
		queue_redraw()
		return

	if warning_timer > 0.0:
		warning_timer -= delta
		velocity = Vector2.ZERO
		if warning_timer <= 0.0:
			fire_shard()
			attack_timer = 2.4
		queue_redraw()
		return

	if _player_available():
		var dist := global_position.distance_to(player.global_position)
		var dir := global_position.direction_to(player.global_position)
		if dist < detection_range:
			if dist > 118.0:
				velocity = dir * move_speed
			elif dist < 76.0:
				velocity = -dir * move_speed
			else:
				velocity = dir.orthogonal() * sin(elapsed * 1.7) * move_speed * 0.6
			if attack_timer <= 0.0 and dist < 180.0:
				warning_timer = 0.45
				shot_direction = dir
				AudioFX.sfx(get_tree(), "wisp_shot", 1.35, 0.08)
		else:
			_drift_home(delta)
	else:
		_drift_home(delta)

	if hurt_timer > 0.0:
		velocity *= 0.2

	move_and_slide()
	queue_redraw()


func _drift_home(delta: float) -> void:
	if global_position.distance_to(home_position) > 8.0:
		velocity = global_position.direction_to(home_position) * move_speed * 0.7
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 60.0 * delta)


func fire_shard() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var shard := WispShard.new()
	parent_node.add_child(shard)
	shard.global_position = global_position + Vector2(0, -18) + shot_direction * 10.0
	shard.direction = shot_direction.normalized()
	shard.player = player
	shard.source = self


func take_damage(amount: int, attack_origin: Vector2 = Vector2.ZERO, knockback: float = -1.0) -> void:
	if dead or amount <= 0:
		return
	health = maxi(0, health - amount)
	hurt_timer = 0.18
	damage_received.emit(global_position + Vector2(0, -34), amount)
	if attack_origin != Vector2.ZERO:
		var force := 60.0 if knockback < 0.0 else knockback * 0.9
		velocity = attack_origin.direction_to(global_position) * force
	if health <= 0:
		die()
	queue_redraw()


func apply_stun(duration: float) -> void:
	if dead or duration <= 0.0:
		return
	if stun_timer > 0.0 or stun_lockout > 0.0:
		return
	var applied := duration * 0.75
	stun_timer = applied
	stun_lockout = applied + 1.6


func die() -> void:
	if dead:
		return
	dead = true
	defeated.emit(global_position, xp_reward, loot_type)
	queue_free()


func _draw() -> void:
	var bob := sin(elapsed * 3.2) * 2.2
	var body_col := Color.WHITE if hurt_timer > 0.0 else ICE
	var light_col := Color.WHITE if hurt_timer > 0.0 else ICE_LIGHT

	# Ground shadow
	draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 9.0, Color(0.05, 0.06, 0.12, 0.28))

	# Floating crystal body
	var cy := -19.0 + bob
	draw_circle(Vector2(0, cy), 15.0, Color(ICE.r, ICE.g, ICE.b, 0.16))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, cy - 15),
		Vector2(10, cy - 2),
		Vector2(7, cy + 10),
		Vector2(0, cy + 13),
		Vector2(-7, cy + 10),
		Vector2(-10, cy - 2),
	]), OUTLINE)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, cy - 12),
		Vector2(7.5, cy - 2),
		Vector2(5, cy + 7.5),
		Vector2(0, cy + 10),
		Vector2(-5, cy + 7.5),
		Vector2(-7.5, cy - 2),
	]), body_col)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, cy - 12),
		Vector2(7.5, cy - 2),
		Vector2(0, cy + 1),
		Vector2(-7.5, cy - 2),
	]), light_col)
	draw_rect(Rect2(-4, cy - 4, 2, 3), OUTLINE)
	draw_rect(Rect2(2, cy - 4, 2, 3), OUTLINE)

	# Orbiting ice fragments
	for i in 3:
		var a := elapsed * 2.4 + i * TAU / 3.0
		var p := Vector2(cos(a) * 15.0, cy + sin(a) * 6.0)
		draw_rect(Rect2(p.x - 1.5, p.y - 1.5, 3, 3), ICE_LIGHT)

	draw_set_transform(Vector2.ZERO)

	if stun_timer > 0.0:
		for i in 3:
			var a2 := elapsed * 9.0 + i * TAU / 3.0
			var sp := Vector2(cos(a2) * 9.0, cy - 16.0 + sin(a2) * 3.0)
			draw_rect(Rect2(sp - Vector2(2, 2), Vector2(4, 4)), Color("#FFE27A"))

	if warning_timer > 0.0:
		var alpha := 0.35 + 0.35 * sin(elapsed * 30.0)
		draw_line(Vector2(0, cy), Vector2(0, cy) + shot_direction * 120.0, Color(ICE_LIGHT.r, ICE_LIGHT.g, ICE_LIGHT.b, alpha), 1.5)

	if health < max_health:
		draw_rect(Rect2(-11, -42, 22, 4), OUTLINE)
		var ratio := float(health) / float(max_health)
		draw_rect(Rect2(-10, -41, 20.0 * ratio, 2), ICE)


class WispShard:
	extends Node2D

	var direction := Vector2.RIGHT
	var speed := 128.0
	var lifetime := 2.2
	var player: CharacterBody2D
	var source: CharacterBody2D

	func _physics_process(delta: float) -> void:
		if get_tree().paused:
			return
		lifetime -= delta
		if lifetime <= 0.0:
			queue_free()
			return

		var destination := global_position + direction * speed * delta
		var query := PhysicsRayQueryParameters2D.create(global_position, destination)
		query.collision_mask = 1
		if is_instance_valid(source):
			query.exclude = [source.get_rid()]
		var result := get_world_2d().direct_space_state.intersect_ray(query)
		if not result.is_empty():
			if result["collider"] == player:
				player.call("take_damage", 1)
			queue_free()
			return

		global_position = destination
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 7.0, Color(0.55, 0.9, 1.0, 0.22))
		var d := direction.normalized()
		var perp := d.orthogonal() * 3.0
		draw_colored_polygon(PackedVector2Array([
			Vector2.ZERO + d * 8.0,
			Vector2.ZERO + perp,
			Vector2.ZERO - d * 5.0,
			Vector2.ZERO - perp,
		]), Color("#29283B"))
		draw_colored_polygon(PackedVector2Array([
			Vector2.ZERO + d * 6.0,
			Vector2.ZERO + perp * 0.55,
			Vector2.ZERO - d * 3.0,
			Vector2.ZERO - perp * 0.55,
		]), SHARD_COLOR)
		draw_circle(Vector2.ZERO - d * 1.0, 1.5, Color.WHITE)
