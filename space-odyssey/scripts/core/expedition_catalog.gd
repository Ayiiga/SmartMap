extends RefCounted
## Local discovery catalog. Negative image cells use the orbital survey emblem.
const DESTINATIONS: Array[String] = ["mars", "europa", "jupiter", "saturn", "titan", "neptune", "ceres", "kuiper"]
const RECORDS: Dictionary = {
	"moon": [
		["Lunar basalt", "USE TONGS", "Dark lava rock records ancient volcanic activity.", 0],
		["Anorthosite", "LIFT SPECIMEN", "This pale rock is common in the lunar highlands.", 1],
		["Layered dust core", "DRIVE CORE TUBE", "A core preserves the order of the dust layers.", 2],
	],
	"mars": [
		["Hematite grains", "SCOOP GRAINS", "Iron minerals help give the Martian surface its rust tones.", 3],
		["Pale mineral vein", "SCAN VEIN", "Minerals can accumulate where fluids once passed through cracks.", 4],
		["Layered rock core", "DRILL CORE", "A core shows the layers in the order they formed.", 5],
	],
	"europa": [
		["Blue ice shard", "LIFT ICE", "Europa has a fractured water-ice surface.", 6],
		["Salt-streaked core", "THERMAL DRILL", "A core can preserve material deposited among layers of ice.", 7],
		["Fracture survey", "MAP FRACTURE", "A surface survey records the shape and direction of the cracks.", -1],
	],
	"titan": [
		["Amber dune grains", "SCOOP DUNE", "Titan's dunes contain organic-rich grains.", 8],
		["Lake sample", "DEPLOY PROBE", "Titan's lakes contain liquid hydrocarbons.", 9],
		["Shoreline survey", "MAP SHORE", "Mapping a shore helps track where liquid meets solid ground.", -1],
	],
	"jupiter": [
		["Cloud belt mosaic", "IMAGE BELT", "Cloud bands trace circulation in Jupiter's atmosphere.", -1],
		["Storm survey", "SCAN STORM", "The Great Red Spot is a long-lived storm.", -1],
		["Auroral reading", "RECORD AURORA", "Auroral light traces charged particles near the poles.", -1],
	],
	"saturn": [
		["Ring particle scan", "SCAN RINGS", "Saturn's rings contain abundant water ice.", -1],
		["Ring gap survey", "IMAGE RING GAP", "Moons can influence gaps and edges in the rings.", -1],
		["Polar cloud map", "MAP CLOUDS", "Saturn has a hexagonal jet stream near its north pole.", -1],
	],
	"neptune": [
		["Methane spectrum", "RECORD SPECTRUM", "Methane absorbs red wavelengths in Neptune's atmosphere.", -1],
		["Wind track", "TRACK CLOUD", "Moving clouds let scientists estimate wind speeds.", -1],
		["Ring arc image", "IMAGE RING ARC", "Neptune's faint rings contain brighter arcs.", -1],
	],
	"ceres": [
		["Bright salt crust", "LIFT CRUST", "Bright deposits in Occator crater contain salts.", 10],
		["Dark regolith", "SCOOP REGOLITH", "Loose grains cover much of the cratered surface.", 0],
		["Occator panorama", "IMAGE CRATER", "A panorama records where the bright deposits sit within the crater.", -1],
	],
	"kuiper": [
		["Icy body survey", "IMAGE ICY BODY", "The Kuiper Belt contains small icy worlds beyond Neptune.", 11],
		["Surface spectrum", "RECORD SPECTRUM", "Spectra help distinguish ices and other surface materials.", -1],
		["Companion search", "SCAN FIELD", "Repeated images can reveal faint objects moving together.", -1],
	],
}

static func title(target: String) -> String:
	return "Kuiper Belt" if target == "kuiper" else target.capitalize()

static func discovery(target: String, index: int) -> Array:
	return RECORDS[target][index]

static func texture(target: String, index: int) -> Texture2D:
	var cell: int = int(discovery(target, index)[3])
	if cell < 0:
		return load("res://assets/textures/gigaorbit-icon.webp") as Texture2D
	var sheet: Texture2D = load("res://assets/textures/expedition-specimens.webp") as Texture2D
	var tile: Vector2 = sheet.get_size() / Vector2(4, 3)
	var icon: AtlasTexture = AtlasTexture.new()
	icon.atlas = sheet
	icon.region = Rect2(Vector2(cell % 4, floori(cell / 4.0)) * tile, tile)
	icon.filter_clip = true
	return icon
