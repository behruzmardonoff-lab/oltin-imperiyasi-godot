class_name GoldQuarry3D
extends Node3D

## Terraced 3D gold pit with animated rotating excavator arm when a quarry is opened.

var _excavator_turret: Node3D
var _excavator_boom: Node3D
var _anim_time: float = 0.0


func _ready() -> void:
	_build_quarry()


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_time += delta * GameState.get_global_speed_multiplier()
	if _excavator_turret != null:
		_excavator_turret.rotation.y = sin(_anim_time * 1.1) * 0.95
	if _excavator_boom != null:
		_excavator_boom.rotation.x = -0.35 + sin(_anim_time * 2.2) * 0.28


func _build_quarry() -> void:
	var mat_terrace_1 := _make_mat(Color(0.68, 0.52, 0.32), 0.92, 0.0)
	var mat_terrace_2 := _make_mat(Color(0.54, 0.40, 0.24), 0.92, 0.0)
	var mat_gold_vein := _make_mat(Color(0.98, 0.80, 0.16), 0.25, 0.78)
	mat_gold_vein.emission_enabled = true
	mat_gold_vein.emission = Color(0.85, 0.62, 0.08)
	mat_gold_vein.emission_energy_multiplier = 0.55

	var mat_yellow := _make_mat(Color(0.96, 0.72, 0.08), 0.38, 0.25)
	var mat_dark := _make_mat(Color(0.16, 0.18, 0.22), 0.8, 0.2)

	# Outer terraced ring
	var ring1 := _make_cyl(3.8, 4.3, 0.55, mat_terrace_1)
	ring1.position = Vector3(0.0, 0.27, 0.0)
	add_child(ring1)

	# Mid terrace
	var ring2 := _make_cyl(2.6, 3.1, 0.42, mat_terrace_2)
	ring2.position = Vector3(0.0, 0.58, 0.0)
	add_child(ring2)

	# Glowing gold ore pit core
	var ore_core := _make_cyl(1.6, 1.8, 0.36, mat_gold_vein)
	ore_core.position = Vector3(0.0, 0.68, 0.0)
	add_child(ore_core)

	# Excavator base tracks on terrace rim
	var tracks := _make_box(Vector3(1.5, 0.35, 1.9), mat_dark)
	tracks.position = Vector3(2.5, 0.72, 1.2)
	add_child(tracks)

	# Rotating Excavator Turret
	_excavator_turret = Node3D.new()
	_excavator_turret.position = Vector3(2.5, 1.05, 1.2)
	add_child(_excavator_turret)

	var cab := _make_box(Vector3(1.25, 0.85, 1.4), mat_yellow)
	cab.position = Vector3(0.0, 0.42, 0.0)
	_excavator_turret.add_child(cab)

	# Articulated Boom Arm
	_excavator_boom = Node3D.new()
	_excavator_boom.position = Vector3(0.0, 0.65, -0.55)
	_excavator_turret.add_child(_excavator_boom)

	var boom := _make_box(Vector3(0.28, 0.30, 2.3), mat_yellow)
	boom.position = Vector3(0.0, 0.45, -1.05)
	boom.rotation.x = 0.35
	_excavator_boom.add_child(boom)

	var stick := _make_box(Vector3(0.22, 1.35, 0.24), mat_yellow)
	stick.position = Vector3(0.0, 0.15, -2.1)
	_excavator_boom.add_child(stick)

	var bucket := _make_box(Vector3(0.55, 0.42, 0.55), mat_dark)
	bucket.position = Vector3(0.0, -0.55, -2.15)
	_excavator_boom.add_child(bucket)


func _make_cyl(r_top: float, r_bot: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	return mi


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
