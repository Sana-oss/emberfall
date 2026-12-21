extends Node2D
class_name ChapterTwo

signal objective_changed(objective: String)
signal chapter_message(message: String)
signal laboratory_completed

const DEVICE_SCRIPT = preload(
	"res://Scripts/Chapter2/IndustrialDevice.gd"
)

const DRONE_SCRIPT = preload(
	"res://Scripts/Enemies/SecurityDrone.gd"
)

const AudioFX = preload(
	"res://Scripts/Systems/AudioManager.gd"
)

@export var player: CharacterBody2D
@export var objects: Node2D
@export var companion_system: Node
@export var combat_manager: Node
@export var game_director: Node

const LAB_ORIGIN := Vector2(3200, 400)
const LAB_SIZE := Vector2(960, 480)

const ELEVATOR_POSITION := Vector2(880, 846)
const ELEVATOR_PROMPT_RADIUS := 64.0
const LAB_EXIT_PROMPT_RADIUS := 60.0

const LUMA_POSITION := Vector2(3620, 560)

const OUTLINE := Color("#29283B")
const BRASS := Color("#A47A52")
const GOLD := Color("#FFD881")
const ENERGY := Color("#65E8D6")
const LOCKED := Color("#A94E3D")
const PANEL_BG := Color(0.14, 0.13, 0.20, 0.94)

var chapter_started := false
var inside_lab := false
var chapter_completed := false

var generator_repaired := false
var first_relay_active := false
var second_relay_active := false
var mechanical_switch_active := false

var drone_kills := 0

var device_states := {}
var defeated_drones := {}

var devices := {}

var current_objective := ""

var camera_limits := {}

var message_timer := 0.0
var current_message := ""

var interface_layer: CanvasLayer
var prompt_overlay: Control
var message_label: Label
var objective_label: Label
var font: Font

var waiting_luma: Node2D

var elapsed := 0.0


func _ready() -> void:
	font = ThemeDB.fallback_font
	if player == null or objects == null:
		push_error("ChapterTwo references are missing.")
		return

	build_laboratory()

	create_devices()
	create_waiting_luma()
	create_interface()

	update_objective()


func _process(delta: float) -> void:
	if player == null:
		return

	elapsed += delta

	if message_timer > 0.0:
		message_timer -= delta

		if message_timer <= 0.0:
			message_label.visible = false

	if waiting_luma != null:
		waiting_luma.visible = not bool(
			companion_system.get("luma_unlocked")
		)

	objective_label.visible = inside_lab and not bool(player.get_meta("on_title_screen", false))

	if prompt_overlay != null:
		prompt_overlay.queue_redraw()

	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if player == null:
		return

	if get_tree().paused:
		return

	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	if event.keycode != KEY_R:
		return

	if player.get("is_dead") == true or bool(player.get_meta("on_title_screen", false)):
		return

	if bool(player.get_meta("inside_building", false)) or bool(player.get_meta("inside_city", false)):
		return

	if not inside_lab:
		if player.global_position.distance_to(
			ELEVATOR_POSITION
		) <= ELEVATOR_PROMPT_RADIUS:
			get_viewport().set_input_as_handled()

			var ch1_done := game_director != null and bool(game_director.get("chapter_complete"))
			if not ch1_done:
				AudioFX.sfx(get_tree(), "ui_cancel")
				show_message(
					"The elevator has no power. Defeat Guardian MK-01, then restore railway power at the terminal [F]."
				)
				return

			enter_laboratory()
		return

	var exit_position := LAB_ORIGIN + Vector2(76, 400)

	if player.global_position.distance_to(
		exit_position
	) <= LAB_EXIT_PROMPT_RADIUS:
		exit_laboratory()

		get_viewport().set_input_as_handled()
		return

	if player.global_position.distance_to(
		LUMA_POSITION
	) <= 38.0:
		if not companion_system.get("luma_unlocked"):
			rescue_luma()

			get_viewport().set_input_as_handled()
			return

	var nearest_device = null
	var nearest_distance := INF

	for device in devices.values():
		if device.active:
			continue

		var distance := player.global_position.distance_to(
			device.interaction_point()
		)

		if distance < nearest_distance:
			if device.can_interact(player):
				nearest_device = device
				nearest_distance = distance

	if nearest_device != null:
		nearest_device.interact(
			player,
			companion_system
		)

		get_viewport().set_input_as_handled()


func build_laboratory() -> void:
	create_wall(0, 0, 960, 16)
	create_wall(0, 464, 960, 16)

	create_wall(0, 0, 16, 480)
	create_wall(944, 0, 16, 480)

	# Main security wall.
	create_wall(560, 16, 32, 192)
	create_wall(560, 272, 32, 192)

	# Laboratory partitions.
	create_wall(235, 16, 16, 114)
	create_wall(235, 200, 16, 110)

	# Storage room.
	create_wall(16, 300, 104, 16)
	create_wall(168, 300, 83, 16)

	# Archive wall.
	create_wall(745, 16, 16, 120)
	create_wall(745, 206, 16, 258)


func create_wall(
	x: float,
	y: float,
	width: float,
	height: float
) -> void:
	var wall := StaticBody2D.new()

	add_child(wall)

	wall.global_position = LAB_ORIGIN + Vector2(
		x + width * 0.5,
		y + height * 0.5
	)

	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()

	shape.size = Vector2(width, height)

	collision.shape = shape

	wall.add_child(collision)

	var visual := Polygon2D.new()

	visual.polygon = PackedVector2Array([
		Vector2(-width / 2.0, -height / 2.0),
		Vector2(width / 2.0, -height / 2.0),
		Vector2(width / 2.0, height / 2.0),
		Vector2(-width / 2.0, height / 2.0)
	])

	visual.color = Color("#425565")

	wall.add_child(visual)


func create_devices() -> void:
	add_device(
		"generator",
		DEVICE_SCRIPT.DeviceType.GENERATOR,
		Vector2(125, 210)
	)

	add_device(
		"relay_a",
		DEVICE_SCRIPT.DeviceType.ENERGY_RELAY,
		Vector2(340, 360)
	)

	add_device(
		"relay_b",
		DEVICE_SCRIPT.DeviceType.ENERGY_RELAY,
		Vector2(475, 95)
	)

	add_device(
		"switch",
		DEVICE_SCRIPT.DeviceType.PRESSURE_SWITCH,
		Vector2(390, 250)
	)

	add_device(
		"security_door",
		DEVICE_SCRIPT.DeviceType.STEEL_DOOR,
		Vector2(576, 272)
	)

	add_device(
		"storage_panel",
		DEVICE_SCRIPT.DeviceType.SECRET_PANEL,
		Vector2(144, 316)
	)

	add_device(
		"storage_chest",
		DEVICE_SCRIPT.DeviceType.TREASURE,
		Vector2(205, 405)
	)

	add_device(
		"damaged_crate",
		DEVICE_SCRIPT.DeviceType.BREAKABLE_CRATE,
		Vector2(300, 125)
	)

	add_device(
		"archive_terminal",
		DEVICE_SCRIPT.DeviceType.ENERGY_RELAY,
		Vector2(875, 255)
	)


func add_device(
	id: String,
	type: int,
	local_position: Vector2
) -> void:
	var device = DEVICE_SCRIPT.new()

	device.device_id = id
	device.device_type = type

	device.name = id

	objects.add_child(device)

	device.global_position = LAB_ORIGIN + local_position

	device.activated.connect(on_device_activated)

	device.message_requested.connect(
		show_message
	)

	devices[id] = device


func create_waiting_luma() -> void:
	var visual_script = preload(
		"res://Scripts/Companions/LumaVisual.gd"
	)

	waiting_luma = visual_script.new()

	objects.add_child(waiting_luma)

	waiting_luma.global_position = LUMA_POSITION


func rescue_luma() -> void:
	if not generator_repaired:
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_message(
			"The containment system is offline. Repair the generator."
		)
		return

	companion_system.call("unlock_luma")

	waiting_luma.visible = false

	show_message(
		"Luma: You came! My bracelet can power those relays. TAB to switch."
	)

	update_objective()


func on_device_activated(id: String) -> void:
	device_states[id] = true

	match id:
		"generator":
			generator_repaired = true

		"relay_a":
			first_relay_active = true

		"relay_b":
			second_relay_active = true

		"switch":
			mechanical_switch_active = true

		"storage_chest":
			combat_manager.call(
				"add_item",
				"Energy Crystal",
				3
			)

			combat_manager.call(
				"add_item",
				"Healing Potion",
				2,
				true
			)

			combat_manager.call(
				"add_coins",
				45,
				true
			)

		"damaged_crate":
			combat_manager.call(
				"add_item",
				"Metal Scrap",
				4
			)

		"archive_terminal":
			if drone_kills < 3:
				device_states[id] = false
				devices[id].restore_state(false)
				AudioFX.sfx(get_tree(), "ui_cancel")

				show_message(
					"Security lockdown: destroy all three drones."
				)

				return

			AudioFX.sfx(get_tree(), "terminal")
			complete_chapter()

	check_security_door()
	update_objective()


func check_security_door() -> void:
	if generator_repaired \
	and first_relay_active \
	and second_relay_active \
	and mechanical_switch_active:
		if not devices["security_door"].active:
			devices["security_door"].activate()

			show_message(
				"Security door unlocked."
			)

			spawn_drones()


func spawn_drones() -> void:
	var spawn_positions := [
		Vector2(655, 120),
		Vector2(685, 355),
		Vector2(855, 185)
	]

	for i in range(spawn_positions.size()):
		var id := "drone_%d" % i

		if defeated_drones.get(id, false):
			continue

		if objects.get_node_or_null(id) != null:
			continue

		var drone = DRONE_SCRIPT.new()

		drone.name = id
		drone.player = player

		drone.position = objects.to_local(
			LAB_ORIGIN + spawn_positions[i]
		)

		objects.add_child(drone)

		drone.defeated.connect(
			on_drone_defeated.bind(id)
		)

		drone.damage_received.connect(
			on_drone_damaged
		)


func on_drone_damaged(
	hit_position: Vector2,
	amount: int
) -> void:
	combat_manager.call(
		"show_floating_text",
		hit_position,
		str(amount),
		Color("#FFD881")
	)


func on_drone_defeated(
	death_position: Vector2,
	xp: int,
	loot: String,
	id: String
) -> void:
	if defeated_drones.get(id, false):
		return

	defeated_drones[id] = true

	drone_kills += 1

	combat_manager.call(
		"add_experience",
		xp
	)

	combat_manager.call(
		"add_item",
		loot,
		2
	)

	combat_manager.call(
		"add_coins",
		8,
		true
	)

	combat_manager.call(
		"create_particles",
		death_position,
		Color("#65E8D6"),
		18
	)

	update_objective()


func complete_chapter() -> void:
	if chapter_completed:
		return

	chapter_completed = true
	AudioFX.sfx(get_tree(), "chapter_complete")

	combat_manager.call(
		"add_experience",
		200
	)

	combat_manager.call(
		"add_coins",
		100,
		true
	)

	combat_manager.call(
		"add_item",
		"Archive Key",
		1,
		true
	)

	show_message(
		"Archive recovered! The missing train travelled to Vesper City. Exit via the platform [R] and board the Vesper Express."
	)

	laboratory_completed.emit()

	update_objective()


func update_objective() -> void:
	if chapter_completed:
		current_objective = "Chapter 2 complete: Exit via the platform, then board the Vesper Express."

	elif not generator_repaired:
		current_objective = "Repair the underground generator."

	elif not companion_system.get("luma_unlocked"):
		current_objective = "Find the mysterious survivor."

	elif not first_relay_active or not second_relay_active:
		var total := int(first_relay_active) + int(second_relay_active)

		current_objective = (
			"Luma: Activate electrical relays %d/2" % total
		)

	elif not mechanical_switch_active:
		current_objective = "Kai: Engage the mechanical switch."

	elif drone_kills < 3:
		current_objective = (
			"Destroy security drones %d/3" % drone_kills
		)

	else:
		current_objective = "Luma: Access the research archive."

	if objective_label != null:
		objective_label.text = current_objective

	objective_changed.emit(current_objective)


func enter_laboratory() -> void:
	if inside_lab:
		return

	inside_lab = true
	chapter_started = true
	AudioFX.sfx(get_tree(), "door_open")
	if game_director != null and game_director.has_method("clear_message"):
		game_director.call("clear_message")

	var camera := player.get_node_or_null(
		"Camera2D"
	) as Camera2D

	if camera != null:
		camera_limits = {
			"left": camera.limit_left,
			"right": camera.limit_right,
			"top": camera.limit_top,
			"bottom": camera.limit_bottom
		}

		camera.limit_left = int(LAB_ORIGIN.x)
		camera.limit_top = int(LAB_ORIGIN.y)

		camera.limit_right = int(
			LAB_ORIGIN.x + LAB_SIZE.x
		)

		camera.limit_bottom = int(
			LAB_ORIGIN.y + LAB_SIZE.y
		)

	player.global_position = LAB_ORIGIN + Vector2(
		76,
		370
	)

	player.velocity = Vector2.ZERO

	companion_system.call("reset_follower")

	player.set_meta("inside_lab", true)

	if camera != null:
		camera.reset_smoothing()

	show_message(
		"Underground Station 07 — Research Division"
	)

	update_objective()


func exit_laboratory() -> void:
	if not inside_lab:
		return

	inside_lab = false
	AudioFX.sfx(get_tree(), "door_close")

	var camera := player.get_node_or_null(
		"Camera2D"
	) as Camera2D

	if camera != null:
		camera.limit_left = int(
			camera_limits.get("left", 0)
		)

		camera.limit_right = int(
			camera_limits.get("right", 1600)
		)

		camera.limit_top = int(
			camera_limits.get("top", 0)
		)

		camera.limit_bottom = int(
			camera_limits.get("bottom", 1200)
		)

	player.global_position = ELEVATOR_POSITION + Vector2(
		0,
		20
	)

	player.velocity = Vector2.ZERO

	player.set_meta("inside_lab", false)

	companion_system.call("reset_follower")

	if camera != null:
		camera.reset_smoothing()

	show_message(
		"Mossbrook — Railway District. Board the Vesper Express at the Mossbrook platform!"
	)


func elevator_unlocked() -> bool:
	return game_director != null and bool(game_director.get("chapter_complete"))


func is_near_elevator() -> bool:
	if player == null:
		return false
	return player.global_position.distance_to(ELEVATOR_POSITION) <= ELEVATOR_PROMPT_RADIUS


func is_near_lab_exit() -> bool:
	if player == null:
		return false
	return player.global_position.distance_to(LAB_ORIGIN + Vector2(76, 400)) <= LAB_EXIT_PROMPT_RADIUS


func current_prompt_text() -> String:
	if not _prompt_allowed():
		return ""
	if inside_lab:
		return "[R] Exit to Mossbrook" if is_near_lab_exit() else ""
	if is_near_elevator():
		if elevator_unlocked():
			return "[R] Enter Station 07 Elevator"
		return "[R] Elevator Locked — Restore Railway Power"
	return ""


func _prompt_allowed() -> bool:
	if player == null:
		return false
	if get_tree().paused:
		return false
	if player.get("is_dead") == true or bool(player.get_meta("on_title_screen", false)):
		return false
	if bool(player.get_meta("inside_building", false)) or bool(player.get_meta("inside_city", false)):
		return false
	return true


func _draw_prompt() -> void:
	if prompt_overlay == null:
		return
	if not _prompt_allowed():
		return
	var txt := current_prompt_text()
	if txt.is_empty():
		return
	var lit := true if inside_lab else elevator_unlocked()
	_draw_prompt_panel(txt, GOLD if lit else Color("#E8927C"))


func _draw_prompt_panel(txt: String, color: Color) -> void:
	prompt_overlay.draw_rect(Rect2(76, 180, 328, 22), PANEL_BG)
	prompt_overlay.draw_rect(Rect2(76, 180, 328, 22), BRASS, false, 1.0)
	prompt_overlay.draw_string(font, Vector2(82, 194), txt, HORIZONTAL_ALIGNMENT_CENTER, 316, 9, color)


func create_interface() -> void:
	interface_layer = CanvasLayer.new()
	interface_layer.layer = 19

	add_child(interface_layer)

	prompt_overlay = Control.new()
	prompt_overlay.name = "PromptOverlay"
	interface_layer.add_child(prompt_overlay)
	prompt_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_overlay.draw.connect(_draw_prompt)

	message_label = Label.new()

	interface_layer.add_child(message_label)

	message_label.position = Vector2(16, 207)
	message_label.size = Vector2(448, 54)

	message_label.autowrap_mode = (
		TextServer.AUTOWRAP_WORD_SMART
	)

	message_label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	message_label.add_theme_font_size_override(
		"font_size",
		11
	)

	message_label.add_theme_color_override(
		"font_color",
		Color("#FFD881")
	)

	message_label.add_theme_color_override(
		"font_outline_color",
		Color("#191925")
	)

	message_label.add_theme_constant_override(
		"outline_size",
		4
	)

	message_label.visible = false

	objective_label = Label.new()

	interface_layer.add_child(objective_label)

	objective_label.position = Vector2(128, 8)
	objective_label.size = Vector2(236, 40)

	objective_label.autowrap_mode = (
		TextServer.AUTOWRAP_WORD_SMART
	)

	objective_label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	objective_label.add_theme_font_size_override(
		"font_size",
		10
	)

	objective_label.add_theme_color_override(
		"font_color",
		Color("#65E8D6")
	)

	objective_label.add_theme_color_override(
		"font_outline_color",
		Color("#191925")
	)

	objective_label.add_theme_constant_override(
		"outline_size",
		3
	)


func show_message(message: String) -> void:
	current_message = message

	message_timer = 4.0

	if message != "":
		AudioFX.sfx(get_tree(), "message")

	message_label.text = message
	message_label.visible = true

	chapter_message.emit(message)


func get_save_data() -> Dictionary:
	return {
		"started": chapter_started,
		"completed": chapter_completed,
		"generator": generator_repaired,
		"relay_a": first_relay_active,
		"relay_b": second_relay_active,
		"switch": mechanical_switch_active,
		"drone_kills": drone_kills,
		"devices": device_states.duplicate(true),
		"drones": defeated_drones.duplicate(true)
	}


func restore_save_data(data: Dictionary) -> void:
	chapter_started = bool(
		data.get("started", false)
	)

	chapter_completed = bool(
		data.get("completed", false)
	)

	generator_repaired = bool(
		data.get("generator", false)
	)

	first_relay_active = bool(
		data.get("relay_a", false)
	)

	second_relay_active = bool(
		data.get("relay_b", false)
	)

	mechanical_switch_active = bool(
		data.get("switch", false)
	)

	drone_kills = int(
		data.get("drone_kills", 0)
	)

	device_states = data.get(
		"devices",
		{}
	).duplicate(true)

	defeated_drones = data.get(
		"drones",
		{}
	).duplicate(true)

	for id in devices:
		devices[id].restore_state(
			bool(device_states.get(id, false))
		)

	if devices["security_door"].active:
		spawn_drones()

	update_objective()


func _draw() -> void:
	# Outside elevator.
	var ex := ELEVATOR_POSITION.x
	var ey := ELEVATOR_POSITION.y
	var unlocked := elevator_unlocked()
	var elevator_color := ENERGY if unlocked else LOCKED
	var pulse := 0.5 + 0.5 * sin(elapsed * 5.0)

	# Landing pad under the doors.
	draw_rect(Rect2(ex - 28, ey + 2, 56, 6), Color("#1F2733"))
	draw_rect(Rect2(ex - 28, ey + 2, 56, 6), BRASS if unlocked else Color("#4A3B3A"), false, 1.0)

	# Powered glow and pulse ring around the elevator.
	if unlocked:
		draw_circle(Vector2(ex, ey - 12), 34.0 + pulse * 5.0, Color(ENERGY.r, ENERGY.g, ENERGY.b, 0.10 + 0.06 * pulse))
		draw_arc(Vector2(ex, ey + 4), 26.0 + pulse * 6.0, PI, TAU, 20, Color(ENERGY.r, ENERGY.g, ENERGY.b, 0.60 - 0.35 * pulse), 2.0)

		# Ground guide chevrons leading from the Railway Terminal to the elevator.
		for i in range(4):
			var cx := 824.0 + i * 14.0
			var cy := ey + 24.0
			var chev := Color(ENERGY.r, ENERGY.g, ENERGY.b, 0.45 + 0.40 * pulse)
			draw_line(Vector2(cx, cy - 6.0), Vector2(cx + 6.0, cy), chev, 2.0)
			draw_line(Vector2(cx + 6.0, cy), Vector2(cx, cy + 6.0), chev, 2.0)

	# Elevator body.
	draw_rect(Rect2(ex - 22, ey - 28, 44, 32), OUTLINE)
	draw_rect(Rect2(ex - 19, ey - 25, 38, 26), Color("#466479"))

	# Door recess + center seam (glows when powered).
	draw_rect(Rect2(ex - 13, ey - 22, 26, 22), Color("#33495C"))
	if unlocked:
		var seam := Color(ENERGY.r, ENERGY.g, ENERGY.b, 0.55 + 0.45 * pulse)
		draw_rect(Rect2(ex - 2, ey - 22, 4, 22), seam)
		# Little lift-direction chevrons beside the doors.
		var arrow_col := Color(ENERGY.r, ENERGY.g, ENERGY.b, 0.55 + 0.45 * pulse)
		draw_colored_polygon(PackedVector2Array([
			Vector2(ex - 8, ey - 13), Vector2(ex - 5, ey - 17), Vector2(ex - 2, ey - 13)
		]), arrow_col)
		draw_colored_polygon(PackedVector2Array([
			Vector2(ex + 2, ey - 13), Vector2(ex + 5, ey - 17), Vector2(ex + 8, ey - 13)
		]), arrow_col)
	else:
		draw_rect(Rect2(ex - 2, ey - 25, 4, 26), OUTLINE)

	# Status strip above the body.
	draw_rect(Rect2(ex - 10, ey - 32, 20, 4), elevator_color)

	# "STATION 07" sign above the body.
	draw_rect(Rect2(ex - 31, ey - 50, 62, 14), Color("#1B2230"))
	draw_rect(Rect2(ex - 31, ey - 50, 62, 14), BRASS if unlocked else Color("#6B4A44"), false, 1.0)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(ex - 29, ey - 40),
		"STATION 07",
		HORIZONTAL_ALIGNMENT_CENTER,
		58,
		7,
		GOLD if unlocked else Color("#C29A8E")
	)

	# Pulsing beacon on top of the sign.
	var beacon_y := ey - 55.0
	draw_circle(Vector2(ex, beacon_y), 10.0 + 4.0 * pulse, Color(elevator_color.r, elevator_color.g, elevator_color.b, 0.20 if unlocked else 0.12))
	draw_circle(Vector2(ex, beacon_y), 3.0, elevator_color)

	# Bobbing arrow over the sign once the elevator is powered.
	if unlocked:
		var bob := sin(elapsed * 4.0) * 1.5
		var ay := ey - 70.0 + bob
		draw_colored_polygon(PackedVector2Array([
			Vector2(ex, ay + 7.0), Vector2(ex - 6.0, ay), Vector2(ex + 6.0, ay)
		]), Color(ENERGY.r, ENERGY.g, ENERGY.b, 0.95))

	if not inside_lab:
		return

	# Industrial floor.
	draw_rect(
		Rect2(LAB_ORIGIN, LAB_SIZE),
		Color("#263843")
	)

	for x in range(60):
		for y in range(30):
			var tile_position := LAB_ORIGIN + Vector2(
				x * 16,
				y * 16
			)

			var tile_color := Color("#344957")

			if (x + y) % 3 == 0:
				tile_color = Color("#304451")

			draw_rect(
				Rect2(
					tile_position,
					Vector2(15, 15)
				),
				tile_color
			)

			if (x * 7 + y * 3) % 17 == 0:
				draw_rect(
					Rect2(
						tile_position + Vector2(3, 3),
						Vector2(2, 2)
					),
					Color("#617782")
				)

	# Yellow industrial markings.
	for i in range(28):
		var marker_position := LAB_ORIGIN + Vector2(
			25 + i * 32,
			280
		)

		draw_rect(
			Rect2(
				marker_position,
				Vector2(15, 3)
			),
			Color("#AA8050")
		)

	# Electrical conduits.
	var wire_color := Color("#715C49")

	if generator_repaired:
		wire_color = Color("#4B9C9D")

	draw_polyline(
		PackedVector2Array([
			LAB_ORIGIN + Vector2(125, 210),
			LAB_ORIGIN + Vector2(125, 250),
			LAB_ORIGIN + Vector2(340, 250),
			LAB_ORIGIN + Vector2(340, 360)
		]),
		wire_color,
		3.0
	)

	draw_polyline(
		PackedVector2Array([
			LAB_ORIGIN + Vector2(340, 250),
			LAB_ORIGIN + Vector2(475, 250),
			LAB_ORIGIN + Vector2(475, 95)
		]),
		wire_color,
		3.0
	)

	# Exit platform (glowing beacon guides the player back to Mossbrook).
	var exit_pulse := 0.5 + 0.5 * sin(elapsed * 5.0)
	var exit_center := LAB_ORIGIN + Vector2(76, 398)
	draw_circle(exit_center, 30.0 + exit_pulse * 5.0, Color(ENERGY.r, ENERGY.g, ENERGY.b, 0.07 + 0.06 * exit_pulse))
	draw_rect(
		Rect2(
			LAB_ORIGIN + Vector2(50, 382),
			Vector2(52, 36)
		),
		Color("#182932")
	)

	draw_rect(
		Rect2(
			LAB_ORIGIN + Vector2(52, 384),
			Vector2(48, 32)
		),
		Color("#53717A")
	)

	draw_rect(
		Rect2(
			LAB_ORIGIN + Vector2(52, 384),
			Vector2(48, 32)
		),
		BRASS.lerp(ENERGY, 0.35 + 0.55 * exit_pulse),
		false,
		1.0
	)

	draw_colored_polygon(PackedVector2Array([
		LAB_ORIGIN + Vector2(76, 386),
		LAB_ORIGIN + Vector2(70, 393),
		LAB_ORIGIN + Vector2(82, 393)
	]), Color(ENERGY.r, ENERGY.g, ENERGY.b, 0.65 + 0.35 * exit_pulse))

	draw_string(
		ThemeDB.fallback_font,
		LAB_ORIGIN + Vector2(54, 409),
		"EXIT [R]",
		HORIZONTAL_ALIGNMENT_CENTER,
		44,
		8,
		GOLD
	)
