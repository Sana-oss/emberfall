extends SceneTree

var world: Node2D
var objects: Node2D

var player
var pump
var combat
var day
var village
var director
var companion
var interior
var chapter_two
var chapter_three
var whisperwood
var quarry
var settings
var audio

var failed := false


func _initialize() -> void:
	call_deferred("assemble")


func add_owned(parent: Node, child: Node) -> void:
	parent.add_child(child, true)
	child.owner = world


func check_scripts() -> bool:
	var scripts := [
		"Player/Player",
		"Buildings/PumpStation",
		"World/WaterAnimation",
		"Systems/DayNightCycle",
		"Systems/LightingManager",
		"Systems/GameHUD",
		"Systems/VillageRPG",
		"Systems/GameDirector",
		"Combat/CombatManager",
		"Combat/WeaponDatabase",
		"Combat/LumaModuleDatabase",
		"Combat/GearBoomerang",
		"Combat/EnergyPulse",
		"Enemies/Slime",
		"Enemies/GuardianBoss",
		"Enemies/SecurityDrone",
		"NPC/Villager",
		"Interiors/InteriorSystem",
		"Companions/LumaVisual",
		"Companions/CompanionSystem",
		"Chapter2/IndustrialDevice",
		"Chapter2/ChapterTwo",
		"Enemies/ClockworkBoss",
		"Chapter3/ChapterThree",
		"UI/CompanionHUD",
		"UI/InventoryUI",
		"Systems/AudioManager",
		"Systems/SettingsManager",
		"World/WhisperwoodWilds",
		"World/WhitepeakQuarry",
		"Enemies/FrostWisp",
		"Enemies/QuarryGolem"
	]

	var success := true
	for path in scripts:
		var full_path := "res://Scripts/" + str(path) + ".gd"
		var source = load(full_path)
		if source == null or not source.can_instantiate():
			push_error("Invalid script: " + full_path)
			success = false
	return success


func make_scripted(path: String, node_name: String, parent: Node):
	var source = load("res://Scripts/" + path + ".gd")
	var node = source.new()
	node.name = node_name
	add_owned(parent, node)
	return node


func save_scene(node: Node, path: String) -> bool:
	var packed := PackedScene.new()
	var result := packed.pack(node)
	if result != OK:
		push_error("Cannot pack " + path)
		return false
	result = ResourceSaver.save(packed, path)
	if result != OK:
		push_error("Cannot save " + path)
		return false
	print("SAVED: ", path)
	return true


func assemble() -> void:
	if not check_scripts():
		quit(1)
		return

	var base_scene = load("res://Scenes/World/Mossbrook.tscn")
	if base_scene == null:
		push_error("Base village could not be loaded.")
		quit(1)
		return

	world = base_scene.instantiate()
	world.scene_file_path = ""
	objects = world.get_node("Objects")

	create_player()
	create_pump()
	create_environment()
	create_combat()
	create_companion()
	create_village()
	create_director()
	create_interior()
	create_chapter_two()
	create_chapter_three()
	create_whisperwood()
	create_quarry()
	create_settings()
	create_audio()
	create_hud()

	if failed:
		world.free()
		quit(1)
		return

	var success := save_scene(world, "res://Scenes/World/MossbrookPlayable.tscn")
	world.free()

	if not success:
		quit(1)
		return

	print("====================================")
	print("EMBERFALL FULL SCENE ASSEMBLED")
	print("====================================")
	quit(0)


func create_player() -> void:
	var source = load("res://Scripts/Player/Player.gd")
	var character = source.new()
	character.name = "Player"

	var sprite := AnimatedSprite2D.new()
	sprite.name = "AnimatedSprite2D"
	sprite.sprite_frames = load("res://Resources/KaiAnimations.tres")
	sprite.animation = "idle_down"
	sprite.position = Vector2(0, -16)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	character.add_child(sprite)
	sprite.owner = character

	var collision := CollisionShape2D.new()
	collision.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = Vector2(12, 8)
	collision.shape = shape
	collision.position = Vector2(0, -4)
	character.add_child(collision)
	collision.owner = character

	var camera := Camera2D.new()
	camera.name = "Camera2D"
	camera.enabled = true
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = 1600
	camera.limit_bottom = 1200
	character.add_child(camera)
	camera.owner = character

	var path := "res://Scenes/Player/Player.tscn"
	if not save_scene(character, path):
		failed = true
	character.free()

	var saved = load(path)
	if saved == null:
		failed = true
		return

	player = saved.instantiate()
	player.position = Vector2(800, 608)
	add_owned(objects, player)


func create_pump() -> void:
	var source = load("res://Scripts/Buildings/PumpStation.gd")
	var station = source.new()
	station.name = "PumpStation"

	var collision := CollisionShape2D.new()
	collision.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = Vector2(144, 56)
	collision.shape = shape
	collision.position = Vector2(0, -28)
	station.add_child(collision)
	collision.owner = station

	var path := "res://Scenes/Buildings/PumpStation.tscn"
	if not save_scene(station, path):
		failed = true
	station.free()

	var saved = load(path)
	if saved == null:
		failed = true
		return

	pump = saved.instantiate()
	pump.position = Vector2(808, 288)
	add_owned(objects, pump)
	pump.player = player


func create_environment() -> void:
	var river := world.get_node("River")
	river.set_script(load("res://Scripts/World/WaterAnimation.gd"))

	day = make_scripted("Systems/DayNightCycle", "DayNightCycle", world)
	day.starting_hour = 8.0
	day.real_seconds_per_day = 480.0

	var lights = make_scripted("Systems/LightingManager", "LightingManager", world)
	lights.objects = objects
	lights.day_night_cycle = day


func create_combat() -> void:
	combat = make_scripted("Combat/CombatManager", "CombatManager", world)
	combat.player = player
	combat.objects = objects
	combat.weapon_name = "Rusty Wrench"
	combat.weapon_damage = 2
	combat.respawn_position = Vector2(800, 608)


func create_companion() -> void:
	companion = make_scripted("Companions/CompanionSystem", "CompanionSystem", world)
	companion.player = player
	companion.objects = objects
	companion.combat_manager = combat


func create_village() -> void:
	village = make_scripted("Systems/VillageRPG", "VillageRPG", world)
	village.player = player
	village.objects = objects
	village.combat_manager = combat
	village.mira_position = Vector2(1184, 454)
	village.otis_position = Vector2(1184, 772)
	village.bruno_position = Vector2(808, 380)


func create_director() -> void:
	director = make_scripted("Systems/GameDirector", "GameDirector", world)
	director.player = player
	director.objects = objects
	director.combat_manager = combat
	director.village_rpg = village
	director.pump_station = pump
	director.day_night = day
	director.terminal_position = Vector2(808, 846)
	director.boss_position = Vector2(808, 1050)


func create_interior() -> void:
	interior = make_scripted("Interiors/InteriorSystem", "InteriorSystem", world)
	interior.player = player
	interior.combat_manager = combat
	interior.day_night = day
	interior.game_director = director
	interior.interaction_range = 37.0


func create_chapter_two() -> void:
	chapter_two = make_scripted("Chapter2/ChapterTwo", "ChapterTwo", world)
	chapter_two.z_index = -1
	chapter_two.player = player
	chapter_two.objects = objects
	chapter_two.companion_system = companion
	chapter_two.combat_manager = combat
	chapter_two.game_director = director


func create_chapter_three() -> void:
	chapter_three = make_scripted("Chapter3/ChapterThree", "ChapterThree", world)
	chapter_three.z_index = -1
	chapter_three.player = player
	chapter_three.objects = objects
	chapter_three.companion_system = companion
	chapter_three.combat_manager = combat
	chapter_three.day_night = day
	chapter_three.chapter_two = chapter_two


func create_whisperwood() -> void:
	whisperwood = make_scripted("World/WhisperwoodWilds", "WhisperwoodWilds", world)
	whisperwood.z_index = -7
	whisperwood.player = player
	whisperwood.objects = objects
	whisperwood.combat_manager = combat


func create_quarry() -> void:
	quarry = make_scripted("World/WhitepeakQuarry", "WhitepeakQuarry", world)
	quarry.z_index = -7
	quarry.player = player
	quarry.objects = objects
	quarry.combat_manager = combat


func create_settings() -> void:
	settings = make_scripted("Systems/SettingsManager", "SettingsManager", world)
	if director != null:
		director.settings_manager = settings


func create_audio() -> void:
	audio = make_scripted("Systems/AudioManager", "AudioManager", world)
	audio.game_director = director
	audio.chapter_two = chapter_two
	audio.chapter_three = chapter_three
	audio.interior_system = interior
	audio.whisperwood = whisperwood
	audio.quarry = quarry


func create_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.layer = 10
	add_owned(world, hud)

	var interface = make_scripted("Systems/GameHUD", "Interface", hud)
	interface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	interface.player = player
	interface.day_night_cycle = day
	interface.pump_station = pump
	interface.combat_manager = combat

	var inventory = make_scripted("UI/InventoryUI", "Inventory", hud)
	inventory.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inventory.combat_manager = combat

	var comp_hud = make_scripted("UI/CompanionHUD", "CompanionHUD", hud)
	comp_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	comp_hud.player = player
	comp_hud.companion_system = companion

