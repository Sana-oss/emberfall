extends Node2D

signal quest_updated(summary: String)
signal dialogue_changed(speaker: String, text: String)

const VILLAGER_SCRIPT = preload("res://Scripts/NPC/Villager.gd")
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")

@export var player: CharacterBody2D
@export var objects: Node2D
@export var combat_manager: Node2D

@export var mira_position := Vector2(1184, 454)
@export var otis_position := Vector2(1184, 772)
@export var bruno_position := Vector2(808, 380)

var mira_quest_state := 0 # 0=not started, 1=need 3 slime gel, 2=copper wrench obtained, 3=steel wrench obtained
var bruno_rewarded := false

var dialogue_speaker := ""
var dialogue_text := ""
var dialogue_timer := 0.0
var journal_open := false

var ui_layer: CanvasLayer
var ui: Control
var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font
	quest_updated.connect(func(_summary: String) -> void:
		AudioFX.sfx(get_tree(), "quest_update")
	)
	spawn_villagers()
	create_ui()


func spawn_villagers() -> void:
	if not is_instance_valid(objects):
		return
	var specs := [
		["mira", "Mira", "Mechanic", mira_position],
		["otis", "Otis", "Shopkeeper", otis_position],
		["bruno", "Bruno", "Station Chief", bruno_position]
	]
	for spec in specs:
		var npc := VILLAGER_SCRIPT.new()
		npc.name = "Villager_" + str(spec[0]).capitalize()
		npc.npc_id = str(spec[0])
		npc.display_name = str(spec[1])
		npc.role = str(spec[2])
		npc.player = player
		npc.position = objects.to_local(spec[3])
		objects.add_child(npc)


func create_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "VillageUI"
	ui_layer.layer = 32
	add_child(ui_layer)

	ui = Control.new()
	ui.name = "VillageOverlay"
	ui_layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.draw.connect(_draw_ui)


func _process(delta: float) -> void:
	if dialogue_timer > 0.0:
		dialogue_timer = maxf(0.0, dialogue_timer - delta)
	if ui != null:
		ui.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if not event.pressed or event.echo:
		return
	if get_tree().paused or not is_instance_valid(player):
		return
	if bool(player.get_meta("on_title_screen", false)):
		return

	if event.keycode == KEY_J:
		journal_open = not journal_open
		AudioFX.sfx(get_tree(), "journal_open" if journal_open else "ui_close")
		get_viewport().set_input_as_handled()
		return

	if event.keycode == KEY_ESCAPE and journal_open:
		journal_open = false
		AudioFX.sfx(get_tree(), "ui_close")
		get_viewport().set_input_as_handled()
		return

	if event.keycode != KEY_E:
		return
	if bool(player.get("is_dead")):
		return
	if bool(player.get_meta("inside_building", false)) or bool(player.get_meta("inside_lab", false)) or bool(player.get_meta("inside_city", false)):
		return

	var closest := ""
	var best_dist := 44.0
	var targets := {
		"mira": mira_position,
		"otis": otis_position,
		"bruno": bruno_position
	}
	for id in targets:
		var d := player.global_position.distance_to(targets[id])
		if d < best_dist:
			best_dist = d
			closest = str(id)

	if closest.is_empty():
		return

	get_viewport().set_input_as_handled()
	match closest:
		"mira":
			talk_to_mira()
		"otis":
			talk_to_otis()
		"bruno":
			talk_to_bruno()


func show_dialogue(speaker: String, text: String) -> void:
	dialogue_speaker = speaker
	dialogue_text = text
	dialogue_timer = 4.5
	AudioFX.sfx(get_tree(), "dialogue_blip")
	dialogue_changed.emit(speaker, text)


func inv_count(item: String) -> int:
	if combat_manager == null:
		return 0
	var inv: Dictionary = combat_manager.get("inventory")
	return int(inv.get(item, 0))


func talk_to_mira() -> void:
	match mira_quest_state:
		0:
			mira_quest_state = 1
			show_dialogue("Mira", "Slimes are crowding the bridge! Bring 3 Slime Gel and I'll forge a Copper Wrench.")
			quest_updated.emit("Mira: Gather 3 Slime Gel")
		1:
			if inv_count("Slime Gel") >= 3:
				combat_manager.call("remove_item", "Slime Gel", 3)
				combat_manager.set("weapon_name", "Copper Wrench")
				combat_manager.set("weapon_damage", 2)
				combat_manager.call("add_experience", 50)
				mira_quest_state = 2
				AudioFX.sfx(get_tree(), "craft")
				show_dialogue("Mira", "Nice haul! Take this Copper Wrench (+1 DMG). Bring 5 Scrap, 2 Crystals & 50 Gold for Steel!")
				quest_updated.emit("Mira: Optional Steel Wrench upgrade")
			else:
				show_dialogue("Mira", "I need 3 Slime Gel (%d/3). Check south across the wooden bridge." % inv_count("Slime Gel"))
		2:
			var scrap := inv_count("Metal Scrap")
			var crystals := inv_count("Energy Crystal")
			var coins := int(combat_manager.get("coins"))
			if scrap >= 5 and crystals >= 2 and coins >= 50:
				combat_manager.call("remove_item", "Metal Scrap", 5)
				combat_manager.call("remove_item", "Energy Crystal", 2)
				combat_manager.call("spend_coins", 50)
				combat_manager.set("weapon_name", "Steel Wrench")
				combat_manager.set("weapon_damage", 4)
				combat_manager.call("add_experience", 90)
				mira_quest_state = 3
				AudioFX.sfx(get_tree(), "craft")
				show_dialogue("Mira", "Finest Steel Wrench in Mossbrook! Guardian MK-01 won't stand a chance.")
				quest_updated.emit("Mira: Steel Wrench forged")
			else:
				show_dialogue("Mira", "Steel Wrench: %d/5 Scrap, %d/2 Crystal, %d/50 Gold. Try my workshop recycler with [R]! It makes Guardian MK-01 much easier." % [scrap, crystals, coins])
		_:
			show_dialogue("Mira", "Head inside my workshop with [R] to craft potions or recycle Toxic Gel.")


func talk_to_otis() -> void:
	var coins := int(combat_manager.get("coins"))
	if coins >= 8:
		show_dialogue("Otis", "Welcome! Step inside my store with [R] to buy Potions (8g), Scrap (5g), or Mushrooms (3g).")
	else:
		show_dialogue("Otis", "Short on coins? Fight slimes across the bridge, then visit my shop with [R]!")


func talk_to_bruno() -> void:
	var pump := get_parent().get_node_or_null("Objects/PumpStation")
	var repaired := false
	if pump != null:
		repaired = bool(pump.get("repaired"))

	if not repaired:
		show_dialogue("Bruno", "The Pump Station just north is dead! Press [E] near it to get village power back.")
	elif not bruno_rewarded:
		bruno_rewarded = true
		combat_manager.call("add_coins", 15, true)
		combat_manager.call("add_item", "Healing Potion", 2)
		show_dialogue("Bruno", "Steam's flowing! Take 15 Gold and 2 Potions. Now check the Railway Terminal south with [F]!")
		quest_updated.emit("Investigate Railway Terminal [F]")
	else:
		show_dialogue("Bruno", "Guardian MK-01 hits hard! Upgrade your wrench with Mira and bring Healing Potions [H]. Beat it and the Station 07 elevator [R] powers up!")


func get_quest_lines() -> Array[String]:
	var lines: Array[String] = []
	var pump := get_parent().get_node_or_null("Objects/PumpStation")
	var pump_done := pump != null and bool(pump.get("repaired"))
	lines.append(("[DONE] " if pump_done else "[ ] ") + "Repair Mossbrook Pump Station [E]")

	match mira_quest_state:
		0: lines.append("[ ] Talk to Mira outside the workshop [E]")
		1: lines.append("[ ] Bring 3 Slime Gel to Mira (%d/3)" % inv_count("Slime Gel"))
		2: lines.append("[ ] Steel Wrench: 5 Scrap, 2 Crystal, 50g")
		_: lines.append("[DONE] Forged Steel Wrench")

	var wilds := get_parent().get_node_or_null("WhisperwoodWilds")
	var wilds_done := wilds != null and bool(wilds.get("king_defeated")) and bool(wilds.get("chest_opened"))
	lines.append(("[DONE] " if wilds_done else "[ ] ") + "Whisperwood Wilds [East]: Slime King & Old Rail Chest")

	var director := get_parent().get_node_or_null("GameDirector")
	var ch1_done := director != null and bool(director.get("chapter_complete"))
	lines.append(("[DONE] " if ch1_done else "[ ] ") + "Activate Railway Terminal [F] & defeat Guardian MK-01")

	var ch2 := get_parent().get_node_or_null("ChapterTwo")
	var ch2_done := ch2 != null and bool(ch2.get("chapter_completed"))
	lines.append(("[DONE] " if ch2_done else "[ ] ") + "Explore Station 07 Elevator [R] & rescue Luma")

	var ch3 := get_parent().get_node_or_null("ChapterThree")
	var ch3_done := ch3 != null and bool(ch3.get("chapter_completed"))
	lines.append(("[DONE] " if ch3_done else "[ ] ") + "Ride Express Train [R] & restore Vesper Clock Tower")
	return lines


func _draw_ui() -> void:
	if get_tree().paused or bool(player.get_meta("on_title_screen", false)):
		return

	if dialogue_timer > 0.0:
		ui.draw_rect(Rect2(28, 198, 424, 52), Color(0.14, 0.13, 0.2, 0.94))
		ui.draw_rect(Rect2(28, 198, 424, 52), Color("#A47A52"), false, 2.0)
		ui.draw_string(font, Vector2(40, 214), dialogue_speaker.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 200, 10, Color("#FFD881"))
		ui.draw_multiline_string(font, Vector2(40, 229), dialogue_text, HORIZONTAL_ALIGNMENT_LEFT, 400, 9, 2, Color("#F7E7BC"))

	if journal_open:
		ui.draw_rect(Rect2(76, 46, 328, 168), Color(0.15, 0.14, 0.22, 0.96))
		ui.draw_rect(Rect2(76, 46, 328, 168), Color("#A47A52"), false, 2.0)
		ui.draw_string(font, Vector2(92, 68), "QUEST JOURNAL", HORIZONTAL_ALIGNMENT_LEFT, 240, 12, Color("#FFD881"))
		ui.draw_line(Vector2(90, 76), Vector2(390, 76), Color("#8D7659"), 1.0)
		var lines := get_quest_lines()
		for i in range(lines.size()):
			var col := Color("#78E0A0") if lines[i].begins_with("[DONE]") else Color("#F1E7CD")
			ui.draw_string(font, Vector2(92, 90 + i * 20), lines[i], HORIZONTAL_ALIGNMENT_LEFT, 296, 9, col)
		ui.draw_string(font, Vector2(92, 204), "Press J or Esc to close", HORIZONTAL_ALIGNMENT_LEFT, 240, 8, Color("#9FB1BD"))


func get_save_data() -> Dictionary:
	return {
		"mira_quest_state": mira_quest_state,
		"bruno_rewarded": bruno_rewarded
	}


func restore_save_data(data: Dictionary) -> void:
	mira_quest_state = int(data.get("mira_quest_state", 0))
	bruno_rewarded = bool(data.get("bruno_rewarded", false))

