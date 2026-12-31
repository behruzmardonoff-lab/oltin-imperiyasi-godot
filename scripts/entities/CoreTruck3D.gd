class_name CoreTruck3D
extends PathFollow3D

## Yellow 3D pickup truck following a Path3D road between drilling sites,
## Processing Base, and Lab with rotating wheels, core cargo, and 3D dust puffs.

@export var base_speed: float = 6.8

var _wheels: Array[MeshInstance3D] = []
var _cargo_boxes: Node3D
var _dust_puffs: Array[Dictionary] = []
var _dust_timer: float = 0.0
var _mat_dust: StandardMaterial3D


func _ready() -> void:
	loop = true
	rotation_mode = PathFollow3D.ROTATION_Y
	_mat_dust = _make_mat(Color(0.86, 0.77, 0.60), 0.95, 0.0)
	var custom_model: Node3D = ModelLoader.try_load_model("truck", Vector3.ONE)
	if custom_model != null:
		add_child(custom_model)
	else:
		_build_mesh()


func _process(delta: float) -> void:
	var speed_mult: float = GameState.get_global_speed_multiplier() \
		* (1.0 + float(GameState.transport_level - 1) * 0.12 + GameState.get_manager_bonus("logistika_boshligi"))
	var step: float = base_speed * speed_mult * delta
	progress += step

	for w in _wheels:
		w.rotate_x(step * 1.9)

	if _cargo_boxes != null:
		_cargo_boxes.visible = GameState.warehouse_cores > 0 or GameState.drilling_rigs_total > 0

	# Spawn & animate 3D dust puffs behind rear wheels
	_dust_timer += delta
	if _dust_timer >= 0.22:
		_dust_timer = 0.0
		_spawn_dust_puff()

	var i: int = _dust_puffs.size() - 1
	while i >= 0:
		var item: Dictionary = _dust_puffs[i]
		var puff: MeshInstance3D = item["node"]
		var age: float = float(item["age"]) + delta
		item["age"] = age
		if age >= 0.75 or not is_instance_valid(puff):
			if is_instance_valid(puff):
				puff.queue_free()
			_dust_puffs.remove_at(i)
		else:
			puff.position.y += delta * 0.9
			puff.position.z += delta * 1.6
			var s: float = 0.35 + age * 0.95
			puff.scale = Vector3.ONE * s * (1.0 - age * 0.7)
		i -= 1


func _spawn_dust_puff() -> void:
	var puff := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.26
	sm.height = 0.52
	sm.radial_segments = 6
	sm.rings = 4
	puff.mesh = sm
	puff.material_override = _mat_dust
	puff.position = Vector3(randf_range(-0.65, 0.65), 0.22, 1.55)
	add_child(puff)
	_dust_puffs.append({"node": puff, "age": 0.0})


func _build_mesh() -> void:
	var mat_yellow := _make_mat(Color(0.98, 0.75, 0.08), 0.35, 0.25)
	var mat_dark := _make_mat(Color(0.14, 0.16, 0.20), 0.85, 0.05)
	var mat_glass := _make_mat(Color(0.55, 0.80, 0.95), 0.15, 0.2)
	var mat_wood := _make_mat(Color(0.65, 0.45, 0.22), 0.85, 0.0)
	var mat_light := _make_mat(Color(1.0, 0.95, 0.65), 0.2, 0.0)
	mat_light.emission_enabled = true
	mat_light.emission = Color(1.0, 0.92, 0.55)
	mat_light.emission_energy_multiplier = 1.4

	var body_root := Node3D.new()
	add_child(body_root)

	var chassis := _make_box(Vector3(1.55, 0.46, 3.2), mat_yellow)
	chassis.position = Vector3(0.0, 0.58, 0.0)
	body_root.add_child(chassis)

	var cab := _make_box(Vector3(1.48, 0.72, 1.25), mat_yellow)
	cab.position = Vector3(0.0, 1.12, -0.58)
	body_root.add_child(cab)

	var windshield := _make_box(Vector3(1.34, 0.46, 0.10), mat_glass)
	windshield.position = Vector3(0.0, 1.16, -1.21)
	body_root.add_child(windshield)

	for sx in [-0.52, 0.52]:
		var hl := _make_box(Vector3(0.24, 0.16, 0.08), mat_light)
		hl.position = Vector3(sx, 0.62, -1.61)
		body_root.add_child(hl)

	_cargo_boxes = Node3D.new()
	body_root.add_child(_cargo_boxes)
	for i in range(3):
		var crate := _make_box(Vector3(1.15, 0.28, 0.42), mat_wood)
		crate.position = Vector3(0.0, 0.95, 0.35 + float(i) * 0.48)
		_cargo_boxes.add_child(crate)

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
