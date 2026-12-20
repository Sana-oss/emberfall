extends RefCounted

const MAP_W := 100 # 1600 px
const MAP_H := 75  # 1200 px
const TILE := 16

var world: Node2D
var objects: Node2D


func _run() -> void:
	world = Node2D.new()
	world.name = "Mossbrook"
	world.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var grass_layer := create_tile_layer("Grass", "res://Assets/Tilesets/grass.png", -10)
	var roads_layer := create_tile_layer("Roads", "res://Assets/Tilesets/road.png", -9)
	var river_layer := create_tile_layer("River", "res://Assets/Tilesets/water.png", -8)

	# Fill base grass
	for y in range(MAP_H):
		for x in range(MAP_W):
			grass_layer.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)

	# River band across y = 56..59 (896..960 px)
	for y in range(56, 60):
		for x in range(MAP_W):
			river_layer.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)

	# Main vertical avenue from Pump Station down across bridge into boss arena
	for y in range(18, 70):
		for x in range(48, 53):
			roads_layer.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)

	# Upper village street connecting Kai's House (416,408) & Mira's Workshop (1184,408)
	for x in range(22, 78):
		for y in range(26, 29):
			roads_layer.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)

	# Lower village street connecting Research House (416,728) & Otis's Store (1184,728)
	for x in range(22, 78):
		for y in range(46, 49):
			roads_layer.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)

	# Plaza around spawn (800, 608)
	for x in range(44, 57):
		for y in range(34, 42):
			roads_layer.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)

	# Bridge crossing visual
	var bridge := Sprite2D.new()
	bridge.name = "WoodenBridge"
	bridge.texture = load("res://Assets/Environment/Props/bridge.png")
	bridge.position = Vector2(808, 928)
	bridge.z_index = -7
	add_owned(world, bridge)

	# River collision walls leaving the bridge (x=760..856) wide open
	create_boundary("RiverLeft", Vector2(380, 928), Vector2(760, 64))
	create_boundary("RiverRight", Vector2(1228, 928), Vector2(744, 64))

	# Outer map boundaries
	create_boundary("NorthBoundary", Vector2(800, 12), Vector2(1600, 24))
	create_boundary("SouthBoundary", Vector2(800, 1188), Vector2(1600, 24))
	create_boundary("WestBoundary", Vector2(12, 600), Vector2(24, 1200))
	create_boundary("EastBoundary", Vector2(1588, 600), Vector2(24, 1200))

	# Y-sorted objects container
	objects = Node2D.new()
	objects.name = "Objects"
	objects.y_sort_enabled = true
	add_owned(world, objects)

	# Buildings aligned EXACTLY with InteriorSystem.doors:
	# home=(416,408), workshop=(1184,408), research=(416,728), store=(1184,728)
	create_building("PlayerHouse", "res://Assets/Environment/Buildings/player_house.png", Vector2(416, 408))
	create_building("MechanicWorkshop", "res://Assets/Environment/Buildings/workshop.png", Vector2(1184, 408))
	create_building("VillageHouseA", "res://Assets/Environment/Buildings/research_house.png", Vector2(416, 728))
	create_building("VillageHouseB", "res://Assets/Environment/Buildings/general_store.png", Vector2(1184, 728))

	generate_forest()

	var packed := PackedScene.new()
	if packed.pack(world) != OK:
		push_error("Cannot pack Mossbrook.tscn")
		world.free()
		return
	var err := ResourceSaver.save(packed, "res://Scenes/World/Mossbrook.tscn")
	world.free()
	if err != OK:
		push_error("Cannot save Mossbrook.tscn")


func add_owned(parent: Node, child: Node) -> void:
	parent.add_child(child, true)
	child.owner = world


func create_tile_layer(layer_name: String, tex_path: String, z: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.z_index = z
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	var src := TileSetAtlasSource.new()
	src.texture = load(tex_path)
	src.texture_region_size = Vector2i(TILE, TILE)
	src.create_tile(Vector2i.ZERO)
	ts.add_source(src, 0)
	layer.tile_set = ts
	add_owned(world, layer)
	return layer


func create_boundary(bname: String, pos: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.name = bname
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape2D.new()
	col.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = size
	col.shape = shape
	add_owned(world, body)
	body.add_child(col, true)
	col.owner = world


func create_building(bname: String, tex_path: String, door_pos: Vector2) -> void:
	var body := StaticBody2D.new()
	body.name = bname
	body.position = door_pos
	body.collision_layer = 1
	body.collision_mask = 0
	add_owned(objects, body)

	var spr := Sprite2D.new()
	spr.name = "Sprite2D"
	spr.texture = load(tex_path)
	spr.position = Vector2(0, -48)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.add_child(spr, true)
	spr.owner = world

	var col := CollisionShape2D.new()
	col.name = "CollisionShape2D"
	var shape := RectangleShape2D.new()
	shape.size = Vector2(104, 48)
	col.shape = shape
	col.position = Vector2(0, -30)
	body.add_child(col, true)
	col.owner = world


func generate_forest() -> void:
	var pine_tex := load("res://Assets/Environment/Trees/pine.png")
	var oak_tex := load("res://Assets/Environment/Trees/oak.png")

	var tree_container := Node2D.new()
	tree_container.name = "Trees"
	tree_container.y_sort_enabled = true
	add_owned(objects, tree_container)

	var idx := 0
	# Northern forest border
	for x in range(60, 1560, 64):
		if x > 690 and x < 920:
			continue
		spawn_tree(tree_container, idx, Vector2(x, 120 + (idx % 2) * 28), pine_tex if idx % 3 != 0 else oak_tex)
		idx += 1
		spawn_tree(tree_container, idx, Vector2(x + 24, 190 + (idx % 2) * 20), oak_tex if idx % 2 == 0 else pine_tex)
		idx += 1

	# Side framing trees
	for y in range(260, 860, 84):
		spawn_tree(tree_container, idx, Vector2(88 + (idx % 2) * 26, y), pine_tex)
		idx += 1
		spawn_tree(tree_container, idx, Vector2(1512 - (idx % 2) * 26, y), oak_tex)
		idx += 1

	# Southern deep forest border (below slime & boss arena)
	for x in range(60, 1560, 72):
		spawn_tree(tree_container, idx, Vector2(x, 1140 - (idx % 2) * 20), pine_tex if idx % 2 == 0 else oak_tex)
		idx += 1

	# A few cozy village grove trees between buildings
	for pos in [
		Vector2(260, 560), Vector2(310, 590), Vector2(1340, 560), Vector2(1290, 595),
		Vector2(610, 290), Vector2(1010, 290), Vector2(280, 1020), Vector2(1320, 1015)
	]:
		spawn_tree(tree_container, idx, pos, oak_tex if idx % 2 == 0 else pine_tex)
		idx += 1


func spawn_tree(parent: Node2D, idx: int, pos: Vector2, tex: Texture2D) -> void:
	var body := StaticBody2D.new()
	body.name = "Tree_%02d" % idx
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body, true)
	body.owner = world

	var spr := Sprite2D.new()
	spr.name = "Sprite2D"
	spr.texture = tex
	spr.position = Vector2(0, -22)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.add_child(spr, true)
	spr.owner = world

	var col := CollisionShape2D.new()
	col.name = "CollisionShape2D"
	var shape := CircleShape2D.new()
	shape.radius = 8.0
	col.shape = shape
	col.position = Vector2(0, -4)
	body.add_child(col, true)
	col.owner = world

