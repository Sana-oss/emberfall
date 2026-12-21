extends CanvasModulate

signal time_changed(hour: int, minute: int)
signal day_started(day: int)

@export var starting_hour := 8.0
@export var real_seconds_per_day := 480.0

var current_day := 1
var current_hour := 8.0
var last_minute := -1


func _ready() -> void:
	current_hour = starting_hour
	update_lighting()


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var hours_per_second := 24.0 / maxf(real_seconds_per_day, 10.0)
	current_hour += hours_per_second * delta

	if current_hour >= 24.0:
		current_hour -= 24.0
		current_day += 1
		day_started.emit(current_day)

	var h := int(floorf(current_hour))
	var m := int(floorf((current_hour - float(h)) * 60.0))
	if m != last_minute:
		last_minute = m
		time_changed.emit(h, m)

	update_lighting()


func is_night() -> bool:
	return current_hour >= 19.0 or current_hour < 6.0


func get_time_string() -> String:
	var h := int(floorf(current_hour))
	var m := int(floorf((current_hour - float(h)) * 60.0))
	var suffix := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%02d:%02d %s" % [h12, m, suffix]


func update_lighting() -> void:
	var dawn := Color(0.95, 0.78, 0.68, 1.0)
	var day := Color(1.0, 0.98, 0.94, 1.0)
	var sunset := Color(0.96, 0.69, 0.56, 1.0)
	var night := Color(0.45, 0.50, 0.72, 1.0)

	if current_hour >= 5.0 and current_hour < 8.0:
		var t := (current_hour - 5.0) / 3.0
		color = dawn.lerp(day, t)
	elif current_hour >= 8.0 and current_hour < 17.0:
		color = day
	elif current_hour >= 17.0 and current_hour < 20.0:
		var t := (current_hour - 17.0) / 3.0
		if t < 0.5:
			color = day.lerp(sunset, t * 2.0)
		else:
			color = sunset.lerp(night, (t - 0.5) * 2.0)
	elif current_hour >= 20.0 or current_hour < 4.0:
		color = night
	else:
		var t := (current_hour - 4.0)
		color = night.lerp(dawn, clampf(t, 0.0, 1.0))

