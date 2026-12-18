class_name Hud
extends Control
## Screen-space UI drawn directly in the 480x270 pixel canvas: pixel hearts,
## gem counter, toast messages, intro controls hint and the win panel.

const W := 480.0
const H := 270.0
const GEM_TEX := preload("res://assets/sprites/gem.png")
const HEART_ROWS := ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]
const INK := Color(0.06, 0.05, 0.12)

var gems: int = 0
var gems_total: int = 0
var health: int = 3
var max_health: int = 3
var toast_text: String = ""
var toast_time: float = 0.0
var win_active: bool = false
var win_t: float = 0.0
var win_gems: int = 0
var win_total: int = 0
var win_time: float = 0.0

var _toast_max: float = 1.6
var _gem_pop: float = 0.0
var _hurt_flash: float = 0.0
var _last_health: int = 3
var _clock: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_last_health = health


func setup(total_gems: int, hp: int, max_hp: int) -> void:
	gems_total = total_gems
	gems = 0
	health = hp
	max_health = max_hp
	_last_health = hp
	queue_redraw()


func set_gems(n: int, total: int) -> void:
	gems = n
	gems_total = total
	_gem_pop = 1.0


func set_health(hp: int, max_hp: int) -> void:
	if hp < _last_health:
		_hurt_flash = 1.0
	health = hp
	max_health = max_hp
	_last_health = hp


func toast(text: String, duration: float = 1.6) -> void:
	toast_text = text
	toast_time = duration
	_toast_max = duration


func show_win(collected: int, total: int, time_secs: float) -> void:
	win_active = true
	win_t = 0.0
	win_gems = collected
	win_total = total
	win_time = time_secs


func _process(delta: float) -> void:
	_clock += delta
	if toast_time > 0.0:
		toast_time = maxf(0.0, toast_time - delta)
	if _gem_pop > 0.0:
		_gem_pop = maxf(0.0, _gem_pop - delta * 4.0)
	if _hurt_flash > 0.0:
		_hurt_flash = maxf(0.0, _hurt_flash - delta * 2.5)
	if win_active:
		win_t = minf(1.0, win_t + delta * 2.4)
	queue_redraw()


# ------------------------------------------------------------------ drawing
func _draw() -> void:
	_draw_hearts()
	_draw_gem_counter()
	_draw_toast()
	_draw_intro_hint()
	_draw_win()


func _draw_hearts() -> void:
	var x0 := 7.0
	var y0 := 8.0
	var pulse := _hurt_flash
	draw_rect(Rect2(5, 5, max_health * 10 + 2, 14), Color(INK, 0.36))
	for i in max_health:
		var full := i < health
		var ox := x0 + i * 10.0
		for ry in HEART_ROWS.size():
			var row: String = HEART_ROWS[ry]
			for rx in row.length():
				if row[rx] != "1":
					continue
				var col := Color(0.24, 0.2, 0.33, 0.85)
				if full:
					col = Color(1.0, 0.34, 0.43)
					if ry == 0:
						col = Color(1.0, 0.55, 0.6)
					if rx == 1 and ry == 1:
						col = Color(1.0, 0.94, 0.9)
					if pulse > 0.0:
						col = col.lerp(Color.WHITE, pulse * 0.5)
				draw_rect(Rect2(ox + rx, y0 + ry, 1, 1), col)


func _draw_gem_counter() -> void:
	var fsize := 12
	var txt := "%d/%d" % [gems, gems_total]
	var font := ThemeDB.fallback_font
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var panel_w := tw + 30.0
	var px := W - 5.0 - panel_w
	draw_rect(Rect2(px, 5, panel_w, 15), Color(INK, 0.36))
	var icon_scale := 1.0 + 0.35 * _gem_pop
	var isize := 16.0 * icon_scale
	var center := Vector2(px + 13.0, 12.5)
	draw_texture_rect_region(
		GEM_TEX,
		Rect2(center - Vector2(isize, isize) * 0.5, Vector2(isize, isize)),
		Rect2(0, 0, 16, 16)
	)
	_text(txt, Vector2(px + 23.0, 17.0), fsize, Color(1.0, 0.96, 0.82))


func _draw_toast() -> void:
	if toast_time <= 0.0 or toast_text.is_empty():
		return
	var a := clampf(toast_time / 0.3, 0.0, 1.0)
	_text(toast_text, Vector2(W * 0.5, 62.0), 14, Color(1.0, 0.86, 0.42), a, true)


func _draw_intro_hint() -> void:
	if win_active:
		return
	var a := clampf((9.0 - _clock) / 1.0, 0.0, 1.0) * clampf(_clock / 0.6, 0.0, 1.0)
	if a <= 0.01:
		return
	_text("A/D or ARROWS  move     SPACE  jump     R  restart", Vector2(W * 0.5, 259.0), 10, Color(0.95, 0.97, 1.0), a * 0.92, true)


func _draw_win() -> void:
	if not win_active:
		return
	var e := 1.0 - (1.0 - win_t) * (1.0 - win_t)
	draw_rect(Rect2(0, 0, W, H), Color(0.07, 0.05, 0.16, 0.68 * e))
	var pw := 252.0
	var ph := 140.0
	var px := (W - pw) * 0.5
	var py := 62.0 + (1.0 - e) * 14.0
	var panel := Color(0.11, 0.1, 0.22, 0.94 * e)
	draw_rect(Rect2(px, py, pw, ph), panel)
	var gold := Color(0.98, 0.76, 0.3, e)
	draw_rect(Rect2(px, py, pw, 2), gold)
	draw_rect(Rect2(px, py + ph - 2, pw, 2), gold)
	draw_rect(Rect2(px, py, 2, ph), gold)
	draw_rect(Rect2(px + pw - 2, py, 2, ph), gold)
	draw_rect(Rect2(px + 6, py + 6, pw - 12, 1), Color(0.98, 0.76, 0.3, 0.28 * e))

	_text("LEVEL CLEAR!", Vector2(W * 0.5, py + 36), 24, Color(1.0, 0.86, 0.42), e, true)
	_text("GEMS   %d / %d" % [win_gems, win_total], Vector2(W * 0.5, py + 68), 13, Color(1.0, 0.97, 0.88), e, true)
	_text("TIME   %s" % _fmt_time(win_time), Vector2(W * 0.5, py + 88), 13, Color(1.0, 0.97, 0.88), e, true)
	if win_total > 0 and win_gems >= win_total:
		var shine := 0.72 + 0.28 * sin(_clock * 6.0)
		_text("ALL GEMS COLLECTED!", Vector2(W * 0.5, py + 110), 11, Color(0.6, 0.95, 0.65), e * shine, true)
	var blink := 0.55 + 0.45 * sin(_clock * 4.0)
	_text("Press R to play again", Vector2(W * 0.5, py + 129), 11, Color(0.86, 0.9, 1.0), e * blink, true)


# ------------------------------------------------------------------ helpers
func _text(text: String, pos: Vector2, fsize: int, col: Color, alpha: float = 1.0, centered: bool = false) -> void:
	var font := ThemeDB.fallback_font
	var p := pos
	if centered:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		p.x -= w * 0.5
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 4, Color(INK, 0.88 * alpha))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(col.r, col.g, col.b, col.a * alpha))


func _fmt_time(t: float) -> String:
	var mins := int(t) / 60
	var secs := fmod(t, 60.0)
	return "%d:%04.1f" % [mins, secs]
