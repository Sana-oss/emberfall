class_name Player
extends CharacterBody2D
## Mosslight's hero. Platforming feel: acceleration, coyote time, jump buffer,
## variable jump height, stomp bounce, knockback + invulnerability frames.

signal health_changed(hp: int, max_hp: int)

@export var max_health: int = 3

const RUN_SPEED := 98.0
const ACCEL := 950.0
const FRICTION := 1250.0
const AIR_ACCEL := 700.0
const AIR_FRICTION := 260.0
const GRAVITY := 780.0
const MAX_FALL_SPEED := 330.0
const JUMP_VELOCITY := -292.0
const JUMP_CUT := 0.42
const COYOTE_TIME := 0.10
const JUMP_BUFFER := 0.12
const STOMP_BOUNCE := -215.0

var health: int = 3
var facing: int = 1
var dead: bool = false
var control_enabled: bool = true
var invuln_time: float = 0.0
var hurt_time: float = 0.0
var coyote: float = 0.0
var jump_buffer: float = 0.0
var was_on_floor: bool = true
var cut_lock: float = 0.0
var _flash_t: float = 0.0

@onready var sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	add_to_group("player")
	health = max_health
	health_changed.emit(health, max_health)


func _physics_process(delta: float) -> void:
	# --- invulnerability flicker ---
	if invuln_time > 0.0:
		invuln_time -= delta
		_flash_t += delta
		sprite.modulate.a = 0.35 if int(_flash_t * 18.0) % 2 == 0 else 1.0
	else:
		sprite.modulate.a = 1.0
	if hurt_time > 0.0:
		hurt_time -= delta
	if cut_lock > 0.0:
		cut_lock -= delta

	var on_floor := is_on_floor()

	if dead:
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
		move_and_slide()
		_update_anim(false)
		return

	# --- timers ---
	if on_floor:
		coyote = COYOTE_TIME
	else:
		coyote = maxf(0.0, coyote - delta)

	var can_act := control_enabled and hurt_time <= 0.0
	if control_enabled and Input.is_action_just_pressed("jump"):
		jump_buffer = JUMP_BUFFER
	else:
		jump_buffer = maxf(0.0, jump_buffer - delta)

	# Variable jump height: releasing early clips the upward velocity.
	if can_act and Input.is_action_just_released("jump") and cut_lock <= 0.0 and velocity.y < -90.0:
		velocity.y *= JUMP_CUT

	# --- horizontal movement ---
	var dir := 0.0
	if can_act:
		dir = Input.get_axis("move_left", "move_right")
		if absf(dir) > 0.2:
			facing = 1 if dir > 0.0 else -1

	if dir != 0.0:
		velocity.x = move_toward(velocity.x, dir * RUN_SPEED, (ACCEL if on_floor else AIR_ACCEL) * delta)
	else:
		var fr := FRICTION if (on_floor and hurt_time <= 0.0) else AIR_FRICTION
		velocity.x = move_toward(velocity.x, 0.0, fr * delta)

	# --- jump ---
	if can_act and jump_buffer > 0.0 and coyote > 0.0:
		velocity.y = JUMP_VELOCITY
		jump_buffer = 0.0
		coyote = 0.0
		cut_lock = 0.05
		_sfx("jump")
		_dust(4, Vector2(0, 12))

	# --- gravity ---
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)

	move_and_slide()

	# --- landing feedback ---
	var now_floor := is_on_floor()
	if now_floor and not was_on_floor:
		_sfx("land", 0.12, -4.0)
		_dust(5, Vector2(0, 12))
	was_on_floor = now_floor

	_update_anim(now_floor)


func _update_anim(on_floor: bool) -> void:
	if sprite == null:
		return
	var anim := "idle"
	if dead:
		anim = "jump"
	elif not on_floor:
		anim = "jump" if velocity.y < 0.0 else "fall"
	elif absf(velocity.x) > 12.0:
		anim = "run"
	var looping := anim == "idle" or anim == "run"
	if sprite.animation != anim or (looping and not sprite.is_playing()):
		sprite.play(anim)
	if anim == "run":
		sprite.speed_scale = clampf(absf(velocity.x) / RUN_SPEED, 0.6, 1.15)
	else:
		sprite.speed_scale = 1.0
	sprite.flip_h = facing < 0


# ------------------------------------------------------------------ damage API
func hurt(from_pos: Vector2, amount: int = 1) -> void:
	if dead or invuln_time > 0.0 or not control_enabled:
		return
	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	_sfx("hurt")
	var g := _game()
	if g != null:
		if g.has_method("shake"):
			g.shake(0.22, 3.0)
		if g.has_method("spawn_burst"):
			g.spawn_burst(global_position, 8, Color(1.0, 0.5, 0.55))
	if health <= 0:
		_die(from_pos)
		return
	invuln_time = 1.2
	_flash_t = 0.0
	var push := signf(global_position.x - from_pos.x)
	if is_zero_approx(push):
		push = -float(facing)
	velocity = Vector2(push * 135.0, -165.0)
	hurt_time = 0.22
	jump_buffer = 0.0
	cut_lock = 0.2


func kill_fall() -> void:
	if dead or not control_enabled:
		return
	health = 0
	health_changed.emit(health, max_health)
	dead = true
	jump_buffer = 0.0
	hurt_time = 0.0
	invuln_time = 0.0
	_sfx("hurt")
	var g := _game()
	if g != null and g.has_method("on_player_died"):
		g.on_player_died()


func _die(from_pos: Vector2) -> void:
	dead = true
	jump_buffer = 0.0
	hurt_time = 0.0
	invuln_time = 0.0
	var push := signf(global_position.x - from_pos.x)
	if is_zero_approx(push):
		push = 0.0
	velocity = Vector2(push * 70.0, -190.0)
	cut_lock = 0.3
	var g := _game()
	if g != null and g.has_method("on_player_died"):
		g.on_player_died()


func revive(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	dead = false
	health = max_health
	health_changed.emit(health, max_health)
	invuln_time = 1.0
	_flash_t = 0.0
	hurt_time = 0.0
	coyote = 0.0
	jump_buffer = 0.0
	cut_lock = 0.0
	was_on_floor = true
	facing = 1
	control_enabled = true
	sprite.modulate.a = 1.0
	sprite.play("idle")


func bounce() -> void:
	velocity.y = STOMP_BOUNCE
	hurt_time = 0.0
	coyote = 0.0
	jump_buffer = 0.0
	cut_lock = 0.12


func celebrate_hop() -> void:
	velocity.y = -190.0
	cut_lock = 0.5


# ------------------------------------------------------------------ helpers
func _game() -> Node:
	return get_tree().get_first_node_in_group("game")


func _sfx(sfx_name: String, jitter: float = 0.05, volume_db: float = 0.0) -> void:
	var g := _game()
	if g != null and g.has_method("play_sfx"):
		g.play_sfx(sfx_name, jitter, volume_db)


func _dust(count: int, offset: Vector2) -> void:
	var g := _game()
	if g != null and g.has_method("spawn_dust"):
		g.spawn_dust(global_position + offset, count, -float(facing))
