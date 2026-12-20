extends TileMapLayer

var elapsed := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	elapsed += delta
	update_water()


func update_water() -> void:
	var wave := 0.95 + 0.05 * sin(elapsed * 2.2)
	modulate = Color(wave, minf(1.0, wave + 0.02), 1.0, 1.0)
	queue_redraw()


func _draw() -> void:
	# Subtle drifting river shimmer streaks across the river band (y = 896..960)
	for i in range(36):
		var sx := fmod(i * 47.0 + elapsed * 18.0 + (i % 3) * 11.0, 1580.0)
		var sy := 904.0 + float((i * 17) % 48)
		var w := 10.0 + float(i % 4) * 4.0
		draw_rect(
			Rect2(sx, sy, w, 1.0),
			Color(0.75, 0.93, 0.98, 0.35 + 0.2 * sin(elapsed * 3.0 + i))
		)

