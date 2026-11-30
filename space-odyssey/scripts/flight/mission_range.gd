extends RefCounted
## Offline reference routes. The Moon uses NASA's mean distance. Planetary
## legs use an illustrative Earth/body alignment based on mean orbital radii.
## NASA Solar System Data: https://science.nasa.gov/wp-content/uploads/2023/09/voyagescalemodelss.pdf
## NASA Moon Facts: https://science.nasa.gov/moon/facts/
## Flybys use authored path lengths rather than claiming a live ephemeris.
const ROUTE_KM: Dictionary = {
	"moon": 384400, "mars": 78300000, "ceres": 269000000,
	"jupiter": 629000000, "europa": 629000000,
	"saturn": 1284400000, "titan": 1284400000,
	"neptune": 4345400000, "kuiper": 5720400000,
}
const FLYBY_KM: Dictionary = {
	"jupiter": 90000, "saturn": 75000, "neptune": 32000, "kuiper": 20000,
}
const ORBIT_ENTRY_M: int = 120000

static func route(target: String, progress: float) -> String:
	var length_km: int = ROUTE_KM[target]
	var covered: int = roundi(length_km * clampf(progress / 100.0, 0.0, 1.0))
	return "COVERED %s km\nLEFT %s km" % [grouped(covered), grouped(length_km - covered)]

static func ascent(altitude: float) -> String:
	var covered: int = roundi(clampf(altitude, 0.0, ORBIT_ENTRY_M))
	return "CLIMBED %s m\nTO ORBIT %s m" % [grouped(covered), grouped(ORBIT_ENTRY_M - covered)]

static func local_range(distance_m: float, from_m: float) -> String:
	var left: int = roundi(clampf(distance_m, 0.0, from_m))
	return "COVERED %s m\nLEFT %s m" % [grouped(roundi(from_m) - left), grouped(left)]

static func flyby(target: String, traveled: float, position: float, waypoint: float) -> String:
	var km_per_unit: float = FLYBY_KM[target] / 100.0
	return "FLOWN %s km\nNEXT %s km" % [grouped(roundi(traveled * km_per_unit)), grouped(roundi(absf(waypoint - position) * km_per_unit))]

static func grouped(value: int) -> String:
	var digits: String = str(value)
	var result: String = ""
	for index: int in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			result += ","
		result += digits[index]
	return result

static func orbit_marker(target: String, caption: String, waypoint: float, position: float) -> String:
	var gap: float = waypoint - position
	if absf(gap) <= 9.0:
		return "%s · IN SCAN RANGE" % caption
	var km: int = roundi(absf(gap) * FLYBY_KM[target] / 100.0)
	return "%s %s · %s km" % ["→" if gap > 0.0 else "←", caption, grouped(km)]
