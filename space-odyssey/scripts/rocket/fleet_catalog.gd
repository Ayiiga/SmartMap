extends RefCounted
## Permanent fleet unlocks. Bonuses apply to photographic campaign flights.
const STARTER: String = "pioneer"
const IDS: Array[String] = [STARTER, "swift", "atlas", "horizon"]
const MODELS: Dictionary = {
	STARTER: {"name": "Pioneer", "price": 0, "brief": "Balanced starter rocket", "ascent": 1.0, "fuel": 1.0, "hull": 1.0, "paint": "e4e9ee", "trim": "ba7745", "shape": 1.0},
	"swift": {"name": "Swift", "price": 650, "brief": "Teal scout · 12% more ascent acceleration", "ascent": 1.12, "fuel": 1.0, "hull": 1.0, "paint": "dcefe8", "trim": "27b4ae", "shape": 0.83, "stages": [209, 282, 282, 400, 182, 307]},
	"atlas": {"name": "Atlas Heavy", "price": 1200, "brief": "Copper heavy-lifter · 25% less hull damage on failed landings", "ascent": 1.0, "fuel": 1.0, "hull": 0.75, "paint": "657886", "trim": "ed915b", "shape": 1.18, "stages": [198, 290, 195, 200, 147, 341]},
	"horizon": {"name": "Horizon", "price": 1900, "brief": "Cobalt explorer · 20% less propellant during transfer", "ascent": 1.0, "fuel": 0.8, "hull": 1.0, "paint": "536fcd", "trim": "edc163", "shape": 0.93, "stages": [204, 291, 288, 350, 169, 321]},
}

static func entry(id: String) -> Dictionary:
	return MODELS.get(id, MODELS[STARTER])

static func portrait(id: String) -> Texture2D:
	if id == STARTER or id not in IDS:
		return load("res://assets/textures/heavy-lift-rocket.webp") as Texture2D
	var atlas: Texture2D = load("res://assets/textures/fleet-rockets.webp") as Texture2D
	var width: float = atlas.get_width() / 3.0
	var result := AtlasTexture.new()
	result.atlas = atlas
	result.region = Rect2((IDS.find(id) - 1) * width, 0, width, atlas.get_height())
	result.filter_clip = true
	return result
