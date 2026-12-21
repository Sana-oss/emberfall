extends Node

## Persistent player settings for Emberfall.
## Owns the Music/SFX bus volume + mute state and the window fullscreen flag,
## stored in user://emberfall_settings.cfg so preferences survive restarts.

const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")

const DEFAULT_SETTINGS_PATH := "user://emberfall_settings.cfg"
const VOLUME_STEP := 0.1
const DEFAULT_MUSIC_VOLUME := 0.8
const DEFAULT_SFX_VOLUME := 0.8

@export var settings_path := DEFAULT_SETTINGS_PATH

var music_volume := DEFAULT_MUSIC_VOLUME
var sfx_volume := DEFAULT_SFX_VOLUME
var music_muted := false
var sfx_muted := false
var fullscreen := false

var loaded_from_disk := false
var saves := 0

var _headless := false


func _enter_tree() -> void:
	add_to_group("settings_manager")
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioFX.ensure_audio_buses()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_headless = DisplayServer.get_name() == "headless"
	AudioFX.ensure_audio_buses()
	load_settings()


func defaults() -> Dictionary:
	return {
		"music_volume": DEFAULT_MUSIC_VOLUME,
		"sfx_volume": DEFAULT_SFX_VOLUME,
		"music_muted": false,
		"sfx_muted": false,
		"fullscreen": false,
	}


func _apply_values(values: Dictionary) -> void:
	music_volume = clampf(float(values.get("music_volume", DEFAULT_MUSIC_VOLUME)), 0.0, 1.0)
	sfx_volume = clampf(float(values.get("sfx_volume", DEFAULT_SFX_VOLUME)), 0.0, 1.0)
	music_muted = bool(values.get("music_muted", false))
	sfx_muted = bool(values.get("sfx_muted", false))
	fullscreen = bool(values.get("fullscreen", false))


## Reads settings from disk. Missing or unreadable files fall back to defaults.
func load_settings() -> bool:
	var cfg := ConfigFile.new()
	var loaded := cfg.load(settings_path) == OK
	loaded_from_disk = loaded
	var values := defaults()
	if loaded:
		values["music_volume"] = cfg.get_value("audio", "music_volume", DEFAULT_MUSIC_VOLUME)
		values["sfx_volume"] = cfg.get_value("audio", "sfx_volume", DEFAULT_SFX_VOLUME)
		values["music_muted"] = cfg.get_value("audio", "music_muted", false)
		values["sfx_muted"] = cfg.get_value("audio", "sfx_muted", false)
		values["fullscreen"] = cfg.get_value("video", "fullscreen", false)
	_apply_values(values)
	apply_all()
	return loaded


func save_settings() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "music_muted", music_muted)
	cfg.set_value("audio", "sfx_muted", sfx_muted)
	cfg.set_value("video", "fullscreen", fullscreen)
	var err := cfg.save(settings_path)
	if err != OK:
		push_warning("Settings save failed (error %d)." % err)
		return false
	saves += 1
	return true


func apply_all() -> void:
	apply_audio()
	apply_display()


func apply_audio() -> void:
	AudioFX.ensure_audio_buses()
	_apply_bus(AudioFX.MUSIC_BUS, music_volume, music_muted)
	_apply_bus(AudioFX.SFX_BUS, sfx_volume, sfx_muted)


func _apply_bus(bus_name: String, volume: float, muted: bool) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(idx, muted)


## Fullscreen is skipped under the headless display server so tests and
## server-side runs never try to touch a real window.
func apply_display() -> void:
	if _headless or DisplayServer.get_name() == "headless":
		return
	var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	apply_audio()
	save_settings()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	apply_audio()
	save_settings()


func adjust_music_volume(delta: float) -> void:
	set_music_volume(snappedf(music_volume + delta, 0.01))


func adjust_sfx_volume(delta: float) -> void:
	set_sfx_volume(snappedf(sfx_volume + delta, 0.01))


func set_music_muted(enabled: bool) -> void:
	music_muted = enabled
	apply_audio()
	save_settings()


func set_sfx_muted(enabled: bool) -> void:
	sfx_muted = enabled
	apply_audio()
	save_settings()


func toggle_music_mute() -> bool:
	set_music_muted(not music_muted)
	return music_muted


func toggle_sfx_mute() -> bool:
	set_sfx_muted(not sfx_muted)
	return sfx_muted


func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	apply_display()
	save_settings()


func toggle_fullscreen() -> bool:
	set_fullscreen(not fullscreen)
	return fullscreen


func reset_defaults() -> void:
	_apply_values(defaults())
	apply_all()
	save_settings()


func get_bus_index(bus_name: String) -> int:
	return AudioServer.get_bus_index(bus_name)


func get_music_bus_db() -> float:
	var idx := AudioServer.get_bus_index(AudioFX.MUSIC_BUS)
	return AudioServer.get_bus_volume_db(idx) if idx >= 0 else 0.0


func get_sfx_bus_db() -> float:
	var idx := AudioServer.get_bus_index(AudioFX.SFX_BUS)
	return AudioServer.get_bus_volume_db(idx) if idx >= 0 else 0.0


func is_music_bus_muted() -> bool:
	var idx := AudioServer.get_bus_index(AudioFX.MUSIC_BUS)
	return AudioServer.is_bus_mute(idx) if idx >= 0 else false


func is_sfx_bus_muted() -> bool:
	var idx := AudioServer.get_bus_index(AudioFX.SFX_BUS)
	return AudioServer.is_bus_mute(idx) if idx >= 0 else false
