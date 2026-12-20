extends Node2D

signal enemy_defeated(enemy_type: int)
signal coins_changed(amount: int)
signal inventory_changed(inventory: Dictionary)
signal stats_changed
signal boss_defeated

const SLIME_SCRIPT = preload("res://Scripts/Enemies/Slime.gd")
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")

@export var player: CharacterBody2D
@export var objects: Node2D
@export var weapon_name := "Rusty Wrench"
@export var weapon_damage := 2
@export var respawn_position := Vector2(800, 608)
@export var enemy_respawn_time := 22.0

var coins := 20
var level := 1
var experience := 0
var experience_required := 100

var inventory := {
	"Healing Potion": 3,
	"Slime Gel": 0,
	"Toxic Gel": 0,
	"Energy Crystal": 0,
	"Metal Scrap": 0,
	"Mushroom": 1
}

var floating_texts: Array[Dictionary] = []
var font: Font
var hitstop_active := false
var _headless := false


func _ready() -> void:
	font = ThemeDB.fallback_font
	_headless = DisplayServer.get_name() == "headless"
	if is_instance_valid(player):
		player.attack_requested.connect(_on_player_attack)
	call_deferred("spawn_initial_enemies")


func _exit_tree() -> void:
	if hitstop_active:
		Engine.time_scale = 1.0
		hitstop_active = false


func _process(delta: float) -> void:
	var kept: Array[Dictionary] = []
	for entry in floating_texts:
		entry["life"] -= delta
		entry["pos"] += Vector2(0, -24.0 * delta)
		if entry["life"] > 0.0:
			kept.append(entry)
	floating_texts = kept
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if not event.pressed or event.echo:
		return
	if get_tree().paused or not is_instance_valid(player):
		return
	if bool(player.get("is_dead")) or bool(player.get_meta("on_title_screen", false)):
		return

	if event.keycode == KEY_H:
		if use_healing_potion():
			get_viewport().set_input_as_handled()


func use_healing_potion() -> bool:
	if not is_instance_valid(player):
		return false
	if int(inventory.get("Healing Potion", 0)) <= 0:
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_floating_text(player.global_position + Vector2(0, -32), "No potions", Color("#F08A7A"))
		return false
	var current_hp := int(player.get("health"))
	var max_hp := int(player.get("max_health"))
	if current_hp >= max_hp:
		AudioFX.sfx(get_tree(), "ui_cancel")
		show_floating_text(player.global_position + Vector2(0, -32), "HP full", Color("#A6D875"))
		return false
	if remove_item("Healing Potion", 1):
		AudioFX.sfx(get_tree(), "potion")
		player.call("heal", 3)
		create_particles(player.global_position + Vector2(0, -14), Color("#78E0A0"), 14)
		show_floating_text(player.global_position + Vector2(0, -32), "+3 HP", Color("#78E0A0"))
		return true
	return false


func _on_player_attack(direction: Vector2) -> void:
	if not is_instance_valid(player):
		return
	var attack_dir := direction.normalized()
	if attack_dir.length_squared() < 0.01:
		attack_dir = Vector2.DOWN
	var origin := player.global_position + Vector2(0, -8)

	# Gentle aim assist: snap toward the closest enemy inside a wide front cone.
	var aimed := attack_dir
	var best_dist := 82.0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		var ep: Vector2 = enemy.global_position
		var d := origin.distance_to(ep)
		if d < best_dist:
			var to_enemy := origin.direction_to(ep)
			if attack_dir.dot(to_enemy) > 0.3:
				best_dist = d
				aimed = to_enemy

	var hit_center := origin + aimed * 26.0
	var dmg := weapon_damage + floori(float(level - 1) / 2.0)
	var hit_any := false
	var killed_any := false

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		var ep: Vector2 = enemy.global_position
		if ep.distance_to(hit_center) <= 40.0 or ep.distance_to(player.global_position) <= 34.0:
			if enemy.has_method("take_damage"):
				var hp_before = enemy.get("health")
				enemy.call("take_damage", dmg, player.global_position)
				var hp_after = enemy.get("health") if is_instance_valid(enemy) else 0
				var killed := hp_after != null and int(hp_after) <= 0 and (hp_before == null or int(hp_before) > 0)
				if killed:
					killed_any = true
				create_particles(ep + Vector2(0, -10), Color("#FFD881"), 18 if killed else 10)
				hit_any = true

	if hit_any:
		AudioFX.sfx(get_tree(), "hit", 1.0, 0.06)
		if player.has_method("add_camera_shake"):
			player.call("add_camera_shake", 4.5 if killed_any else 2.2, 0.24 if killed_any else 0.14)
		trigger_hitstop(0.07 if killed_any else 0.035)


## Brief freeze-frame on impact so hits feel weighty.
func trigger_hitstop(duration: float) -> void:
	if _headless or hitstop_active or duration <= 0.0:
		return
	hitstop_active = true
	Engine.time_scale = 0.05
	var timer := get_tree().create_timer(duration, true, false, true)
	timer.timeout.connect(func() -> void:
		Engine.time_scale = 1.0
		hitstop_active = false
	)


func spawn_initial_enemies() -> void:
	spawn_enemy(Vector2(690, 1040), 0)
	spawn_enemy(Vector2(936, 1046), 0)
	spawn_enemy(Vector2(580, 1045), 0)
	spawn_enemy(Vector2(1050, 1030), 0)
	spawn_enemy(Vector2(500, 1060), 0)
	spawn_enemy(Vector2(1100, 1080), 0)
	spawn_enemy(Vector2(760, 1090), 0)

	spawn_enemy(Vector2(430, 1040), 1)
	spawn_enemy(Vector2(1180, 1040), 1)
	spawn_enemy(Vector2(340, 1020), 1)

	spawn_enemy(Vector2(1350, 1050), 2)
	spawn_enemy(Vector2(220, 1050), 2)

	# Doorstep slimes just south of town so combat can be tried right away.
	spawn_enemy(Vector2(748, 796), 0)
	spawn_enemy(Vector2(868, 824), 0)


func spawn_enemy(pos: Vector2, enemy_type: int) -> void:
	if not is_instance_valid(objects):
		return
	var slime := SLIME_SCRIPT.new()
	slime.player = player
	slime.slime_type = enemy_type
	slime.position = objects.to_local(pos)
	objects.add_child(slime)
	slime.defeated.connect(_on_enemy_defeated)
	slime.damage_received.connect(func(hit_pos: Vector2, amount: int) -> void:
		show_floating_text(hit_pos, str(amount), Color("#FFD881"))
	)


func _on_enemy_defeated(death_pos: Vector2, xp_reward: int, loot_type: String, enemy_type: int) -> void:
	AudioFX.sfx(get_tree(), "enemy_die", 1.0, 0.08)
	AudioFX.sfx(get_tree(), "pickup", 1.0, 0.05)
	add_experience(xp_reward)
	enemy_defeated.emit(enemy_type)
	add_coins(randi_range(1, 3), true)
	add_item(loot_type, 1, true)
	var bonus_potion := randf() < 0.2
	if bonus_potion:
		add_item("Healing Potion", 1, true)
	create_particles(death_pos + Vector2(0, -8), Color("#A5DB76") if enemy_type == 0 else (Color("#86D5ED") if enemy_type == 1 else Color("#D094F0")), 22)
	var drop_text := "+%d XP  +1 %s" % [xp_reward, loot_type]
	if bonus_potion:
		drop_text += "  +1 Potion"
	show_floating_text(death_pos + Vector2(0, -20), drop_text, Color("#E4F6F4"))

	var respawn_pos := death_pos
	var timer := get_tree().create_timer(enemy_respawn_time, false)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(self) and is_instance_valid(objects):
			spawn_enemy(respawn_pos, enemy_type)
	)


func add_experience(amount: int) -> void:
	if amount <= 0:
		return
	experience += amount
	while experience >= experience_required:
		experience -= experience_required
		level += 1
		experience_required = int(roundf(experience_required * 1.35))
		AudioFX.sfx(get_tree(), "level_up")
		if is_instance_valid(player):
			player.call("heal", int(player.get("max_health")))
			show_floating_text(player.global_position + Vector2(0, -40), "LEVEL UP! LV %d" % level, Color("#FFD881"))
	stats_changed.emit()


func add_coins(amount: int, silent := false) -> void:
	if amount <= 0:
		return
	coins += amount
	if not silent:
		AudioFX.sfx(get_tree(), "coin")
	coins_changed.emit(coins)


func spend_coins(amount: int) -> bool:
	if amount < 0 or coins < amount:
		return false
	coins -= amount
	coins_changed.emit(coins)
	return true


func add_item(item: String, amount: int, silent := false) -> void:
	if amount <= 0:
		return
	inventory[item] = int(inventory.get(item, 0)) + amount
	if not silent:
		AudioFX.sfx(get_tree(), "item_gain")
	inventory_changed.emit(inventory)


func remove_item(item: String, amount: int) -> bool:
	if amount <= 0:
		return false
	if int(inventory.get(item, 0)) < amount:
		return false
	inventory[item] -= amount
	inventory_changed.emit(inventory)
	return true


func create_particles(pos: Vector2, color: Color, amount: int = 12) -> void:
	var parent_node: Node = objects if is_instance_valid(objects) else self
	var particles := CPUParticles2D.new()
	parent_node.add_child(particles)
	particles.global_position = pos
	particles.amount = amount
	particles.lifetime = 0.3
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.spread = 180.0
	particles.gravity = Vector2.ZERO
	particles.initial_velocity_min = 24.0
	particles.initial_velocity_max = 70.0
	particles.scale_amount_min = 1.0
	particles.scale_amount_max = 2.2
	particles.color = color
	particles.finished.connect(particles.queue_free)
	particles.emitting = true


func show_floating_text(pos: Vector2, text: String, color: Color) -> void:
	floating_texts.append({
		"pos": pos,
		"text": text,
		"color": color,
		"life": 0.95
	})


func _draw() -> void:
	for entry in floating_texts:
		var alpha := clampf(float(entry["life"]) / 0.95, 0.0, 1.0)
		var col: Color = entry["color"]
		var draw_pos: Vector2 = entry["pos"]
		draw_string(font, draw_pos + Vector2(1, 1), str(entry["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 9, Color(0.08, 0.08, 0.14, alpha))
		draw_string(font, draw_pos, str(entry["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 9, Color(col.r, col.g, col.b, alpha))


func get_save_data() -> Dictionary:
	return {
		"coins": coins,
		"level": level,
		"experience": experience,
		"experience_required": experience_required,
		"weapon_name": weapon_name,
		"weapon_damage": weapon_damage,
		"inventory": inventory.duplicate(true)
	}


func restore_save_data(data: Dictionary) -> void:
	coins = int(data.get("coins", 20))
	level = maxi(1, int(data.get("level", 1)))
	experience = maxi(0, int(data.get("experience", 0)))
	experience_required = maxi(50, int(data.get("experience_required", 100)))
	weapon_name = str(data.get("weapon_name", "Rusty Wrench"))
	weapon_damage = maxi(1, int(data.get("weapon_damage", 2)))
	if weapon_name == "Rusty Wrench":
		weapon_damage = maxi(weapon_damage, 2)
	var saved_inv: Dictionary = data.get("inventory", {})
	if not saved_inv.is_empty():
		inventory = saved_inv.duplicate(true)
	coins_changed.emit(coins)
	inventory_changed.emit(inventory)
	stats_changed.emit()

