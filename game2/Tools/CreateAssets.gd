extends SceneTree


func _initialize() -> void:
	call_deferred("build")


func build() -> void:
	var generator_script = load("res://Tools/BuildAssetGenerator.gd")
	if generator_script == null or not generator_script.can_instantiate():
		push_error("Asset generator failed to compile.")
		quit(1)
		return

	var generator = generator_script.new()
	generator._run()

	if not FileAccess.file_exists("res://Assets/Tilesets/grass.png"):
		push_error("PNG generation failed.")
		quit(1)
		return

	print("PNG ASSETS GENERATED")
	quit(0)

