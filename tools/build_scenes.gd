extends SceneTree
## Rebuilds every Godot scene under res://scenes/ from code so the project
## stays fully reproducible without hand-editing .tscn files.
##
##     godot --headless --path . --script res://tools/build_scenes.gd
##
## Outputs:
##     res://scenes/player.tscn
##     res://scenes/enemy.tscn
##     res://scenes/gem.tscn
##     res://scenes/goal.tscn
##     res://scenes/spike.tscn
##     res://scenes/checkpoint.tscn
##     res://scenes/main.tscn
##
## Collision layers: 1 = world tiles (Ground), 2 = player, 4 = enemies.
## Areas (gems, goal, spikes, checkpoints, enemy sensors) sit on layer 0 and
## only mask layer 2, so they watch the player without colliding with anything.

const TILE := 16


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes"))
	var ok := true
	ok = _build_player() and ok
	ok = _build_enemy() and ok
	ok = _build_gem() and ok
	ok = _build_goal() and ok
	ok = _build_spike() and ok
	ok = _build_checkpoint() and ok
	ok = _build_main() and ok
	print("build_scenes: %s" % ("ok" if ok else "FAILED"))
	quit(0 if ok else 1)


# ------------------------------------------------------------------ helpers
func _attach(parent: Node, child: Node, node_name: String, owner_node: Node) -> Node:
	child.name = node_name
	parent.add_child(child)
	child.owner = owner_node
	return child


func _rect_shape(w: float, h: float) -> RectangleShape2D:
	var r := RectangleShape2D.new()
	r.size = Vector2(w, h)
	return r


func _collider(parent: Node, owner_node: Node, w: float, h: float, pos: Vector2, node_name: String = "Shape") -> CollisionShape2D:
	var cs := CollisionShape2D.new()
	cs.shape = _rect_shape(w, h)
	cs.position = pos
	_attach(parent, cs, node_name, owner_node)
	return cs


func _attach_script(node: Node, script_path: String) -> void:
	var scr: Script = load(script_path)
	if scr == null:
		push_error("Missing script: %s" % script_path)
		return
	node.set_script(scr)


func _save(root: Node, path: String) -> bool:
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("pack failed for %s (%s)" % [path, error_string(err)])
		root.free()
		return false
	err = ResourceSaver.save(packed, path)
	root.free()
	if err != OK:
		push_error("save failed for %s (%s)" % [path, error_string(err)])
		return false
	print("  scene  %s" % path)
	return true


# ------------------------------------------------------------------ player
func _build_player() -> bool:
	var root := CharacterBody2D.new()
	root.name = "Player"
	_attach_script(root, "res://scripts/player.gd")
	root.collision_layer = 2
	root.collision_mask = 1
	root.motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED

	# 16x24 frames centred on the origin, feet at local y = +12.
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = load("res://assets/player_frames.tres")
	sprite.animation = &"idle"
	sprite.autoplay = &"idle"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_attach(root, sprite, "Sprite", root)

	# 10x20 body: bottom edge sits on local y = +12 (the feet line).
	_collider(root, root, 10.0, 20.0, Vector2(0.0, 2.0))

	return _save(root, "res://scenes/player.tscn")


# ------------------------------------------------------------------ enemy
func _build_enemy() -> bool:
	var root := CharacterBody2D.new()
	root.name = "Enemy"
	_attach_script(root, "res://scripts/enemy.gd")
	root.collision_layer = 4
	root.collision_mask = 1
	root.motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED

	# 16x16 frames centred on the origin, feet at local y = +8.
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = load("res://assets/enemy_frames.tres")
	sprite.animation = &"walk"
	sprite.autoplay = &"walk"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_attach(root, sprite, "Sprite", root)

	# 12x12 body: bottom edge on local y = +8 (the feet line, cell bottom).
	_collider(root, root, 12.0, 12.0, Vector2(0.0, 2.0))

	# Sensor watches for the player. It reaches 12px above the feet line so a
	# fast fall (<= 5.5px per physics tick) is always first seen while the
	# player's feet are still above the enemy centre, making stomps reliable.
	var sensor := Area2D.new()
	sensor.collision_layer = 0
	sensor.collision_mask = 2
	sensor.monitoring = true
	sensor.monitorable = false
	_attach(root, sensor, "Sensor", root)
	_collider(sensor, root, 12.0, 20.0, Vector2(0.0, -2.0))

	# Ledge probe straight below the leading edge. Enemies start walking left.
	var ray := RayCast2D.new()
	ray.position = Vector2(-9.0, 0.0)
	ray.target_position = Vector2(0.0, 14.0)
	ray.collision_mask = 1
	ray.collide_with_areas = false
	ray.enabled = true
	_attach(root, ray, "EdgeRay", root)

	return _save(root, "res://scenes/enemy.tscn")


# ------------------------------------------------------------------ gem
func _build_gem() -> bool:
	var root := Area2D.new()
	root.name = "Gem"
	_attach_script(root, "res://scripts/gem.gd")
	root.collision_layer = 0
	root.collision_mask = 2
	root.monitoring = true
	root.monitorable = false

	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = load("res://assets/gem_frames.tres")
	sprite.autoplay = "spin"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_attach(root, sprite, "Sprite", root)

	_collider(root, root, 10.0, 10.0, Vector2.ZERO)

	return _save(root, "res://scenes/gem.tscn")


# ------------------------------------------------------------------ goal
func _build_goal() -> bool:
	var root := Area2D.new()
	root.name = "Goal"
	_attach_script(root, "res://scripts/goal.gd")
	root.collision_layer = 0
	root.collision_mask = 2
	root.monitoring = true
	root.monitorable = false

	# 24x48 flag: origin is at the feet, sprite hangs 48px above the origin.
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/sprites/goal.png")
	sprite.position = Vector2(0.0, -24.0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_attach(root, sprite, "Sprite", root)

	_collider(root, root, 16.0, 40.0, Vector2(0.0, -20.0))

	return _save(root, "res://scenes/goal.tscn")


# ------------------------------------------------------------------ spike
func _build_spike() -> bool:
	var root := Area2D.new()
	root.name = "Spike"
	_attach_script(root, "res://scripts/spike.gd")
	root.collision_layer = 0
	root.collision_mask = 2
	root.monitoring = true
	root.monitorable = false

	# Self-contained art: atlas region (5,0) of tileset.png is the spike tile.
	var atlas_tex := AtlasTexture.new()
	atlas_tex.atlas = load("res://assets/tiles/tileset.png")
	atlas_tex.region = Rect2(5 * TILE, 0, TILE, TILE)
	var sprite := Sprite2D.new()
	sprite.texture = atlas_tex
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_attach(root, sprite, "Sprite", root)

	# Spikes fill the lower half of the cell; origin sits at the cell centre.
	_collider(root, root, 14.0, 6.0, Vector2(0.0, 3.0))

	return _save(root, "res://scenes/spike.tscn")


# ------------------------------------------------------------------ checkpoint
func _build_checkpoint() -> bool:
	var root := Area2D.new()
	root.name = "Checkpoint"
	_attach_script(root, "res://scripts/checkpoint.gd")
	root.collision_layer = 0
	root.collision_mask = 2
	root.monitoring = true
	root.monitorable = false

	# Drawn lantern-flag spans x -7..17, y -42..0 around its feet origin.
	_collider(root, root, 20.0, 40.0, Vector2(6.0, -20.0))

	return _save(root, "res://scenes/checkpoint.tscn")


# ------------------------------------------------------------------ main
func _build_main() -> bool:
	var root := Node2D.new()
	root.name = "Main"
	_attach_script(root, "res://scripts/game.gd")

	# Parallax sky on its own canvas layer behind the world (layer -1).
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -1
	_attach(root, bg_layer, "BackdropLayer", root)
	var bg := Control.new()
	_attach_script(bg, "res://scripts/bg.gd")
	bg.position = Vector2.ZERO
	bg.size = Vector2(480.0, 270.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set("sky", load("res://assets/bg/sky.png"))
	bg.set("hills_far", load("res://assets/bg/hills_far.png"))
	bg.set("hills_near", load("res://assets/bg/hills_near.png"))
	bg.set("cloud_a", load("res://assets/bg/cloud_a.png"))
	bg.set("cloud_b", load("res://assets/bg/cloud_b.png"))
	_attach(bg_layer, bg, "Background", root)

	# Tile layers: Ground collides, Deco only paints (bushes, spikes art).
	var tile_set: TileSet = load("res://assets/tileset.tres")
	var ground := TileMapLayer.new()
	ground.tile_set = tile_set
	_attach(root, ground, "Ground", root)
	var deco := TileMapLayer.new()
	deco.tile_set = tile_set
	deco.collision_enabled = false
	_attach(root, deco, "Deco", root)

	# Dynamic layers filled by game.gd from the level file.
	var entities := Node2D.new()
	_attach(root, entities, "Entities", root)
	var fx := Node2D.new()
	_attach(root, fx, "FX", root)

	# Camera: follows the hero, bounds are set from the level size at load.
	var cam := Camera2D.new()
	cam.position = Vector2(240.0, 135.0)
	cam.enabled = true
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	_attach(root, cam, "Camera", root)

	# Screen-space HUD above the world.
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 10
	_attach(root, hud_layer, "HUDLayer", root)
	var hud := Control.new()
	_attach_script(hud, "res://scripts/hud.gd")
	hud.position = Vector2.ZERO
	hud.size = Vector2(480.0, 270.0)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_attach(hud_layer, hud, "HUD", root)

	# Looping music (game.gd enables looping on the stream at runtime).
	var music := AudioStreamPlayer.new()
	music.stream = load("res://assets/music/theme.wav")
	music.volume_db = -10.0
	_attach(root, music, "Music", root)

	return _save(root, "res://scenes/main.tscn")
