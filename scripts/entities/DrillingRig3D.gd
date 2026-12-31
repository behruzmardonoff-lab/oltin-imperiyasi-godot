class_name DrillingRig3D
extends Node3D

## Yellow 3D geological drilling rig with spinning & plunging drill rod and borehole dust.

var is_drilling: bool = false
var _drill_rod: MeshInstance3D
var _drill_head: MeshInstance3D
var _dust_ring: MeshInstance3D
var _plunge_phase: float = 0.0


func _ready() -> void:
	var custom_model: Node3D = ModelLoader.try_load_model("drilling_rig", Vector3.ONE)
	if custom_model != null:
		add_child(custom_model)
	else:
		_build_mesh()


func _process(delta: float) -> void:
	if _dust_ring != null:
		_dust_ring.visible = is_drilling
	if not is_drilling:
		return
	var mult: float = GameState.get_global_speed_multiplier() * (1.0 + GameState.get_kontora_bonus("geologlar"))
	_plunge_phase += delta * 4.8 * mult
	if _drill_rod != null:
		_drill_rod.rotate_y(delta * 11.0 * mult)
		_drill_rod.position.y = 2.0 + sin(_plunge_phase) * 0.55
	if _drill_head != null:
		_drill_head.position.y = 3.55 + sin(_plunge_phase) * 0.55
	if _dust_ring != null:
		var pulse: float = 0.85 + 0.35 * sin(_plunge_phase * 2.2)
		_dust_ring.scale = Vector3(pulse, 0.75, pulse)


func _build_mesh() -> void:
	var mat_yellow := _make_mat(Color(0.96, 0.73, 0.08), 0.38, 0.25)
	var mat_steel := _make_mat(Color(0.62, 0.68, 0.74), 0.30, 0.78)
	var mat_dark := _make_mat(Color(0.18, 0.20, 0.25), 0.75, 0.2)
	var mat_dust := _make_mat(Color(0.84, 0.74, 0.56), 0.95, 0.0)

	var base := _make_box(Vector3(2.4, 0.44, 2.8), mat_dark)
	base.position = Vector3(0.0, 0.22, 0.0)
	add_child(base)

	var engine := _make_box(Vector3(1.8, 1.18, 1.28), mat_yellow)
	engine.position = Vector3(0.0, 1.02, 0.64)
	add_child(engine)

	for sx in [-0.42, 0.42]:
		var pillar := _make_box(Vector3(0.18, 4.4, 0.18), mat_yellow)
		pillar.position = Vector3(sx, 2.44, -0.54)
		add_child(pillar)

	var crown := _make_box(Vector3(1.18, 0.26, 0.46), mat_yellow)
	crown.position = Vector3(0.0, 4.66, -0.54)
	add_child(crown)

	_drill_head = _make_box(Vector3(0.76, 0.44, 0.54), mat_dark)
	_drill_head.position = Vector3(0.0, 3.55, -0.54)
	add_child(_drill_head)

	_drill_rod = MeshInstance3D.new()
	var rod_mesh := CylinderMesh.new()
	rod_mesh.top_radius = 0.09
	rod_mesh.bottom_radius = 0.12
	rod_mesh.height = 3.5
	rod_mesh.radial_segments = 8
	_drill_rod.mesh = rod_mesh
	_drill_rod.material_override = mat_steel
	_drill_rod.position = Vector3(0.0, 2.0, -0.54)
	add_child(_drill_rod)

	_dust_ring = MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.54
	dm.bottom_radius = 0.70
	dm.height = 0.24
	dm.radial_segments = 10
	_dust_ring.mesh = dm
	_dust_ring.material_override = mat_dust
	_dust_ring.position = Vector3(0.0, 0.46, -0.54)
	_dust_ring.visible = false
	add_child(_dust_ring)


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
