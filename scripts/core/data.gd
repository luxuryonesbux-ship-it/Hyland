extends Node
## Static game data. Everything balance-related lives here.

const DAY_START := 360   # 6:00 AM
const DAY_END := 1680    # 4:00 AM next day
const CURFEW := 1260     # 9:00 PM
const RANKS := ["Street Rat", "Hoodlum", "Peddler", "Hustler", "Bagman", "Enforcer", "Shot Caller", "Block Boss", "Underlord", "Baron", "Kingpin"]
const ROMAN := ["I", "II", "III", "IV", "V"]
const QUALITY := ["Trash", "Poor", "Standard", "Premium", "Heavenly"]
const QCOL := [Color("8a7a66"), Color("7fae6a"), Color("63b3ff"), Color("d58bff"), Color("ffd24a")]
const QMUL := [0.45, 0.75, 1.0, 1.25, 1.6]
const WINDOWS := ["Morning", "Afternoon", "Night", "Late Night"]
const WIN_T := [[360, 720], [720, 1080], [1080, 1440], [1440, 1680]]
const PACK_UNITS := {"": 1, "bag": 1, "jar": 5, "brick": 20}

static func lv(rank: int, tier: int) -> int:
	return rank * 5 + tier - 1

static func lv_name(l: int) -> String:
	l = clampi(l, 0, 54)
	return "%s %s" % [RANKS[l / 5], ROMAN[l % 5]]

static func xp_for(l: int) -> int:
	return 100 + l * 55

# ---------------------------------------------------------------- districts
# col/row index a 3x2 arrangement of 4x4-block districts.
const DISTRICTS := [
	{"id": "north", "n": "Northside", "c": 0, "r": 0, "lvl": 0, "pay": 1.0, "col": Color("7fb069")},
	{"id": "west", "n": "Westgate", "c": 0, "r": 1, "lvl": 5, "pay": 1.08, "col": Color("d9a05b")},
	{"id": "down", "n": "Downtown", "c": 1, "r": 1, "lvl": 15, "pay": 1.18, "col": Color("5b8bd9")},
	{"id": "docks", "n": "The Docks", "c": 2, "r": 1, "lvl": 25, "pay": 1.28, "col": Color("5bb8b0")},
	{"id": "burbs", "n": "Maple Heights", "c": 2, "r": 0, "lvl": 35, "pay": 1.42, "col": Color("d97bb0")},
	{"id": "up", "n": "Uptown", "c": 1, "r": 0, "lvl": 45, "pay": 1.6, "col": Color("c9b458")},
]

# ---------------------------------------------------------------- effects
const EFFECTS := {
	"anti_gravity": {"n": "Anti-Gravity", "m": 0.54, "c": Color("6fd3ff")},
	"athletic": {"n": "Athletic", "m": 0.32, "c": Color("5fd38a")},
	"energizing": {"n": "Energizing", "m": 0.22, "c": Color("9be564")},
	"sneaky": {"n": "Sneaky", "m": 0.24, "c": Color("8f8fb8")},
	"bright_eyed": {"n": "Bright-Eyed", "m": 0.40, "c": Color("fff29a")},
	"glowing": {"n": "Glowing", "m": 0.48, "c": Color("7dff5a")},
	"electrifying": {"n": "Electrifying", "m": 0.50, "c": Color("7ad7ff")},
	"spicy": {"n": "Spicy", "m": 0.38, "c": Color("ff6a3d")},
	"foggy": {"n": "Foggy", "m": 0.36, "c": Color("c7d0d6")},
	"long_faced": {"n": "Long-Faced", "m": 0.52, "c": Color("ffc04a")},
	"shrinking": {"n": "Shrinking", "m": 0.60, "c": Color("b98bff")},
	"thought": {"n": "Thought-Provoking", "m": 0.44, "c": Color("ff9bd2")},
	"calorie": {"n": "Calorie-Dense", "m": 0.28, "c": Color("e8a46a")},
	"balding": {"n": "Balding", "m": 0.30, "c": Color("d6b58e")},
	"ginger": {"n": "Gingeritis", "m": 0.20, "c": Color("ff8a2a")},
	"zombie": {"n": "Zombifying", "m": 0.58, "c": Color("6fae4c")},
	"paranoia": {"n": "Paranoia", "m": 0.0, "c": Color("a04a4a"), "bad": true},
	"disorient": {"n": "Disorienting", "m": 0.0, "c": Color("a0784a"), "bad": true},
	"scrambled": {"n": "Scrambled", "m": 0.0, "c": Color("7a5aa0"), "bad": true},
	"toxic": {"n": "Toxic", "m": 0.0, "c": Color("8aa03a"), "bad": true},
	"laxative": {"n": "Laxative", "m": 0.0, "c": Color("7a5636"), "bad": true},
	"explosive": {"n": "Explosive", "m": 0.0, "c": Color("ff3b2f"), "bad": true},
}
const FX_COMPLIMENT := ["energizing", "athletic", "sneaky"]

# Mixer items: fictional joke ingredients, each contributes one effect.
const MIXERS := {
	"pickle_soda": {"n": "Pickle Soda", "p": 2, "e": "energizing", "lvl": 0, "i": "can", "c": Color("6fbf4b")},
	"banana": {"n": "Banana", "p": 2, "e": "ginger", "lvl": 0, "i": "banana", "c": Color("ffdd3c")},
	"donut": {"n": "Donut", "p": 3, "e": "calorie", "lvl": 0, "i": "donut", "c": Color("ff8fc0")},
	"mouthwash": {"n": "Mouthwash", "p": 4, "e": "balding", "lvl": 1, "i": "bottle", "c": Color("3cc7d6")},
	"flu_meds": {"n": "Flu Meds", "p": 5, "e": "sneaky", "lvl": 2, "i": "bottle", "c": Color("8d6ad6")},
	"motor_oil": {"n": "Motor Oil", "p": 6, "e": "foggy", "lvl": 3, "i": "jug", "c": Color("3b3b40")},
	"chili": {"n": "Chili", "p": 7, "e": "spicy", "lvl": 4, "i": "chili", "c": Color("e2342b")},
	"energy_drink": {"n": "Energy Drink", "p": 6, "e": "athletic", "lvl": 5, "i": "can", "c": Color("3f7bff")},
	"battery": {"n": "Battery", "p": 8, "e": "bright_eyed", "lvl": 7, "i": "battery", "c": Color("d6a03c")},
	"gasoline": {"n": "Gasoline", "p": 5, "e": "toxic", "lvl": 8, "i": "jug", "c": Color("d6322f")},
	"horse_shampoo": {"n": "Horse Shampoo", "p": 9, "e": "long_faced", "lvl": 10, "i": "bottle", "c": Color("a8693a")},
	"glow_stick": {"n": "Glow Stick", "p": 9, "e": "glowing", "lvl": 12, "i": "stick", "c": Color("7dff5a")},
	"magic_bean": {"n": "Magic Bean", "p": 8, "e": "thought", "lvl": 14, "i": "bean", "c": Color("4fae5a")},
	"focus_gum": {"n": "Focus Gum", "p": 10, "e": "paranoia", "lvl": 15, "i": "gum", "c": Color("ff7ac0")},
	"jumper_cable": {"n": "Jumper Cable", "p": 11, "e": "electrifying", "lvl": 18, "i": "cable", "c": Color("e2342b")},
	"fabric_softener": {"n": "Fabric Softener", "p": 12, "e": "shrinking", "lvl": 21, "i": "jug", "c": Color("7ab6ff")},
	"party_helium": {"n": "Party Helium", "p": 13, "e": "anti_gravity", "lvl": 24, "i": "tank", "c": Color("ff5a7a")},
	"mystery_meat": {"n": "Mystery Meat", "p": 13, "e": "zombie", "lvl": 27, "i": "meat", "c": Color("b0564e")},
}
# When a mixer with effect A hits a product that already has B, B turns into the value.
const REACT := {
	"energizing": {"foggy": "sneaky", "calorie": "athletic", "toxic": "electrifying"},
	"ginger": {"calorie": "thought", "spicy": "bright_eyed", "disorient": "energizing"},
	"calorie": {"shrinking": "balding", "balding": "sneaky", "athletic": "laxative"},
	"balding": {"ginger": "long_faced", "glowing": "bright_eyed", "zombie": "scrambled"},
	"sneaky": {"glowing": "foggy", "electrifying": "paranoia", "energizing": "athletic"},
	"foggy": {"bright_eyed": "glowing", "spicy": "toxic", "energizing": "disorient"},
	"spicy": {"toxic": "explosive", "foggy": "anti_gravity", "calorie": "laxative"},
	"athletic": {"calorie": "energizing", "sneaky": "electrifying", "foggy": "disorient"},
	"bright_eyed": {"foggy": "glowing", "energizing": "electrifying", "zombie": "long_faced"},
	"toxic": {"energizing": "spicy", "ginger": "zombie", "electrifying": "explosive", "laxative": "foggy"},
	"long_faced": {"balding": "ginger", "shrinking": "anti_gravity", "paranoia": "calorie"},
	"glowing": {"toxic": "zombie", "paranoia": "bright_eyed", "disorient": "scrambled"},
	"thought": {"long_faced": "shrinking", "scrambled": "glowing", "sneaky": "calorie"},
	"paranoia": {"sneaky": "bright_eyed", "disorient": "thought", "thought": "athletic"},
	"electrifying": {"bright_eyed": "glowing", "laxative": "explosive", "foggy": "electrifying"},
	"shrinking": {"calorie": "ginger", "explosive": "electrifying", "long_faced": "thought"},
	"anti_gravity": {"energizing": "anti_gravity", "toxic": "foggy", "spicy": "glowing"},
	"zombie": {"balding": "anti_gravity", "athletic": "sneaky", "thought": "paranoia"},
}

static func mix_effects(base: Array, mixer: String) -> Array:
	var e: String = MIXERS[mixer].e
	var out: Array = []
	var table: Dictionary = REACT.get(e, {})
	for x in base:
		var y: String = table.get(x, x)
		if not out.has(y): out.append(y)
	if not out.has(e) and out.size() < 8: out.append(e)
	return out

# ---------------------------------------------------------------- base products
const BASES := {
	"swamp": {"n": "Swamp Lettuce", "line": "bot", "p": 35, "fx": ["foggy"], "c": Color("5da03c"), "lvl": 0},
	"hedge": {"n": "Grandpa's Hedge", "line": "bot", "p": 40, "fx": ["energizing"], "c": Color("86b83a"), "lvl": 4},
	"purple": {"n": "Purple Nonsense", "line": "bot", "p": 46, "fx": ["calorie"], "c": Color("8b5bb8"), "lvl": 9},
	"thunder": {"n": "Thundercabbage", "line": "bot", "p": 54, "fx": ["athletic"], "c": Color("3fae8e"), "lvl": 14},
	"wiggle": {"n": "Wigglecaps", "line": "fun", "p": 72, "fx": ["thought"], "c": Color("d9604c"), "lvl": 17},
	"raz": {"n": "Blue Raz Regret", "line": "lab", "p": 90, "fx": [], "c": Color("4cc4ff"), "lvl": 20},
	"sparkle": {"n": "Sparkle Sugar", "line": "lab", "p": 150, "fx": ["bright_eyed"], "c": Color("fff0fa"), "lvl": 30},
}

# ---------------------------------------------------------------- items
const ITEMS := {
	"seed_swamp": {"n": "Swamp Lettuce Seed", "p": 30, "i": "seed", "c": Color("5da03c"), "s": "swamp", "lvl": 0},
	"seed_hedge": {"n": "Hedge Seed", "p": 35, "i": "seed", "c": Color("86b83a"), "s": "hedge", "lvl": 4},
	"seed_purple": {"n": "Nonsense Seed", "p": 40, "i": "seed", "c": Color("8b5bb8"), "s": "purple", "lvl": 9},
	"seed_thunder": {"n": "Thunder Seed", "p": 45, "i": "seed", "c": Color("3fae8e"), "s": "thunder", "lvl": 14},
	"spores": {"n": "Wiggle Spores", "p": 60, "i": "seed", "c": Color("d9604c"), "s": "wiggle", "lvl": 17},
	"blue_goo": {"n": "Blue Goo", "p": 80, "i": "jug", "c": Color("4cc4ff"), "s": "raz", "lvl": 20},
	"fizz_leaf": {"n": "Fizz Leaves", "p": 160, "i": "leaf", "c": Color("bff0d0"), "s": "sparkle", "lvl": 30},
	"soil1": {"n": "Dirt Bag", "p": 10, "i": "sack", "c": Color("7a5636"), "lvl": 0},
	"soil2": {"n": "Long-Life Soil", "p": 30, "i": "sack", "c": Color("5d3f26"), "lvl": 6},
	"soil3": {"n": "Extra Long-Life Soil", "p": 60, "i": "sack", "c": Color("3b2616"), "lvl": 13},
	"substrate": {"n": "Mushroom Substrate", "p": 30, "i": "sack", "c": Color("c9a77a"), "lvl": 17},
	"fertilizer": {"n": "Fertilizer", "p": 30, "i": "bottle", "c": Color("3f9e4d"), "lvl": 1},
	"speed_grow": {"n": "Speed Grow", "p": 30, "i": "bottle", "c": Color("ffb52e"), "lvl": 3},
	"growth_boost": {"n": "Growth Boost", "p": 30, "i": "bottle", "c": Color("e0457b"), "lvl": 3},
	"baggie": {"n": "Baggie", "p": 1, "i": "bag", "c": Color("dfe8ee"), "lvl": 0},
	"jar": {"n": "Jar", "p": 3, "i": "jar", "c": Color("cfe6f2"), "lvl": 4},
	"ammo_rev": {"n": "Revolver Rounds x6", "p": 30, "i": "ammo", "c": Color("d8a24a"), "lvl": 17},
	"ammo_pis": {"n": "Pistol Mag x7", "p": 40, "i": "ammo", "c": Color("8d99a6"), "lvl": 25},
	"ammo_sho": {"n": "Shells x5", "p": 60, "i": "ammo", "c": Color("d6322f"), "lvl": 35},
	"grabber": {"n": "Trash Grabber", "p": 20, "i": "tool", "c": Color("ff8a2a"), "lvl": 0},
	"trash_bag": {"n": "Trash Bag", "p": 2, "i": "sack", "c": Color("30343a"), "lvl": 0},
	"medkit": {"n": "Bandages", "p": 25, "i": "med", "c": Color("ffffff"), "lvl": 0},
	"spray": {"n": "Spray Paint", "p": 25, "i": "can", "c": Color("ff5ac8"), "lvl": 0},
	"sewer_key": {"n": "Sewer Key", "p": 350, "i": "key", "c": Color("a8935a"), "lvl": 2},
	"grain": {"n": "Grain Bag", "p": 20, "i": "sack", "c": Color("d9b25a"), "lvl": 17},
	"syringe": {"n": "Spore Syringe", "p": 60, "i": "stick", "c": Color("d9604c"), "lvl": 17},
	"coffee": {"n": "Coffee", "p": 5, "i": "can", "c": Color("6b4326"), "lvl": 0},
	"soup": {"n": "Soup of Regret", "p": 14, "i": "jar", "c": Color("c98a2e"), "lvl": 0},
	"barrel": {"n": "Party Barrel", "p": 5000, "i": "tank", "c": Color("d6322f"), "lvl": 15},
	"burger": {"n": "Gas Mart Burger", "p": 8, "i": "burger", "c": Color("d18a3c"), "lvl": 0},
}

const STATIONS := {
	"pot1": {"n": "Plastic Pot", "p": 20, "lvl": 0, "k": "pot", "spd": 1.0, "yld": 8, "evap": 1.0, "c": Color("b5613a")},
	"pot2": {"n": "Moisture Pot", "p": 50, "lvl": 5, "k": "pot", "spd": 1.0, "yld": 9, "evap": 0.5, "c": Color("4c7fb0")},
	"pot3": {"n": "Air Pot", "p": 100, "lvl": 12, "k": "pot", "spd": 1.3, "yld": 10, "evap": 0.8, "c": Color("30343a")},
	"light1": {"n": "Grow Light", "p": 80, "lvl": 2, "k": "light", "spd": 1.15, "c": Color("ffd9a0")},
	"light2": {"n": "LED Grow Light", "p": 160, "lvl": 11, "k": "light", "spd": 1.3, "c": Color("c78bff")},
	"light3": {"n": "Full-Spectrum Light", "p": 400, "lvl": 19, "k": "light", "spd": 1.5, "c": Color("ffffff")},
	"sprinkler": {"n": "Pot Sprinkler", "p": 200, "lvl": 13, "k": "sprinkler", "c": Color("7fb8d8")},
	"rack": {"n": "Drying Rack", "p": 250, "lvl": 9, "k": "rack", "c": Color("a3784a")},
	"bed": {"n": "Mushroom Bed", "p": 200, "lvl": 17, "k": "mush", "spd": 1.0, "yld": 8, "c": Color("7a5a3a")},
	"ac": {"n": "AC Unit", "p": 350, "lvl": 17, "k": "ac", "c": Color("e6e9ec")},
	"mix1": {"n": "Mixing Station", "p": 500, "lvl": 5, "k": "mix", "cap": 10, "spd": 3.0, "c": Color("3a5f9e")},
	"mix2": {"n": "Mixing Station Mk2", "p": 2000, "lvl": 16, "k": "mix", "cap": 20, "spd": 1.2, "c": Color("9e3a4b")},
	"pack1": {"n": "Packing Table", "p": 100, "lvl": 0, "k": "pack", "c": Color("a3784a")},
	"pack2": {"n": "Packing Table Mk2", "p": 750, "lvl": 14, "k": "pack", "c": Color("5c7a8a")},
	"press": {"n": "Brick Press", "p": 800, "lvl": 18, "k": "press", "c": Color("d6322f")},
	"chem": {"n": "Goo Reactor", "p": 1000, "lvl": 20, "k": "chem", "c": Color("dfe6ea")},
	"oven": {"n": "Candy Oven", "p": 1000, "lvl": 20, "k": "oven", "c": Color("c0c6cc")},
	"cauldron": {"n": "Fizz Cauldron", "p": 3000, "lvl": 30, "k": "cauldron", "c": Color("565c64")},
	"tv": {"n": "Tiny TV", "p": 150, "lvl": 0, "k": "game", "mesh": "deco", "c": Color("23262b")},
	"arcade": {"n": "Noodle Arcade", "p": 900, "lvl": 6, "k": "game", "mesh": "arcade", "c": Color("7a4fc0")},
	"juke": {"n": "Jukebox", "p": 800, "lvl": 8, "k": "juke", "mesh": "juke", "c": Color("c0522d")},
	"shelf1": {"n": "Small Storage Rack", "p": 40, "lvl": 0, "k": "store", "cap": 5, "mesh": "store", "c": Color("a3784a")},
	"shelf2": {"n": "Large Storage Rack", "p": 90, "lvl": 5, "k": "store", "cap": 10, "mesh": "store", "c": Color("6d7278")},
	"closet1": {"n": "Steel Closet", "p": 300, "lvl": 20, "k": "store", "cap": 15, "mesh": "closet", "c": Color("5a6a7a")},
	"closet2": {"n": "Huge Steel Closet", "p": 900, "lvl": 23, "k": "store", "cap": 25, "mesh": "closet", "c": Color("38546e")},
	"safe": {"n": "Raid-Proof Safe", "p": 500, "lvl": 10, "k": "store", "cap": 6, "proof": true, "mesh": "safe", "c": Color("30343a")},
	"bigsprink": {"n": "Big Sprinkler", "p": 600, "lvl": 21, "k": "sprinkler", "reach": 5, "mesh": "sprinkler", "c": Color("ffcb3c")},
	"pourer": {"n": "Soil Pourer", "p": 500, "lvl": 13, "k": "pourer", "mesh": "pourer", "c": Color("c98a2e")},
	"spawn": {"n": "Spawn Station", "p": 400, "lvl": 17, "k": "spawn", "mesh": "spawn", "c": Color("dfe6ea")},
	"toilet": {"n": "Toilet", "p": 120, "lvl": 0, "k": "toilet", "mesh": "toilet", "c": Color("eef0ee")},
	"gtoilet": {"n": "Solid Gold Toilet", "p": 10000, "lvl": 25, "k": "toilet", "mesh": "toilet", "c": Color("ffcb3c")},
	"fern": {"n": "Potted Fern", "p": 60, "lvl": 0, "k": "show", "mesh": "fern", "c": Color("b5613a")},
	"lava": {"n": "Lava Lamp", "p": 90, "lvl": 0, "k": "show", "mesh": "lava", "c": Color("ff5a7a")},
	"art": {"n": "Portrait of a Goose", "p": 250, "lvl": 4, "k": "show", "mesh": "art", "c": Color("5b8bd9")},
	"gclock": {"n": "Grandfather Clock", "p": 1200, "lvl": 12, "k": "show", "mesh": "gclock", "c": Color("5a3a22")},
	"goldbar": {"n": "Stack of Gold Bars", "p": 20000, "lvl": 30, "k": "show", "mesh": "goldbar", "c": Color("ffcb3c")},
}

const WEAPONS := {
	"fists": {"n": "Fists", "p": 0, "k": "melee", "dmg": [20, 35], "rate": 0.45, "reach": 1.9, "force": 3.0, "lethal": false, "lvl": 0},
	"bat": {"n": "Baseball Bat", "p": 50, "k": "melee", "dmg": [35, 50], "rate": 0.62, "reach": 2.4, "force": 8.0, "lethal": false, "breaks": true, "lvl": 0, "c": Color("c89a5a")},
	"pan": {"n": "Frying Pan", "p": 100, "k": "melee", "dmg": [40, 60], "rate": 0.68, "reach": 2.2, "force": 9.0, "lethal": false, "breaks": true, "lvl": 3, "c": Color("3a3d42")},
	"machete": {"n": "Machete", "p": 250, "k": "melee", "dmg": [50, 80], "rate": 0.55, "reach": 2.3, "force": 6.0, "lethal": true, "sharp": true, "lvl": 12, "c": Color("b9c2c9")},
	"revolver": {"n": "Revolver", "p": 1000, "k": "gun", "dmg": [60, 60], "head": 1.75, "rate": 0.55, "mag": 6, "ammo": "ammo_rev", "reload": 2.4, "spread": 1.1, "recoil": 5.0, "force": 7.0, "lethal": true, "lvl": 17, "c": Color("6b7178"), "snd": "shot_rev"},
	"m1911": {"n": "M1911", "p": 2500, "k": "gun", "dmg": [60, 60], "head": 1.75, "rate": 0.17, "mag": 7, "ammo": "ammo_pis", "reload": 1.5, "spread": 1.5, "recoil": 3.0, "force": 5.0, "lethal": true, "lvl": 25, "c": Color("3b4048"), "snd": "shot_pis"},
	"gold1911": {"n": "Golden M1911", "p": 25000, "k": "gun", "dmg": [60, 60], "head": 1.75, "rate": 0.15, "mag": 7, "ammo": "ammo_pis", "reload": 1.3, "spread": 0.6, "recoil": 2.6, "force": 9.0, "lethal": true, "lvl": 30, "c": Color("ffcb3c"), "snd": "shot_pis"},
	"shotgun": {"n": "Pump Shotgun", "p": 7500, "k": "gun", "dmg": [25, 25], "head": 1.5, "rate": 0.9, "mag": 5, "ammo": "ammo_sho", "reload": 0.5, "shells": true, "pellets": 8, "spread": 4.0, "recoil": 8.0, "force": 12.0, "lethal": true, "lvl": 35, "c": Color("5a3d28"), "snd": "shot_sho"},
}

const BOARDS := {
	"board1": {"n": "Splinter Board", "p": 75, "spd": 9.0, "lvl": 0, "c": Color("a3784a")},
	"board2": {"n": "Street Board", "p": 250, "spd": 11.0, "lvl": 3, "c": Color("ffcb3c")},
	"board3": {"n": "Cruiser", "p": 500, "spd": 12.5, "lvl": 8, "c": Color("3fa7a0")},
	"board4": {"n": "Featherweight", "p": 500, "spd": 13.0, "lvl": 8, "jump": 1.4, "c": Color("ff6f91")},
	"board5": {"n": "Solid Gold Board", "p": 1500, "spd": 14.5, "lvl": 15, "jump": 1.2, "c": Color("ffd24a")},
}

const VEHICLES := {
	"rust": {"n": "Rustbucket", "p": 5000, "slots": 5, "spd": 17.0, "acc": 7.0, "len": 3.7, "h": 1.35, "c": Color("7aa05a"), "lvl": 8},
	"haul": {"n": "Haulmaster Van", "p": 9000, "slots": 16, "spd": 16.0, "acc": 5.5, "len": 4.9, "h": 2.1, "c": Color("e6e2d6"), "lvl": 12},
	"grunt": {"n": "Grunt Pickup", "p": 12000, "slots": 5, "spd": 19.0, "acc": 8.0, "len": 4.8, "h": 1.6, "c": Color("a83c32"), "lvl": 16},
	"moose": {"n": "Moose SUV", "p": 15000, "slots": 8, "spd": 20.0, "acc": 8.0, "len": 4.6, "h": 1.75, "c": Color("38546e"), "lvl": 20},
	"duchess": {"n": "Duchess", "p": 25000, "slots": 5, "spd": 23.0, "acc": 9.5, "len": 4.9, "h": 1.4, "c": Color("26262c"), "lvl": 28},
	"zapp": {"n": "Zapp GT", "p": 40000, "slots": 4, "spd": 29.0, "acc": 14.0, "len": 4.4, "h": 1.15, "c": Color("ff8a1f"), "lvl": 35},
}

# lot = [blockI, blockJ, quadrant]  quadrant: 0 NW, 1 NE, 2 SW, 3 SE
const PROPS := {
	"motel": {"n": "Motel Room", "p": 75, "lot": [1, 1, 3], "slots": 6, "staff": 0, "cars": 0, "stash": 10, "size": [9, 8], "bank": false},
	"sweat": {"n": "Sweatshop", "p": 800, "lot": [2, 6, 0], "slots": 10, "staff": 1, "cars": 0, "stash": 16, "size": [12, 10], "bank": false},
	"bungalow": {"n": "Bungalow", "p": 6000, "lot": [1, 6, 1], "slots": 16, "staff": 5, "cars": 1, "stash": 24, "size": [16, 13], "bank": true},
	"barn": {"n": "Barn", "p": 25000, "lot": [11, 1, 2], "slots": 24, "staff": 10, "cars": 2, "stash": 36, "size": [20, 16], "bank": true},
	"storage": {"n": "Lock-N-Leave Unit", "p": 5000, "lot": [0, 5, 1], "slots": 8, "staff": 3, "cars": 0, "stash": 20, "size": [11, 9], "bank": false},
	"office": {"n": "Sewer Office", "p": 10000, "lot": [-1, -1, 0], "at": Vector3(24, -40, -3), "slots": 10, "staff": 4, "cars": 0, "stash": 24, "size": [12, 10], "bank": false},
	"manor": {"n": "Marmaduke Manor", "p": 100000, "lot": [4, 0, 3], "slots": 34, "staff": 12, "cars": 3, "stash": 60, "size": [24, 18], "bank": true, "beat": true},
	"ware": {"n": "Docks Warehouse", "p": 50000, "lot": [11, 6, 2], "slots": 30, "staff": 12, "cars": 2, "stash": 48, "size": [22, 18], "bank": true},
}
const BIZ := {
	"laundromat": {"n": "Suds & Duds Laundromat", "p": 4000, "cap": 2000, "lot": [2, 2, 3], "c": Color("6fc3d6")},
	"post": {"n": "Harlow Bay Post Office", "p": 10000, "cap": 4000, "lot": [2, 7, 1], "c": Color("3f63a8")},
	"carwash": {"n": "Bubble Bay Car Wash", "p": 20000, "cap": 6000, "lot": [5, 7, 3], "c": Color("e86fa0")},
	"clinic": {"n": "Bay Wellness Clinic", "p": 80000, "cap": 10000, "lot": [4, 3, 1], "c": Color("d6322f")},
	"taco": {"n": "Taco Tornado", "p": 50000, "cap": 8000, "lot": [11, 2, 2], "c": Color("e8a13a")},
}
const SHOPS := {
	"hardware": {"n": "Nuts & Bolts Hardware", "who": "Gus", "lot": [2, 1, 2], "h": [360, 1080], "c": Color("c0522d"), "stock": ["soil1", "soil2", "soil3", "substrate", "fertilizer", "speed_grow", "growth_boost", "pot1", "pot2", "pot3", "light1", "light2", "light3", "sprinkler", "rack", "bed", "ac", "pack1", "grabber", "trash_bag", "spray", "shelf1", "shelf2", "closet1", "closet2", "safe", "bigsprink", "pourer", "spawn", "grain", "syringe", "toilet", "fern"]},
	"hardware2": {"n": "Handy Hands Hardware", "who": "Bev", "lot": [1, 7, 1], "h": [360, 1080], "c": Color("4a7f4a"), "stock": ["soil1", "soil2", "soil3", "substrate", "fertilizer", "speed_grow", "growth_boost", "pot1", "pot2", "pot3", "light1", "light2", "light3", "sprinkler", "rack", "bed", "ac", "pack1", "grabber", "trash_bag", "spray", "shelf1", "shelf2", "closet1", "closet2", "safe", "bigsprink", "pourer", "spawn", "grain", "syringe", "toilet", "fern"]},
	"gas": {"n": "Gulp 'n' Go", "who": "Randy", "lot": [2, 1, 3], "h": [0, 1700], "c": Color("e8632b"), "stock": ["@mixers", "baggie", "jar", "medkit", "burger", "trash_bag"]},
	"gas2": {"n": "Gulp 'n' Go Uptown", "who": "Sandy", "lot": [6, 2, 0], "h": [0, 1700], "c": Color("e8632b"), "stock": ["@mixers", "baggie", "jar", "medkit", "burger", "trash_bag"]},
	"skate": {"n": "Grind House Boards", "who": "Pogo", "lot": [2, 2, 0], "h": [480, 1200], "c": Color("7a4fc0"), "stock": ["board1", "board2", "board3", "board4", "board5"]},
	"pawn": {"n": "Second Chance Pawn", "who": "Mort", "lot": [2, 2, 1], "h": [480, 1200], "c": Color("b08d2e"), "stock": ["bat", "pan", "tv", "sewer_key", "@sell"]},
	"realty": {"n": "Rhonda's Realty", "who": "Rhonda", "lot": [5, 6, 1], "h": [480, 1200], "c": Color("2e8f8a"), "stock": ["@props"]},
	"auto": {"n": "Wheelie Good Autos", "who": "Chip", "lot": [10, 2, 3], "h": [480, 1200], "c": Color("d6322f"), "stock": ["@cars"]},
	"body": {"n": "The Dent Dentist", "who": "Lou", "lot": [6, 6, 3], "h": [360, 1200], "c": Color("5a6a7a"), "stock": ["@paint"]},
	"clothes": {"n": "Fancy Pants Boutique", "who": "Coco", "lot": [5, 1, 3], "h": [480, 1200], "c": Color("d67bb0"), "stock": ["@clothes"]},
	"barber": {"n": "Buzz Off Barbers", "who": "Snips", "lot": [6, 1, 2], "h": [480, 1200], "c": Color("e8e4da"), "stock": ["@hair"]},
	"tattoo": {"n": "Ink & Regret Tattoos", "who": "Needles", "lot": [3, 6, 1], "h": [600, 1440], "c": Color("8a2f3a"), "stock": ["@tattoo"]},
	"diner": {"n": "Greasy Gary's", "who": "Gary", "lot": [0, 1, 3], "h": [360, 1560], "c": Color("d6a03c"), "stock": ["burger", "coffee", "soup", "medkit"]},
	"fancy": {"n": "Monsieur Fromage", "who": "Fromage", "lot": [7, 2, 2], "h": [600, 1200], "c": Color("b08d2e"), "stock": ["art", "lava", "fern", "gclock", "juke", "arcade", "gtoilet", "goldbar"]},
	"night": {"n": "Night Market Warehouse", "who": "", "lot": [10, 6, 3], "h": [1080, 1680], "c": Color("50565e"), "stock": []},
}
const NIGHT_VENDORS := {
	"arms": {"n": "Dutch (Weapons)", "stock": ["bat", "machete", "revolver", "m1911", "gold1911", "shotgun", "ammo_rev", "ammo_pis", "ammo_sho", "barrel"]},
	"hire": {"n": "Philomena (Recruiter)", "stock": ["@staff"]},
	"lux": {"n": "Quill (High-End Gear)", "stock": ["mix1", "mix2", "pack2", "press", "chem", "oven", "cauldron", "light3"]},
}
const NIGHT_LVL := 9
const SUPPLIER := ["seed_swamp", "seed_hedge", "seed_purple", "seed_thunder", "spores", "blue_goo", "fizz_leaf"]
const DELIVERY := ["soil1", "soil2", "soil3", "substrate", "baggie", "jar", "fertilizer", "speed_grow", "growth_boost", "pot1", "pot2", "pot3", "pack1", "mix1"]

const STAFF := {
	"cleaner": {"n": "Cleaner", "wage": 100, "fee": 500, "c": Color("5bb8b0")},
	"botanist": {"n": "Botanist", "wage": 200, "fee": 1000, "c": Color("5da03c"), "max": 8},
	"handler": {"n": "Handler", "wage": 200, "fee": 1000, "c": Color("d9a05b"), "max": 5},
	"chemist": {"n": "Chemist", "wage": 300, "fee": 1500, "c": Color("8b5bb8"), "max": 4},
}
const DEALERS := {
	"fitz": {"n": "Fitz", "d": "north", "fee": 500, "lvl": 5},
	"marla": {"n": "Marla", "d": "west", "fee": 1000, "lvl": 8},
	"bruno": {"n": "Bruno", "d": "down", "fee": 2000, "lvl": 17},
	"dot": {"n": "Dot", "d": "docks", "fee": 3000, "lvl": 26},
	"kenji": {"n": "Kenji", "d": "burbs", "fee": 4000, "lvl": 36},
	"otis": {"n": "Otis", "d": "up", "fee": 5000, "lvl": 46},
}
const CUST_NAMES := {
	"north": ["Wendell", "Tammy Jo", "Big Phil", "Nadine", "Crispin", "Lorna", "Beau", "Dottie", "Earl", "Winona"],
	"west": ["Dale", "Peaches", "Vern", "Ruthie", "Skeeter", "Ximena", "Cooter", "Flo", "Jeb", "Rosalind"],
	"down": ["Gordon", "Priya", "Lars", "Yolanda", "Theo", "Bernice", "Marcel", "Agnes", "Desmond", "Keiko"],
	"docks": ["Salty Pete", "Magda", "Hook", "Ingrid", "Moe", "Oona", "Barnacle Bill", "Greta", "Sven", "Lola"],
	"burbs": ["Chad", "Karen-Ann", "Todd", "Melody", "Preston", "Ashleigh", "Brad", "Tiffani", "Coach Dan", "Meredith"],
	"up": ["Sir Nigel", "Genevieve", "Barnaby", "Clementine", "Rutherford", "Vivienne", "Percival", "Octavia", "Lord Pudding", "Beatrix"],
}
const DROPS := [
	{"n": "behind Nuts & Bolts", "lot": [2, 1, 2], "o": Vector3(-11, 0, 10)},
	{"n": "Westgate warehouse wall", "lot": [2, 6, 3], "o": Vector3(12, 0, -9)},
	{"n": "behind the chapel", "lot": [10, 7, 0], "o": Vector3(-10, 0, 11)},
	{"n": "under the west overpass", "lot": [1, 7, 2], "o": Vector3(-12, 0, 8)},
	{"n": "behind Gulp 'n' Go", "lot": [2, 1, 3], "o": Vector3(11, 0, 10)},
	{"n": "behind the diner in Northside", "lot": [0, 1, 3], "o": Vector3(-12, 0, -12)},
	{"n": "in the hedge at the Wellness Clinic", "lot": [4, 3, 1], "o": Vector3(12.5, 0, 12)},
	{"n": "behind Monsieur Fromage", "lot": [7, 2, 2], "o": Vector3(12, 0, -12)},
	{"n": "round the back of the casino", "lot": [7, 5, 2], "o": Vector3(-12.8, 0, -12)},
	{"n": "canal wall by the garage", "lot": [6, 7, 2], "o": Vector3(-11, 0, -11)},
]
const QUESTS := [
	{"t": "Buy the Motel Room ($75) at its door", "k": "own_motel", "xp": 40, "r": 50},
	{"t": "Open your phone and accept an order in Messages", "k": "accept", "xp": 30, "r": 0},
	{"t": "Meet the customer and hand over the goods", "k": "deal", "xp": 50, "r": 40},
	{"t": "Hand out a free sample to win a new customer", "k": "sample", "xp": 40, "r": 0},
	{"t": "Buy a pot and dirt at Nuts & Bolts Hardware", "k": "buy_pot1", "xp": 30, "r": 40},
	{"t": "Order seeds in the phone's Supplier app", "k": "supplier", "xp": 30, "r": 0},
	{"t": "Collect the shipment from the dead drop", "k": "drop", "xp": 40, "r": 0},
	{"t": "Place a pot in your room and plant a seed", "k": "plant", "xp": 40, "r": 30},
	{"t": "Water the plant and harvest it", "k": "harvest", "xp": 60, "r": 50},
	{"t": "Buy a Packing Table and package 5 units", "k": "pack5", "xp": 60, "r": 50},
	{"t": "Reach Hoodlum I and order a Mixing Station in the Delivery app", "k": "buy_mix1", "xp": 80, "r": 100},
	{"t": "Mix your first custom strain", "k": "mix", "xp": 100, "r": 100},
	{"t": "Hire a street dealer (find Fitz in Northside at night)", "k": "dealer", "xp": 120, "r": 200},
	{"t": "Buy the Sweatshop in Westgate", "k": "own_sweat", "xp": 150, "r": 300},
	{"t": "Deposit $1,000 at an ATM", "k": "dep1000", "xp": 100, "r": 0},
	{"t": "Buy the Bungalow", "k": "own_bungalow", "xp": 250, "r": 1000},
	{"t": "Hire an employee at the Night Market", "k": "hire", "xp": 200, "r": 500},
	{"t": "Buy a front business to launder cash", "k": "biz", "xp": 300, "r": 1000},
	{"t": "Survive a police raid", "k": "raid", "xp": 500, "r": 2500},
	{"t": "Buy spray paint and tag a graffiti wall", "k": "tag", "xp": 150, "r": 250},
	{"t": "Push the Marmaduke Boys out of Northside", "k": "clear_north", "xp": 400, "r": 1500},
	{"t": "Get a Sewer Key (Second Chance Pawn) and climb down a manhole", "k": "sewer", "xp": 200, "r": 500},
	{"t": "Win something at the Lucky Duck Casino", "k": "casino", "xp": 150, "r": 777},
	{"t": "Clear every district, then blow up Marmaduke Manor", "k": "beat", "xp": 3000, "r": 25000},
	{"t": "Own the Docks Warehouse", "k": "own_ware", "xp": 1000, "r": 10000},
]

# ---------------------------------------------------------------- casino, sewer, special customers
const CASINO := [7, 5, 2]
const MIKE := ["spores", "syringe", "grain", "substrate", "bed", "spawn", "ac"]
const GROUPS := {
	"drum": {"n": "The Drum Circle", "line": ["bot"], "love": ["foggy", "thought", "calorie", "sneaky"], "pay": 1.15, "q": 1, "say": ["Everything is connected, man.", "The bongos chose you.", "Barefoot is a mindset."], "shirt": ["c9983c", "4f8a5b", "bd7140", "6d5290"]},
	"hogs": {"n": "Thunder Hogs MC", "line": ["lab", "bot"], "love": ["spicy", "energizing", "electrifying", "athletic"], "pay": 1.25, "q": 2, "say": ["Nice moped. Kidding. No it isn't.", "The Hogs remember.", "Don't touch the bike."], "shirt": ["26262c", "33393f", "1f2024", "4a1f26"]},
	"yacht": {"n": "Bay Yacht Club", "line": ["lab", "fun", "bot"], "love": ["glowing", "bright_eyed", "anti_gravity", "ginger"], "pay": 1.6, "q": 3, "say": ["Is it locally sourced?", "Daddy owns the boat. The big one.", "Charge it. Oh. Cash. How rustic."], "shirt": ["e6e2d6", "c9d6da", "d97bb0", "5b8bd9"]},
	"mime": {"n": "The Traveling Mimes", "line": ["fun", "bot"], "love": ["shrinking", "long_faced", "sneaky", "balding"], "pay": 1.35, "q": 2, "say": ["...", "(trapped in a box)", "(walks against wind)"], "shirt": ["eef0ee", "26262c", "eef0ee", "26262c"]},
}
const TATTOOS := ["None", "Barbed Wire", "Stars", "Lightning", "Face Lines", "Flames"]
const TIPS := ["Crouch behind someone and you can pick their pocket, sweetie. Not that I ever did.", "Tag over the Marmaduke graffiti. Every wall you take hurts them.",
	"Deals in the rain pay ten percent extra. Umbrellas are for quitters.", "Plants want water and light. So do I.", "Put your good stuff in a Raid-Proof Safe. Cops can't crack them.",
	"The Supplier takes IOUs. Pay within five days or his nephews visit.", "Mushrooms grow wild in the sewers. Do not eat the glowing one. Actually, do.", "Special customers show up some afternoons. They buy big.",
	"See a ladder on a building? Climb it. Cops hate stairs.", "Assign customers to your dealers in the Dealers app. Delegate, dear."]

static func info(id: String) -> Dictionary:
	if ITEMS.has(id): return ITEMS[id]
	if MIXERS.has(id): return MIXERS[id]
	if STATIONS.has(id): return STATIONS[id]
	if WEAPONS.has(id): return WEAPONS[id]
	if BOARDS.has(id): return BOARDS[id]
	return {"n": id, "p": 0, "c": Color.GRAY}

static func kind(id: String) -> String:
	if id == "prod": return "prod"
	if MIXERS.has(id): return "mixer"
	if STATIONS.has(id): return "station"
	if WEAPONS.has(id): return "weapon"
	if BOARDS.has(id): return "board"
	return "item"

static func stack_max(id: String) -> int:
	match kind(id):
		"weapon", "board": return 1
		"station": return 10
	return 20

static func district(id: String) -> Dictionary:
	for d in DISTRICTS:
		if d.id == id: return d
	return DISTRICTS[0]

# World geometry helpers shared by the city builder, map and AI.
const S := 72.0
const COLS := 12
const ROWS := 8
const HX := 432.0
const HZ := 288.0
const D := 4                 # blocks along each side of a district
const OC := [1, 1, 2]        # where the original 2x2 heart of each district sits inside it
const OR := [1, 2]

static func heart(d: Dictionary) -> Vector2i:
	return Vector2i(d.c * D + OC[d.c], d.r * D + OR[d.r])

static func from_v1(p: Vector3) -> Vector3:
	## Saves from the small 6x4 town: keep people, cars and pins next to the same buildings.
	var i := clampi(int((p.x + 216.0) / S), 0, 5)
	var j := clampi(int((p.z + 144.0) / S), 0, 3)
	var old := Vector3(-216.0 + S * (i + 0.5), 0, -144.0 + S * (j + 0.5))
	return p - old + block_center(i / 2 * D + i % 2 + OC[i / 2], j / 2 * D + j % 2 + OR[j / 2])

static func block_center(i: int, j: int) -> Vector3:
	return Vector3(-HX + S * (i + 0.5), 0, -HZ + S * (j + 0.5))

static func lot_center(l: Array) -> Vector3:
	var k: int = l[2]
	return block_center(l[0], l[1]) + Vector3(-14.0 if k % 2 == 0 else 14.0, 0, -14.0 if k < 2 else 14.0)

static func lot_face(l: Array) -> float:
	return -1.0 if int(l[2]) < 2 else 1.0   # which Z direction the front looks at

static func district_at(p: Vector3) -> Dictionary:
	var c := clampi(int((p.x + HX) / (S * D)), 0, 2)
	var r := clampi(int((p.z + HZ) / (S * D)), 0, 1)
	for d in DISTRICTS:
		if d.c == c and d.r == r: return d
	return DISTRICTS[0]
