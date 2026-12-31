class_name GoldQuarry3D
extends Node3D

## Terraced 3D golden rock pit with glittering gold veins and an animated 3D Excavator
## rotating its cab and scooping gold ore.

var _excavator_turret: Node3D
var _excavator_boom: Node3D
var _gold_nuggets: Array[Node3D] = []
var _anim_time: float = 0.0


func _ready() -> void:
	_build_quarry()


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_time += delta * GameState.get_global_speed_multiplier()
	if _excavator_turret != null:
		_excavator_turret.rotation.y = sin(_anim_time * 1.15) * 0.95
	if _excavator_boom != null:
		_excavator_boom.rotation.x = -0.35 + sin(_anim_time * 2.3) * 0.30
	for i in range(_gold_nuggets.size()):
		var n: Node3D = _gold_nuggets[i]
		n.rotation.y += delta * (0.6 + float(i) * 0.15)


func _build_quarry() -> void:
	var mat_terrace_1 := _make_mat(Color(0.72, 0.54, 0.32), 0.90, 0.0)
	var mat_terrace_2 := _make_mat(Color(0.56, 0.40, 0.23), 0.90, 0.0)
	var mat_gold_vein := _make_mat(Color(1.0, 0.82, 0.14), 0.22, 0.82)
	mat_gold_vein.emission_enabled = true
	mat_gold_vein.emission = Color(0.95, 0.70, 0.08)
	mat_gold_vein.emission_energy_multiplier = 0.75

	var mat_yellow := _make_mat(Color(0.98, 0.74, 0.08), 0.35, 0.25)
	var mat_dark := _make_mat(Color(0.16, 0.18, 0.22), 0.8, 0.2)

	var ring1 := _make_cyl(3.8, 4.3, 0.55, mat_terrace_1)
	ring1.position = Vector3(0.0, 0.27, 0.0)
	add_child(ring1)

	var ring2 := _make_cyl(2.6, 3.1, 0.42, mat_terrace_2)
	ring2.position = Vector3(0.0, 0.58, 0.0)
	add_child(ring2)

	var ore_core := _make_cyl(1.65, 1.85, 0.36, mat_gold_vein)
	ore_core.position = Vector3(0.0, 0.68, 0.0)
	add_child(ore_core)

	# Glittering gold ore boulders inside pit (Gold rocks.glb / Gold.glb with procedural fallback)
	var nugget_pos: Array[Vector3] = [
		Vector3(-0.7, 0.86, -0.4),
		Vector3(0.6, 0.86, 0.3),
		Vector3(-0.2, 0.86, 0.75),
		Vector3(0.5, 0.86, -0.65)
	]
	for idx in range(nugget_pos.size()):
		var np: Vector3 = nugget_pos[idx]
		var gold_model: Node3D = ModelLoader.load_gold_rocks(0.68) if idx % 2 == 0 else ModelLoader.load_gold_bar(0.45)
		if gold_model == null:
			gold_model = ModelLoader.load_gold_rocks(0.68)
		if gold_model != null:
			gold_model.position = np
			gold_model.rotation.y = float(idx) * 1.15
			add_child(gold_model)
			_gold_nuggets.append(gold_model)
		else:
			var nug := _make_box(Vector3(0.42, 0.32, 0.38), mat_gold_vein)
			nug.position = np + Vector3(0.0, 0.12, 0.0)
			nug.rotation = Vector3(0.3, 0.6, 0.2)
			add_child(nug)
			_gold_nuggets.append(nug)

	# Optional external excavator .glb
	var custom_exc: Node3D = ModelLoader.try_load_model("excavator", Vector3.ONE)
	if custom_exc != null:
		custom_exc.position = Vector3(2.4, 0.6, 1.1)
		add_child(custom_exc)
		_excavator_turret = custom_exc
		return

	var tracks := _make_box(Vector3(1.5, 0.35, 1.9), mat_dark)
	tracks.position = Vector3(2.5, 0.72, 1.2)
	add_child(tracks)

	_excavator_turret = Node3D.new()
	_excavator_turret.position = Vector3(2.5, 1.05, 1.2)
	add_child(_excavator_turret)

	var cab := _make_box(Vector3(1.25, 0.85, 1.4), mat_yellow)
	cab.position = Vector3(0.0, 0.42, 0.0)
	_excavator_turret.add_child(cab)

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
