extends Node2D

## Whisperwood Wilds — second outdoor map east of Mossbrook.
## Walk through the east gate of Mossbrook (y 560..672) to enter. This node
## owns the area's enemies, the Slime King mini-boss, the Old Rail Chest,
## and the camera/area-state switching between Mossbrook and the Wilds.

const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")
const SLIME_SCRIPT = preload("res://Scripts/Enemies/Slime.gd")

const ORIGIN := Vector2(1600, 0)
const SIZE := Vector2(1280, 960)
const ENTRY_GAP_TOP := 560.0
const ENTRY_GAP_BOTTOM := 672.0

const KING_LOCAL := Vector2(1020, 540)
const CHEST_LOCAL := Vector2(1136, 486)
const SIGN_LOCAL := Vector2(150, 556)
const QUARRY_GATE_LOCAL := Vector2(1150, 130)
const QUARRY_GATE_RADIUS := 52.0

const SLIME_SPAWNS := [
	[Vector2(520, 612), 0],
	[Vector2(800, 580), 0],
	[Vector2(880, 664), 0],
	[Vector2(1130, 648), 0],
	[Vector2(330, 470), 0],
	[Vector2(430, 250), 0],
	[Vector2(1000, 300), 1],
	[Vector2(760, 380), 1],
	[Vector2(1100, 770), 2],
	[Vector2(620, 770), 2],
]

@export var player: CharacterBody2D
@export var objects: Node2D
@export var combat_manager: Node

var king: CharacterBody2D
var king_defeated := false
var chest_opened := false
var spawned := false

var in_wilds := false
var banner_timer := 0.0
var elapsed := 0.0

var ui_layer: CanvasLayer
var ui: Control
var font: Font


func _ready() -> void:
	z_index = -7
	font = ThemeDB.fallback_font
	create_ui()
	if player == null or objects == null or combat_manager == null:
		# References are assigned after _ready during scene assembly; the
		# exported references are restored before _ready at runtime.
		return
	spawn_wilds_enemies()
	spawn_king()
	spawned = true


func create_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "WildsUI"
	ui_layer.layer = 24
	add_child(ui_layer)

	ui = Control.new()
	ui.name = "WildsOverlay"
	ui_layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.draw.connect(_draw_ui)


func spawn_wilds_enemies() -> void:
	for entry in SLIME_SPAWNS:
		combat_manager.call("spawn_enemy", ORIGIN + (entry[0] as Vector2), int(entry[1]))


func spawn_king() -> void:
	if king_defeated or not is_instance_valid(objects) or not is_instance_valid(player):
		return
	if is_instance_valid(king):
		return
	var k = SLIME_SCRIPT.new()
	k.name = "SlimeKing"
	k.player = player
	k.is_king = true
	k.slime_type = 0
	k.position = objects.to_local(ORIGIN + KING_LOCAL)
	objects.add_child(k)
	k.defeated.connect(_on_king_defeated)
	k.damage_received.connect(func(hit_pos: Vector2, amount: int) -> void:
		if combat_manager != null:
			combat_manager.call("show_floating_text", hit_pos, str(amount), Color("#FFD881"))
	)
	king = k


func _process(delta: float) -> void:
	elapsed += delta
	if banner_timer > 0.0:
		banner_timer = maxf(0.0, banner_timer - delta)
	if not is_instance_valid(player):
		return
	var now_in_wilds := is_player_in_wilds()
	if now_in_wilds and not in_wilds:
		banner_timer = 2.6
	in_wilds = now_in_wilds
	update_camera(now_in_wilds)
	queue_redraw()
	if ui != null:
		ui.queue_redraw()


func _is_indoor() -> bool:
	if not is_instance_valid(player):
		return true
	# Whitepeak Quarry sits north of the Wilds at negative world Y.
	if player.global_position.y < 0.0:
		return true
	return bool(player.get_meta("inside_building", false)) or bool(player.get_meta("inside_lab", false)) or bool(player.get_meta("inside_city", false))


func is_player_in_wilds() -> bool:
	if not is_instance_valid(player) or _is_indoor():
		return false
	var p: Vector2 = player.global_position
	return p.x >= ORIGIN.x and p.x <= ORIGIN.x + SIZE.x + 24.0 and p.y >= 0.0 and p.y <= SIZE.y + 24.0


func update_camera(now_in_wilds: bool) -> void:
	if _is_indoor():
		return
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	var wilds_right := int(ORIGIN.x + SIZE.x)
	var wilds_bottom := int(SIZE.y)
	if now_in_wilds:
		if cam.limit_right != wilds_right or cam.limit_bottom != wilds_bottom:
			cam.limit_left = 0
			cam.limit_top = 0
			cam.limit_right = wilds_right
			cam.limit_bottom = wilds_bottom
	elif cam.limit_right == wilds_right and cam.limit_bottom == wilds_bottom:
		cam.limit_left = 0
		cam.limit_top = 0
		cam.limit_right = 1600
		cam.limit_bottom = 1200


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or not is_instance_valid(player):
		return
	if not event is InputEventKey:
		return
	if not event.pressed or event.echo:
		return
	if event.keycode != KEY_E:
		return
	if bool(player.get("is_dead")) or bool(player.get_meta("on_title_screen", false)):
		return
	if not is_player_in_wilds():
		return

	var local: Vector2 = player.global_position - ORIGIN
	if local.distance_to(QUARRY_GATE_LOCAL) <= QUARRY_GATE_RADIUS:
		get_viewport().set_input_as_handled()
		enter_quarry()
		return
	if local.distance_to(CHEST_LOCAL) <= 56.0:
		get_viewport().set_input_as_handled()
		open_rail_chest()
		return
	if local.distance_to(SIGN_LOCAL) <= 54.0:
		get_viewport().set_input_as_handled()
		read_sign()


func enter_quarry() -> void:
	var quarry := get_parent().get_node_or_null("WhitepeakQuarry")
	if quarry == null or not quarry.has_method("enter_quarry"):
		return
	quarry.call("enter_quarry")


func current_quarry_prompt() -> String:
	if not is_instance_valid(player) or not is_player_in_wilds():
		return ""
	if (player.global_position - ORIGIN).distance_to(QUARRY_GATE_LOCAL) <= QUARRY_GATE_RADIUS:
		return "[E] Enter Whitepeak Quarry"
	return ""


func read_sign() -> void:
	AudioFX.sfx(get_tree(), "dialogue_blip")
	_notify("Whisperwood Wilds — The Slime King guards an old rail relic in the east.")


func open_rail_chest() -> bool:
	if chest_opened:
		AudioFX.sfx(get_tree(), "ui_cancel")
		_notify("The Old Rail Chest is empty.")
		return false
	if not king_defeated:
		AudioFX.sfx(get_tree(), "ui_cancel")
		_notify("The Slime King guards this chest. Defeat it first!")
		return false

	chest_opened = true
	AudioFX.sfx(get_tree(), "chest_open")
	var chest_world := ORIGIN + CHEST_LOCAL
	if combat_manager != null:
		var already_owned := bool(combat_manager.call("has_weapon", "railbreaker_wrench"))
		if not already_owned:
			combat_manager.call("unlock_weapon", "railbreaker_wrench")
			combat_manager.call("add_item", "Energy Crystal", 1)
			combat_manager.call("create_particles", chest_world + Vector2(0, -10), Color("#FFD881"), 24)
			combat_manager.call("show_floating_text", chest_world + Vector2(0, -28), "Railbreaker Wrench!", Color("#FFD881"))
			_notify("Old Rail Chest: Railbreaker Wrench (3 DMG) & Energy Crystal!")
		else:
			combat_manager.call("add_coins", 40, true)
			combat_manager.call("add_item", "Healing Potion", 2)
			combat_manager.call("create_particles", chest_world + Vector2(0, -10), Color("#FFD881"), 24)
			_notify("Old Rail Chest: 40 Gold & 2 Healing Potions!")
	return true


func _on_king_defeated(_pos: Vector2, _xp: int, _loot: String, _type: int) -> void:
	if king_defeated:
		return
	king_defeated = true
	king = null
	var death_world := ORIGIN + KING_LOCAL
	AudioFX.sfx(get_tree(), "boss_defeat")
	AudioFX.sfx(get_tree(), "enemy_die")
	if combat_manager != null:
		combat_manager.call("add_experience", 120)
		combat_manager.call("add_coins", 40, true)
		combat_manager.call("add_item", "Slime Crown", 1, true)
		combat_manager.call("add_item", "Healing Potion", 2, true)
		combat_manager.call("create_particles", death_world + Vector2(0, -14), Color("#FFD881"), 32)
		combat_manager.call("show_floating_text", death_world + Vector2(0, -28), "+120 XP  +40g  +Slime Crown", Color("#FFD881"))
	if is_instance_valid(player) and player.has_method("add_camera_shake"):
		player.call("add_camera_shake", 6.0, 0.35)
	_notify("Slime King defeated! Claim the Old Rail Chest [E].")


func _notify(text: String) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var director := parent.get_node_or_null("GameDirector")
	if director != null and director.has_method("show_message"):
		director.call("show_message", text)


func get_save_data() -> Dictionary:
	return {
		"king_defeated": king_defeated,
		"chest_opened": chest_opened,
	}


func restore_save_data(data: Dictionary) -> void:
	king_defeated = bool(data.get("king_defeated", false))
	chest_opened = bool(data.get("chest_opened", false))
	if king_defeated:
		if is_instance_valid(king):
			king.queue_free()
		king = null
	elif spawned and (king == null or not is_instance_valid(king)):
		spawn_king()


func _draw() -> void:
	var ox := ORIGIN.x
	var oy := ORIGIN.y

	# Old rail line heading east off the map
	var rail_col := Color("#5A4A44")
	var sleeper_col := Color("#3B2F2C")
	for i in 13:
		var rx := ox + 1050.0 + i * 18.0
		draw_rect(Rect2(rx, oy + 440.0, 5.0, 18.0), sleeper_col)
	draw_line(Vector2(ox + 1030.0, oy + 444.0), Vector2(ox + SIZE.x, oy + 444.0), rail_col, 2.0)
	draw_line(Vector2(ox + 1030.0, oy + 454.0), Vector2(ox + SIZE.x, oy + 454.0), rail_col, 2.0)

	# Ruined handcar
	draw_rect(Rect2(ox + 1116.0, oy + 424.0, 34.0, 18.0), Color("#29283B"))
	draw_rect(Rect2(ox + 1119.0, oy + 427.0, 28.0, 12.0), Color("#8D7659"))
	draw_rect(Rect2(ox + 1124.0, oy + 414.0, 18.0, 10.0), Color("#29283B"))
	draw_rect(Rect2(ox + 1127.0, oy + 416.0, 12.0, 6.0), Color("#C97542"))
	draw_circle(Vector2(ox + 1121.0, oy + 442.0), 5.0, Color("#29283B"))
	draw_circle(Vector2(ox + 1145.0, oy + 442.0), 5.0, Color("#29283B"))

	# Broken platform edge
	draw_rect(Rect2(ox + 1060.0, oy + 404.0, 150.0, 8.0), Color("#4A5F72"))
	draw_rect(Rect2(ox + 1060.0, oy + 404.0, 150.0, 2.0), Color("#7F98A3"))

	# Signpost near the western entrance
	draw_rect(Rect2(ox + SIGN_LOCAL.x - 2.0, oy + SIGN_LOCAL.y - 4.0, 4.0, 26.0), Color("#3B2F2C"))
	draw_rect(Rect2(ox + SIGN_LOCAL.x - 24.0, oy + SIGN_LOCAL.y - 24.0, 48.0, 20.0), Color("#29283B"))
	draw_rect(Rect2(ox + SIGN_LOCAL.x - 22.0, oy + SIGN_LOCAL.y - 22.0, 44.0, 16.0), Color("#8D7659"))
	if font != null:
		draw_string(font, Vector2(ox + SIGN_LOCAL.x - 22.0, oy + SIGN_LOCAL.y - 10.0), "WILDS", HORIZONTAL_ALIGNMENT_CENTER, 44, 8, Color("#FFF1CF"))

	# Whitepeak Quarry mine gate (north-east of the pond)
	var gx := ox + QUARRY_GATE_LOCAL.x
	var gy := oy + QUARRY_GATE_LOCAL.y
	draw_set_transform(Vector2(gx, gy + 4), 0.0, Vector2(1.7, 0.52))
	draw_circle(Vector2.ZERO, 24.0, Color("#E9F4FA"))
	draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2(gx, gy - 6), 26.0, Color("#3B4A59"))
	draw_circle(Vector2(gx - 48, gy - 2), 20.0, Color("#3B4A59"))
	draw_circle(Vector2(gx + 6, gy - 22), 24.0, Color("#586E82"))
	draw_circle(Vector2(gx + 2, gy - 40), 18.0, Color("#E9F4FA"))
	draw_circle(Vector2(gx - 28, gy - 22), 11.0, Color("#E9F4FA"))
	draw_rect(Rect2(gx - 20, gy - 34, 40, 40), Color("#29283B"))
	draw_circle(Vector2(gx, gy - 34), 20.0, Color("#29283B"))
	draw_rect(Rect2(gx - 16, gy - 32, 32, 36), Color("#141A26"))
	draw_circle(Vector2(gx, gy - 32), 16.0, Color("#141A26"))
	draw_rect(Rect2(gx - 24, gy - 4, 6, 14), Color("#6B4E3D"))
	draw_rect(Rect2(gx + 18, gy - 4, 6, 14), Color("#6B4E3D"))
	draw_rect(Rect2(gx - 24, gy - 50, 48, 6), Color("#6B4E3D"))
	draw_rect(Rect2(gx - 24, gy - 50, 48, 2), Color("#8A6850"))
	draw_circle(Vector2(gx - 14, gy - 26), 4.0, Color(0.55, 0.9, 1.0, 0.45))
	draw_circle(Vector2(gx + 12, gy - 14), 3.0, Color(0.55, 0.9, 1.0, 0.4))
	draw_circle(Vector2(gx + 28, gy - 28), 10.0, Color(1.0, 0.82, 0.45, 0.16))
	draw_circle(Vector2(gx + 28, gy - 28), 3.0, Color("#FFD881"))
	draw_rect(Rect2(gx - 30, gy - 72, 60, 16), Color("#29283B"))
	draw_rect(Rect2(gx - 28, gy - 70, 56, 12), Color("#1B2230"))
	draw_rect(Rect2(gx - 28, gy - 70, 56, 12), Color("#C99242"), false, 1.0)
	if font != null:
		draw_string(font, Vector2(gx - 27, gy - 61), "QUARRY", HORIZONTAL_ALIGNMENT_CENTER, 54, 7, Color("#FFD881"))

	# Old Rail Chest
	var cx := ox + CHEST_LOCAL.x
	var cy := oy + CHEST_LOCAL.y
	if not chest_opened:
		if king_defeated:
			draw_circle(Vector2(cx, cy - 6.0), 14.0 + sin(elapsed * 4.0) * 2.5, Color(1.0, 0.85, 0.5, 0.14))
		draw_rect(Rect2(cx - 9.0, cy - 12.0, 18.0, 14.0), Color("#29283B"))
		draw_rect(Rect2(cx - 7.0, cy - 10.0, 14.0, 10.0), Color("#B9643D"))
		draw_rect(Rect2(cx - 7.0, cy - 10.0, 14.0, 3.0), Color("#FFD881"))
		draw_rect(Rect2(cx - 1.5, cy - 5.0, 3.0, 3.0), Color("#FFD881"))
	else:
		draw_rect(Rect2(cx - 9.0, cy - 5.0, 18.0, 7.0), Color("#29283B"))
		draw_rect(Rect2(cx - 7.0, cy - 3.0, 14.0, 4.0), Color("#6E4A36"))


func _draw_ui() -> void:
	if ui == null or not is_instance_valid(player):
		return
	if get_tree().paused or bool(player.get_meta("on_title_screen", false)):
		return
	if not in_wilds:
		return

	var alive := not bool(player.get("is_dead"))

	if banner_timer > 0.0:
		var a := clampf(banner_timer / 0.6, 0.0, 1.0)
		ui.draw_rect(Rect2(120, 34, 240, 38), Color(0.14, 0.13, 0.2, 0.82 * a))
		ui.draw_rect(Rect2(120, 34, 240, 38), Color("#FFD881"), false, 1.5)
		ui.draw_string(font, Vector2(124, 52), "WHISPERWOOD WILDS", HORIZONTAL_ALIGNMENT_CENTER, 232, 13, Color(1.0, 0.85, 0.5, a))
		ui.draw_string(font, Vector2(124, 65), "Old Rail Ruins  •  East of Mossbrook", HORIZONTAL_ALIGNMENT_CENTER, 232, 7, Color(0.75, 0.9, 0.85, a))
	else:
		ui.draw_rect(Rect2(192, 6, 96, 14), Color(0.14, 0.13, 0.2, 0.78))
		ui.draw_rect(Rect2(192, 6, 96, 14), Color("#A47A52"), false, 1.0)
		ui.draw_string(font, Vector2(194, 16), "WHISPERWOOD WILDS", HORIZONTAL_ALIGNMENT_CENTER, 92, 7, Color("#FFDF9E"))

	if not alive:
		return

	var local: Vector2 = player.global_position - ORIGIN
	var canvas_xf := get_viewport().get_canvas_transform()
	if local.distance_to(QUARRY_GATE_LOCAL) <= QUARRY_GATE_RADIUS:
		var gate_pos := ORIGIN + QUARRY_GATE_LOCAL + Vector2(0, -34)
		_draw_prompt_world(canvas_xf * gate_pos, "[E] Enter Whitepeak Quarry")
	elif local.distance_to(CHEST_LOCAL) <= 56.0:
		var world_pos := ORIGIN + CHEST_LOCAL + Vector2(0, -24)
		_draw_prompt_world(canvas_xf * world_pos, "[E] Old Rail Chest")
	elif local.distance_to(SIGN_LOCAL) <= 54.0:
		var world_pos := ORIGIN + SIGN_LOCAL + Vector2(0, -32)
		_draw_prompt_world(canvas_xf * world_pos, "[E] Read Sign")


func _draw_prompt_world(screen_pos: Vector2, text: String) -> void:
	var w := maxf(64.0, float(text.length()) * 6.0 + 14.0)
	var rect := Rect2(screen_pos.x - w * 0.5, screen_pos.y - 16.0, w, 15.0)
	ui.draw_rect(rect, Color(0.14, 0.13, 0.2, 0.92))
	ui.draw_rect(rect, Color("#A47A52"), false, 1.0)
	ui.draw_string(font, Vector2(rect.position.x, rect.position.y + 11.0), text, HORIZONTAL_ALIGNMENT_CENTER, w, 8, Color("#FFDF9E"))
