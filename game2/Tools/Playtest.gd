extends SceneTree

## Automated end-to-end playtest for Emberfall.
## Drives the real game with simulated keyboard input (no direct calls for player
## actions) to verify the core loop: title -> start -> move -> fight -> walk into
## Whisperwood Wilds -> return -> enter Mira's workshop -> Weapon Bench menu ->
## forge weapons/modules -> X weapon swap -> Luma Tab switch, X module swap and
## Tri-Bolt volley -> pause/resume -> Mossbrook platform guide prompt, locked R
## refusal, Archive Key unlock, Vesper City entry and return mat exit.
##
## Run with a fixed 60 fps timestep so movement and fades are deterministic:
##   godot --headless --fixed-fps 60 --path "E:\Pixel art\game2" --script "res://Tools/Playtest.gd"

var world: Node2D
var player
var combat
var director
var interior
var companion
var wilds
var ch3
var audio
var errors := 0
var checks := 0
var processed_frames := 0


func _process(_delta: float) -> bool:
	processed_frames += 1
	if processed_frames > 3600:
		push_error("PLAYTEST TIMEOUT: playtest did not finish within 60 seconds of game time.")
		print("PLAYTEST FAILED (timeout)")
		quit(1)
		return true
	return false


func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("[PLAYTEST PASS] ", msg)
	else:
		push_error("PLAYTEST FAIL: " + msg)
		errors += 1


func wait(frames: int) -> void:
	for i in frames:
		await process_frame


func wait_until(cond: Callable, max_frames: int = 300) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func send_key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


func tap(code: int) -> void:
	send_key(code, true)
	await wait(2)
	send_key(code, false)
	await wait(2)


func hold(codes: Array, frames: int) -> void:
	for c in codes:
		send_key(c, true)
	await wait(frames)
	for c in codes:
		send_key(c, false)
	await wait(2)


func has_cue(cue: String) -> bool:
	return audio != null and Array(audio.get("sfx_history")).has(cue)


func count_pulses() -> int:
	var n := 0
	for child in world.get_node("Objects").get_children():
		if child.get_script() != null and str(child.get_script().resource_path).ends_with("EnergyPulse.gd"):
			n += 1
	return n


func _initialize() -> void:
	world = load("res://Scenes/World/MossbrookPlayable.tscn").instantiate()
	root.add_child(world)
	call_deferred("run")


func run() -> void:
	await wait(6)
	player = world.get_node("Objects/Player")
	combat = world.get_node("CombatManager")
	director = world.get_node("GameDirector")
	interior = world.get_node("InteriorSystem")
	companion = world.get_node("CompanionSystem")
	wilds = world.get_node("WhisperwoodWilds")
	ch3 = world.get_node("ChapterThree")
	audio = get_first_node_in_group("audio_manager")

	# 1. Title -> Start with Enter
	check(int(director.get("screen")) == 0, "Boots to title screen")
	await tap(KEY_ENTER)
	check(int(director.get("screen")) == 1, "ENTER starts the game from the title screen")

	# 2. Real movement + attack input
	player.global_position = Vector2(800, 608)
	await wait(2)
	await hold([KEY_D], 24)
	check(player.global_position.x > 815.0, "Holding D walks the player east (x=%.1f)" % player.global_position.x)
	check(player.facing_direction.x > 0.9, "Walking east sets facing direction")
	await tap(KEY_SPACE)
	check(float(player.get("attack_timer")) > 0.0, "SPACE triggers a Kai wrench attack")
	check(has_cue("swing"), "Wrench attack played swing SFX")
	await wait(24)

	# 3. Kill a doorstep slime with a real SPACE press
	var doorstep = null
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.get("is_king") != true and e.global_position.x < 1600.0 and e.global_position.y > 700.0 and e.global_position.y < 890.0 and not bool(e.get("dead")):
			doorstep = e
			break
	check(doorstep != null, "Doorstep slime available to fight")
	if doorstep != null:
		player.global_position = doorstep.global_position + Vector2(-16, 0)
		player.velocity = Vector2.ZERO
		await wait(2)
		await hold([KEY_D], 2)
		await tap(KEY_SPACE)
		await wait(4)
		var doorstep_dead := (not is_instance_valid(doorstep)) or bool(doorstep.get("dead"))
		check(doorstep_dead, "SPACE attack kills the doorstep MOSS slime")
		check(int(combat.get("inventory").get("Slime Gel", 0)) >= 1, "Slime kill granted Slime Gel loot")
		check(has_cue("enemy_die"), "Slime death played enemy_die SFX")

	# 4. Walk east through the gate into Whisperwood Wilds
	player.global_position = Vector2(1500, 612)
	player.velocity = Vector2.ZERO
	await wait(3)
	await hold([KEY_SHIFT, KEY_D], 70)
	check(player.global_position.x > 1625.0, "Player walks through the east gate into Whisperwood (x=%.1f)" % player.global_position.x)
	check(bool(wilds.get("in_wilds")), "Entering the gate switches area to Whisperwood Wilds")
	var cam = player.get_node("Camera2D")
	check(cam.limit_right == 2880 and cam.limit_bottom == 960, "Camera limits expand for Whisperwood Wilds")
	await wait(12)
	check(str(audio.get("current_music")) == "wilds", "Wilds music plays after walking in")

	# 5. Kill a wild slime in real time (hold SPACE auto-attack)
	var wild_target = null
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.get("is_king") != true and e.global_position.x >= 1600.0 and e.global_position.y >= 0.0 and int(e.get("max_health")) == 2 and not bool(e.get("dead")):
			wild_target = e
			break
	check(wild_target != null, "Wild slime available in Whisperwood")
	if wild_target != null:
		player.global_position = wild_target.global_position + Vector2(-18, 0)
		player.velocity = Vector2.ZERO
		await wait(2)
		await hold([KEY_D], 2)
		await hold([KEY_SPACE], 14)
		await wait(4)
		var wild_dead := (not is_instance_valid(wild_target)) or bool(wild_target.get("dead"))
		check(wild_dead, "Holding SPACE kills a wild MOSS slime")
	# Walk back west into Mossbrook
	player.global_position = Vector2(1680, 612)
	player.velocity = Vector2.ZERO
	await wait(2)
	await hold([KEY_SHIFT, KEY_A], 70)
	check(player.global_position.x < 1585.0, "Player walks back west into Mossbrook (x=%.1f)" % player.global_position.x)
	check(not bool(wilds.get("in_wilds")), "Leaving the gate returns to Mossbrook")
	check(cam.limit_right == 1600 and cam.limit_bottom == 1200, "Camera limits restore in Mossbrook")
	await wait(12)
	check(str(audio.get("current_music")) == "mossbrook", "Mossbrook music resumes after walking back")

	# 6. Enter Mira's workshop with R, use the Weapon Bench menu with real keys
	combat.call("add_item", "Metal Scrap", 30)
	combat.call("add_item", "Energy Crystal", 10)
	combat.call("add_coins", 300)
	player.global_position = Vector2(1184, 430)
	player.velocity = Vector2.ZERO
	await wait(3)
	await tap(KEY_R)
	var entered: bool = await wait_until(func() -> bool: return bool(interior.get("inside")) and not bool(interior.get("transitioning")), 240)
	check(entered, "R at Mira's workshop door enters the workshop")
	check(bool(player.get_meta("inside_building", false)), "inside_building meta set in workshop")
	player.global_position = Vector2(0 + 384, 1400 + 226)
	player.velocity = Vector2.ZERO
	await wait(3)
	await tap(KEY_R)
	check(bool(interior.get("weapon_bench_open")), "R at the Weapon Bench opens the forge menu")
	check(bool(player.get("input_locked")), "Player input locks while the bench menu is open")
	await tap(KEY_DOWN)
	await tap(KEY_DOWN)
	await tap(KEY_DOWN)
	check(int(interior.get("weapon_bench_index")) == 3, "DOWN navigates the bench menu to Tri-Bolt Prism")
	await tap(KEY_ENTER)
	check(bool(companion.call("has_module", "tri_bolt")), "ENTER forges the Tri-Bolt Prism module")
	await tap(KEY_UP)
	await tap(KEY_UP)
	await tap(KEY_UP)
	check(int(interior.get("weapon_bench_index")) == 0, "UP navigates the bench menu back to Spark Baton")
	await tap(KEY_ENTER)
	check(bool(combat.call("has_weapon", "spark_baton")), "ENTER forges the Spark Baton weapon")
	check(str(combat.get("weapon_name")) == "Spark Baton", "Forged Spark Baton auto-equips")
	await tap(KEY_ESCAPE)
	check(not bool(interior.get("weapon_bench_open")), "ESC closes the Weapon Bench menu")
	check(not bool(player.get("input_locked")), "Closing the bench unlocks player input")
	player.global_position = Vector2(0 + 240, 1400 + 228)
	await wait(3)
	await tap(KEY_R)
	var exited: bool = await wait_until(func() -> bool: return not bool(interior.get("inside")) and not bool(interior.get("transitioning")), 240)
	check(exited, "R at the exit leaves the workshop")
	check(not bool(player.get_meta("inside_building", false)), "inside_building meta cleared after leaving")

	# 7. X swaps Kai's weapons (real key)
	check(str(combat.get("equipped_weapon")) == "spark_baton", "Spark Baton equipped before swap")
	await tap(KEY_X)
	check(str(combat.get("equipped_weapon")) == "rusty_wrench", "X cycles Kai's equipped weapon to Rusty Wrench")
	check(int(combat.get("weapon_damage")) == 2, "Weapon damage updates after swap")
	check(has_cue("switch"), "Weapon swap played switch SFX")
	await tap(KEY_X)
	check(str(combat.get("equipped_weapon")) == "spark_baton", "X cycles back to Spark Baton")

	# 8. Luma: unlock, Tab switch, X module swap, Tri-Bolt volley via SPACE
	companion.call("unlock_luma")
	await wait(2)
	await tap(KEY_TAB)
	check(bool(companion.call("is_luma")), "TAB switches to Luma after unlocking")
	check(str(companion.get("equipped_module")) == "tri_bolt", "Forged Tri-Bolt Prism auto-equipped for Luma")
	await tap(KEY_X)
	check(str(companion.get("equipped_module")) == "pulse", "X cycles Luma's module to Energy Pulse")
	await tap(KEY_X)
	check(str(companion.get("equipped_module")) == "tri_bolt", "X cycles Luma's module back to Tri-Bolt Prism")
	companion.set("energy", 100.0)
	await wait(2)
	var before := count_pulses()
	await tap(KEY_SPACE)
	await wait(2)
	check(count_pulses() - before == 3, "SPACE fires a 3-bolt Tri-Bolt Prism volley as Luma")
	check(is_equal_approx(float(player.get("attack_cooldown")), 0.40), "Tri-Bolt Prism attack uses 0.40s cooldown")
	check(has_cue("luma_tri"), "Tri-Bolt Prism volley played luma_tri SFX")
	await wait(36)
	await tap(KEY_TAB)
	check(not bool(companion.call("is_luma")), "TAB switches back to Kai")

	# 9. Pause and resume with P
	await wait(4)
	await tap(KEY_P)
	check(int(director.get("screen")) == 2 and paused, "P pauses the game")
	await tap(KEY_P)
	check(int(director.get("screen")) == 1 and not paused, "P resumes the game")

	# 10. Chapter 3 guide rails: locked Express platform, unlock with Archive Key, return mat
	player.global_position = Vector2(732, 830)
	player.velocity = Vector2.ZERO
	await wait(3)
	check(bool(ch3.call("is_near_platform")), "Standing 48px below the booth is inside the platform prompt radius")
	check(str(ch3.call("current_prompt")) == "[R] Locked — Recover Archive Key in Station 07", "Mossbrook platform shows locked guide prompt")
	await tap(KEY_R)
	check(not bool(ch3.get("inside_city")), "R at the locked Express platform does not board the train")
	check(str(ch3.get("message")) == "Express train locked! Recover the Archive Key from Station 07 first.", "Locked Express platform explains the Archive Key requirement")
	combat.call("add_item", "Archive Key", 1)
	await wait(2)
	check(str(ch3.call("current_prompt")) == "[R] Board Train to Vesper City", "Archive Key switches the platform prompt to board train")
	await tap(KEY_R)
	check(bool(ch3.get("inside_city")), "R at the unlocked Express platform enters Vesper City")
	check(bool(player.get_meta("inside_city", false)), "inside_city meta set after boarding")
	player.global_position = ChapterThree.CITY_ORIGIN + Vector2(640, 830)
	player.velocity = Vector2.ZERO
	await wait(3)
	check(bool(ch3.call("is_near_return_train")), "Standing on return mat edge is inside the 52px return prompt radius")
	check(str(ch3.call("current_prompt")) == "[R] Return to Mossbrook Village", "Vesper return train shows return prompt")
	await tap(KEY_R)
	check(not bool(ch3.get("inside_city")), "R on the return mat exits Vesper City")
	check(str(ch3.get("message")) == "Arrived back at Mossbrook Village.", "Return mat arrives back in Mossbrook")
	check(str(ch3.call("current_prompt")) == "[R] Board Train to Vesper City", "Back in Mossbrook the unlocked platform prompt is visible")

	# 11. Whitepeak Quarry side map: gate prompt, E to enter, lift prompt, E to return
	var quarry = world.get_node("WhitepeakQuarry")
	player.global_position = Vector2(1600 + 1150, 176)
	player.velocity = Vector2.ZERO
	await wait(4)
	check(str(wilds.call("current_quarry_prompt")) == "[E] Enter Whitepeak Quarry", "Whisperwood mine gate shows the Quarry enter prompt")
	await tap(KEY_E)
	check(bool(quarry.call("is_player_in_quarry")), "E at the mine gate enters Whitepeak Quarry")
	check(player.global_position.distance_to(WhitepeakQuarry.ORIGIN + WhitepeakQuarry.ENTRY_LOCAL) < 4.0, "Quarry lift places the player at the Quarry entrance")
	check(str(quarry.call("current_prompt")) == "[E] Return to Whisperwood", "Quarry lift shows the return prompt")
	audio.call("refresh_music")
	check(str(audio.get("current_music")) == "quarry", "Quarry music plays inside Whitepeak Quarry")
	await tap(KEY_E)
	check(not bool(quarry.call("is_player_in_quarry")), "E at the Quarry lift returns to Whisperwood Wilds")
	check(bool(wilds.call("is_player_in_wilds")), "Returning from the Quarry lands in Whisperwood Wilds")
	audio.call("refresh_music")
	check(str(audio.get("current_music")) == "wilds", "Wilds music resumes after leaving the Quarry")

	await wait(4)
	print("PLAYTEST CHECKS: %d, ERRORS: %d" % [checks, errors])
	if errors > 0:
		print("PLAYTEST FAILED")
		quit(1)
	else:
		print("ALL PLAYTEST CHECKS PASSED")
		quit(0)
