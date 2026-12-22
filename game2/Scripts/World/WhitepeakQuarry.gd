extends Node2D
class_name WhitepeakQuarry

## Whitepeak Quarry — optional side map north of Whisperwood Wilds.
## A frozen crystal mine guarded by Frost Wisps, Frost Slimes and the
## Crystal Golem mini-boss. Defeat the Golem to open the Crystal Chest
## and claim the Frostbite Pick.

const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")
const WISP_SCRIPT = preload("res://Scripts/Enemies/FrostWisp.gd")
const GOLEM_SCRIPT = preload("res://Scripts/Enemies/QuarryGolem.gd")

const ORIGIN := Vector2(1600, -960)
const SIZE := Vector2(1280, 960)
const ENTRY_LOCAL := Vector2(640, 850)
const SIGN_LOCAL := Vector2(760, 806)
const CHEST_LOCAL := Vector2(384, 196)
const GOLEM_LOCAL := Vector2(640, 240)
const GOLEM_ARENA_RADIUS := 175.0
const PROMPT_RADIUS := 54.0
const CHEST_RADIUS := 58.0
const BOSS_MESSAGE_RADIUS := 210.0

const SLIME_SPAWNS := [
	Vector2(430, 720), Vector2(860, 720), Vector2(930, 520),
]
const WISP_SPAWNS := [
	Vector2(260, 430), Vector2(1020, 430), Vector2(420, 280), Vector2(880, 280),
]
const PINE_SPOTS := [
	Vector2(120, 300), Vector2(160, 520), Vector2(120, 740), Vector2(1160, 290),
	Vector2(1150, 500), Vector2(1150, 720), Vector2(1130, 880), Vector2(140, 900),
	Vector2(500, 150), Vector2(780, 150),
]

@export var player: CharacterBody2D
@export var objects: Node2D
@export var combat_manager: Node2D

var visited := false
var golem_defeated := false
var chest_opened := false
var golem: CharacterBody2D
var active_boss: CharacterBody2D
var boss_hp := 0
var boss_max_hp := 30
var golem_intro_shown := false

var in_quarry := false
var was_in_quarry := false
var spawned := false
var banner_timer := 0.0
var elapsed := 0.0

var ui_layer: CanvasLayer
var ui: Control
var font: Font

const GOLD := Color("#FFD881")
const ICE := Color("#BFEFFF")
const ICE_DEEP := Color("#3E7FA3")
const OUTLINE := Color("#29283B")


func _ready() -> void:
	z_index = -7
	font = ThemeDB.fallback_font
	create_ui()
	build_collisions()
	if player == null or objects == null or combat_manager == null:
		return
	spawn_quarry_enemies()
	spawn_golem()
	spawned = true


func create_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "QuarryUI"
	ui_layer.layer = 24
	add_child(ui_layer)

	ui = Control.new()
	ui.name = "QuarryOverlay"
	ui_layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.draw.connect(_draw_ui)


func build_collisions() -> void:
	if has_node("QuarryWalls"):
		return
	var walls := Node2D.new()
	walls.name = "QuarryWalls"
	add_child(walls)
	_add_wall(walls, "Top", Vector2(0, 0), Vector2(1280, 24))
	_add_wall(walls, "Bottom", Vector2(0, 936), Vector2(1280, 24))
	_add_wall(walls, "Left", Vector2(0, 0), Vector2(24, 960))
	_add_wall(walls, "Right", Vector2(1256, 0), Vector2(24, 960))


func _add_wall(parent: Node, wall_name: String, local_pos: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.name = wall_name
	body.position = ORIGIN + local_pos + size * 0.5
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape2D.new()
	col.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


func spawn_quarry_enemies() -> void:
	for pos in SLIME_SPAWNS:
		combat_manager.call("spawn_enemy", ORIGIN + pos, 1)
	for pos in WISP_SPAWNS:
		var wisp = WISP_SCRIPT.new()
		wisp.name = "FrostWisp"
		wisp.player = player
		wisp.position = objects.to_local(ORIGIN + pos)
		objects.add_child(wisp)
		wisp.defeated.connect(_on_wisp_defeated)
		wisp.damage_received.connect(func(hit_pos: Vector2, amount: int) -> void:
			if combat_manager != null:
				combat_manager.call("show_floating_text", hit_pos, str(amount), ICE)
		)


func spawn_golem() -> void:
	if golem_defeated or not is_instance_valid(objects) or not is_instance_valid(player):
		return
	if is_instance_valid(golem):
		return
	var g = GOLEM_SCRIPT.new()
	g.name = "CrystalGolem"
	g.player = player
	g.arena_center = ORIGIN + GOLEM_LOCAL
	g.arena_radius = GOLEM_ARENA_RADIUS
	g.position = objects.to_local(ORIGIN + GOLEM_LOCAL)
	objects.add_child(g)
	golem = g
	active_boss = g
	boss_max_hp = g.max_health
	boss_hp = g.health
	g.boss_health_changed.connect(func(cur: int, mx: int) -> void:
		boss_hp = cur
		boss_max_hp = mx
	)
	g.defeated.connect(_on_golem_defeated)
	g.damage_received.connect(func(hit_pos: Vector2, amount: int) -> void:
		if combat_manager != null:
			combat_manager.call("show_floating_text", hit_pos, str(amount), GOLD)
	)


func _on_wisp_defeated(death_pos: Vector2, xp_reward: int, loot_type: String) -> void:
	if combat_manager == null:
		return
	AudioFX.sfx(get_tree(), "enemy_die", 1.12, 0.08)
	combat_manager.call("add_experience", xp_reward)
	combat_manager.call("add_item", loot_type, 1, true)
	combat_manager.call("add_coins", randi_range(2, 5), true)
	var bonus_potion := randf() < 0.15
	if bonus_potion:
		combat_manager.call("add_item", "Healing Potion", 1, true)
	combat_manager.call("create_particles", death_pos + Vector2(0, -16), Color("#7FD3EE"), 20)
	var text := "+%d XP  +1 %s" % [xp_reward, loot_type]
	if bonus_potion:
		text += "  +1 Potion"
	combat_manager.call("show_floating_text", death_pos + Vector2(0, -30), text, Color("#D9F6FF"))


func _on_golem_defeated(death_pos: Vector2) -> void:
	if golem_defeated:
		return
	golem_defeated = true
	golem = null
	active_boss = null
	boss_hp = 0
	var death_world := ORIGIN + GOLEM_LOCAL
	if death_pos != Vector2.ZERO and death_pos.distance_to(death_world) < 300.0:
		death_world = death_pos
	AudioFX.sfx(get_tree(), "boss_defeat")
	AudioFX.sfx(get_tree(), "golem_slam", 0.8, 0.05)
	if combat_manager != null:
		combat_manager.call("add_experience", 140)
		combat_manager.call("add_coins", 45, true)
		combat_manager.call("add_item", "Healing Potion", 2, true)
		combat_manager.call("add_item", "Energy Crystal", 2, true)
		combat_manager.call("create_particles", death_world + Vector2(0, -18), ICE, 34)
		combat_manager.call("show_floating_text", death_world + Vector2(0, -34), "+140 XP  +45g  +2 Crystals", GOLD)
	if is_instance_valid(player) and player.has_method("add_camera_shake"):
		player.call("add_camera_shake", 6.0, 0.35)
	_notify("Crystal Golem shattered! Claim the Crystal Chest [E].")


func _process(delta: float) -> void:
	elapsed += delta
	if banner_timer > 0.0:
		banner_timer = maxf(0.0, banner_timer - delta)
	if not is_instance_valid(player):
		return
	var now_in := is_player_in_quarry()
	if now_in and not in_quarry:
		banner_timer = 2.6
	in_quarry = now_in

	if in_quarry and not golem_defeated and not golem_intro_shown and is_instance_valid(active_boss):
		if player.global_position.distance_to(ORIGIN + GOLEM_LOCAL) <= BOSS_MESSAGE_RADIUS:
			golem_intro_shown = true
			AudioFX.sfx(get_tree(), "boss_roar", 0.9, 0.04)
			_notify("CRYSTAL GOLEM awakens! Defeat it to break the seal on the Crystal Chest.")

	if in_quarry or was_in_quarry:
		queue_redraw()
		if ui != null:
			ui.queue_redraw()
	was_in_quarry = in_quarry


func is_player_in_quarry() -> bool:
	if not is_instance_valid(player):
		return false
	if bool(player.get_meta("on_title_screen", false)):
		return false
	if bool(player.get_meta("inside_building", false)) or bool(player.get_meta("inside_lab", false)) or bool(player.get_meta("inside_city", false)):
		return false
	var p: Vector2 = player.global_position
	return p.x >= ORIGIN.x and p.x <= ORIGIN.x + SIZE.x and p.y >= ORIGIN.y and p.y <= ORIGIN.y + SIZE.y


func is_boss_engaged() -> bool:
	if golem_defeated or not is_instance_valid(active_boss) or not is_instance_valid(player):
		return false
	if not in_quarry:
		return false
	return player.global_position.distance_to(ORIGIN + GOLEM_LOCAL) <= 260.0


func set_quarry_camera() -> void:
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	cam.limit_left = int(ORIGIN.x)
	cam.limit_top = int(ORIGIN.y)
	cam.limit_right = int(ORIGIN.x + SIZE.x)
	cam.limit_bottom = int(ORIGIN.y + SIZE.y)
	cam.reset_smoothing()


func _get_companion() -> Node:
	if is_instance_valid(player) and player.has_method("get_companion_system"):
		return player.call("get_companion_system")
	return null


func enter_quarry() -> void:
	if not is_instance_valid(player):
		return
	in_quarry = true
	visited = true
	banner_timer = 2.6
	AudioFX.sfx(get_tree(), "door_open", 0.86, 0.04)
	player.global_position = ORIGIN + ENTRY_LOCAL
	player.velocity = Vector2.ZERO
	player.facing_direction = Vector2.UP
	set_quarry_camera()
	var companion := _get_companion()
	if companion != null and companion.has_method("reset_follower"):
		companion.call("reset_follower")
	# Whisperwood's _process will notice the player left the Wilds; make sure it
	# does not reset the camera limits we just set (Quarry lies at y < 0).
	var whisperwood := get_parent().get_node_or_null("WhisperwoodWilds")
	if whisperwood != null:
		whisperwood.set("in_wilds", false)
	_notify("Whitepeak Quarry — The Crystal Golem guards the Crystal Chest to the north.")


func exit_quarry() -> void:
	if not is_instance_valid(player):
		return
	in_quarry = false
	AudioFX.sfx(get_tree(), "door_open", 0.72, 0.04)
	player.global_position = Vector2(1600 + 1150, 0 + 186)
	player.velocity = Vector2.ZERO
	player.facing_direction = Vector2.DOWN
	var companion := _get_companion()
	if companion != null and companion.has_method("reset_follower"):
		companion.call("reset_follower")
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.limit_left = 0
		cam.limit_top = 0
		cam.limit_right = 2880
		cam.limit_bottom = 960
		cam.reset_smoothing()
	var whisperwood := get_parent().get_node_or_null("WhisperwoodWilds")
	if whisperwood != null:
		whisperwood.call("update_camera", true)
		whisperwood.set("in_wilds", true)
	_notify("Returned to Whisperwood Wilds.")


## Re-applies camera bounds after loading a save (called from GameDirector).
func sync_from_player() -> void:
	if not is_instance_valid(player):
		return
	in_quarry = is_player_in_quarry()
	if in_quarry:
		set_quarry_camera()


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
	if not is_player_in_quarry():
		return

	var local: Vector2 = player.global_position - ORIGIN
	if local.distance_to(ENTRY_LOCAL) <= PROMPT_RADIUS:
		get_viewport().set_input_as_handled()
		exit_quarry()
		return
	if local.distance_to(CHEST_LOCAL) <= CHEST_RADIUS:
		get_viewport().set_input_as_handled()
		open_crystal_chest()
		return
	if local.distance_to(SIGN_LOCAL) <= PROMPT_RADIUS:
		get_viewport().set_input_as_handled()
		read_sign()


func read_sign() -> void:
	AudioFX.sfx(get_tree(), "dialogue_blip")
	_notify("Whitepeak Quarry — Frost wisps guard the old mine. The Crystal Golem holds the key to the Crystal Chest.")


func open_crystal_chest() -> bool:
	if chest_opened:
		AudioFX.sfx(get_tree(), "ui_cancel")
		_notify("The Crystal Chest is empty.")
		return false
	if not golem_defeated:
		AudioFX.sfx(get_tree(), "ui_cancel")
		_notify("The Crystal Chest is sealed by frost magic. Defeat the Crystal Golem first!")
		return false

	chest_opened = true
	AudioFX.sfx(get_tree(), "chest_open")
	var chest_world := ORIGIN + CHEST_LOCAL
	if combat_manager != null:
		var already_owned := bool(combat_manager.call("has_weapon", "frost_pick"))
		if not already_owned:
			combat_manager.call("unlock_weapon", "frost_pick")
			combat_manager.call("add_item", "Energy Crystal", 2)
			combat_manager.call("create_particles", chest_world + Vector2(0, -10), ICE, 26)
			combat_manager.call("show_floating_text", chest_world + Vector2(0, -30), "Frostbite Pick!", GOLD)
			_notify("Crystal Chest: Frostbite Pick (4 DMG) & 2 Energy Crystals!")
		else:
			combat_manager.call("add_coins", 60, true)
			combat_manager.call("add_item", "Healing Potion", 2)
			combat_manager.call("create_particles", chest_world + Vector2(0, -10), ICE, 24)
			_notify("Crystal Chest: 60 Gold & 2 Healing Potions!")
	queue_redraw()
	return true


func _notify(text: String) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var director := parent.get_node_or_null("GameDirector")
	if director != null and director.has_method("show_message"):
		director.call("show_message", text)


func get_save_data() -> Dictionary:
	return {
		"visited": visited,
		"golem_defeated": golem_defeated,
		"chest_opened": chest_opened,
	}


func restore_save_data(data: Dictionary) -> void:
	visited = bool(data.get("visited", false))
	golem_defeated = bool(data.get("golem_defeated", false))
	chest_opened = bool(data.get("chest_opened", false))
	if golem_defeated:
		if is_instance_valid(golem):
			golem.queue_free()
		golem = null
		active_boss = null
		boss_hp = 0
	elif spawned and (golem == null or not is_instance_valid(golem)):
		spawn_golem()


func current_prompt() -> String:
	if not is_instance_valid(player) or not is_player_in_quarry():
		return ""
	var local: Vector2 = player.global_position - ORIGIN
	if local.distance_to(ENTRY_LOCAL) <= PROMPT_RADIUS:
		return "[E] Return to Whisperwood"
	if local.distance_to(CHEST_LOCAL) <= CHEST_RADIUS:
		return "[E] Crystal Chest"
	if local.distance_to(SIGN_LOCAL) <= PROMPT_RADIUS:
		return "[E] Read Sign"
	return ""


# =====================================
# WORLD DRAWING
# =====================================

func _draw() -> void:
	var ox := ORIGIN.x
	var oy := ORIGIN.y

	# 1. Frozen slate floor tiles with snow glints
	draw_rect(Rect2(ox, oy, SIZE.x, SIZE.y), Color("#9BB5C8"))
	for x in range(0, int(SIZE.x), 32):
		for y in range(0, int(SIZE.y), 32):
			var c := Color("#A7C1D2") if ((x / 32 + y / 32) % 2 == 0) else Color("#93AEC2")
			draw_rect(Rect2(ox + x + 1, oy + y + 1, 30, 30), c)
			if ((x * 7 + y * 13) % 17) == 0:
				draw_rect(Rect2(ox + x + 9, oy + y + 11, 3, 2), Color("#D9ECF5"))
			elif ((x * 5 + y * 11) % 23) == 0:
				draw_rect(Rect2(ox + x + 20, oy + y + 21, 2, 2), Color("#E4F2F8"))

	# 2. Frozen pond (west side)
	draw_set_transform(ORIGIN + Vector2(250, 660), 0.0, Vector2(1.75, 0.8))
	draw_circle(Vector2.ZERO, 78.0, Color("#7FB6CC"))
	draw_circle(Vector2.ZERO, 72.0, Color("#9AD1E4"))
	draw_circle(Vector2(-12, -10), 46.0, Color("#B7E1EE"))
	draw_arc(Vector2.ZERO, 58.0, 0.3, 1.9, 12, Color(1.0, 1.0, 1.0, 0.55), 3.0)
	draw_arc(Vector2.ZERO, 34.0, 3.3, 4.6, 10, Color(1.0, 1.0, 1.0, 0.45), 2.0)
	draw_set_transform(Vector2.ZERO)

	# 3. Mine rail track from the lift up to the boss arena
	draw_rect(Rect2(ox + 606, oy + 320, 68, 560), Color("#738A9D"))
	for y in range(330, 880, 28):
		draw_rect(Rect2(ox + 611, oy + y, 58, 5), Color("#627789"))
	for y in range(330, 886, 18):
		draw_rect(Rect2(ox + 622, oy + y, 36, 6), Color("#2F3B4A"))
	draw_rect(Rect2(ox + 626, oy + 320, 3, 566), Color("#C6D7E2"))
	draw_rect(Rect2(ox + 651, oy + 320, 3, 566), Color("#C6D7E2"))

	# Stone path from arena across to the Crystal Chest
	draw_rect(Rect2(ox + 384, oy + 206, 256, 30), Color("#738A9D"))
	for x in range(390, 636, 26):
		draw_rect(Rect2(ox + x, oy + 210, 20, 22), Color("#627789"))
	draw_rect(Rect2(ox + 384, oy + 206, 256, 3), Color("#93A9B8"))

	# 4. Boss arena dais
	var arena := ORIGIN + GOLEM_LOCAL
	draw_circle(arena, 150.0, Color("#7E99AD"))
	draw_circle(arena, 140.0, Color("#8CA7BA"))
	draw_circle(arena, 96.0, Color("#A0BACB"))
	var ring_pulse := 0.55 + 0.45 * sin(elapsed * 2.2)
	draw_arc(arena, 140.0, 0.0, TAU, 40, Color(ICE_DEEP.r, ICE_DEEP.g, ICE_DEEP.b, 0.45), 2.5)
	draw_arc(arena, 104.0, 0.0, TAU, 32, Color(0.4, 0.9, 1.0, 0.25 + 0.25 * ring_pulse), 1.5)
	for i in 8:
		var a := i * TAU / 8.0
		var p1 := arena + Vector2(cos(a), sin(a)) * 80.0
		var p2 := arena + Vector2(cos(a), sin(a)) * 132.0
		draw_line(p1, p2, Color(0.25, 0.55, 0.68, 0.35), 2.0)

	# 5. Lift platform & signage at the south entrance
	_draw_lift(ox, oy)
	_draw_signpost(ox, oy)

	# 6. Mine support scaffolds flanking the arena approach
	_draw_scaffold(ox + 492, oy + 352)
	_draw_scaffold(ox + 788, oy + 352)

	# 7. Snow-dusted pines
	for pos in PINE_SPOTS:
		_draw_pine(ox + pos.x, oy + pos.y, 1.0)

	# 8. Ice crystal outcrops
	var crystal_spots := [
		Vector3(92, 210, 1.0), Vector3(1196, 220, 1.0), Vector3(430, 130, 0.8),
		Vector3(840, 130, 0.8), Vector3(105, 835, 0.9), Vector3(1190, 845, 0.9),
		Vector3(560, 500, 0.55), Vector3(752, 470, 0.55), Vector3(300, 815, 0.6),
	]
	for i in range(crystal_spots.size()):
		var cs: Vector3 = crystal_spots[i]
		var col := ICE_DEEP if i % 2 == 0 else Color("#7E6CC9")
		_draw_crystal_cluster(ox + cs.x, oy + cs.y, cs.z, col)

	# 9. Snow drifts along the edges
	for drift in [
		Vector2(110, 150), Vector2(1170, 150), Vector2(200, 900), Vector2(1080, 905),
		Vector2(990, 740), Vector2(360, 560), Vector2(960, 620), Vector2(520, 880),
	]:
		draw_set_transform(ORIGIN + drift, 0.0, Vector2(1.9, 0.55))
		draw_circle(Vector2.ZERO, 26.0, Color("#E9F4FA"))
		draw_set_transform(Vector2.ZERO)

	# 10. Rock cliff walls around the map border
	_draw_cliff_frame(ox, oy)

	# 11. Crystal Chest
	_draw_chest(ox, oy)


func _draw_cliff_frame(ox: float, oy: float) -> void:
	var rock := Color("#2E3C4B")
	var rock_hi := Color("#4B6276")
	var snow := Color("#E9F4FA")
	# Base cliff walls
	draw_rect(Rect2(ox, oy, SIZE.x, 38), rock)
	draw_rect(Rect2(ox, oy + SIZE.y - 38, SIZE.x, 38), rock)
	draw_rect(Rect2(ox, oy + 38, 38, SIZE.y - 76), rock)
	draw_rect(Rect2(ox + SIZE.x - 38, oy + 38, 38, SIZE.y - 76), rock)
	# Blocky facets
	for x in range(0, int(SIZE.x), 64):
		draw_rect(Rect2(ox + x + 4, oy + 8, 28, 10), rock_hi)
		draw_rect(Rect2(ox + x + 18, oy + SIZE.y - 24, 28, 10), rock_hi)
	for y in range(64, int(SIZE.y) - 64, 72):
		draw_rect(Rect2(ox + 8, oy + y, 12, 28), rock_hi)
		draw_rect(Rect2(ox + SIZE.x - 22, oy + y + 16, 12, 28), rock_hi)
	# Snow cap on the inner rim
	draw_rect(Rect2(ox + 38, oy + 38, SIZE.x - 76, 8), snow)
	draw_rect(Rect2(ox + 38, oy + 64, 8, SIZE.y - 128), Color(0.91, 0.96, 0.98, 0.75))
	draw_rect(Rect2(ox + SIZE.x - 46, oy + 64, 8, SIZE.y - 128), Color(0.91, 0.96, 0.98, 0.75))
	draw_rect(Rect2(ox + 38, oy + SIZE.y - 46, SIZE.x - 76, 8), snow)
	# Hanging icicles on the north wall
	for x in range(52, int(SIZE.x) - 52, 46):
		var length := 8.0 + float((x / 46) % 3) * 4.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(ox + x, oy + 38),
			Vector2(ox + x + 7, oy + 38),
			Vector2(ox + x + 3.5, oy + 38 + length),
		]), Color("#BFEFFF"))


func _draw_lift(ox: float, oy: float) -> void:
	var px := ox + ENTRY_LOCAL.x
	var py := oy + ENTRY_LOCAL.y
	var pulse := 0.5 + 0.5 * sin(elapsed * 4.0)
	# Ground glow + chevrons
	draw_circle(Vector2(px, py + 4), 34.0 + pulse * 4.0, Color(0.4, 0.9, 1.0, 0.08 + 0.05 * pulse))
	for i in 3:
		var cx := px - 26.0 + i * 16.0
		var cy := py + 24.0 + fmod(elapsed * 12.0 + i * 3.0, 6.0)
		var cc := Color(0.65, 0.9, 1.0, 0.55 + 0.3 * pulse)
		draw_line(Vector2(cx, cy), Vector2(cx - 4, cy + 4), cc, 1.5)
		draw_line(Vector2(cx, cy), Vector2(cx + 4, cy + 4), cc, 1.5)
	# Platform
	draw_rect(Rect2(px - 42, py - 6, 84, 24), OUTLINE)
	draw_rect(Rect2(px - 39, py - 3, 78, 18), Color("#8D7659"))
	draw_rect(Rect2(px - 39, py - 3, 78, 4), Color("#B29372"))
	for i in range(4):
		draw_rect(Rect2(px - 30 + i * 18, py + 3, 3, 9), Color("#6E5A45"))
	# Canopy board
	draw_rect(Rect2(px - 36, py - 54, 72, 16), OUTLINE)
	draw_rect(Rect2(px - 34, py - 52, 68, 12), Color("#1B2230"))
	draw_rect(Rect2(px - 34, py - 52, 68, 12), Color("#C99242"), false, 1.0)
	if font != null:
		draw_string(font, Vector2(px - 33, py - 43), "WHITEPEAK LIFT", HORIZONTAL_ALIGNMENT_CENTER, 66, 7, GOLD)
	# Posts + beacon
	draw_rect(Rect2(px - 32, py - 38, 3, 34), OUTLINE)
	draw_rect(Rect2(px + 29, py - 38, 3, 34), OUTLINE)
	draw_circle(Vector2(px, py - 62), 9.0 + 4.0 * pulse, Color(0.4, 0.9, 1.0, 0.2))
	draw_circle(Vector2(px, py - 62), 3.0, ICE)


func _draw_signpost(ox: float, oy: float) -> void:
	var sx := ox + SIGN_LOCAL.x
	var sy := oy + SIGN_LOCAL.y
	draw_rect(Rect2(sx - 2, sy - 4, 4, 26), Color("#3B2F2C"))
	draw_rect(Rect2(sx - 26, sy - 26, 52, 20), OUTLINE)
	draw_rect(Rect2(sx - 24, sy - 24, 48, 16), Color("#8D7659"))
	if font != null:
		draw_string(font, Vector2(sx - 24, sy - 12), "CRYSTAL", HORIZONTAL_ALIGNMENT_CENTER, 48, 7, Color("#FFF1CF"))


func _draw_scaffold(x: float, y: float) -> void:
	var wood := Color("#6B4E3D")
	var wood_hi := Color("#8A6850")
	for side in [-1, 1]:
		var px: float = x + float(side) * 32.0
		draw_rect(Rect2(px - 4, y - 62, 8, 66), OUTLINE)
		draw_rect(Rect2(px - 2, y - 60, 5, 62), wood)
		draw_rect(Rect2(px - 2, y - 60, 2, 62), wood_hi)
	draw_rect(Rect2(x - 42, y - 66, 84, 9), OUTLINE)
	draw_rect(Rect2(x - 40, y - 64, 80, 5), wood_hi)
	draw_rect(Rect2(x - 24, y - 46, 48, 5), Color("#4A5F72"))
	draw_circle(Vector2(x, y - 38), 12.0, Color(1.0, 0.82, 0.45, 0.16))
	draw_circle(Vector2(x, y - 38), 3.5, GOLD)


func _draw_pine(bx: float, by: float, s: float) -> void:
	draw_set_transform(Vector2(bx, by), 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, 17.0 * s, Color(0.06, 0.09, 0.14, 0.26))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(bx - 3 * s, by - 12 * s, 6 * s, 12 * s), Color("#4A3A35"))
	for i in range(3):
		var w := (16.0 - i * 3.5) * s
		var top := by - (28.0 + i * 14.0) * s
		var bottom := by - (10.0 + i * 14.0) * s
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx, top), Vector2(bx + w, bottom), Vector2(bx - w, bottom),
		]), Color("#2A4E4C"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx, top), Vector2(bx + w, bottom), Vector2(bx + w * 0.35, bottom),
			Vector2(bx + w * 0.12, top + (bottom - top) * 0.3),
		]), Color("#3C6A63"))
		var cap_h := (bottom - top) * 0.42
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx, top),
			Vector2(bx + w * 0.5, top + cap_h),
			Vector2(bx + w * 0.2, top + cap_h * 0.8),
			Vector2(bx, top + cap_h * 1.25),
			Vector2(bx - w * 0.22, top + cap_h * 0.82),
			Vector2(bx - w * 0.5, top + cap_h),
		]), Color("#E9F4FA"))


func _draw_crystal_cluster(bx: float, by: float, s: float, col: Color) -> void:
	draw_set_transform(Vector2(bx, by - 2), 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, 18.0 * s, Color(0.06, 0.09, 0.14, 0.25))
	draw_set_transform(Vector2.ZERO)
	_draw_shard(bx - 9 * s, by, 6.0 * s, 18.0 * s, col, -3.0 * s)
	_draw_shard(bx + 10 * s, by, 5.5 * s, 15.0 * s, col, 3.0 * s)
	_draw_shard(bx, by, 7.5 * s, 28.0 * s, col, 0.0)
	draw_circle(Vector2(bx, by - 14 * s), 10.0 * s, Color(col.r, col.g, col.b, 0.12))


func _draw_shard(bx: float, by: float, w: float, h: float, col: Color, lean: float) -> void:
	var tip := Vector2(bx + lean, by - h)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bx - w, by), Vector2(bx - w * 0.8, by - h * 0.55), tip,
		Vector2(bx + w * 0.8, by - h * 0.55), Vector2(bx + w, by),
	]), OUTLINE)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bx - w * 0.62, by - h * 0.08), Vector2(bx - w * 0.48, by - h * 0.5),
		Vector2(bx + lean * 0.9, by - h * 0.8), Vector2(bx + w * 0.48, by - h * 0.5),
		Vector2(bx + w * 0.62, by - h * 0.08),
	]), col)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bx - w * 0.42, by - h * 0.16), Vector2(bx - w * 0.34, by - h * 0.5),
		Vector2(bx + lean * 0.45, by - h * 0.68), Vector2(bx + lean * 0.1, by - h * 0.36),
	]), col.lightened(0.45))


func _draw_chest(ox: float, oy: float) -> void:
	var cx := ox + CHEST_LOCAL.x
	var cy := oy + CHEST_LOCAL.y
	if not chest_opened:
		if golem_defeated:
			draw_circle(Vector2(cx, cy - 6), 16.0 + sin(elapsed * 4.0) * 3.0, Color(0.55, 0.9, 1.0, 0.18))
		draw_rect(Rect2(cx - 10, cy - 13, 20, 16), OUTLINE)
		draw_rect(Rect2(cx - 8, cy - 11, 16, 12), Color("#4E86A3"))
		draw_rect(Rect2(cx - 8, cy - 11, 16, 4), Color("#BFEFFF"))
		draw_rect(Rect2(cx - 2, cy - 6, 4, 4), GOLD)
		if not golem_defeated:
			draw_rect(Rect2(cx - 4, cy - 24, 8, 9), OUTLINE)
			draw_rect(Rect2(cx - 2, cy - 22, 4, 5), Color("#7FD3EE"))
	else:
		draw_rect(Rect2(cx - 10, cy - 6, 20, 8), OUTLINE)
		draw_rect(Rect2(cx - 8, cy - 4, 16, 5), Color("#3E6E86"))


# =====================================
# UI
# =====================================

func _draw_ui() -> void:
	if ui == null or not is_instance_valid(player):
		return
	if get_tree().paused or bool(player.get_meta("on_title_screen", false)):
		return
	if not in_quarry:
		return

	var alive := not bool(player.get("is_dead"))

	if banner_timer > 0.0:
		var a := clampf(banner_timer / 0.6, 0.0, 1.0)
		ui.draw_rect(Rect2(110, 34, 260, 38), Color(0.14, 0.13, 0.2, 0.82 * a))
		ui.draw_rect(Rect2(110, 34, 260, 38), ICE, false, 1.5)
		ui.draw_string(font, Vector2(114, 52), "WHITEPEAK QUARRY", HORIZONTAL_ALIGNMENT_CENTER, 252, 13, Color(1.0, 0.85, 0.5, a))
		ui.draw_string(font, Vector2(114, 65), "Frozen Crystal Mine  •  North of Whisperwood", HORIZONTAL_ALIGNMENT_CENTER, 252, 7, Color(0.75, 0.92, 0.97, a))
	else:
		ui.draw_rect(Rect2(178, 6, 124, 14), Color(0.14, 0.13, 0.2, 0.78))
		ui.draw_rect(Rect2(178, 6, 124, 14), Color("#5FA8C4"), false, 1.0)
		ui.draw_string(font, Vector2(180, 16), "WHITEPEAK QUARRY", HORIZONTAL_ALIGNMENT_CENTER, 120, 7, ICE)

	# Crystal Golem boss bar
	if banner_timer <= 0.0 and is_instance_valid(active_boss) and boss_hp > 0:
		ui.draw_rect(Rect2(132, 24, 216, 24), Color(0.14, 0.13, 0.2, 0.94))
		ui.draw_rect(Rect2(132, 24, 216, 24), Color("#A47A52"), false, 1.0)
		ui.draw_string(font, Vector2(136, 34), "CRYSTAL GOLEM", HORIZONTAL_ALIGNMENT_CENTER, 208, 8, GOLD)
		var r := clampf(float(boss_hp) / maxf(float(boss_max_hp), 1.0), 0.0, 1.0)
		ui.draw_rect(Rect2(140, 38, 200, 6), Color("#181824"))
		ui.draw_rect(Rect2(140, 38, 200.0 * r, 6), Color("#F06E5E"))

	if not alive:
		return

	var local: Vector2 = player.global_position - ORIGIN
	var canvas_xf := get_viewport().get_canvas_transform()
	if local.distance_to(ENTRY_LOCAL) <= PROMPT_RADIUS:
		var world_pos := ORIGIN + ENTRY_LOCAL + Vector2(0, -66)
		_draw_prompt_world(canvas_xf * world_pos, "[E] Return to Whisperwood")
	elif local.distance_to(CHEST_LOCAL) <= CHEST_RADIUS:
		var world_pos2 := ORIGIN + CHEST_LOCAL + Vector2(0, -28)
		_draw_prompt_world(canvas_xf * world_pos2, "[E] Crystal Chest")
	elif local.distance_to(SIGN_LOCAL) <= PROMPT_RADIUS:
		var world_pos3 := ORIGIN + SIGN_LOCAL + Vector2(0, -34)
		_draw_prompt_world(canvas_xf * world_pos3, "[E] Read Sign")


func _draw_prompt_world(screen_pos: Vector2, text: String) -> void:
	var w := maxf(64.0, float(text.length()) * 6.0 + 14.0)
	var rect := Rect2(screen_pos.x - w * 0.5, screen_pos.y - 16.0, w, 15.0)
	ui.draw_rect(rect, Color(0.14, 0.13, 0.2, 0.92))
	ui.draw_rect(rect, Color("#A47A52"), false, 1.0)
	ui.draw_string(font, Vector2(rect.position.x, rect.position.y + 11.0), text, HORIZONTAL_ALIGNMENT_CENTER, w, 8, Color("#FFDF9E"))
