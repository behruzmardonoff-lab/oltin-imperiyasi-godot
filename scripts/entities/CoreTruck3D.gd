class_name CoreTruck3D
extends PathFollow3D

## Yellow 3D pickup truck following a Path3D road between drilling sites,
## Processing Base, and Lab with rotating wheels and core cargo boxes.

@export var base_speed: float = 7.2

var _wheels: Array[MeshInstance3D] = []
var _cargo_boxes: Node3D


func _ready() -> void:
	loop = true
	rotation_mode = PathFollow3D.ROTATION_Y
	_build_mesh()


func _process(delta: float) -> void:
	var speed_mult: float = GameState.get_global_speed_multiplier() * (1.0 + (GameState.transport_level - 1) * 0.12)
	var step: float = base_speed * speed_mult * delta
	progress += step

	for w in _wheels:
		w.rotate_x(step * 1.9)

	if _cargo_boxes != null:
		_cargo_boxes.visible = GameState.warehouse_cores > 0 or GameState.drilling_rigs_total > 0


func _build_mesh() -> void:
	var mat_yellow := _make_mat(Color(0.96, 0.74, 0.10), 0.35, 0.25)
	var mat_dark := _make_mat(Color(0.14, 0.16, 0.20), 0.85, 0.05)
	var mat_glass := _make_mat(Color(0.55, 0.78, 0.92), 0.15, 0.2)
	var mat_wood := _make_mat(Color(0.64, 0.45, 0.22), 0.85, 0.0)
	var mat_light := _make_mat(Color(1.0, 0.95, 0.65), 0.2, 0.0)
	mat_light.emission_enabled = true
	mat_light.emission = Color(1.0, 0.92, 0.55)
	mat_light.emission_energy_multiplier = 1.4

	var body_root := Node3D.new()
	add_child(body_root)

	# Chassis / flatbed
	var chassis := _make_box(Vector3(1.55, 0.46, 3.2), mat_yellow)
	chassis.position = Vector3(0.0, 0.58, 0.0)
	body_root.add_child(chassis)

	# Cab (front is -Z in PathFollow3D forward)
	var cab := _make_box(Vector3(1.48, 0.72, 1.25), mat_yellow)
	cab.position = Vector3(0.0, 1.12, -0.58)
	body_root.add_child(cab)

	# Windshield
	var windshield := _make_box(Vector3(1.34, 0.46, 0.10), mat_glass)
	windshield.position = Vector3(0.0, 1.16, -1.21)
	body_root.add_child(windshield)

	# Headlights
	for sx in [-0.52, 0.52]:
		var hl := _make_box(Vector3(0.24, 0.16, 0.08), mat_light)
		hl.position = Vector3(sx, 0.62, -1.61)
		body_root.add_child(hl)

	# Cargo bed core boxes
	_cargo_boxes = Node3D.new()
	body_root.add_child(_cargo_boxes)
	for i in range(3):
		var crate := _make_box(Vector3(1.15, 0.28, 0.42), mat_wood)
		crate.position = Vector3(0.0, 0.95, 0.35 + float(i) * 0.48)
		_cargo_boxes.add_child(crate)

	# 4 Rotating Wheels
	var wheel_offsets: Array[Vector3] = [
		Vector3(-0.82, 0.36, -0.95),
		Vector3(0.82, 0.36, -0.95),
		Vector3(-0.82, 0.36, 0.95),
		Vector3(0.82, 0.36, 0.95)
	]
	for off in wheel_offsets:
		var wheel := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.34
		cyl.bottom_radius = 0.34
		cyl.height = 0.26
		cyl.radial_segments = 12
		wheel.mesh = cyl
		wheel.material_override = mat_dark
		wheel.rotation.z = PI * 0.5
		wheel.position = off
		body_root.add_child(wheel)
		_wheels.append(wheel)


func _make_box(sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	return mi


func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m
