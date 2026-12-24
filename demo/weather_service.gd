class_name ShowcaseWeatherService
extends Node
## Fetches the latest METAR and TAF of an airport from the Aviation Weather Center of the US National Weather Service
## (public domain, no key, no account). Nothing is requested until refresh() is called; the last reports are kept in
## user://, so a restart without a network still has them.

signal updated

const URL := "https://aviationweather.gov/api/data/metar?ids=%s&format=raw&taf=true"
const CACHE := "user://weather_%s.txt"
## Reports come every half hour.
const REFRESH := 900.0
## A METAR stands for the time around it.
const METAR_SPAN := 5400.0

var station := "LTFJ"
var metar := ""
var taf := ""
var error := ""
var _request: HTTPRequest
var _next := 0.0


func _ready() -> void:
	_request = HTTPRequest.new()
	_request.timeout = 25.0
	_request.request_completed.connect(_on_completed)
	add_child(_request)
	if FileAccess.file_exists(CACHE % station):
		read_reports(FileAccess.get_file_as_string(CACHE % station))


func is_busy() -> bool:
	return _request.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED


## Asks for new reports unless the last ones are fresh.
func refresh() -> void:
	if is_busy() or Time.get_unix_time_from_system() < _next:
		return
	_next = Time.get_unix_time_from_system() + 60.0  # after a failure
	if _request.request(URL % station, ["User-Agent: godot-sim-demo"]) != OK:
		error = "no network"
		updated.emit()


## The weather at `at`: [ShowcaseWeather, where it comes from], or [null, why not].
func weather_at(at: float) -> Array:
	if not metar.is_empty():
		var w := ShowcaseWeather.from_metar(metar, Time.get_unix_time_from_system())
		if w and absf(at - w.time) <= METAR_SPAN:
			return [w, "observed, METAR %s" % station]
	if not taf.is_empty():
		var span := ShowcaseWeather.taf_span(taf, Time.get_unix_time_from_system())
		if span.size() == 2 and at >= span[0] and at < span[1]:
			var w := ShowcaseWeather.from_taf(taf, at)
			if w:
				return [w, "forecast, TAF %s" % station]
	if metar.is_empty() and taf.is_empty():
		return [null, "loading ..." if is_busy() else "no reports (%s)" % (error if error != "" else "not loaded")]
	return [null, "no report or forecast for this time"]


func read_reports(text: String) -> void:
	metar = ""
	taf = ""
	var lines := PackedStringArray()
	for line in text.split("\n"):  # a TAF goes on in indented lines
		if line.begins_with(" ") and not lines.is_empty():
			lines[-1] += " " + line.strip_edges()
		elif not line.strip_edges().is_empty():
			lines.append(line.strip_edges())
	for line in lines:
		if line.begins_with("TAF"):
			taf = line if taf.is_empty() else taf
		elif line.contains(station) and metar.is_empty():
			metar = line


func _on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		error = "no network"
	elif code != 200:
		error = "server answered %d" % code
	else:
		var text := body.get_string_from_utf8()
		if text.contains(station):
			error = ""
			_next = Time.get_unix_time_from_system() + REFRESH
			read_reports(text)
			var file := FileAccess.open(CACHE % station, FileAccess.WRITE)
			if file:
				file.store_string(text)
		else:
			error = "no reports for %s" % station
	updated.emit()
