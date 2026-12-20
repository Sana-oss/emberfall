extends RefCounted

const OUTLINE := Color("#29283B")


func _run() -> void:
	generate_tiles()
	generate_trees()
	generate_buildings()
	generate_bridge()
	generate_kai_frames()
	generate_icon()


## 128x128 project icon: an ember sun setting behind the last railway.
## Drawn on a 32x32 grid and nearest-neighbour scaled 4x to keep crisp pixels.
func generate_icon() -> void:
	var size := 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var bg_top := Color("#242038")
	var bg_bottom := Color("#14121D")
	for y in size:
		var row_t := float(y) / float(size - 1)
		img.fill_rect(Rect2i(0, y, size, 1), bg_top.lerp(bg_bottom, row_t))

	# Frame
	img.fill_rect(Rect2i(0, 0, size, 1), Color("#A47A52"))
	img.fill_rect(Rect2i(0, size - 1, size, 1), Color("#5E4630"))
	img.fill_rect(Rect2i(0, 0, 1, size), Color("#8D7659"))
	img.fill_rect(Rect2i(size - 1, 0, 1, size), Color("#8D7659"))

	# Stars
	for star in [Vector2i(5, 4), Vector2i(25, 5), Vector2i(9, 9), Vector2i(23, 10)]:
		img.set_pixel(star.x, star.y, Color("#9FB1BD"))

	# Setting ember sun (clipped by the horizon at y = 20)
	var cx := 16.0
	var cy := 12.5
	for y in range(1, 21):
		for x in range(1, size - 1):
			var dx := float(x) + 0.5 - cx
			var dy := float(y) + 0.5 - cy
			var d := sqrt(dx * dx + dy * dy)
			if d < 9.6:
				img.set_pixel(x, y, Color("#F06E5E"))
			if d < 8.2:
				img.set_pixel(x, y, Color("#FF9F4A"))
			if d < 6.6:
				img.set_pixel(x, y, Color("#FFD881"))
			if d < 3.6:
				img.set_pixel(x, y, Color("#FFF1CF"))

	# Horizon with cyan signal strips
	for x in range(1, size - 1):
		img.set_pixel(x, 20, Color("#4A3F5C"))
	for x in range(4, 10):
		img.set_pixel(x, 20, Color("#65E8D6"))
	for x in range(22, 28):
		img.set_pixel(x, 20, Color("#65E8D6"))

	# Railway ties, widening toward the viewer
	for tie_y in [23, 26, 29]:
		var tie_t := float(tie_y - 21) / 10.0
		var left_x := int(round(lerpf(13.0, 6.0, tie_t))) - 2
		var right_x := int(round(lerpf(18.0, 25.0, tie_t))) + 2
		img.fill_rect(Rect2i(left_x, tie_y, right_x - left_x + 1, 1), Color("#A47A52"))

	# Rails converging at the horizon
	for y in range(21, size - 1):
		var t := float(y - 21) / 10.0
		var lx := int(floor(lerpf(13.0, 6.0, t)))
		var rx := int(floor(lerpf(18.0, 25.0, t)))
		for ox in range(2):
			img.set_pixel(lx + ox, y, Color("#F7E7BC"))
			img.set_pixel(rx - 1 + ox, y, Color("#F7E7BC"))
	img.set_pixel(15, 21, Color("#65E8D6"))
	img.set_pixel(16, 21, Color("#65E8D6"))

	img.resize(128, 128, Image.INTERPOLATE_NEAREST)
	save_img(img, "res://icon.png")


func fill_rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	for py in range(maxi(0, y), mini(img.get_height(), y + h)):
		for px in range(maxi(0, x), mini(img.get_width(), x + w)):
			img.set_pixel(px, py, col)


func save_img(img: Image, path: String) -> void:
	var err := img.save_png(path)
	if err != OK:
		push_error("Failed saving PNG: " + path)


func generate_tiles() -> void:
	# Grass tile 16x16
	var grass := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	grass.fill(Color("#4E7D4B"))
	var blades := [
		Vector2i(2, 3), Vector2i(7, 2), Vector2i(13, 5), Vector2i(4, 9),
		Vector2i(11, 11), Vector2i(1, 14), Vector2i(9, 13), Vector2i(14, 1)
	]
	for b in blades:
		fill_rect(grass, b.x, b.y, 1, 2, Color("#669959"))
		if b.x + 1 < 16:
			grass.set_pixel(b.x + 1, b.y + 1, Color("#3E663D"))
	grass.set_pixel(5, 6, Color("#73A861"))
	grass.set_pixel(12, 8, Color("#73A861"))
	grass.set_pixel(3, 12, Color("#E8D67D")) # tiny meadow flower
	grass.set_pixel(10, 4, Color("#406A3E"))
	save_img(grass, "res://Assets/Tilesets/grass.png")

	# Road tile 16x16 (warm cobblestone path)
	var road := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	road.fill(Color("#A88662"))
	var stones := [
		Rect2i(1, 1, 6, 5), Rect2i(8, 1, 7, 5),
		Rect2i(0, 7, 4, 4), Rect2i(5, 7, 7, 4), Rect2i(13, 7, 3, 4),
		Rect2i(1, 12, 6, 3), Rect2i(8, 12, 6, 3)
	]
	for i in range(stones.size()):
		var r: Rect2i = stones[i]
		var col := Color("#C29F78") if i % 2 == 0 else Color("#B5916B")
		fill_rect(road, r.position.x, r.position.y, r.size.x, r.size.y, col)
		fill_rect(road, r.position.x, r.position.y, r.size.x, 1, Color("#D4B48C"))
	save_img(road, "res://Assets/Tilesets/road.png")

	# Water tile 16x16
	var water := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	water.fill(Color("#3C7B96"))
	fill_rect(water, 0, 2, 16, 2, Color("#4C8FAD"))
	fill_rect(water, 2, 5, 6, 1, Color("#75BDD6"))
	fill_rect(water, 9, 10, 6, 1, Color("#75BDD6"))
	fill_rect(water, 0, 13, 16, 2, Color("#2F647D"))
	save_img(water, "res://Assets/Tilesets/water.png")


func generate_trees() -> void:
	# Pine tree 32x48
	var pine := Image.create(32, 48, false, Image.FORMAT_RGBA8)
	pine.fill(Color(0, 0, 0, 0))
	fill_rect(pine, 12, 36, 8, 11, OUTLINE)
	fill_rect(pine, 13, 37, 6, 9, Color("#6D4A36"))
	fill_rect(pine, 14, 37, 2, 9, Color("#8A6045"))
	var tiers := [
		[4, 24, 24, 13, "#2E5B46", "#3E7A58"],
		[6, 14, 20, 13, "#366B4F", "#4B8F65"],
		[9, 5, 14, 12, "#407D5A", "#5BA674"]
	]
	for t in tiers:
		fill_rect(pine, t[0] - 1, t[1] - 1, t[2] + 2, t[3] + 2, OUTLINE)
		fill_rect(pine, t[0], t[1], t[2], t[3], Color(t[4]))
		fill_rect(pine, t[0] + 2, t[1] + 1, t[2] - 4, int(t[3] * 0.45), Color(t[5]))
	fill_rect(pine, 13, 2, 6, 4, OUTLINE)
	fill_rect(pine, 14, 3, 4, 3, Color("#68B880"))
	save_img(pine, "res://Assets/Environment/Trees/pine.png")

	# Oak tree 40x48
	var oak := Image.create(40, 48, false, Image.FORMAT_RGBA8)
	oak.fill(Color(0, 0, 0, 0))
	fill_rect(oak, 15, 32, 10, 15, OUTLINE)
	fill_rect(oak, 16, 33, 8, 13, Color("#6D4936"))
	fill_rect(oak, 17, 33, 3, 13, Color("#8E6147"))
	fill_rect(oak, 4, 10, 32, 24, OUTLINE)
	fill_rect(oak, 8, 4, 24, 30, OUTLINE)
	fill_rect(oak, 6, 11, 28, 21, Color("#3E7048"))
	fill_rect(oak, 10, 6, 20, 24, Color("#4D8753"))
	fill_rect(oak, 9, 8, 16, 12, Color("#6DA865"))
	fill_rect(oak, 12, 9, 8, 5, Color("#91C97D"))
	save_img(oak, "res://Assets/Environment/Trees/oak.png")


func generate_building(roof_col: Color, roof_hi: Color, wall_col: Color, wall_shade: Color, window_col: Color, trim_col: Color, awning_col: Color, path: String) -> void:
	var img := Image.create(128, 112, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# Shadow
	fill_rect(img, 8, 96, 114, 14, Color(0.06, 0.07, 0.12, 0.34))

	# Stone foundation
	fill_rect(img, 10, 84, 108, 22, OUTLINE)
	fill_rect(img, 13, 87, 102, 16, Color("#596069"))
	fill_rect(img, 13, 98, 102, 5, Color("#40464E"))

	# Walls
	fill_rect(img, 12, 42, 104, 48, OUTLINE)
	fill_rect(img, 15, 45, 98, 42, wall_col)
	fill_rect(img, 15, 45, 98, 5, wall_shade)
	for x in [15, 44, 80, 109]:
		fill_rect(img, x, 45, 4, 42, trim_col)

	# Roof
	fill_rect(img, 4, 16, 120, 32, OUTLINE)
	fill_rect(img, 8, 8, 112, 14, OUTLINE)
	fill_rect(img, 7, 19, 114, 26, roof_col)
	fill_rect(img, 11, 11, 106, 12, roof_hi)
	for r in range(4):
		fill_rect(img, 7, 22 + r * 6, 114, 1, Color(roof_col.r * 0.72, roof_col.g * 0.72, roof_col.b * 0.72, 1.0))

	# Chimney
	fill_rect(img, 88, 2, 14, 18, OUTLINE)
	fill_rect(img, 90, 4, 10, 14, Color("#6E584B"))
	fill_rect(img, 87, 2, 16, 4, OUTLINE)
	fill_rect(img, 89, 3, 12, 2, Color("#8F7363"))

	# Windows left & right
	for wx in [22, 86]:
		fill_rect(img, wx, 56, 20, 20, OUTLINE)
		fill_rect(img, wx + 2, 58, 16, 16, trim_col)
		fill_rect(img, wx + 4, 60, 12, 12, window_col)
		fill_rect(img, wx + 9, 58, 2, 16, OUTLINE)
		fill_rect(img, wx + 2, 65, 16, 2, OUTLINE)
		fill_rect(img, wx - 2, 76, 24, 4, OUTLINE)
		fill_rect(img, wx - 1, 77, 22, 2, trim_col)

	# Door centered at x=64, bottom at y=104
	fill_rect(img, 51, 62, 26, 42, OUTLINE)
	fill_rect(img, 54, 65, 20, 36, Color("#7D4E32"))
	fill_rect(img, 56, 67, 7, 32, Color("#99623F"))
	fill_rect(img, 65, 67, 7, 32, Color("#99623F"))
	fill_rect(img, 68, 83, 3, 3, Color("#FFD881"))

	# Awning over door
	fill_rect(img, 46, 54, 36, 10, OUTLINE)
	for i in range(6):
		var col := awning_col if i % 2 == 0 else Color("#EDE0C4")
		fill_rect(img, 48 + i * 5 + 1, 56, 5, 6, col)

	save_img(img, path)


func generate_buildings() -> void:
	# Kai's House — cozy warm terracotta roof, cream-wood siding
	generate_building(
		Color("#A34E3C"), Color("#C96B51"),
		Color("#C99E72"), Color("#9E7752"),
		Color("#FFE08A"), Color("#634232"),
		Color("#A34E3C"),
		"res://Assets/Environment/Buildings/player_house.png"
	)

	# Mira's Workshop — slate-blue industrial roof, warm brick walls, copper trim
	generate_building(
		Color("#466479"), Color("#688A9E"),
		Color("#9B644A"), Color("#704431"),
		Color("#FFD175"), Color("#4A3A36"),
		Color("#C97942"),
		"res://Assets/Environment/Buildings/workshop.png"
	)

	# Abandoned Research House — muted steel roof, weathered grey-blue walls, turquoise clue window
	generate_building(
		Color("#3B485C"), Color("#56687F"),
		Color("#6B7785"), Color("#4B5563"),
		Color("#65E8D6"), Color("#323847"),
		Color("#4B6D7A"),
		"res://Assets/Environment/Buildings/research_house.png"
	)

	# Otis's General Store — forest-green roof, cozy warm timber, green-cream awning
	generate_building(
		Color("#3F7054"), Color("#5B9470"),
		Color("#D4AE7D"), Color("#A6835B"),
		Color("#FFDC82"), Color("#5E4332"),
		Color("#4C825F"),
		"res://Assets/Environment/Buildings/general_store.png"
	)


func generate_bridge() -> void:
	var img := Image.create(96, 80, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	fill_rect(img, 0, 0, 96, 80, OUTLINE)
	fill_rect(img, 4, 2, 88, 76, Color("#966540"))
	for i in range(10):
		var py := 4 + i * 7
		var col := Color("#B57E50") if i % 2 == 0 else Color("#A36F45")
		fill_rect(img, 8, py, 80, 6, col)
		fill_rect(img, 8, py, 80, 1, Color("#CFA06E"))
	# Side railings
	for rx in [2, 88]:
		fill_rect(img, rx, 0, 6, 80, OUTLINE)
		fill_rect(img, rx + 1, 2, 4, 76, Color("#734B30"))
		for post_y in [4, 24, 44, 64]:
			fill_rect(img, rx - 1, post_y, 8, 8, OUTLINE)
			fill_rect(img, rx, post_y + 1, 6, 6, Color("#B57E50"))
	save_img(img, "res://Assets/Environment/Props/bridge.png")


func generate_character(idle: bool, dir: String = "down", frame: int = 0) -> Image:
	var img := Image.create(24, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var bob := 0
	var step := 0
	if idle:
		bob = 1 if frame == 1 else 0
	else:
		bob = 1 if frame % 2 == 1 else 0
		step = -1 if frame == 0 else (1 if frame == 2 else 0)

	# Shadow
	fill_rect(img, 6, 28, 12, 3, Color(0.06, 0.07, 0.12, 0.34))

	# Boots & legs
	fill_rect(img, 7, 22, 4, 7, OUTLINE)
	fill_rect(img, 13, 22, 4, 7, OUTLINE)
	fill_rect(img, 8, 22, 2, 5, Color("#3B475E"))
	fill_rect(img, 14, 22, 2, 5, Color("#3B475E"))
	fill_rect(img, 6, 26 + step, 5, 4, OUTLINE)
	fill_rect(img, 13, 26 - step, 5, 4, OUTLINE)
	fill_rect(img, 7, 27 + step, 3, 2, Color("#664234"))
	fill_rect(img, 14, 27 - step, 3, 2, Color("#664234"))

	# Jacket (cozy rust-copper)
	var jacket := Color("#C96B42")
	var jacket_hi := Color("#E89263")
	var jacket_sh := Color("#8F472B")
	fill_rect(img, 5, 13 - bob, 14, 11, OUTLINE)
	fill_rect(img, 6, 14 - bob, 12, 9, jacket)
	fill_rect(img, 6, 20 - bob, 12, 3, jacket_sh)
	fill_rect(img, 7, 15 - bob, 3, 6, jacket_hi)

	# Teal scarf
	fill_rect(img, 6, 12 - bob, 12, 3, Color("#407E8C"))
	fill_rect(img, 7, 12 - bob, 10, 1, Color("#65C4B8"))

	# Arms
	fill_rect(img, 3, 14 - bob, 3, 8, OUTLINE)
	fill_rect(img, 18, 14 - bob, 3, 8, OUTLINE)
	fill_rect(img, 4, 15 - bob, 1, 6, jacket)
	fill_rect(img, 19, 15 - bob, 1, 6, jacket_hi)

	# Head outline
	fill_rect(img, 5, 2 - bob, 14, 11, OUTLINE)
	fill_rect(img, 4, 4 - bob, 16, 7, OUTLINE)

	var hair := Color("#54382E")
	var hair_hi := Color("#7D5645")
	var skin := Color("#EBB993")

	if dir == "up":
		fill_rect(img, 6, 3 - bob, 12, 9, hair)
		fill_rect(img, 7, 3 - bob, 8, 3, hair_hi)
	else:
		fill_rect(img, 6, 3 - bob, 12, 9, skin)
		fill_rect(img, 5, 3 - bob, 14, 4, hair)
		fill_rect(img, 7, 2 - bob, 10, 2, hair)
		fill_rect(img, 7, 3 - bob, 6, 1, hair_hi)
		fill_rect(img, 5, 5 - bob, 2, 4, hair)
		fill_rect(img, 17, 5 - bob, 2, 4, hair)

		if dir == "left":
			fill_rect(img, 8, 7 - bob, 2, 3, OUTLINE)
			fill_rect(img, 8, 7 - bob, 1, 1, Color.WHITE)
		elif dir == "right":
			fill_rect(img, 14, 7 - bob, 2, 3, OUTLINE)
			fill_rect(img, 14, 7 - bob, 1, 1, Color.WHITE)
		else:
			fill_rect(img, 8, 7 - bob, 2, 3, OUTLINE)
			fill_rect(img, 14, 7 - bob, 2, 3, OUTLINE)
			fill_rect(img, 8, 7 - bob, 1, 1, Color.WHITE)
			fill_rect(img, 14, 7 - bob, 1, 1, Color.WHITE)

	return img


func generate_kai_frames() -> void:
	for dir in ["down", "up", "left", "right"]:
		for f in range(2):
			var img := generate_character(true, dir, f)
			save_img(img, "res://Assets/Characters/Kai/kai_idle_%s_%d.png" % [dir, f])
		for f in range(4):
			var img := generate_character(false, dir, f)
			save_img(img, "res://Assets/Characters/Kai/kai_walk_%s_%d.png" % [dir, f])

