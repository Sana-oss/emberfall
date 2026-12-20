extends CharacterBody2D

signal defeated(death_position: Vector2, xp_reward: int, loot_type: String, enemy_type: int)
signal damage_received(hit_position: Vector2, damage_amount: int)

enum SlimeType {
	MOSS,
	FROST,
	TOXIC
}

@export var player: CharacterBody2D
@export var slime_type: SlimeType = SlimeType.MOSS

var max_health := 4
var health := 4
var damage := 1
var move_speed := 34.0
var xp_reward := 15
var loot_type := "Slime Gel"

var home_position := Vector2.ZERO
var hurt_timer := 0.0
var attack_cooldown := 0.0
var hop_time := 0.0
var patrol_timer := 0.0
var patrol_dir := Vector2.ZERO
var dead := false

const OUTLINE := Color("#29283B")
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")

var hop_sfx_timer := 0.0


func _ready() -> void:
	add_to_group("enemies")
	home_position = global_position
	collision_layer = 2
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	configure_stats()

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 8.0
	col.shape = shape
	col.position = Vector2(0, -5)
	add_child(col)

	hop_time = randf() * TAU


func configure_stats() -> void:
	match slime_type:
		SlimeType.MOSS:
			max_health = 3
			damage = 1
			move_speed = 32.0
			xp_reward = 15
			loot_type = "Slime Gel"
		SlimeType.FROST:
			max_health = 5
			damage = 1
			move_speed = 42.0
			xp_reward = 28
			loot_type = "Energy Crystal"
		SlimeType.TOXIC:
			max_health = 6
			damage = 2
			move_speed = 38.0
			xp_reward = 35
			loot_type = "Toxic Gel"
	health = max_health


func _physics_process(delta: float) -> void:
	if dead:
		return

	hop_time += delta * 5.2
	hurt_timer = maxf(0.0, hurt_timer - delta)
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	hop_sfx_timer = maxf(0.0, hop_sfx_timer - delta)

	if get_tree().paused:
		velocity = Vector2.ZERO
		queue_redraw()
		return

	if hurt_timer > 0.0:
		velocity = velocity.move_toward(Vector2.ZERO, 220.0 * delta)
		move_and_slide()
		queue_redraw()
		return

	var chasing := false
	if is_instance_valid(player) and not bool(player.get("is_dead")):
		if not bool(player.get_meta("inside_building", false)) and not bool(player.get_meta("inside_lab", false)) and not bool(player.get_meta("inside_city", false)):
			var dist := global_position.distance_to(player.global_position)
			if dist < 135.0:
				chasing = true
				var dir := global_position.direction_to(player.global_position)
				var pulse := 0.65 + 0.55 * absf(sin(hop_time))
				velocity = dir * move_speed * pulse

				if dist < 20.0 and attack_cooldown <= 0.0:
					player.call("take_damage", damage, global_position)
					attack_cooldown = 0.9

	if not chasing:
		patrol_timer -= delta
		if patrol_timer <= 0.0:
			patrol_timer = randf_range(1.2, 2.8)
			if global_position.distance_to(home_position) > 64.0:
				patrol_dir = global_position.direction_to(home_position)
			elif randf() < 0.45:
				patrol_dir = Vector2.ZERO
			else:
				var a := randf() * TAU
				patrol_dir = Vector2(cos(a), sin(a))
		velocity = patrol_dir * move_speed * 0.45

	if velocity.length() > 8.0 and hop_sfx_timer <= 0.0:
		if is_instance_valid(player) and global_position.distance_to(player.global_position) < 220.0:
			AudioFX.sfx(get_tree(), "slime_hop", 1.0, 0.14)
			hop_sfx_timer = randf_range(0.9, 1.5)

	move_and_slide()
	queue_redraw()


func take_damage(amount: int, attack_origin: Vector2 = Vector2.ZERO) -> void:
	if dead or amount <= 0:
		return

	health = maxi(0, health - amount)
	hurt_timer = 0.22
	damage_received.emit(global_position + Vector2(0, -18), amount)

	if attack_origin != Vector2.ZERO:
		velocity = attack_origin.direction_to(global_position) * 125.0

	if health <= 0:
		die()
	queue_redraw()


func die() -> void:
	if dead:
		return
	dead = true
	defeated.emit(global_position, xp_reward, loot_type, int(slime_type))
	queue_free()


func get_colors() -> Array[Color]:
	match slime_type:
		SlimeType.FROST:
			return [Color("#4E9EC2"), Color("#86D5ED"), Color("#2E6385")]
		SlimeType.TOXIC:
			return [Color("#9E5EC7"), Color("#D094F0"), Color("#633687")]
		_:
			return [Color("#68AD52"), Color("#A5DB76"), Color("#3F7338")]


func _draw() -> void:
	var colors := get_colors()
	var body := Color.WHITE if hurt_timer > 0.0 else colors[0]
	var light := Color.WHITE if hurt_timer > 0.0 else colors[1]
	var shade := Color.WHITE if hurt_timer > 0.0 else colors[2]

	var stretch := 1.0 + sin(hop_time) * 0.1
	var squash := 1.0 - sin(hop_time) * 0.08
	var hop_y := -absf(sin(hop_time)) * 3.0 if velocity.length() > 8.0 else 0.0

	# Shadow
	draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, 10.0, Color(0.05, 0.06, 0.1, 0.32))
	draw_set_transform(Vector2(0, hop_y), 0.0, Vector2(squash, stretch))

	# Body
	draw_rect(Rect2(-10, -12, 20, 11), OUTLINE)
	draw_rect(Rect2(-8, -14, 16, 13), OUTLINE)
	draw_rect(Rect2(-6, -15, 12, 4), OUTLINE)

	draw_rect(Rect2(-9, -11, 18, 9), body)
	draw_rect(Rect2(-7, -13, 14, 11), body)
	draw_rect(Rect2(-8, -5, 16, 3), shade)

	# Glossy highlights
	draw_rect(Rect2(-6, -12, 4, 3), light)
	draw_rect(Rect2(-4, -13, 2, 2), Color.WHITE)

	# Eyes
	draw_rect(Rect2(-5, -8, 2, 3), OUTLINE)
	draw_rect(Rect2(3, -8, 2, 3), OUTLINE)
	draw_rect(Rect2(-5, -8, 1, 1), Color.WHITE)
	draw_rect(Rect2(3, -8, 1, 1), Color.WHITE)

	draw_set_transform(Vector2.ZERO)

	if health < max_health:
		draw_rect(Rect2(-10, -22, 20, 4), OUTLINE)
		var ratio := float(health) / float(max_health)
		draw_rect(Rect2(-9, -21, 18.0 * ratio, 2), Color("#F06E5E"))

