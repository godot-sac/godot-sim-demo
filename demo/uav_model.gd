extends Node3D
## Simple medium-altitude UAV look built from primitives (long straight wing, slim fuselage, V tail, pusher
## propeller), looking along −Z. Drawn with a 14 m wing span; the showcase scales it to its flight
## model (showcase.gd uav_flight_model()).

const BODY := Color(0.78, 0.8, 0.82)
const DARK := Color(0.15, 0.15, 0.16)

@export var aircraft: JSBSimAircraft
## Drawn with this material only (a translucent replay), null: its own colours.
var paint: Material

var _propeller: Node3D


func _ready() -> void:
	if aircraft == null:
		aircraft = get_parent() as JSBSimAircraft
	var mat := _material(BODY)
	var dark := _material(DARK)
	var body := CapsuleMesh.new()
	body.radius = 0.45
	body.height = 6.5
	_part(body, mat, Vector3(0, 0, 0.3), Vector3(PI / 2, 0, 0))
	var dome := SphereMesh.new()
	dome.radius = 0.52
	dome.height = 0.85
	_part(dome, mat, Vector3(0, 0.22, -2.0))
	var ball := SphereMesh.new()  # camera turret under the nose
	ball.radius = 0.3
	ball.height = 0.6
	_part(ball, dark, Vector3(0, -0.5, -2.0))
	for side: float in [-1.0, 1.0]:
		# Straight inner wing, narrower outer wing with a little dihedral, raised tip, position light.
		_part(_box(Vector3(3.6, 0.15, 1.05)), mat, Vector3(side * 1.8, 0.2, -0.2))
		_part(_box(Vector3(3.5, 0.1, 0.75)), mat, Vector3(side * 5.3, 0.27, -0.3), Vector3(0, 0, side * 0.04))
		_part(_box(Vector3(0.05, 0.6, 0.55)), mat, Vector3(side * 7.0, 0.6, -0.2), Vector3(0, 0, -side * 0.15))
		_part(_box(Vector3(1.0, 0.02, 0.76)), dark, Vector3(side * 6.2, 0.36, -0.3), Vector3(0, 0, side * 0.04))
		var light := _material(Color(1, 0.1, 0.05) if side < 0.0 else Color(0.1, 1, 0.2))
		light.emission_enabled = true
		light.emission = light.albedo_color
		light.emission_energy_multiplier = 3.0
		var lamp := SphereMesh.new()
		lamp.radius = 0.09
		lamp.height = 0.18
		_part(lamp, light, Vector3(side * 7.05, 0.3, -0.5))
		_part(_box(Vector3(1.9, 0.08, 0.7)), mat, Vector3(side * 0.75, 0.55, 5.8), Vector3(0, 0, side * deg_to_rad(35.0)))
		_part(_box(Vector3(0.08, 0.85, 0.08)), dark, Vector3(side * 0.6, -0.75, 0.7), Vector3(0, 0, side * 0.4))
	_part(_box(Vector3(0.08, 0.7, 0.08)), dark, Vector3(0, -0.8, -1.2))
	_part(_box(Vector3(0.5, 0.25, 0.9)), dark, Vector3(0, 0.45, 2.2))  # engine intake
	var boom := CylinderMesh.new()
	boom.top_radius = 0.08
	boom.bottom_radius = 0.11
	boom.height = 3.0
	_part(boom, mat, Vector3(0, 0.1, 4.6), Vector3(PI / 2, 0, 0))
	_propeller = Node3D.new()
	_propeller.position = Vector3(0, 0, 3.6)
	add_child(_propeller)
	var blade := BoxMesh.new()
	blade.size = Vector3(1.6, 0.12, 0.04)
	var prop := MeshInstance3D.new()
	prop.mesh = blade
	prop.material_override = paint
	prop.material_override = _material(DARK)
	_propeller.add_child(prop)


func _process(delta: float) -> void:
	if aircraft == null or not aircraft.is_started() or aircraft.paused:
		return
	_propeller.rotate_z(40.0 * delta * aircraft.time_scale)


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.45
	return m


func _part(mesh: Mesh, mat: Material, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = paint if paint else mat
	mi.position = at
	mi.rotation = rot
	add_child(mi)
	return mi
