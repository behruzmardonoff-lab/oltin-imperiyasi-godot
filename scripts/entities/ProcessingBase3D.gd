class_name ProcessingBase3D
extends Node3D

## Central Core Warehouse flanked by Core Cutting (spinning saw + sparks when repaired)
## and 2-Stage Crusher (vibrating jaw + pulverizer when repaired), showing orange
## hazard cones when broken.

var _saw_blade: MeshInstance3D
var _spark_node: MeshInstance3D
var _jaw_crusher: MeshInstance3D
var _pulverizer_drum: MeshInstance3D

var _cutting_cones: Node3D
var _crushing_cones: Node3D
var _core_stacks: Array[MeshInstance3D] = []
var _status_label: Label3D

var _jaw_origin: Vector3 = Vector3(4.2, 1.35, -0.4)
var _anim_time: float = 0.0


func _ready() -> void:
	_build_base()
	_spawn_worker()
	GameState.state_changed.connect(_refresh_visuals)
	_refresh_visuals()


func _process(delta: float) -> void:
	_anim_time += delta * GameState.get_global_speed_multiplier()

	# Core Cutting saw + sparks
	var cutting_active: bool = not GameState.core_cutting_broken
	if _saw_blade != null and cutting_active:
		var spd: float = 16.0 if GameState.warehouse_cores > 0 else 4.0
		_saw_blade.rotate_x(delta * spd * GameState.get_global_speed_multiplier())
	if _spark_node != null:
		var show_sparks: bool = cutting_active and GameState.warehouse_cores > 0
		_spark_node.visible = show_sparks and (int(_anim_time * 18.0) % 2 == 0)
		if show_sparks:
			_spark_node.scale = Vector3.ONE * randf_range(0.7, 1.35)

	# 2-Stage Crushing jaw vibration + pulverizer rotation
	var crushing_active: bool = not GameState.crushing_broken
	if _jaw_crusher != null:
		if crushing_active and GameState.cut_cores > 0:
			_jaw_crusher.position = _jaw_origin + Vector3(sin(_anim_time * 42.0) * 0.06, cos(_anim_time * 36.0) * 0.05, 0.0)
		else:
			_jaw_crusher.position = _jaw_origin
	if _pulverizer_drum != null and crushing_active:
		var p_spd: float = 12.0 if GameState.cut_cores > 0 else 2.5
		_pulverizer_drum.rotate_z(delta * p_spd * GameState.get_global_speed_multiplier())


func _refresh_visuals() -> void:
	if _cutting_cones != null:
		_cutting_cones.visible = GameState.core_cutting_broken
	if _crushing_cones != null:
		_crushing_cones.visible = GameState.crushing_broken

	var fill_ratio: float = clampf(float(GameState.warehouse_cores) / maxf(1.0, float(GameState.get_warehouse_capacity())), 0.0, 1.0)
	var visible_stacks: int = int(ceil(fill_ratio * float(_core_stacks.size())))
	for i in range(_core_stacks.size()):
		_core_stacks[i].visible = i < visible_stacks

	if _status_label != null:
		var warn: String = ""
		if GameState.core_cutting_broken or GameState.crushing_broken:
			warn = " [TA'MIR KERAK!]"
		elif GameState.warehouse_cores >= GameState.get_warehouse_capacity():
			warn = " [OMBOR TO'LA!]"
		_status_label.text = "1. BAZA (%d/%d)%s" % [GameState.warehouse_cores, GameState.get_warehouse_capacity(), warn]


func _spawn_worker() -> void:
	var worker := Worker3D.new()
	add_child(worker)
	worker.setup_route([
		Vector3(0.0, 0.16, 2.3),
		Vector3(-4.2, 0.16, 2.3),
		Vector3(-4.2, 0.16, 1.2),
		Vector3(0.0, 0.16, 2.3),
		Vector3(4.2, 0.16, 2.3),
		Vector3(4.2, 0.16, 1.2)
	])


func _build_base() -> void:
	var mat_pad := _make_mat(Color(0.32, 0.35, 0.40), 0.9, 0.0)
	var mat_warehouse := _make_mat(Color(0.24, 0.31, 0.42), 0.7, 0.2)
	var mat_roof := _make_mat(Color(0.82, 0.62, 0.14), 0.5, 0.3)
	var mat_machine := _make_mat(Color(0.18, 0.52, 0.68), 0.45, 0.45)
	var mat_crusher := _make_mat(Color(0.76, 0.34, 0.14), 0.5, 0.4)
	var mat_steel := _make_mat(Color(0.82, 0.86, 0.90), 0.25, 0.85)
	var mat_wood := _make_mat(Color(0.64, 0.44, 0.20), 0.85, 0.0)
	var mat_spark := _make_mat(Color(1.0, 0.88, 0.25), 0.1, 0.0)
	mat_spark.emission_enabled = true
	mat_spark.emission = Color(1.0, 0.75, 0.15)
	mat_spark.emission_energy_multiplier = 3.2

	# Concrete industrial pad
	var pad := _make_box(Vector3(12.2, 0.28, 6.8), mat_pad)
	pad.position = Vector3(0.0, 0.14, 0.0)
	add_child(pad)

	# --- CENTER: Core Warehouse ---
	var wh_body := _make_box(Vector3(3.4, 2.2, 3.2), mat_warehouse)
	wh_body.position = Vector3(0.0, 1.25, -0.6)
	add_child(wh_body)
	var wh_roof := _make_box(Vector3(3.7, 0.32, 3.5), mat_roof)
	wh_roof.position = Vector3(0.0, 2.50, -0.6)
	add_child(wh_roof)

	# Visible wooden core stacks outside warehouse
	for i in range(6):
		var crate := _make_box(Vector3(0.72, 0.32, 0.44), mat_wood)
		crate.position = Vector3(-0.9 + float(i % 3) * 0.9, 0.42 + float(i / 3) * 0.34, 1.35)
		add_child(crate)
		_core_stacks.append(crate)

	# --- LEFT: Core Cutting Machine ---
	var cut_base := _make_box(Vector3(2.8, 1.1, 2.4), mat_machine)
	cut_base.position = Vector3(-4.2, 0.70, -0.4)
	add_child(cut_base)

	_saw_blade = MeshInstance3D.new()
	var saw_cyl := CylinderMesh.new()
	saw_cyl.top_radius = 0.62
	saw_cyl.bottom_radius = 0.62
	saw_cyl.height = 0.08
	saw_cyl.radial_segments = 16
	_saw_blade.mesh = saw_cyl
	_saw_blade.material_override = mat_steel
	_saw_blade.rotation.z = PI * 0.5
	_saw_blade.position = Vector3(-4.2, 1.55, -0.4)
	add_child(_saw_blade)

	_spark_node = _make_box(Vector3(0.32, 0.32, 0.32), mat_spark)
	_spark_node.position = Vector3(-4.2, 1.35, -0.1)
	_spark_node.visible = false
	add_child(_spark_node)

	_cutting_cones = _build_hazard_cones(Vector3(-4.2, 0.28, 1.15))
	add_child(_cutting_cones)

	# --- RIGHT: 2-Stage Crushing (Jaw + Pulverizer) ---
	var crush_base := _make_box(Vector3(3.0, 0.85, 2.5), mat_crusher)
	crush_base.position = Vector3(4.2, 0.56, -0.4)
	add_child(crush_base)

	_jaw_crusher = _make_box(Vector3(1.1, 0.95, 1.1), mat_steel)
	_jaw_crusher.position = _jaw_origin
	add_child(_jaw_crusher)

	_pulverizer_drum = MeshInstance3D.new()
	var drum_mesh := CylinderMesh.new()
	drum_mesh.top_radius = 0.52
	drum_mesh.bottom_radius = 0.52
	drum_mesh.height = 1.15
	drum_mesh.radial_segments = 12
	_pulverizer_drum.mesh = drum_mesh
	_pulverizer_drum.material_override = mat_steel
	_pulverizer_drum.rotation.x = PI * 0.5
	_pulverizer_drum.position = Vector3(5.05, 1.35, -0.4)
	add_child(_pulverizer_drum)

	_crushing_cones = _build_hazard_cones(Vector3(4.2, 0.28, 1.15))
	add_child(_crushing_cones)

	# Floating 3D Label
	_status_label = Label3D.new()
	_status_label.text = "1. BAZA"
	_status_label.position = Vector3(0.0, 4.1, -0.5)
	_status_label.font_size = 42
	_status_label.pixel_size = 0.015
	_status_label.modulate = Color(1.0, 0.92, 0.55)
	_status_label.outline_size = 8
	_status_label.outline_modulate = Color(0.08, 0.10, 0.14)
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_status_label)

	# Clickable StaticBody3D for raycast selection
	var body := StaticBody3D.new()
	body.set_meta("select_type", "hub")
	body.set_meta("select_id", "baza")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(12.2, 3.4, 6.8)
	col.shape = shape
	col.position = Vector3(0.0, 1.6, 0.0)
	body.add_child(col)
	add_child(body)


func _build_hazard_cones(center_pos: Vector3) -> Node3D:
	var group := Node3D.new()
	group.position = center_pos
	var mat_cone := _make_mat(Color(1.0, 0.42, 0.05), 0.45, 0.0)
	mat_cone.emission_enabled = true
	mat_cone.emission = Color(1.0, 0.35, 0.0)
	mat_cone.emission_energy_multiplier = 0.45
	var mat_stripe := _make_mat(Color(0.98, 0.98, 0.98), 0.5, 0.0)

	for offset_x in [-0.75, 0.0, 0.75]:
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.24
		cm.height = 0.62
		cm.radial_segments = 8
		cone.mesh = cm
		cone.material_override = mat_cone
		cone.position = Vector3(offset_x, 0.31, 0.0)
		group.add_child(cone)

		var stripe := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.13
		sm.bottom_radius = 0.17
		sm.height = 0.14
		sm.radial_segments = 8
		stripe.mesh = sm
		stripe.material_override = mat_stripe
		stripe.position = Vector3(offset_x, 0.34, 0.0)
		group.add_child(stripe)

	return group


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
