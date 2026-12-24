extends SceneTree
## Tests of the sun, moon and weather report code: <godot> --headless --path . -s tests/test_conditions.gd

var _failed := 0
var _count := 0


func _init() -> void:
	_sun_and_moon()
	_metar()
	_taf()
	_presets()
	print("conditions: %d checks, %d failed" % [_count, _failed])
	quit(1 if _failed else 0)


func _ok(condition: bool, what: String) -> void:
	_count += 1
	if not condition:
		_failed += 1
		printerr("FAILED ", what)


func _near(a: float, b: float, tolerance: float, what: String) -> void:
	_ok(absf(a - b) <= tolerance, "%s: %f, expected %f" % [what, a, b])


func _utc(text: String) -> float:
	return float(Time.get_unix_time_from_datetime_string(text))


## Against PyEphem (tools/sun_moon_golden.py), as angles on the sky.
func _sun_and_moon() -> void:
	var worst := Vector3.ZERO
	for r: Array in JSON.parse_string(FileAccess.get_file_as_string("res://tests/sun_moon.json")):
		var sun := ShowcaseSunMoon.direction(ShowcaseSunMoon.sun(r[0], r[1], r[2]))
		var moon := ShowcaseSunMoon.direction(ShowcaseSunMoon.moon(r[0], r[1], r[2]))
		# Just below the horizon the reference has no refraction, ours has (it is what lifts the sun into view).
		if r[4] > 0.0 or r[4] < -1.0:
			worst.x = maxf(worst.x, rad_to_deg(sun.angle_to(ShowcaseSunMoon.direction(Vector2(r[3], r[4])))))
		if r[6] > 0.0 or r[6] < -1.0:
			worst.y = maxf(worst.y, rad_to_deg(moon.angle_to(ShowcaseSunMoon.direction(Vector2(r[5], r[6])))))
		worst.z = maxf(worst.z, absf(ShowcaseSunMoon.moon_phase(r[0]) - r[7]))
	print("largest difference: sun %.3f°, moon %.3f°, lit share %.3f" % [worst.x, worst.y, worst.z])
	_near(ShowcaseSunMoon.refraction(0.0), 0.48, 0.02, "refraction at the horizon")
	_near(ShowcaseSunMoon.refraction(10.0), 0.09, 0.01, "refraction at 10°")
	var day := ShowcaseSunMoon.rise_set(_utc("2026-06-20T21:00:00"), 41.02, 29.05)  # 21 June, Istanbul (UTC+3)
	_near(day.x / 3600.0, 5.0 + 32.0 / 60.0, 0.05, "sunrise")
	_near(day.y / 3600.0, 20.0 + 39.0 / 60.0, 0.05, "sunset")
	_ok(is_nan(ShowcaseSunMoon.rise_set(_utc("2026-12-20T23:00:00"), 69.65, 18.96).x), "polar night")
	_ok(worst.x < 0.1, "sun position")
	_ok(worst.y < 0.6, "moon position")
	_ok(worst.z < 0.02, "moon phase")


func _metar() -> void:
	var near := _utc("2026-12-24T17:10:00")
	var w := ShowcaseWeather.from_metar("METAR LTFJ 241650Z 03011KT CAVOK 10/07 Q1014 NOSIG RMK RWY24R 01014KT", near)
	_near(w.time, _utc("2026-12-24T16:50:00"), 0.0, "time")
	_near(w.wind_from, 30.0, 0.0, "wind from")
	_near(w.wind, 11.0 * ShowcaseWeather.KT, 1e-4, "wind; not the runway wind in the remarks")
	_near(w.visibility, 10000.0, 0.0, "CAVOK visibility")
	_near(w.cover(), 0.0, 0.0, "CAVOK clouds")
	_near(w.temperature, 10.0, 0.0, "temperature")
	_near(w.pressure, 1014.0, 0.0, "pressure")
	w = ShowcaseWeather.from_metar("METAR LTFM 311650Z 35014G28KT 1600 0700S R35R/1300D BCFG BKN002 OVC022 M02/M04 Q0998",
			_utc("2027-01-01T01:00:00"))
	_near(w.time, _utc("2026-12-31T16:50:00"), 0.0, "time over the end of the month")
	_near(w.gust, 28.0 * ShowcaseWeather.KT, 1e-4, "gust")
	_near(w.visibility, 1600.0, 0.0, "visibility, not the directional minimum")
	_ok(w.fog and w.rain == 0.0, "fog patches")
	_near(w.cover(), 1.0, 0.0, "highest cover")
	_near(w.clouds[0].y, 61.0, 0.1, "cloud base")
	_near(w.temperature, -2.0, 0.0, "temperature below zero")
	w = ShowcaseWeather.from_metar("KJFK 241651Z VRB03KT 1/2SM +SN FZFG VV004 M01/M02 A2992", near)
	_ok(w.wind_variable and w.snow == 1.0 and w.fog, "variable wind, heavy snow, freezing fog")
	_near(w.visibility, 804.7, 0.1, "visibility in miles")
	_near(w.pressure, 1013.2, 0.1, "pressure in inches")
	w = ShowcaseWeather.from_metar("LTBA 241650Z 20005MPS 3000 -TSRA VCSH SCT020CB 15/14 Q1002=", near)
	_near(w.wind, 5.0, 0.0, "wind in m/s")
	_ok(w.thunder and is_equal_approx(w.rain, 0.35), "light thunderstorm rain")
	_ok(ShowcaseWeather.from_metar("<html>not a report</html>", near) == null, "no report")
	_ok(ShowcaseWeather.from_metar("", near) == null, "empty text")


func _taf() -> void:
	var taf := ("TAF LTFJ 241640Z 2418/2518 03009KT CAVOK BECMG 2420/2424 SCT035 BKN090 PROB40 2501/2505 1600 -RA BR "
			+ "SCT004 BKN020 TEMPO 2505/2509 4000 -RA BR SCT009 FM251200 18020G35KT 4000 RA OVC010")
	var span := ShowcaseWeather.taf_span(taf, _utc("2026-12-24T17:00:00"))
	_near(span[0], _utc("2026-12-24T18:00:00"), 0.0, "start")
	_near(span[1], _utc("2026-12-25T18:00:00"), 0.0, "end")
	_ok(ShowcaseWeather.from_taf(taf, _utc("2026-12-24T17:00:00")) == null, "before the forecast")
	_ok(ShowcaseWeather.from_taf(taf, _utc("2026-12-25T18:00:00")) == null, "after the forecast")
	var w := ShowcaseWeather.from_taf(taf, _utc("2026-12-24T21:00:00"))
	_near(w.cover(), 0.0, 0.0, "before the change is complete")
	w = ShowcaseWeather.from_taf(taf, _utc("2026-12-25T03:00:00"))
	_near(w.cover(), 0.75, 0.0, "BECMG clouds")
	_near(w.wind_from, 30.0, 0.0, "wind kept through BECMG")
	_ok(w.rain == 0.0 and w.visibility == 10000.0, "PROB and TEMPO not applied")
	w = ShowcaseWeather.from_taf(taf, _utc("2026-12-25T13:00:00"))
	_near(w.wind_from, 180.0, 0.0, "FM wind")
	_ok(w.rain > 0.5 and w.cover() == 1.0 and w.visibility == 4000.0, "FM weather")


func _presets() -> void:
	for name: String in ShowcaseWeather.PRESETS:
		_ok(ShowcaseWeather.preset(name).summary() != "", name)
	_ok(ShowcaseWeather.preset("Fog").fog and ShowcaseWeather.preset("Fog").visibility == 800.0, "fog preset")
	_ok(ShowcaseWeather.preset("Snow").snow > 0.0 and ShowcaseWeather.preset("Snow").temperature == -1.0, "snow preset")
	_ok(ShowcaseWeather.preset("Storm").thunder and ShowcaseWeather.preset("Storm").rain == 1.0, "storm preset")
