class_name ShowcaseConditions
extends Node3D
## Date, time and weather of the scene. The clock runs with the simulation; the sun, the moon and the colours of the
## sky follow from it for the terrain's position. The weather is a preset, a report given as text, or real: the latest
## observation for now, the forecast for the hours it covers.

signal changed  # another day, time or weather was set, or new reports came

const LIVE := "Real"
const FALLBACK := "Fair"
## The time of day of the scene when none is chosen: a sunny early afternoon in autumn.
const DEFAULT_TIME := "2026-10-10T14:20:00"
## Istanbul has kept UTC+3 all year since 2016.
const UTC_OFFSET := 10800.0
const MAX_WIND := 20.0  # m/s: the UAV flies at about 38 m/s
const FALL_BOX := Vector3(16, 9, 16)

## By sun elevation in degrees: zenith, middle, horizon and light colour, light energy, energy of the sky's light.
const PALETTE := [
	[-18.0, Color(0.09, 0.12, 0.23), Color(0.13, 0.17, 0.29), Color(0.25, 0.25, 0.3), Color(1, 0.4, 0.2), 0.0, 4.2],
	[-9.0, Color(0.12, 0.18, 0.36), Color(0.22, 0.28, 0.45), Color(0.45, 0.37, 0.4), Color(1, 0.4, 0.2), 0.0, 3.0],
	[-3.0, Color(0.14, 0.24, 0.47), Color(0.4, 0.42, 0.57), Color(0.86, 0.58, 0.44), Color(1, 0.45, 0.2), 0.0, 1.6],
	[2.0, Color(0.16, 0.33, 0.6), Color(0.48, 0.57, 0.74), Color(0.97, 0.75, 0.54), Color(1, 0.62, 0.36), 0.75, 1.3],
	[10.0, Color(0.14, 0.33, 0.65), Color(0.4, 0.6, 0.83), Color(0.87, 0.85, 0.83), Color(1, 0.85, 0.68), 1.3, 1.2],
	[25.0, Color(0.13, 0.32, 0.66), Color(0.36, 0.59, 0.86), Color(0.76, 0.85, 0.93), Color(1, 0.96, 0.9), 1.55, 1.2],
]

var terrain: GeoTerrain
var aircraft: JSBSimAircraft
var service: ShowcaseWeatherService
var latitude := 0.0
var longitude := 0.0
## Unix seconds, UTC.
var time := 0.0
## LIVE, a name of ShowcaseWeather.PRESETS, or "Report" for a text given with --metar.
var source := FALLBACK
var weather := ShowcaseWeather.preset(FALLBACK)
## Where the weather comes from, for the display.
var origin := ""
var sun_elevation := 0.0

var _environment: Environment
var _sky: ShaderMaterial
var _light: DirectionalLight3D
var _rain: GPUParticles3D
var _snow: GPUParticles3D
var _applied := Vector3.ZERO
var _applied_live := 0.0
var _fallback := FALLBACK
var _camera_at := Vector3.INF


func setup(scene_terrain: GeoTerrain, environment: Environment, light: DirectionalLight3D, station: String) -> void:
	terrain = scene_terrain
	_environment = environment
	_sky = environment.sky.sky_material
	_light = light
	latitude = terrain.package.latitude
	longitude = terrain.package.longitude
	service = ShowcaseWeatherService.new()
	service.station = station
	service.updated.connect(func() -> void:
			if source == LIVE:
				_choose_live()
				_apply())
	add_child(service)
	if DisplayServer.get_name() != "headless":
		_rain = _fall(BoxMesh.new(), Vector3(0.012, 0.55, 0.012), Color(0.75, 0.82, 0.9, 0.35), 6000, 11.0)
		_snow = _fall(BoxMesh.new(), Vector3(0.035, 0.035, 0.035), Color(1, 1, 1, 0.9), 5000, 1.6)
	set_time(from_local(DEFAULT_TIME))


## Sets the time (Unix seconds, UTC); the weather follows if it is real.
func set_time(unix: float) -> void:
	time = unix
	if source == LIVE:
		_choose_live()
	_apply()
	changed.emit()


func set_now() -> void:
	set_time(Time.get_unix_time_from_system())


## LIVE or a preset's name.
func set_source(name: String) -> void:
	source = name
	if name == LIVE:
		service.refresh()
		_choose_live()
	else:
		_fallback = name
		weather = ShowcaseWeather.preset(name)
		origin = "chosen"
	_apply()
	changed.emit()


## Weather from the text of a METAR; false if it is none.
func set_report(text: String) -> bool:
	var w := ShowcaseWeather.from_metar(text, time)
	if w == null:
		return false
	source = "Report"
	weather = w
	origin = "report given"
	_apply()
	changed.emit()
	return true


## Called with the simulated seconds that have passed.
func advance(seconds: float) -> void:
	time += seconds
	if source == LIVE and absf(time - _applied_live) > 60.0:
		service.refresh()
		_choose_live()
		_apply()
	elif ShowcaseSunMoon.direction(ShowcaseSunMoon.sun(time, latitude, longitude)).distance_to(_applied) > 0.002:
		_apply()


func local_datetime() -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(int(time + UTC_OFFSET))


## Unix seconds of a local date and time such as 2026-12-24T20:05; NAN if it is none.
static func from_local(text: String) -> float:
	var re := RegEx.create_from_string("^(\\d{4})-(\\d{1,2})-(\\d{1,2})(?:[T ](\\d{1,2}):(\\d{2})(?::\\d{2})?)?$")
	var m := re.search(text)
	if m == null:
		return NAN
	var month := int(m.strings[2])
	var day := int(m.strings[3])
	var hour := int(m.strings[4]) if m.strings[4] != "" else 12
	if month < 1 or month > 12 or day < 1 or day > days_in_month(int(m.strings[1]), month) or hour > 23 \
			or int(m.strings[5]) > 59:
		return NAN
	return Time.get_unix_time_from_datetime_dict({"year": int(m.strings[1]), "month": month, "day": day, "hour": hour,
			"minute": int(m.strings[5]), "second": 0}) - UTC_OFFSET


static func days_in_month(year: int, month: int) -> int:
	if month == 2:
		return 29 if (year % 4 == 0 and year % 100 != 0) or year % 400 == 0 else 28
	return 30 if month in [4, 6, 9, 11] else 31


func _choose_live() -> void:
	_applied_live = time
	var found := service.weather_at(time)
	if found[0]:
		weather = found[0]
		origin = found[1]
	else:
		weather = ShowcaseWeather.preset(_fallback)
		origin = "%s; %s" % [found[1], _fallback.to_lower()]


func _apply() -> void:
	var sun := ShowcaseSunMoon.sun(time, latitude, longitude)
	var moon := ShowcaseSunMoon.moon(time, latitude, longitude)
	var to_sun := ShowcaseSunMoon.direction(sun)
	var to_moon := ShowcaseSunMoon.direction(moon)
	_applied = to_sun
	sun_elevation = sun.y
	var colors := _palette(sun.y)
	var night := smoothstep(-5.0, -13.0, sun.y)
	var cover := weather.cover()
	var closed := smoothstep(0.55, 1.0, cover)
	if weather.rain > 0.0 or weather.snow > 0.0:
		closed = maxf(closed, 0.9)
	var low := weather.visibility < 9999.0
	var haze := clampf(1.0 - weather.visibility / 9000.0, 0.0, 1.0) if low else 0.0
	haze = haze * haze if haze < 0.9 else maxf(haze, 0.0)
	var dim := lerpf(1.0, 0.45, closed)  # a closed cover lets half of the light or less through

	# A closed sky has no blue and no glow at the horizon.
	var grey := func(c: Color, amount: float) -> Color:
		var l := c.get_luminance()
		return c.lerp(Color(l * 0.95, l, l * 1.06), amount)
	var horizon: Color = grey.call(colors[2], closed * 0.9)
	var haze_color: Color = grey.call(colors[2].lerp(colors[1], 0.35), 0.35 + 0.6 * maxf(closed, haze))
	haze_color = haze_color * lerpf(1.0, 0.82, closed)
	_sky.set_shader_parameter("zenith_color", grey.call(colors[0], closed))
	_sky.set_shader_parameter("middle_color", grey.call(colors[1], closed))
	_sky.set_shader_parameter("horizon_color", horizon)
	_sky.set_shader_parameter("sun_color", colors[3])
	_sky.set_shader_parameter("sun_direction", to_sun)
	_sky.set_shader_parameter("moon_direction", to_moon)
	_sky.set_shader_parameter("sun_glow", smoothstep(-9.0, 0.0, sun.y) * (1.0 - closed) * (1.0 - haze))
	_sky.set_shader_parameter("night", night * (1.0 - haze))
	# Clouds take the light of the sun and the colour of the sky.
	var day := smoothstep(-8.0, 12.0, sun.y)
	var lit := Color(0.26, 0.28, 0.34).lerp(Color(1.0, 0.985, 0.96), day)
	lit = lit.lerp(colors[3], 0.55 * smoothstep(-8.0, -1.0, sun.y) * smoothstep(14.0, 3.0, sun.y))
	var shade := Color(0.15, 0.17, 0.23).lerp(Color(0.62, 0.69, 0.79), day)
	_sky.set_shader_parameter("cloud_lit", lit * lerpf(1.0, 0.78, closed))
	_sky.set_shader_parameter("cloud_shade", shade * lerpf(1.0, 0.72, closed))
	_sky.set_shader_parameter("cloud_cover", lerpf(0.0, 1.0, cover) if cover < 0.5 or cover > 0.8
			else lerpf(0.5, 0.72, (cover - 0.5) / 0.3))
	_sky.set_shader_parameter("haze", haze)
	_sky.set_shader_parameter("haze_color", haze_color)

	# One light: the sun, and once it has set the moon.
	if sun.y > -4.0:
		_light.basis = Basis.looking_at(-to_sun if to_sun.y > 0.02 else -Vector3(to_sun.x, 0.02, to_sun.z).normalized())
		_light.light_color = colors[3]
		_light.light_energy = colors[4] * lerpf(1.0, 0.06, maxf(closed, haze))
	else:
		_light.basis = Basis.looking_at(-to_moon if to_moon.y > 0.05 else Vector3.DOWN + Vector3.FORWARD * 0.1)
		_light.light_color = Color(0.66, 0.77, 1.0)
		_light.light_energy = 0.4 * night * smoothstep(0.0, 12.0, moon.y) * ShowcaseSunMoon.moon_phase(time) \
				* lerpf(1.0, 0.1, maxf(closed, haze))
	_light.visible = _light.light_energy > 0.002
	_environment.ambient_light_energy = colors[5] * lerpf(1.0, 0.95, closed)
	# The glow of the city keeps a moonless night from being black.
	_environment.ambient_light_color = Color(0.34, 0.36, 0.46)
	_environment.ambient_light_sky_contribution = lerpf(1.0, 0.65, night)
	_environment.fog_light_color = haze_color
	_environment.fog_light_energy = 1.0
	_environment.fog_sun_scatter = 0.12 * (1.0 - closed) * (1.0 - haze) * smoothstep(-2.0, 6.0, sun.y)
	_environment.fog_density = maxf(2.6e-5, 3.0 / weather.visibility if low else 0.0)
	_environment.fog_aerial_perspective = lerpf(0.75, 0.0, haze)
	_environment.tonemap_exposure = 0.82 * (1.0 + 0.7 * night)  # eyes adapt to the dark

	if _rain:
		_rain.emitting = weather.rain > 0.0
		_rain.amount_ratio = maxf(weather.rain, 0.05)
		_snow.emitting = weather.snow > 0.0
		_snow.amount_ratio = maxf(weather.snow, 0.05)
	if "night_lights" in terrain:  # godot-geo newer than 0.3
		terrain.set("night_lights", clampf(smoothstep(2.0, -6.0, sun.y) + 0.35 * closed * haze, 0.0, 1.0))
	if aircraft:
		aircraft.wind_direction = weather.wind_from
		aircraft.wind_speed = minf(weather.wind, MAX_WIND)
		aircraft.turbulence = 3 if weather.gust > 0.0 or weather.thunder else 2 if weather.wind > 8.0 else 0


## Colours and energies for a sun elevation: zenith, middle, horizon, light, light energy, sky energy.
static func _palette(elevation: float) -> Array:
	var i := 0
	while i < PALETTE.size() - 2 and elevation > PALETTE[i + 1][0]:
		i += 1
	var a: Array = PALETTE[i]
	var b: Array = PALETTE[i + 1]
	var k := clampf((elevation - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var out := []
	for j in range(1, 7):
		out.append(a[j].lerp(b[j], k) if a[j] is Color else lerpf(a[j], b[j], k))
	return out


## Rain and snow fall in a box that moves with the camera, along the air's speed relative to it.
func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if _rain == null or camera == null or not (_rain.emitting or _snow.emitting):
		_camera_at = Vector3.INF
		return
	var moved := (camera.global_position - _camera_at) / maxf(delta, 1e-3) if _camera_at.is_finite() else Vector3.ZERO
	_camera_at = camera.global_position
	var from := deg_to_rad(weather.wind_from)
	var air := Vector3(-sin(from), 0.0, cos(from)) * weather.wind
	for fall: GPUParticles3D in [_rain, _snow]:
		if not fall.emitting:
			continue
		fall.global_position = camera.global_position + Vector3.UP * 2.0
		var speed := (air - moved.limit_length(40.0)) * 0.5 + Vector3.DOWN * float(fall.get_meta("speed"))
		var material: ParticleProcessMaterial = fall.process_material
		material.direction = speed.normalized()
		material.initial_velocity_min = speed.length() * 0.9
		material.initial_velocity_max = speed.length() * 1.1


func _fall(mesh: BoxMesh, size: Vector3, color: Color, amount: int, speed: float) -> GPUParticles3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.disable_fog = true
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA  # none right before the lens
	material.distance_fade_min_distance = 1.5
	material.distance_fade_max_distance = 4.0
	mesh.size = size
	mesh.material = material
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = FALL_BOX
	process.gravity = Vector3.ZERO
	process.spread = 2.0
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 1.2
	p.preprocess = 1.0
	p.local_coords = true
	p.emitting = false
	p.process_material = process
	p.draw_pass_1 = mesh
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	p.visibility_aabb = AABB(-FALL_BOX * 2.0, FALL_BOX * 4.0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.set_meta("speed", speed)
	p.top_level = true
	add_child(p)
	return p
