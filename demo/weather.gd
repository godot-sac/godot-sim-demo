class_name ShowcaseWeather
extends RefCounted
## Weather at one place and time, read from the text of an aviation report: a METAR (observation) or a TAF (forecast).
## Only what the showcase draws or flies in is kept: wind, visibility, clouds, precipitation, temperature, pressure.

const KT := 0.514444
const OKTAS := {"FEW": 2, "SCT": 4, "BKN": 6, "OVC": 8, "VV": 8}
const CLEAR := ["CAVOK", "NSC", "SKC", "CLR", "NCD"]
## A report that says "10 km or more" does not say how much more.
const FAR := 10000.0
## Weather to choose without a network, written as reports.
const PRESETS := {
	"Clear": "00000KT CAVOK 20/08 Q1020",
	"Fair": "00000KT 9999 SCT040 18/10 Q1018",
	"Overcast": "04012KT 9999 OVC030 12/08 Q1012",
	"Rain": "20016KT 5000 RA BKN015 OVC030 11/10 Q1004",
	"Storm": "21026G38KT 3000 +TSRA BKN012 OVC025 13/12 Q0996",
	"Fog": "00000KT 0800 FG VV002 07/07 Q1022",
	"Snow": "35012KT 2500 SN OVC020 M01/M02 Q1009",
}

var wind_from := 0.0  # degrees true
var wind_variable := false
var wind := 0.0  # m/s
var gust := 0.0  # m/s, 0: none reported
var visibility := FAR  # m
var clouds: Array[Vector2] = []  # (oktas, base in m above the station)
var rain := 0.0  # 0..1: light 0.35, moderate 0.65, heavy 1
var snow := 0.0
var fog := false
var thunder := false
var temperature := NAN  # °C
var pressure := NAN  # hPa
## Start of the observation, or of the part of the forecast in force (Unix seconds); 0 for a preset.
var time := 0.0

static var _wind_re := RegEx.create_from_string("^(\\d{3}|VRB)P?(\\d{2,3})(?:GP?(\\d{2,3}))?(KT|MPS)$")
static var _visibility_re := RegEx.create_from_string("^(\\d{4})(?:NDV)?$")
static var _miles_re := RegEx.create_from_string("^[PM]?(\\d+)(?:/(\\d+))?SM$")
static var _cloud_re := RegEx.create_from_string("^(FEW|SCT|BKN|OVC|VV)(\\d{3}|///)(?:CB|TCU|///)?$")
static var _temperature_re := RegEx.create_from_string("^(M?)(\\d{2})/(?:M?\\d{2}|//)?$")
static var _pressure_re := RegEx.create_from_string("^([QA])(\\d{4})$")
static var _phenomena_re := RegEx.create_from_string(
		"^(\\+|-|VC)?((?:MI|BC|PR|DR|BL|SH|TS|FZ)*)((?:DZ|RA|SN|SG|PL|GR|GS|UP|BR|FG|FU|VA|DU|SA|HZ|SQ)*)$")
static var _span_re := RegEx.create_from_string("^(\\d{2})(\\d{2})/(\\d{2})(\\d{2})$")
static var _issued_re := RegEx.create_from_string("^(\\d{2})(\\d{2})(\\d{2})Z$")
static var _from_re := RegEx.create_from_string("^FM(\\d{2})(\\d{2})(\\d{2})$")


static func preset(name: String) -> ShowcaseWeather:
	var w := ShowcaseWeather.new()
	w._read(PRESETS[name].split(" "))
	return w


## Reads a METAR; `near` is any time within two weeks of it (reports carry only the day of the month). Null if the
## text has no wind, visibility or cloud group.
static func from_metar(text: String, near: float) -> ShowcaseWeather:
	var tokens := PackedStringArray()
	var w := ShowcaseWeather.new()
	for token in text.strip_edges().trim_suffix("=").split(" ", false):
		if token in ["NOSIG", "RMK", "BECMG", "TEMPO"]:  # trend and remarks
			break
		var m := _issued_re.search(token)
		if m:
			w.time = _resolve(int(m.strings[1]), int(m.strings[2]), int(m.strings[3]), near)
		tokens.append(token)
	return w if w._read(tokens) > 0 else null


## The state a TAF forecasts for `at`; null outside its period. TEMPO and PROB groups (possible, passing changes) are
## not applied.
static func from_taf(text: String, at: float) -> ShowcaseWeather:
	var span := taf_span(text, at)
	if span.is_empty() or at < span[0] or at >= span[1]:
		return null
	var w := ShowcaseWeather.new()
	w.time = span[0]
	var group := PackedStringArray()
	var kind := "BASE"
	var start: float = span[0]
	var tokens := text.strip_edges().trim_suffix("=").split(" ", false)
	tokens.append("END")
	var in_body := false
	for i in tokens.size():
		var token := tokens[i]
		var from := _from_re.search(token)
		if token in ["BECMG", "TEMPO", "INTER", "END", "RMK"] or token.begins_with("PROB") or from:
			if kind in ["BASE", "FM", "BECMG"] and start <= at:
				if kind == "FM":
					w = ShowcaseWeather.new()
				w._read(group)
				w.time = start
			group = PackedStringArray()
			kind = "FM" if from else token
			if token in ["END", "RMK"]:
				break
			if from:
				start = _resolve(int(from.strings[1]), int(from.strings[2]), int(from.strings[3]), at)
			continue
		var s := _span_re.search(token)
		if s:
			if in_body and kind == "BECMG":  # in force from the end of the change
				start = _resolve(int(s.strings[3]), int(s.strings[4]), 0, at)
			in_body = true
			continue
		if in_body:
			group.append(token)
	return w


## [start, end] of a TAF's validity in Unix seconds, or empty.
static func taf_span(text: String, near: float) -> PackedFloat64Array:
	for token in text.split(" ", false):
		var s := _span_re.search(token)
		if s:
			return PackedFloat64Array([_resolve(int(s.strings[1]), int(s.strings[2]), 0, near),
					_resolve(int(s.strings[3]), int(s.strings[4]), 0, near)])
	return PackedFloat64Array()


## Share of the sky that is covered, 0..1.
func cover() -> float:
	var most := 0.0
	for c in clouds:
		most = maxf(most, c.x)
	return most / 8.0


func summary() -> String:
	var parts := PackedStringArray()
	if wind < 0.5:
		parts.append("calm")
	else:
		parts.append("wind %s %.0f%s kt" % ["variable" if wind_variable else "%03.0f°" % wind_from, wind / KT,
				" gusting %.0f" % (gust / KT) if gust > 0.0 else ""])
	parts.append("10 km+" if visibility >= FAR else "%.1f km" % (visibility / 1000.0))
	if thunder:
		parts.append("thunderstorm")
	if rain > 0.0:
		parts.append("light rain" if rain < 0.5 else "rain" if rain < 0.9 else "heavy rain")
	if snow > 0.0:
		parts.append("light snow" if snow < 0.5 else "snow")
	if fog:
		parts.append("fog")
	var c := cover()
	parts.append("clear sky" if c == 0.0 else "few clouds" if c < 0.4 else "scattered clouds" if c < 0.6
			else "broken clouds" if c < 0.9 else "overcast")
	if not is_nan(temperature):
		parts.append("%.0f °C" % temperature)
	return ", ".join(parts)


## Applies the groups to this state and returns how many of wind, visibility and clouds were given.
func _read(tokens: PackedStringArray) -> int:
	var given := {}
	for token in tokens:
		var m := _wind_re.search(token)
		if m:
			var unit := KT if m.strings[4] == "KT" else 1.0
			wind_variable = m.strings[1] == "VRB"
			wind_from = 0.0 if wind_variable else float(m.strings[1])
			wind = float(m.strings[2]) * unit
			gust = float(m.strings[3]) * unit if m.strings[3] != "" else 0.0
			given.wind = true
			continue
		if token in CLEAR:
			clouds.clear()
			given.clouds = true
			if token == "CAVOK":
				_no_phenomena()
				visibility = FAR
				given.visibility = true
			continue
		m = _visibility_re.search(token)
		if m:
			visibility = FAR if m.strings[1] == "9999" else maxf(float(m.strings[1]), 50.0)
			given.visibility = true
			continue
		m = _miles_re.search(token)
		if m:
			visibility = minf(float(m.strings[1]) / (float(m.strings[2]) if m.strings[2] != "" else 1.0) * 1609.34, FAR)
			given.visibility = true
			continue
		m = _cloud_re.search(token)
		if m:
			if not given.has("clouds"):
				clouds.clear()
			given.clouds = true
			clouds.append(Vector2(OKTAS[m.strings[1]], NAN if m.strings[2] == "///" else float(m.strings[2]) * 30.48))
			continue
		m = _temperature_re.search(token)
		if m:
			temperature = float(m.strings[2]) * (-1.0 if m.strings[1] == "M" else 1.0)
			continue
		m = _pressure_re.search(token)
		if m:
			pressure = float(m.strings[2]) * (1.0 if m.strings[1] == "Q" else 0.338639)
			continue
		if token == "NSW":
			_no_phenomena()
			continue
		m = _phenomena_re.search(token)
		if m and not (m.strings[2] + m.strings[3]).is_empty() and m.strings[1] != "VC":
			if not given.has("phenomena"):
				_no_phenomena()
			given.phenomena = true
			var strength := 0.35 if m.strings[1] == "-" else 1.0 if m.strings[1] == "+" else 0.65
			var falls := m.strings[3]
			thunder = thunder or m.strings[2].contains("TS")
			if falls.contains("RA") or falls.contains("DZ") or falls.contains("GR") or falls.contains("GS"):
				rain = strength
			if falls.contains("SN") or falls.contains("SG") or falls.contains("PL"):
				snow = strength
			fog = fog or falls.contains("FG")
	given.erase("phenomena")
	return given.size()


func _no_phenomena() -> void:
	rain = 0.0
	snow = 0.0
	fog = false
	thunder = false


## The time nearest to `near` with this day of the month and hour (24 is the end of the day).
static func _resolve(day: int, hour: int, minute: int, near: float) -> float:
	var midnight := floorf(near / 86400.0) * 86400.0
	for i in 32:
		var t := midnight + (i / 2 if i % 2 == 0 else -(i + 1) / 2) * 86400.0
		if Time.get_datetime_dict_from_unix_time(int(t)).day == day:
			return t + hour * 3600.0 + minute * 60.0
	return near
