extends SceneTree


func _initialize() -> void:
	call_deferred("validate")


func validate() -> void:
	var packed = load("res://Scenes/World/MossbrookPlayable.tscn")
	if packed == null:
		push_error("Playable scene missing.")
		quit(1)
		return

	var world = packed.instantiate()

	var required := [
		"Grass",
		"Roads",
		"River",
		"WoodenBridge",
		"Objects",
		"Objects/Player",
		"Objects/Player/Camera2D",
		"Objects/PumpStation",
		"Whisperwood",
		"Whisperwood/Grass",
		"Whisperwood/Roads",
		"Whisperwood/Water",
		"WhisperwoodWilds",
		"WhitepeakQuarry",
		"DayNightCycle",
		"LightingManager",
		"CombatManager",
		"InteriorSystem",
		"CompanionSystem",
		"ChapterTwo",
		"ChapterThree",
		"HUD/Interface",
		"HUD/Inventory",
		"HUD/CompanionHUD",
		"VillageRPG",
		"GameDirector",
		"SettingsManager",
		"AudioManager"
	]

	var errors := 0
	for path in required:
		if not world.has_node(path):
			push_error("Missing node: " + path)
			errors += 1
		else:
			print("[OK] ", path)

	if errors > 0:
		world.free()
		quit(1)
		return

	var director = world.get_node("GameDirector")
	for property in ["player", "objects", "combat_manager", "village_rpg", "pump_station", "day_night", "settings_manager"]:
		if director.get(property) == null:
			push_error("Missing director reference: " + property)
			errors += 1

	var settings = world.get_node("SettingsManager")
	if director.get("settings_manager") != settings:
		push_error("GameDirector.settings_manager does not reference SettingsManager.")
		errors += 1
	if str(settings.get("settings_path")) != "user://emberfall_settings.cfg":
		push_error("SettingsManager settings_path is not user://emberfall_settings.cfg.")
		errors += 1
	if AudioServer.get_bus_index("Music") < 0 or AudioServer.get_bus_index("SFX") < 0:
		push_error("Music/SFX audio buses missing (default_bus_layout.tres).")
		errors += 1
	if not FileAccess.file_exists("res://default_bus_layout.tres"):
		push_error("default_bus_layout.tres missing.")
		errors += 1
	var icon_path := str(ProjectSettings.get_setting("application/config/icon", ""))
	if icon_path == "" or not ResourceLoader.exists(icon_path):
		push_error("Project icon missing: " + icon_path)
		errors += 1
	if not FileAccess.file_exists("res://export_presets.cfg"):
		push_error("export_presets.cfg missing.")
		errors += 1
	else:
		var presets := ConfigFile.new()
		if presets.load("res://export_presets.cfg") == OK:
			var has_windows := false
			for section in presets.get_sections():
				if section.begins_with("preset.") and str(presets.get_value(section, "name", "")) == "Windows Desktop":
					has_windows = true
			if not has_windows:
				push_error("export_presets.cfg has no 'Windows Desktop' preset.")
				errors += 1
		else:
			push_error("export_presets.cfg could not be parsed.")
			errors += 1
	print("SETTINGS: buses Music=%d SFX=%d, icon=%s" % [AudioServer.get_bus_index("Music"), AudioServer.get_bus_index("SFX"), icon_path])

	var combat = world.get_node("CombatManager")
	if combat.player == null or combat.objects == null:
		push_error("Combat references not connected.")
		errors += 1

	var interior = world.get_node("InteriorSystem")
	if interior.player == null or interior.combat_manager == null or interior.day_night == null:
		push_error("InteriorSystem references not connected.")
		errors += 1

	var companion = world.get_node("CompanionSystem")
	if companion.player == null or companion.objects == null or companion.combat_manager == null:
		push_error("CompanionSystem references not connected.")
		errors += 1

	var ch2 = world.get_node("ChapterTwo")
	if ch2.player == null or ch2.objects == null or ch2.companion_system == null or ch2.combat_manager == null or ch2.game_director == null:
		push_error("ChapterTwo references not connected.")
		errors += 1

	var ch3 = world.get_node("ChapterThree")
	if ch3.player == null or ch3.objects == null or ch3.companion_system == null or ch3.combat_manager == null or ch3.day_night == null or ch3.chapter_two == null:
		push_error("ChapterThree references not connected.")
		errors += 1

	var comp_hud = world.get_node("HUD/CompanionHUD")
	if comp_hud.player == null or comp_hud.companion_system == null:
		push_error("CompanionHUD references not connected.")
		errors += 1

	var hud_interface = world.get_node("HUD/Interface")
	if hud_interface.combat_manager == null:
		push_error("GameHUD combat_manager reference not connected.")
		errors += 1

	for weapon_script in ["res://Scripts/Combat/WeaponDatabase.gd", "res://Scripts/Combat/LumaModuleDatabase.gd", "res://Scripts/Combat/GearBoomerang.gd"]:
		if not ResourceLoader.exists(weapon_script):
			push_error("Missing weapon script: " + weapon_script)
			errors += 1

	var wilds = world.get_node("WhisperwoodWilds")
	if wilds.player == null or wilds.objects == null or wilds.combat_manager == null:
		push_error("WhisperwoodWilds references not connected.")
		errors += 1

	var quarry = world.get_node("WhitepeakQuarry")
	if quarry.player == null or quarry.objects == null or quarry.combat_manager == null:
		push_error("WhitepeakQuarry references not connected.")
		errors += 1
	for quarry_script in ["res://Scripts/Enemies/FrostWisp.gd", "res://Scripts/Enemies/QuarryGolem.gd"]:
		if not ResourceLoader.exists(quarry_script):
			push_error("Missing quarry enemy script: " + quarry_script)
			errors += 1

	var audio = world.get_node("AudioManager")
	if audio.game_director == null or audio.chapter_two == null or audio.chapter_three == null or audio.interior_system == null or audio.whisperwood == null or audio.quarry == null:
		push_error("AudioManager references not connected.")
		errors += 1

	var music_tracks := ["title", "mossbrook", "interior", "lab", "vesper", "wilds", "quarry", "boss_guardian", "boss_chronos", "victory"]
	for track in music_tracks:
		if not bool(audio.call("has_music", track)):
			push_error("Missing music track: " + track)
			errors += 1

	var sfx_names := [
		"ui_move", "ui_confirm", "ui_cancel", "ui_open", "ui_close",
		"dialogue_blip", "message", "quest_update", "journal_open",
		"door_open", "door_close", "chest_open", "craft", "recycle", "purchase",
		"sleep", "save", "load", "terminal", "pump_repair", "device_activate",
		"switch_flip", "swing", "hit", "enemy_die", "energy_pulse", "pulse_explode",
		"spark_zap", "lance_thrust", "maul_slam", "boomerang_throw", "luma_beam", "luma_tri",
		"shield", "dodge", "switch", "hurt", "death", "respawn", "heal", "potion",
		"pickup", "coin", "item_gain", "level_up", "slime_hop", "boss_roar",
		"boss_hit", "boss_defeat", "gear_volley", "drone_alert", "drone_shot",
		"fishing_cast", "fishing_catch", "fish_escape", "train_whistle",
		"chapter_complete", "frost_pick", "wisp_shot", "golem_slam",
	]
	for sfx_name in sfx_names:
		if not bool(audio.call("has_sfx", sfx_name)):
			push_error("Missing SFX asset: " + sfx_name)
			errors += 1
	print("AUDIO: %d music tracks, %d SFX assets" % [music_tracks.size(), sfx_names.size()])

	var sprite = world.get_node("Objects/Player/AnimatedSprite2D")
	if sprite.sprite_frames == null:
		push_error("Missing player animation resource.")
		errors += 1

	var ground = world.get_node("Grass")
	print("GROUND CELLS: ", ground.get_used_cells().size())
	print("WHISPERWOOD GROUND CELLS: ", world.get_node("Whisperwood/Grass").get_used_cells().size())
	if quarry.has_method("is_player_in_quarry") and quarry.has_method("open_crystal_chest"):
		print("QUARRY: WhitepeakQuarry API ready")
	print("WORLD OBJECTS: ", world.get_node("Objects").get_child_count())

	world.free()

	if errors > 0:
		quit(1)
		return

	print("STRUCTURAL VALIDATION PASSED")
	quit(0)

