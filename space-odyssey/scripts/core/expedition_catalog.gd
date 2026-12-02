extends RefCounted
## Local discovery catalog. Negative image cells use the orbital survey emblem.
const DESTINATIONS: Array[String] = ["mars", "mercury", "venus", "europa", "jupiter", "saturn", "titan", "uranus", "neptune", "ceres", "pluto", "kuiper", "arrokoth", "io", "ganymede", "enceladus", "triton", "charon"]
const FLYBY_PREREQUISITES: Dictionary = {
	"io": "jupiter", "ganymede": "jupiter", "enceladus": "saturn",
	"triton": "neptune", "charon": "pluto",
}
const SURFACE_DESTINATIONS: Array[String] = ["moon", "mars", "europa", "titan", "ceres"]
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
	"mercury": [
		["Caloris basin mosaic", "IMAGE BASIN", "Impact ejecta and later volcanic plains tell different parts of the basin’s history.", -1],
		["Scarp profile", "MAP SCARP", "Long scarps formed as Mercury’s interior cooled and contracted.", -1],
		["Polar radar survey", "SCAN POLAR CRATERS", "Permanently shadowed craters hold water ice.", -1],
	],
	"venus": [
		["Cloud circulation map", "TRACK CLOUDS", "Cloud tracking reveals how quickly the atmosphere circulates.", -1],
		["Volcanic radar map", "SCAN VOLCANIC PLAIN", "Radar can map the surface beneath the cloud cover.", -1],
		["Sulfur dioxide spectrum", "READ SPECTRUM", "Spectroscopy can help trace sulfur dioxide above the clouds.", -1],
	],
	"uranus": [
		["Tilted pole mosaic", "IMAGE POLE", "Uranus rotates with its axis tipped close to the plane of its orbit.", -1],
		["Dark ring profile", "SCAN RINGS", "The narrow rings can be mapped as they pass in front of stars.", -1],
		["Methane absorption scan", "READ SPECTRUM", "Methane absorption contributes to the blue-green appearance.", -1],
	],
	"pluto": [
		["Sputnik Planitia mosaic", "MAP ICE PLAIN", "Nitrogen ice fills a broad basin within Pluto’s bright heart.", -1],
		["Layered haze profile", "IMAGE LIMB", "Backlighting reveals layers high above the surface.", -1],
		["Water-ice mountain survey", "SCAN MOUNTAINS", "Water ice can act as solid bedrock at Pluto’s temperatures.", -1],
	],
	"arrokoth": [
		["Contact binary mosaic", "IMAGE LOBES", "Arrokoth’s two lobes make it a contact binary.", -1],
		["Neck reflectance map", "SCAN NECK", "The brighter neck joins the two lobes.", -1],
		["Methanol ice spectrum", "READ SPECTRUM", "New Horizons observed spectral evidence for methanol on Arrokoth.", -1],
	],
	"io": [
		["Volcanic plume survey", "TRACK PLUME", "Io is the most volcanically active world in the Solar System.", -1],
		["Sulfur deposit mosaic", "MAP SULFUR", "Sulfur compounds help give Io its distinctive colours.", -1],
		["Lava lake heat map", "SCAN HOT SPOT", "Infrared measurements reveal active volcanic hot spots.", -1],
	],
	"ganymede": [
		["Grooved terrain mosaic", "MAP GROOVES", "Long grooves cross parts of Ganymede’s icy surface.", -1],
		["Impact crater profile", "SCAN CRATER", "Older regions preserve abundant impact craters.", -1],
		["Auroral belt survey", "IMAGE AURORA", "Ganymede has its own magnetic field and auroras.", -1],
	],
	"enceladus": [
		["Tiger stripe map", "MAP FRACTURES", "Long fractures mark Enceladus’s south polar region.", -1],
		["Ice plume survey", "TRACK JETS", "Water vapour and ice escape through south polar fractures.", -1],
		["Plume composition scan", "READ SPECTRUM", "Salt-bearing ice grains offer clues about the ocean beneath the crust.", -1],
	],
	"triton": [
		["Cantaloupe terrain map", "MAP RIDGES", "Triton has a distinctive dimpled landscape nicknamed cantaloupe terrain.", -1],
		["Polar cap mosaic", "IMAGE POLAR CAP", "Frozen nitrogen covers much of Triton’s bright southern polar region.", -1],
		["Dark geyser streak survey", "SCAN PLUMES", "Voyager 2 saw active plumes above Triton’s surface.", -1],
	],
	"charon": [
		["Mordor Macula mosaic", "IMAGE RED POLE", "Charon’s broad north polar region has a reddish hue.", -1],
		["Serenity Chasma map", "MAP CANYON", "Large canyons cut across Charon’s surface.", -1],
		["Water-ice spectrum", "READ SPECTRUM", "Water ice is a major component of Charon’s surface.", -1],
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

static func rarity(index: int) -> String:
	return ["COMMON", "UNCOMMON", "RARE"][index]

static func texture(target: String, index: int) -> Texture2D:
	var cell: int = int(discovery(target, index)[3])
	if cell < 0:
		var scan_image: String = "res://assets/textures/nasa-%s.webp" % target
		if ResourceLoader.exists(scan_image):
			return load(scan_image) as Texture2D
		return load("res://assets/textures/gigaorbit-icon.webp") as Texture2D
	var sheet: Texture2D = load("res://assets/textures/expedition-specimens.webp") as Texture2D
	var tile: Vector2 = sheet.get_size() / Vector2(4, 3)
	var icon: AtlasTexture = AtlasTexture.new()
	icon.atlas = sheet
	icon.region = Rect2(Vector2(cell % 4, floori(cell / 4.0)) * tile, tile)
	icon.filter_clip = true
	return icon
