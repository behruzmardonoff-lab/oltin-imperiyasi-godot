class_name ProcessingBase3D
extends Node3D

## Lumber Inc.-Style 3D Processing Base Centerpiece:
## - Central Core Warehouse with stacked core boxes
## - 3D Core Cutting Workshop (spinning diamond saw + continuous orange 3D spark particles)
## - 3D 2-Stage Crushing Station (vibrating Jaw Crusher + spinning Fine Pulverizer)
## - Outbound Sample Rack
## - 4 Physical 3D Conveyor Belts moving rock cores -> cut half-cores -> crushed chunks -> sealed gold/white sample envelopes
## - 6 Articulated 3D Workers + 1 Yellow 3D Forklift shuttling pallets in the yard.

var _saw_blade: MeshInstance3D
var _spark_nodes: Array[Dictionary] = []
var _jaw_crusher: MeshInstance3D
var _pulverizer_drum: MeshInstance3D

var _cutting_cones: Node3D
var _crushing_cones: Node3D
var _core_stacks: Array[MeshInstance3D] = []
var _outbound_envelopes: Array[MeshInstance3D] = []
var _status_label: Label3D

# Conveyor items: each entry {node, start_x, end_x, z, y, t, stage}
var _conveyor_items: Array[Dictionary] = []

var _jaw_origin: Vector3 = Vector3(2.4, 1.38, -1.0)
var _anim_time: float = 0.0


func _ready() -> void:
	_build_base()
	_build_conveyors()
	_build_sparks()
	_spawn_workers_and_forklift()
	GameState.state_changed.connect(_refresh_visuals)
	_refresh_visuals()


func _process(delta: float) -> void:
	var mult: float = GameState.get_global_speed_multiplier()
	_anim_time += delta * mult

	var cutting_active: bool = not GameState.core_cutting_broken
	var crushing_active: bool = not GameState.crushing_broken

	# Spinning diamond saw + continuous orange 3D spark arcs
	if _saw_blade != null and cutting_active:
		var spd: float = 18.0 if GameState.warehouse_cores > 0 else 5.0
		_saw_blade.rotate_x(delta * spd * mult)

	for sp in _spark_nodes:
		var node: MeshInstance3D = sp["node"]
		if not cutting_active:
			node.visible = false
			continue
		node.visible = true
		var phase: float = fmod(_anim_time * float(sp["speed"]) + float(sp["offset"]), 1.0)
		var origin: Vector3 = Vector3(-0.9, 1.32, -0.78)
		var vx: float = float(sp["vx"])
		var vy: float = float(sp["vy"])
		var vz: float = float(sp["vz"])
		node.position = origin + Vector3(vx * phase, vy * phase - 2.4 * phase * phase, vz * phase)
		var sc: float = maxf(0.1, 1.0 - phase)
		node.scale = Vector3.ONE * sc

	# 2-Stage Crushing: vibrating jaw + spinning pulverizer drum
	if _jaw_crusher != null:
		if crushing_active:
			var amp: float = 0.07 if GameState.cut_cores > 0 else 0.025
			_jaw_crusher.position = _jaw_origin + Vector3(sin(_anim_time * 42.0) * amp, cos(_anim_time * 36.0) * amp, 0.0)
		else:
			_jaw_crusher.position = _jaw_origin

	if _pulverizer_drum != null and crushing_active:
		var p_spd: float = 14.0 if GameState.cut_cores > 0 else 3.5
		_pulverizer_drum.rotate_z(delta * p_spd * mult)

	# Animate items sliding along all 4 physical 3D conveyor belts
	for item in _conveyor_items:
		var stg: int = int(item["stage"])
		var belt_running: bool = false
		if stg == 1:
			belt_running = cutting_active
		elif stg == 2:
			belt_running = cutting_active and crushing_active
		else:
			belt_running = crushing_active

		var mesh_node: Node3D = item["node"]
		mesh_node.visible = belt_running or stg == 1
		if belt_running:
			var t_val: float = fmod(float(item["t"]) + delta * 0.48 * mult, 1.0)
			item["t"] = t_val
			var sx: float = float(item["start_x"])
			var ex: float = float(item["end_x"])
			mesh_node.position = Vector3(lerpf(sx, ex, t_val), float(item["y"]), float(item["z"]))


func _refresh_visuals() -> void:
	if _cutting_cones != null:
		_cutting_cones.visible = GameState.core_cutting_broken
	if _crushing_cones != null:
		_crushing_cones.visible = GameState.crushing_broken

	var fill_ratio: float = clampf(float(GameState.warehouse_cores) / maxf(1.0, float(GameState.get_warehouse_capacity())), 0.0, 1.0)
	var visible_stacks: int = maxi(1, int(ceil(fill_ratio * float(_core_stacks.size()))))
	for i in range(_core_stacks.size()):
		_core_stacks[i].visible = i < visible_stacks

	var env_count: int = mini(_outbound_envelopes.size(), GameState.crushed_samples)
	for i in range(_outbound_envelopes.size()):
		_outbound_envelopes[i].visible = i < env_count

	if _status_label != null:
		var warn: String = ""
		if GameState.core_cutting_broken or GameState.crushing_broken:
			warn = " | TA'MIR KERAK!"
		elif GameState.warehouse_cores >= GameState.get_warehouse_capacity():
			warn = " | OMBOR TO'LA!"
		_status_label.text = "1. BAZA  [%d/%d Kern]%s" % [GameState.warehouse_cores, GameState.get_warehouse_capacity(), warn]


func _build_base() -> void:
	var mat_pad := _make_mat(Color(0.36, 0.39, 0.44), 0.90, 0.0)
	var mat_curb := _make_mat(Color(0.92, 0.72, 0.14), 0.75, 0.0)
	var mat_warehouse := _make_mat(Color(0.22, 0.32, 0.46), 0.65, 0.18)
	var mat_roof := _make_mat(Color(0.86, 0.62, 0.12), 0.45, 0.25)
	var mat_cutting := _make_mat(Color(0.16, 0.56, 0.74), 0.42, 0.40)
	var mat_crusher := _make_mat(Color(0.82, 0.34, 0.12), 0.45, 0.35)
	var mat_pulv := _make_mat(Color(0.34, 0.44, 0.56), 0.40, 0.50)
	var mat_steel := _make_mat(Color(0.84, 0.88, 0.92), 0.22, 0.85)
	var mat_wood := _make_mat(Color(0.66, 0.46, 0.22), 0.85, 0.0)
	var mat_env := _make_mat(Color(0.96, 0.96, 0.92), 0.45, 0.0)

	# Concrete industrial compound pad + yellow safety border
	var pad := _make_box(Vector3(16.6, 0.28, 8.6), mat_pad)
	pad.position = Vector3(0.8, 0.14, 0.0)
	add_child(pad)

	var curb_front := _make_box(Vector3(16.6, 0.08, 0.22), mat_curb)
	curb_front.position = Vector3(0.8, 0.30, 4.2)
	add_child(curb_front)

	# --- STATION 1: Central Core Warehouse (x = -4.8) ---
	var custom_wh: Node3D = ModelLoader.try_load_model("warehouse", Vector3.ONE)
	if custom_wh != null:
		custom_wh.position = Vector3(-4.8, 0.28, -1.0)
		add_child(custom_wh)
	else:
		var wh_body := _make_box(Vector3(3.4, 2.3, 3.2), mat_warehouse)
		wh_body.position = Vector3(-4.8, 1.42, -1.0)
		add_child(wh_body)
		var wh_roof := _make_box(Vector3(3.8, 0.34, 3.6), mat_roof)
		wh_roof.position = Vector3(-4.8, 2.72, -1.0)
		add_child(wh_roof)

	# Stacked wooden core boxes outside Warehouse (avoid integer division!)
	for i in range(6):
		var col_i: int = i % 3
		var row_i: int = int(floor(float(i) / 3.0))
		var crate := _make_box(Vector3(0.76, 0.34, 0.46), mat_wood)
		crate.position = Vector3(-5.7 + float(col_i) * 0.88, 0.45 + float(row_i) * 0.36, 1.15)
		add_child(crate)
		_core_stacks.append(crate)

	# --- STATION 2: Core Cutting Workshop (x = -0.9) ---
	var cut_base := _make_box(Vector3(2.3, 1.15, 2.4), mat_cutting)
	cut_base.position = Vector3(-0.9, 0.84, -1.0)
	add_child(cut_base)

	var cut_arch := _make_box(Vector3(2.1, 0.22, 0.35), mat_roof)
	cut_arch.position = Vector3(-0.9, 2.18, -1.0)
	add_child(cut_arch)

	_saw_blade = MeshInstance3D.new()
	var saw_cyl := CylinderMesh.new()
	saw_cyl.top_radius = 0.64
	saw_cyl.bottom_radius = 0.64
	saw_cyl.height = 0.08
	saw_cyl.radial_segments = 16
	_saw_blade.mesh = saw_cyl
	_saw_blade.material_override = mat_steel
	_saw_blade.rotation.z = PI * 0.5
	_saw_blade.position = Vector3(-0.9, 1.62, -1.0)
	add_child(_saw_blade)

	_cutting_cones = _build_hazard_cones(Vector3(-0.9, 0.28, 0.65))
	add_child(_cutting_cones)

	# --- STATION 3A: Jaw Crusher (x = 2.4) ---
	var crush_base := _make_box(Vector3(2.1, 0.92, 2.3), mat_crusher)
	crush_base.position = Vector3(2.4, 0.74, -1.0)
	add_child(crush_base)

	_jaw_crusher = _make_box(Vector3(1.18, 0.95, 1.18), mat_steel)
	_jaw_crusher.position = _jaw_origin
	add_child(_jaw_crusher)

	# --- STATION 3B: Fine Pulverizer (x = 5.0) ---
	var pulv_base := _make_box(Vector3(1.8, 0.90, 2.2), mat_pulv)
	pulv_base.position = Vector3(5.0, 0.72, -1.0)
	add_child(pulv_base)

	_pulverizer_drum = MeshInstance3D.new()
	var drum_mesh := CylinderMesh.new()
	drum_mesh.top_radius = 0.54
	drum_mesh.bottom_radius = 0.54
	drum_mesh.height = 1.2
	drum_mesh.radial_segments = 12
	_pulverizer_drum.mesh = drum_mesh
	_pulverizer_drum.material_override = mat_steel
	_pulverizer_drum.rotation.x = PI * 0.5
	_pulverizer_drum.position = Vector3(5.0, 1.44, -1.0)
	add_child(_pulverizer_drum)

	_crushing_cones = _build_hazard_cones(Vector3(3.7, 0.28, 0.65))
	add_child(_crushing_cones)

	# --- STATION 4: Outbound Sample Rack (x = 7.4) ---
	var rack_frame := _make_box(Vector3(1.5, 1.65, 2.1), mat_warehouse)
	rack_frame.position = Vector3(7.4, 1.10, -1.0)
	add_child(rack_frame)

	for i in range(6):
		var col_e: int = i % 2
		var row_e: int = int(floor(float(i) / 2.0))
		var env := _make_box(Vector3(0.42, 0.14, 0.34), mat_env)
		env.position = Vector3(7.15 + float(col_e) * 0.5, 0.62 + float(row_e) * 0.42, 0.15)
		add_child(env)
		_outbound_envelopes.append(env)

	# Floating 3D Status Badge
	_status_label = Label3D.new()
	_status_label.text = "1. BAZA"
	_status_label.position = Vector3(0.8, 4.4, -1.0)
	_status_label.font_size = 44
	_status_label.pixel_size = 0.015
	_status_label.modulate = Color(1.0, 0.92, 0.46)
	_status_label.outline_size = 9
	_status_label.outline_modulate = Color(0.06, 0.08, 0.14)
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_status_label)

	# Raycast collider
	var body := StaticBody3D.new()
	body.set_meta("select_type", "hub")
	body.set_meta("select_id", "baza")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(16.6, 3.8, 8.6)
	col.shape = shape
	col.position = Vector3(0.8, 1.8, 0.0)
	body.add_child(col)
	add_child(body)


func _build_conveyors() -> void:
	var mat_belt := _make_mat(Color(0.14, 0.16, 0.19), 0.88, 0.05)
	var mat_rail := _make_mat(Color(0.95, 0.72, 0.12), 0.45, 0.35)
	var mat_rock := _make_mat(Color(0.56, 0.48, 0.38), 0.90, 0.0)
	var mat_half_core := _make_mat(Color(0.76, 0.64, 0.42), 0.80, 0.1)
	var mat_chunk := _make_mat(Color(0.85, 0.68, 0.25), 0.55, 0.35)
	var mat_env := _make_mat(Color(0.97, 0.97, 0.94), 0.4, 0.0)
	var mat_gold := _make_mat(Color(1.0, 0.82, 0.14), 0.25, 0.75)

	# 4 Conveyor segments along z = -1.0
	var segments: Array = [
		{"start_x": -3.1, "end_x": -1.9, "stage": 1},
		{"start_x": 0.2,  "end_x": 1.4,  "stage": 2},
		{"start_x": 3.4,  "end_x": 4.2,  "stage": 3},
		{"start_x": 5.8,  "end_x": 6.7,  "stage": 4}
	]

	for seg in segments:
		var sx: float = float(seg["start_x"])
		var ex: float = float(seg["end_x"])
		var stg: int = int(seg["stage"])
		var length: float = ex - sx
		var mid_x: float = (sx + ex) * 0.5

		var belt := _make_box(Vector3(length, 0.14, 0.68), mat_belt)
		belt.position = Vector3(mid_x, 0.88, -1.0)
		add_child(belt)

		for rz in [-0.36, 0.36]:
			var rail := _make_box(Vector3(length, 0.12, 0.07), mat_rail)
			rail.position = Vector3(mid_x, 0.96, -1.0 + rz)
			add_child(rail)

		# Spawn 2 animated items per belt segment
		for k in range(2):
			var item_root := Node3D.new()
			if stg == 1:
				# Raw cylindrical rock core
				var c := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.11
				cm.bottom_radius = 0.11
				cm.height = 0.44
				cm.radial_segments = 8
				c.mesh = cm
				c.material_override = mat_rock
				c.rotation.z = PI * 0.5
				item_root.add_child(c)
			elif stg == 2:
				# Cut half-core bar
				var hc := _make_box(Vector3(0.42, 0.12, 0.18), mat_half_core)
				item_root.add_child(hc)
			elif stg == 3:
				# Crushed gold-flecked ore chunks
				var ch1 := _make_box(Vector3(0.18, 0.16, 0.18), mat_chunk)
				ch1.position = Vector3(-0.08, 0.0, -0.05)
				var ch2 := _make_box(Vector3(0.15, 0.14, 0.15), mat_rock)
				ch2.position = Vector3(0.09, 0.0, 0.06)
				item_root.add_child(ch1)
				item_root.add_child(ch2)
			else:
				# Sealed white/gold sample envelope
				var env := _make_box(Vector3(0.32, 0.07, 0.24), mat_env)
				var seal := _make_box(Vector3(0.11, 0.08, 0.10), mat_gold)
				item_root.add_child(env)
				item_root.add_child(seal)

			add_child(item_root)
			_conveyor_items.append({
				"node": item_root,
				"start_x": sx,
				"end_x": ex,
				"y": 1.04,
				"z": -1.0,
				"t": float(k) * 0.5,
				"stage": stg
			})


func _build_sparks() -> void:
	var mat_spark := _make_mat(Color(1.0, 0.65, 0.10), 0.1, 0.0)
	mat_spark.emission_enabled = true
	mat_spark.emission = Color(1.0, 0.58, 0.05)
	mat_spark.emission_energy_multiplier = 3.8

	for i in range(10):
		var sp := _make_box(Vector3(0.11, 0.11, 0.11), mat_spark)
		sp.visible = false
		add_child(sp)
		_spark_nodes.append({
			"node": sp,
			"offset": float(i) * 0.1,
			"speed": randf_range(1.6, 2.5),
			"vx": randf_range(-0.9, 0.9),
			"vy": randf_range(1.1, 2.0),
			"vz": randf_range(0.4, 1.3)
		})


func _spawn_workers_and_forklift() -> void:
	# 6 Articulated 3D Workers across the Base yard & stations
	var w1 := Worker3D.new()
	w1.setup_route([Vector3(-5.8, 0.28, 2.2), Vector3(-3.6, 0.28, 2.2), Vector3(-3.6, 0.28, 1.1)], 2.2, Color(0.96, 0.50, 0.08), "core_box")
	add_child(w1)

	var w2 := Worker3D.new()
	w2.setup_route([Vector3(-3.8, 0.28, 1.8), Vector3(-0.9, 0.28, 1.8), Vector3(-0.9, 0.28, 0.8)], 2.4, Color(0.95, 0.82, 0.12), "core_box")
	w2.require_cutting_repaired = true
	add_child(w2)

	var w3 := Worker3D.new()
	w3.setup_route([Vector3(-0.5, 0.28, 2.0), Vector3(2.4, 0.28, 2.0), Vector3(2.4, 0.28, 0.9)], 2.5, Color(0.28, 0.86, 0.36), "core_box")
	w3.require_crushing_repaired = true
	add_child(w3)

	var w4 := Worker3D.new()
	w4.setup_route([Vector3(4.8, 0.28, 1.9), Vector3(7.4, 0.28, 1.9), Vector3(7.4, 0.28, 0.7)], 2.3, Color(0.96, 0.50, 0.08), "envelope")
	w4.require_crushing_repaired = true
	add_child(w4)

	var w5 := Worker3D.new()
	w5.setup_route([Vector3(7.2, 0.28, 2.8), Vector3(3.2, 0.28, 3.3), Vector3(-1.2, 0.28, 3.3), Vector3(3.2, 0.28, 3.3)], 2.1, Color(0.20, 0.74, 0.96), "envelope")
	add_child(w5)

	var w6 := Worker3D.new()
	w6.setup_route([Vector3(-6.2, 0.28, 3.2), Vector3(-2.4, 0.28, 3.2), Vector3(-4.8, 0.28, 1.8)], 2.0, Color(0.95, 0.82, 0.12), "core_box")
	add_child(w6)

	# Yellow 3D Forklift shuttling pallets along the front yard
	var forklift := Forklift3D.new()
	forklift.setup_route([
		Vector3(-5.6, 0.28, 3.4),
		Vector3(0.8, 0.28, 3.4),
		Vector3(6.6, 0.28, 3.4),
		Vector3(0.8, 0.28, 3.4)
	])
	add_child(forklift)


func _build_hazard_cones(center_pos: Vector3) -> Node3D:
	var group := Node3D.new()
	group.position = center_pos
	var mat_cone := _make_mat(Color(1.0, 0.42, 0.05), 0.45, 0.0)
	mat_cone.emission_enabled = true
	mat_cone.emission = Color(1.0, 0.35, 0.0)
	mat_cone.emission_energy_multiplier = 0.5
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
