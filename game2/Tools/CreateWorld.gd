extends SceneTree


func _initialize() -> void:
	call_deferred("build")


func build() -> void:
	for path in [
		"res://Tools/BuildAnimationGenerator.gd",
		"res://Tools/BuildWorldGenerator.gd"
	]:
		var generator_script = load(path)
		if generator_script == null or not generator_script.can_instantiate():
			push_error("Generator error: " + path)
			quit(1)
			return
		var generator = generator_script.new()
		generator._run()

	if not FileAccess.file_exists("res://Scenes/World/Mossbrook.tscn"):
		push_error("World generation failed.")
		quit(1)
		return

	if not FileAccess.file_exists("res://Resources/KaiAnimations.tres"):
		push_error("Animation generation failed.")
		quit(1)
		return

	print("WORLD AND ANIMATIONS GENERATED")
	quit(0)

