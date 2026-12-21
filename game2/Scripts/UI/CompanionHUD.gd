extends Control

@export var companion_system: Node
@export var player: CharacterBody2D

const PANEL := Color("#29283B")
const BORDER := Color("#8D7659")
const TEXT := Color("#F7E7BC")
const STAMINA := Color("#A6D875")
const ENERGY := Color("#65E8D6")

var game_font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_font = ThemeDB.fallback_font


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if companion_system == null:
		return

	if player == null:
		return

	if bool(player.get_meta("on_title_screen", false)):
		return

	if bool(player.get_meta("inventory_open", false)):
		return

	if not companion_system.get("luma_unlocked"):
		return

	var luma: bool = companion_system.call("is_luma")

	var resource_name := "ST"
	var resource_color := STAMINA

	var current := float(
		companion_system.get("stamina")
	)

	var maximum := float(
		companion_system.get("maximum_stamina")
	)

	if luma:
		resource_name = "EN"
		resource_color = ENERGY

		current = float(
			companion_system.get("energy")
		)

		maximum = float(
			companion_system.get("maximum_energy")
		)

	var panel := Rect2(8, 43, 112, 33)

	draw_rect(
		panel,
		Color(PANEL, 0.94)
	)

	draw_rect(
		panel,
		BORDER,
		false,
		1.0
	)

	var character_name: String = (
		companion_system.call("get_character_name")
	)

	draw_string(
		game_font,
		Vector2(14, 55),
		character_name.to_upper(),
		HORIZONTAL_ALIGNMENT_LEFT,
		60,
		10,
		resource_color
	)

	draw_string(
		game_font,
		Vector2(88, 55),
		"TAB",
		HORIZONTAL_ALIGNMENT_LEFT,
		28,
		9,
		TEXT
	)

	draw_string(
		game_font,
		Vector2(14, 69),
		resource_name,
		HORIZONTAL_ALIGNMENT_LEFT,
		20,
		9,
		TEXT
	)

	draw_rect(
		Rect2(31, 62, 81, 7),
		Color("#181824")
	)

	var ratio := clampf(
		current / maxf(maximum, 1.0),
		0.0,
		1.0
	)

	draw_rect(
		Rect2(32, 63, floorf(79.0 * ratio), 5),
		resource_color
	)

	for i in range(1, 10):
		var x := 32.0 + i * 7.9

		draw_line(
			Vector2(x, 63),
			Vector2(x, 68),
			Color(0.08, 0.08, 0.15, 0.45)
		)

	if companion_system.get("shield_active"):
		draw_string(
			game_font,
			Vector2(57, 55),
			"SHIELD",
			HORIZONTAL_ALIGNMENT_LEFT,
			38,
			8,
			ENERGY
		)

