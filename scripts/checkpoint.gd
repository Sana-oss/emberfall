class_name Checkpoint
extends Area2D
## A little lantern-flag. Lights up the first time the hero passes it.
## Origin is at the feet (bottom of the cell it was placed in).

signal activated(cp: Checkpoint)

var active: bool = false
var _t: float = 0.0

const POLE := Color(0.36, 0.28, 0.22)
const POLE_HI := Color(0.58, 0.46, 0.34)
const FOOT := Color(0.24, 0.2, 0.17)
const BANNER_OFF := Color(0.42, 0.46, 0.56)
const TRIM_OFF := Color(0.3, 0.33, 0.42)
const BANNER_ON := Color(0.98, 0.76, 0.3)
const TRIM_ON := Color(0.86, 0.5, 0.16)
const KNOB_OFF := Color(0.55, 0.58, 0.66)
const KNOB_ON := Color(1.0, 0.93, 0.6)


func _ready() -> void:
	add_to_group("checkpoint")
	body_entered.connect(_on_body_entered)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if active:
		queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if active or body == null or not is_instance_valid(body):
		return
	if not body.is_in_group("player"):
		return
	active = true
	activated.emit(self)
	queue_redraw()


func _draw() -> void:
	# warm halo behind the lit flag
	if active:
		var pulse := 0.5 + 0.5 * sin(_t * 4.0)
		draw_circle(Vector2(7, -28), 19.0, Color(1.0, 0.82, 0.4, 0.07 + 0.04 * pulse))
		draw_circle(Vector2(7, -28), 12.0, Color(1.0, 0.86, 0.45, 0.08 + 0.05 * pulse))

	# pole
	draw_rect(Rect2(-2, -34, 3, 34), POLE)
	draw_rect(Rect2(-2, -34, 1, 34), POLE_HI)
	# base
	draw_rect(Rect2(-5, -3, 8, 3), FOOT)
	draw_rect(Rect2(-4, -5, 6, 2), FOOT)

	# pennant (triangle pointing right)
	var banner := BANNER_ON if active else BANNER_OFF
	var trim := TRIM_ON if active else TRIM_OFF
	var wave := sin(_t * 5.0) * 1.2 if active else 0.0
	var pts := PackedVector2Array([
		Vector2(1, -33),
		Vector2(15 + wave, -28.5 + wave * 0.4),
		Vector2(1, -23),
	])
	draw_colored_polygon(pts, banner)
	var stripe := PackedVector2Array([
		Vector2(1, -31),
		Vector2(9 + wave * 0.6, -28.5 + wave * 0.25),
		Vector2(1, -25.5),
	])
	draw_colored_polygon(stripe, trim)

	# knob on top
	draw_circle(Vector2(-1, -35), 2.2, KNOB_ON if active else KNOB_OFF)

	# twinkling pixels when lit
	if active:
		var twinkle := [0.3, 1.7, 2.9, 4.1]
		for i in twinkle.size():
			var ph: float = twinkle[i]
			var a := maxf(0.0, sin(_t * 3.0 + ph))
			if a <= 0.05:
				continue
			var offs := [Vector2(11, -35), Vector2(-7, -25), Vector2(16, -19), Vector2(4, -41)]
			var p: Vector2 = offs[i]
			draw_rect(Rect2(p.x - 1, p.y, 2, 2), Color(1.0, 0.96, 0.72, a))
			draw_rect(Rect2(p.x, p.y - 1, 2, 4), Color(1.0, 0.96, 0.72, a * 0.55))
