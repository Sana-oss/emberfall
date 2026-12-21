extends Node2D
class_name CompanionSystem

signal character_changed(character_name: String)
signal companion_unlocked
signal resources_changed
signal companion_message(message: String)

const LUMA_VISUAL = preload(
	"res://Scripts/Companions/LumaVisual.gd"
)

const ENERGY_PULSE = preload(
	"res://Scripts/Combat/EnergyPulse.gd"
)

const AudioFX = preload(
	"res://Scripts/Systems/AudioManager.gd"
)

const LumaDB = preload(
	"res://Scripts/Combat/LumaModuleDatabase.gd"
)

enum Character {
	KAI,
	LUMA
}

@export var player: CharacterBody2D
@export var objects: Node2D
@export var combat_manager: Node

@export var maximum_energy := 100.0
@export var maximum_stamina := 100.0

@export var energy_regeneration := 11.0
@export var stamina_regeneration := 24.0

@export var pulse_cost := 12.0
@export var shield_cost_per_second := 24.0
@export var dodge_cost := 22.0

var active_character := Character.KAI

var luma_unlocked := false

var energy := 100.0
var stamina := 100.0

var shield_active := false
var shield_cooldown := 0.0

var switch_cooldown := 0.0
var energy_delay := 0.0
var stamina_delay := 0.0

var owned_modules: Array[String] = ["pulse"]
var equipped_module := "pulse"
var last_pulse_cooldown := 0.30

var follower: Node2D

var kai_sprite: AnimatedSprite2D
var kai_follower_sprite: AnimatedSprite2D

var luma_player_visual
var luma_follower_visual

var path_history: Array[Vector2] = []

var previous_position := Vector2.ZERO
var follower_direction := Vector2.DOWN


func _ready() -> void:
	if player == null or objects == null:
		push_error(
			"CompanionSystem requires player and objects."
		)
		set_physics_process(false)
		set_process_unhandled_input(false)
		return

	kai_sprite = player.get_node_or_null(
		"AnimatedSprite2D"
	)

	create_visuals()

	previous_position = player.global_position

	player.set_meta("companion_system", self)
	player.set_meta("playing_luma", false)
	player.set_meta("energy_shield", false)

	update_visuals()


func create_visuals() -> void:
	follower = Node2D.new()
	follower.name = "CompanionFollower"

	objects.add_child(follower)

	follower.global_position = (
		player.global_position + Vector2(-22, 8)
	)

	luma_player_visual = LUMA_VISUAL.new()
	luma_player_visual.name = "LumaPlayerVisual"

	player.add_child(luma_player_visual)

	luma_follower_visual = LUMA_VISUAL.new()
	luma_follower_visual.name = "LumaFollowerVisual"

	follower.add_child(luma_follower_visual)

	kai_follower_sprite = AnimatedSprite2D.new()
	kai_follower_sprite.name = "KaiFollowerVisual"

	follower.add_child(kai_follower_sprite)

	if kai_sprite != null:
		kai_follower_sprite.sprite_frames = (
			kai_sprite.sprite_frames
		)

		kai_follower_sprite.position = (
			kai_sprite.position
		)

		kai_follower_sprite.texture_filter = (
			CanvasItem.TEXTURE_FILTER_NEAREST
		)


func unlock_luma() -> void:
	if luma_unlocked:
		return

	luma_unlocked = true

	energy = maximum_energy
	stamina = maximum_stamina

	reset_follower()

	update_visuals()

	companion_unlocked.emit()

	AudioFX.sfx(get_tree(), "item_gain")

	companion_message.emit(
		"Luma joined your party! Press TAB to switch."
	)


func reset_follower() -> void:
	path_history.clear()

	previous_position = player.global_position

	if is_instance_valid(follower):
		follower.global_position = player.global_position


func _unhandled_input(event: InputEvent) -> void:
	if not luma_unlocked:
		return

	if get_tree().paused:
		return

	if player.get("is_dead") == true or bool(player.get_meta("on_title_screen", false)):
		return

	if event is InputEventKey:
		if not event.pressed or event.echo:
			return

		if event.keycode == KEY_TAB:
			switch_character()

			get_viewport().set_input_as_handled()
			return

		if event.keycode == KEY_X:
			if bool(player.get_meta("inventory_open", false)) or bool(player.get("input_locked")):
				return
			# While playing as Luma, X swaps Energy Pulse modules.
			# While playing as Kai, CombatManager handles X for weapons.
			if is_luma() and cycle_module():
				get_viewport().set_input_as_handled()


func switch_character() -> void:
	if switch_cooldown > 0.0:
		return

	if float(player.get("dodge_timer")) > 0.0:
		return

	if float(player.get("attack_timer")) > 0.0:
		return

	set_shield(false)

	if active_character == Character.KAI:
		active_character = Character.LUMA
	else:
		active_character = Character.KAI

	switch_cooldown = 0.35

	player.set_meta(
		"playing_luma",
		active_character == Character.LUMA
	)

	update_visuals()

	AudioFX.sfx(get_tree(), "switch")

	create_switch_effect()

	character_changed.emit(get_character_name())


func get_character_name() -> String:
	if active_character == Character.LUMA:
		return "Luma"

	return "Kai"


func is_luma() -> bool:
	return active_character == Character.LUMA


# =====================================
# LUMA MODULES
# =====================================

func has_module(id: String) -> bool:
	return owned_modules.has(id)


func get_owned_modules() -> Array[String]:
	return owned_modules.duplicate()


func get_module_data(id: String = "") -> Dictionary:
	return LumaDB.get_module(id if id != "" else equipped_module)


func get_module_name() -> String:
	return LumaDB.display_name(equipped_module)


func get_module_summary() -> String:
	return LumaDB.summary(equipped_module)


func equip_module(id: String) -> bool:
	if not owned_modules.has(id):
		return false
	equipped_module = id
	resources_changed.emit()
	return true


## Adds a module to Luma's collection. Returns true when it was newly unlocked.
func unlock_module(id: String, equip: bool = true) -> bool:
	if not LumaDB.has_module(id):
		return false
	var is_new := not owned_modules.has(id)
	if is_new:
		owned_modules.append(id)
	if equip or equipped_module == "":
		equip_module(id)
	return is_new


## Swaps to the next owned module (X while playing as Luma).
func cycle_module() -> bool:
	if owned_modules.size() <= 1:
		return false
	var idx := owned_modules.find(equipped_module)
	if idx < 0:
		idx = 0
	var next_id := owned_modules[(idx + 1) % owned_modules.size()]
	if next_id == equipped_module:
		return false
	equip_module(next_id)
	AudioFX.sfx(get_tree(), "switch")
	if combat_manager != null and is_instance_valid(player):
		combat_manager.call(
			"show_floating_text",
			player.global_position + Vector2(0, -40),
			"Equipped: %s" % LumaDB.display_name(next_id),
			Color("#65E8D6")
		)
	return true


func update_visuals() -> void:
	if kai_sprite != null:
		kai_sprite.visible = not is_luma()

	luma_player_visual.visible = is_luma()

	follower.visible = luma_unlocked

	kai_follower_sprite.visible = (
		luma_unlocked and is_luma()
	)

	luma_follower_visual.visible = (
		luma_unlocked and not is_luma()
	)

	player.set_meta("playing_luma", is_luma())

	player.queue_redraw()


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return

	switch_cooldown = maxf(
		0.0,
		switch_cooldown - delta
	)

	shield_cooldown = maxf(
		0.0,
		shield_cooldown - delta
	)

	energy_delay = maxf(
		0.0,
		energy_delay - delta
	)

	stamina_delay = maxf(
		0.0,
		stamina_delay - delta
	)

	if player.get("is_dead") == true:
		set_shield(false)
		follower.visible = false
		return

	follower.visible = luma_unlocked

	var old_energy := energy
	var old_stamina := stamina

	update_resources(delta)

	if luma_unlocked:
		update_follower(delta)

	update_character_animation()

	if energy != old_energy or stamina != old_stamina:
		resources_changed.emit()


func update_resources(delta: float) -> void:
	var wants_shield := (
		is_luma()
		and not bool(player.get_meta("on_title_screen", false))
		and Input.is_physical_key_pressed(KEY_Q)
		and shield_cooldown <= 0.0
	)

	if wants_shield and energy > 0.0:
		set_shield(true)

		energy = maxf(
			0.0,
			energy - shield_cost_per_second * delta
		)

		energy_delay = 1.5

		if energy <= 0.0:
			set_shield(false)
			shield_cooldown = 2.0
	else:
		set_shield(false)

	if not shield_active and energy_delay <= 0.0:
		energy = minf(
			maximum_energy,
			energy + energy_regeneration * delta
		)

	if stamina_delay <= 0.0:
		stamina = minf(
			maximum_stamina,
			stamina + stamina_regeneration * delta
		)


func set_shield(enabled: bool) -> void:
	if enabled and not shield_active:
		AudioFX.sfx(get_tree(), "shield")

	shield_active = enabled

	player.set_meta(
		"energy_shield",
		enabled
	)

	if is_instance_valid(luma_player_visual):
		luma_player_visual.shield_active = enabled


func try_dodge() -> bool:
	if is_luma():
		return false

	if stamina < dodge_cost:
		return false

	stamina -= dodge_cost
	stamina_delay = 0.8

	resources_changed.emit()

	return true


func try_energy_pulse(direction: Vector2) -> bool:
	if not is_luma():
		return false

	var data := LumaDB.get_module(equipped_module)
	var cost := float(data.get("cost", pulse_cost))

	if energy < cost:
		return false

	if shield_active:
		return false

	if direction.length_squared() < 0.01:
		direction = Vector2.DOWN
	direction = direction.normalized()

	energy -= cost
	energy_delay = 1.2
	last_pulse_cooldown = float(data.get("cooldown", 0.30))

	AudioFX.sfx(
		get_tree(),
		str(data.get("sfx", "energy_pulse")),
		float(data.get("swing_pitch", 1.0)),
		0.06
	)

	var attack_damage := int(data.get("damage", 2))

	if combat_manager != null:
		var current_level := int(
			combat_manager.get("level")
		)

		attack_damage += floori(
			float(current_level - 1) / 2.0
		)

	var count := maxi(1, int(data.get("projectiles", 1)))
	var spread := float(data.get("spread", 0.0))
	var start_position: Vector2 = player.global_position + Vector2(0, -5)
	var options := {
		"speed": float(data.get("speed", 250.0)),
		"maximum_distance": float(data.get("range", 190.0)),
		"pierce": bool(data.get("pierce", false)),
		"radius": float(data.get("radius", 5.0)),
		"color": data.get("color", Color("#65E8D6")),
		"secondary": data.get("secondary", Color("#D6FFF9")),
	}

	for i in range(count):
		var angle := 0.0
		if count > 1:
			angle = lerpf(-spread, spread, float(i) / float(count - 1))
		var dir := direction.rotated(angle)
		var pulse = ENERGY_PULSE.new()
		pulse.name = "LumaPulse"
		objects.add_child(pulse)
		pulse.configure(
			start_position,
			dir,
			attack_damage,
			player,
			options
		)

	luma_player_visual.play_cast()

	resources_changed.emit()

	return true


func update_character_animation() -> void:
	var facing: Vector2 = player.get(
		"facing_direction"
	)

	luma_player_visual.facing = facing

	luma_player_visual.walking = (
		player.velocity.length() > 5.0
	)


func update_follower(delta: float) -> void:
	var current_position := player.global_position

	if current_position.distance_to(previous_position) > 90.0:
		reset_follower()
		return

	if current_position.distance_to(previous_position) >= 3.0:
		path_history.push_front(current_position)
		previous_position = current_position

	while path_history.size() > 40:
		path_history.pop_back()

	var target := current_position

	if path_history.size() > 8:
		target = path_history[8]
	elif not path_history.is_empty():
		target = path_history.back()

	var distance := follower.global_position.distance_to(
		target
	)

	var moving := false

	if distance > 1.5:
		moving = true

		follower_direction = (
			follower.global_position.direction_to(target)
		)

		var follow_speed := 145.0

		if distance > 52.0:
			follow_speed = 210.0

		follower.global_position = (
			follower.global_position.move_toward(
				target,
				follow_speed * delta
			)
		)

	luma_follower_visual.facing = follower_direction
	luma_follower_visual.walking = moving

	update_kai_follower(moving)


func update_kai_follower(moving: bool) -> void:
	if not is_luma():
		return

	if kai_follower_sprite.sprite_frames == null:
		return

	var direction_name := "down"

	if absf(follower_direction.x) > absf(follower_direction.y):
		if follower_direction.x > 0.0:
			direction_name = "right"
		else:
			direction_name = "left"
	elif follower_direction.y < 0.0:
		direction_name = "up"

	var prefix := "idle_"

	if moving:
		prefix = "walk_"

	var animation_name := StringName(
		prefix + direction_name
	)

	if kai_follower_sprite.sprite_frames.has_animation(
		animation_name
	):
		kai_follower_sprite.play(animation_name)


func create_switch_effect() -> void:
	if combat_manager == null:
		return

	if combat_manager.has_method("create_particles"):
		var color := Color("#D87945")

		if is_luma():
			color = Color("#65E8D6")

		combat_manager.call(
			"create_particles",
			player.global_position - Vector2(0, 12),
			color,
			16
		)


func get_save_data() -> Dictionary:
	return {
		"unlocked": luma_unlocked,
		"active_character": active_character,
		"energy": energy,
		"stamina": stamina,
		"owned_modules": owned_modules.duplicate(),
		"equipped_module": equipped_module
	}


func restore_save_data(data: Dictionary) -> void:
	luma_unlocked = bool(
		data.get("unlocked", false)
	)

	active_character = clampi(
		int(data.get("active_character", Character.KAI)),
		Character.KAI,
		Character.LUMA
	)

	owned_modules.clear()
	var saved_modules = data.get("owned_modules", [])
	if saved_modules is Array:
		for id in saved_modules:
			var sid := str(id)
			if LumaDB.has_module(sid) and not owned_modules.has(sid):
				owned_modules.append(sid)
	if owned_modules.is_empty():
		owned_modules.append("pulse")
	var saved_equipped := str(data.get("equipped_module", "pulse"))
	if not owned_modules.has(saved_equipped):
		saved_equipped = owned_modules[0]
	equipped_module = saved_equipped

	if not luma_unlocked:
		active_character = Character.KAI

	energy = clampf(
		float(data.get("energy", maximum_energy)),
		0.0,
		maximum_energy
	)

	stamina = clampf(
		float(data.get("stamina", maximum_stamina)),
		0.0,
		maximum_stamina
	)

	set_shield(false)
	reset_follower()
	update_visuals()

	resources_changed.emit()

