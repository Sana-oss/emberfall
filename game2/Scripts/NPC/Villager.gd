extends StaticBody2D

signal interacted(npc_id: String)

@export var npc_id := "mira"
@export var display_name := "Mira"
@export var role := "Mechanic"
@export var player: CharacterBody2D

var elapsed := 0.0
var font: Font

const OUTLINE := Color("#29283B")
const SKIN := Color("#EBB993")


func _ready() -> void:
	font = ThemeDB.fallback_font
	collision_layer = 1
	collision_mask = 0
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(14, 10)
	col.shape = shape
	col.position = Vector2(0, -5)
	add_child(col)


func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()


func is_player_near() -> bool:
	if not is_instance_valid(player):
		return false
	if bool(player.get_meta("inside_building", false)) or bool(player.get_meta("inside_lab", false)) or bool(player.get_meta("inside_city", false)):
		return false
	return player.global_position.distance_to(global_position) <= 44.0


func _draw() -> void:
	var bob := roundf(sin(elapsed * 2.4 + global_position.x * 0.03))

	# Shadow
	draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 9.0, Color(0.06, 0.07, 0.12, 0.32))
	draw_set_transform(Vector2.ZERO)

	# Legs and boots
	draw_rect(Rect2(-6, -9, 5, 8), OUTLINE)
	draw_rect(Rect2(1, -9, 5, 8), OUTLINE)
	draw_rect(Rect2(-5, -8, 3, 6), Color("#3F4C63"))
	draw_rect(Rect2(2, -8, 3, 6), Color("#3F4C63"))

	match npc_id:
		"mira":
			draw_mira_details(bob)
		"otis":
			draw_otis_details(bob)
		_:
			draw_bruno_details(bob)

	if is_player_near() and not get_tree().paused:
		draw_rect(Rect2(-34, -49, 68, 13), Color(0.14, 0.13, 0.2, 0.88))
		draw_rect(Rect2(-34, -49, 68, 13), Color("#A47A52"), false, 1.0)
		draw_string(font, Vector2(-32, -39), "[E] " + display_name, HORIZONTAL_ALIGNMENT_CENTER, 64, 8, Color("#FFDF9E"))


func draw_mira_details(bob: float) -> void:
	# Teal mechanic jumpsuit + copper apron
	draw_rect(Rect2(-8, -20 - bob, 16, 13), OUTLINE)
	draw_rect(Rect2(-7, -19 - bob, 14, 11), Color("#3B7A7A"))
	draw_rect(Rect2(-5, -18 - bob, 10, 9), Color("#C97B48"))
	draw_rect(Rect2(-1, -17 - bob, 2, 7), Color("#94522E"))
	# Head + auburn hair + goggles
	draw_rect(Rect2(-8, -31 - bob, 16, 13), OUTLINE)
	draw_rect(Rect2(-6, -27 - bob, 12, 8), SKIN)
	draw_rect(Rect2(-7, -30 - bob, 14, 5), Color("#9E4F37"))
	draw_rect(Rect2(-6, -29 - bob, 12, 2), Color("#65E8D6"))
	draw_rect(Rect2(-4, -29 - bob, 3, 2), OUTLINE)
	draw_rect(Rect2(1, -29 - bob, 3, 2), OUTLINE)
	# Eyes
	draw_rect(Rect2(-4, -24 - bob, 2, 2), OUTLINE)
	draw_rect(Rect2(2, -24 - bob, 2, 2), OUTLINE)
	# Wrench
	draw_rect(Rect2(7, -19 - bob, 3, 10), Color("#B8C3CC"))
	draw_rect(Rect2(6, -21 - bob, 5, 3), Color("#DCE4EA"))


func draw_otis_details(bob: float) -> void:
	# Green merchant vest & gold coin apron
	draw_rect(Rect2(-8, -20 - bob, 16, 13), OUTLINE)
	draw_rect(Rect2(-7, -19 - bob, 14, 11), Color("#4C7558"))
	draw_rect(Rect2(-4, -19 - bob, 8, 10), Color("#E3CFA8"))
	draw_rect(Rect2(-1, -16 - bob, 2, 2), Color("#FFD881"))
	# Head + brown hat
	draw_rect(Rect2(-8, -31 - bob, 16, 13), OUTLINE)
	draw_rect(Rect2(-6, -27 - bob, 12, 8), SKIN)
	draw_rect(Rect2(-9, -32 - bob, 18, 4), OUTLINE)
	draw_rect(Rect2(-8, -31 - bob, 16, 2), Color("#7D5438"))
	draw_rect(Rect2(-6, -34 - bob, 12, 4), Color("#9B6B47"))
	# Eyes + mustache
	draw_rect(Rect2(-4, -24 - bob, 2, 2), OUTLINE)
	draw_rect(Rect2(2, -24 - bob, 2, 2), OUTLINE)
	draw_rect(Rect2(-4, -21 - bob, 8, 2), Color("#5E4332"))


func draw_bruno_details(bob: float) -> void:
	# Heavy blue-grey engineer coat
	draw_rect(Rect2(-9, -21 - bob, 18, 14), OUTLINE)
	draw_rect(Rect2(-8, -20 - bob, 16, 12), Color("#4A5F78"))
	draw_rect(Rect2(-5, -20 - bob, 10, 4), Color("#D87945"))
	# Head + railway cap
	draw_rect(Rect2(-8, -31 - bob, 16, 13), OUTLINE)
	draw_rect(Rect2(-6, -27 - bob, 12, 8), SKIN)
	draw_rect(Rect2(-7, -32 - bob, 14, 5), Color("#364559"))
	draw_rect(Rect2(-2, -31 - bob, 4, 2), Color("#FFD881"))
	# Eyes + beard
	draw_rect(Rect2(-4, -24 - bob, 2, 2), OUTLINE)
	draw_rect(Rect2(2, -24 - bob, 2, 2), OUTLINE)
	draw_rect(Rect2(-5, -21 - bob, 10, 3), Color("#6C594B"))

