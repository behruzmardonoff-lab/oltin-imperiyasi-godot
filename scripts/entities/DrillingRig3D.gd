class_name DrillingRig3D
extends Node3D

## Yellow 3D geological drilling rig with spinning & plunging drill rod while active.

var is_drilling: bool = false
var _drill_rod: MeshInstance3D
var _drill_head: MeshInstance3D
var _plunge_phase: float = 0.0


func _ready() -> void:
	_build_mesh()


func _process(delta: float) -> void:
	if not is_drilling:
		return
	var mult: float = GameState.get_global_speed_multiplier()
	_plunge_phase += delta * 4.5 * mult
	if _drill_rod != null:
		_drill_rod.rotate_y(delta * 10.0 * mult)
		_drill_rod.position.y = 2.0 + sin(_plunge_phase) * 0.55
	if _drill_head != null:
		_drill_head.position.y = 3.55 + sin(_plunge_phase) * 0.55


func _build_mesh() -> void:
	var mat_yellow := _make_mat(Color(0.95, 0.72, 0.08), 0.4, 0.25)
	var mat_steel := _make_mat(Color(0.55, 0.60, 0.66), 0.35, 0.75)
	var mat_dark := _make_mat(Color(0.18, 0.20, 0.24), 0.75, 0.2)

	# Heavy platform base
	var base := _make_box(Vector3(2.4, 0.45, 2.8), mat_dark)
	base.position = Vector3(0.0, 0.22, 0.0)
	add_child(base)

	# Engine cabin
	var engine := _make_box(Vector3(1.8, 1.15, 1.25), mat_yellow)
	engine.position = Vector3(0.0, 1.0, 0.65)
	add_child(engine)

	# Twin mast pillars
	for sx in [-0.42, 0.42]:
		var pillar := _make_box(Vector3(0.18, 4.4, 0.18), mat_yellow)
		pillar.position = Vector3(sx, 2.45, -0.55)
		add_child(pillar)

	# Top crown block
	var crown := _make_box(Vector3(1.15, 0.26, 0.45), mat_yellow)
	crown.position = Vector3(0.0, 4.65, -0.55)
	add_child(crown)

	# Sliding rotary head
	_drill_head = _make_box(Vector3(0.75, 0.45, 0.55), mat_dark)
	_drill_head.position = Vector3(0.0, 3.55, -0.55)
	add_child(_drill_head)

	# Spinning & plunging drill rod
	_drill_rod = MeshInstance3D.new()
	var rod_mesh := CylinderMesh.new()
	rod_mesh.top_radius = 0.09
	rod_mesh.bottom_radius = 0.12
	rod_mesh.height = 3.6
	rod_mesh.radial_segments = 8
	_drill_rod.mesh = rod_mesh
	_drill_rod.material_override = mat_steel
	_drill_rod.position = Vector3(0.0, 2.0, -0.55)
	add_child(_drill_rod)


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
