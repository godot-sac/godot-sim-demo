class_name ShowcaseMap
extends PanelContainer
## The 2D tactical map (godot-milsymbol TacticalMap2D) in a corner of the screen: units as MIL-STD-2525 symbols,
## control measures, and an overlay with the UAV route and track, the line of sight and the viewshed footprint.
## Scene positions are converted with the terrain (GeoTerrain.global_to_geodetic), so the map and the 3D view agree.

const SMALL := Vector2(440, 340)
const SMALL_SYMBOLS := 22.0
const LARGE_SYMBOLS := 34.0
const TRAIL_POINTS := 400

var map: TacticalMap2D
var terrain: GeoTerrain
var route := PackedVector3Array()
var los_from := Vector3.INF
var los_to := Vector3.INF
var los_point := Vector3.INF
var los_visible := false
var _under: Control  # viewshed and route, under the symbols
var _overlay: Control  # track and line of sight, over the symbols
var _trail := PackedVector3Array()
var _viewshed: Texture2D
var _viewshed_rect := Rect2()
var _large := false


func setup(p_terrain: GeoTerrain) -> void:
	terrain = p_terrain
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.04, 0.07, 0.1, 0.85)
	frame.border_color = Color(1, 1, 1, 0.22)
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(6)
	frame.set_content_margin_all(3)
	add_theme_stylebox_override("panel", frame)
	map = TacticalMap2D.new()
	map.symbol_size = SMALL_SYMBOLS
	map.label_limit = 60
	add_child(map)
	for layer: String in ["Control measures", "Friendly", "Opposing", "Remote", "Replay"]:
		map.add_layer(layer)
	var origin := terrain.global_to_geodetic(Vector3.ZERO)
	map.center_on(origin[0], origin[1], 60.0)
	_under = _layer_control(_draw_under)
	map.move_child(_under, 0)  # after the background, before the symbol layers
	_overlay = _layer_control(_draw_overlay)
	_add_satellite_picture()
	_resize()


## The terrain's satellite picture under the symbols (dimmed, so they stand out). The godot-milsymbol 0.1.0 release has
## no background images yet: there the map stays plain.
func _add_satellite_picture() -> void:
	if not map.has_method("add_background"):
		return
	var folder := terrain.package_path
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("terrain.json")))
	var picture := Image.load_from_file(ProjectSettings.globalize_path(folder.path_join(meta.color.file)))
	if picture == null:
		return
	picture.generate_mipmaps()
	var corners := PackedVector2Array()
	for key: String in ["nw", "ne", "se", "sw"]:
		corners.append(Vector2(meta.corners[key].longitude, meta.corners[key].latitude))
	map.call("add_background", "satellite", ImageTexture.create_from_image(picture), corners, Color(0.64, 0.7, 0.72))
	if meta.has("water"):
		var sea := Image.load_from_file(ProjectSettings.globalize_path(folder.path_join(meta.water.file)))
		if sea:
			map.call("add_background", "sea", _mask_texture(sea), corners, Color(0.1, 0.24, 0.38, 0.8))


## White with the mask as its opacity, small enough for the map (the package's water mask has up to 16 million pixels).
static func _mask_texture(mask: Image) -> ImageTexture:
	mask.convert(Image.FORMAT_L8)
	mask.resize(512, 512, Image.INTERPOLATE_TRILINEAR)
	var opacity := mask.get_data()
	var bytes := PackedByteArray()
	bytes.resize(512 * 512 * 2)
	bytes.fill(255)
	for i in 512 * 512:
		bytes[2 * i + 1] = opacity[i]
	var image := Image.create_from_data(512, 512, false, Image.FORMAT_LA8, bytes)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Toggles between the corner panel and a large map.
func toggle_size() -> void:
	_large = not _large
	map.symbol_size = LARGE_SYMBOLS if _large else SMALL_SYMBOLS
	_resize()
	fit.call_deferred()


func _resize() -> void:
	var size_px := SMALL
	if _large:
		size_px = get_viewport_rect().size * Vector2(0.64, 0.82)
	offset_left = -size_px.x - 12.0
	offset_top = -size_px.y - 12.0
	offset_right = -12.0
	offset_bottom = -12.0


## Shows all units and control measures, but no more than the terrain package covers, so that the picture fills the map.
func fit() -> void:
	map.zoom_to_content(24.0)
	var half := terrain.package.size_m * 0.5
	var scale := minf(map.meters_per_pixel_at(map.center_latitude), 2.0 * half / maxf(map.size.x, map.size.y))
	var center := terrain.to_package_local(terrain.geodetic_to_global(map.center_latitude, map.center_longitude, 0.0))
	var room := (Vector2(half, half) - map.size * 0.5 * scale).max(Vector2.ZERO)
	var g := geodetic(terrain.from_package_local(Vector3(clampf(center.x, -room.x, room.x), 0.0,
			clampf(center.z, -room.y, room.y))))
	map.center_on(g[0], g[1], scale)


func geodetic(p: Vector3) -> PackedFloat64Array:
	return terrain.global_to_geodetic(p)


func add_graphic(id: String, sidc: String, points: Array, amplifiers: Dictionary) -> void:
	var lon_lat := PackedVector2Array()
	for p: Vector3 in points:
		var g := geodetic(p)
		lon_lat.append(Vector2(g[1], g[0]))
	map.add_graphic(id, sidc, lon_lat, amplifiers, "Control measures")


## Adds or moves a unit at a scene position.
func put_unit(id: Variant, sidc: String, p: Vector3, label: String, layer: String) -> void:
	var g := geodetic(p)
	if map.has_unit(id):
		map.move_unit(id, g[0], g[1])
	else:
		map.add_unit(id, sidc, g[0], g[1], label, layer)


func remove_unit(id: Variant) -> void:
	if map.has_unit(id):
		map.remove_unit(id)


func add_trail_point(p: Vector3) -> void:
	_trail.append(p)
	if _trail.size() > TRAIL_POINTS:
		_trail = _trail.slice(_trail.size() - TRAIL_POINTS)


func clear_trail() -> void:
	_trail.clear()


func set_viewshed(texture: Texture2D, rect: Rect2) -> void:
	_viewshed = texture
	_viewshed_rect = rect


func _process(_delta: float) -> void:
	if _overlay:
		_under.queue_redraw()
		_overlay.queue_redraw()


func _screen(p: Vector3) -> Vector2:
	var g := geodetic(p)
	return map.lat_lon_to_screen(g[0], g[1])


func _layer_control(draw: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.draw.connect(draw)
	map.add_child(c)
	return c


func _draw_under() -> void:
	if _viewshed:
		# The viewshed is a square in the local plane; over a few km Web Mercator maps it to a rectangle.
		var nw := _screen(Vector3(_viewshed_rect.position.x, 0, _viewshed_rect.position.y))
		var se := _screen(Vector3(_viewshed_rect.end.x, 0, _viewshed_rect.end.y))
		_under.draw_texture_rect(_viewshed, Rect2(nw, se - nw), false, Color(1, 1, 1, 0.7))
	if route.size() > 1:
		var pts := PackedVector2Array()
		for p in route:
			pts.append(_screen(p))
		pts.append(pts[0])
		_under.draw_polyline(pts, Color(0.55, 0.8, 1.0, 0.5), 1.5)
		for p in pts:
			_under.draw_circle(p, 3.0, Color(0.55, 0.8, 1.0, 0.8))


func _draw_overlay() -> void:
	if _trail.size() > 1:
		var pts := PackedVector2Array()
		for p in _trail:
			pts.append(_screen(p))
		_overlay.draw_polyline(pts, Color(1, 1, 1, 0.6), 1.0)
	if los_from != Vector3.INF and los_to != Vector3.INF:
		var a := _screen(los_from)
		var b := _screen(los_to)
		if los_visible:
			_overlay.draw_line(a, b, Color(1.0, 0.3, 0.25, 0.9), 2.0)
		else:
			var c := _screen(los_point)
			_overlay.draw_line(a, c, Color(1.0, 0.85, 0.3, 0.9), 2.0)
			_overlay.draw_dashed_line(c, b, Color(0.8, 0.8, 0.8, 0.6), 1.0, 6.0)
