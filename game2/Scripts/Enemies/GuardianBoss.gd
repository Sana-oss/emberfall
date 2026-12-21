extends CharacterBody2D

signal defeated(death_position: Vector2)
signal damage_received(hit_position: Vector2, damage_amount: int)
signal boss_health_changed(current: int, maximum: int)

@export var player: CharacterBody2D
@export var arena_center := Vector2(808, 1050)
@export var arena_radius := 210.0

var max_health := 24
var health := 24
var damage := 2
var move_speed := 46.0

var hurt_timer := 0.0
var stun_timer := 0.0
var stun_lockout := 0.0
var action_timer := 1.8
var windup_timer := 0.0
var charge_timer := 0.0
var charge_dir := Vector2.DOWN
var shockwave_timer := 0.0
var elapsed := 0.0
var dead := false

const OUTLINE := Color("#29283B")
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")
const STEEL := Color("#466479")
const LIGHT_STEEL := Color("#7F98A3")
const COPPER := Color("#C97542")
const CORE_NORMAL := Color("#F7B354")
const CORE_RAGE := Color("#F35E52")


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
	shockwave_timer = maxf(0.0, shockwave_timer - delta)

	if get_tree().paused:
		velocity = Vector2.ZERO
		queue_redraw()
		return

	if stun_timer > 0.0:
		velocity = velocity.move_toward(Vector2.ZERO, 240.0 * delta)
		move_and_slide()
		queue_redraw()
		return

	if not is_instance_valid(player) or bool(player.get("is_dead")):
		return_to_arena()
		queue_redraw()
		return

	if bool(player.get_meta("inside_building", false)) or bool(player.get_meta("inside_lab", false)) or bool(player.get_meta("inside_city", false)):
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
			charge_timer = 0.5
			AudioFX.sfx(get_tree(), "gear_volley", 0.9, 0.05)
		queue_redraw()
		return

	if charge_timer > 0.0:
		charge_timer -= delta
		velocity = charge_dir * (165.0 if enraged else 135.0)
		move_and_slide()
		if dist < 34.0:
			player.call("take_damage", 1, global_position)
		queue_redraw()
		return

	action_timer -= delta
	if action_timer <= 0.0 and dist < 240.0:
		if dist > 65.0:
			# Telegraph the charge: stop, flash, and show a growing arrow.
			charge_dir = dir
			windup_timer = 0.52 if enraged else 0.66
			action_timer = 2.2 if enraged else 3.0
			AudioFX.sfx(get_tree(), "boss_hit", 0.7, 0.04)
		else:
			shockwave_timer = 0.45
			AudioFX.sfx(get_tree(), "pulse_explode", 0.82, 0.05)
			if dist < 68.0:
				player.call("take_damage", damage, global_position)
			action_timer = 1.9 if enraged else 2.6

	if global_position.distance_to(arena_center) > arena_radius:
		return_to_arena()
	else:
		velocity = dir * (move_speed * (1.28 if enraged else 1.0))
		move_and_slide()

	if dist < 28.0:
		player.call("take_damage", 1, global_position)

	queue_redraw()


func take_damage(amount: int, attack_origin: Vector2 = Vector2.ZERO, knockback: float = -1.0) -> void:
	if dead or amount <= 0:
		return

	health = maxi(0, health - amount)
	hurt_timer = 0.16
	AudioFX.sfx(get_tree(), "boss_hit", 1.0, 0.06)
	damage_received.emit(global_position + Vector2(0, -56), amount)
	boss_health_changed.emit(health, max_health)

	if attack_origin != Vector2.ZERO:
		var force := 45.0 if knockback < 0.0 else knockback * 0.45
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
	var bob := sin(elapsed * (6.0 if enraged else 3.2)) * 2.0
	var body_col := Color.WHITE if hurt_timer > 0.0 else STEEL
	var core_col := CORE_RAGE if enraged else CORE_NORMAL
	if windup_timer > 0.0 and int(elapsed * 20.0) % 2 == 0:
		core_col = Color("#FFF1CF")

	# Shockwave ring
	if shockwave_timer > 0.0:
		var t := 1.0 - shockwave_timer / 0.45
		draw_arc(Vector2(0, -8), 16.0 + t * 56.0, 0.0, TAU, 32, Color(core_col.r, core_col.g, core_col.b, 1.0 - t), 3.0)

	# Shadow
	draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 28.0, Color(0.04, 0.05, 0.09, 0.42))
	draw_set_transform(Vector2(0, bob))

	# Legs
	var step := sin(elapsed * 7.0) * 3.0 if velocity.length() > 10.0 else 0.0
	draw_rect(Rect2(-18, -16 + step, 12, 16), OUTLINE)
	draw_rect(Rect2(6, -16 - step, 12, 16), OUTLINE)
	draw_rect(Rect2(-16, -14 + step, 8, 12), COPPER)
	draw_rect(Rect2(8, -14 - step, 8, 12), COPPER)

	# Main armored chassis
	draw_rect(Rect2(-24, -52, 48, 38), OUTLINE)
	draw_rect(Rect2(-21, -49, 42, 32), body_col)
	draw_rect(Rect2(-21, -49, 42, 6), LIGHT_STEEL)
	draw_rect(Rect2(-21, -24, 42, 7), Color("#304352"))

	# Shoulder plates
	draw_rect(Rect2(-31, -48, 9, 24), OUTLINE)
	draw_rect(Rect2(22, -48, 9, 24), OUTLINE)
	draw_rect(Rect2(-29, -46, 5, 20), COPPER)
	draw_rect(Rect2(24, -46, 5, 20), COPPER)

	# Smokestacks
	for sx in [-15, 7]:
		draw_rect(Rect2(sx, -62, 8, 12), OUTLINE)
		draw_rect(Rect2(sx + 2, -60, 4, 9), LIGHT_STEEL)

	# Unstable reactor core
	draw_circle(Vector2(0, -34), 11.0, OUTLINE)
	draw_circle(Vector2(0, -34), 8.0, core_col)
	draw_circle(Vector2(0, -34), 4.0, Color.WHITE)
	draw_circle(Vector2(0, -34), 18.0 + sin(elapsed * 8.0) * 3.0, Color(core_col.r, core_col.g, core_col.b, 0.2))

	# Glowing visor eyes
	draw_rect(Rect2(-14, -45, 28, 6), OUTLINE)
	draw_rect(Rect2(-11, -44, 8, 4), core_col)
	draw_rect(Rect2(3, -44, 8, 4), core_col)

	draw_set_transform(Vector2.ZERO)

	# Charge telegraph arrow (pulsing during windup, steady while charging)
	if windup_timer > 0.0:
		var pulse := 0.55 + 0.35 * absf(sin(elapsed * 24.0))
		var reach := 62.0 * (1.0 - clampf(windup_timer / 0.7, 0.0, 1.0) * 0.35)
		draw_line(Vector2(0, -24), Vector2(0, -24) + charge_dir * reach, Color(1.0, 0.35, 0.25, pulse), 3.0)
		draw_line(Vector2(0, -24), Vector2(0, -24) + charge_dir * reach * 0.55, Color(1.0, 0.82, 0.45, pulse), 2.0)
		draw_circle(Vector2(0, -24) + charge_dir * reach, 4.0, Color(1.0, 0.35, 0.25, pulse))
	elif charge_timer > 0.0:
		draw_line(Vector2(0, -24), Vector2(0, -24) + charge_dir * 42.0, Color(1.0, 0.35, 0.25, 0.65), 2.0)

