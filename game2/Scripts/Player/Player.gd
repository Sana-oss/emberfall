extends CharacterBody2D
class_name RPGPlayer

signal health_changed(current: int, maximum: int)
signal attack_requested(direction: Vector2)
signal died
signal respawned

const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")

@export var max_health := 6
@export var walk_speed := 92.0
@export var run_speed := 142.0
@export var dodge_speed := 215.0

var health := 6
var facing_direction := Vector2.DOWN

var attack_timer := 0.0
var dodge_timer := 0.0
var dodge_cooldown := 0.0
var invulnerable_timer := 0.0
var hurt_flash_timer := 0.0
var dodge_direction := Vector2.DOWN

var is_dead := false
var input_locked := false

var shake_timer := 0.0
var shake_duration := 0.0
var shake_strength := 0.0

var sprite: AnimatedSprite2D


func _ready() -> void:
	add_to_group("player")
	health = max_health
	collision_layer = 1
	collision_mask = 1
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	y_sort_enabled = true

	sprite = get_node_or_null("AnimatedSprite2D")
	if sprite != null:
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		play_anim("idle", facing_direction)

	health_changed.emit(health, max_health)


func get_companion_system() -> Node:
	return get_meta("companion_system", null)


func playing_as_luma() -> bool:
	return bool(get_meta("playing_luma", false))


func has_energy_shield() -> bool:
	return bool(get_meta("energy_shield", false))


func set_input_locked(locked: bool) -> void:
	input_locked = locked
	if locked:
		velocity = Vector2.ZERO


func add_camera_shake(strength: float, duration: float) -> void:
	if strength <= 0.0 or duration <= 0.0:
		return
	if strength >= shake_strength * (shake_timer / maxf(shake_duration, 0.001)) or shake_timer <= 0.0:
		shake_strength = strength
		shake_duration = duration
		shake_timer = duration


func _update_camera_shake(delta: float) -> void:
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	if shake_timer > 0.0:
		shake_timer = maxf(0.0, shake_timer - delta)
		var falloff := shake_timer / maxf(shake_duration, 0.001)
		var amount := shake_strength * falloff
		cam.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * amount
	else:
		cam.offset = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if not event.pressed or event.echo:
		return
	if event.keycode != KEY_SPACE:
		return
	if is_dead or input_locked or get_tree().paused:
		return
	if bool(get_meta("on_title_screen", false)) or bool(get_meta("inventory_open", false)):
		return
	attack()
	get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	attack_timer = maxf(0.0, attack_timer - delta)
	dodge_timer = maxf(0.0, dodge_timer - delta)
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	invulnerable_timer = maxf(0.0, invulnerable_timer - delta)
	hurt_flash_timer = maxf(0.0, hurt_flash_timer - delta)
	_update_camera_shake(delta)

	if sprite != null:
		if hurt_flash_timer > 0.0:
			sprite.modulate = Color(1.0, 0.55, 0.55, 1.0)
		elif invulnerable_timer > 0.0 and int(invulnerable_timer * 18.0) % 2 == 0:
			sprite.modulate = Color(1.0, 1.0, 1.0, 0.55)
		else:
			sprite.modulate = Color.WHITE

	if is_dead or input_locked or get_tree().paused:
		velocity = Vector2.ZERO
		queue_redraw()
		return

	if bool(get_meta("inventory_open", false)):
		velocity = Vector2.ZERO
		update_animation(false)
		queue_redraw()
		return

	var move_input := read_movement_input()

	if dodge_timer > 0.0:
		velocity = dodge_direction * dodge_speed
		move_and_slide()
		queue_redraw()
		return

	if move_input.length_squared() > 0.001:
		facing_direction = move_input.normalized()

	var speed := walk_speed
	if Input.is_physical_key_pressed(KEY_SHIFT):
		speed = run_speed

	if attack_timer > 0.14:
		speed *= 0.45

	velocity = move_input * speed
	move_and_slide()

	update_animation(move_input.length_squared() > 0.01)

	if Input.is_physical_key_pressed(KEY_SPACE):
		attack()

	if Input.is_physical_key_pressed(KEY_Q):
		try_start_dodge(move_input)

	queue_redraw()


func read_movement_input() -> Vector2:
	var vec := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		vec.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		vec.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		vec.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		vec.y += 1.0
	if vec.length_squared() > 1.0:
		vec = vec.normalized()
	return vec


func try_start_dodge(move_input: Vector2) -> void:
	if is_dead:
		return
	if dodge_timer > 0.0 or dodge_cooldown > 0.0 or attack_timer > 0.0:
		return

	if playing_as_luma():
		return

	var companion := get_companion_system()
	if companion != null:
		if not bool(companion.call("try_dodge")):
			return

	if move_input.length_squared() > 0.01:
		dodge_direction = move_input.normalized()
	else:
		dodge_direction = facing_direction.normalized()

	dodge_timer = 0.22
	dodge_cooldown = 0.48
	invulnerable_timer = maxf(invulnerable_timer, 0.28)
	AudioFX.sfx(get_tree(), "dodge")


func attack() -> void:
	if is_dead or input_locked:
		return
	if bool(get_meta("on_title_screen", false)):
		return

	if attack_timer > 0.0:
		return

	if dodge_timer > 0.0:
		return

	var companion := get_companion_system()

	if playing_as_luma():
		if companion == null:
			return

		var fired: bool = bool(companion.call(
			"try_energy_pulse",
			facing_direction
		))

		if fired:
			attack_timer = 0.30

		return

	attack_timer = 0.30

	AudioFX.sfx(get_tree(), "swing", 1.0, 0.08)
	attack_requested.emit(facing_direction)

	queue_redraw()


func take_damage(amount: int, from_position: Vector2 = Vector2.ZERO) -> void:
	if is_dead or amount <= 0:
		return

	if has_energy_shield():
		return

	if invulnerable_timer > 0.0:
		return

	health = maxi(0, health - amount)
	invulnerable_timer = 0.75
	hurt_flash_timer = 0.18

	if from_position != Vector2.ZERO:
		var push := from_position.direction_to(global_position)
		velocity = push * 130.0
		move_and_slide()

	health_changed.emit(health, max_health)
	AudioFX.sfx(get_tree(), "hurt")

	if health <= 0:
		is_dead = true
		velocity = Vector2.ZERO
		AudioFX.sfx(get_tree(), "death")
		died.emit()


func heal(amount: int) -> void:
	if amount <= 0:
		return
	health = mini(max_health, health + amount)
	health_changed.emit(health, max_health)
	AudioFX.sfx(get_tree(), "heal")


func respawn(target_pos: Vector2) -> void:
	is_dead = false
	health = max_health
	global_position = target_pos
	velocity = Vector2.ZERO
	invulnerable_timer = 1.2
	attack_timer = 0.0
	dodge_timer = 0.0
	health_changed.emit(health, max_health)
	respawned.emit()


func update_animation(moving: bool) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	play_anim("walk" if moving else "idle", facing_direction)


func play_anim(prefix: String, dir: Vector2) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	var dir_name := "down"
	if absf(dir.x) > absf(dir.y):
		dir_name = "right" if dir.x > 0.0 else "left"
	elif dir.y < 0.0:
		dir_name = "up"
	var anim_name := StringName(prefix + "_" + dir_name)
	if sprite.sprite_frames.has_animation(anim_name):
		if sprite.animation != anim_name or not sprite.is_playing():
			sprite.play(anim_name)


func _draw() -> void:
	if playing_as_luma():
		return

	# Subtle dodge dust ring
	if dodge_timer > 0.0:
		draw_circle(
			Vector2(0, -4),
			10.0,
			Color(0.92, 0.85, 0.72, 0.25)
		)

	# Kai's wrench swing arc during melee attack
	if attack_timer > 0.08:
		var t := clampf((0.30 - attack_timer) / 0.22, 0.0, 1.0)
		var base_angle := facing_direction.angle()
		var swing_angle := base_angle + lerpf(-1.35, 1.35, t)
		var center := Vector2(0, -10)

		draw_arc(
			center,
			27.0,
			base_angle - 1.3,
			swing_angle,
			16,
			Color(1.0, 0.86, 0.56, (1.0 - t * 0.7) * 0.85),
			3.0
		)

		var tip := center + Vector2(cos(swing_angle), sin(swing_angle)) * 28.0
		draw_line(center, tip, Color("#C6CDD4"), 3.0)
		draw_line(center, center + Vector2(cos(swing_angle), sin(swing_angle)) * 11.0, Color("#B9643D"), 3.0)
		draw_circle(tip, 4.0, Color("#29283B"))
		draw_circle(tip, 2.5, Color("#DCE2E8"))

