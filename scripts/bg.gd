class_name ParallaxBackdrop
extends Control
## Hand-drawn parallax sky: static gradient, pale sun, drifting clouds, two
## tiled hill layers that scroll slower than the camera.

const W := 480.0
const H := 270.0

@export var sky: Texture2D
@export var hills_far: Texture2D
@export var hills_near: Texture2D
@export var cloud_a: Texture2D
@export var cloud_b: Texture2D

var _t: float = 0.0
var _cam_x: float = 240.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		_cam_x = cam.get_screen_center_position().x
	queue_redraw()


func _draw() -> void:
	if sky != null:
		draw_texture_rect(sky, Rect2(0, 0, W, H), false)
	# pale afternoon sun
	draw_circle(Vector2(394, 78), 32.0, Color(1.0, 0.93, 0.72, 0.10))
	draw_circle(Vector2(394, 78), 21.0, Color(1.0, 0.95, 0.8, 0.78))
	draw_circle(Vector2(392, 76), 15.0, Color(1.0, 0.98, 0.9, 0.95))

	# clouds drift slowly to the right while also lagging behind the camera
	_cloud(cloud_a, 36.0, 26.0, 0.04, 0.0)
	_cloud(cloud_b, 210.0, 48.0, 0.06, 1.0)
	_cloud(cloud_a, 396.0, 18.0, 0.035, 2.0)
	_cloud(cloud_b, 88.0, 64.0, 0.075, 3.0)

	_layer(hills_far, 0.12)
	_layer(hills_near, 0.28)


func _cloud(tex: Texture2D, base_x: float, y: float, factor: float, phase: float) -> void:
	if tex == null:
		return
	var w := float(tex.get_width())
	var span := W + w * 2.0
	var x := fposmod(base_x + _t * (3.0 + phase) - _cam_x * factor, span) - w
	draw_texture(tex, Vector2(roundf(x), roundf(y)), Color(1, 1, 1, 0.93))


func _layer(tex: Texture2D, factor: float) -> void:
	if tex == null:
		return
	var w := float(tex.get_width())
	var h := float(tex.get_height())
	var off := fposmod(-_cam_x * factor, w)
	var y := roundf(H - h)
	var x := off - w
	while x < W:
		draw_texture(tex, Vector2(roundf(x), y))
		x += w
