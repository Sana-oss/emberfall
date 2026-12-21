@tool
extends StaticBody2D
class_name IndustrialDevice

signal activated(device_id: String)
signal message_requested(message: String)

enum DeviceType {
	GENERATOR,
	ENERGY_RELAY,
	STEEL_DOOR,
	BREAKABLE_CRATE,
	SECRET_PANEL,
	TREASURE,
	PRESSURE_SWITCH
}

@export var device_id := "device_01"

@export var device_type: DeviceType = DeviceType.GENERATOR:
	set(value):
		device_type = value
		queue_redraw()

@export var required_energy := 20.0

@export var active := false:
	set(value):
		active = value
		queue_redraw()

@export var interaction_distance := 37.0

var elapsed := 0.0
var collision: CollisionShape2D

const OUTLINE := Color("#29283B")
const STEEL := Color("#466479")
const LIGHT_STEEL := Color("#79909A")
const RUST := Color("#A94E3D")
const COPPER := Color("#D87945")
const ENERGY := Color("#65E8D6")
const GOLD := Color("#FFD881")
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	add_to_group("industrial_devices")

	create_collision()
	refresh_collision()


func create_collision() -> void:
	collision = CollisionShape2D.new()

	var shape := RectangleShape2D.new()

	match device_type:
		DeviceType.STEEL_DOOR:
			shape.size = Vector2(32, 64)
			collision.position = Vector2(0, -32)

		DeviceType.SECRET_PANEL:
			shape.size = Vector2(48, 16)
			collision.position = Vector2(0, -8)

		DeviceType.PRESSURE_SWITCH:
			shape.size = Vector2(24, 10)

		_:
			shape.size = Vector2(26, 16)
			collision.position = Vector2(0, -8)

	collision.shape = shape

	add_child(collision)


func refresh_collision() -> void:
	if collision == null:
		return

	var disabled := false

	if device_type == DeviceType.PRESSURE_SWITCH:
		disabled = true

	if active:
		if device_type in [
			DeviceType.STEEL_DOOR,
			DeviceType.BREAKABLE_CRATE,
			DeviceType.SECRET_PANEL
		]:
			disabled = true

	collision.set_deferred("disabled", disabled)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	elapsed += delta

	queue_redraw()


func interaction_point() -> Vector2:
	if device_type == DeviceType.STEEL_DOOR:
		return global_position - Vector2(0, 28)

	return global_position - Vector2(0, 6)


func can_interact(player: Node2D) -> bool:
	return player.global_position.distance_to(
		interaction_point()
	) <= interaction_distance


func interact(
	player: Node2D,
	companion: Node
) -> void:
	if not can_interact(player):
		return

	if active:
		return

	var is_luma := false

	if companion != null:
		is_luma = bool(companion.call("is_luma"))

	match device_type:
		DeviceType.GENERATOR:
			if is_luma:
				AudioFX.sfx(get_tree(), "ui_cancel")
				message_requested.emit(
					"Luma: Kai, can you repair this?"
				)
				return

			activate()

			message_requested.emit(
				"Kai repaired the generator."
			)

		DeviceType.ENERGY_RELAY:
			if not is_luma:
				AudioFX.sfx(get_tree(), "ui_cancel")
				message_requested.emit(
					"This circuit needs Luma's bracelet."
				)
				return

			var energy := float(companion.get("energy"))

			if energy < required_energy:
				AudioFX.sfx(get_tree(), "ui_cancel")
				message_requested.emit(
					"Not enough energy."
				)
				return

			companion.set(
				"energy",
				energy - required_energy
			)

			companion.set("energy_delay", 1.5)

			activate()

			message_requested.emit(
				"Electrical circuit activated."
			)

		DeviceType.BREAKABLE_CRATE:
			if is_luma:
				AudioFX.sfx(get_tree(), "ui_cancel")
				message_requested.emit(
					"Kai's wrench could break this."
				)
				return

			activate()

			message_requested.emit(
				"Kai smashed the damaged crate."
			)

		DeviceType.SECRET_PANEL:
			if not is_luma:
				AudioFX.sfx(get_tree(), "ui_cancel")
				message_requested.emit(
					"There is something behind this wall."
				)
				return

			activate()

			message_requested.emit(
				"Luma revealed a hidden passage."
			)

		DeviceType.STEEL_DOOR:
			AudioFX.sfx(get_tree(), "ui_cancel")
			message_requested.emit(
				"The industrial door is locked."
			)

		DeviceType.TREASURE:
			activate()

			message_requested.emit(
				"You opened an old treasure chest."
			)

		DeviceType.PRESSURE_SWITCH:
			if is_luma:
				AudioFX.sfx(get_tree(), "ui_cancel")
				message_requested.emit(
					"This heavy switch needs Kai."
				)
				return

			activate()

			message_requested.emit(
				"Mechanical switch engaged."
			)


func activate() -> void:
	if active:
		return

	active = true

	refresh_collision()

	var sfx_name := "device_activate"

	match device_type:
		DeviceType.GENERATOR:
			sfx_name = "pump_repair"
		DeviceType.STEEL_DOOR:
			sfx_name = "door_open"
		DeviceType.BREAKABLE_CRATE:
			sfx_name = "hit"
		DeviceType.SECRET_PANEL:
			sfx_name = "switch_flip"
		DeviceType.TREASURE:
			sfx_name = "chest_open"
		DeviceType.PRESSURE_SWITCH:
			sfx_name = "switch_flip"

	AudioFX.sfx(get_tree(), sfx_name)

	activated.emit(device_id)


func restore_state(value: bool) -> void:
	active = value
	refresh_collision()


func box(
	x: float,
	y: float,
	width: float,
	height: float,
	color: Color
) -> void:
	draw_rect(
		Rect2(x, y, width, height),
		color
	)


func _draw() -> void:
	match device_type:
		DeviceType.GENERATOR:
			draw_generator()

		DeviceType.ENERGY_RELAY:
			draw_energy_relay()

		DeviceType.STEEL_DOOR:
			draw_steel_door()

		DeviceType.BREAKABLE_CRATE:
			draw_crate()

		DeviceType.SECRET_PANEL:
			draw_secret_panel()

		DeviceType.TREASURE:
			draw_treasure()

		DeviceType.PRESSURE_SWITCH:
			draw_switch()


func draw_generator() -> void:
	box(-18, -32, 36, 32, OUTLINE)
	box(-16, -30, 32, 28, STEEL)
	box(-15, -29, 30, 3, LIGHT_STEEL)

	box(-12, -25, 24, 14, OUTLINE)

	for i in range(5):
		box(
			-10 + i * 4,
			-23,
			2,
			10,
			COPPER
		)

	var lamp_color := RUST

	if active:
		lamp_color = ENERGY

	box(-11, -8, 7, 4, lamp_color)
	box(4, -8, 7, 4, GOLD)

	if active:
		draw_circle(
			Vector2(-8, -6),
			9.0,
			Color(0.25, 1.0, 0.9, 0.12)
		)

	box(-14, -38, 6, 7, OUTLINE)
	box(-13, -37, 4, 6, LIGHT_STEEL)

	box(7, -42, 6, 11, OUTLINE)
	box(8, -41, 4, 10, LIGHT_STEEL)


func draw_energy_relay() -> void:
	box(-13, -9, 26, 9, OUTLINE)
	box(-11, -7, 22, 5, STEEL)

	box(-5, -28, 10, 20, OUTLINE)
	box(-3, -26, 6, 17, LIGHT_STEEL)

	var center := Vector2(
		0,
		-31 + sin(elapsed * 2.5) * 2.0
	)

	var crystal_color := Color("#516577")

	if active:
		crystal_color = ENERGY

		draw_circle(
			center,
			16.0,
			Color(0.25, 1.0, 0.9, 0.15)
		)

	draw_colored_polygon(
		PackedVector2Array([
			center + Vector2(0, -10),
			center + Vector2(7, 0),
			center + Vector2(0, 10),
			center + Vector2(-7, 0)
		]),
		crystal_color
	)

	draw_line(
		center + Vector2(0, -7),
		center + Vector2(-4, 0),
		Color.WHITE,
		1.0
	)


func draw_steel_door() -> void:
	if active:
		box(-16, -64, 5, 64, STEEL)
		box(11, -64, 5, 64, STEEL)
		box(-16, -64, 32, 4, ENERGY)
		return

	box(-16, -64, 32, 64, OUTLINE)
	box(-14, -62, 28, 60, STEEL)

	box(-12, -60, 10, 56, LIGHT_STEEL)
	box(2, -60, 10, 56, LIGHT_STEEL)

	box(-2, -62, 4, 60, OUTLINE)

	for i in range(4):
		box(-13, -56 + i * 14, 26, 3, STEEL)

	box(-7, -37, 14, 10, OUTLINE)
	box(-5, -35, 10, 6, RUST)

	for i in range(4):
		box(-14 + i * 7, -5, 4, 3, GOLD)


func draw_crate() -> void:
	if active:
		box(-12, -4, 8, 4, COPPER)
		box(4, -5, 7, 4, RUST)
		return

	box(-14, -25, 28, 25, OUTLINE)
	box(-12, -23, 24, 21, Color("#966039"))

	for i in range(3):
		box(-10 + i * 7, -21, 5, 17, COPPER)

	draw_line(
		Vector2(-11, -21),
		Vector2(11, -4),
		Color("#D99B53"),
		3.0
	)

	draw_line(
		Vector2(11, -21),
		Vector2(-11, -4),
		Color("#D99B53"),
		3.0
	)


func draw_secret_panel() -> void:
	if active:
		box(-24, -3, 48, 3, ENERGY)
		return

	box(-24, -38, 48, 38, OUTLINE)
	box(-22, -36, 44, 34, STEEL)

	for i in range(4):
		box(-20, -33 + i * 8, 40, 2, LIGHT_STEEL)

	var alpha := 0.2 + absf(sin(elapsed)) * 0.4

	draw_arc(
		Vector2(0, -18),
		8.0,
		0.0,
		TAU,
		12,
		Color(0.3, 1.0, 0.9, alpha),
		1.0
	)


func draw_treasure() -> void:
	box(-14, -18, 28, 18, OUTLINE)
	box(-12, -16, 24, 14, Color("#815138"))
	box(-10, -14, 20, 10, COPPER)

	if active:
		box(-12, -20, 24, 8, OUTLINE)
		box(-10, -18, 20, 5, Color("#382D33"))
	else:
		box(-14, -23, 28, 9, OUTLINE)
		box(-12, -21, 24, 6, GOLD)
		box(-3, -16, 6, 7, OUTLINE)
		box(-2, -15, 4, 5, GOLD)


func draw_switch() -> void:
	box(-15, -6, 30, 12, OUTLINE)
	box(-13, -4, 26, 8, STEEL)

	if active:
		box(-10, -2, 20, 5, ENERGY)
	else:
		box(-10, -5, 20, 6, RUST)

