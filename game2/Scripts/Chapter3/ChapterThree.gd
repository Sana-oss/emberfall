extends Node2D
class_name ChapterThree

signal city_entered
signal city_exited
signal chapter_completed_signal
signal city_message(message: String)

const DEVICE_SCRIPT = preload("res://Scripts/Chapter2/IndustrialDevice.gd")
const DRONE_SCRIPT = preload("res://Scripts/Enemies/SecurityDrone.gd")
const BOSS_SCRIPT = preload("res://Scripts/Enemies/ClockworkBoss.gd")
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")

@export var player: CharacterBody2D
@export var objects: Node2D
@export var companion_system: Node
@export var combat_manager: Node
@export var day_night: CanvasModulate
@export var chapter_two: Node

const CITY_ORIGIN := Vector2(4600, 200)
const CITY_SIZE := Vector2(1280, 960)
const PLATFORM_POSITION := Vector2(732, 846)

# Local interactive positions inside Vesper City
const RETURN_TRAIN_POS := Vector2(640, 880)
const PLATFORM_PROMPT_RADIUS := 52.0
const RETURN_TRAIN_RADIUS := 52.0
const FISHING_POND_POS := Vector2(320, 108)
const REST_BENCH_POS := Vector2(990, 690)

const NPC_POSITIONS := {
	"vex": Vector2(500, 825),
	"sable": Vector2(300, 295),
	"nora": Vector2(855, 650),
	"orin": Vector2(920, 110)
}

const MARKET_STALLS := [
	{"id": "stall_potion", "label": "Apothecary: Healing Potion (7g)", "pos": Vector2(70, 250)},
	{"id": "stall_copper", "label": "Minerals: Copper Ore (6g)", "pos": Vector2(175, 250)},
	{"id": "stall_battery", "label": "Tinker: Craft Battery (1 Crystal + 2 Ore)", "pos": Vector2(280, 250)},
	{"id": "stall_noodles", "label": "Noodle Cart: Full Heal (5g)", "pos": Vector2(385, 250)},
	{"id": "stall_boomerang", "label": "Tinker: Gear Boomerang (1 Battery + 1 Crystal + 45g)", "pos": Vector2(490, 250)},
	{"id": "stall_luma", "label": "Tinker: Prism Beam (1 Battery + 2 Crystal + 50g)", "pos": Vector2(595, 250)}
]

const WeaponDB = preload("res://Scripts/Combat/WeaponDatabase.gd")
const LumaDB = preload("res://Scripts/Combat/LumaModuleDatabase.gd")

var inside_city := false
var visited_city := false
var chapter_completed := false

var factory_powered := false
var boss_spawned := false
var boss_defeated := false
var tower_restored := false
var nora_quest_state := 0 # 0=new, 1=collecting 3 Ancient Gear, 2=done

var device_states := {}
var defeated_drones := {}
var devices := {}

var active_boss: Node2D
var boss_hp := 0
var boss_max_hp := 55

var camera_limits := {}
var fish_cooldown := 0.0
var elapsed := 0.0

var message := ""
var message_timer := 0.0
var speaker := ""

var ui_layer: CanvasLayer
var ui: Control
var font: Font

const OUTLINE := Color("#29283B")
const BRASS := Color("#C99242")
const GOLD := Color("#FFD881")
const ENERGY := Color("#65E8D6")
const LOCKED := Color("#A94E3D")


func _ready() -> void:
	font = ThemeDB.fallback_font
	z_index = -1

	if player == null or objects == null:
		push_error("ChapterThree references are missing.")
		return

	build_city_collisions()
	create_devices()
	create_interface()


func create_interface() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "VesperCityUI"
	ui_layer.layer = 20
	add_child(ui_layer)

	ui = Control.new()
	ui.name = "VesperOverlay"
	ui_layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.draw.connect(_draw_ui)


func build_city_collisions() -> void:
	# Outer walls
	create_wall(0, 0, 1280, 16)
	create_wall(0, 944, 1280, 16)
	create_wall(0, 0, 16, 960)
	create_wall(1264, 0, 16, 960)

	# Central fountain collision
	create_wall(614, 396, 52, 48)

	# District dividers with generous doorways
	# Station divider (y=770), wide central gate x=560..720
	create_wall(16, 768, 540, 18)
	create_wall(724, 768, 540, 18)

	# Factory / Apartments low walls leaving plaza passages
	create_wall(556, 530, 18, 90)
	create_wall(556, 690, 18, 80)
	create_wall(706, 530, 18, 90)
	create_wall(706, 690, 18, 80)

	# Market / Clock Tower upper divider
	create_wall(556, 170, 18, 60)
	create_wall(706, 170, 18, 60)

	# Apartment north facade
	create_wall(760, 520, 440, 34)

	# Parked express train body at Grand Railway Station
	create_wall(190, 898, 410, 40)
	create_wall(680, 898, 390, 40)

	# Fishing pond inner barrier
	create_wall(266, 48, 108, 42)


func create_wall(x: float, y: float, w: float, h: float) -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	wall.position = CITY_ORIGIN + Vector2(x + w * 0.5, y + h * 0.5)
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(w, h)
	col.shape = shape
	wall.add_child(col)
	add_child(wall)


func create_devices() -> void:
	add_device("vesper_factory_core", DEVICE_SCRIPT.DeviceType.GENERATOR, Vector2(210, 620))
	add_device("vesper_crate_a", DEVICE_SCRIPT.DeviceType.BREAKABLE_CRATE, Vector2(140, 710))
	add_device("vesper_crate_b", DEVICE_SCRIPT.DeviceType.BREAKABLE_CRATE, Vector2(465, 585))
	add_device("vesper_apt_chest", DEVICE_SCRIPT.DeviceType.TREASURE, Vector2(1180, 660))
	add_device("vesper_tower_relay", DEVICE_SCRIPT.DeviceType.ENERGY_RELAY, Vector2(990, 265))
	add_device("vesper_tower_chest", DEVICE_SCRIPT.DeviceType.TREASURE, Vector2(1185, 255))


func add_device(id: String, type: int, local_pos: Vector2) -> void:
	var device = DEVICE_SCRIPT.new()
	device.device_id = id
	device.device_type = type
	device.name = id
	objects.add_child(device)
	device.global_position = CITY_ORIGIN + local_pos
	device.activated.connect(on_device_activated)
	device.message_requested.connect(show_message)
	devices[id] = device


func is_train_unlocked() -> bool:
	if combat_manager != null:
		var inv: Dictionary = combat_manager.get("inventory")
		if int(inv.get("Archive Key", 0)) > 0:
			return true
	if chapter_two != null and bool(chapter_two.get("chapter_completed")):
		return true
	return false


func _process(delta: float) -> void:
	elapsed += delta
	fish_cooldown = maxf(0.0, fish_cooldown - delta)
	message_timer = maxf(0.0, message_timer - delta)
	queue_redraw()
	if ui != null:
		ui.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(player) or get_tree().paused:
		return
	if not event is InputEventKey:
		return
	if not event.pressed or event.echo:
		return
	if bool(player.get("is_dead")) or bool(player.get_meta("on_title_screen", false)):
		return
	if bool(player.get_meta("inside_building", false)) or bool(player.get_meta("inside_lab", false)):
		return

	if not inside_city:
		if event.keycode == KEY_R and player.global_position.distance_to(PLATFORM_POSITION) <= PLATFORM_PROMPT_RADIUS:
			get_viewport().set_input_as_handled()
			if not is_train_unlocked():
				AudioFX.sfx(get_tree(), "ui_cancel")
				show_message("Express train locked! Recover the Archive Key from Station 07 first.")
				return
			enter_city()
		return

	# Inside Vesper City interactions
	if event.keycode == KEY_E:
		var npc := nearest_npc()
		if not npc.is_empty():
			get_viewport().set_input_as_handled()
			talk_to_npc(npc)
		return

	if event.keycode != KEY_R:
		return

	var local_pos := player.global_position - CITY_ORIGIN

	# Return train
	if local_pos.distance_to(RETURN_TRAIN_POS) <= RETURN_TRAIN_RADIUS:
		get_viewport().set_input_as_handled()
		exit_city()
		return

	# Fishing pond
	if local_pos.distance_to(FISHING_POND_POS) <= 48.0:
		get_viewport().set_input_as_handled()
		go_fishing()
		return

	# Apartment resting bench
	if local_pos.distance_to(REST_BENCH_POS) <= 40.0:
		get_viewport().set_input_as_handled()
		rest_at_apartments()
		return

	# Night Market stalls
	var stall := nearest_stall()
	if not stall.is_empty():
		get_viewport().set_input_as_handled()
		use_market_stall(str(stall["id"]))
		return

	# Industrial devices
	var best_dev = null
	var best_dist := INF
	for device in devices.values():
		if device.active:
			continue
		if device.can_interact(player):
			var d := player.global_position.distance_to(device.interaction_point())
			if d < best_dist:
				best_dist = d
				best_dev = device
	if best_dev != null:
		best_dev.interact(player, companion_system)
		get_viewport().set_input_as_handled()


func enter_city() -> void:
	if inside_city:
		return
	inside_city = true
	visited_city = true
	AudioFX.sfx(get_tree(), "train_whistle")
	var director := get_parent().get_node_or_null("GameDirector")
	if director != null and director.has_method("clear_message"):
		director.call("clear_message")

	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		camera_limits = {
			"left": cam.limit_left,
			"right": cam.limit_right,
			"top": cam.limit_top,
			"bottom": cam.limit_bottom
		}
		cam.limit_left = int(CITY_ORIGIN.x)
		cam.limit_top = int(CITY_ORIGIN.y)
		cam.limit_right = int(CITY_ORIGIN.x + CITY_SIZE.x)
		cam.limit_bottom = int(CITY_ORIGIN.y + CITY_SIZE.y)

	player.global_position = CITY_ORIGIN + Vector2(640, 822)
	player.velocity = Vector2.ZERO
	player.set_meta("inside_city", true)
	if companion_system != null:
		companion_system.call("reset_follower")
	if cam != null:
		cam.reset_smoothing()

	spawn_factory_drones()
	show_message("Welcome to Vesper City — The City That Never Sleeps!")
	city_entered.emit()


func exit_city() -> void:
	if not inside_city:
		return
	inside_city = false
	AudioFX.sfx(get_tree(), "train_whistle", 0.94)

	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.limit_left = int(camera_limits.get("left", 0))
		cam.limit_right = int(camera_limits.get("right", 1600))
		cam.limit_top = int(camera_limits.get("top", 0))
		cam.limit_bottom = int(camera_limits.get("bottom", 1200))

	player.global_position = PLATFORM_POSITION + Vector2(0, 22)
	player.velocity = Vector2.ZERO
	player.set_meta("inside_city", false)
	if companion_system != null:
		companion_system.call("reset_follower")
	if cam != null:
		cam.reset_smoothing()

	show_message("Arrived back at Mossbrook Village.")
	city_exited.emit()


func get_district_name() -> String:
	var lp := player.global_position - CITY_ORIGIN
	if lp.y >= 770.0:
		return "GRAND RAILWAY STATION"
	if lp.y <= 160.0:
		return "UPPER RESIDENTIAL"
	if lp.y >= 520.0:
		return "FACTORY DISTRICT" if lp.x < 640.0 else "APARTMENTS"
	if lp.y <= 320.0:
		return "NIGHT MARKET" if lp.x < 640.0 else "CLOCK TOWER"
	return "CENTRAL PLAZA"


func inv_count(item: String) -> int:
	if combat_manager == null:
		return 0
	var inv: Dictionary = combat_manager.get("inventory")
	return int(inv.get(item, 0))


func nearest_npc() -> String:
	var lp := player.global_position - CITY_ORIGIN
	var best := ""
	var best_d := 46.0
	for id in NPC_POSITIONS:
		var d := lp.distance_to(NPC_POSITIONS[id])
		if d < best_d:
			best_d = d
			best = str(id)
	return best


func nearest_stall() -> Dictionary:
	var lp := player.global_position - CITY_ORIGIN
	var best := {}
	var best_d := 44.0
	for stall in MARKET_STALLS:
		var d := lp.distance_to(stall["pos"])
		if d < best_d:
			best_d = d
			best = stall
	return best


func talk_to_npc(id: String) -> void:
	match id:
		"vex":
			show_dialogue("Conductor Vex", "Mossbrook Express runs right here! Step onto the tracks and press [R] to head home anytime.")
		"sable":
			show_dialogue("Sable", "Night Market stays lit till dawn! The Tinker builds batteries, the Gear Boomerang, and Luma's Prism Beam.")
		"orin":
			show_dialogue("Archivist Orin", "The last train fled here to keep the Clock Tower burning. Restore the tower relay with Luma!")
		"nora":
			talk_to_nora()


func talk_to_nora() -> void:
	match nora_quest_state:
		0:
			nora_quest_state = 1
			AudioFX.sfx(get_tree(), "quest_update")
			show_dialogue("Nora", "The Factory's gone rogue! Bring me 3 Ancient Gears from crates or Chronos MK-III and I'll forge a Chrono Wrench!")
		1:
			var gears := inv_count("Ancient Gear")
			if gears >= 3:
				combat_manager.call("remove_item", "Ancient Gear", 3)
				combat_manager.call("unlock_weapon", "chrono_wrench")
				AudioFX.sfx(get_tree(), "craft")
				combat_manager.call("add_coins", 120, true)
				combat_manager.call("add_item", "Railway Ticket", 1, true)
				combat_manager.call("add_experience", 140)
				nora_quest_state = 2
				AudioFX.sfx(get_tree(), "quest_update")
				show_dialogue("Nora", "Incredible! Take this Chrono Wrench (+6 DMG), 120 Gold, and a Railway Ticket!")
			else:
				show_dialogue("Nora", "Ancient Gears collected: %d/3. Break Factory crates [R] or defeat Chronos MK-III." % gears)
		_:
			show_dialogue("Nora", "That Chrono Wrench hums like a pocket watch! Rest on the bench anytime.")


func use_market_stall(id: String) -> void:
	match id:
		"stall_potion":
			if bool(combat_manager.call("spend_coins", 7)):
				AudioFX.sfx(get_tree(), "purchase")
				combat_manager.call("add_item", "Healing Potion", 1, true)
				show_message("Bought 1 Healing Potion for 7 Gold.")
			else:
				AudioFX.sfx(get_tree(), "ui_cancel")
				show_message("Need 7 Gold for a Healing Potion.")
		"stall_copper":
			if bool(combat_manager.call("spend_coins", 6)):
				AudioFX.sfx(get_tree(), "purchase")
				combat_manager.call("add_item", "Copper Ore", 1, true)
				show_message("Bought 1 Copper Ore for 6 Gold.")
			else:
				AudioFX.sfx(get_tree(), "ui_cancel")
				show_message("Need 6 Gold for Copper Ore.")
		"stall_battery":
			if inv_count("Energy Crystal") >= 1 and inv_count("Copper Ore") >= 2:
				combat_manager.call("remove_item", "Energy Crystal", 1)
				combat_manager.call("remove_item", "Copper Ore", 2)
				AudioFX.sfx(get_tree(), "craft")
				combat_manager.call("add_item", "Battery", 1, true)
				show_message("Crafted 1 Battery!")
			else:
				AudioFX.sfx(get_tree(), "ui_cancel")
				show_message("Battery recipe requires 1 Energy Crystal + 2 Copper Ore.")
		"stall_noodles":
			if int(player.get("health")) >= int(player.get("max_health")):
				AudioFX.sfx(get_tree(), "ui_cancel")
				show_message("Already at full health!")
				return
			if bool(combat_manager.call("spend_coins", 5)):
				AudioFX.sfx(get_tree(), "purchase")
				player.call("heal", int(player.get("max_health")))
				show_message("Delicious City Noodles! Health fully restored.")
			else:
				AudioFX.sfx(get_tree(), "ui_cancel")
				show_message("Need 5 Gold for City Noodles.")
		"stall_boomerang":
			var cost: Dictionary = WeaponDB.BOOMERANG_COST
			if bool(combat_manager.call("has_weapon", "gear_boomerang")):
				AudioFX.sfx(get_tree(), "ui_cancel")
				show_message("You already own the Gear Boomerang!")
			elif inv_count("Battery") >= int(cost["battery"]) and inv_count("Energy Crystal") >= int(cost["crystal"]) and int(combat_manager.get("coins")) >= int(cost["coins"]):
				combat_manager.call("remove_item", "Battery", int(cost["battery"]))
				combat_manager.call("remove_item", "Energy Crystal", int(cost["crystal"]))
				combat_manager.call("spend_coins", int(cost["coins"]))
				AudioFX.sfx(get_tree(), "craft")
				combat_manager.call("unlock_weapon", "gear_boomerang")
				show_message("Tinker built the Gear Boomerang! Press X to swap weapons.")
			else:
				AudioFX.sfx(get_tree(), "ui_cancel")
				show_message("Gear Boomerang needs 1 Battery + 1 Energy Crystal + 45 Gold.")
		"stall_luma":
			var luma_cost: Dictionary = LumaDB.BEAM_COST
			if companion_system == null:
				AudioFX.sfx(get_tree(), "ui_cancel")
				show_message("Luma is not with you yet!")
			elif bool(companion_system.call("has_module", "prism_beam")):
				AudioFX.sfx(get_tree(), "ui_cancel")
				show_message("You already own the Prism Beam!")
			elif inv_count("Battery") >= int(luma_cost["battery"]) and inv_count("Energy Crystal") >= int(luma_cost["crystal"]) and int(combat_manager.get("coins")) >= int(luma_cost["coins"]):
				combat_manager.call("remove_item", "Battery", int(luma_cost["battery"]))
				combat_manager.call("remove_item", "Energy Crystal", int(luma_cost["crystal"]))
				combat_manager.call("spend_coins", int(luma_cost["coins"]))
				AudioFX.sfx(get_tree(), "craft")
				companion_system.call("unlock_module", "prism_beam")
				show_message("Tinker built the Prism Beam! Play as Luma [Tab], press X to swap.")
			else:
				AudioFX.sfx(get_tree(), "ui_cancel")
				show_message("Prism Beam needs 1 Battery + 2 Energy Crystals + 50 Gold.")


func go_fishing() -> void:
	if fish_cooldown > 0.0:
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_message("Waiting for a bite...")
		return
	fish_cooldown = 1.1
	AudioFX.sfx(get_tree(), "fishing_cast")
	var roll := randi() % 6
	if roll == 5:
		AudioFX.sfx(get_tree(), "fish_escape")
		show_message("The fish slipped off the hook!")
		return
	AudioFX.sfx(get_tree(), "fishing_catch")
	match roll:
		0:
			combat_manager.call("add_item", "Copper Ore", 1)
			show_message("Fished up 1 Copper Ore from the canal!")
		1:
			combat_manager.call("add_item", "Energy Crystal", 1)
			show_message("A glowing Energy Crystal snagged your line!")
		2:
			combat_manager.call("add_item", "Ancient Gear", 1)
			show_message("Reeled in a sunken Ancient Gear!")
		3:
			combat_manager.call("add_item", "Healing Potion", 1)
			show_message("Found a sealed Healing Potion drifting past!")
		_:
			var coins := randi_range(8, 18)
			combat_manager.call("add_coins", coins)
			show_message("Fished up a pouch with %d Gold!" % coins)


func rest_at_apartments() -> void:
	AudioFX.sfx(get_tree(), "sleep")
	player.call("heal", int(player.get("max_health")))
	if day_night != null:
		var day := int(day_night.get("current_day")) + 1
		day_night.set("current_day", day)
		day_night.set("current_hour", 7.0)
		day_night.call("update_lighting")
		day_night.emit_signal("day_started", day)
		day_night.emit_signal("time_changed", 7, 0)
	show_message("Rested at the Vesper Apartments. Health restored!")


func on_device_activated(id: String) -> void:
	device_states[id] = true
	match id:
		"vesper_factory_core":
			factory_powered = true
			if not boss_defeated:
				spawn_clockwork_boss()
				show_message("ALERT: Factory Foreman Chronos MK-III activated!")
		"vesper_crate_a":
			combat_manager.call("add_item", "Ancient Gear", 2)
			combat_manager.call("add_item", "Copper Ore", 3, true)
			show_message("Salvaged 2 Ancient Gears and 3 Copper Ore!")
		"vesper_crate_b":
			combat_manager.call("add_item", "Ancient Gear", 2)
			combat_manager.call("add_item", "Metal Scrap", 2, true)
			show_message("Salvaged 2 Ancient Gears and 2 Metal Scrap!")
		"vesper_apt_chest":
			combat_manager.call("add_item", "Battery", 2)
			combat_manager.call("add_item", "Healing Potion", 2, true)
			show_message("Found 2 Batteries and 2 Healing Potions!")
		"vesper_tower_chest":
			combat_manager.call("add_item", "Energy Crystal", 3)
			combat_manager.call("add_item", "Battery", 2, true)
			combat_manager.call("add_coins", 80, true)
			show_message("Clock Tower Vault opened: 3 Crystals, 2 Batteries, 80 Gold!")
		"vesper_tower_relay":
			if not boss_defeated:
				device_states[id] = false
				devices[id].restore_state(false)
				AudioFX.sfx(get_tree(), "ui_cancel")
				show_message("Clock Tower offline. Repair the Factory Core & defeat Chronos MK-III first!")
				return
			complete_chapter()


func spawn_factory_drones() -> void:
	var spawns := [Vector2(300, 680), Vector2(440, 690)]
	for i in range(spawns.size()):
		var id := "vesper_drone_%d" % i
		if defeated_drones.get(id, false) or objects.get_node_or_null(id) != null:
			continue
		var drone = DRONE_SCRIPT.new()
		drone.name = id
		drone.player = player
		drone.position = objects.to_local(CITY_ORIGIN + spawns[i])
		objects.add_child(drone)
		drone.defeated.connect(func(dpos: Vector2, xp: int, loot: String) -> void:
			defeated_drones[id] = true
			combat_manager.call("add_experience", xp)
			combat_manager.call("add_item", loot, 2)
			combat_manager.call("add_item", "Copper Ore", 1, true)
			combat_manager.call("add_coins", 10, true)
			combat_manager.call("create_particles", dpos, ENERGY, 16)
		)
		drone.damage_received.connect(func(hpos: Vector2, amt: int) -> void:
			combat_manager.call("show_floating_text", hpos, str(amt), GOLD)
		)


func spawn_clockwork_boss() -> void:
	if boss_spawned or boss_defeated or not is_instance_valid(objects):
		return
	boss_spawned = true
	AudioFX.sfx(get_tree(), "boss_roar")
	var boss := BOSS_SCRIPT.new()
	boss.name = "ChronosMKIII"
	boss.player = player
	boss.arena_center = CITY_ORIGIN + Vector2(320, 640)
	boss.position = objects.to_local(CITY_ORIGIN + Vector2(320, 640))
	objects.add_child(boss)
	active_boss = boss
	boss_max_hp = boss.max_health
	boss_hp = boss.health
	boss.boss_health_changed.connect(func(cur: int, mx: int) -> void:
		boss_hp = cur
		boss_max_hp = mx
	)
	boss.defeated.connect(on_clockwork_boss_defeated)
	boss.damage_received.connect(func(hpos: Vector2, amt: int) -> void:
		combat_manager.call("show_floating_text", hpos, str(amt), GOLD)
	)


func on_clockwork_boss_defeated(death_pos: Vector2) -> void:
	active_boss = null
	boss_defeated = true
	AudioFX.sfx(get_tree(), "boss_defeat")
	combat_manager.call("add_item", "Ancient Gear", 2, true)
	combat_manager.call("add_item", "Railway Ticket", 1, true)
	combat_manager.call("add_experience", 350)
	combat_manager.call("add_coins", 150, true)
	combat_manager.call("create_particles", death_pos + Vector2(0, -24), GOLD, 30)
	show_message("Chronos MK-III defeated! Power restored to the Clock Tower relay — switch to Luma!")


func complete_chapter() -> void:
	if chapter_completed:
		return
	tower_restored = true
	chapter_completed = true
	AudioFX.sfx(get_tree(), "chapter_complete")
	combat_manager.call("add_experience", 400)
	combat_manager.call("add_coins", 200, true)
	combat_manager.call("add_item", "Railway Ticket", 2, true)
	combat_manager.call("add_item", "Battery", 2, true)
	show_message("CHAPTER 3 COMPLETE! The Clock Tower chimes across Vesper City!")
	chapter_completed_signal.emit()


func show_message(text: String) -> void:
	speaker = ""
	message = text
	message_timer = 4.0
	if text != "":
		AudioFX.sfx(get_tree(), "message")
	city_message.emit(text)


func show_dialogue(who: String, text: String) -> void:
	speaker = who
	message = text
	message_timer = 4.6
	AudioFX.sfx(get_tree(), "dialogue_blip")
	city_message.emit(who + ": " + text)


func get_save_data() -> Dictionary:
	return {
		"visited": visited_city,
		"completed": chapter_completed,
		"factory_powered": factory_powered,
		"boss_defeated": boss_defeated,
		"tower_restored": tower_restored,
		"nora_quest_state": nora_quest_state,
		"devices": device_states.duplicate(true),
		"drones": defeated_drones.duplicate(true)
	}


func restore_save_data(data: Dictionary) -> void:
	visited_city = bool(data.get("visited", false))
	chapter_completed = bool(data.get("completed", false))
	factory_powered = bool(data.get("factory_powered", false))
	boss_defeated = bool(data.get("boss_defeated", false))
	tower_restored = bool(data.get("tower_restored", false))
	nora_quest_state = int(data.get("nora_quest_state", 0))
	device_states = data.get("devices", {}).duplicate(true)
	defeated_drones = data.get("drones", {}).duplicate(true)
	boss_spawned = false

	for id in devices:
		devices[id].restore_state(bool(device_states.get(id, false)))


func rect(x: float, y: float, w: float, h: float, col: Color) -> void:
	draw_rect(Rect2(CITY_ORIGIN + Vector2(x, y), Vector2(w, h)), col)


func is_near_platform() -> bool:
	if player == null:
		return false
	return player.global_position.distance_to(PLATFORM_POSITION) <= PLATFORM_PROMPT_RADIUS


func is_near_return_train() -> bool:
	if player == null:
		return false
	return (player.global_position - CITY_ORIGIN).distance_to(RETURN_TRAIN_POS) <= RETURN_TRAIN_RADIUS


func _draw() -> void:
	# 1. Mossbrook Express Boarding Platform (always visible outside in Mossbrook)
	var px := PLATFORM_POSITION.x
	var py := PLATFORM_POSITION.y
	var unlocked := is_train_unlocked()
	var sig_col := ENERGY if unlocked else LOCKED
	var pulse := 0.5 + 0.5 * sin(elapsed * 5.0)

	# Ground glow + guide chevrons pointing to the boarding booth when unlocked.
	draw_circle(
		Vector2(px, py + 2),
		40.0 + pulse * 6.0,
		Color(sig_col.r, sig_col.g, sig_col.b, 0.07 + (0.07 * pulse if unlocked else 0.0))
	)
	if unlocked:
		for i in range(4):
			var gx := px - 96.0 + i * 16.0
			var gy := py + 18.0
			var chev := Color(ENERGY.r, ENERGY.g, ENERGY.b, 0.35 + 0.45 * pulse)
			draw_line(Vector2(gx, gy - 5.0), Vector2(gx + 6.0, gy), chev, 2.0)
			draw_line(Vector2(gx + 6.0, gy), Vector2(gx, gy + 5.0), chev, 2.0)

	# Canopy sign board: VESPER EXPRESS.
	draw_rect(Rect2(px - 40, py - 64, 80, 16), OUTLINE)
	draw_rect(Rect2(px - 38, py - 62, 76, 12), Color("#1B2230"))
	draw_rect(Rect2(px - 38, py - 62, 76, 12), BRASS if unlocked else Color("#6B4A44"), false, 1.0)
	draw_string(
		font,
		Vector2(px - 37, py - 53),
		"VESPER EXPRESS",
		HORIZONTAL_ALIGNMENT_CENTER,
		74,
		7,
		GOLD if unlocked else Color("#C29A8E")
	)

	# Canopy posts.
	draw_rect(Rect2(px - 34, py - 48, 3, 16), OUTLINE)
	draw_rect(Rect2(px + 31, py - 48, 3, 16), OUTLINE)

	# Boarding booth.
	draw_rect(Rect2(px - 24, py - 32, 48, 36), OUTLINE)
	draw_rect(Rect2(px - 21, py - 29, 42, 30), Color("#59493D"))
	draw_rect(Rect2(px - 21, py - 29, 42, 8), Color("#C97B42"))
	draw_rect(Rect2(px - 16, py - 20, 32, 9), Color("#1E2833"))
	draw_rect(Rect2(px - 14, py - 18, 12, 2), Color("#466479"))
	draw_string(font, Vector2(px - 21, py - 3), "VESPER", HORIZONTAL_ALIGNMENT_CENTER, 42, 7, GOLD)

	# Signal bar + pulsing beacon above the canopy.
	draw_rect(Rect2(px - 12, py - 40, 24, 5), sig_col)
	draw_circle(
		Vector2(px, py - 68),
		9.0 + 4.0 * pulse,
		Color(sig_col.r, sig_col.g, sig_col.b, 0.22 if unlocked else 0.10)
	)
	draw_circle(Vector2(px, py - 68), 3.0, sig_col)
	if unlocked:
		var bob := sin(elapsed * 4.0) * 1.5
		var ay := py - 82.0 + bob
		draw_colored_polygon(PackedVector2Array([
			Vector2(px, ay + 7.0),
			Vector2(px - 6.0, ay),
			Vector2(px + 6.0, ay)
		]), Color(ENERGY.r, ENERGY.g, ENERGY.b, 0.95))

	if not inside_city:
		return

	# 2. Vesper City Base Cobblestone Ground
	rect(0, 0, CITY_SIZE.x, CITY_SIZE.y, Color("#2E3140"))
	for x in range(0, int(CITY_SIZE.x), 32):
		for y in range(0, int(CITY_SIZE.y), 32):
			var c := Color("#3B3F52") if ((x / 32 + y / 32) % 2 == 0) else Color("#363A4B")
			rect(x + 1, y + 1, 30, 30, c)

	# District floors
	rect(16, 16, 1248, 148, Color("#3A464C")) # Upper Residential terrace
	rect(16, 164, 540, 158, Color("#383145")) # Night Market
	rect(724, 164, 540, 158, Color("#343E4D")) # Clock Tower court
	rect(16, 520, 540, 248, Color("#343942")) # Factory District
	rect(724, 520, 540, 248, Color("#403B42")) # Apartments court
	rect(16, 786, 1248, 158, Color("#3A353D")) # Grand Railway Station

	# Glowing central boulevard & plaza
	rect(572, 16, 136, 928, Color("#4B4752"))
	rect(576, 16, 128, 928, Color("#56505B"))
	rect(420, 336, 440, 170, Color("#59525E"))

	# Factory hazard stripes
	for i in range(17):
		rect(24 + i * 32, 744, 18, 8, Color("#D69E3E") if i % 2 == 0 else OUTLINE)
	for i in range(17):
		rect(24 + i * 32, 522, 18, 8, Color("#D69E3E") if i % 2 == 0 else OUTLINE)

	# Power conduit from Factory Core -> Clock Tower Relay
	var wire_col := ENERGY if boss_defeated else (Color("#E6AE3F") if factory_powered else Color("#5E554B"))
	draw_polyline(PackedVector2Array([
		CITY_ORIGIN + Vector2(210, 620),
		CITY_ORIGIN + Vector2(540, 620),
		CITY_ORIGIN + Vector2(540, 380),
		CITY_ORIGIN + Vector2(990, 380),
		CITY_ORIGIN + Vector2(990, 265)
	]), wire_col, 4.0)

	# District dividers & walls visual
	rect(16, 768, 540, 18, OUTLINE)
	rect(724, 768, 540, 18, OUTLINE)
	rect(16, 770, 540, 12, Color("#5E6673"))
	rect(724, 770, 540, 12, Color("#5E6673"))
	rect(556, 530, 18, 90, Color("#4E5663"))
	rect(556, 690, 18, 80, Color("#4E5663"))
	rect(706, 530, 18, 90, Color("#4E5663"))
	rect(706, 690, 18, 80, Color("#4E5663"))
	rect(556, 170, 18, 60, Color("#4E5663"))
	rect(706, 170, 18, 60, Color("#4E5663"))

	# Railway tracks + parked Express Train
	for tx in range(30, 1250, 28):
		rect(tx, 904, 10, 34, Color("#6D533E"))
	rect(16, 910, 1248, 4, Color("#9BA8B3"))
	rect(16, 928, 1248, 4, Color("#9BA8B3"))
	for car_x in [190, 396, 680, 886]:
		rect(car_x, 892, 184, 44, OUTLINE)
		rect(car_x + 4, 896, 176, 36, Color("#466479"))
		rect(car_x + 4, 896, 176, 6, BRASS)
		for wx in range(car_x + 16, car_x + 168, 32):
			rect(wx, 908, 20, 14, GOLD)
	# Return boarding mat with pulsing beacon, chevrons and signage.
	var mat_pulse := 0.5 + 0.5 * sin(elapsed * 5.0)
	draw_circle(
		CITY_ORIGIN + Vector2(640, 872),
		44.0 + mat_pulse * 5.0,
		Color(ENERGY.r, ENERGY.g, ENERGY.b, 0.07 + 0.05 * mat_pulse)
	)
	draw_rect(Rect2(CITY_ORIGIN + Vector2(600, 830), Vector2(80, 15)), OUTLINE)
	draw_rect(Rect2(CITY_ORIGIN + Vector2(602, 832), Vector2(76, 11)), Color("#1B2230"))
	draw_rect(Rect2(CITY_ORIGIN + Vector2(602, 832), Vector2(76, 11)), BRASS, false, 1.0)
	draw_string(font, CITY_ORIGIN + Vector2(604, 840), "RETURN TRAIN", HORIZONTAL_ALIGNMENT_CENTER, 72, 7, ENERGY)
	draw_circle(CITY_ORIGIN + Vector2(640, 827), 9.0 + 3.0 * mat_pulse, Color(ENERGY.r, ENERGY.g, ENERGY.b, 0.18))
	draw_circle(CITY_ORIGIN + Vector2(640, 827), 3.0, ENERGY)
	rect(604, 854, 72, 40, OUTLINE)
	rect(607, 857, 66, 34, Color("#3F7054"))
	rect(611, 861, 58, 26, Color("#5B9470"))
	for i in range(3):
		var cx := 622.0 + i * 18.0
		var cy := 862.0 + fmod(elapsed * 10.0 + i * 3.0, 6.0)
		var chev_col := Color(ENERGY.r, ENERGY.g, ENERGY.b, 0.55 + 0.35 * mat_pulse)
		draw_line(CITY_ORIGIN + Vector2(cx, cy), CITY_ORIGIN + Vector2(cx - 4.0, cy + 4.0), chev_col, 1.5)
		draw_line(CITY_ORIGIN + Vector2(cx, cy), CITY_ORIGIN + Vector2(cx + 4.0, cy + 4.0), chev_col, 1.5)
	draw_string(font, CITY_ORIGIN + Vector2(611, 885), "R HOME", HORIZONTAL_ALIGNMENT_CENTER, 58, 8, GOLD)

	# Central Plaza Fountain
	var fc := CITY_ORIGIN + Vector2(640, 420)
	draw_circle(fc, 34.0, OUTLINE)
	draw_circle(fc, 30.0, Color("#687B87"))
	draw_circle(fc, 24.0, Color("#3A89A3"))
	draw_arc(fc, 10.0 + fmod(elapsed * 14.0, 14.0), 0.0, TAU, 24, Color(0.75, 0.96, 1.0, 0.6), 1.5)
	draw_circle(fc, 7.0, BRASS)
	draw_circle(fc, 3.0, ENERGY)

	# Night Market stalls + warm string lanterns
	for i in range(MARKET_STALLS.size()):
		var sp: Vector2 = MARKET_STALLS[i]["pos"]
		var sx := sp.x - 40
		var sy := sp.y - 36
		rect(sx, sy, 80, 42, OUTLINE)
		rect(sx + 2, sy + 2, 76, 38, Color("#7D4E35"))
		var stripe: Color = [Color("#C9524C"), Color("#4B8FB3"), Color("#C99242"), Color("#529972"), Color("#7A5FA8"), Color("#3E9C8C")][i % 6]
		for k in range(8):
			rect(sx + 2 + k * 9.5, sy - 6, 9, 14, stripe if k % 2 == 0 else Color("#F5E7C9"))
	for lx in range(60, 540, 60):
		var lp := CITY_ORIGIN + Vector2(lx, 186 + sin(elapsed * 2.0 + lx) * 1.5)
		draw_circle(lp, 16.0, Color(1.0, 0.78, 0.35, 0.14))
		draw_circle(lp, 4.0, GOLD)

	# Apartment building row + resting bench
	rect(760, 496, 440, 58, OUTLINE)
	rect(764, 500, 432, 50, Color("#855346"))
	rect(764, 500, 432, 8, Color("#466479"))
	for wx in range(784, 1176, 44):
		rect(wx, 516, 22, 20, OUTLINE)
		rect(wx + 2, 518, 18, 16, GOLD if ((wx / 44) % 3 != 0) else Color("#79D4E0"))
	rect(956, 680, 68, 18, OUTLINE)
	rect(960, 684, 60, 10, Color("#966540"))

	# Giant Clock Tower clockface
	var cc := CITY_ORIGIN + Vector2(990, 212)
	draw_circle(cc, 46.0, OUTLINE)
	draw_circle(cc, 42.0, BRASS)
	draw_circle(cc, 35.0, Color("#FFF0C9") if tower_restored else Color("#C8BEA5"))
	var spin := elapsed * (1.2 if tower_restored else 0.15)
	draw_line(cc, cc + Vector2(cos(spin * 2.0), sin(spin * 2.0)) * 28.0, OUTLINE, 3.0)
	draw_line(cc, cc + Vector2(cos(spin * 0.4), sin(spin * 0.4)) * 18.0, Color("#A94E3D"), 3.0)
	draw_circle(cc, 5.0, ENERGY if tower_restored else OUTLINE)
	if tower_restored:
		draw_circle(cc, 68.0 + sin(elapsed * 3.0) * 6.0, Color(0.35, 1.0, 0.9, 0.16))

	# Upper Residential fishing pond
	rect(262, 44, 116, 52, OUTLINE)
	rect(266, 48, 108, 44, Color("#33728F"))
	for f in range(4):
		var fx := 284.0 + fmod(elapsed * 14.0 + f * 29.0, 74.0)
		rect(fx, 58 + f * 8, 8, 2, Color("#8BD9ED"))

	# Townhomes along Upper Residential
	for hx in [80, 780, 960, 1120]:
		rect(hx, 22, 110, 40, OUTLINE)
		rect(hx + 3, 25, 104, 34, Color("#6D594B"))
		rect(hx + 18, 36, 18, 16, GOLD)
		rect(hx + 72, 36, 18, 16, GOLD)

	# City NPCs
	for id in NPC_POSITIONS:
		draw_city_npc(str(id), CITY_ORIGIN + NPC_POSITIONS[id])

	# Plaza brass streetlamps
	for lp in [Vector2(552, 360), Vector2(728, 360), Vector2(552, 480), Vector2(728, 480), Vector2(552, 820), Vector2(728, 820)]:
		var wp: Vector2 = CITY_ORIGIN + lp
		draw_rect(Rect2(wp + Vector2(-2, -28), Vector2(4, 28)), OUTLINE)
		draw_circle(wp + Vector2(0, -30), 20.0, Color(1.0, 0.84, 0.45, 0.18))
		draw_circle(wp + Vector2(0, -30), 4.0, GOLD)

	# Subtle floor labels
	draw_string(font, CITY_ORIGIN + Vector2(40, 560), "FACTORY", HORIZONTAL_ALIGNMENT_LEFT, 120, 10, Color(1.0, 0.85, 0.55, 0.65))
	draw_string(font, CITY_ORIGIN + Vector2(1070, 580), "APARTMENTS", HORIZONTAL_ALIGNMENT_LEFT, 140, 10, Color(1.0, 0.85, 0.55, 0.65))
	draw_string(font, CITY_ORIGIN + Vector2(40, 190), "NIGHT MARKET", HORIZONTAL_ALIGNMENT_LEFT, 140, 10, Color(1.0, 0.85, 0.55, 0.65))
	draw_string(font, CITY_ORIGIN + Vector2(760, 190), "CLOCK TOWER", HORIZONTAL_ALIGNMENT_LEFT, 140, 10, Color(0.45, 0.95, 0.88, 0.72))
	draw_string(font, CITY_ORIGIN + Vector2(276, 38), "FISHING POND [R]", HORIZONTAL_ALIGNMENT_LEFT, 120, 8, ENERGY)


func draw_city_npc(id: String, pos: Vector2) -> void:
	var bob := roundf(sin(elapsed * 2.4 + pos.x * 0.02))
	var coat: Color = {"vex": Color("#3D5B7A"), "sable": Color("#8A4A6B"), "nora": Color("#C97B48"), "orin": Color("#4C7565")}[id]
	draw_rect(Rect2(pos + Vector2(-7, -20 - bob), Vector2(14, 18)), OUTLINE)
	draw_rect(Rect2(pos + Vector2(-5, -18 - bob), Vector2(10, 14)), coat)
	draw_rect(Rect2(pos + Vector2(-6, -30 - bob), Vector2(12, 11)), OUTLINE)
	draw_rect(Rect2(pos + Vector2(-4, -27 - bob), Vector2(8, 7)), Color("#EBB993"))
	draw_rect(Rect2(pos + Vector2(-3, -24 - bob), Vector2(2, 2)), OUTLINE)
	draw_rect(Rect2(pos + Vector2(1, -24 - bob), Vector2(2, 2)), OUTLINE)


func current_prompt() -> String:
	if player == null or get_tree().paused:
		return ""
	if bool(player.get_meta("on_title_screen", false)) or bool(player.get("is_dead")):
		return ""
	if bool(player.get_meta("inside_building", false)) or bool(player.get_meta("inside_lab", false)):
		return ""
	if not inside_city:
		if is_near_platform():
			if is_train_unlocked():
				return "[R] Board Train to Vesper City"
			return "[R] Locked — Recover Archive Key in Station 07"
		return ""
	var lp := player.global_position - CITY_ORIGIN
	if is_near_return_train():
		return "[R] Return to Mossbrook Village"
	if lp.distance_to(FISHING_POND_POS) <= 48.0:
		return "[R] Fish in Canal Pond"
	if lp.distance_to(REST_BENCH_POS) <= 40.0:
		return "[R] Rest & Restore HP"
	var stall := nearest_stall()
	if not stall.is_empty():
		return "[R] " + str(stall["label"])
	var npc := nearest_npc()
	if not npc.is_empty():
		return "[E] Talk to " + npc.capitalize()
	return ""


func _draw_ui() -> void:
	if not is_instance_valid(player) or get_tree().paused:
		return
	if bool(player.get_meta("on_title_screen", false)):
		return

	# Show Mossbrook platform prompt when outside
	if not inside_city:
		var prompt := current_prompt()
		if not prompt.is_empty():
			draw_panel(76, 186, 328, 22)
			var lit := is_train_unlocked()
			ui.draw_string(
				font,
				Vector2(82, 200),
				prompt,
				HORIZONTAL_ALIGNMENT_CENTER,
				316,
				9,
				GOLD if lit else Color("#E8927C")
			)
		if message_timer > 0.0 and not message.is_empty():
			draw_panel(28, 214, 424, 44)
			ui.draw_multiline_string(
				font,
				Vector2(40, 230),
				message,
				HORIZONTAL_ALIGNMENT_CENTER,
				400,
				9,
				2,
				Color("#FFF1CF")
			)
		return

	# District name badge
	draw_panel(128, 8, 236, 22)
	ui.draw_string(font, Vector2(132, 22), "VESPER CITY • " + get_district_name(), HORIZONTAL_ALIGNMENT_CENTER, 228, 9, ENERGY)

	# Chronos MK-III boss HP bar
	if is_instance_valid(active_boss) and boss_hp > 0:
		draw_panel(132, 34, 216, 22)
		ui.draw_string(font, Vector2(136, 44), "CHRONOS MK-III", HORIZONTAL_ALIGNMENT_CENTER, 208, 8, GOLD)
		var r := clampf(float(boss_hp) / maxf(float(boss_max_hp), 1.0), 0.0, 1.0)
		ui.draw_rect(Rect2(140, 47, 200, 6), Color("#181824"))
		ui.draw_rect(Rect2(140, 47, 200.0 * r, 6), Color("#F06E5E"))

	# Contextual interaction prompt
	var prompt := current_prompt()
	if not prompt.is_empty():
		draw_panel(76, 186, 328, 22)
		ui.draw_string(font, Vector2(82, 200), prompt, HORIZONTAL_ALIGNMENT_CENTER, 316, 9, GOLD)

	if message_timer > 0.0:
		draw_panel(28, 214, 424, 44)
		var top_y := 230.0
		if not speaker.is_empty():
			ui.draw_string(font, Vector2(40, 228), speaker.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 200, 9, GOLD)
			top_y = 243.0
		ui.draw_multiline_string(font, Vector2(40, top_y), message, HORIZONTAL_ALIGNMENT_LEFT, 400, 9, 2, Color("#FFF1CF"))


func draw_panel(x: float, y: float, w: float, h: float) -> void:
	ui.draw_rect(Rect2(x, y, w, h), Color(0.14, 0.13, 0.20, 0.94))
	ui.draw_rect(Rect2(x, y, w, h), Color("#A47A52"), false, 1.0)
