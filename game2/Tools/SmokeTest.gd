extends SceneTree

var frames := 0
var world: Node2D
var errors := 0

const EXPECTED_MUSIC := [
	"title",
	"mossbrook",
	"interior",
	"lab",
	"vesper",
	"boss_guardian",
	"boss_chronos",
	"victory",
]

const EXPECTED_SFX := [
	"ui_move", "ui_confirm", "ui_cancel", "ui_open", "ui_close",
	"dialogue_blip", "message", "quest_update", "journal_open",
	"door_open", "door_close", "chest_open", "craft", "recycle", "purchase",
	"sleep", "save", "load", "terminal", "pump_repair", "device_activate",
	"switch_flip", "swing", "hit", "enemy_die", "energy_pulse", "pulse_explode",
	"shield", "dodge", "switch", "hurt", "death", "respawn", "heal", "potion",
	"pickup", "coin", "item_gain", "level_up", "slime_hop", "boss_roar",
	"boss_hit", "boss_defeat", "gear_volley", "drone_alert", "drone_shot",
	"fishing_cast", "fishing_catch", "fish_escape", "train_whistle",
	"chapter_complete",
]


func check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("FAIL: " + msg)
		errors += 1
	else:
		print("[PASS] ", msg)


func has_cue(audio, cue: String) -> bool:
	if audio == null:
		return false
	return Array(audio.get("sfx_history")).has(cue)


func _initialize() -> void:
	var packed = load("res://Scenes/World/MossbrookPlayable.tscn")
	if packed == null:
		push_error("Cannot load MossbrookPlayable.tscn")
		quit(1)
		return
	world = packed.instantiate()
	root.add_child(world)


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 4:
		run_tests()
		world.queue_free()
	elif frames == 6:
		if errors > 0:
			print("SMOKE TEST FAILED WITH ", errors, " ERROR(S)")
			quit(1)
		else:
			print("ALL SMOKE TESTS PASSED")
			quit(0)
	return false


func run_tests() -> void:
	var player = world.get_node("Objects/Player")
	var pump = world.get_node("Objects/PumpStation")
	var combat = world.get_node("CombatManager")
	var interior = world.get_node("InteriorSystem")
	var companion = world.get_node("CompanionSystem")
	var ch2 = world.get_node("ChapterTwo")
	var ch3 = world.get_node("ChapterThree")
	var director = world.get_node("GameDirector")
	var village = world.get_node("VillageRPG")
	var audio = get_first_node_in_group("audio_manager")

	# 0. Audio assets & boot state
	check(audio != null, "AudioManager registered in audio_manager group")
	var all_music := audio != null
	var all_sfx := audio != null
	if audio != null:
		for track in EXPECTED_MUSIC:
			if not bool(audio.call("has_music", track)):
				all_music = false
		for sfx_name in EXPECTED_SFX:
			if not bool(audio.call("has_sfx", sfx_name)):
				all_sfx = false
	check(all_music, "All %d music tracks load" % EXPECTED_MUSIC.size())
	check(all_sfx, "All %d SFX assets load" % EXPECTED_SFX.size())
	check(audio != null and not bool(audio.call("has_sfx", "missing_sfx_xyz")), "Unknown SFX names are rejected")
	check(audio != null and str(audio.get("current_music")) == "title", "Title music active at boot")

	# 1. Initial enemies spawned
	var enemies := get_nodes_in_group("enemies")
	check(enemies.size() == 12, "Spawned 12 initial slimes (got %d)" % enemies.size())

	# 2. Start game and test Pump Station + Terminal + Boss
	director.call("start_game")
	check(int(director.get("screen")) == 1, "Game started into PLAYING state")
	check(not bool(player.get_meta("on_title_screen", true)), "Title screen flag cleared")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "mossbrook", "Mossbrook theme after starting game")
		check(has_cue(audio, "ui_confirm"), "Starting game played ui_confirm")

	pump.call("repair")
	check(bool(pump.get("repaired")), "Pump station repaired")
	check(has_cue(audio, "pump_repair"), "Repairing pump played pump_repair")

	village.call("talk_to_bruno")
	check(bool(village.get("bruno_rewarded")), "Bruno rewarded player after pump repair")

	director.call("interact_terminal")
	check(bool(director.get("boss_spawned")), "Guardian MK-01 spawned from terminal")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "boss_guardian", "Guardian boss theme during MK-01 fight")
		check(has_cue(audio, "boss_roar"), "Boss spawn played boss_roar")
	var boss = director.get("active_boss")
	check(is_instance_valid(boss), "Boss instance active")
	if is_instance_valid(boss):
		boss.call("take_damage", 999, player.global_position)
	check(bool(director.get("chapter_complete")), "Chapter 1 completed upon boss defeat")
	check(int(combat.get("inventory").get("Ancient Core", 0)) == 1, "Ancient Core granted")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "victory", "Victory theme after Chapter 1 boss")
		check(has_cue(audio, "boss_defeat"), "Boss defeat played boss_defeat")
		check(has_cue(audio, "chapter_complete"), "Chapter 1 completion played chapter_complete")
		# Dismiss the victory overlay like pressing Enter, then verify area music resumes.
		director.set("screen", 1)
		paused = false
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "mossbrook", "Mossbrook theme resumes after victory dismiss")

	# 3. Interior chests & crafting
	interior.set("inside", true)
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "interior", "Interior theme while inside a building")
	interior.call("force_exit")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "mossbrook", "Mossbrook theme after leaving interior")
	interior.call("open_chest", "home_chest", "Mushroom", 4)
	check(int(combat.get("inventory").get("Mushroom", 0)) == 5, "Home chest granted 4 mushrooms")
	interior.call("open_chest", "home_chest", "Mushroom", 4)
	check(int(combat.get("inventory").get("Mushroom", 0)) == 5, "Chest cannot be looted twice")

	combat.call("add_item", "Slime Gel", 2)
	var potions_before := int(combat.get("inventory").get("Healing Potion", 0))
	interior.call("craft_potion")
	check(int(combat.get("inventory").get("Healing Potion", 0)) == potions_before + 1, "Crafted healing potion")

	combat.call("add_item", "Toxic Gel", 1)
	var scrap_before := int(combat.get("inventory").get("Metal Scrap", 0))
	interior.call("recycle_materials")
	check(int(combat.get("inventory").get("Metal Scrap", 0)) == scrap_before + 2, "Recycled toxic gel into metal scrap")

	# 4. Chapter 2 lab entry + Luma unlock + character switching + EnergyPulse
	ch2.call("enter_laboratory")
	check(bool(ch2.get("inside_lab")), "Entered Underground Station 07 lab")
	check(bool(player.get_meta("inside_lab", false)), "Player inside_lab metadata set")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "lab", "Station 07 lab theme while inside lab")

	ch2.call("on_device_activated", "generator")
	check(bool(ch2.get("generator_repaired")), "Generator repaired")

	ch2.call("rescue_luma")
	check(bool(companion.get("luma_unlocked")), "Luma unlocked and joined party")

	companion.call("switch_character")
	check(bool(companion.call("is_luma")), "Switched active character to Luma")
	check(bool(companion.call("try_energy_pulse", Vector2.RIGHT)), "Luma fired EnergyPulse")

	# 5. Puzzles unlock security door & spawn drones
	ch2.call("on_device_activated", "relay_a")
	ch2.call("on_device_activated", "relay_b")
	ch2.call("on_device_activated", "switch")
	check(bool(ch2.get("devices")["security_door"].active), "Security door unlocked after puzzles")
	var drone_exists := world.get_node_or_null("Objects/drone_0") != null
	check(drone_exists, "Security drones spawned in hall")

	# 6. Chapter 3 — Vesper City (locked before Archive Key, unlocked after)
	ch2.call("exit_laboratory")
	check(not bool(ch3.call("is_train_unlocked")), "Vesper Express locked without Archive Key")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "mossbrook", "Mossbrook theme after exiting lab")
	combat.call("add_item", "Archive Key", 1)
	check(bool(ch3.call("is_train_unlocked")), "Vesper Express unlocked with Archive Key")

	ch3.call("enter_city")
	check(bool(ch3.get("inside_city")), "Entered Vesper City")
	check(bool(player.get_meta("inside_city", false)), "Player inside_city metadata set")
	check(str(ch3.call("get_district_name")) == "GRAND RAILWAY STATION", "Starts in Grand Railway Station")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "vesper", "Vesper City theme while in city")
		check(has_cue(audio, "train_whistle"), "Entering Vesper City played train_whistle")

	# Night Market crafting & shopping
	combat.call("add_coins", 30)
	combat.call("add_item", "Energy Crystal", 1)
	combat.call("add_item", "Copper Ore", 2)
	var bat_before := int(combat.get("inventory").get("Battery", 0))
	ch3.call("use_market_stall", "stall_battery")
	check(int(combat.get("inventory").get("Battery", 0)) == bat_before + 1, "Crafted Battery at Tinker stall")
	check(has_cue(audio, "craft"), "Tinker stall crafting played craft")

	# Fishing pond
	ch3.call("go_fishing")
	check(float(ch3.get("fish_cooldown")) > 0.0, "Fishing pond triggered catch & cooldown")
	check(has_cue(audio, "fishing_cast"), "Fishing pond played fishing_cast")

	# Factory crates & Nora side quest -> Chrono Wrench
	ch3.call("on_device_activated", "vesper_crate_a")
	ch3.call("on_device_activated", "vesper_crate_b")
	ch3.call("talk_to_nora")
	ch3.call("talk_to_nora")
	check(str(combat.get("weapon_name")) == "Chrono Wrench", "Nora forged Chrono Wrench")

	# Factory Core -> Chronos MK-III boss -> Clock Tower finale
	ch3.call("on_device_activated", "vesper_factory_core")
	var cboss = ch3.get("active_boss")
	check(is_instance_valid(cboss), "Chronos MK-III spawned in Factory")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "boss_chronos", "Chronos boss theme during MK-III fight")
	if is_instance_valid(cboss):
		cboss.call("take_damage", 999, player.global_position)
	check(bool(ch3.get("boss_defeated")), "Chronos MK-III defeated")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "vesper", "Vesper City theme resumes after Chronos defeat")

	ch3.call("on_device_activated", "vesper_tower_relay")
	check(bool(ch3.get("chapter_completed")), "Chapter 3 completed: Clock Tower restored")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "victory", "Victory theme after Chapter 3 completion")

	# 7. Save & load round-trip (saving inside Vesper City returns to Mossbrook Express Platform)
	director.set("save_path", "res://_tmp_smoke_save.cfg")
	director.call("save_game")
	check(has_cue(audio, "save"), "Saving played save cue")
	ch3.call("exit_city")
	check(not bool(ch3.get("inside_city")), "Exited Vesper City back to Mossbrook")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "mossbrook", "Mossbrook theme after exiting Vesper City")

	# Mutate state then reload
	companion.set("luma_unlocked", false)
	ch2.set("chapter_completed", false)
	ch3.set("chapter_completed", false)
	ch3.set("boss_defeated", false)
	director.call("load_game")
	check(bool(companion.get("luma_unlocked")), "Save/load restored Luma unlock")
	check(bool(ch2.get("generator_repaired")), "Save/load restored lab generator")
	check(bool(ch3.get("chapter_completed")), "Save/load restored Chapter 3 completion")
	check(bool(ch3.get("boss_defeated")), "Save/load restored Chronos MK-III defeat")
	check(bool(player.get_meta("opened_chests", {}).get("home_chest", false)), "Save/load restored opened chests")
	check(player.global_position.distance_to(Vector2(732, 868)) < 2.0, "Save/load placed city save outside Express Platform")
	if audio != null:
		check(has_cue(audio, "load"), "Loading played load cue")
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "mossbrook", "Mossbrook theme active after loading outside city")

	# 8. Pause, title return, and overall music coverage
	if audio != null:
		director.call("toggle_pause")
		check(has_cue(audio, "ui_open"), "Pausing played ui_open")
		director.call("toggle_pause")
		check(has_cue(audio, "ui_close"), "Resuming played ui_close")
		director.call("return_to_title")
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "title", "Title theme after returning to title")
		check(has_cue(audio, "ui_cancel"), "Returning to title played ui_cancel")
		var history: Array = audio.get("music_history")
		var visited_all := true
		for track in EXPECTED_MUSIC:
			if not history.has(track):
				visited_all = false
		check(visited_all, "All %d music tracks were selected during the run" % EXPECTED_MUSIC.size())
		check(int(audio.get("music_changes")) >= EXPECTED_MUSIC.size(), "Music changed at least %d times" % EXPECTED_MUSIC.size())
		check(int(audio.get("sfx_played")) >= 30, "At least 30 SFX cues fired during smoke run (got %d)" % int(audio.get("sfx_played")))

	# Clean up test save so player starts fresh
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://_tmp_smoke_save.cfg"))
	paused = false
