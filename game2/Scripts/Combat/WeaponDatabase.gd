extends RefCounted

## Central weapon catalog for Emberfall.
## Every weapon has its own damage, swing speed, reach, knockback and feel:
##   melee   — arcing swing around a forward hit point
##   thrust  — long narrow line strike (Signal Lance)
##   hammer  — heavy swing that also sends out a ground shockwave (Rail Maul)
##   thrown  — returning projectile (Gear Boomerang)

const ORDER := [
	"rusty_wrench",
	"copper_wrench",
	"steel_wrench",
	"railbreaker_wrench",
	"chrono_wrench",
	"spark_baton",
	"signal_lance",
	"rail_maul",
	"gear_boomerang",
	"frost_pick",
]

const NAME_TO_ID := {
	"Rusty Wrench": "rusty_wrench",
	"Copper Wrench": "copper_wrench",
	"Steel Wrench": "steel_wrench",
	"Railbreaker Wrench": "railbreaker_wrench",
	"Chrono Wrench": "chrono_wrench",
	"Spark Baton": "spark_baton",
	"Signal Lance": "signal_lance",
	"Rail Maul": "rail_maul",
	"Gear Boomerang": "gear_boomerang",
	"Frostbite Pick": "frost_pick",
}

## Weapons forged at Mira's Weapon Bench (InteriorSystem).
const BENCH_RECIPES := [
	{"id": "spark_baton", "kind": "weapon", "scrap": 4, "crystal": 0, "coins": 25},
	{"id": "signal_lance", "kind": "weapon", "scrap": 5, "crystal": 2, "coins": 40},
	{"id": "rail_maul", "kind": "weapon", "scrap": 8, "crystal": 3, "coins": 60},
	{"id": "tri_bolt", "kind": "module", "scrap": 5, "crystal": 2, "coins": 45},
]

## Gear Boomerang recipe at Vesper City's Tinker stall (ChapterThree).
const BOOMERANG_COST := {"battery": 1, "crystal": 1, "coins": 45}

const WEAPONS := {
	"rusty_wrench": {
		"name": "Rusty Wrench",
		"damage": 2,
		"cooldown": 0.30,
		"type": "melee",
		"reach": 26.0,
		"radius": 40.0,
		"near_radius": 34.0,
		"knockback": 55.0,
		"arc": 1.35,
		"hitstop": 0.035,
		"kill_hitstop": 0.07,
		"shake": 2.2,
		"kill_shake": 4.5,
		"swing_pitch": 1.0,
		"primary": Color("#C6CDD4"),
		"secondary": Color("#B9643D"),
		"description": "Trusty starter wrench. Balanced in every way.",
	},
	"copper_wrench": {
		"name": "Copper Wrench",
		"damage": 2,
		"cooldown": 0.23,
		"type": "melee",
		"reach": 27.0,
		"radius": 41.0,
		"near_radius": 35.0,
		"knockback": 65.0,
		"arc": 1.4,
		"hitstop": 0.03,
		"kill_hitstop": 0.06,
		"shake": 2.0,
		"kill_shake": 4.0,
		"swing_pitch": 1.12,
		"primary": Color("#D98A56"),
		"secondary": Color("#FFD881"),
		"description": "Lighter head swings faster with extra knockback.",
	},
	"steel_wrench": {
		"name": "Steel Wrench",
		"damage": 5,
		"cooldown": 0.38,
		"type": "melee",
		"reach": 29.0,
		"radius": 42.0,
		"near_radius": 36.0,
		"knockback": 85.0,
		"arc": 1.45,
		"hitstop": 0.045,
		"kill_hitstop": 0.08,
		"shake": 2.8,
		"kill_shake": 5.2,
		"swing_pitch": 0.86,
		"primary": Color("#AEB9C4"),
		"secondary": Color("#5C7A8C"),
		"description": "Heavy steel head: big damage, slower swing.",
	},
	"railbreaker_wrench": {
		"name": "Railbreaker Wrench",
		"damage": 3,
		"cooldown": 0.30,
		"type": "melee",
		"reach": 32.0,
		"radius": 44.0,
		"near_radius": 38.0,
		"knockback": 78.0,
		"arc": 1.4,
		"hitstop": 0.04,
		"kill_hitstop": 0.075,
		"shake": 2.6,
		"kill_shake": 5.0,
		"swing_pitch": 0.95,
		"primary": Color("#E3E8EE"),
		"secondary": Color("#C97542"),
		"description": "Rail-forged wrench with extra reach and punch.",
	},
	"chrono_wrench": {
		"name": "Chrono Wrench",
		"damage": 6,
		"cooldown": 0.34,
		"type": "melee",
		"reach": 30.0,
		"radius": 46.0,
		"near_radius": 40.0,
		"knockback": 70.0,
		"arc": 1.5,
		"hitstop": 0.05,
		"kill_hitstop": 0.09,
		"shake": 3.2,
		"kill_shake": 6.0,
		"swing_pitch": 1.05,
		"primary": Color("#65E8D6"),
		"secondary": Color("#FFD881"),
		"description": "Clockwork marvel: highest damage and wide swings.",
	},
	"spark_baton": {
		"name": "Spark Baton",
		"damage": 1,
		"cooldown": 0.16,
		"type": "melee",
		"reach": 20.0,
		"radius": 33.0,
		"near_radius": 28.0,
		"knockback": 28.0,
		"arc": 1.15,
		"stun": 0.55,
		"hitstop": 0.025,
		"kill_hitstop": 0.055,
		"shake": 1.6,
		"kill_shake": 3.2,
		"swing_sfx": "spark_zap",
		"swing_pitch": 1.0,
		"primary": Color("#FFE27A"),
		"secondary": Color("#65E8D6"),
		"description": "Fast jabs (0.16s) that briefly stun enemies.",
	},
	"signal_lance": {
		"name": "Signal Lance",
		"damage": 3,
		"cooldown": 0.36,
		"type": "thrust",
		"reach": 26.0,
		"radius": 26.0,
		"near_radius": 30.0,
		"length": 76.0,
		"width": 26.0,
		"knockback": 95.0,
		"hitstop": 0.04,
		"kill_hitstop": 0.075,
		"shake": 2.4,
		"kill_shake": 4.8,
		"swing_sfx": "lance_thrust",
		"swing_pitch": 1.0,
		"primary": Color("#DCE2E8"),
		"secondary": Color("#65E8D6"),
		"description": "Long 76px thrust with heavy knockback.",
	},
	"rail_maul": {
		"name": "Rail Maul",
		"damage": 5,
		"cooldown": 0.56,
		"type": "hammer",
		"reach": 24.0,
		"radius": 48.0,
		"near_radius": 42.0,
		"aoe_radius": 52.0,
		"aoe_damage_ratio": 0.5,
		"knockback": 130.0,
		"arc": 1.8,
		"hitstop": 0.06,
		"kill_hitstop": 0.10,
		"shake": 4.5,
		"kill_shake": 7.0,
		"swing_sfx": "maul_slam",
		"swing_pitch": 0.95,
		"primary": Color("#C6CDD4"),
		"secondary": Color("#C97542"),
		"description": "Slow 5 DMG slam with shockwave and big knockback.",
	},
	"gear_boomerang": {
		"name": "Gear Boomerang",
		"damage": 2,
		"cooldown": 0.42,
		"type": "thrown",
		"range": 130.0,
		"speed": 230.0,
		"radius": 18.0,
		"knockback": 45.0,
		"hitstop": 0.025,
		"kill_hitstop": 0.05,
		"shake": 1.8,
		"kill_shake": 3.5,
		"swing_sfx": "boomerang_throw",
		"swing_pitch": 1.0,
		"primary": Color("#FFD881"),
		"secondary": Color("#C97542"),
		"description": "Thrown gear flies out and back, hitting all foes.",
	},
	"frost_pick": {
		"name": "Frostbite Pick",
		"damage": 4,
		"cooldown": 0.46,
		"type": "hammer",
		"reach": 24.0,
		"radius": 40.0,
		"near_radius": 36.0,
		"aoe_radius": 40.0,
		"aoe_damage_ratio": 0.5,
		"knockback": 80.0,
		"arc": 1.7,
		"stun": 0.25,
		"hitstop": 0.05,
		"kill_hitstop": 0.09,
		"shake": 3.4,
		"kill_shake": 5.8,
		"swing_sfx": "frost_pick",
		"swing_pitch": 1.08,
		"primary": Color("#BFEFFF"),
		"secondary": Color("#5FB7D9"),
		"description": "Icy quarry pick: 4 DMG slam that briefly chills foes.",
	},
}


static func has_weapon(id: String) -> bool:
	return WEAPONS.has(id)


static func get_weapon(id: String) -> Dictionary:
	if WEAPONS.has(id):
		return WEAPONS[id]
	return WEAPONS["rusty_wrench"]


static func id_from_name(weapon_name: String) -> String:
	return str(NAME_TO_ID.get(weapon_name, "rusty_wrench"))


static func display_name(id: String) -> String:
	return str(get_weapon(id).get("name", "Rusty Wrench"))


static func reach_value(id: String) -> float:
	var data := get_weapon(id)
	match str(data.get("type", "melee")):
		"thrust":
			return float(data.get("length", 76.0))
		"thrown":
			return float(data.get("range", 130.0))
		_:
			return float(data.get("reach", 26.0)) + float(data.get("radius", 40.0))


static func summary(id: String) -> String:
	var data := get_weapon(id)
	return "DMG %d  SPD %.2fs  RNG %d" % [
		int(data.get("damage", 1)),
		float(data.get("cooldown", 0.30)),
		int(round(reach_value(id))),
	]


static func bench_recipe(id: String) -> Dictionary:
	for recipe in BENCH_RECIPES:
		if str(recipe["id"]) == id:
			return recipe
	return {}
