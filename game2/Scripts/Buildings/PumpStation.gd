extends StaticBody2D

signal station_repaired

const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")

@export var player: CharacterBody2D
@export var interaction_range := 92.0

var repaired := false
var elapsed := 0.0
var message_timer := 0.0
var status_message := ""
var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font
	collision_layer = 1
	collision_mask = 0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	elapsed += delta
	if message_timer > 0.0:
		message_timer = maxf(0.0, message_timer - delta)
	queue_redraw()


func is_player_near() -> bool:
	if not is_instance_valid(player):
		return false
	if bool(player.get_meta("inside_building", false)) or bool(player.get_meta("inside_lab", false)) or bool(player.get_meta("inside_city", false)):
		return false
	return player.global_position.distance_to(global_position + Vector2(0, 12)) <= interaction_range


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if not event.pressed or event.echo:
		return
	if event.keycode != KEY_E:
		return
	if get_tree().paused or not is_instance_valid(player):
		return
	if bool(player.get("is_dead")) or bool(player.get_meta("on_title_screen", false)):
		return
	if not is_player_near():
		return

	get_viewport().set_input_as_handled()
	if not repaired:
		repair()
	else:
		AudioFX.sfx(get_tree(), "ui_cancel")
		status_message = "Pump Station running at full pressure."
		message_timer = 2.5


func repair() -> void:
	if repaired:
		return
	repaired = true
	AudioFX.sfx(get_tree(), "pump_repair")
	status_message = "Pump Station repaired! Village power restored."
	message_timer = 3.5
	station_repaired.emit()


func _draw() -> void:
	# Shadow
	draw_rect(Rect2(-76, -8, 152, 16), Color(0.06, 0.07, 0.12, 0.35))

	# Base stone foundation
	draw_rect(Rect2(-74, -58, 148, 60), Color("#29283B"))
	draw_rect(Rect2(-71, -55, 142, 54), Color("#58616B"))
	draw_rect(Rect2(-71, -18, 142, 17), Color("#414852"))

	# Brick upper wall
	draw_rect(Rect2(-68, -96, 136, 48), Color("#29283B"))
	draw_rect(Rect2(-65, -93, 130, 42), Color("#8B5441"))
	for row in range(5):
		var by := -90 + row * 8
		draw_rect(Rect2(-65, by, 130, 1), Color("#6D3F31"))
		for col in range(8):
			var bx := -62 + col * 16 + (8 if row % 2 == 1 else 0)
			if bx < 60:
				draw_rect(Rect2(bx, by, 1, 7), Color("#6D3F31"))

	# Slanted copper roof
	draw_rect(Rect2(-76, -110, 152, 18), Color("#29283B"))
	draw_rect(Rect2(-73, -107, 146, 12), Color("#4A6773"))
	draw_rect(Rect2(-73, -107, 146, 4), Color("#73969F"))
	for i in range(10):
		draw_rect(Rect2(-64 + i * 14, -105, 2, 10), Color("#354C56"))

	# Smokestacks
	for sx in [-54, 40]:
		draw_rect(Rect2(sx, -138, 16, 32), Color("#29283B"))
		draw_rect(Rect2(sx + 2, -136, 12, 28), Color("#5B6570"))
		draw_rect(Rect2(sx + 4, -136, 4, 28), Color("#828E9A"))
		draw_rect(Rect2(sx - 2, -141, 20, 5), Color("#29283B"))
		draw_rect(Rect2(sx, -139, 16, 2), Color("#C97B48"))

		if repaired:
			for p in range(3):
				var phase := fmod(elapsed * 0.45 + p * 0.33 + sx * 0.01, 1.0)
				draw_circle(
					Vector2(sx + 8 + phase * 10, -144 - phase * 26),
					3.0 + phase * 5.0,
					Color(0.92, 0.91, 0.86, (1.0 - phase) * 0.45)
				)

	# Pipes and central boiler
	draw_rect(Rect2(-34, -84, 68, 42), Color("#29283B"))
	draw_rect(Rect2(-31, -81, 62, 36), Color("#466479"))
	draw_rect(Rect2(-28, -78, 56, 5), Color("#7896A3"))

	# Boiler door & glowing gauge
	var lamp_col := Color("#D65545") if not repaired else Color("#65E8D6")
	var pulse := 0.8 + 0.2 * sin(elapsed * 4.0)
	draw_rect(Rect2(-12, -70, 24, 22), Color("#29283B"))
	draw_rect(Rect2(-10, -68, 20, 18), Color(lamp_col.r * pulse, lamp_col.g * pulse, lamp_col.b * pulse, 1.0))
	draw_circle(Vector2(0, -59), 18.0, Color(lamp_col.r, lamp_col.g, lamp_col.b, 0.14 if not repaired else 0.22))

	# Copper pipes left/right
	for px in [-56, 36]:
		draw_rect(Rect2(px, -44, 20, 32), Color("#29283B"))
		draw_rect(Rect2(px + 2, -42, 16, 28), Color("#B86D43"))
		draw_rect(Rect2(px + 5, -42, 4, 28), Color("#E3A16B"))

	# Animated piston wheel
	var wheel_center := Vector2(0, -28)
	draw_circle(wheel_center, 15.0, Color("#29283B"))
	draw_circle(wheel_center, 12.0, Color("#7A5942"))
	draw_circle(wheel_center, 9.0, Color("#B87D4E"))
	var angle := elapsed * 3.5 if repaired else 0.25
	for i in range(4):
		var a := angle + i * PI * 0.5
		draw_line(
			wheel_center,
			wheel_center + Vector2(cos(a), sin(a)) * 10.0,
			Color("#29283B"),
			2.0
		)
	draw_circle(wheel_center, 3.0, Color("#FFD881") if repaired else Color("#8C929C"))

	# Broken sparks
	if not repaired and fmod(elapsed, 1.4) < 0.18:
		for i in range(4):
			var a := elapsed * 13.0 + i * 1.5
			draw_rect(
				Rect2(Vector2(-12 + cos(a) * 14, -42 + sin(a) * 10), Vector2(2, 2)),
				Color("#FFD871")
			)

	# Prompt & feedback
	if is_player_near() and not get_tree().paused:
		var prompt := "[E] Repair Pump Station" if not repaired else "[E] Pump Station Online"
		draw_rect(Rect2(-68, 8, 136, 17), Color(0.14, 0.13, 0.2, 0.9))
		draw_rect(Rect2(-68, 8, 136, 17), Color("#A47A52"), false, 1.0)
		draw_string(font, Vector2(-64, 20), prompt, HORIZONTAL_ALIGNMENT_CENTER, 128, 9, Color("#FFDF9E"))

	if message_timer > 0.0:
		draw_string(font, Vector2(-110, -148), status_message, HORIZONTAL_ALIGNMENT_CENTER, 220, 9, Color("#65E8D6"))

