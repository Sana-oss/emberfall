extends Control

@export var combat_manager: Node

const COLUMNS := 6
const ROWS := 4
const SLOTS := COLUMNS * ROWS
const AudioFX = preload("res://Scripts/Systems/AudioManager.gd")
const WeaponDB = preload("res://Scripts/Combat/WeaponDatabase.gd")
const LumaDB = preload("res://Scripts/Combat/LumaModuleDatabase.gd")

const PANEL := Color("#29283B")
const INNER := Color("#35364B")
const BORDER := Color("#8D7659")
const GOLD := Color("#FFD881")
const TEXT := Color("#F1E7CD")
const ENERGY := Color("#65E8D6")

var opened := false
var selection := 0
var page := 0

var game_font: Font

var descriptions := {
	"Healing Potion": "Restores 3 health. Press H to use.",
	"Slime Gel": "Basic crafting material.",
	"Toxic Gel": "Recycle into metal scrap.",
	"Energy Crystal": "Powers ancient machinery.",
	"Metal Scrap": "Used to upgrade mechanical equipment.",
	"Mushroom": "Cook two mushrooms to make soup.",
	"Ancient Core": "The heart of the Railway Guardian.",
	"Archive Key": "Access key recovered from Station 07.",
	"Copper Ore": "A useful industrial mineral.",
	"Battery": "Stores electrical energy.",
	"Ancient Gear": "A component from forgotten machinery.",
	"Railway Ticket": "Passage to another station."
}

var item_colors := {
	"Healing Potion": Color("#DE6E69"),
	"Slime Gel": Color("#8ABD62"),
	"Toxic Gel": Color("#AB78CF"),
	"Energy Crystal": Color("#65E8D6"),
	"Metal Scrap": Color("#8795A3"),
	"Mushroom": Color("#D68A55"),
	"Ancient Core": Color("#F6C85F"),
	"Archive Key": Color("#70C3E0"),
	"Copper Ore": Color("#D87945"),
	"Battery": Color("#9ADA64"),
	"Ancient Gear": Color("#C4A386"),
	"Railway Ticket": Color("#E8CF9B")
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_font = ThemeDB.fallback_font


func set_player_flag(value: bool) -> void:
	if combat_manager != null:
		var p = combat_manager.get("player")
		if is_instance_valid(p):
			p.set_meta("inventory_open", value)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	if get_tree().paused:
		return

	if combat_manager != null:
		var p = combat_manager.get("player")
		if is_instance_valid(p) and bool(p.get_meta("on_title_screen", false)):
			return

	if event.keycode == KEY_I:
		opened = not opened
		set_player_flag(opened)

		if opened:
			selection = 0
			page = 0
			AudioFX.sfx(get_tree(), "ui_open")
		else:
			AudioFX.sfx(get_tree(), "ui_close")

		queue_redraw()

		get_viewport().set_input_as_handled()
		return

	if not opened:
		return

	var previous_selection := selection
	var previous_page := page

	match event.keycode:
		KEY_ESCAPE:
			opened = false
			set_player_flag(false)
			AudioFX.sfx(get_tree(), "ui_close")

		KEY_LEFT:
			selection = maxi(
				0,
				selection - 1
			)

		KEY_RIGHT:
			selection = mini(
				SLOTS - 1,
				selection + 1
			)

		KEY_UP:
			selection = maxi(
				0,
				selection - COLUMNS
			)

		KEY_DOWN:
			selection = mini(
				SLOTS - 1,
				selection + COLUMNS
			)

		KEY_PAGEUP:
			page = maxi(0, page - 1)

		KEY_PAGEDOWN:
			var items := get_items()

			var last_page := maxi(
				0,
				ceili(float(items.size()) / SLOTS) - 1
			)

			page = mini(
				last_page,
				page + 1
			)

		KEY_X:
			if combat_manager != null:
				var inv_player = combat_manager.get("player")
				var comp = null
				if is_instance_valid(inv_player) and inv_player.has_method("get_companion_system"):
					comp = inv_player.call("get_companion_system")
				if comp != null and bool(comp.call("is_luma")):
					comp.call("cycle_module")
				else:
					combat_manager.call("cycle_weapon")

		_:
			return

	if selection != previous_selection or page != previous_page:
		AudioFX.sfx(get_tree(), "ui_move")

	queue_redraw()

	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if opened:
		queue_redraw()


func get_items() -> Array:
	var result := []

	if combat_manager == null:
		return result

	var inventory: Dictionary = combat_manager.get(
		"inventory"
	)

	for item_name in inventory:
		if int(inventory[item_name]) > 0:
			result.append(item_name)

	return result


func text(
	position_value: Vector2,
	value: String,
	size: int = 10,
	color: Color = TEXT,
	width: float = -1.0
) -> void:
	draw_string(
		game_font,
		position_value,
		value,
		HORIZONTAL_ALIGNMENT_LEFT,
		width,
		size,
		color
	)


func _draw() -> void:
	if not opened:
		return

	if combat_manager == null:
		return

	draw_rect(
		Rect2(0, 0, 480, 270),
		Color(0.05, 0.05, 0.1, 0.65)
	)

	draw_rect(
		Rect2(44, 12, 392, 246),
		PANEL
	)

	draw_rect(
		Rect2(44, 12, 392, 246),
		BORDER,
		false,
		2.0
	)

	text(
		Vector2(59, 32),
		"INVENTORY",
		14,
		GOLD
	)

	text(
		Vector2(330, 31),
		"%d GOLD" % int(combat_manager.get("coins")),
		11,
		GOLD
	)

	draw_line(
		Vector2(56, 40),
		Vector2(424, 40),
		BORDER
	)

	var items := get_items()

	var inventory: Dictionary = combat_manager.get(
		"inventory"
	)

	var offset := page * SLOTS

	for i in range(SLOTS):
		var column := i % COLUMNS
		var row := floori(float(i) / COLUMNS)

		var slot_position := Vector2(
			60 + column * 60,
			47 + row * 34
		)

		draw_rect(
			Rect2(slot_position, Vector2(54, 30)),
			INNER
		)

		var slot_border := Color("#50526B")

		if i == selection:
			slot_border = GOLD

		draw_rect(
			Rect2(slot_position, Vector2(54, 30)),
			slot_border,
			false,
			1.0
		)

		var item_index := offset + i

		if item_index >= items.size():
			continue

		var item_name := str(items[item_index])

		var count := int(
			inventory.get(item_name, 0)
		)

		draw_item_icon(
			slot_position + Vector2(16, 15),
			item_name
		)

		text(
			slot_position + Vector2(31, 21),
			str(count),
			10,
			TEXT,
			22
		)

	var selected_index := offset + selection

	if selected_index < items.size():
		var selected_name := str(items[selected_index])

		text(
			Vector2(60, 196),
			selected_name,
			12,
			GOLD
		)

		text(
			Vector2(60, 211),
			str(
				descriptions.get(
					selected_name,
					"A useful item."
				)
			),
			10,
			TEXT,
			355
		)

	draw_line(
		Vector2(56, 219),
		Vector2(424, 219),
		BORDER
	)

	var level := int(combat_manager.get("level"))

	var experience := int(
		combat_manager.get("experience")
	)

	var required := int(
		combat_manager.get("experience_required")
	)

	var inv_player = combat_manager.get("player")
	var comp = null
	if is_instance_valid(inv_player) and inv_player.has_method("get_companion_system"):
		comp = inv_player.call("get_companion_system")
	var using_luma := comp != null and bool(comp.call("is_luma"))
	var gear_name := ""
	var gear_summary := ""
	var swap_hint := "X: Swap Weapon"
	if using_luma:
		var module_id := str(comp.get("equipped_module"))
		gear_name = LumaDB.display_name(module_id)
		gear_summary = LumaDB.summary(module_id)
		var mods: Array = comp.get("owned_modules")
		if mods.size() > 1:
			var mi := mods.find(module_id)
			if mi < 0:
				mi = 0
			swap_hint = "X: Swap to %s" % LumaDB.display_name(str(mods[(mi + 1) % mods.size()]))
		else:
			swap_hint = "X: Swap Module"
	else:
		var weapon_id := str(combat_manager.get("equipped_weapon"))
		if not WeaponDB.has_weapon(weapon_id):
			weapon_id = WeaponDB.id_from_name(str(combat_manager.get("weapon_name")))
		gear_name = WeaponDB.display_name(weapon_id)
		gear_summary = WeaponDB.summary(weapon_id)
		var owned_ids: Array = combat_manager.get("owned_weapons")
		if owned_ids.size() > 1:
			var idx := owned_ids.find(weapon_id)
			if idx < 0:
				idx = 0
			var next_id := str(owned_ids[(idx + 1) % owned_ids.size()])
			swap_hint = "X: Swap to %s" % WeaponDB.display_name(next_id)

	text(
		Vector2(60, 233),
		"LV %d   %s   %s   XP %d/%d" % [
			level,
			gear_name,
			gear_summary,
			experience,
			required
		],
		9,
		ENERGY,
		364
	)

	text(
		Vector2(60, 248),
		"%s   Arrows: Select   PgUp/PgDn: Page   I: Close" % swap_hint,
		8,
		TEXT,
		364
	)


func draw_item_icon(
	center: Vector2,
	item_name: String
) -> void:
	var color: Color = item_colors.get(
		item_name,
		GOLD
	)

	var outline := Color("#1C1D2C")

	match item_name:
		"Healing Potion":
			draw_rect(
				Rect2(center + Vector2(-3, -9), Vector2(6, 5)),
				outline
			)

			draw_circle(center, 7.0, outline)
			draw_circle(center, 5.0, color)

			draw_rect(
				Rect2(center + Vector2(-1, -3), Vector2(2, 6)),
				Color.WHITE
			)

			draw_rect(
				Rect2(center + Vector2(-3, -1), Vector2(6, 2)),
				Color.WHITE
			)

		"Energy Crystal", "Ancient Core":
			draw_colored_polygon(
				PackedVector2Array([
					center + Vector2(0, -10),
					center + Vector2(7, 0),
					center + Vector2(0, 10),
					center + Vector2(-7, 0)
				]),
				color
			)

			draw_line(
				center + Vector2(0, -7),
				center + Vector2(-4, 0),
				Color.WHITE,
				1.0
			)

		"Slime Gel", "Toxic Gel":
			draw_circle(center, 8.0, outline)
			draw_circle(center, 6.0, color)

			draw_circle(
				center + Vector2(-2, -2),
				2.0,
				Color.WHITE
			)

		"Mushroom":
			draw_rect(
				Rect2(center + Vector2(-3, 0), Vector2(6, 8)),
				Color("#E5D3AF")
			)

			draw_circle(
				center + Vector2(0, -3),
				7.0,
				color
			)

			draw_circle(
				center + Vector2(-3, -5),
				2.0,
				Color.WHITE
			)

		"Archive Key":
			draw_arc(
				center + Vector2(-4, -3),
				5.0,
				0.0,
				TAU,
				12,
				color,
				2.0
			)

			draw_line(
				center,
				center + Vector2(7, 7),
				color,
				3.0
			)

		_:
			draw_rect(
				Rect2(center - Vector2(8, 7), Vector2(16, 14)),
				outline
			)

			draw_rect(
				Rect2(center - Vector2(6, 5), Vector2(12, 10)),
				color
			)

			draw_rect(
				Rect2(center - Vector2(5, 4), Vector2(9, 2)),
				Color.WHITE
			)

