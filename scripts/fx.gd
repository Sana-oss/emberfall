class_name FxParticle
extends Node2D
## One tiny self-drawing particle. The game spawns these in bursts for dust,
## sparkles and confetti; each frees itself when its life runs out.

enum Kind { SQUARE, DUST, SPARK }

var kind: Kind = Kind.SQUARE
var velocity: Vector2 = Vector2.ZERO
var gravity: float = 0.0
var drag: float = 0.0
var spin: float = 0.0
var life: float = 0.5
var max_life: float = 0.5
var color: Color = Color.WHITE
var size: float = 2.0
var tex: Texture2D = null


func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	velocity.y += gravity * delta
	if drag > 0.0:
		velocity = velocity.move_toward(Vector2.ZERO, drag * delta)
	position += velocity * delta
	rotation += spin * delta
	queue_redraw()


func _draw() -> void:
	var a := clampf(life / max_life, 0.0, 1.0)
	match kind:
		Kind.DUST:
			if tex != null:
				var h := 2.0 * size
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				draw_texture_rect(tex, Rect2(-h, -h, h * 2.0, h * 2.0), false, Color(1, 1, 1, a))
		Kind.SPARK:
			if tex != null:
				var h2 := 3.5 * size
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				draw_texture_rect(tex, Rect2(-h2, -h2, h2 * 2.0, h2 * 2.0), false, Color(color.r, color.g, color.b, a * color.a))
		_:
			var hs := size * 0.5
			draw_rect(Rect2(-hs, -hs, size, size), Color(color.r, color.g, color.b, a * color.a))
