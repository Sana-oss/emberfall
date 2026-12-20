extends Node2D
class_name LumaVisual

const OUTLINE := Color("#29283B")
const HAIR := Color("#B8DCE5")
const HAIR_LIGHT := Color("#E4F6F4")
const HAIR_SHADOW := Color("#779DB6")
const SKIN := Color("#EDB993")
const COAT := Color("#E6AE3F")
const COAT_LIGHT := Color("#FFD871")
const COAT_SHADOW := Color("#AF692F")
const TROUSERS := Color("#42526A")
const BOOTS := Color("#684437")
const ENERGY := Color("#65E8D6")

var facing := Vector2.DOWN
var walking := false
var shield_active := false
var casting := false

var animation_time := 0.0
var cast_timer := 0.0


func _process(delta: float) -> void:
	animation_time += delta

	if cast_timer > 0.0:
		cast_timer -= delta

	casting = cast_timer > 0.0

	queue_redraw()


func play_cast() -> void:
	cast_timer = 0.22


func pixel_rect(
	x: float,
	y: float,
	w: float,
	h: float,
	color: Color
) -> void:
	draw_rect(
		Rect2(
			roundf(x),
			roundf(y),
			w,
			h
		),
		color
	)


func _draw() -> void:
	var bob := 0.0
	var step := 0.0

	if walking:
		bob = roundf(absf(sin(animation_time * 11.0)) * 2.0)
		step = roundf(sin(animation_time * 11.0) * 2.0)
	else:
		bob = roundf(sin(animation_time * 2.5))

	var side := 1.0

	if facing.x < -0.2:
		side = -1.0

	var looking_up := facing.y < -0.5
	var looking_side := absf(facing.x) > 0.5

	# Ground shadow.
	draw_set_transform(
		Vector2(0, -1),
		0.0,
		Vector2(1.0, 0.42)
	)

	draw_circle(
		Vector2.ZERO,
		10.0,
		Color(0.07, 0.08, 0.12, 0.32)
	)

	draw_set_transform(Vector2.ZERO)

	# Legs.
	pixel_rect(-6, -9, 5, 8, OUTLINE)
	pixel_rect(1, -9, 5, 8, OUTLINE)

	pixel_rect(-5, -8, 3, 6, TROUSERS)
	pixel_rect(2, -8, 3, 6, TROUSERS)

	# Boots.
	pixel_rect(-7, -4 + step, 6, 4, OUTLINE)
	pixel_rect(1, -4 - step, 6, 4, OUTLINE)

	pixel_rect(-6, -3 + step, 4, 2, BOOTS)
	pixel_rect(2, -3 - step, 4, 2, BOOTS)

	# Backpack.
	pixel_rect(-10, -22 - bob, 20, 14, OUTLINE)
	pixel_rect(-9, -21 - bob, 18, 12, Color("#76533D"))
	pixel_rect(-8, -20 - bob, 16, 3, Color("#A6714A"))

	# Coat.
	pixel_rect(-8, -20 - bob, 16, 14, OUTLINE)
	pixel_rect(-7, -19 - bob, 14, 12, COAT)
	pixel_rect(-7, -10 - bob, 14, 3, COAT_SHADOW)
	pixel_rect(-6, -18 - bob, 3, 8, COAT_LIGHT)

	pixel_rect(-1, -18 - bob, 2, 11, COAT_SHADOW)

	# Coat buttons.
	for i in range(3):
		pixel_rect(
			1,
			-17 - bob + i * 3,
			1,
			1,
			OUTLINE
		)

	# Arms.
	var arm_offset := 0.0

	if casting:
		arm_offset = 4.0

	pixel_rect(-10, -18 - bob, 4, 10, OUTLINE)
	pixel_rect(-9, -17 - bob, 2, 8, COAT)

	pixel_rect(
		6,
		-18 - bob - arm_offset,
		4,
		10,
		OUTLINE
	)

	pixel_rect(
		7,
		-17 - bob - arm_offset,
		2,
		8,
		COAT_LIGHT
	)

	# Face and hair outline.
	pixel_rect(-8, -31 - bob, 16, 14, OUTLINE)
	pixel_rect(-9, -29 - bob, 18, 10, OUTLINE)

	pixel_rect(-7, -30 - bob, 14, 12, HAIR_SHADOW)

	if not looking_up:
		pixel_rect(-6, -27 - bob, 12, 9, SKIN)

	# Hair.
	pixel_rect(-8, -31 - bob, 16, 6, HAIR)
	pixel_rect(-6, -32 - bob, 12, 3, HAIR)
	pixel_rect(-5, -32 - bob, 8, 1, HAIR_LIGHT)

	pixel_rect(-8, -28 - bob, 3, 10, HAIR)
	pixel_rect(5, -28 - bob, 3, 10, HAIR)

	pixel_rect(-6, -28 - bob, 5, 3, HAIR)
	pixel_rect(0, -28 - bob, 3, 2, HAIR_LIGHT)

	if looking_up:
		pixel_rect(-7, -28 - bob, 14, 10, HAIR)
		pixel_rect(-5, -20 - bob, 10, 3, HAIR_SHADOW)
	else:
		if looking_side:
			pixel_rect(
				3 * side - 1,
				-24 - bob,
				2,
				3,
				OUTLINE
			)
		else:
			pixel_rect(-4, -24 - bob, 2, 3, OUTLINE)
			pixel_rect(2, -24 - bob, 2, 3, OUTLINE)

			pixel_rect(-3, -24 - bob, 1, 1, ENERGY)
			pixel_rect(3, -24 - bob, 1, 1, ENERGY)

		pixel_rect(-1, -20 - bob, 2, 1, Color("#A05B55"))

	# Scarf.
	pixel_rect(-6, -18 - bob, 12, 3, Color("#4C8496"))
	pixel_rect(-5, -18 - bob, 10, 1, Color("#72B6BF"))

	# Bracelet.
	var bracelet_position := Vector2(
		8.0 * side,
		-10.0 - bob - arm_offset
	)

	draw_circle(
		bracelet_position,
		4.0,
		Color(0.25, 1.0, 0.9, 0.18)
	)

	draw_rect(
		Rect2(
			bracelet_position - Vector2(2, 2),
			Vector2(4, 4)
		),
		ENERGY
	)

	# Energy particles.
	for i in range(3):
		var angle := animation_time * 1.8 + i * 2.1

		var particle := bracelet_position + Vector2(
			cos(angle) * 6.0,
			sin(angle) * 5.0
		)

		draw_rect(
			Rect2(particle.round(), Vector2(1, 1)),
			ENERGY
		)

	# Energy shield.
	if shield_active:
		var radius := 21.0 + sin(animation_time * 5.0)

		draw_circle(
			Vector2(0, -14),
			radius,
			Color(0.25, 0.95, 0.9, 0.14)
		)

		draw_arc(
			Vector2(0, -14),
			radius,
			0.0,
			TAU,
			32,
			ENERGY,
			2.0
		)

		draw_arc(
			Vector2(0, -14),
			radius - 3.0,
			animation_time,
			animation_time + 2.6,
			18,
			Color.WHITE,
			1.0
		)

