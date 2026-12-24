class_name ShowcaseSunMoon
## Where the sun and the moon stand for a time (Unix seconds, UTC) and a place: the low-precision formulas of the
## Astronomical Almanac, good to a few hundredths of a degree for the sun and about 0.3° for the moon between 1950
## and 2050. No data files, no network.


## Sun as (azimuth from north, elevation) in degrees, with refraction.
static func sun(unix: float, latitude: float, longitude: float) -> Vector2:
	var p := _sun_ecliptic(unix)
	return _horizontal(p, 0.0, unix, latitude, longitude)


## Moon as (azimuth from north, elevation) in degrees, seen from the surface.
static func moon(unix: float, latitude: float, longitude: float) -> Vector2:
	var p := _moon_ecliptic(unix)
	var h := _horizontal(p.x, p.y, unix, latitude, longitude, false)
	h.y -= 0.951 * cos(deg_to_rad(h.y))  # parallax: the observer is not at the Earth's centre
	return Vector2(h.x, h.y + refraction(h.y))


## Lit share of the moon's disc, 0 (new) to 1 (full).
static func moon_phase(unix: float) -> float:
	var m := _moon_ecliptic(unix)
	var d := deg_to_rad(m.x - _sun_ecliptic(unix))
	return (1.0 - cos(d) * cos(deg_to_rad(m.y))) * 0.5


## Sunrise and sunset (Unix seconds) of the day that starts at `midnight`; NAN where the sun does not cross.
static func rise_set(midnight: float, latitude: float, longitude: float) -> Vector2:
	var out := Vector2(NAN, NAN)
	var before := sun(midnight, latitude, longitude).y + 0.27
	for minute in range(10, 1441, 10):
		var now := sun(midnight + minute * 60.0, latitude, longitude).y + 0.27  # upper edge of the disc
		if before < 0.0 and now >= 0.0:
			out.x = minute - 10.0 * now / (now - before)
		elif before >= 0.0 and now < 0.0:
			out.y = minute - 10.0 * now / (now - before)
		before = now
	return out * 60.0  # seconds after midnight: a Vector2 cannot hold Unix seconds exactly


## Unit vector towards (azimuth, elevation) in the scene: x east, y up, z south.
static func direction(azimuth_elevation: Vector2) -> Vector3:
	var az := deg_to_rad(azimuth_elevation.x)
	var el := deg_to_rad(azimuth_elevation.y)
	return Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))


static func refraction(elevation: float) -> float:
	if elevation < -1.0:
		return 0.0
	return 1.02 / tan(deg_to_rad(elevation + 10.3 / (elevation + 5.11))) / 60.0


static func _days(unix: float) -> float:
	return unix / 86400.0 + 2440587.5 - 2451545.0


static func _sun_ecliptic(unix: float) -> float:
	var d := _days(unix)
	var g := deg_to_rad(fposmod(357.528 + 0.9856003 * d, 360.0))
	return fposmod(280.460 + 0.9856474 * d + 1.915 * sin(g) + 0.020 * sin(2.0 * g), 360.0)


static func _moon_ecliptic(unix: float) -> Vector2:
	var t := _days(unix) / 36525.0
	var lon := 218.32 + 481267.881 * t
	for term: Array in [[6.29, 135.0, 477198.87], [-1.27, 259.3, -413335.36], [0.66, 235.7, 890534.22],
			[0.21, 269.9, 954397.74], [-0.19, 357.5, 35999.05], [-0.11, 186.5, 966404.03]]:
		lon += term[0] * sin(deg_to_rad(fposmod(term[1] + term[2] * t, 360.0)))
	var lat := 0.0
	for term: Array in [[5.13, 93.3, 483202.02], [0.28, 228.2, 960400.89], [-0.28, 318.3, 6003.15],
			[-0.17, 217.6, -407332.21]]:
		lat += term[0] * sin(deg_to_rad(fposmod(term[1] + term[2] * t, 360.0)))
	return Vector2(fposmod(lon, 360.0), lat)


static func _horizontal(ecliptic_lon: float, ecliptic_lat: float, unix: float, latitude: float, longitude: float,
		refract := true) -> Vector2:
	var d := _days(unix)
	var eps := deg_to_rad(23.439 - 0.0000004 * d)
	var l := deg_to_rad(ecliptic_lon)
	var b := deg_to_rad(ecliptic_lat)
	var ra := atan2(sin(l) * cos(eps) - tan(b) * sin(eps), cos(l))
	var dec := asin(sin(b) * cos(eps) + cos(b) * sin(eps) * sin(l))
	var hour := deg_to_rad(fposmod(280.46061837 + 360.98564736629 * d + longitude, 360.0)) - ra
	var phi := deg_to_rad(latitude)
	var el := rad_to_deg(asin(sin(phi) * sin(dec) + cos(phi) * cos(dec) * cos(hour)))
	var az := rad_to_deg(atan2(-sin(hour) * cos(dec), sin(dec) * cos(phi) - cos(dec) * sin(phi) * cos(hour)))
	return Vector2(fposmod(az, 360.0), el + (refraction(el) if refract else 0.0))
