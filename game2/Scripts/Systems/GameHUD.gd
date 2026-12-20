extends Control

@export var player: CharacterBody2D
@export var day_night_cycle: CanvasModulate
@export var pump_station: StaticBody2D
@export var combat_manager: Node

const PANEL := Color("#29283B")
const BORDER := Color("#8D7659")
const TEXT := Color("#F7E7BC")
const GOLD := Color("#FFD881")

var font: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(player):
		return
	if bool(player.get_meta("on_title_screen", false)):
		return

	# Top-left health panel (fits cleanly above CompanionHUD at y=43)
	draw_rect(Rect2(8, 8, 112, 32), Color(PANEL, 0.94))
	draw_rect(Rect2(8, 8, 112, 32), BORDER, false, 1.0)

	var max_hp := int(player.get("max_health"))
	var hp := int(player.get("health"))
	for i in range(max_hp):
		heart(15.0 + i * 16.0, 17.0, i < hp)

	# Top-right day/time + equipped weapon badge
	if day_night_cycle != null:
		draw_rect(Rect2(372, 8, 100, 42), Color(PANEL, 0.94))
		draw_rect(Rect2(372, 8, 100, 42), BORDER, false, 1.0)
		var day_num := int(day_night_cycle.get("current_day"))
		var time_str := str(day_night_cycle.call("get_time_string"))
		draw_string(font, Vector2(380, 19), "DAY %d" % day_num, HORIZONTAL_ALIGNMENT_LEFT, 84, 9, GOLD)
		draw_string(font, Vector2(380, 29), time_str, HORIZONTAL_ALIGNMENT_LEFT, 84, 9, TEXT)
		if is_instance_valid(combat_manager):
			var badge := str(combat_manager.get("weapon_name"))
			if bool(player.get_meta("playing_luma", false)):
				var comp = player.get_meta("companion_system", null)
				if comp != null and comp.has_method("get_module_name"):
					badge = str(comp.call("get_module_name"))
			draw_string(font, Vector2(380, 42), badge, HORIZONTAL_ALIGNMENT_LEFT, 88, 7, Color("#65E8D6"))

	# Subtle compact controls hint at bottom (hidden inside dialogue, lab, or city)
	if not bool(player.get_meta("inside_building", false)) and not bool(player.get_meta("inside_lab", false)) and not bool(player.get_meta("inside_city", false)):
		draw_string(
			font,
			Vector2(0, 263),
			"WASD Move  Space Atk  Q Dodge/Shield  X Swap  E Talk/Pump  R Enter/Use  F Terminal  H Heal  I Bag  J Quests  P Pause",
			HORIZONTAL_ALIGNMENT_CENTER,
			480,
			7,
			Color(0.95, 0.92, 0.84, 0.65)
		)


func heart(x: float, y: float, filled: bool) -> void:
	var outline := Color("#1E1A26")
	var col := Color("#E05A54") if filled else Color("#473F4E")
	var shine := Color("#FF9B8E") if filled else Color("#5E5566")

	draw_rect(Rect2(x + 1, y, 4, 2), outline)
	draw_rect(Rect2(x + 7, y, 4, 2), outline)
	draw_rect(Rect2(x, y + 1, 12, 5), outline)
	draw_rect(Rect2(x + 1, y + 5, 10, 3), outline)
	draw_rect(Rect2(x + 3, y + 8, 6, 2), outline)
	draw_rect(Rect2(x + 5, y + 10, 2, 1), outline)

	draw_rect(Rect2(x + 1, y + 1, 4, 4), col)
	draw_rect(Rect2(x + 7, y + 1, 4, 4), col)
	draw_rect(Rect2(x + 1, y + 2, 10, 3), col)
	draw_rect(Rect2(x + 2, y + 5, 8, 2), col)
	draw_rect(Rect2(x + 4, y + 7, 4, 2), col)
	draw_rect(Rect2(x + 5, y + 9, 2, 1), col)

	draw_rect(Rect2(x + 2, y + 2, 2, 2), shine)

