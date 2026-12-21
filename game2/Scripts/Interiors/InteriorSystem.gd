extends Node2D

@export_category("References")

@export var player: CharacterBody2D
@export var combat_manager: Node2D
@export var day_night: CanvasModulate
@export var game_director: Node2D

@export_category("Interior Settings")

@export var interaction_range := 37.0

# Kept clear of every outdoor map and the Station 07 lab / Vesper City so
# world enemies and scenery never show through building interiors.
const ROOM_ORIGIN := Vector2(0, 1400)

const ROOM_SIZE := Vector2(480, 270)
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")
const WeaponDB = preload("res://Scripts/Combat/WeaponDatabase.gd")
const LumaDB = preload("res://Scripts/Combat/LumaModuleDatabase.gd")

var inside := false
var transitioning := false

var current_room := ""

var outdoor_position := Vector2.ZERO

var room_container: Node2D
var room_art: Node2D
var furniture_container: Node2D

var camera: Camera2D

var original_camera_position := Vector2.ZERO
var original_smoothing := true

var camera_limits := {}

var furniture: Array[Dictionary] = []

var opened_chests := {}

var weapon_bench_open := false
var weapon_bench_index := 0

var ui_layer: CanvasLayer
var ui: Control

var font: Font

var message := ""
var message_timer := 0.0

var elapsed := 0.0

var fade := 0.0

var doors := {
	"home": Vector2(416, 408),
	"workshop": Vector2(1184, 408),
	"research": Vector2(416, 728),
	"store": Vector2(1184, 728)
}

var room_names := {
	"home": "KAI'S HOUSE",
	"workshop": "MIRA'S WORKSHOP",
	"research": "ABANDONED RESEARCH HOUSE",
	"store": "OTIS'S GENERAL STORE"
}


func _ready() -> void:
	font = ThemeDB.fallback_font

	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if player == null or combat_manager == null:
		push_error("InteriorSystem requires Player and CombatManager.")
		set_process(false)
		return

	camera = player.get_node_or_null("Camera2D")

	if camera == null:
		push_error("Player requires a Camera2D.")
		set_process(false)
		return

	create_interface()
	create_room_container()

	player.set_meta("inside_building", false)

	player.set_meta(
		"opened_chests",
		opened_chests
	)


func create_interface() -> void:
	ui_layer = CanvasLayer.new()

	ui_layer.name = "InteriorInterface"
	ui_layer.layer = 40

	add_child(ui_layer)

	ui = Control.new()

	ui.name = "InteriorHUD"

	ui_layer.add_child(ui)

	ui.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE

	ui.draw.connect(draw_interface)


func create_room_container() -> void:
	room_container = Node2D.new()

	room_container.name = "InteriorRoom"
	room_container.position = ROOM_ORIGIN

	add_child(room_container)

	room_art = Node2D.new()

	room_art.name = "RoomArtwork"
	room_art.z_index = -2

	room_container.add_child(room_art)

	room_art.draw.connect(draw_room)

	furniture_container = Node2D.new()

	furniture_container.name = "Furniture"

	room_container.add_child(furniture_container)

	room_container.visible = false


func _process(delta: float) -> void:
	elapsed += delta

	message_timer = maxf(
		0.0,
		message_timer - delta
	)

	if inside:
		room_art.queue_redraw()

	if ui != null:
		ui.queue_redraw()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	if weapon_bench_open:
		if transitioning or get_tree().paused or not is_instance_valid(player):
			return
		match event.keycode:
			KEY_UP, KEY_W:
				var count := WeaponDB.BENCH_RECIPES.size()
				weapon_bench_index = (weapon_bench_index - 1 + count) % count
				AudioFX.sfx(get_tree(), "ui_move")
			KEY_DOWN, KEY_S:
				weapon_bench_index = (weapon_bench_index + 1) % WeaponDB.BENCH_RECIPES.size()
				AudioFX.sfx(get_tree(), "ui_move")
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_R:
				var recipe: Dictionary = WeaponDB.BENCH_RECIPES[weapon_bench_index]
				forge_weapon(str(recipe["id"]))
			KEY_ESCAPE, KEY_BACKSPACE, KEY_I:
				close_weapon_bench()
			_:
				return
		get_viewport().set_input_as_handled()
		if ui != null:
			ui.queue_redraw()
		return

	if event.keycode != KEY_R:
		return

	if transitioning:
		return

	if get_tree().paused:
		return

	if not is_instance_valid(player):
		return

	if bool(player.get("is_dead")) or bool(player.get_meta("on_title_screen", false)):
		return

	if bool(player.get_meta("inside_lab", false)) or bool(player.get_meta("inside_city", false)):
		return

	if inside:
		get_viewport().set_input_as_handled()

		interact_inside()

	else:
		var room := nearest_door()

		if not room.is_empty():
			get_viewport().set_input_as_handled()

			enter_room(room)


func nearest_door() -> String:
	var closest := ""
	var distance := 30.0

	for id in doors:
		var door_position: Vector2 = doors[id]

		var current_distance := (
			player.global_position.distance_to(
				door_position
			)
		)

		if current_distance < distance:
			distance = current_distance

			closest = str(id)

	return closest


func nearest_furniture() -> int:
	var nearest := -1

	var closest := interaction_range

	var player_local := (
		player.global_position - ROOM_ORIGIN
	)

	for i in range(furniture.size()):
		var item := furniture[i]

		var point: Vector2 = item["interaction"]

		var distance := player_local.distance_to(
			point
		)

		if distance < closest:
			closest = distance
			nearest = i

	return nearest


# =====================================
# ROOM TRANSITIONS
# =====================================

func enter_room(id: String) -> void:
	if transitioning:
		return
	close_weapon_bench()

	transitioning = true

	AudioFX.sfx(get_tree(), "door_open")

	outdoor_position = player.global_position

	player.set_meta(
		"outdoor_position",
		outdoor_position
	)

	camera_limits = {
		"left": camera.limit_left,
		"right": camera.limit_right,
		"top": camera.limit_top,
		"bottom": camera.limit_bottom
	}

	original_smoothing = (
		camera.position_smoothing_enabled
	)

	original_camera_position = camera.position

	player.set_physics_process(false)

	await fade_screen(1.0)

	current_room = id

	build_room()

	inside = true

	player.set_meta("inside_building", true)

	room_container.visible = true

	camera.position_smoothing_enabled = false

	camera.limit_left = int(ROOM_ORIGIN.x)
	camera.limit_top = int(ROOM_ORIGIN.y)

	camera.limit_right = int(
		ROOM_ORIGIN.x + ROOM_SIZE.x
	)

	camera.limit_bottom = int(
		ROOM_ORIGIN.y + ROOM_SIZE.y
	)

	player.global_position = (
		ROOM_ORIGIN + Vector2(240, 215)
	)

	player.velocity = Vector2.ZERO

	camera.reset_smoothing()
	camera.force_update_scroll()

	player.set_physics_process(true)

	await fade_screen(0.0)

	transitioning = false

	show_message(str(room_names[id]))


func leave_room() -> void:
	if transitioning:
		return
	close_weapon_bench()

	transitioning = true

	AudioFX.sfx(get_tree(), "door_close")

	player.set_physics_process(false)

	await fade_screen(1.0)

	inside = false

	player.set_meta("inside_building", false)

	room_container.visible = false

	camera.limit_left = int(camera_limits.get("left", 0))
	camera.limit_right = int(camera_limits.get("right", 1600))

	camera.limit_top = int(camera_limits.get("top", 0))
	camera.limit_bottom = int(camera_limits.get("bottom", 1200))

	camera.position = original_camera_position

	player.global_position = (
		outdoor_position + Vector2(0, 12)
	)

	player.velocity = Vector2.ZERO

	camera.reset_smoothing()
	camera.force_update_scroll()

	camera.position_smoothing_enabled = (
		original_smoothing
	)

	player.set_physics_process(true)

	await fade_screen(0.0)

	transitioning = false

	show_message("MOSSBROOK VILLAGE")


func force_exit() -> void:
	close_weapon_bench()
	inside = false
	transitioning = false
	fade = 0.0
	if player != null:
		player.set_meta("inside_building", false)
		player.set_physics_process(true)
	if room_container != null:
		room_container.visible = false
	if camera != null:
		camera.limit_left = int(camera_limits.get("left", 0))
		camera.limit_right = int(camera_limits.get("right", 1600))
		camera.limit_top = int(camera_limits.get("top", 0))
		camera.limit_bottom = int(camera_limits.get("bottom", 1200))
		camera.position = original_camera_position
		camera.position_smoothing_enabled = original_smoothing
		camera.reset_smoothing()


func fade_screen(target: float) -> void:
	var tween := create_tween()

	tween.tween_property(
		self,
		"fade",
		target,
		0.22
	)

	await tween.finished


# =====================================
# ROOM CREATION
# =====================================

func build_room() -> void:
	for child in furniture_container.get_children():
		furniture_container.remove_child(child)
		child.queue_free()

	furniture.clear()

	# Solid room boundaries

	create_wall(
		Vector2(240, 55),
		Vector2(480, 30)
	)

	create_wall(
		Vector2(10, 155),
		Vector2(20, 230)
	)

	create_wall(
		Vector2(470, 155),
		Vector2(20, 230)
	)

	create_wall(
		Vector2(240, 260),
		Vector2(480, 20)
	)

	match current_room:

		"home":
			build_home()

		"workshop":
			build_workshop()

		"research":
			build_research()

		"store":
			build_store()

	room_art.queue_redraw()


func create_wall(
	pos: Vector2,
	size: Vector2
) -> void:
	var wall := StaticBody2D.new()

	wall.position = pos

	wall.collision_layer = 1

	var collision := CollisionShape2D.new()

	var shape := RectangleShape2D.new()

	shape.size = size

	collision.shape = shape

	wall.add_child(collision)

	furniture_container.add_child(wall)


func add_furniture(
	id: String,
	title: String,
	pos: Vector2,
	size: Vector2,
	action: String
) -> void:
	var info := {
		"id": id,
		"title": title,
		"pos": pos,
		"size": size,
		"action": action,
		"interaction": pos + Vector2(
			0,
			size.y * 0.5 + 12
		)
	}

	furniture.append(info)

	create_wall(pos, size)


func build_home() -> void:
	add_furniture(
		"bed",
		"Sleep until morning",
		Vector2(90, 106),
		Vector2(80, 50),
		"sleep"
	)

	add_furniture(
		"kitchen",
		"Cook mushroom soup",
		Vector2(389, 99),
		Vector2(94, 35),
		"cook"
	)

	add_furniture(
		"chest",
		"Search storage chest",
		Vector2(75, 180),
		Vector2(44, 24),
		"home_chest"
	)

	add_furniture(
		"table",
		"Read old letter",
		Vector2(240, 143),
		Vector2(78, 35),
		"letter"
	)


func build_workshop() -> void:
	add_furniture(
		"workbench",
		"Craft a healing potion",
		Vector2(97, 100),
		Vector2(102, 36),
		"craft_potion"
	)

	add_furniture(
		"machine",
		"Recycle Toxic Gel",
		Vector2(384, 103),
		Vector2(80, 42),
		"recycle"
	)

	add_furniture(
		"table",
		"Read railway blueprints",
		Vector2(236, 142),
		Vector2(88, 38),
		"blueprints"
	)

	add_furniture(
		"chest",
		"Search supply crate",
		Vector2(79, 183),
		Vector2(45, 27),
		"workshop_chest"
	)

	add_furniture(
		"weapon_bench",
		"Use weapon bench",
		Vector2(384, 183),
		Vector2(84, 34),
		"weapon_bench"
	)


func build_store() -> void:
	add_furniture(
		"shelf",
		"Buy potion - 8 coins",
		Vector2(92, 101),
		Vector2(90, 38),
		"buy_potion"
	)

	add_furniture(
		"shelf",
		"Buy scrap - 5 coins",
		Vector2(387, 101),
		Vector2(90, 38),
		"buy_scrap"
	)

	add_furniture(
		"table",
		"Buy mushrooms - 3 coins",
		Vector2(240, 145),
		Vector2(115, 32),
		"buy_mushroom"
	)

	add_furniture(
		"chest",
		"Open welcome package",
		Vector2(77, 187),
		Vector2(42, 25),
		"store_chest"
	)


func build_research() -> void:
	add_furniture(
		"table",
		"Read research files",
		Vector2(88, 100),
		Vector2(95, 36),
		"research_notes"
	)

	add_furniture(
		"machine",
		"Inspect ancient terminal",
		Vector2(385, 103),
		Vector2(83, 42),
		"research_terminal"
	)

	add_furniture(
		"table",
		"Inspect experiment",
		Vector2(240, 147),
		Vector2(86, 40),
		"experiment"
	)

	add_furniture(
		"chest",
		"Open research chest",
		Vector2(78, 188),
		Vector2(44, 25),
		"research_chest"
	)


# =====================================
# INTERACTIONS
# =====================================

func interact_inside() -> void:
	var local_position := (
		player.global_position - ROOM_ORIGIN
	)

	if local_position.distance_to(
		Vector2(240, 235)
	) < 34.0:

		leave_room()
		return

	var index := nearest_furniture()

	if index == -1:
		show_message("Move closer to an object.")
		return

	var item := furniture[index]

	var action: String = item["action"]

	match action:

		"sleep":
			sleep_until_morning()

		"cook":
			cook_soup()

		"craft_potion":
			craft_potion()

		"weapon_bench":
			open_weapon_bench()

		"recycle":
			recycle_materials()

		"buy_potion":
			purchase("Healing Potion", 8)

		"buy_scrap":
			purchase("Metal Scrap", 5)

		"buy_mushroom":
			purchase("Mushroom", 3)

		"home_chest":
			open_chest(
				"home_chest",
				"Mushroom",
				4
			)

		"workshop_chest":
			open_chest(
				"workshop_chest",
				"Metal Scrap",
				3
			)

		"store_chest":
			open_chest(
				"store_chest",
				"Healing Potion",
				2
			)

		"research_chest":
			open_chest(
				"research_chest",
				"Energy Crystal",
				1
			)

		"letter":
			show_message(
				"Kai, never follow the lights beneath the railway."
			)

		"blueprints":
			show_message(
				"Railway blueprint: Guardian MK-01 has an unstable reactor."
			)

		"research_notes":
			show_message(
				"Project LUMA: Subject responds to ancient energy."
			)

		"research_terminal":
			show_message(
				"Signal detected. Source: Underground Station 07."
			)

		"experiment":
			show_message(
				"A strange crystal is pulsing like a heartbeat."
			)


func show_message(value: String) -> void:
	message = value

	message_timer = 3.0

	if value != "":
		AudioFX.sfx(get_tree(), "message")


func inventory_count(item: String) -> int:
	var inventory: Dictionary = (
		combat_manager.get("inventory")
	)

	return int(
		inventory.get(item, 0)
	)


func add_item(item: String, amount: int, silent := false) -> void:
	combat_manager.call(
		"add_item",
		item,
		amount,
		silent
	)


func remove_item(
	item: String,
	amount: int
) -> bool:
	return bool(
		combat_manager.call(
			"remove_item",
			item,
			amount
		)
	)


# =====================================
# SLEEPING
# =====================================

func sleep_until_morning() -> void:
	AudioFX.sfx(get_tree(), "sleep")
	var maximum := int(
		player.get("max_health")
	)

	player.call("heal", maximum)

	if day_night != null:
		var current_day := int(
			day_night.get("current_day")
		)

		day_night.set(
			"current_day",
			current_day + 1
		)

		day_night.set(
			"current_hour",
			7.0
		)

		day_night.call("update_lighting")

		day_night.emit_signal(
			"day_started",
			current_day + 1
		)

		day_night.emit_signal(
			"time_changed",
			7,
			0
		)

	show_message(
		"Good morning! Health fully restored."
	)


# =====================================
# COOKING
# =====================================

func cook_soup() -> void:
	if inventory_count("Mushroom") < 2:
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_message(
			"Recipe requires 2 Mushrooms."
		)

		return

	var current := int(player.get("health"))
	var maximum := int(player.get("max_health"))

	if current >= maximum:
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_message(
			"You're already at full health."
		)

		return

	if remove_item("Mushroom", 2):
		AudioFX.sfx(get_tree(), "potion")
		player.call("heal", 5)

		show_message(
			"Cooked mushroom soup! Recovered up to 5 HP."
		)


# =====================================
# CRAFTING
# =====================================

func craft_potion() -> void:
	if inventory_count("Slime Gel") < 2:
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_message(
			"Crafting requires 2 Slime Gels."
		)

		return

	if remove_item("Slime Gel", 2):
		AudioFX.sfx(get_tree(), "craft")
		add_item("Healing Potion", 1, true)

		show_message(
			"Crafted 1 Healing Potion!"
		)


func recycle_materials() -> void:
	if inventory_count("Toxic Gel") < 1:
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_message(
			"Recycling requires 1 Toxic Gel."
		)

		return

	if remove_item("Toxic Gel", 1):
		AudioFX.sfx(get_tree(), "recycle")
		add_item("Metal Scrap", 2, true)

		show_message(
			"Recycled Toxic Gel into 2 Metal Scraps."
		)


# =====================================
# WEAPON BENCH
# =====================================

func open_weapon_bench() -> void:
	weapon_bench_open = true
	weapon_bench_index = 0
	message_timer = 0.0
	if is_instance_valid(player):
		player.set_input_locked(true)
	AudioFX.sfx(get_tree(), "ui_open")
	if ui != null:
		ui.queue_redraw()


func close_weapon_bench() -> void:
	if not weapon_bench_open:
		return
	weapon_bench_open = false
	if is_instance_valid(player):
		player.set_input_locked(false)
	AudioFX.sfx(get_tree(), "ui_close")


func _get_companion() -> Node:
	if is_instance_valid(player) and player.has_method("get_companion_system"):
		return player.call("get_companion_system")
	return null


func _bench_entry_info(id: String) -> Dictionary:
	if LumaDB.has_module(id):
		return LumaDB.get_module(id)
	return WeaponDB.get_weapon(id)


func _bench_owned(id: String) -> bool:
	if LumaDB.has_module(id):
		var comp := _get_companion()
		return comp != null and bool(comp.call("has_module", id))
	return combat_manager != null and bool(combat_manager.call("has_weapon", id))


func _bench_summary(id: String) -> String:
	if LumaDB.has_module(id):
		return LumaDB.summary(id)
	return WeaponDB.summary(id)


func forge_weapon(id: String) -> bool:
	if combat_manager == null:
		return false
	if not LumaDB.has_module(id) and not WeaponDB.has_weapon(id):
		return false
	var data := _bench_entry_info(id)
	if _bench_owned(id):
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_message("Already forged: %s." % str(data["name"]))
		return false
	var recipe := WeaponDB.bench_recipe(id)
	if recipe.is_empty():
		return false
	var is_module := LumaDB.has_module(id)
	if is_module and _get_companion() == null:
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_message("Luma's module socket is not available.")
		return false

	var scrap_cost := int(recipe.get("scrap", 0))
	var crystal_cost := int(recipe.get("crystal", 0))
	var coin_cost := int(recipe.get("coins", 0))
	var scrap_have := inventory_count("Metal Scrap")
	var crystal_have := inventory_count("Energy Crystal")
	var coin_have := int(combat_manager.get("coins"))

	if scrap_have < scrap_cost or crystal_have < crystal_cost or coin_have < coin_cost:
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_message("Need %d Scrap, %d Crystal, %d Gold (you have %d/%d/%d)." % [
			scrap_cost, crystal_cost, coin_cost, scrap_have, crystal_have, coin_have
		])
		return false

	if scrap_cost > 0:
		remove_item("Metal Scrap", scrap_cost)
	if crystal_cost > 0:
		remove_item("Energy Crystal", crystal_cost)
	if coin_cost > 0:
		combat_manager.call("spend_coins", coin_cost)

	if is_module:
		_get_companion().call("unlock_module", id)
		AudioFX.sfx(get_tree(), "craft")
		show_message("Forged %s! Play as Luma [Tab], press X to swap." % str(data["name"]))
	else:
		combat_manager.call("unlock_weapon", id)
		AudioFX.sfx(get_tree(), "craft")
		show_message("Forged %s! Press X to swap weapons." % str(data["name"]))
	return true


# =====================================
# SHOPPING
# =====================================

func purchase(item: String, price: int) -> void:
	var success := bool(
		combat_manager.call(
			"spend_coins",
			price
		)
	)

	if not success:
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_message("Not enough copper coins.")
		return

	AudioFX.sfx(get_tree(), "purchase")
	add_item(item, 1, true)

	show_message(
		"Purchased 1 " + item + "."
	)


# =====================================
# CHESTS
# =====================================

func open_chest(
	id: String,
	item: String,
	amount: int
) -> void:
	if opened_chests.get(id, false):
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_message("This chest is empty.")
		return

	AudioFX.sfx(get_tree(), "chest_open")
	opened_chests[id] = true

	player.set_meta(
		"opened_chests",
		opened_chests
	)

	add_item(item, amount, true)

	show_message(
		"Found %d %s!" % [amount, item]
	)

	room_art.queue_redraw()


func restore_chests(data: Dictionary) -> void:
	opened_chests = data.duplicate(true)

	player.set_meta(
		"opened_chests",
		opened_chests
	)


# =====================================
# DRAWING HELPERS
# =====================================

func rect(
	x: float,
	y: float,
	w: float,
	h: float,
	color: String
) -> void:
	room_art.draw_rect(
		Rect2(x, y, w, h),
		Color(color)
	)


func draw_room() -> void:
	if not inside:
		return

	draw_floor()
	draw_walls()
	draw_windows()
	draw_rug()

	for item in furniture:
		draw_furniture(item)

	draw_exit()


func draw_floor() -> void:
	rect(0, 0, 480, 270, "302a33")

	var plank := "926445"
	var highlight := "b78355"
	var dark := "684735"

	if current_room == "workshop":
		plank = "626572"
		highlight = "797f89"
		dark = "414653"

	if current_room == "research":
		plank = "4c5a65"
		highlight = "667786"
		dark = "333d4b"

	for row in range(16):
		var y := 57 + row * 13

		rect(12, y, 456, 12, plank)

		rect(12, y, 456, 1, highlight)

		for column in range(8):
			var x := 18 + column * 64

			if row % 2 == 0:
				x += 29

			if x < 465:
				rect(x, y, 1, 12, dark)

				rect(x + 3, y + 3, 1, 1, dark)

	# Ambient floor shadows
	rect(13, 67, 454, 5, dark)
	rect(13, 72, 5, 177, dark)
	rect(462, 72, 5, 177, dark)


func draw_walls() -> void:
	rect(0, 0, 480, 71, "302c37")

	rect(8, 5, 464, 60, "80583f")

	for row in range(7):
		rect(
			12,
			8 + row * 8,
			456,
			7,
			"ae774d"
		)

		rect(
			12,
			8 + row * 8,
			456,
			1,
			"c49160"
		)

	for x in [12, 117, 230, 351, 458]:
		rect(x, 3, 10, 67, "493734")
		rect(x + 2, 4, 6, 62, "81593f")
		rect(x + 3, 4, 2, 62, "ab7650")

	rect(0, 63, 480, 9, "40323a")
	rect(0, 64, 480, 3, "76503e")

	rect(0, 0, 15, 270, "2b2935")
	rect(465, 0, 15, 270, "2b2935")

	rect(0, 250, 215, 20, "332d39")
	rect(265, 250, 215, 20, "332d39")


func draw_windows() -> void:
	for x in [43, 384]:
		rect(x, 13, 47, 42, "3b3236")
		rect(x + 3, 16, 41, 36, "885b42")

		var window_color := "ffdb88"

		if current_room == "research":
			window_color = "6c99b1"

		rect(x + 6, 19, 35, 30, window_color)

		rect(x + 22, 17, 4, 35, "604337")
		rect(x + 5, 32, 37, 3, "604337")

		rect(x - 3, 54, 53, 5, "533b34")
		rect(x - 2, 54, 51, 2, "bf8758")

		room_art.draw_rect(
			Rect2(x + 5, 72, 39, 31),
			Color(1.0, 0.80, 0.42, 0.08)
		)


func draw_rug() -> void:
	var rug_color := "9a4e43"

	if current_room == "store":
		rug_color = "527765"

	if current_room == "research":
		rug_color = "414d68"

	if current_room == "workshop":
		rug_color = "555260"

	rect(165, 119, 150, 90, "382e38")
	rect(168, 121, 144, 85, rug_color)

	rect(173, 126, 134, 75, "d09a67")
	rect(176, 129, 128, 69, rug_color)

	for i in range(12):
		rect(
			172 + i * 12,
			207,
			3,
			4,
			"d7aa74"
		)


func draw_furniture(item: Dictionary) -> void:
	var pos: Vector2 = item["pos"]
	var size: Vector2 = item["size"]

	var x := pos.x - size.x * 0.5
	var y := pos.y - size.y * 0.5

	rect(
		x + 3,
		y + 5,
		size.x,
		size.y,
		"514039"
	)

	match item["id"]:

		"bed":
			draw_bed(x, y, size)

		"kitchen":
			draw_kitchen(x, y, size)

		"table":
			draw_table(x, y, size)

		"chest":
			draw_chest(
				x,
				y,
				size,
				str(item["action"])
			)

		"machine":
			draw_machine(x, y, size)

		"workbench":
			draw_workbench(x, y, size)

		"weapon_bench":
			draw_weapon_bench_furniture(x, y, size)

		"shelf":
			draw_shelf(x, y, size)


func draw_weapon_bench_furniture(x: float, y: float, size: Vector2) -> void:
	rect(x, y, size.x, size.y, "2b2633")
	rect(x + 2, y + 2, size.x - 4, size.y - 4, "7a6a58")
	rect(x + 4, y + 4, size.x - 8, 4, "a58e72")
	rect(x + 4, y + 8, size.x - 8, 1, "5c5044")
	# Spark Baton on the rack
	rect(x + 10, y + 15, 15, 3, "d8c06a")
	rect(x + 23, y + 12, 5, 8, "65e8d6")
	rect(x + 11, y + 16, 10, 1, "ffe27a")
	# Signal Lance
	rect(x + 35, y + 16, 22, 2, "c6cdd4")
	rect(x + 54, y + 12, 5, 9, "65e8d6")
	# Rail Maul
	rect(x + 67, y + 14, 4, 16, "8a5d3b")
	rect(x + 62, y + 10, 14, 9, "29283b")
	rect(x + 63, y + 11, 12, 7, "a7b0b8")
	rect(x + 63, y + 11, 12, 2, "c97542")


func draw_bed(
	x: float,
	y: float,
	size: Vector2
) -> void:
	rect(x, y, size.x, size.y, "3b3035")

	rect(
		x + 3,
		y + 3,
		size.x - 6,
		size.y - 6,
		"9a6747"
	)

	rect(x + 6, y + 5, 68, 38, "dbb98c")

	rect(x + 8, y + 7, 22, 33, "fff0c9")
	rect(x + 11, y + 9, 16, 28, "e8dac1")

	rect(x + 32, y + 5, 42, 38, "486b88")
	rect(x + 34, y + 6, 37, 4, "7296ae")

	for i in range(4):
		rect(
			x + 36 + i * 9,
			y + 10,
			2,
			31,
			"5c829b"
		)


func draw_kitchen(
	x: float,
	y: float,
	size: Vector2
) -> void:
	rect(x, y, size.x, size.y, "292b36")

	rect(
		x + 2,
		y + 2,
		size.x - 4,
		size.y - 4,
		"697985"
	)

	rect(x + 7, y + 6, 37, 22, "343743")
	rect(x + 51, y + 6, 35, 22, "343743")

	for offset in [24, 68]:
		room_art.draw_circle(
			Vector2(x + offset, y + 17),
			8,
			Color("c56843")
		)

		room_art.draw_circle(
			Vector2(x + offset, y + 17),
			5,
			Color("f7b354")
		)

	rect(x + 14, y + 7, 20, 17, "3b4651")
	rect(x + 16, y + 6, 16, 4, "a1abb1")

	for i in range(3):
		var phase := fmod(
			elapsed * 0.5 + i * 0.33,
			1.0
		)

		room_art.draw_rect(
			Rect2(
				x + 22 + phase * 8,
				y - phase * 20,
				4,
				4
			),
			Color(
				0.92,
				0.91,
				0.84,
				(1.0 - phase) * 0.5
			)
		)


func draw_table(
	x: float,
	y: float,
	size: Vector2
) -> void:
	rect(x, y, size.x, size.y, "372e36")

	rect(
		x + 2,
		y + 2,
		size.x - 4,
		size.y - 4,
		"996345"
	)

	for i in range(4):
		rect(
			x + 3,
			y + 3 + i * 7,
			size.x - 6,
			5,
			"b37c50"
		)

	rect(x + 14, y + 7, 23, 17, "ded2a7")

	for i in range(4):
		rect(
			x + 17,
			y + 10 + i * 3,
			15,
			1,
			"947b62"
		)

	rect(x + 45, y + 10, 9, 12, "5e796c")
	rect(x + 47, y + 8, 5, 4, "a9b890")


func draw_chest(
	x: float,
	y: float,
	size: Vector2,
	id: String
) -> void:
	rect(x, y, size.x, size.y, "302b35")

	rect(
		x + 2,
		y + 2,
		size.x - 4,
		size.y - 4,
		"97603f"
	)

	rect(
		x + 3,
		y + 3,
		size.x - 6,
		7,
		"c18a55"
	)

	for offset in [7, 31]:
		rect(
			x + offset,
			y + 2,
			4,
			size.y - 4,
			"586474"
		)

	if opened_chests.get(id, false):
		rect(
			x + 4,
			y + 5,
			size.x - 8,
			9,
			"292533"
		)
	else:
		rect(x + 18, y + 8, 8, 8, "f0bf62")
		rect(x + 21, y + 10, 2, 4, "6d4937")


func draw_machine(
	x: float,
	y: float,
	size: Vector2
) -> void:
	rect(x, y, size.x, size.y, "262835")

	rect(
		x + 3,
		y + 3,
		size.x - 6,
		size.y - 6,
		"606f7c"
	)

	rect(x + 9, y + 7, 38, 25, "262d3a")

	rect(x + 12, y + 10, 32, 19, "427a80")

	for i in range(4):
		rect(
			x + 15,
			y + 12 + i * 4,
			24 - i * 3,
			2,
			"72d7c8"
		)

	var light := "efac58"

	if int(elapsed * 2.0) % 2 == 0:
		light = "7ff7d5"

	rect(x + 56, y + 10, 12, 8, light)

	rect(x + 56, y + 22, 12, 8, "a95743")


func draw_workbench(
	x: float,
	y: float,
	size: Vector2
) -> void:
	draw_table(x, y, size)

	rect(x + 47, y + 4, 38, 24, "424a56")

	rect(x + 53, y + 13, 23, 4, "c2c6c2")

	rect(x + 76, y + 9, 8, 12, "838f9c")

	rect(x + 51, y + 12, 10, 6, "c86744")


func draw_shelf(
	x: float,
	y: float,
	size: Vector2
) -> void:
	rect(x, y, size.x, size.y, "3e3035")

	rect(
		x + 3,
		y + 3,
		size.x - 6,
		size.y - 6,
		"8a5740"
	)

	var colors := [
		"df5955",
		"78c8ac",
		"d08eda",
		"e7c56a"
	]

	for row in range(2):
		for column in range(6):
			var px := x + 8 + column * 13
			var py := y + 6 + row * 15

			rect(
				px,
				py,
				7,
				9,
				colors[(row + column) % 4]
			)

			rect(
				px + 2,
				py - 2,
				3,
				3,
				"dfb976"
			)

		rect(
			x + 3,
			y + 15 + row * 15,
			size.x - 6,
			3,
			"563b35"
		)


func draw_exit() -> void:
	rect(215, 244, 50, 26, "95714e")
	rect(218, 246, 44, 24, "bd9460")

	for i in range(5):
		rect(
			219 + i * 9,
			246,
			1,
			24,
			"896344"
		)


# =====================================
# INTERACTION INTERFACE
# =====================================

func draw_interface() -> void:
	if transitioning:
		ui.draw_rect(
			Rect2(0, 0, 480, 270),
			Color(0.02, 0.02, 0.04, fade)
		)

		return

	if get_tree().paused or bool(player.get_meta("on_title_screen", false)):
		return

	if bool(player.get_meta("inside_lab", false)) or bool(player.get_meta("inside_city", false)):
		return

	if weapon_bench_open:
		_draw_weapon_bench_menu()
		return

	var prompt := ""

	if inside:
		var local_position := (
			player.global_position - ROOM_ORIGIN
		)

		if local_position.distance_to(
			Vector2(240, 235)
		) < 34.0:

			prompt = "[R] Leave building"

		else:
			var index := nearest_furniture()

			if index >= 0:
				prompt = (
					"[R] " +
					str(furniture[index]["title"])
				)

	else:
		var door := nearest_door()

		if not door.is_empty():
			prompt = (
				"[R] Enter " +
				str(room_names[door])
			)

	if not prompt.is_empty():
		draw_ui_panel(
			85,
			187,
			310,
			23
		)

		ui.draw_string(
			font,
			Vector2(90, 202),
			prompt,
			HORIZONTAL_ALIGNMENT_CENTER,
			300,
			10,
			Color("ffdf9e")
		)

	if message_timer > 0.0:
		draw_ui_panel(
			35,
			75,
			410,
			25
		)

		ui.draw_string(
			font,
			Vector2(40, 91),
			message,
			HORIZONTAL_ALIGNMENT_CENTER,
			400,
			10,
			Color("fff1cf")
		)


func _draw_weapon_bench_menu() -> void:
	ui.draw_rect(Rect2(0, 0, 480, 270), Color(0.05, 0.05, 0.1, 0.55))
	draw_ui_panel(70, 16, 340, 236)
	ui.draw_string(font, Vector2(80, 38), "WEAPON BENCH", HORIZONTAL_ALIGNMENT_CENTER, 320, 14, Color("#FFD881"))
	ui.draw_line(Vector2(90, 45), Vector2(390, 45), Color("#8D7659"), 1.0)

	var coins := int(combat_manager.get("coins")) if combat_manager != null else 0
	for i in range(WeaponDB.BENCH_RECIPES.size()):
		var recipe: Dictionary = WeaponDB.BENCH_RECIPES[i]
		var id := str(recipe["id"])
		var is_module := LumaDB.has_module(id)
		var data := _bench_entry_info(id)
		var owned := _bench_owned(id)
		var row_y := 66 + i * 36
		var selected := i == weapon_bench_index
		if selected:
			ui.draw_rect(Rect2(80, row_y - 12, 320, 32), Color(0.23, 0.22, 0.32, 0.95))
			ui.draw_rect(Rect2(80, row_y - 12, 2, 32), Color("#65E8D6"))
		var name_col := Color("#FFD881") if selected else Color("#F7E7BC")
		ui.draw_string(font, Vector2(90, row_y), str(data["name"]), HORIZONTAL_ALIGNMENT_LEFT, 150, 10, name_col)
		if is_module:
			ui.draw_string(font, Vector2(236, row_y), "LUMA", HORIZONTAL_ALIGNMENT_LEFT, 36, 7, Color("#B58CFF"))
		ui.draw_string(font, Vector2(90, row_y + 10), _bench_summary(id), HORIZONTAL_ALIGNMENT_LEFT, 200, 7, Color("#9FB1BD"))
		var status_col := Color("#A6D875") if owned else Color("#FFDF9E")
		var status_text := "OWNED" if owned else "%dg  %d Scrap  %d Crystal" % [
			int(recipe["coins"]), int(recipe["scrap"]), int(recipe["crystal"])
		]
		ui.draw_string(font, Vector2(250, row_y), status_text, HORIZONTAL_ALIGNMENT_RIGHT, 142, 8, status_col)
		ui.draw_string(font, Vector2(90, row_y + 19), str(data["description"]), HORIZONTAL_ALIGNMENT_LEFT, 306, 8, Color("#C9D6DE"))

	ui.draw_string(font, Vector2(80, 214), "UP/DOWN select  •  ENTER/R forge  •  ESC close", HORIZONTAL_ALIGNMENT_CENTER, 320, 8, Color("#9FB1BD"))
	ui.draw_string(font, Vector2(80, 225), "Gold: %d" % coins, HORIZONTAL_ALIGNMENT_CENTER, 320, 8, Color("#FFDF9E"))
	if message_timer > 0.0 and message != "":
		ui.draw_string(font, Vector2(80, 240), message, HORIZONTAL_ALIGNMENT_CENTER, 320, 8, Color("#FFF1CF"))


func draw_ui_panel(
	x: int,
	y: int,
	w: int,
	h: int
) -> void:
	ui.draw_rect(
		Rect2(x, y, w, h),
		Color("262431")
	)

	ui.draw_rect(
		Rect2(x + 1, y + 1, w - 2, h - 2),
		Color("a47a52")
	)

	ui.draw_rect(
		Rect2(x + 3, y + 3, w - 6, h - 6),
		Color("393545")
	)

