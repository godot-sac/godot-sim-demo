class_name ShowcaseUnitVisual
extends Node3D
## Look of one unit, added as a child of the node that moves it (a ShowcaseGroundUnit, the UAV or a
## DisRemoteEntity): a simple model from primitives that grows with distance so it stays visible, a MIL-STD-2525
## symbol of constant screen size (godot-milsymbol MilSymbolSprite3D), the marking, and for aircraft a line down to
## the ground.

const FORCE_COLORS := {1: Color(0.35, 0.6, 1.0), 2: Color(1.0, 0.35, 0.3), 3: Color(0.4, 0.9, 0.4)}
## Paint of the models by force; the symbol above a unit shows whose it is.
const PAINT := {1: Color(0.3, 0.34, 0.22), 2: Color(0.5, 0.41, 0.28)}
const HULL_GREY := Color(0.55, 0.6, 0.64)
## Models grow beyond this distance so a 7 m tank is still a few pixels at 10 km.
const TRUE_SIZE_DISTANCE := 130.0
const MAX_SCALE := 25.0

var terrain: GeoTerrain
## Show a model (false for the UAV, which has its own).
var with_model := true
## Above 0: draw the showcase's UAV (uav_model.gd) at this scale, not the general aircraft.
var uav_scale := 0.0
var _model: Node3D
var _stem: MeshInstance3D
var _stem_mesh: ImmediateMesh
var _is_air := false
var _antenna: Node3D
var _dark: StandardMaterial3D


## entity_type: SISO-REF-010 kind, domain, country, category, ...; ghost: drawn translucent (replay).
func setup(entity_type: PackedInt32Array, force: int, marking: String, sidc: String, ghost := false) -> void:
	var color: Color = FORCE_COLORS.get(force, Color(1, 1, 0.5))
	_is_air = entity_type.size() > 1 and entity_type[1] == 2
	var is_surface := entity_type.size() > 1 and entity_type[1] == 3
	var category := entity_type[3] if entity_type.size() > 3 else 0
	_model = Node3D.new()
	add_child(_model)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = HULL_GREY if is_surface or _is_air else PAINT.get(force, Color(0.4, 0.4, 0.38))
	_dark = StandardMaterial3D.new()
	_dark.albedo_color = Color(0.07, 0.07, 0.08)
	_dark.roughness = 0.7
	mat.roughness = 0.8
	if ghost:
		mat.albedo_color = Color(color.lightened(0.2), 0.55)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dark = mat
	if with_model:
		if uav_scale > 0.0:
			var uav: Node3D = load("res://demo/uav_model.gd").new()
			uav.scale = Vector3.ONE * uav_scale
			if ghost:
				uav.paint = mat
			_model.add_child(uav)
		elif _is_air:
			_aircraft(mat)
		elif is_surface:
			_boat(mat)
		elif category == 1:
			_tank(mat)
		elif category == 28:
			_air_defence(mat)
		elif category == 4:
			_howitzer(mat)
		else:
			_carrier(mat)

	var label := Label3D.new()
	label.text = marking + (" (replay)" if ghost else "")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.pixel_size = 0.0008
	label.no_depth_test = true
	label.modulate = color.lightened(0.3)
	label.outline_size = 8
	label.offset = Vector2(0, -100 if _is_air else -52)
	label.font_size = 28
	label.render_priority = 2
	add_child(label)

	if not sidc.is_empty():
		var sprite := MilSymbolSprite3D.new()
		sprite.sidc = sidc
		sprite.symbol_size = 60.0
		sprite.anchor_at_origin = false
		sprite.fixed_size = true
		sprite.pixel_size = 0.0007
		sprite.no_depth_test = true
		sprite.render_priority = 1
		if ghost:
			sprite.modulate = Color(1, 1, 1, 0.6)
		# Above the unit, not on it (refresh() resets the offset, so set it after every render).
		sprite.symbol_changed.connect(func() -> void:
				sprite.offset = Vector2(0, sprite.texture.get_height() * 0.5 + 85.0))
		add_child(sprite)

	if _is_air:
		_stem_mesh = ImmediateMesh.new()
		_stem = MeshInstance3D.new()
		_stem.mesh = _stem_mesh
		_stem.top_level = true
		_stem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var stem_mat := StandardMaterial3D.new()
		stem_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		stem_mat.albedo_color = Color(color, 0.35)
		stem_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_stem.material_override = stem_mat
		add_child(_stem)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and _model:
		var d := cam.global_position.distance_to(global_position)
		_model.scale = Vector3.ONE * clampf(pow(d / TRUE_SIZE_DISTANCE, 0.75), 1.0, MAX_SCALE)
	if _antenna:
		_antenna.rotate_y(0.8 * delta)
	if _stem and terrain:
		var p := global_position
		var g := terrain.height_at(p.x, p.z)
		_stem_mesh.clear_surfaces()
		if not is_nan(g):
			_stem_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
			_stem_mesh.surface_add_vertex(p)
			_stem_mesh.surface_add_vertex(Vector3(p.x, g, p.z))
			_stem_mesh.surface_end()


func _part(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	_model.add_child(mi)
	return mi


func _box(mat: Material, size: Vector3, at := Vector3.ZERO, rot := Vector3.ZERO) -> void:
	var b := BoxMesh.new()
	b.size = size
	_part(b, mat, at, rot)


func _tube(mat: Material, radius: float, length: float, at: Vector3, rot := Vector3(PI / 2, 0, 0)) -> void:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = length
	c.radial_segments = 16
	_part(c, mat, at, rot)


## Hull with a sloped front between two tracks.
func _tracked_hull(mat: Material, width: float, length: float) -> void:
	for side: float in [-1.0, 1.0]:
		_box(_dark, Vector3(0.6, 0.95, length), Vector3(side * (width * 0.5 - 0.3), 0.5, 0))
		_box(mat, Vector3(0.7, 0.12, length * 1.02), Vector3(side * (width * 0.5 - 0.3), 1.05, 0))
	_box(mat, Vector3(width - 1.2, 0.8, length * 0.86), Vector3(0, 0.85, length * 0.05))
	_box(mat, Vector3(width - 1.2, 0.5, length * 0.22), Vector3(0, 0.88, -length * 0.42), Vector3(-0.45, 0, 0))


func _tank(mat: Material) -> void:
	_tracked_hull(mat, 3.7, 7.4)
	_box(mat, Vector3(2.7, 0.75, 3.0), Vector3(0, 1.62, 0.4))
	_box(mat, Vector3(2.0, 0.55, 1.1), Vector3(0, 1.6, -1.4))
	_box(mat, Vector3(2.4, 0.5, 1.0), Vector3(0, 1.6, 2.3))
	_box(_dark, Vector3(0.6, 0.35, 0.6), Vector3(0.6, 2.15, 0.3))
	_tube(mat, 0.1, 5.2, Vector3(0, 1.65, -4.4))


func _howitzer(mat: Material) -> void:
	_tracked_hull(mat, 3.5, 7.4)
	_box(mat, Vector3(3.1, 1.6, 4.4), Vector3(0, 2.0, 1.3))
	_tube(mat, 0.13, 7.6, Vector3(0, 2.7, -4.2), Vector3(PI / 2 + 0.2, 0, 0))


## Eight-wheeled carrier with a small turret.
func _carrier(mat: Material) -> void:
	_box(mat, Vector3(2.7, 1.15, 6.6), Vector3(0, 1.45, 0.2))
	_box(mat, Vector3(2.5, 0.7, 1.4), Vector3(0, 1.25, -3.4), Vector3(-0.35, 0, 0))
	for side: float in [-1.0, 1.0]:
		for i in 4:
			_tube(_dark, 0.55, 0.42, Vector3(side * 1.25, 0.55, -2.6 + i * 1.65), Vector3(0, 0, PI / 2))
	_box(mat, Vector3(1.4, 0.55, 1.6), Vector3(0, 2.3, -0.3))
	_tube(_dark, 0.06, 2.4, Vector3(0, 2.35, -2.2))


## Truck with a raised, turning antenna.
func _air_defence(mat: Material) -> void:
	_box(mat, Vector3(2.6, 0.5, 8.4), Vector3(0, 1.1, 0))
	_box(mat, Vector3(2.5, 1.7, 1.9), Vector3(0, 2.1, -3.2))
	_box(_dark, Vector3(2.3, 0.6, 0.1), Vector3(0, 2.45, -4.17))
	_box(mat, Vector3(2.4, 1.5, 3.0), Vector3(0, 2.05, 0.2))
	for side: float in [-1.0, 1.0]:
		for z: float in [-3.0, 1.2, 2.7]:
			_tube(_dark, 0.58, 0.45, Vector3(side * 1.15, 0.58, z), Vector3(0, 0, PI / 2))
	_tube(mat, 0.18, 3.6, Vector3(0, 3.1, 3.0), Vector3.ZERO)
	var model := _model
	_antenna = Node3D.new()
	_antenna.position = Vector3(0, 5.2, 3.0)
	model.add_child(_antenna)
	_model = _antenna
	_box(mat, Vector3(3.6, 1.7, 0.25), Vector3.ZERO, Vector3(-0.15, 0, 0))
	_box(_dark, Vector3(3.3, 1.4, 0.06), Vector3(0, 0, -0.16), Vector3(-0.15, 0, 0))
	_model = model


func _boat(mat: Material) -> void:
	_box(mat, Vector3(4.2, 1.9, 13.0), Vector3(0, 0.45, 1.0))  # about 0.5 m below the water line
	var bow := PrismMesh.new()
	bow.size = Vector3(4.2, 4.2, 1.9)
	_part(bow, mat, Vector3(0, 0.45, -7.6), Vector3(-PI / 2, 0, 0))
	_box(_dark, Vector3(3.9, 0.08, 12.6), Vector3(0, 1.43, 1.0))
	_box(mat, Vector3(2.9, 1.7, 4.8), Vector3(0, 2.3, 0.6))
	_box(_dark, Vector3(2.95, 0.55, 1.0), Vector3(0, 2.65, -1.4))
	_box(mat, Vector3(2.2, 0.9, 2.4), Vector3(0, 3.55, 1.0))
	_tube(mat, 0.08, 3.4, Vector3(0, 5.6, 1.4), Vector3.ZERO)
	_box(mat, Vector3(1.3, 0.2, 0.3), Vector3(0, 6.2, 1.4))


func _aircraft(mat: Material) -> void:
	var body := CapsuleMesh.new()
	body.radius = 0.85
	body.height = 15.0
	_part(body, mat, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	for side: float in [-1.0, 1.0]:
		_box(mat, Vector3(6.4, 0.18, 2.4), Vector3(side * 3.4, 0, 1.4), Vector3(0, -side * 0.45, 0))
		_box(mat, Vector3(2.8, 0.14, 1.3), Vector3(side * 1.5, 0.2, 6.6), Vector3(0, -side * 0.45, 0))
	_box(mat, Vector3(0.16, 2.6, 1.9), Vector3(0, 1.6, 6.4), Vector3(0.35, 0, 0))
