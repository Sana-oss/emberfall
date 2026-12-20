extends CharacterBody2D
class_name ClockworkBoss

signal defeated(death_position: Vector2)
signal damage_received(hit_position: Vector2, damage_amount: int)
signal boss_health_changed(current: int, maximum: int)

@export var player: CharacterBody2D
@export var arena_center := Vector2(4920, 840)
@export var arena_radius := 210.0

var max_health := 55
var health := 55
var damage := 2
var move_speed := 50.0

var hurt_timer := 0.0
var stun_timer := 0.0
var stun_lockout := 0.0
var action_timer := 1.6
var charge_timer := 0.0
var charge_dir := Vector2.RIGHT
var gear_burst_timer := 0.0
var elapsed := 0.0
var dead := false

const OUTLINE := Color("#29283B")
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")
const BRASS := Color("#C99242")
const BRASS_HI := Color("#F5C970")
const STEEL := Color("#425669")
const STEEL_HI := Color("#7895A8")
const ENERGY := Color("#65E8D6")
const RAGE := Color("#F35E52")


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	health = max_health
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(42, 28)
	col.shape = shape
	col.position = Vector2(0, -14)
	add_child(col)

	boss_health_changed.emit(health, max_health)


func return_to_arena() -> void:
	if global_position.distance_to(arena_center) > arena_radius:
		velocity = global_position.direction_to(arena_center) * move_speed * 1.4
		move_and_slide()


func _physics_process(delta: float) -> void:
	if dead:
		return

	elapsed += delta
	hurt_timer = maxf(0.0, hurt_timer - delta)
	stun_timer = maxf(0.0, stun_timer - delta)
	stun_lockout = maxf(0.0, stun_lockout - delta)
	gear_burst_timer = maxf(0.0, gear_burst_timer - delta)

	if get_tree().paused:
		velocity = Vector2.ZERO
		queue_redraw()
		return

	if not is_instance_valid(player) or bool(player.get("is_dead")):
		return_to_arena()
		queue_redraw()
		return

	if not bool(player.get_meta("inside_city", false)):
		return_to_arena()
		queue_redraw()
		return

	if stun_timer > 0.0:
		velocity = velocity.move_toward(Vector2.ZERO, 240.0 * delta)
		move_and_slide()
		queue_redraw()
		return

	var enraged := health <= max_health / 2
	var dist := global_position.distance_to(player.global_position)
	var dir := global_position.direction_to(player.global_position)

	if charge_timer > 0.0:
		charge_timer -= delta
		velocity = charge_dir * (175.0 if enraged else 140.0)
		move_and_slide()
		if dist < 34.0:
			player.call("take_damage", damage, global_position)
		queue_redraw()
		return

	action_timer -= delta
	if action_timer <= 0.0 and dist < 270.0:
		if dist > 80.0 and randf() < 0.55:
			charge_dir = dir
			charge_timer = 0.5
			action_timer = 2.0 if enraged else 2.8
		else:
			fire_gear_volley(enraged)
			action_timer = 2.1 if enraged else 2.9

	if global_position.distance_to(arena_center) > arena_radius:
		return_to_arena()
	else:
		velocity = dir * (move_speed * (1.28 if enraged else 1.0))
		move_and_slide()

	if dist < 28.0:
		player.call("take_damage", 1, global_position)

	queue_redraw()


func fire_gear_volley(enraged: bool) -> void:
	gear_burst_timer = 0.45
	AudioFX.sfx(get_tree(), "gear_volley", 1.0, 0.05)
	var count := 8 if enraged else 6
	var base_angle := global_position.direction_to(player.global_position).angle()
	for i in range(count):
		var a := base_angle + (TAU * float(i) / float(count))
		var gear := GearProjectile.new()
		get_parent().add_child(gear)
		gear.global_position = global_position + Vector2(0, -18)
		gear.direction = Vector2(cos(a), sin(a))
		gear.player = player
		gear.source = self


func take_damage(amount: int, attack_origin: Vector2 = Vector2.ZERO, knockback: float = -1.0) -> void:
	if dead or amount <= 0:
		return

	health = maxi(0, health - amount)
	hurt_timer = 0.14
	AudioFX.sfx(get_tree(), "boss_hit", 1.08, 0.06)
	damage_received.emit(global_position + Vector2(0, -58), amount)
	boss_health_changed.emit(health, max_health)

	if attack_origin != Vector2.ZERO:
		var force := 40.0 if knockback < 0.0 else knockback * 0.5
		velocity = attack_origin.direction_to(global_position) * force
		move_and_slide()

	if health <= 0:
		die()
	queue_redraw()


func apply_stun(duration: float) -> void:
	if dead or duration <= 0.0:
		return
	if stun_timer > 0.0 or stun_lockout > 0.0:
		return
	var applied := duration * 0.3
	stun_timer = applied
	stun_lockout = applied + 2.6


func die() -> void:
	if dead:
		return
	dead = true
	boss_health_changed.emit(0, max_health)
	defeated.emit(global_position)
	queue_free()


func _draw() -> void:
	var enraged := health <= max_health / 2
	var core_col := RAGE if enraged else ENERGY
	var body_col := Color.WHITE if hurt_timer > 0.0 else STEEL
	var brass_col := Color.WHITE if hurt_timer > 0.0 else BRASS
	var bob := sin(elapsed * (6.5 if enraged else 3.2)) * 2.0

	if gear_burst_timer > 0.0:
		var t := 1.0 - gear_burst_timer / 0.45
		draw_arc(Vector2(0, -18), 18.0 + t * 50.0, 0.0, TAU, 28, Color(core_col.r, core_col.g, core_col.b, 1.0 - t), 2.5)

	# Ground shadow
	draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 28.0, Color(0.04, 0.05, 0.09, 0.42))
	draw_set_transform(Vector2(0, bob))

	# Spinning back gear halo
	var gear_center := Vector2(0, -34)
	draw_circle(gear_center, 27.0, OUTLINE)
	draw_circle(gear_center, 24.0, brass_col)
	draw_circle(gear_center, 18.0, Color("#24303C"))
	var spin := elapsed * (3.6 if enraged else 1.4)
	for i in range(8):
		var a := spin + i * TAU / 8.0
		var p := gear_center + Vector2(cos(a), sin(a)) * 26.0
		draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), OUTLINE)
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), BRASS_HI)

	# Legs
	var step := sin(elapsed * 7.0) * 3.0 if velocity.length() > 10.0 else 0.0
	draw_rect(Rect2(-17, -16 + step, 12, 16), OUTLINE)
	draw_rect(Rect2(5, -16 - step, 12, 16), OUTLINE)
	draw_rect(Rect2(-15, -14 + step, 8, 12), BRASS)
	draw_rect(Rect2(7, -14 - step, 8, 12), BRASS)

	# Torso clock chassis
	draw_rect(Rect2(-22, -52, 44, 38), OUTLINE)
	draw_rect(Rect2(-19, -49, 38, 32), body_col)
	draw_rect(Rect2(-19, -49, 38, 5), STEEL_HI)

	# Clockface core
	draw_circle(Vector2(0, -34), 13.0, OUTLINE)
	draw_circle(Vector2(0, -34), 11.0, Color("#F2E5C2"))
	draw_line(Vector2(0, -34), Vector2(0, -34) + Vector2(cos(spin * 2.0), sin(spin * 2.0)) * 9.0, OUTLINE, 2.0)
	draw_line(Vector2(0, -34), Vector2(0, -34) + Vector2(cos(spin * 0.5), sin(spin * 0.5)) * 6.0, RAGE, 2.0)
	draw_circle(Vector2(0, -34), 2.5, core_col)
	draw_circle(Vector2(0, -34), 18.0 + sin(elapsed * 7.0) * 3.0, Color(core_col.r, core_col.g, core_col.b, 0.18))

	# Shoulders & crest
	draw_rect(Rect2(-30, -47, 9, 22), OUTLINE)
	draw_rect(Rect2(21, -47, 9, 22), OUTLINE)
	draw_rect(Rect2(-28, -45, 5, 18), brass_col)
	draw_rect(Rect2(23, -45, 5, 18), brass_col)
	draw_rect(Rect2(-12, -59, 24, 9), OUTLINE)
	draw_rect(Rect2(-10, -57, 20, 5), core_col)

	draw_set_transform(Vector2.ZERO)

	if charge_timer > 0.0:
		draw_line(Vector2(0, -24), Vector2(0, -24) + charge_dir * 46.0, Color(1.0, 0.35, 0.25, 0.7), 2.0)


class GearProjectile:
	extends Node2D

	var direction := Vector2.RIGHT
	var speed := 125.0
	var lifetime := 2.6
	var elapsed := 0.0
	var player: CharacterBody2D
	var source: CharacterBody2D

	func _physics_process(delta: float) -> void:
		if get_tree().paused:
			return
		elapsed += delta
		lifetime -= delta
		if lifetime <= 0.0:
			queue_free()
			return

		var dest := global_position + direction * speed * delta
		var query := PhysicsRayQueryParameters2D.create(global_position, dest)
		query.collision_mask = 1
		if is_instance_valid(source):
			query.exclude = [source.get_rid()]
		var result := get_world_2d().direct_space_state.intersect_ray(query)
		if not result.is_empty():
			if result["collider"] == player:
				player.call("take_damage", 1, global_position)
			queue_free()
			return

		global_position = dest
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, 6.0, Color("#29283B"))
		draw_circle(Vector2.ZERO, 4.5, Color("#F5C970"))
		for i in range(4):
			var a := elapsed * 10.0 + i * PI * 0.5
			draw_rect(Rect2(Vector2(cos(a), sin(a)) * 4.5 - Vector2(1.5, 1.5), Vector2(3, 3)), Color("#65E8D6"))
		draw_circle(Vector2.ZERO, 1.8, Color("#29283B"))

