extends RefCounted

## Luma's Energy Pulse modules. Each module changes how Luma's Space attack
## (Energy Pulse) behaves: bolt count, spread, speed, range, piercing, cost.
## Swap owned modules with X while playing as Luma (Tab).

const ORDER := ["pulse", "tri_bolt", "prism_beam"]

const NAME_TO_ID := {
	"Energy Pulse": "pulse",
	"Tri-Bolt Prism": "tri_bolt",
	"Prism Beam": "prism_beam",
}

## Prism Beam recipe at Vesper City's Tinker stall (ChapterThree).
const BEAM_COST := {"battery": 1, "crystal": 2, "coins": 50}

const MODULES := {
	"pulse": {
		"name": "Energy Pulse",
		"damage": 2,
		"speed": 250.0,
		"range": 190.0,
		"cost": 12.0,
		"cooldown": 0.30,
		"projectiles": 1,
		"spread": 0.0,
		"pierce": false,
		"radius": 5.0,
		"sfx": "energy_pulse",
		"swing_pitch": 1.0,
		"color": Color("#65E8D6"),
		"secondary": Color("#D6FFF9"),
		"description": "Balanced energy bolt. Reliable all-rounder.",
	},
	"tri_bolt": {
		"name": "Tri-Bolt Prism",
		"damage": 1,
		"speed": 265.0,
		"range": 165.0,
		"cost": 14.0,
		"cooldown": 0.40,
		"projectiles": 3,
		"spread": 0.20,
		"pierce": false,
		"radius": 4.5,
		"sfx": "luma_tri",
		"swing_pitch": 1.0,
		"color": Color("#FFD881"),
		"secondary": Color("#FFF3C9"),
		"description": "Fires 3 bolts in a fan; great against crowds.",
	},
	"prism_beam": {
		"name": "Prism Beam",
		"damage": 3,
		"speed": 470.0,
		"range": 250.0,
		"cost": 18.0,
		"cooldown": 0.55,
		"projectiles": 1,
		"spread": 0.0,
		"pierce": true,
		"radius": 7.0,
		"sfx": "luma_beam",
		"swing_pitch": 1.0,
		"color": Color("#B58CFF"),
		"secondary": Color("#EADFFF"),
		"description": "Fast piercing beam that hits every enemy in line.",
	},
}


static func has_module(id: String) -> bool:
	return MODULES.has(id)


static func get_module(id: String) -> Dictionary:
	if MODULES.has(id):
		return MODULES[id]
	return MODULES["pulse"]


static func display_name(id: String) -> String:
	return str(get_module(id).get("name", "Energy Pulse"))


static func summary(id: String) -> String:
	var data := get_module(id)
	return "DMG %d  SPD %.2fs  RNG %d  NRG %d" % [
		int(data.get("damage", 2)),
		float(data.get("cooldown", 0.30)),
		int(round(float(data.get("range", 190.0)))),
		int(round(float(data.get("cost", 12.0)))),
	]
