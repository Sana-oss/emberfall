extends SceneTree
## Rebuilds the generated Godot resources: SpriteFrames and the TileSet.
## Run after tools/generate_art.py or whenever a frame layout changes:
##
##     godot --headless --path . --script res://tools/build_resources.gd
##
## Outputs:
##     res://assets/player_frames.tres
##     res://assets/gem_frames.tres
##     res://assets/enemy_frames.tres
##     res://assets/tileset.tres

const TILE := 16
## Tileset atlas columns (row 0) that should collide with the world.
const SOLID_TILES: Array[int] = [0, 1, 2, 3, 4]
const TILE_COUNT := 7


func _init() -> void:
	var ok := true
	ok = _build_frames("res://assets/sprites/player.png", "res://assets/player_frames.tres", {
		"idle": {"frames": [0, 1], "speed": 2.5, "loop": true},
		"run": {"frames": [2, 3, 4, 5, 6, 7], "speed": 13.0, "loop": true},
		"jump": {"frames": [8], "speed": 1.0, "loop": false},
		"fall": {"frames": [9], "speed": 1.0, "loop": false},
	}) and ok
	ok = _build_frames("res://assets/sprites/gem.png", "res://assets/gem_frames.tres", {
		"spin": {"frames": [0, 1, 2, 3, 4, 5], "speed": 10.0, "loop": true},
	}) and ok
	ok = _build_frames("res://assets/sprites/enemy.png", "res://assets/enemy_frames.tres", {
		"walk": {"frames": [0, 1, 2, 3], "speed": 6.0, "loop": true},
		"squash": {"frames": [4], "speed": 1.0, "loop": false},
	}) and ok
	ok = _build_tileset() and ok
	print("build_resources: %s" % ("ok" if ok else "FAILED"))
	quit(0 if ok else 1)


func _build_frames(sheet_path: String, out_path: String, anims: Dictionary) -> bool:
	var tex: Texture2D = load(sheet_path)
	if tex == null:
		push_error("Missing texture: %s" % sheet_path)
		return false
	var frame_size := Vector2i(TILE, tex.get_height())
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	for anim_name: String in anims:
		var cfg: Dictionary = anims[anim_name]
		sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, cfg["speed"])
		sf.set_animation_loop(anim_name, cfg["loop"])
		for i: int in cfg["frames"]:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * frame_size.x, 0, frame_size.x, frame_size.y)
			sf.add_frame(anim_name, at)
	var err := ResourceSaver.save(sf, out_path)
	if err != OK:
		push_error("Could not save %s (%s)" % [out_path, error_string(err)])
		return false
	print("  frames  %s -> %s" % [sheet_path.get_file(), out_path])
	return true


func _build_tileset() -> bool:
	var tex: Texture2D = load("res://assets/tiles/tileset.png")
	if tex == null:
		push_error("Missing texture: res://assets/tiles/tileset.png")
		return false
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	# One physics layer: world solids (collision layer bit 1).
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)

	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(TILE, TILE)
	# The source must be registered with the TileSet before tiles get TileData,
	# otherwise the TileData has no physics layers to attach collision to.
	ts.add_source(src, 0)
	var h := TILE / 2.0
	for i in TILE_COUNT:
		var coords := Vector2i(i, 0)
		src.create_tile(coords)
		if i in SOLID_TILES:
			var td := src.get_tile_data(coords, 0)
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h),
			]))
	var err := ResourceSaver.save(ts, "res://assets/tileset.tres")
	if err != OK:
		push_error("Could not save tileset (%s)" % error_string(err))
		return false
	print("  tileset -> res://assets/tileset.tres (%d tiles, %d solid)" % [TILE_COUNT, SOLID_TILES.size()])
	return true
