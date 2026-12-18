class_name Game
extends Node2D
## Mosslight level director: parses the ASCII level, builds tiles + entities,
## runs checkpoints / respawns / gems / win state, drives camera, audio and FX.

enum State { PLAYING, DYING, WON }

const LEVEL_PATH := "res://levels/level1.txt"
const TILE := 16
const KILL_MARGIN := 28.0
const RESPAWN_DELAY := 0.9
const CAMERA_Y := 135.0
const CAMERA_LOOKAHEAD := 14.0

const PLAYER_SCENE_PATH := "res://scenes/player.tscn"
const ENEMY_SCENE_PATH := "res://scenes/enemy.tscn"
const GEM_SCENE_PATH := "res://scenes/gem.tscn"
const GOAL_SCENE_PATH := "res://scenes/goal.tscn"
const CHECKPOINT_SCENE_PATH := "res://scenes/checkpoint.tscn"
const SPIKE_SCENE_PATH := "res://scenes/spike.tscn"

const DUST_TEX := preload("res://assets/sprites/dust.png")
const SPARK_TEX := preload("res://assets/sprites/spark.png")
const SFX := {
	"jump": preload("res://assets/sfx/jump.wav"),
	"land": preload("res://assets/sfx/land.wav"),
	"gem": preload("res://assets/sfx/gem.wav"),
	"stomp": preload("res://assets/sfx/stomp.wav"),
	"hurt": preload("res://assets/sfx/hurt.wav"),
	"checkpoint": preload("res://assets/sfx/checkpoint.wav"),
	"win": preload("res://assets/sfx/win.wav"),
}

@onready var ground: TileMapLayer = $Ground
@onready var deco: TileMapLayer = $Deco
@onready var entities: Node2D = $Entities
@onready var fx_layer: Node2D = $FX
@onready var camera: Camera2D = $Camera
@onready var hud: Hud = $HUDLayer/HUD
@onready var music: AudioStreamPlayer = $Music

var state: State = State.PLAYING
var player: Player = null
var respawn_pos: Vector2 = Vector2.ZERO
var gems: int = 0
var gem_total: int = 0
var deaths: int = 0
var elapsed: float = 0.0
var level_w: int = 0
var level_h: int = 0
var respawn_timer: float = 0.0
var shake_time: float = 0.0
var shake_duration: float = 0.0
var shake_strength: float = 0.0

var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_next: int = 0


func _ready() -> void:
	add_to_group("game")
	_setup_audio()
	_load_level()
	hud.setup(gem_total, player.health if player != null else 3, player.max_health if player != null else 3)
	hud.set_gems(gems, gem_total)
	hud.toast("FIND THE MOSSFLAG", 1.8)


func _exit_tree() -> void:
	if music != null:
		music.stop()
	for p in _sfx_players:
		if is_instance_valid(p):
			p.stop()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("restart"):
		_restart()
		return
	if state == State.PLAYING:
		elapsed += delta
	elif state == State.DYING:
		respawn_timer -= delta
		if respawn_timer <= 0.0:
			_respawn()
	if shake_time > 0.0:
		shake_time = maxf(0.0, shake_time - delta)
		var k := clampf(shake_time / maxf(shake_duration, 0.001), 0.0, 1.0)
		camera.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake_strength * k
	elif camera.offset != Vector2.ZERO:
		camera.offset = Vector2.ZERO


func _physics_process(_delta: float) -> void:
	if player == null:
		return
	if state == State.PLAYING and player.global_position.y > level_h * TILE + KILL_MARGIN:
		player.kill_fall()
	if state != State.WON:
		camera.global_position = Vector2(player.global_position.x + player.facing * CAMERA_LOOKAHEAD, CAMERA_Y)


# ------------------------------------------------------------------ level
func _load_level() -> void:
	var text := FileAccess.get_file_as_string(LEVEL_PATH)
	if text.is_empty():
		push_error("Could not read level: %s" % LEVEL_PATH)
		return
	var raw := text.replace("\r", "").split("\n")
	var rows: Array[String] = []
	for line in raw:
		if not line.strip_edges().is_empty():
			rows.append(line)
	level_h = rows.size()
	level_w = 0
	for r in rows:
		level_w = maxi(level_w, r.length())
	if level_h == 0 or level_w == 0:
		push_error("Level is empty: %s" % LEVEL_PATH)
		return

	ground.clear()
	deco.clear()
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = level_w * TILE
	camera.limit_bottom = level_h * TILE

	var start_pos := Vector2(40.0, 200.0)
	var has_start := false
	for y in level_h:
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			var cell := Vector2i(x, y)
			match ch:
				"#":
					var tid := 2
					if not _is_solid(rows, x, y - 1):
						tid = 1 if ((x * 13 + y * 7) % 6 == 0 and x > 4) else 0
					ground.set_cell(cell, 0, Vector2i(tid, 0))
				"S":
					var sid := 3 if not _is_solid(rows, x, y - 1) else 4
					ground.set_cell(cell, 0, Vector2i(sid, 0))
				"B":
					deco.set_cell(cell, 0, Vector2i(6, 0))
				"^":
					deco.set_cell(cell, 0, Vector2i(5, 0))
					_spawn_spike(cell)
				"o":
					_spawn_gem(cell)
				"e":
					_spawn_enemy(cell)
				"c":
					_spawn_checkpoint(cell)
				"G":
					_spawn_goal(cell)
				"P":
					start_pos = Vector2(cell.x * TILE + TILE * 0.5, (cell.y + 1) * TILE - 12.0)
					has_start = true
	if not has_start:
		push_warning("Level has no 'P' marker; using fallback spawn.")
	_spawn_player(start_pos)


func _cell_char(rows: Array[String], x: int, y: int) -> String:
	if y < 0 or y >= rows.size():
		return "."
	if x < 0 or x >= rows[y].length():
		return "."
	return rows[y][x]


func _is_solid(rows: Array[String], x: int, y: int) -> bool:
	var ch := _cell_char(rows, x, y)
	return ch == "#" or ch == "S"


func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE + TILE * 0.5, cell.y * TILE + TILE * 0.5)


func _cell_bottom(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE + TILE * 0.5, (cell.y + 1) * TILE)


# ------------------------------------------------------------------ spawning
func _spawn_player(pos: Vector2) -> void:
	var scene: PackedScene = load(PLAYER_SCENE_PATH)
	player = scene.instantiate()
	player.health_changed.connect(_on_health_changed)
	entities.add_child(player)
	player.global_position = pos
	respawn_pos = pos
	camera.global_position = Vector2(pos.x + CAMERA_LOOKAHEAD, CAMERA_Y)
	camera.reset_smoothing()


func _spawn_enemy(cell: Vector2i) -> void:
	var scene: PackedScene = load(ENEMY_SCENE_PATH)
	var e: Enemy = scene.instantiate()
	e.position = _cell_center(cell)
	e.defeated.connect(_on_enemy_defeated)
	entities.add_child(e)


func _spawn_gem(cell: Vector2i) -> void:
	var scene: PackedScene = load(GEM_SCENE_PATH)
	var g: GemPickup = scene.instantiate()
	g.position = _cell_center(cell)
	g.picked.connect(_on_gem_picked)
	entities.add_child(g)
	gem_total += 1


func _spawn_checkpoint(cell: Vector2i) -> void:
	var scene: PackedScene = load(CHECKPOINT_SCENE_PATH)
	var c: Checkpoint = scene.instantiate()
	c.position = _cell_bottom(cell)
	c.activated.connect(_on_checkpoint_activated)
	entities.add_child(c)


func _spawn_goal(cell: Vector2i) -> void:
	var scene: PackedScene = load(GOAL_SCENE_PATH)
	var g: GoalFlag = scene.instantiate()
	g.position = _cell_bottom(cell)
	g.reached.connect(_on_goal_reached)
	entities.add_child(g)


func _spawn_spike(cell: Vector2i) -> void:
	var scene: PackedScene = load(SPIKE_SCENE_PATH)
	var s: SpikeHazard = scene.instantiate()
	s.position = _cell_center(cell)
	entities.add_child(s)


# ------------------------------------------------------------------ events
func _on_gem_picked(pos: Vector2) -> void:
	gems += 1
	hud.set_gems(gems, gem_total)
	play_sfx("gem", 0.04)
	spawn_sparks(pos, 6, Color(1.0, 0.9, 0.55), 75.0)


func _on_enemy_defeated(pos: Vector2) -> void:
	spawn_sparks(pos + Vector2(0, -4), 10, Color(0.95, 0.85, 0.55), 85.0)
	shake(0.1, 1.5)


func _on_checkpoint_activated(cp: Checkpoint) -> void:
	respawn_pos = cp.global_position + Vector2(0.0, -12.0)
	play_sfx("checkpoint", 0.0)
	hud.toast("CHECKPOINT", 1.4)
	spawn_sparks(cp.global_position + Vector2(6, -28), 10, Color(1.0, 0.9, 0.5), 65.0)


func _on_health_changed(hp: int, max_hp: int) -> void:
	if hud != null:
		hud.set_health(hp, max_hp)


func _on_goal_reached() -> void:
	if state == State.WON:
		return
	state = State.WON
	if player != null:
		player.control_enabled = false
		player.celebrate_hop()
	play_sfx("win", 0.0)
	hud.show_win(gems, gem_total, elapsed)
	shake(0.2, 2.0)
	if player != null:
		var base := player.global_position + Vector2(0, -16)
		spawn_burst(base, 18, Color(1.0, 0.86, 0.4), 130.0)
		spawn_burst(base, 14, Color(0.6, 0.95, 0.7), 110.0)
		spawn_burst(base, 14, Color(0.62, 0.82, 1.0), 110.0)
		spawn_sparks(player.global_position + Vector2(0, -22), 14, Color(1.0, 0.95, 0.7), 90.0)


func on_player_died() -> void:
	if state == State.WON or state == State.DYING:
		return
	state = State.DYING
	deaths += 1
	respawn_timer = RESPAWN_DELAY
	shake(0.3, 3.5)
	hud.toast("TRY AGAIN", 1.0)
	if player != null:
		spawn_burst(player.global_position, 10, Color(1.0, 0.55, 0.6), 100.0)


func _respawn() -> void:
	if player == null:
		return
	player.revive(respawn_pos)
	camera.global_position = Vector2(respawn_pos.x + CAMERA_LOOKAHEAD, CAMERA_Y)
	camera.reset_smoothing()
	state = State.PLAYING
	respawn_timer = 0.0
	hud.set_health(player.health, player.max_health)
	spawn_sparks(respawn_pos, 10, Color(0.75, 0.95, 1.0), 70.0)


func _restart() -> void:
	get_tree().reload_current_scene()


# ------------------------------------------------------------------ audio
func _setup_audio() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx%d" % i
		add_child(p)
		_sfx_players.append(p)
	if music != null and music.stream is AudioStreamWAV:
		var m: AudioStreamWAV = music.stream
		m.loop_mode = AudioStreamWAV.LOOP_FORWARD
		m.loop_begin = 0
		m.loop_end = int(round(m.get_length() * m.mix_rate))
		music.volume_db = -10.0
		music.play()


func play_sfx(sfx_name: String, pitch_jitter: float = 0.05, volume_db: float = 0.0) -> void:
	if not SFX.has(sfx_name) or _sfx_players.is_empty():
		return
	var p := _sfx_players[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_players.size()
	p.stream = SFX[sfx_name]
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.volume_db = volume_db
	p.play()


# ------------------------------------------------------------------ juice
func shake(duration: float, strength: float) -> void:
	shake_duration = duration
	shake_time = duration
	shake_strength = strength


func spawn_dust(pos: Vector2, count: int = 5, direction: float = 0.0) -> void:
	for i in count:
		var f := FxParticle.new()
		f.kind = FxParticle.Kind.DUST
		f.tex = DUST_TEX
		f.size = randf_range(0.9, 1.3)
		f.position = pos + Vector2(randf_range(-4.0, 4.0), randf_range(-2.0, 1.0))
		f.velocity = Vector2(randf_range(-16.0, 16.0) + direction * 12.0, randf_range(-28.0, -8.0))
		f.gravity = -6.0
		f.drag = 36.0
		f.life = randf_range(0.24, 0.42)
		f.max_life = f.life
		fx_layer.add_child(f)


func spawn_sparks(pos: Vector2, count: int = 6, color: Color = Color(1.0, 0.9, 0.55), speed: float = 70.0) -> void:
	for i in count:
		var f := FxParticle.new()
		f.kind = FxParticle.Kind.SPARK
		f.tex = SPARK_TEX
		f.size = randf_range(0.75, 1.15)
		f.color = color
		var ang := randf() * TAU
		f.position = pos + Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0))
		f.velocity = Vector2.from_angle(ang) * randf_range(speed * 0.4, speed)
		f.gravity = 60.0
		f.drag = 90.0
		f.life = randf_range(0.28, 0.5)
		f.max_life = f.life
		f.z_index = 8
		fx_layer.add_child(f)


func spawn_burst(pos: Vector2, count: int = 10, color: Color = Color.WHITE, speed: float = 110.0, gravity: float = 190.0) -> void:
	for i in count:
		var f := FxParticle.new()
		f.kind = FxParticle.Kind.SQUARE
		f.color = color
		f.size = randf_range(1.5, 3.0)
		var ang := randf() * TAU
		f.position = pos + Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))
		f.velocity = Vector2.from_angle(ang) * randf_range(speed * 0.35, speed) + Vector2(0, -30)
		f.gravity = gravity
		f.drag = 40.0
		f.life = randf_range(0.45, 0.85)
		f.max_life = f.life
		f.z_index = 9
		fx_layer.add_child(f)
