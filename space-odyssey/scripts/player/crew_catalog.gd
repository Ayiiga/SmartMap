extends RefCounted
## Standard and premium astronaut profiles in three mission roles.
## No runtime downloads, remote assets or external character licences.
const GROUPS: Dictionary = {
	"Flight Cadets": ["nambe", "ndaani", "mambooda", "abiola"],
	"Rocket Pilots": ["ayiiga", "atia", "mpoko", "yambilla"],
	"Science Explorers": ["zuuri", "wendkuoni", "delwende", "regina"]
}
const IDS: Array[String] = [
	"nambe", "ndaani", "mambooda", "abiola",
	"ayiiga", "atia", "mpoko", "yambilla",
	"zuuri", "wendkuoni", "delwende", "regina"
]
const PREMIUM_IDS: Array[String] = ["ama", "kwesi", "esi"]
const PREMIUM_BY_ROLE: Dictionary = {"Flight Cadets": "ama", "Rocket Pilots": "kwesi", "Science Explorers": "esi"}
const CREW: Dictionary = {
	"ama": {"name": "Ama", "role": "Flight Cadet", "price": 450, "suit": "effaff", "trim": "27b2a4", "boots": "1e5965", "visor": "173447", "tip": "White and teal pressure suit"},
	"kwesi": {"name": "Kwesi", "role": "Rocket Pilot", "price": 650, "suit": "6356b4", "trim": "f3bd63", "boots": "2d244a", "visor": "221e44", "tip": "Indigo and gold pressure suit"},
	"esi": {"name": "Esi", "role": "Science Explorer", "price": 600, "suit": "f2c19c", "trim": "b46843", "boots": "653c47", "visor": "3b2535", "tip": "Copper and ivory pressure suit"},
	"nambe": {"name": "Nambe", "role": "Flight Cadet", "suit": "dce8f0", "trim": "2787b8", "boots": "eea24e", "visor": "102941", "tip": "Blue-white suit"},
	"ndaani": {"name": "Ndaani", "role": "Flight Cadet", "suit": "f5ead6", "trim": "278a91", "boots": "8d6b53", "visor": "102941", "tip": "Cream-and-teal suit"},
	"mambooda": {"name": "Mambooda", "role": "Flight Cadet", "suit": "b5dbf2", "trim": "d77f30", "boots": "775c57", "visor": "102941", "tip": "Sky-blue suit"},
	"abiola": {"name": "Abiola", "role": "Flight Cadet", "suit": "dfd4f6", "trim": "275cb8", "boots": "b78857", "visor": "102941", "tip": "Lilac suit"},
	"ayiiga": {"name": "Ayiiga", "role": "Rocket Pilot", "suit": "f1b459", "trim": "314b67", "boots": "b55b36", "visor": "142436", "tip": "Orange pilot suit"},
	"atia": {"name": "Atia", "role": "Rocket Pilot", "suit": "cf6950", "trim": "eec66b", "boots": "523f4d", "visor": "142436", "tip": "Copper pilot suit"},
	"mpoko": {"name": "Mpoko", "role": "Rocket Pilot", "suit": "e6d08f", "trim": "54778d", "boots": "5d647a", "visor": "142436", "tip": "Gold pilot suit"},
	"yambilla": {"name": "Yambilla", "role": "Rocket Pilot", "suit": "abb2bf", "trim": "eb7c47", "boots": "293d51", "visor": "142436", "tip": "Steel pilot suit"},
	"zuuri": {"name": "Zuuri", "role": "Science Explorer", "suit": "bd9de5", "trim": "1ba4a4", "boots": "597acc", "visor": "211c42", "tip": "Violet research suit"},
	"wendkuoni": {"name": "Wendkuoni", "role": "Science Explorer", "suit": "caeee6", "trim": "7153a4", "boots": "536584", "visor": "211c42", "tip": "Mint research suit"},
	"delwende": {"name": "Delwende", "role": "Science Explorer", "suit": "e4a5c3", "trim": "528eac", "boots": "584d6b", "visor": "211c42", "tip": "Rose research suit"},
	"regina": {"name": "Regina", "role": "Science Explorer", "suit": "f4ebf1", "trim": "b86c8f", "boots": "67566d", "visor": "211c42", "tip": "White research suit"}
}
const LEGACY_NAMES: Dictionary = {"nova": "nambe", "kofi": "ayiiga", "zuri": "zuuri"}

static func normalize_id(crew_id: String) -> String:
	var canonical: String = str(LEGACY_NAMES.get(crew_id.to_lower(), crew_id.to_lower()))
	return canonical if CREW.has(canonical) else "nambe"

static func profile_for(crew_id: String) -> Dictionary:
	return CREW[normalize_id(crew_id)]

static func members(role: String) -> Array:
	return GROUPS.get(role, []) + [PREMIUM_BY_ROLE[role]] if PREMIUM_BY_ROLE.has(role) else []

static func price(crew_id: String) -> int:
	return int(CREW.get(crew_id, {}).get("price", 0))

static func eva_tint(crew_id: String) -> Color:
	return Color.WHITE.lerp(Color(profile_for(crew_id)["trim"]), 0.26) if crew_id in PREMIUM_IDS else Color.WHITE

static func portrait(crew_id: String) -> Texture2D:
	var tile := AtlasTexture.new()
	var premium: int = PREMIUM_IDS.find(crew_id)
	if premium >= 0:
		tile.atlas = load("res://assets/textures/premium-crew.webp") as Texture2D
		var width: float = tile.atlas.get_width() / 3.0
		tile.region = Rect2(premium * width, 0, width, tile.atlas.get_height())
	else:
		tile.atlas = load("res://assets/textures/crew-portraits.webp") as Texture2D
		var slot: int = maxi(0, IDS.find(crew_id))
		tile.region = Rect2((slot % 4) * 100, floori(float(slot) / 4.0) * 100, 100, 100)
	tile.filter_clip = true
	return tile
