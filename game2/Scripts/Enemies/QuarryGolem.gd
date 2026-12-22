extends CharacterBody2D

## Mini-boss of Whitepeak Quarry. A snow-capped stone golem that alternates
## telegraphed rock volleys at range with a ground slam up close.

signal defeated(death_position: Vector2)
signal damage_received(hit_position: Vector2, damage_amount: int)
signal boss_health_changed(current: int, maximum: int)

@export var player: CharacterBody2D
@export var arena_center := Vector2.ZERO
@export var arena_radius := 175.0

var max_health := 30
var health := 30
var damage := 2
var move_speed := 38.0

var hurt_timer := 0.0
var stun_timer := 0.0
var stun_lockout := 0.0
var action_timer := 1.7
var windup_timer := 0.0
var slam_timer := 0.0
var shockwave_timer := 0.0
var aim_dir := Vector2.DOWN
var elapsed := 0.0
var dead := false

const OUTLINE := Color("#29283B")
const STONE := Color("#5E7184")
const STONE_LIGHT := Color("#8CA3B5")
const STONE_DARK := Color("#3D4C5C")
const SNOW := Color("#E9F4FA")
const ICE_LIGHT := Color("#D9F6FF")
const CRYSTAL := Color("#65E8D6")
const CRYSTAL_RAGE := Color("#F37362")
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	health = max_health
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(40, 26)
	col.shape = shape
	col.position = Vector2(0, -13)
	add_child(col)

	boss_health_changed.emit(health, max_health)


func _player_available() -> bool:
	if not is_instance_valid(player) or bool(player.get("is_dead")):
		return false
	if bool(player.get_meta("on_title_screen", false)):
		return false
	if bool(player.get_meta("inside_building", false)) or bool(player.get_meta("inside_lab", false)) or bool(player.get_meta("inside_city", false)):
		return false
	return true


func return_to_arena() -> void:
	if global_position.distance_to(arena_center) > arena_radius:
		velocity = global_position.direction_to(arena_center) * move_speed * 1.5
		move_and_slide()


func _physics_process(delta: float) -> void:
	if dead:
		return

	elapsed += delta
	hurt_timer = maxf(0.0, hurt_timer - delta)
	stun_timer = maxf(0.0, stun_timer - delta)
	stun_lockout = maxf(0.0, stun_lockout - delta)
	shockwave_timer = maxf(0.0, shockwave_timer - delta)

	if get_tree().paused:
		velocity = Vector2.ZERO
		queue_redraw()
		return

	if stun_timer > 0.0:
		velocity = velocity.move_toward(Vector2.ZERO, 220.0 * delta)
		move_and_slide()
		queue_redraw()
		return

	if not _player_available():
		return_to_arena()
		queue_redraw()
		return

	var enraged := health <= max_health / 2
	var dist := global_position.distance_to(player.global_position)
	var dir := global_position.direction_to(player.global_position)

	if windup_timer > 0.0:
		windup_timer -= delta
		velocity = Vector2.ZERO
		if windup_timer <= 0.0:
			fire_rock_volley(enraged)
		queue_redraw()
		return

	if slam_timer > 0.0:
		slam_timer -= delta
		velocity = Vector2.ZERO
		if slam_timer <= 0.0:
			var radius := 86.0 if enraged else 70.0
			shockwave_timer = 0.45
			AudioFX.sfx(get_tree(), "golem_slam", 1.0, 0.05)
			if dist < radius:
				player.call("take_damage", damage, global_position)
			if is_instance_valid(player) and player.has_method("add_camera_shake"):
				player.call("add_camera_shake", 5.0, 0.25)
		queue_redraw()
		return

	action_timer -= delta
	if action_timer <= 0.0 and dist < 240.0:
		if dist > 78.0:
			aim_dir = dir
			windup_timer = 0.48 if enraged else 0.62
			action_timer = 2.1 if enraged else 2.9
			AudioFX.sfx(get_tree(), "gear_volley", 0.66, 0.05)
			queue_redraw()
			return
		else:
			slam_timer = 0.40 if enraged else 0.52
			action_timer = 1.8 if enraged else 2.4
			AudioFX.sfx(get_tree(), "boss_hit", 0.62, 0.04)
			queue_redraw()
			return

	if global_position.distance_to(arena_center) > arena_radius:
		return_to_arena()
	else:
		velocity = dir * (move_speed * (1.28 if enraged else 1.0))
		move_and_slide()

	if dist < 30.0:
		player.call("take_damage", 1, global_position)

	queue_redraw()


func fire_rock_volley(enraged: bool) -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	AudioFX.sfx(get_tree(), "golem_slam", 1.25, 0.06)
	var count := 5 if enraged else 3
	var spread := 0.24
	var start := -spread * float(count - 1) * 0.5
	var base := aim_dir.normalized()
	if base.length_squared() < 0.01:
		base = Vector2.DOWN
	for i in range(count):
		var rock := GolemRock.new()
		parent_node.add_child(rock)
		rock.global_position = global_position + Vector2(0, -26) + base * 16.0
		rock.direction = base.rotated(start + spread * float(i))
		rock.player = player
		rock.source = self
		rock.speed = 118.0 if enraged else 104.0


func take_damage(amount: int, attack_origin: Vector2 = Vector2.ZERO, knockback: float = -1.0) -> void:
	if dead or amount <= 0:
		return
	health = maxi(0, health - amount)
	hurt_timer = 0.15
	AudioFX.sfx(get_tree(), "boss_hit", 1.0, 0.06)
	damage_received.emit(global_position + Vector2(0, -52), amount)
	boss_health_changed.emit(health, max_health)
	if attack_origin != Vector2.ZERO:
		var force := 22.0 if knockback < 0.0 else minf(knockback * 0.25, 34.0)
		velocity = attack_origin.direction_to(global_position) * force
	if health <= 0:
		die()
	queue_redraw()


func apply_stun(duration: float) -> void:
	if dead or duration <= 0.0:
		return
	# Bosses resist chills and cannot be stun-locked.
	if stun_timer > 0.0 or stun_lockout > 0.0:
		return
	var applied := minf(duration * 0.4, 0.26)
	stun_timer = applied
	stun_lockout = applied + 2.4


func die() -> void:
	if dead:
		return
	dead = true
	defeated.emit(global_position)
	queue_free()


func _draw() -> void:
	var enraged := health <= max_health / 2
	var flash := hurt_timer > 0.0
	var body := Color.WHITE if flash else STONE
	var light := Color.WHITE if flash else STONE_LIGHT
	var dark := Color.WHITE if flash else STONE_DARK
	var core := CRYSTAL_RAGE if enraged else CRYSTAL

	# Shadow
	draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 27.0, Color(0.05, 0.07, 0.12, 0.34))
	draw_set_transform(Vector2.ZERO)

	# Legs
	draw_rect(Rect2(-20, -16, 15, 16), OUTLINE)
	draw_rect(Rect2(5, -16, 15, 16), OUTLINE)
	draw_rect(Rect2(-17, -13, 10, 11), body)
	draw_rect(Rect2(7, -13, 10, 11), body)
	draw_rect(Rect2(-17, -5, 10, 3), dark)
	draw_rect(Rect2(7, -5, 10, 3), dark)

	# Arms
	draw_rect(Rect2(-34, -42, 14, 26), OUTLINE)
	draw_rect(Rect2(20, -42, 14, 26), OUTLINE)
	draw_rect(Rect2(-31, -39, 9, 20), body)
	draw_rect(Rect2(22, -39, 9, 20), body)
	draw_rect(Rect2(-31, -23, 9, 4), dark)
	draw_rect(Rect2(22, -23, 9, 4), dark)

	# Torso
	draw_rect(Rect2(-24, -54, 48, 40), OUTLINE)
	draw_rect(Rect2(-21, -51, 42, 34), body)
	draw_rect(Rect2(-21, -51, 42, 5), dark)
	draw_rect(Rect2(-16, -45, 10, 7), light)
	draw_rect(Rect2(8, -38, 9, 6), dark)
	draw_rect(Rect2(-19, -24, 12, 5), dark)

	# Head
	draw_rect(Rect2(-16, -68, 32, 18), OUTLINE)
	draw_rect(Rect2(-13, -65, 26, 13), light)
	draw_rect(Rect2(-13, -65, 26, 4), SNOW)
	draw_rect(Rect2(-9, -59, 5, 4), OUTLINE)
	draw_rect(Rect2(4, -59, 5, 4), OUTLINE)
	if enraged:
		draw_rect(Rect2(-9, -59, 2, 2), CRYSTAL_RAGE)
		draw_rect(Rect2(4, -59, 2, 2), CRYSTAL_RAGE)

	# Snow cap on shoulders
	draw_rect(Rect2(-22, -56, 14, 4), SNOW)
	draw_rect(Rect2(8, -56, 14, 4), SNOW)

	# Crystal core (glows brighter when enraged)
	var pulse := 0.5 + 0.5 * sin(elapsed * (7.0 if enraged else 3.5))
	draw_circle(Vector2(0, -34), 15.0 + pulse * 2.0, Color(core.r, core.g, core.b, 0.16))
	draw_circle(Vector2(0, -34), 9.0, OUTLINE)
	draw_circle(Vector2(0, -34), 6.5, core)
	draw_circle(Vector2(-1.5, -36), 2.0, Color.WHITE)

	# Slam telegraph ring
	if slam_timer > 0.0:
		var radius := 86.0 if enraged else 70.0
		var pulse2 := 0.5 + 0.5 * sin(elapsed * 26.0)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(ICE_LIGHT.r, ICE_LIGHT.g, ICE_LIGHT.b, 0.45 + 0.35 * pulse2), 2.0)
		draw_arc(Vector2.ZERO, radius - 5.0, 0.0, TAU, 32, Color(CRYSTAL_RAGE.r, CRYSTAL_RAGE.g, CRYSTAL_RAGE.b, 0.25 + 0.25 * pulse2), 1.5)

	# Rock volley telegraph lines
	if windup_timer > 0.0:
		var count := 5 if enraged else 3
		var spread := 0.24
		var start := -spread * float(count - 1) * 0.5
		var base := aim_dir.normalized()
		if base.length_squared() < 0.01:
			base = Vector2.DOWN
		var line_alpha := 0.35 + 0.3 * sin(elapsed * 28.0)
		for i in range(count):
			var d := base.rotated(start + spread * float(i))
			draw_line(Vector2(0, -26) + d * 16.0, Vector2(0, -26) + d * 80.0, Color(SNOW.r, SNOW.g, SNOW.b, line_alpha), 1.5)

	# Shockwave ring after a slam
	if shockwave_timer > 0.0:
		var t := 1.0 - shockwave_timer / 0.45
		var ring_radius := lerpf(20.0, 86.0 if enraged else 70.0, t)
		draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, 28, Color(SNOW.r, SNOW.g, SNOW.b, 0.75 * (1.0 - t)), 3.0)

	if stun_timer > 0.0:
		for i in 3:
			var a := elapsed * 9.0 + i * TAU / 3.0
			var sp := Vector2(cos(a) * 16.0, -72.0 + sin(a) * 3.0)
			draw_rect(Rect2(sp - Vector2(2, 2), Vector2(4, 4)), Color("#FFE27A"))

	if health < max_health:
		draw_rect(Rect2(-22, -82, 44, 6), OUTLINE)
		var ratio := float(health) / float(max_health)
		draw_rect(Rect2(-21, -81, 42.0 * ratio, 4), Color("#F06E5E"))


class GolemRock:
	extends Node2D

	var direction := Vector2.RIGHT
	var speed := 108.0
	var lifetime := 2.4
	var player: CharacterBody2D
	var source: CharacterBody2D
	var spin := 0.0

	func _physics_process(delta: float) -> void:
		if get_tree().paused:
			return
		lifetime -= delta
		spin += delta * 7.0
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
		draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 6.0, Color(0.05, 0.07, 0.12, 0.25))
		draw_set_transform(Vector2.ZERO)
		draw_circle(Vector2.ZERO, 8.0, Color("#29283B"))
		draw_circle(Vector2.ZERO, 6.0, Color("#7A8FA1"))
		draw_circle(Vector2(-2, -2), 2.5, Color("#B9CCD9"))
		draw_arc(Vector2.ZERO, 4.5, spin, spin + 1.6, 6, Color("#E9F4FA"), 1.5)
