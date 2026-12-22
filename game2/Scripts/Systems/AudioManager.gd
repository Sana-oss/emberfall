extends Node

## Central audio hub for Emberfall.
## Owns one looping music player and a pooled set of SFX players.
## Music is selected automatically from the current game state, so any
## system can stay audio-agnostic and simply call:
##     get_tree().get_first_node_in_group("audio_manager").play_sfx("coin")

const MUSIC_DIR := "res://Audio/Music/"
const SFX_DIR := "res://Audio/SFX/"

## Dedicated mixer buses. Volumes and mute are controlled by SettingsManager.
const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"
const MASTER_BUS := "Master"

const MUSIC_TRACKS := [
	"title",
	"mossbrook",
	"interior",
	"lab",
	"vesper",
	"wilds",
	"quarry",
	"boss_guardian",
	"boss_chronos",
	"victory",
]

const SFX_POOL_SIZE := 10
const MUSIC_VOLUME_DB := -9.0
const MUSIC_PAUSED_DB := -17.0
const SFX_VOLUME_DB := -4.0

## Per-effect trims so loud impacts do not drown out UI blips.
const SFX_TRIM_DB := {
	"ui_move": -5.0,
	"ui_confirm": -2.0,
	"ui_cancel": -3.0,
	"ui_open": -3.0,
	"ui_close": -3.0,
	"dialogue_blip": -8.0,
	"slime_hop": -4.0,
	"coin": -2.0,
	"pickup": -2.0,
	"hit": -1.0,
	"spark_zap": -3.0,
	"lance_thrust": -2.0,
	"maul_slam": -1.0,
	"frost_pick": -2.0,
	"golem_slam": -1.0,
	"wisp_shot": -3.0,
	"boomerang_throw": -3.0,
	"luma_beam": -2.0,
	"luma_tri": -2.0,
	"boss_roar": -1.0,
	"boss_defeat": -1.0,
	"chapter_complete": -1.0,
	"level_up": -1.0,
}

# Mirrors GameDirector.Screen so AudioManager does not depend on load order.
const SCREEN_TITLE := 0
const SCREEN_PLAYING := 1
const SCREEN_PAUSED := 2
const SCREEN_VICTORY := 3
const SCREEN_SETTINGS := 4

@export var game_director: Node2D
@export var chapter_two: Node2D
@export var chapter_three: Node2D
@export var interior_system: Node2D
@export var whisperwood: Node2D
@export var quarry: Node2D

var current_music := ""
var music_playing := false
var music_changes := 0
var music_history: Array[String] = []
var last_sfx := ""
var sfx_played := 0
var sfx_history: Array[String] = []

var music_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var next_sfx_player := 0

var music_cache := {}
var sfx_cache := {}

var _poll_accum := 0.0
var _headless := false


## Guarantees the Music and SFX buses exist, even if default_bus_layout.tres
## was not loaded. Safe to call repeatedly and from static helpers.
static func ensure_audio_buses() -> void:
	for bus_name in [MUSIC_BUS, SFX_BUS]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, MASTER_BUS)


func _enter_tree() -> void:
	add_to_group("audio_manager")
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_audio_buses()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_audio_buses()
	_headless = DisplayServer.get_name() == "headless"
	music_player = AudioStreamPlayer.new()
	music_player.name = "MusicPlayer"
	music_player.bus = MUSIC_BUS
	music_player.volume_db = MUSIC_VOLUME_DB
	music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music_player)
	music_player.finished.connect(_on_music_finished)

	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "SFXPlayer%d" % i
		p.bus = SFX_BUS
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		sfx_players.append(p)

	# Pick up the initial track immediately (title screen at boot).
	refresh_music()


func _exit_tree() -> void:
	# Release active playbacks and streams so quitting while music is playing
	# does not leave resources referenced at engine shutdown.
	if music_player != null:
		music_player.stop()
		music_player.stream = null
	for p in sfx_players:
		if p != null:
			p.stop()
			p.stream = null
	music_cache.clear()
	sfx_cache.clear()


func _process(delta: float) -> void:
	_poll_accum += delta
	if _poll_accum < 0.1:
		return
	_poll_accum = 0.0
	refresh_music()
	_update_music_volume()


func _update_music_volume() -> void:
	if music_player == null:
		return
	var target := MUSIC_VOLUME_DB
	if _is_paused():
		target = MUSIC_PAUSED_DB
	music_player.volume_db = lerpf(music_player.volume_db, target, 0.35)


func _current_screen() -> int:
	if not is_instance_valid(game_director):
		return SCREEN_PLAYING
	if game_director.has_method("get_effective_screen"):
		return int(game_director.call("get_effective_screen"))
	return int(game_director.get("screen"))


func _is_paused() -> bool:
	if not is_instance_valid(game_director):
		return false
	var screen := int(game_director.get("screen"))
	# Duck while paused or while the Settings panel is open (from title or pause).
	return screen == SCREEN_PAUSED or screen == SCREEN_SETTINGS


## Returns the track name that matches the current game state.
func desired_music() -> String:
	var screen := _current_screen()

	if screen == SCREEN_TITLE:
		return "title"
	if screen == SCREEN_VICTORY:
		return "victory"

	# Boss themes outrank area themes.
	if is_instance_valid(chapter_three):
		if chapter_three.get("active_boss") != null:
			return "boss_chronos"
	if is_instance_valid(game_director):
		if game_director.get("active_boss") != null:
			return "boss_guardian"
	if is_instance_valid(quarry):
		if quarry.has_method("is_boss_engaged") and bool(quarry.call("is_boss_engaged")):
			return "boss_guardian"

	if is_instance_valid(chapter_three) and bool(chapter_three.get("inside_city")):
		if bool(chapter_three.get("chapter_completed")):
			return "victory"
		return "vesper"
	if is_instance_valid(chapter_two) and bool(chapter_two.get("inside_lab")):
		return "lab"
	if is_instance_valid(interior_system) and bool(interior_system.get("inside")):
		return "interior"
	if is_instance_valid(quarry) and quarry.has_method("is_player_in_quarry"):
		if bool(quarry.call("is_player_in_quarry")):
			return "quarry"
	if is_instance_valid(whisperwood):
		var in_wilds := false
		if whisperwood.has_method("is_player_in_wilds"):
			in_wilds = bool(whisperwood.call("is_player_in_wilds"))
		else:
			in_wilds = bool(whisperwood.get("in_wilds"))
		if in_wilds:
			return "wilds"
	return "mossbrook"


func refresh_music() -> void:
	play_music(desired_music())


func play_music(track_name: String) -> void:
	if track_name == "" or track_name == current_music:
		return
	current_music = track_name
	music_changes += 1
	music_history.append(track_name)
	if music_history.size() > 16:
		music_history.pop_front()

	if music_player == null:
		return

	var stream := _load_music(track_name)
	music_player.stop()
	if stream == null:
		music_playing = false
		return
	music_player.stream = stream
	music_player.volume_db = MUSIC_VOLUME_DB
	if _headless:
		# Headless runs use the dummy audio driver; skip playback so the
		# engine can shut down without dangling audio streams.
		music_playing = false
		return
	music_player.play()
	music_playing = music_player.playing


func stop_music() -> void:
	current_music = ""
	music_playing = false
	if music_player != null:
		music_player.stop()


func _on_music_finished() -> void:
	# Loops are implemented by replaying on finish so they work for any
	# imported WAV configuration without touching the resource.
	if current_music != "" and music_player != null and music_player.stream != null:
		music_player.play()
		music_playing = music_player.playing


func _load_music(track_name: String) -> AudioStream:
	if music_cache.has(track_name):
		return music_cache[track_name]
	var path := MUSIC_DIR + track_name + ".wav"
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path) as AudioStream
	music_cache[track_name] = stream
	return stream


func _load_sfx(sfx_name: String) -> AudioStream:
	if sfx_cache.has(sfx_name):
		return sfx_cache[sfx_name]
	var path := SFX_DIR + sfx_name + ".wav"
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path) as AudioStream
	sfx_cache[sfx_name] = stream
	return stream


## Plays a one-shot sound effect from Audio/SFX/<sfx_name>.wav.
## Safe to call in headless mode and before _ready has built the pool.
func play_sfx(sfx_name: String, pitch: float = 1.0, pitch_variance: float = 0.0, volume_offset_db: float = 0.0) -> void:
	if sfx_name == "":
		return
	last_sfx = sfx_name
	sfx_played += 1
	sfx_history.append(sfx_name)
	if sfx_history.size() > 32:
		sfx_history.pop_front()

	if _headless or sfx_players.is_empty():
		return
	var stream := _load_sfx(sfx_name)
	if stream == null:
		return

	var player := _next_free_sfx_player()
	if player == null:
		return
	var trim: float = float(SFX_TRIM_DB.get(sfx_name, 0.0))
	player.stream = stream
	player.volume_db = SFX_VOLUME_DB + trim + volume_offset_db
	var final_pitch := pitch
	if pitch_variance > 0.0:
		final_pitch *= 1.0 + randf_range(-pitch_variance, pitch_variance)
	player.pitch_scale = clampf(final_pitch, 0.4, 2.5)
	player.play()


func _next_free_sfx_player() -> AudioStreamPlayer:
	for i in sfx_players.size():
		var idx := (next_sfx_player + i) % sfx_players.size()
		if not sfx_players[idx].playing:
			next_sfx_player = (idx + 1) % sfx_players.size()
			return sfx_players[idx]
	# All busy: steal the oldest slot in round-robin order.
	var stolen := sfx_players[next_sfx_player]
	next_sfx_player = (next_sfx_player + 1) % sfx_players.size()
	return stolen


func has_sfx(sfx_name: String) -> bool:
	return _load_sfx(sfx_name) != null


func has_music(track_name: String) -> bool:
	return _load_music(track_name) != null


## Convenience accessors used by tests and debug overlays.
func get_music_position() -> float:
	if music_player == null or not music_player.playing:
		return 0.0
	return music_player.get_playback_position()


## Fire-and-forget helper so any script can trigger a sound without
## holding a reference: AudioManagerScript.sfx(get_tree(), "coin").
static func sfx(tree: SceneTree, sfx_name: String, pitch: float = 1.0, pitch_variance: float = 0.0) -> void:
	if tree == null:
		return
	var manager := tree.get_first_node_in_group("audio_manager")
	if manager != null and manager.has_method("play_sfx"):
		manager.call("play_sfx", sfx_name, pitch, pitch_variance)
