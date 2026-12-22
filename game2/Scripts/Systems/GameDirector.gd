extends Node2D

const BOSS_SCRIPT = preload("res://Scripts/Enemies/GuardianBoss.gd")
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")
const SettingsMgr = preload("res://Scripts/Systems/SettingsManager.gd")
var save_path := "user://emberfall_save.cfg"

enum Screen {
	TITLE,
	PLAYING,
	PAUSED,
	VICTORY,
	SETTINGS
}

const SETTINGS_ITEMS := [
	"Music Volume",
	"SFX Volume",
	"Music Mute",
	"SFX Mute",
	"Fullscreen",
	"Back",
]
const SETTINGS_BACK_INDEX := 5

@export var player: CharacterBody2D
@export var objects: Node2D
@export var combat_manager: Node2D
@export var village_rpg: Node2D
@export var pump_station: StaticBody2D
@export var day_night: CanvasModulate
@export var settings_manager: Node

@export var terminal_position := Vector2(808, 846)
@export var boss_position := Vector2(808, 1050)

var screen := Screen.TITLE
var settings_return_screen := Screen.TITLE
var settings_index := 0
var boss_spawned := false
var chapter_complete := false
var arena_tip_shown := false
var active_boss: Node2D
var boss_hp := 0
var boss_max_hp := 40

var message := ""
var message_timer := 0.0
var elapsed := 0.0

var ui_layer: CanvasLayer
var ui: Control
var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font
	process_mode = Node.PROCESS_MODE_ALWAYS
	create_ui()

	if is_instance_valid(player):
		player.died.connect(on_player_died)
		player.set_meta("on_title_screen", true)
		player.set_input_locked(true)

	if is_instance_valid(pump_station):
		pump_station.station_repaired.connect(func() -> void:
			show_message("Pump Station online! Investigate the Railway Terminal [F] south of town.")
		)

	get_tree().paused = false


func create_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "DirectorUI"
	ui_layer.layer = 50
	ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui_layer)

	ui = Control.new()
	ui.name = "DirectorOverlay"
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	ui_layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.draw.connect(_draw_ui)


func _process(delta: float) -> void:
	elapsed += delta
	if message_timer > 0.0:
		message_timer = maxf(0.0, message_timer - delta)
	# First time the player approaches the boss arena, teach the dodge timing.
	if not arena_tip_shown and boss_spawned and not chapter_complete and is_instance_valid(active_boss) and is_instance_valid(player):
		var indoors := bool(player.get_meta("inside_building", false)) or bool(player.get_meta("inside_lab", false)) or bool(player.get_meta("inside_city", false))
		if not indoors and player.global_position.y >= 890.0 and screen == Screen.PLAYING:
			arena_tip_shown = true
			show_message("TIP: Dodge [Q] through Guardian charges, then strike after its shockwave!")
	queue_redraw()
	if ui != null:
		ui.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if not event.pressed or event.echo:
		return
	if handle_key(event.keycode):
		get_viewport().set_input_as_handled()


## Screen this node should be treated as for music selection. The Settings
## panel inherits the screen it was opened from.
func get_effective_screen() -> int:
	if screen == Screen.SETTINGS:
		return settings_return_screen
	return screen


## Routes a single key press. Returns true when the key was consumed.
func handle_key(keycode: int) -> bool:
	if screen == Screen.TITLE:
		if keycode == KEY_ENTER or keycode == KEY_KP_ENTER or keycode == KEY_SPACE:
			start_game()
			return true
		elif keycode == KEY_L and FileAccess.file_exists(save_path):
			load_game()
			return true
		elif keycode == KEY_O or keycode == KEY_ESCAPE:
			open_settings(Screen.TITLE)
			return true
		return false

	if screen == Screen.SETTINGS:
		return handle_settings_key(keycode)

	if screen == Screen.VICTORY:
		if keycode == KEY_ENTER or keycode == KEY_KP_ENTER or keycode == KEY_SPACE or keycode == KEY_ESCAPE:
			screen = Screen.PLAYING
			get_tree().paused = false
			AudioFX.sfx(get_tree(), "ui_confirm")
			return true
		return false

	if screen == Screen.PAUSED:
		if keycode == KEY_ESCAPE or keycode == KEY_P:
			toggle_pause()
		elif keycode == KEY_S or keycode == KEY_F5:
			save_game()
		elif keycode == KEY_L:
			load_game()
		elif keycode == KEY_O:
			open_settings(Screen.PAUSED)
		elif keycode == KEY_T:
			return_to_title()
		else:
			return false
		return true

	if keycode == KEY_P:
		toggle_pause()
		return true

	# Active gameplay keys
	if keycode == KEY_F5:
		save_game()
		return true

	if keycode == KEY_F:
		if is_instance_valid(player) and not bool(player.get("is_dead")):
			if not bool(player.get_meta("inside_building", false)) and not bool(player.get_meta("inside_lab", false)) and not bool(player.get_meta("inside_city", false)):
				if player.global_position.distance_to(terminal_position) <= 52.0:
					interact_terminal()
					return true
	return false


func _get_settings() -> Node:
	if is_instance_valid(settings_manager):
		return settings_manager
	var tree := get_tree()
	if tree != null:
		settings_manager = tree.get_first_node_in_group("settings_manager")
	return settings_manager


func open_settings(from_screen: int) -> void:
	if screen == Screen.SETTINGS:
		return
	settings_return_screen = from_screen
	settings_index = 0
	screen = Screen.SETTINGS
	AudioFX.sfx(get_tree(), "ui_open")


func close_settings() -> void:
	if screen != Screen.SETTINGS:
		return
	screen = settings_return_screen
	if screen == Screen.PAUSED:
		get_tree().paused = true
	else:
		get_tree().paused = false
	AudioFX.sfx(get_tree(), "ui_close")


func handle_settings_key(keycode: int) -> bool:
	if keycode == KEY_ESCAPE or keycode == KEY_O or keycode == KEY_BACKSPACE:
		close_settings()
		return true
	if keycode == KEY_UP or keycode == KEY_W:
		settings_index = (settings_index - 1 + SETTINGS_ITEMS.size()) % SETTINGS_ITEMS.size()
		AudioFX.sfx(get_tree(), "ui_move")
		return true
	if keycode == KEY_DOWN or keycode == KEY_S:
		settings_index = (settings_index + 1) % SETTINGS_ITEMS.size()
		AudioFX.sfx(get_tree(), "ui_move")
		return true
	if keycode == KEY_LEFT or keycode == KEY_A:
		settings_adjust(-1)
		return true
	if keycode == KEY_RIGHT or keycode == KEY_D:
		settings_adjust(1)
		return true
	if keycode == KEY_ENTER or keycode == KEY_KP_ENTER or keycode == KEY_SPACE:
		settings_activate()
		return true
	return false


func settings_adjust(direction: int) -> void:
	var settings := _get_settings()
	if settings == null or direction == 0:
		return
	match settings_index:
		0:
			settings.call("adjust_music_volume", SettingsMgr.VOLUME_STEP * direction)
			AudioFX.sfx(get_tree(), "ui_move")
		1:
			settings.call("adjust_sfx_volume", SettingsMgr.VOLUME_STEP * direction)
			AudioFX.sfx(get_tree(), "ui_move")
		2, 3, 4:
			var current := _setting_toggle_state(settings, settings_index)
			if current != (direction > 0):
				_toggle_setting(settings, settings_index)


func settings_activate() -> void:
	var settings := _get_settings()
	if settings_index == SETTINGS_BACK_INDEX:
		close_settings()
		return
	if settings == null:
		return
	if settings_index >= 2 and settings_index <= 4:
		_toggle_setting(settings, settings_index)


func _setting_toggle_state(settings: Node, row: int) -> bool:
	match row:
		2:
			return bool(settings.get("music_muted"))
		3:
			return bool(settings.get("sfx_muted"))
		4:
			return bool(settings.get("fullscreen"))
	return false


func _toggle_setting(settings: Node, row: int) -> void:
	if settings == null:
		return
	var state := false
	match row:
		2:
			settings.call("toggle_music_mute")
			state = bool(settings.get("music_muted"))
		3:
			settings.call("toggle_sfx_mute")
			state = bool(settings.get("sfx_muted"))
		4:
			settings.call("toggle_fullscreen")
			state = bool(settings.get("fullscreen"))
		_:
			return
	AudioFX.sfx(get_tree(), "ui_confirm" if state else "ui_cancel")


func _draw_settings_panel() -> void:
	var settings := _get_settings()
	var music_vol := float(settings.get("music_volume")) if settings != null else SettingsMgr.DEFAULT_MUSIC_VOLUME
	var sfx_vol := float(settings.get("sfx_volume")) if settings != null else SettingsMgr.DEFAULT_SFX_VOLUME
	var music_mute := bool(settings.get("music_muted")) if settings != null else false
	var sfx_mute := bool(settings.get("sfx_muted")) if settings != null else false
	var fullscreen := bool(settings.get("fullscreen")) if settings != null else false

	ui.draw_rect(Rect2(0, 0, 480, 270), Color(0.05, 0.05, 0.1, 0.72))
	ui.draw_rect(Rect2(96, 40, 288, 190), Color(0.15, 0.14, 0.22, 0.97))
	ui.draw_rect(Rect2(96, 40, 288, 190), Color("#65E8D6"), false, 2.0)
	ui.draw_string(font, Vector2(106, 64), "SETTINGS", HORIZONTAL_ALIGNMENT_CENTER, 268, 14, Color("#FFD881"))
	ui.draw_line(Vector2(120, 72), Vector2(360, 72), Color("#8D7659"), 1.0)

	for i in SETTINGS_ITEMS.size():
		var row_y := 92 + i * 20
		var selected := i == settings_index
		if selected:
			ui.draw_rect(Rect2(106, row_y - 11, 268, 16), Color(0.23, 0.22, 0.32, 0.95))
			ui.draw_rect(Rect2(106, row_y - 11, 2, 16), Color("#65E8D6"))
		var label_col := Color("#FFD881") if selected else Color("#F7E7BC")
		ui.draw_string(font, Vector2(116, row_y + 1), SETTINGS_ITEMS[i], HORIZONTAL_ALIGNMENT_LEFT, 130, 9, label_col)

		match i:
			0, 1:
				var value := music_vol if i == 0 else sfx_vol
				var muted := music_mute if i == 0 else sfx_mute
				var bar_rect := Rect2(244, row_y - 5, 84, 6)
				ui.draw_rect(bar_rect, Color("#191924"))
				var fill_col := Color("#4A5F72") if muted else Color("#65E8D6")
				ui.draw_rect(Rect2(bar_rect.position.x, bar_rect.position.y, bar_rect.size.x * clampf(value, 0.0, 1.0), bar_rect.size.y), fill_col)
				ui.draw_rect(bar_rect, Color("#8D7659"), false, 1.0)
				ui.draw_string(font, Vector2(332, row_y + 1), "%d%%" % int(round(value * 100.0)), HORIZONTAL_ALIGNMENT_RIGHT, 38, 8, Color("#F7E7BC"))
			2, 3, 4:
				var flag := music_mute if i == 2 else (sfx_mute if i == 3 else fullscreen)
				var state_text := "ON" if flag else "OFF"
				var state_col := Color("#A6D875") if flag else Color("#9FB1BD")
				ui.draw_string(font, Vector2(280, row_y + 1), state_text, HORIZONTAL_ALIGNMENT_RIGHT, 90, 9, state_col)
			5:
				ui.draw_string(font, Vector2(280, row_y + 1), "ESC", HORIZONTAL_ALIGNMENT_RIGHT, 90, 8, Color("#9FB1BD"))

	ui.draw_string(font, Vector2(106, 216), "UP/DOWN select  •  LEFT/RIGHT adjust  •  ESC back", HORIZONTAL_ALIGNMENT_CENTER, 268, 7, Color("#9FB1BD"))


func start_game() -> void:
	screen = Screen.PLAYING
	get_tree().paused = false
	AudioFX.sfx(get_tree(), "ui_confirm")
	if is_instance_valid(player):
		player.set_meta("on_title_screen", false)
		player.set_input_locked(false)
	show_message("Explore Mossbrook! Fix the Pump [E], visit Mira [E], or head east to the Wilds.")


func toggle_pause() -> void:
	if screen == Screen.PLAYING:
		screen = Screen.PAUSED
		get_tree().paused = true
		AudioFX.sfx(get_tree(), "ui_open")
	elif screen == Screen.PAUSED:
		screen = Screen.PLAYING
		get_tree().paused = false
		AudioFX.sfx(get_tree(), "ui_close")


func return_to_title() -> void:
	var interior_system := get_parent().get_node_or_null("InteriorSystem")
	if interior_system != null and interior_system.has_method("close_weapon_bench"):
		interior_system.call("close_weapon_bench")
	get_tree().paused = false
	screen = Screen.TITLE
	AudioFX.sfx(get_tree(), "ui_cancel")
	if is_instance_valid(player):
		player.set_meta("on_title_screen", true)
		player.set_input_locked(true)


func show_message(text: String) -> void:
	message = text
	message_timer = 4.0
	if text != "":
		AudioFX.sfx(get_tree(), "message")


func clear_message() -> void:
	# Used when entering an interior/lab/city so an old world hint cannot
	# linger underneath the location's own message UI.
	message = ""
	message_timer = 0.0


func interact_terminal() -> void:
	if chapter_complete:
		AudioFX.sfx(get_tree(), "terminal")
		show_message("Railway power restored! Enter the Station 07 Elevator [R] just to the right.")
		return

	var repaired := is_instance_valid(pump_station) and bool(pump_station.get("repaired"))
	if not repaired:
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_message("The terminal is unpowered. Repair the northern Pump Station [E] first!")
		return

	AudioFX.sfx(get_tree(), "terminal")
	if not boss_spawned:
		spawn_boss()
		show_message("WARNING: Guardian MK-01 awakened south of the bridge!")
	else:
		show_message("Guardian MK-01 is active south of the bridge!")


func spawn_boss() -> void:
	if boss_spawned or not is_instance_valid(objects):
		return
	boss_spawned = true
	AudioFX.sfx(get_tree(), "boss_roar")
	var boss := BOSS_SCRIPT.new()
	boss.name = "GuardianMK01"
	boss.player = player
	boss.arena_center = boss_position
	boss.position = objects.to_local(boss_position)
	objects.add_child(boss)
	active_boss = boss
	boss_max_hp = boss.max_health
	boss_hp = boss.health
	boss.boss_health_changed.connect(func(cur: int, mx: int) -> void:
		boss_hp = cur
		boss_max_hp = mx
	)
	boss.defeated.connect(on_boss_defeated)
	boss.damage_received.connect(func(hit_pos: Vector2, amount: int) -> void:
		if combat_manager != null:
			combat_manager.call("show_floating_text", hit_pos, str(amount), Color("#FFD881"))
	)


func on_boss_defeated(death_pos: Vector2) -> void:
	active_boss = null
	chapter_complete = true
	AudioFX.sfx(get_tree(), "boss_defeat")
	AudioFX.sfx(get_tree(), "chapter_complete")
	if combat_manager != null:
		combat_manager.call("add_item", "Ancient Core", 1, true)
		combat_manager.call("add_experience", 220)
		combat_manager.call("add_coins", 60, true)
		combat_manager.call("create_particles", death_pos + Vector2(0, -24), Color("#FFD881"), 28)
		combat_manager.emit_signal("boss_defeated")
	show_message("Chapter 1 Complete! Station 07 Elevator [R] unlocked beside the terminal!")
	screen = Screen.VICTORY
	get_tree().paused = true


func on_player_died() -> void:
	show_message("You fell... respawning in Mossbrook.")
	var timer := get_tree().create_timer(1.6, false)
	timer.timeout.connect(respawn_player)


func respawn_player() -> void:
	if not is_instance_valid(player):
		return
	var chapter_two := get_parent().get_node_or_null("ChapterTwo")
	if chapter_two != null and bool(player.get_meta("inside_lab", false)):
		chapter_two.call("exit_laboratory")

	var interior_system := get_parent().get_node_or_null("InteriorSystem")
	if interior_system != null and bool(player.get_meta("inside_building", false)):
		interior_system.call("force_exit")

	var chapter_three := get_parent().get_node_or_null("ChapterThree")
	if chapter_three != null and bool(player.get_meta("inside_city", false)):
		chapter_three.call("exit_city")

	var target := Vector2(800, 608)
	if combat_manager != null:
		target = Vector2(combat_manager.get("respawn_position"))
	player.call("respawn", target)
	AudioFX.sfx(get_tree(), "respawn")


func save_game() -> void:
	var save := ConfigFile.new()

	var saved_position: Vector2 = player.global_position

	if bool(player.get_meta("inside_building", false)):
		saved_position = player.get_meta(
			"outdoor_position",
			Vector2(800, 608)
		)

		saved_position += Vector2(0, 12)

	elif bool(player.get_meta("inside_lab", false)):
		saved_position = Vector2(880, 866)

	elif bool(player.get_meta("inside_city", false)):
		saved_position = Vector2(732, 868)

	save.set_value(
		"player",
		"position",
		saved_position
	)

	save.set_value("player", "health", int(player.get("health")))

	save.set_value(
		"world",
		"opened_chests",
		player.get_meta("opened_chests", {})
	)

	save.set_value("world", "chapter_complete", chapter_complete)
	save.set_value("world", "boss_spawned", boss_spawned)
	if is_instance_valid(pump_station):
		save.set_value("world", "pump_repaired", bool(pump_station.get("repaired")))
	if is_instance_valid(day_night):
		save.set_value("world", "day", int(day_night.get("current_day")))
		save.set_value("world", "hour", float(day_night.get("current_hour")))

	if combat_manager != null:
		save.set_value("combat", "data", combat_manager.call("get_save_data"))
	if village_rpg != null:
		save.set_value("village", "data", village_rpg.call("get_save_data"))

	var companion_system := get_parent().get_node_or_null(
		"CompanionSystem"
	)

	if companion_system != null:
		save.set_value(
			"companions",
			"data",
			companion_system.call("get_save_data")
		)

	var chapter_two := get_parent().get_node_or_null(
		"ChapterTwo"
	)

	if chapter_two != null:
		save.set_value(
			"chapter_two",
			"data",
			chapter_two.call("get_save_data")
		)

	var chapter_three := get_parent().get_node_or_null(
		"ChapterThree"
	)

	if chapter_three != null:
		save.set_value(
			"chapter_three",
			"data",
			chapter_three.call("get_save_data")
		)

	var whisperwood := get_parent().get_node_or_null("WhisperwoodWilds")
	if whisperwood != null:
		save.set_value(
			"whisperwood",
			"data",
			whisperwood.call("get_save_data")
		)

	var quarry := get_parent().get_node_or_null("WhitepeakQuarry")
	if quarry != null:
		save.set_value(
			"quarry",
			"data",
			quarry.call("get_save_data")
		)

	var err := save.save(save_path)
	if err == OK:
		AudioFX.sfx(get_tree(), "save")
		show_message("Game saved.")
	else:
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_message("Save failed (error %d)." % err)


func load_game() -> void:
	var save := ConfigFile.new()
	if save.load(save_path) != OK:
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_message("No save file found.")
		return

	# Safely exit interior or lab camera modes before restoring position
	var interior_system := get_parent().get_node_or_null(
		"InteriorSystem"
	)
	if interior_system != null and bool(player.get_meta("inside_building", false)):
		interior_system.call("force_exit")

	var chapter_two := get_parent().get_node_or_null(
		"ChapterTwo"
	)
	if chapter_two != null and bool(player.get_meta("inside_lab", false)):
		chapter_two.call("exit_laboratory")

	var chapter_three := get_parent().get_node_or_null(
		"ChapterThree"
	)
	if chapter_three != null and bool(player.get_meta("inside_city", false)):
		chapter_three.call("exit_city")

	var pos: Vector2 = save.get_value("player", "position", Vector2(800, 608))
	player.global_position = pos
	player.set("health", clampi(int(save.get_value("player", "health", 6)), 1, int(player.get("max_health"))))
	player.emit_signal("health_changed", int(player.get("health")), int(player.get("max_health")))
	player.set("is_dead", false)
	player.set_meta("on_title_screen", false)
	player.set_input_locked(false)

	chapter_complete = bool(save.get_value("world", "chapter_complete", false))
	boss_spawned = bool(save.get_value("world", "boss_spawned", false))
	if boss_spawned and not chapter_complete and active_boss == null:
		boss_spawned = false

	if is_instance_valid(pump_station):
		pump_station.set("repaired", bool(save.get_value("world", "pump_repaired", false)))

	if is_instance_valid(day_night):
		day_night.set("current_day", int(save.get_value("world", "day", 1)))
		day_night.set("current_hour", float(save.get_value("world", "hour", 8.0)))
		day_night.call("update_lighting")

	if combat_manager != null:
		combat_manager.call("restore_save_data", save.get_value("combat", "data", {}))
	if village_rpg != null:
		village_rpg.call("restore_save_data", save.get_value("village", "data", {}))

	var companion_system := get_parent().get_node_or_null(
		"CompanionSystem"
	)

	if companion_system != null:
		var companion_data: Dictionary = save.get_value(
			"companions",
			"data",
			{}
		)

		companion_system.call(
			"restore_save_data",
			companion_data
		)

	if chapter_two != null:
		var chapter_data: Dictionary = save.get_value(
			"chapter_two",
			"data",
			{}
		)

		chapter_two.call(
			"restore_save_data",
			chapter_data
		)

	if chapter_three != null:
		var city_data: Dictionary = save.get_value(
			"chapter_three",
			"data",
			{}
		)

		chapter_three.call(
			"restore_save_data",
			city_data
		)

	var whisperwood := get_parent().get_node_or_null("WhisperwoodWilds")
	if whisperwood != null:
		var wilds_data: Dictionary = save.get_value(
			"whisperwood",
			"data",
			{}
		)
		whisperwood.call("restore_save_data", wilds_data)
		if whisperwood.has_method("is_player_in_wilds"):
			var loaded_in_wilds := bool(whisperwood.call("is_player_in_wilds"))
			whisperwood.call("update_camera", loaded_in_wilds)
			whisperwood.set("in_wilds", loaded_in_wilds)

	var quarry := get_parent().get_node_or_null("WhitepeakQuarry")
	if quarry != null:
		var quarry_data: Dictionary = save.get_value(
			"quarry",
			"data",
			{}
		)
		quarry.call("restore_save_data", quarry_data)
		if quarry.has_method("sync_from_player"):
			quarry.call("sync_from_player")

	if interior_system != null:
		var chests: Dictionary = save.get_value(
			"world",
			"opened_chests",
			{}
		)

		interior_system.call(
			"restore_chests",
			chests
		)

	get_tree().paused = false
	screen = Screen.PLAYING
	AudioFX.sfx(get_tree(), "load")
	show_message("Game loaded.")


func _draw() -> void:
	# Draw the Railway Terminal right in Mossbrook
	var tx := terminal_position.x
	var ty := terminal_position.y
	draw_rect(Rect2(tx - 18, ty - 28, 36, 30), Color("#29283B"))
	draw_rect(Rect2(tx - 15, ty - 25, 30, 24), Color("#4A5F72"))
	draw_rect(Rect2(tx - 12, ty - 22, 24, 14), Color("#1E2833"))

	var powered := is_instance_valid(pump_station) and bool(pump_station.get("repaired"))
	var scr_col := Color("#65E8D6") if chapter_complete else (Color("#FFD881") if powered else Color("#A94E3D"))
	draw_rect(Rect2(tx - 10, ty - 20, 20, 10), scr_col)
	draw_rect(Rect2(tx - 8, ty - 18, 12, 2), Color.WHITE)
	if powered and not chapter_complete:
		draw_circle(Vector2(tx, ty - 15), 18.0 + sin(elapsed * 4.0) * 3.0, Color(scr_col.r, scr_col.g, scr_col.b, 0.16))

	# Signpost pointing to the Whisperwood Wilds gate (east edge of town)
	var sx := 1520.0
	var sy := 548.0
	draw_rect(Rect2(sx - 2, sy - 4, 4, 26), Color("#3B2F2C"))
	draw_rect(Rect2(sx - 28, sy - 26, 56, 20), Color("#29283B"))
	draw_rect(Rect2(sx - 26, sy - 24, 52, 16), Color("#8D7659"))
	draw_string(font, Vector2(sx - 26, sy - 12), "WILDS →", HORIZONTAL_ALIGNMENT_CENTER, 52, 8, Color("#FFF1CF"))

	# Prompt near terminal
	if is_instance_valid(player) and screen == Screen.PLAYING:
		if not bool(player.get_meta("inside_building", false)) and not bool(player.get_meta("inside_lab", false)) and not bool(player.get_meta("inside_city", false)):
			if player.global_position.distance_to(terminal_position) <= 52.0:
				draw_rect(Rect2(tx - 48, ty - 46, 96, 14), Color(0.14, 0.13, 0.2, 0.92))
				draw_rect(Rect2(tx - 48, ty - 46, 96, 14), Color("#A47A52"), false, 1.0)
				draw_string(font, Vector2(tx - 46, ty - 36), "[F] Terminal", HORIZONTAL_ALIGNMENT_CENTER, 92, 9, Color("#FFDF9E"))


func _draw_ui() -> void:
	if screen == Screen.TITLE:
		ui.draw_rect(Rect2(0, 0, 480, 270), Color(0.08, 0.09, 0.14, 0.78))
		ui.draw_rect(Rect2(78, 50, 324, 172), Color(0.15, 0.14, 0.22, 0.96))
		ui.draw_rect(Rect2(78, 50, 324, 172), Color("#A47A52"), false, 2.0)
		ui.draw_string(font, Vector2(88, 92), "EMBERFALL", HORIZONTAL_ALIGNMENT_CENTER, 304, 24, Color("#FFD881"))
		ui.draw_string(font, Vector2(88, 114), "THE LAST RAILWAY", HORIZONTAL_ALIGNMENT_CENTER, 304, 11, Color("#65E8D6"))
		ui.draw_line(Vector2(124, 126), Vector2(356, 126), Color("#8D7659"), 1.0)
		ui.draw_string(font, Vector2(88, 152), "ENTER / SPACE — Start New Adventure", HORIZONTAL_ALIGNMENT_CENTER, 304, 10, Color("#F7E7BC"))
		if FileAccess.file_exists(save_path):
			ui.draw_string(font, Vector2(88, 170), "L — Continue Saved Game", HORIZONTAL_ALIGNMENT_CENTER, 304, 10, Color("#A6D875"))
		ui.draw_string(font, Vector2(88, 188), "O — Settings", HORIZONTAL_ALIGNMENT_CENTER, 304, 10, Color("#65E8D6"))
		ui.draw_string(font, Vector2(88, 208), "Ch. 1: Mossbrook  •  Ch. 2: Station 07  •  Ch. 3: Vesper City", HORIZONTAL_ALIGNMENT_CENTER, 304, 8, Color("#9FB1BD"))
		return

	if screen == Screen.SETTINGS:
		_draw_settings_panel()
		return

	if screen == Screen.PAUSED:
		ui.draw_rect(Rect2(0, 0, 480, 270), Color(0.05, 0.05, 0.1, 0.65))
		ui.draw_rect(Rect2(134, 58, 212, 154), Color(0.15, 0.14, 0.22, 0.96))
		ui.draw_rect(Rect2(134, 58, 212, 154), Color("#A47A52"), false, 2.0)
		ui.draw_string(font, Vector2(144, 84), "PAUSED", HORIZONTAL_ALIGNMENT_CENTER, 192, 14, Color("#FFD881"))
		ui.draw_string(font, Vector2(144, 108), "P / ESC — Resume", HORIZONTAL_ALIGNMENT_CENTER, 192, 10, Color("#F7E7BC"))
		ui.draw_string(font, Vector2(144, 128), "S / F5 — Save Game", HORIZONTAL_ALIGNMENT_CENTER, 192, 10, Color("#A6D875"))
		ui.draw_string(font, Vector2(144, 148), "L — Load Save", HORIZONTAL_ALIGNMENT_CENTER, 192, 10, Color("#65E8D6"))
		ui.draw_string(font, Vector2(144, 168), "O — Settings", HORIZONTAL_ALIGNMENT_CENTER, 192, 10, Color("#65E8D6"))
		ui.draw_string(font, Vector2(144, 188), "T — Title Screen", HORIZONTAL_ALIGNMENT_CENTER, 192, 10, Color("#E8927C"))
		return

	if screen == Screen.VICTORY:
		ui.draw_rect(Rect2(0, 0, 480, 270), Color(0.05, 0.05, 0.1, 0.68))
		ui.draw_rect(Rect2(80, 62, 320, 146), Color(0.15, 0.14, 0.22, 0.96))
		ui.draw_rect(Rect2(80, 62, 320, 146), Color("#FFD881"), false, 2.0)
		ui.draw_string(font, Vector2(90, 96), "CHAPTER 1 COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, 300, 15, Color("#FFD881"))
		ui.draw_string(font, Vector2(90, 122), "Guardian MK-01 defeated!", HORIZONTAL_ALIGNMENT_CENTER, 300, 11, Color("#F7E7BC"))
		ui.draw_string(font, Vector2(90, 144), "You received the Ancient Core.", HORIZONTAL_ALIGNMENT_CENTER, 300, 10, Color("#65E8D6"))
		ui.draw_string(font, Vector2(90, 166), "Station 07 Elevator [R] is now powered!", HORIZONTAL_ALIGNMENT_CENTER, 300, 10, Color("#A6D875"))
		ui.draw_string(font, Vector2(90, 192), "Press ENTER to continue to Chapter 2", HORIZONTAL_ALIGNMENT_CENTER, 300, 9, Color("#9FB1BD"))
		return

	# Active Boss Health Bar
	if is_instance_valid(active_boss) and boss_hp > 0:
		ui.draw_rect(Rect2(132, 12, 216, 22), Color(0.14, 0.13, 0.2, 0.92))
		ui.draw_rect(Rect2(132, 12, 216, 22), Color("#A47A52"), false, 1.0)
		ui.draw_string(font, Vector2(136, 22), "GUARDIAN MK-01", HORIZONTAL_ALIGNMENT_CENTER, 208, 8, Color("#FFD881"))
		var ratio := clampf(float(boss_hp) / maxf(float(boss_max_hp), 1.0), 0.0, 1.0)
		ui.draw_rect(Rect2(140, 25, 200, 6), Color("#191924"))
		ui.draw_rect(Rect2(140, 25, 200.0 * ratio, 6), Color("#F06E5E"))

	if message_timer > 0.0:
		var inventory_open := is_instance_valid(player) and bool(player.get_meta("inventory_open", false))
		if not inventory_open:
			ui.draw_rect(Rect2(44, 218, 392, 28), Color(0.14, 0.13, 0.2, 0.92))
			ui.draw_rect(Rect2(44, 218, 392, 28), Color("#A47A52"), false, 1.0)
			ui.draw_string(font, Vector2(52, 236), message, HORIZONTAL_ALIGNMENT_CENTER, 376, 9, Color("#FFF1CF"))
