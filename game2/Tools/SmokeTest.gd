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
	"wilds",
	"quarry",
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
	"spark_zap", "lance_thrust", "maul_slam", "boomerang_throw", "luma_beam", "luma_tri",
	"shield", "dodge", "switch", "hurt", "death", "respawn", "heal", "potion",
	"pickup", "coin", "item_gain", "level_up", "slime_hop", "boss_roar",
	"boss_hit", "boss_defeat", "gear_volley", "drone_alert", "drone_shot",
	"fishing_cast", "fishing_catch", "fish_escape", "train_whistle",
	"chapter_complete", "frost_pick", "wisp_shot", "golem_slam",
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
	var quarry = world.get_node("WhitepeakQuarry")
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

	# 1. Initial enemies spawned (14 in Mossbrook + 10 in Whisperwood + Slime King
	#    + 3 Frost Slimes, 4 Frost Wisps and the Crystal Golem in Whitepeak Quarry)
	var enemies := get_nodes_in_group("enemies")
	check(enemies.size() == 33, "Spawned 33 initial enemies (got %d)" % enemies.size())

	# 2. Start game and test Pump Station + Terminal + Boss
	director.call("start_game")
	check(int(director.get("screen")) == 1, "Game started into PLAYING state")
	check(not bool(player.get_meta("on_title_screen", true)), "Title screen flag cleared")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "mossbrook", "Mossbrook theme after starting game")
		check(has_cue(audio, "ui_confirm"), "Starting game played ui_confirm")

	# 1b. Combat rebalance: starter wrench, slime HP, doorstep slimes, real kill
	check(int(combat.get("weapon_damage")) == 2, "Starter Rusty Wrench deals 2 damage")
	check(int(combat.get("inventory").get("Healing Potion", 0)) == 3, "Player starts with 3 Healing Potions")
	var doorstep_slimes: Array = []
	var moss_slimes := 0
	for e in enemies:
		if not is_instance_valid(e) or e.get("is_king") == true:
			continue
		if e.global_position.x < 1600.0:
			if int(e.get("max_health")) == 2:
				moss_slimes += 1
			if e.global_position.y > 700.0 and e.global_position.y < 890.0:
				doorstep_slimes.append(e)
	check(doorstep_slimes.size() == 2, "Two doorstep slimes wait near the south bridge (got %d)" % doorstep_slimes.size())
	check(moss_slimes >= 2, "MOSS slimes now have 2 HP")
	if doorstep_slimes.size() > 0:
		var target_slime = doorstep_slimes[0]
		var xp_before := int(combat.get("experience"))
		var gel_before := int(combat.get("inventory").get("Slime Gel", 0))
		player.global_position = target_slime.global_position + Vector2(-14, 0)
		player.facing_direction = Vector2.RIGHT
		player.set("attack_timer", 0.0)
		player.call("attack")
		check(int(target_slime.get("health")) == 0 and bool(target_slime.get("dead")), "One 2-damage wrench swing kills a MOSS slime")
		check(int(combat.get("experience")) >= xp_before + 15, "Killing a slime grants XP")
		check(int(combat.get("inventory").get("Slime Gel", 0)) == gel_before + 1, "Killing a slime drops Slime Gel")
		check(has_cue(audio, "enemy_die"), "Slime death played enemy_die")
	player.set("attack_timer", 0.0)
	player.global_position = Vector2(800, 608)

	# 1c. Whisperwood Wilds — second outdoor map east of Mossbrook
	var wilds = world.get_node_or_null("WhisperwoodWilds")
	check(wilds != null, "WhisperwoodWilds node exists")
	var wilds_regular := 0
	var wilds_king = null
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.global_position.x >= 1600.0 and e.global_position.y >= 0.0:
			if e.get("is_king") == true:
				wilds_king = e
			else:
				wilds_regular += 1
	check(wilds_regular == 10, "Whisperwood spawned 10 wild slimes (got %d)" % wilds_regular)
	check(wilds_king != null, "Slime King mini-boss spawned in Whisperwood")
	if wilds_king != null:
		check(int(wilds_king.get("max_health")) == 16, "Slime King has 16 HP")
	if wilds != null:
		player.global_position = Vector2(1700, 612)
		wilds.call("_process", 0.0)
		check(bool(wilds.get("in_wilds")), "Entering the east gate marks player in Whisperwood Wilds")
		var cam = player.get_node("Camera2D")
		check(cam.limit_right == 2880 and cam.limit_bottom == 960, "Camera expands to cover Whisperwood Wilds")
		if audio != null:
			audio.call("refresh_music")
			check(str(audio.get("current_music")) == "wilds", "Whisperwood Wilds theme plays in the wilds")
		check(not bool(wilds.call("open_rail_chest")), "Old Rail Chest stays locked while Slime King lives")
		if wilds_king != null:
			wilds_king.call("take_damage", 999, player.global_position)
		check(bool(wilds.get("king_defeated")), "Slime King defeat completes the Whisperwood goal")
		check(int(combat.get("inventory").get("Slime Crown", 0)) == 1, "Slime King grants Slime Crown")
		player.global_position = Vector2(1600 + 1136, 486)
		check(bool(wilds.call("open_rail_chest")), "Old Rail Chest opens after Slime King defeat")
		check(str(combat.get("weapon_name")) == "Railbreaker Wrench" and int(combat.get("weapon_damage")) == 3, "Old Rail Chest grants Railbreaker Wrench (3 DMG)")
		check(bool(combat.call("has_weapon", "rusty_wrench")) and bool(combat.call("has_weapon", "railbreaker_wrench")), "Railbreaker unlocks into owned weapon collection")
		check(Array(combat.get("owned_weapons")).size() == 2, "Owned weapons holds Rusty + Railbreaker")
		check(not bool(wilds.call("open_rail_chest")), "Old Rail Chest cannot be opened twice")
		player.global_position = Vector2(800, 608)
		wilds.call("_process", 0.0)
		check(not bool(wilds.get("in_wilds")), "Returning to Mossbrook leaves Whisperwood Wilds")
		check(cam.limit_right == 1600 and cam.limit_bottom == 1200, "Camera limits restore in Mossbrook")
		if audio != null:
			audio.call("refresh_music")
			check(str(audio.get("current_music")) == "mossbrook", "Mossbrook theme resumes after leaving the wilds")

	# 1d. Whitepeak Quarry — optional side map north of Whisperwood Wilds
	check(quarry != null, "WhitepeakQuarry node exists")
	var quarry_wisps := 0
	var quarry_frost_slimes := 0
	var quarry_golem = null
	for e in enemies:
		if not is_instance_valid(e) or e.global_position.y >= 0.0:
			continue
		if e.is_in_group("boss"):
			quarry_golem = e
		elif e.get("slime_type") != null:
			quarry_frost_slimes += 1
		else:
			quarry_wisps += 1
	check(quarry_wisps == 4, "Whitepeak Quarry spawned 4 Frost Wisps (got %d)" % quarry_wisps)
	check(quarry_frost_slimes == 3, "Whitepeak Quarry spawned 3 Frost Slimes (got %d)" % quarry_frost_slimes)
	check(quarry_golem != null, "Crystal Golem spawned in Whitepeak Quarry")
	if quarry_golem != null:
		check(int(quarry_golem.get("max_health")) == 30, "Crystal Golem has 30 HP")
	player.global_position = Vector2(1600 + 1150, 176)
	wilds.call("_process", 0.0)
	check(str(wilds.call("current_quarry_prompt")) == "[E] Enter Whitepeak Quarry", "Whisperwood mine gate shows the Quarry enter prompt")
	check(bool(wilds.call("is_player_in_wilds")), "Standing at the Quarry gate is still inside Whisperwood")
	var xp_before_quarry := int(combat.get("experience"))
	quarry.call("enter_quarry")
	check(bool(quarry.call("is_player_in_quarry")), "enter_quarry marks the player inside Whitepeak Quarry")
	check(player.global_position.distance_to(WhitepeakQuarry.ORIGIN + WhitepeakQuarry.ENTRY_LOCAL) < 2.0, "enter_quarry places the player on the lift")
	check(not bool(wilds.call("is_player_in_wilds")), "Whisperwood no longer counts the player as in the Wilds while in the Quarry")
	check(str(quarry.call("current_prompt")) == "[E] Return to Whisperwood", "Quarry lift shows the return prompt")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "quarry", "Quarry theme plays inside Whitepeak Quarry")
	player.global_position = WhitepeakQuarry.ORIGIN + WhitepeakQuarry.CHEST_LOCAL + Vector2(0, 30)
	check(not bool(quarry.call("open_crystal_chest")), "Crystal Chest stays sealed while the Crystal Golem lives")
	player.global_position = WhitepeakQuarry.ORIGIN + WhitepeakQuarry.GOLEM_LOCAL + Vector2(0, 96)
	quarry.call("_process", 0.0)
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "boss_guardian", "Boss theme starts when approaching the Crystal Golem")
	check(str(director.get("message")).begins_with("CRYSTAL GOLEM awakens!"), "Approaching the Golem shows its warning message")
	if quarry_golem != null:
		quarry_golem.call("take_damage", 999, player.global_position)
	check(bool(quarry.get("golem_defeated")), "Crystal Golem defeat completes the Quarry encounter")
	check(int(combat.get("experience")) > xp_before_quarry, "Crystal Golem grants XP")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "quarry", "Quarry theme resumes after the Golem is defeated")
	player.global_position = WhitepeakQuarry.ORIGIN + WhitepeakQuarry.CHEST_LOCAL + Vector2(0, 30)
	check(bool(quarry.call("open_crystal_chest")), "Crystal Chest opens after the Crystal Golem is defeated")
	check(str(combat.get("weapon_name")) == "Frostbite Pick" and int(combat.get("weapon_damage")) == 4, "Crystal Chest grants the Frostbite Pick (4 DMG)")
	check(bool(combat.call("has_weapon", "frost_pick")) and Array(combat.get("owned_weapons")).size() == 3, "Frostbite Pick joins the owned weapon collection")
	check(not bool(quarry.call("open_crystal_chest")), "Crystal Chest cannot be opened twice")
	# Frostbite Pick slam: 4 DMG primary + half-damage shockwave on a nearby slime.
	player.global_position = WhitepeakQuarry.ORIGIN + Vector2(640, 500)
	player.facing_direction = Vector2.RIGHT
	combat.call("spawn_enemy", WhitepeakQuarry.ORIGIN + Vector2(664, 500), 0)
	combat.call("spawn_enemy", WhitepeakQuarry.ORIGIN + Vector2(700, 500), 0)
	var pick_a = null
	var pick_b = null
	for e in get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		if e.global_position.distance_to(WhitepeakQuarry.ORIGIN + Vector2(664, 500)) < 2.0:
			pick_a = e
		elif e.global_position.distance_to(WhitepeakQuarry.ORIGIN + Vector2(700, 500)) < 2.0:
			pick_b = e
	player.set("attack_timer", 0.0)
	player.call("attack")
	check(pick_a != null and bool(pick_a.get("dead")), "Frostbite Pick crushes its primary target")
	check(pick_b != null and bool(pick_b.get("dead")), "Frostbite Pick shockwave kills a slime outside the primary hit")
	check(is_equal_approx(float(player.get("attack_cooldown")), 0.46), "Frostbite Pick uses a 0.46s cooldown")
	check(has_cue(audio, "frost_pick"), "Frostbite Pick played the frost_pick SFX")
	player.set("attack_timer", 0.0)
	# Leave through the lift and return to Whisperwood.
	player.global_position = WhitepeakQuarry.ORIGIN + WhitepeakQuarry.ENTRY_LOCAL
	quarry.call("exit_quarry")
	check(not bool(quarry.call("is_player_in_quarry")), "exit_quarry leaves Whitepeak Quarry")
	check(bool(wilds.call("is_player_in_wilds")), "Exiting the Quarry places the player back in Whisperwood Wilds")
	wilds.call("_process", 0.0)
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "wilds", "Wilds theme resumes after leaving the Quarry")
	player.global_position = Vector2(800, 608)
	wilds.call("_process", 0.0)
	quarry.call("_process", 0.0)
	director.call("clear_message")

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
		check(int(boss.get("max_health")) == 24, "Guardian MK-01 rebalanced to 24 HP")
		player.global_position = Vector2(808, 900)
		director.call("_process", 0.0)
		check(bool(director.get("arena_tip_shown")), "Arena tip shown when approaching Guardian MK-01")
		player.global_position = Vector2(800, 608)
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

	# 3b. Weapon Bench, owned weapon swapping, and per-weapon mechanics
	check(int(combat.call("get_weapon_data", "steel_wrench").get("damage", 0)) == 5, "Steel Wrench buffed to 5 DMG")
	interior.call("open_weapon_bench")
	check(bool(interior.get("weapon_bench_open")), "Weapon bench menu opens")
	check(bool(player.get("input_locked")), "Player input locks while weapon bench is open")
	check(not bool(interior.call("forge_weapon", "rail_maul")), "Weapon bench rejects forging without materials")
	combat.call("add_item", "Metal Scrap", 4)
	combat.call("add_coins", 25)
	check(bool(interior.call("forge_weapon", "spark_baton")), "Forged Spark Baton at weapon bench")
	check(bool(combat.call("has_weapon", "spark_baton")), "Spark Baton added to owned weapons")
	check(str(combat.get("weapon_name")) == "Spark Baton" and int(combat.get("weapon_damage")) == 1, "Spark Baton auto-equips with 1 DMG")
	check(not bool(interior.call("forge_weapon", "spark_baton")), "Cannot forge an already owned weapon")
	check(bool(combat.call("cycle_weapon")), "Weapon swap cycles owned weapons")
	check(str(combat.get("weapon_name")) == "Rusty Wrench" and int(combat.get("weapon_damage")) == 2, "Cycling weapons updates equipped name and damage")
	check(has_cue(audio, "switch"), "Swapping weapons played switch cue")
	combat.call("add_item", "Metal Scrap", 20)
	combat.call("add_item", "Energy Crystal", 7)
	combat.call("add_coins", 100)
	check(bool(interior.call("forge_weapon", "signal_lance")), "Forged Signal Lance at weapon bench")
	check(bool(interior.call("forge_weapon", "rail_maul")), "Forged Rail Maul at weapon bench")
	check(bool(interior.call("forge_weapon", "tri_bolt")), "Forged Tri-Bolt Prism module at weapon bench")
	check(bool(companion.call("has_module", "tri_bolt")), "Tri-Bolt Prism added to Luma's owned modules")
	check(str(combat.get("weapon_name")) == "Rail Maul", "Forging a Luma module does not change Kai's equipped weapon")
	interior.call("close_weapon_bench")
	check(not bool(interior.get("weapon_bench_open")) and not bool(player.get("input_locked")), "Weapon bench closes and unlocks player")
	player.set("attack_timer", 0.0)

	# Spark Baton: fast 1 DMG jabs that stun
	combat.call("equip_weapon", "spark_baton")
	combat.call("spawn_enemy", Vector2(812, 606), 0)
	var stun_target = null
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.global_position.distance_to(Vector2(812, 606)) < 2.0:
			stun_target = e
	if stun_target != null:
		# Give the target plenty of HP so it survives one jab for the stun check.
		stun_target.set("max_health", 50)
		stun_target.set("health", 50)
	player.global_position = Vector2(800, 608)
	player.facing_direction = Vector2.RIGHT
	player.set("attack_timer", 0.0)
	player.call("attack")
	check(stun_target != null and int(stun_target.get("health")) < 50, "Spark Baton hits for damage")
	check(stun_target != null and float(stun_target.get("stun_timer")) > 0.0, "Spark Baton stuns slimes on hit")
	if stun_target != null and is_instance_valid(stun_target):
		# Simulate the stun ending: the lockout must block an immediate re-stun.
		stun_target.set("stun_timer", 0.0)
		stun_target.call("apply_stun", 0.55)
		check(float(stun_target.get("stun_timer")) <= 0.0, "Spark Baton cannot chain-stun the same enemy")
		check(float(stun_target.get("stun_lockout")) > 0.0, "Stunned enemy enters stun lockout")
	check(is_equal_approx(float(player.get("attack_cooldown")), 0.16), "Spark Baton uses fast 0.16s cooldown")
	check(has_cue(audio, "spark_zap"), "Spark Baton swing played spark_zap")
	player.set("attack_timer", 0.0)
	if stun_target != null and is_instance_valid(stun_target):
		stun_target.call("take_damage", 99, Vector2.ZERO)

	# Signal Lance: long 76px thrust that kills from outside wrench range
	combat.call("equip_weapon", "signal_lance")
	combat.call("spawn_enemy", Vector2(878, 606), 0)
	var lance_target = null
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.global_position.distance_to(Vector2(878, 606)) < 2.0:
			lance_target = e
	player.global_position = Vector2(800, 608)
	player.facing_direction = Vector2.RIGHT
	player.set("attack_timer", 0.0)
	player.call("attack")
	check(lance_target != null and bool(lance_target.get("dead")), "Signal Lance hits a slime 78px away")
	check(is_equal_approx(float(player.get("attack_cooldown")), 0.36), "Signal Lance uses 0.36s cooldown")
	check(has_cue(audio, "lance_thrust"), "Signal Lance thrust played lance_thrust")
	player.set("attack_timer", 0.0)

	# Rail Maul: slow heavy slam whose shockwave also kills a nearby slime
	combat.call("equip_weapon", "rail_maul")
	combat.call("spawn_enemy", Vector2(824, 606), 0)
	combat.call("spawn_enemy", Vector2(874, 606), 0)
	var maul_a = null
	var maul_b = null
	for e in get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		if e.global_position.distance_to(Vector2(824, 606)) < 2.0:
			maul_a = e
		elif e.global_position.distance_to(Vector2(874, 606)) < 2.0:
			maul_b = e
	player.global_position = Vector2(800, 608)
	player.facing_direction = Vector2.RIGHT
	player.set("attack_timer", 0.0)
	player.call("attack")
	check(maul_a != null and bool(maul_a.get("dead")), "Rail Maul crushes its primary target")
	check(maul_b != null and bool(maul_b.get("dead")), "Rail Maul shockwave kills a slime outside the primary hit")
	check(is_equal_approx(float(player.get("attack_cooldown")), 0.56), "Rail Maul uses slow 0.56s cooldown")
	check(has_cue(audio, "maul_slam"), "Rail Maul swing played maul_slam")
	player.set("attack_timer", 0.0)
	combat.call("equip_weapon", "railbreaker_wrench")

	# 4. Chapter 2 lab entry + Luma unlock + character switching + EnergyPulse
	director.set("message", "Explore Mossbrook!")
	director.set("message_timer", 4.0)
	ch2.call("enter_laboratory")
	check(bool(ch2.get("inside_lab")), "Entered Underground Station 07 lab")
	check(str(director.get("message")) == "" and float(director.get("message_timer")) <= 0.0, "Entering the lab clears the world hint message")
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
	check(str(companion.get("equipped_module")) == "tri_bolt", "Forged Tri-Bolt Prism auto-equipped for Luma")
	check(bool(companion.call("cycle_module")) and str(companion.get("equipped_module")) == "pulse", "Module swap cycles back to Energy Pulse")
	check(bool(companion.call("try_energy_pulse", Vector2.RIGHT)), "Luma fired EnergyPulse")
	check(bool(companion.call("cycle_module")) and str(companion.get("equipped_module")) == "tri_bolt", "Module swap cycles to Tri-Bolt Prism")
	companion.set("energy", 100.0)
	var pulses_before := 0
	for child in world.get_node("Objects").get_children():
		if child.get_script() != null and str(child.get_script().resource_path).ends_with("EnergyPulse.gd"):
			pulses_before += 1
	check(bool(companion.call("try_energy_pulse", Vector2.RIGHT)), "Tri-Bolt Prism fires a volley")
	var pulses_after := 0
	for child in world.get_node("Objects").get_children():
		if child.get_script() != null and str(child.get_script().resource_path).ends_with("EnergyPulse.gd"):
			pulses_after += 1
	check(pulses_after - pulses_before == 3, "Tri-Bolt Prism spawns 3 bolts (got %d)" % (pulses_after - pulses_before))
	check(has_cue(audio, "luma_tri"), "Tri-Bolt Prism volley played luma_tri")
	companion.set("energy", 100.0)
	companion.set("switch_cooldown", 0.0)
	player.set("attack_timer", 0.0)
	companion.call("switch_character")
	check(not bool(companion.call("is_luma")), "Switched active character back to Kai")

	# 5. Puzzles unlock security door & spawn drones
	ch2.call("on_device_activated", "relay_a")
	ch2.call("on_device_activated", "relay_b")
	ch2.call("on_device_activated", "switch")
	check(bool(ch2.get("devices")["security_door"].active), "Security door unlocked after puzzles")
	var drone_exists := world.get_node_or_null("Objects/drone_0") != null
	check(drone_exists, "Security drones spawned in hall")

	# 5b. Chapter 2 guide rails: lab exit and Station 07 elevator prompts
	player.global_position = Vector2(3276, 800)
	check(bool(ch2.call("is_near_lab_exit")), "Lab exit prompt is active near the exit pad")
	check(str(ch2.call("current_prompt_text")) == "[R] Exit to Mossbrook", "Lab exit shows [R] Exit to Mossbrook prompt")
	player.global_position = Vector2(3600, 650)
	check(not bool(ch2.call("is_near_lab_exit")) and str(ch2.call("current_prompt_text")) == "", "Lab exit prompt hides away from the exit pad")

	# 6. Chapter 3 — Vesper City (locked before Archive Key, unlocked after)
	ch2.call("exit_laboratory")
	check(bool(ch2.call("elevator_unlocked")), "Station 07 elevator unlocked after Chapter 1")
	check(bool(ch2.call("is_near_elevator")), "Exiting lab places player inside elevator prompt radius")
	check(str(ch2.call("current_prompt_text")) == "[R] Enter Station 07 Elevator", "Elevator shows unlocked enter prompt")
	player.global_position = Vector2(830, 846)
	check(bool(ch2.call("is_near_elevator")), "Elevator prompt radius reaches 64px")
	director.set("chapter_complete", false)
	check(str(ch2.call("current_prompt_text")) == "[R] Elevator Locked — Restore Railway Power", "Elevator prompt explains locked state without railway power")
	director.set("chapter_complete", true)
	player.global_position = Vector2(790, 846)
	check(not bool(ch2.call("is_near_elevator")) and str(ch2.call("current_prompt_text")) == "", "Elevator prompt hides outside the 64px radius")

	check(not bool(ch3.call("is_train_unlocked")), "Vesper Express locked without Archive Key")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "mossbrook", "Mossbrook theme after exiting lab")
	player.global_position = Vector2(732, 894)
	check(bool(ch3.call("is_near_platform")), "Express platform prompt radius reaches 52px")
	check(str(ch3.call("current_prompt")) == "[R] Locked — Recover Archive Key in Station 07", "Mossbrook platform shows locked guide prompt")
	player.global_position = Vector2(732, 906)
	check(not bool(ch3.call("is_near_platform")) and str(ch3.call("current_prompt")) == "", "Express platform prompt hides outside the 52px radius")
	combat.call("add_item", "Archive Key", 1)
	check(bool(ch3.call("is_train_unlocked")), "Vesper Express unlocked with Archive Key")
	player.global_position = Vector2(732, 870)
	check(str(ch3.call("current_prompt")) == "[R] Board Train to Vesper City", "Unlocked platform shows board train prompt")

	director.set("message", "Explore Mossbrook!")
	director.set("message_timer", 4.0)
	ch3.call("enter_city")
	check(bool(ch3.get("inside_city")), "Entered Vesper City")
	check(str(director.get("message")) == "" and float(director.get("message_timer")) <= 0.0, "Entering Vesper City clears the world hint message")
	check(bool(player.get_meta("inside_city", false)), "Player inside_city metadata set")
	check(str(ch3.call("get_district_name")) == "GRAND RAILWAY STATION", "Starts in Grand Railway Station")
	if audio != null:
		audio.call("refresh_music")
		check(str(audio.get("current_music")) == "vesper", "Vesper City theme while in city")
		check(has_cue(audio, "train_whistle"), "Entering Vesper City played train_whistle")
	check(not bool(ch3.call("is_near_return_train")), "Return mat prompt hidden at Vesper station spawn")
	player.global_position = ChapterThree.CITY_ORIGIN + Vector2(640, 830)
	check(bool(ch3.call("is_near_return_train")), "Return mat prompt radius reaches 52px")
	check(str(ch3.call("current_prompt")) == "[R] Return to Mossbrook Village", "Vesper return mat shows return prompt")
	player.global_position = ChapterThree.CITY_ORIGIN + Vector2(640, 822)

	# Night Market crafting & shopping
	combat.call("add_coins", 30)
	combat.call("add_item", "Energy Crystal", 1)
	combat.call("add_item", "Copper Ore", 2)
	var bat_before := int(combat.get("inventory").get("Battery", 0))
	ch3.call("use_market_stall", "stall_battery")
	check(int(combat.get("inventory").get("Battery", 0)) == bat_before + 1, "Crafted Battery at Tinker stall")
	check(has_cue(audio, "craft"), "Tinker stall crafting played craft")

	# Gear Boomerang at the Tinker stall (Battery + Energy Crystal + 45g)
	combat.call("add_item", "Battery", 1)
	combat.call("add_item", "Energy Crystal", 1)
	combat.call("add_coins", 45)
	ch3.call("use_market_stall", "stall_boomerang")
	check(bool(combat.call("has_weapon", "gear_boomerang")), "Tinker stall unlocks Gear Boomerang")
	check(str(combat.get("weapon_name")) == "Gear Boomerang" and int(combat.get("weapon_damage")) == 2, "Gear Boomerang equips with 2 DMG")

	# Fire the boomerang at two slimes lined up ahead and step the projectile
	player.global_position = Vector2(800, 708)
	player.facing_direction = Vector2.RIGHT
	combat.call("spawn_enemy", Vector2(840, 706), 0)
	combat.call("spawn_enemy", Vector2(890, 706), 0)
	var boom_a = null
	var boom_b = null
	for e in get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		if e.global_position.distance_to(Vector2(840, 706)) < 2.0:
			boom_a = e
		elif e.global_position.distance_to(Vector2(890, 706)) < 2.0:
			boom_b = e
	player.set("attack_timer", 0.0)
	player.call("attack")
	check(has_cue(audio, "boomerang_throw"), "Gear Boomerang throw played boomerang_throw")
	var boomerang = world.get_node("Objects").get_node_or_null("GearBoomerang")
	check(boomerang != null, "Gear Boomerang projectile spawned on attack")
	if boomerang != null:
		for step in 240:
			if not is_instance_valid(boomerang) or boomerang.is_queued_for_deletion():
				break
			boomerang.call("_physics_process", 1.0 / 60.0)
	check(boom_a != null and bool(boom_a.get("dead")) and boom_b != null and bool(boom_b.get("dead")), "Gear Boomerang hits both slimes on its flight")
	check(not is_instance_valid(boomerang) or boomerang.is_queued_for_deletion(), "Gear Boomerang returns to the player and despawns")
	check(is_equal_approx(float(player.get("attack_cooldown")), 0.42), "Gear Boomerang uses 0.42s cooldown")
	player.set("attack_timer", 0.0)

	# Prism Beam at the Tinker stall (1 Battery + 2 Energy Crystal + 50g)
	combat.call("add_item", "Battery", 1)
	combat.call("add_item", "Energy Crystal", 2)
	combat.call("add_coins", 50)
	ch3.call("use_market_stall", "stall_luma")
	check(bool(companion.call("has_module", "prism_beam")), "Tinker stall unlocks Prism Beam module")
	check(str(companion.get("equipped_module")) == "prism_beam", "Prism Beam auto-equips for Luma")

	# Switch to Luma and fire a piercing beam through two aligned slimes
	companion.set("switch_cooldown", 0.0)
	player.set("attack_timer", 0.0)
	companion.call("switch_character")
	check(bool(companion.call("is_luma")), "Switched to Luma for Prism Beam test")
	companion.set("energy", 100.0)
	player.global_position = Vector2(800, 760)
	player.facing_direction = Vector2.RIGHT
	combat.call("spawn_enemy", Vector2(840, 758), 0)
	combat.call("spawn_enemy", Vector2(900, 758), 0)
	var pierce_a = null
	var pierce_b = null
	for e in get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		if e.global_position.distance_to(Vector2(840, 758)) < 2.0:
			pierce_a = e
		elif e.global_position.distance_to(Vector2(900, 758)) < 2.0:
			pierce_b = e
	var objects_node = world.get_node("Objects")
	var existing_pulses := {}
	for child in objects_node.get_children():
		if child.get_script() != null and str(child.get_script().resource_path).ends_with("EnergyPulse.gd"):
			existing_pulses[child.get_instance_id()] = true
	player.set("attack_timer", 0.0)
	player.call("attack")
	check(has_cue(audio, "luma_beam"), "Prism Beam fired with luma_beam cue")
	check(is_equal_approx(float(player.get("attack_cooldown")), 0.55), "Prism Beam uses 0.55s cooldown")
	var beam = null
	for child in objects_node.get_children():
		if child.get_script() != null and str(child.get_script().resource_path).ends_with("EnergyPulse.gd") and not existing_pulses.has(child.get_instance_id()):
			beam = child
	check(beam != null, "Prism Beam projectile spawned")
	if beam != null:
		check(bool(beam.get("pierce")), "Prism Beam projectile has pierce enabled")
		# Exercise the projectile's hit handler directly (fresh bodies are not in
		# the physics broadphase until the next physics step).
		beam.call("_hit_target", pierce_a, player.global_position)
		beam.call("_hit_target", pierce_a, player.global_position)
		beam.call("_hit_target", pierce_b, player.global_position)
		beam.call("queue_free")
	check(pierce_a != null and bool(pierce_a.get("dead")) and pierce_b != null and bool(pierce_b.get("dead")), "Prism Beam pierces and kills two aligned slimes")
	player.set("attack_timer", 0.0)
	companion.set("switch_cooldown", 0.0)
	companion.call("switch_character")
	check(not bool(companion.call("is_luma")), "Switched back to Kai after Prism Beam test")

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
	check(str(ch3.call("current_prompt")) == "[R] Board Train to Vesper City", "Exiting city places player at unlocked Express platform prompt")

	# Mutate state then reload
	companion.set("luma_unlocked", false)
	ch2.set("chapter_completed", false)
	ch3.set("chapter_completed", false)
	ch3.set("boss_defeated", false)
	if wilds != null:
		wilds.set("king_defeated", false)
		wilds.set("chest_opened", false)
	if quarry != null:
		quarry.set("visited", false)
		quarry.set("golem_defeated", false)
		quarry.set("chest_opened", false)
	companion.set("equipped_module", "pulse")
	director.call("load_game")
	check(bool(companion.get("luma_unlocked")), "Save/load restored Luma unlock")
	check(Array(companion.get("owned_modules")).size() == 3, "Save/load restored all 3 Luma modules")
	check(str(companion.get("equipped_module")) == "prism_beam", "Save/load restored equipped Luma module")
	if wilds != null:
		check(bool(wilds.get("king_defeated")) and bool(wilds.get("chest_opened")), "Save/load restored Whisperwood Wilds progress")
	if quarry != null:
		check(bool(quarry.get("visited")) and bool(quarry.get("golem_defeated")) and bool(quarry.get("chest_opened")), "Save/load restored Whitepeak Quarry progress")
	check(bool(ch2.get("generator_repaired")), "Save/load restored lab generator")
	check(bool(ch3.get("chapter_completed")), "Save/load restored Chapter 3 completion")
	check(bool(ch3.get("boss_defeated")), "Save/load restored Chronos MK-III defeat")
	check(bool(player.get_meta("opened_chests", {}).get("home_chest", false)), "Save/load restored opened chests")
	check(Array(combat.get("owned_weapons")).size() == 8, "Save/load restored all 8 owned weapons")
	check(bool(combat.call("has_weapon", "spark_baton")) and bool(combat.call("has_weapon", "gear_boomerang")), "Save/load kept crafted weapons in collection")
	check(bool(combat.call("has_weapon", "frost_pick")), "Save/load kept the Frostbite Pick in the collection")
	check(str(combat.get("equipped_weapon")) == "chrono_wrench" and int(combat.get("weapon_damage")) == 6, "Save/load kept Chrono Wrench equipped")
	check(bool(combat.call("cycle_weapon")) and str(combat.get("weapon_name")) == "Rusty Wrench", "Weapon swap wraps around after load")
	combat.call("equip_weapon", "chrono_wrench")
	check(player.global_position.distance_to(Vector2(732, 868)) < 2.0, "Save/load placed city save outside Express Platform")
	check(str(ch3.call("current_prompt")) == "[R] Board Train to Vesper City", "Loaded Mossbrook save shows unlocked Express prompt")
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

	# 9. Settings panel, audio buses, persistence
	var settings = get_first_node_in_group("settings_manager")
	check(settings != null, "SettingsManager registered in settings_manager group")
	check(director.get("settings_manager") == settings, "GameDirector references SettingsManager")
	check(audio != null and audio.music_player.bus == "Music", "Music player routed to Music bus")
	var all_sfx_on_bus: bool = audio != null and not audio.sfx_players.is_empty()
	if audio != null:
		for p in audio.sfx_players:
			if p.bus != "SFX":
				all_sfx_on_bus = false
	check(all_sfx_on_bus, "All pooled SFX players routed to SFX bus")
	check(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("SFX") >= 0, "Music and SFX buses exist")

	if settings != null and audio != null:
		settings.set("settings_path", "res://_tmp_smoke_settings.cfg")
		settings.call("reset_defaults")
		check(is_equal_approx(float(settings.get("music_volume")), 0.8), "Default music volume is 0.8")
		check(is_equal_approx(settings.call("get_music_bus_db"), linear_to_db(0.8)), "Music bus dB matches default volume")

		# Open settings from title screen
		director.call("return_to_title")
		director.call("open_settings", 0)
		check(int(director.get("screen")) == 4, "Settings opened from title screen")
		check(int(director.call("get_effective_screen")) == 0, "Settings opened from title reports title as effective screen")
		check(bool(audio.call("_is_paused")), "AudioManager ducks music while Settings is open")
		check(has_cue(audio, "ui_open"), "Opening Settings played ui_open")

		# Navigate + adjust music volume
		director.call("handle_key", KEY_RIGHT)
		check(is_equal_approx(float(settings.get("music_volume")), 0.9), "RIGHT raises music volume to 0.9")
		check(absf(float(settings.call("get_music_bus_db")) - linear_to_db(0.9)) < 0.01, "Music bus dB updated after volume change")
		check(has_cue(audio, "ui_move"), "Adjusting volume played ui_move")
		director.call("handle_key", KEY_LEFT)
		check(is_equal_approx(float(settings.get("music_volume")), 0.8), "LEFT lowers music volume back to 0.8")

		# SFX volume row
		director.call("handle_key", KEY_DOWN)
		check(int(director.get("settings_index")) == 1, "DOWN moves selection to SFX Volume")
		director.call("handle_key", KEY_LEFT)
		check(is_equal_approx(float(settings.get("sfx_volume")), 0.7), "LEFT lowers SFX volume to 0.7")
		check(absf(float(settings.call("get_sfx_bus_db")) - linear_to_db(0.7)) < 0.01, "SFX bus dB updated after volume change")

		# Music mute toggle
		director.call("handle_key", KEY_DOWN)
		check(int(director.get("settings_index")) == 2, "DOWN moves selection to Music Mute")
		director.call("handle_key", KEY_ENTER)
		check(bool(settings.get("music_muted")), "ENTER toggles Music Mute on")
		check(bool(settings.call("is_music_bus_muted")), "Music bus muted in AudioServer")
		check(has_cue(audio, "ui_confirm"), "Enabling mute played ui_confirm")
		director.call("handle_key", KEY_SPACE)
		check(not bool(settings.get("music_muted")), "SPACE toggles Music Mute off")
		check(not bool(settings.call("is_music_bus_muted")), "Music bus unmuted in AudioServer")
		check(has_cue(audio, "ui_cancel"), "Disabling mute played ui_cancel")

		# SFX mute toggle
		director.call("handle_key", KEY_DOWN)
		director.call("handle_key", KEY_ENTER)
		check(bool(settings.get("sfx_muted")), "SFX Mute enabled")
		check(bool(settings.call("is_sfx_bus_muted")), "SFX bus muted in AudioServer")

		# Fullscreen toggle (headless-safe: flag flips, window untouched)
		director.call("handle_key", KEY_DOWN)
		check(int(director.get("settings_index")) == 4, "DOWN moves selection to Fullscreen")
		director.call("handle_key", KEY_ENTER)
		check(bool(settings.get("fullscreen")), "Fullscreen flag toggled on")
		director.call("handle_key", KEY_ENTER)
		check(not bool(settings.get("fullscreen")), "Fullscreen flag toggled off")

		# Persistence round-trip through ConfigFile
		settings.call("set_music_volume", 0.5)
		check(FileAccess.file_exists("res://_tmp_smoke_settings.cfg"), "Settings file written to disk")
		settings.call("reset_defaults")
		check(is_equal_approx(float(settings.get("music_volume")), 0.8), "Reset returns to defaults")
		check(not bool(settings.get("sfx_muted")), "Reset clears SFX mute")
		settings.call("set_music_volume", 0.5)
		settings.call("set_sfx_muted", true)
		settings.call("reset_defaults")  # clears disk copy to defaults
		# Write custom values then reload them from disk
		settings.call("set_music_volume", 0.4)
		settings.call("set_sfx_muted", true)
		settings.call("set_fullscreen", true)
		settings.set("music_volume", 1.0)
		settings.set("sfx_muted", false)
		settings.set("fullscreen", false)
		check(bool(settings.call("load_settings")), "Settings loaded back from disk")
		check(is_equal_approx(float(settings.get("music_volume")), 0.4), "Persisted music volume restored")
		check(bool(settings.get("sfx_muted")), "Persisted SFX mute restored")
		check(bool(settings.get("fullscreen")), "Persisted fullscreen flag restored")

		# Back row closes Settings and returns to title
		for i in 6:
			if int(director.get("settings_index")) == 5:
				break
			director.call("handle_key", KEY_DOWN)
		director.call("handle_key", KEY_ENTER)
		check(int(director.get("screen")) == 0, "Back row closes Settings to title")
		check(has_cue(audio, "ui_close"), "Closing Settings played ui_close")

		# Open settings from pause keeps game paused and returns to pause
		director.call("start_game")
		director.call("toggle_pause")
		check(int(director.get("screen")) == 2, "Pause screen active")
		director.call("open_settings", 2)
		check(int(director.get("screen")) == 4, "Settings opened from pause")
		check(int(director.call("get_effective_screen")) == 2, "Settings opened from pause reports pause as effective screen")
		director.call("handle_key", KEY_ESCAPE)
		check(int(director.get("screen")) == 2, "ESC closes Settings back to pause")
		check(paused, "Tree remains paused after closing Settings from pause")
		director.call("toggle_pause")
		check(int(director.get("screen")) == 1 and not paused, "Pause resumes gameplay after Settings")
		director.call("return_to_title")

		# Restore real settings file and clean temp files
		settings.call("reset_defaults")
		DirAccess.remove_absolute(ProjectSettings.globalize_path("res://_tmp_smoke_settings.cfg"))
		settings.set("settings_path", settings.DEFAULT_SETTINGS_PATH)
		settings.call("load_settings")

	# Clean up test save so player starts fresh
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://_tmp_smoke_save.cfg"))
	paused = false
