extends RefCounted


func _run() -> void:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	for dir in ["down", "up", "left", "right"]:
		var idle_name: String = "idle_" + str(dir)
		frames.add_animation(idle_name)
		frames.set_animation_speed(idle_name, 3.0)
		frames.set_animation_loop(idle_name, true)
		for f in range(2):
			var tex := load("res://Assets/Characters/Kai/kai_idle_%s_%d.png" % [dir, f])
			if tex != null:
				frames.add_frame(idle_name, tex)

		var walk_name: String = "walk_" + str(dir)
		frames.add_animation(walk_name)
		frames.set_animation_speed(walk_name, 8.0)
		frames.set_animation_loop(walk_name, true)
		for f in range(4):
			var tex := load("res://Assets/Characters/Kai/kai_walk_%s_%d.png" % [dir, f])
			if tex != null:
				frames.add_frame(walk_name, tex)

	var err := ResourceSaver.save(frames, "res://Resources/KaiAnimations.tres")
	if err != OK:
		push_error("Failed saving KaiAnimations.tres")
