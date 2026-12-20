extends Node2D

@export var objects: Node2D
@export var day_night_cycle: CanvasModulate

var lamp_positions: Array[Vector2] = [
	Vector2(704, 520),
	Vector2(912, 520),
	Vector2(560, 520),
	Vector2(1056, 520),
	Vector2(704, 700),
	Vector2(912, 700),
	Vector2(744, 836),
	Vector2(872, 836),
	Vector2(744, 982),
	Vector2(872, 982),
	Vector2(456, 424),
	Vector2(1144, 424),
	Vector2(456, 744),
	Vector2(1144, 744)
]

var lamps: Array[Node2D] = []
var elapsed := 0.0


func _ready() -> void:
	for pos in lamp_positions:
		create_streetlight(pos)


func create_streetlight(pos: Vector2) -> void:
	var lamp := StreetLamp.new()
	lamp.position = pos
	lamp.day_night_cycle = day_night_cycle
	if is_instance_valid(objects):
		objects.add_child(lamp)
	else:
		add_child(lamp)
	lamps.append(lamp)


func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()


class StreetLamp:
	extends Node2D

	var day_night_cycle: CanvasModulate
	var elapsed := 0.0

	func _process(delta: float) -> void:
		elapsed += delta
		queue_redraw()

	func _draw() -> void:
		var glow_strength := 0.22
		if day_night_cycle != null:
			var hour := float(day_night_cycle.get("current_hour"))
			if hour >= 18.0 or hour < 6.5:
				glow_strength = 0.42
			elif hour >= 16.5 or hour < 8.0:
				glow_strength = 0.30

		var flicker := 0.94 + 0.06 * sin(elapsed * 5.0 + position.x * 0.1)

		# Ground shadow
		draw_rect(Rect2(-6, -2, 12, 4), Color(0.05, 0.06, 0.1, 0.35))

		# Iron post
		draw_rect(Rect2(-3, -38, 6, 38), Color("#29283B"))
		draw_rect(Rect2(-2, -37, 4, 36), Color("#4A5563"))
		draw_rect(Rect2(-5, -5, 10, 5), Color("#29283B"))
		draw_rect(Rect2(-4, -4, 8, 3), Color("#657382"))

		# Lantern arm and housing
		draw_rect(Rect2(-7, -42, 14, 5), Color("#29283B"))
		draw_rect(Rect2(-6, -41, 12, 3), Color("#7F5B3E"))
		draw_rect(Rect2(-5, -36, 10, 10), Color("#29283B"))
		draw_rect(Rect2(-3, -34, 6, 6), Color("#FFD982"))
		draw_rect(Rect2(-2, -33, 4, 4), Color("#FFF5CE"))

		# Warm halo
		draw_circle(
			Vector2(0, -31),
			24.0 * flicker,
			Color(1.0, 0.82, 0.42, glow_strength * 0.4)
		)
		draw_circle(
			Vector2(0, -31),
			12.0 * flicker,
			Color(1.0, 0.88, 0.56, glow_strength * 0.65)
		)

