class_name WorkshopsScene
extends Node3D

## Scene B: WorkshopsScene (TV Empire Tycoon single-story cutaway 3D rooms)
## Surrounded by sunlit grass lawn, paved asphalt road, concrete sidewalks with curbs,
## perimeter fence, stylized trees, parked truck.glb, warehouse.glb, and Kenney Industrial buildings.
## 5 distinct clickable rooms:
##  1) warehouse (Namunalar ombori)
##  2) cutting   (Kern kesish xonasi - starts broken)
##  3) crushing1 (1-Maydalash xonasi - starts broken)
##  4) crushing2 (2-Maydalash & Konvertlash xonasi)
##  5) lab       (Laboratoriya xonasi - starts locked, uses External Lab until bought)

var _room_data: Dictionary = {}
var _saw_blades: Array[MeshInstance3D] = []
var _jaw_nodes: Array[Dictionary] = []
var _pulv_drums: Array[MeshInstance3D] = []
var _glb_machines: Array[Dictionary] = []
var _anim_time: float = 0.0


func _ready() -> void:
	_build_industrial_compound()
	_build_all_rooms()
	_spawn_yard_forklift()
	GameState.state_changed.connect(_refresh_rooms)
	_refresh_rooms()


func _process(delta: float) -> void:
	var mult: float = GameState.get_global_speed_multiplier()
	_anim_time += delta * mult

	var cut_ok: bool = not GameState.is_workshop_broken("cutting")
	for sb in _saw_blades:
		if sb.visible and cut_ok:
			sb.rotate_x(delta * 16.0 * mult)

	var cr1_ok: bool = not GameState.is_workshop_broken("crushing1")
	for item in _jaw_nodes:
		var n: MeshInstance3D = item["node"]
		var orig: Vector3 = item["origin"]
		if n.visible and cr1_ok:
			n.position = orig + Vector3(sin(_anim_time * 38.0) * 0.05, cos(_anim_time * 32.0) * 0.04, 0.0)
		else:
			n.position = orig

	for pd in _pulv_drums:
		if pd.visible:
			pd.rotate_z(delta * 12.0 * mult)

	for gm in _glb_machines:
		var mnode: Node3D = gm["node"]
		var r_id: String = str(gm["room_id"])
		var phase: float = float(gm["phase"])
		var running: bool = mnode.visible and not GameState.is_workshop_broken(r_id)
		if running:
			var pulse: float = 1.0 + sin(_anim_time * 10.0 + phase) * 0.025
			mnode.scale = Vector3(1.0, pulse, 1.0)
		else:
			mnode.scale = Vector3.ONE


func _build_industrial_compound() -> void:
	var mat_lawn := _make_mat(Color(0.46, 0.68, 0.34), 0.92, 0.0)
	var mat_asphalt := _make_mat(Color(0.24, 0.27, 0.32), 0.88, 0.0)
	var mat_stripe := _make_mat(Color(0.96, 0.84, 0.26), 0.55, 0.0)
	var mat_sidewalk := _make_mat(Color(0.76, 0.78, 0.80), 0.88, 0.0)
	var mat_curb := _make_mat(Color(0.88, 0.89, 0.91), 0.82, 0.0)
	var mat_concrete := _make_mat(Color(0.54, 0.57, 0.60), 0.85, 0.0)
	var mat_wall_outer := _make_mat(Color(0.32, 0.38, 0.48), 0.58, 0.12)
	var mat_trim := _make_mat(Color(0.98, 0.78, 0.18), 0.38, 0.28)

	# Sunlit green lawn base (replaces empty gray void)
	var ground := _make_box(Vector3(80.0, 0.8, 70.0), mat_lawn)
	ground.position = Vector3(0.0, -0.4, 0.0)
	add_child(ground)

	# Sunlit paved asphalt road along the south & side approaches
	var road_south := _make_box(Vector3(76.0, 0.08, 5.2), mat_asphalt)
	road_south.position = Vector3(0.0, 0.04, 12.2)
	add_child(road_south)

	var road_west := _make_box(Vector3(4.6, 0.08, 42.0), mat_asphalt)
	road_west.position = Vector3(-18.2, 0.04, -5.0)
	add_child(road_west)

	var road_east := _make_box(Vector3(4.6, 0.08, 42.0), mat_asphalt)
	road_east.position = Vector3(18.2, 0.04, -5.0)
	add_child(road_east)

	# Dashed yellow road markings on the south road
	for dx in range(-28, 30, 4):
		var dash := _make_box(Vector3(1.9, 0.02, 0.22), mat_stripe)
		dash.position = Vector3(float(dx), 0.09, 12.2)
		add_child(dash)

	# Concrete sidewalks with raised curbs around the workshop compound
	var sw_south := _make_box(Vector3(31.6, 0.14, 2.0), mat_sidewalk)
	sw_south.position = Vector3(0.0, 0.07, 9.0)
	add_child(sw_south)

	var curb_south := _make_box(Vector3(31.8, 0.18, 0.26), mat_curb)
	curb_south.position = Vector3(0.0, 0.09, 9.95)
	add_child(curb_south)

	var sw_west := _make_box(Vector3(1.8, 0.14, 18.8), mat_sidewalk)
	sw_west.position = Vector3(-14.9, 0.07, -0.4)
	add_child(sw_west)

	var sw_east := _make_box(Vector3(1.8, 0.14, 18.8), mat_sidewalk)
	sw_east.position = Vector3(14.9, 0.07, -0.4)
	add_child(sw_east)

	# Main compound concrete courtyard
	var yard := _make_box(Vector3(28.0, 0.16, 18.4), mat_concrete)
	yard.position = Vector3(0.0, 0.08, -0.2)
	add_child(yard)

	# Perimeter fence along north/west/east compound edges
	_build_perimeter_fence()

	# Green stylized trees planted along the sidewalks & lawn
	_build_compound_trees()

	# Outer cutaway building shell (bright warm walls + golden trim)
	var wall_n := _make_box(Vector3(19.6, 2.5, 0.36), mat_wall_outer)
	wall_n.position = Vector3(0.0, 1.4, -7.0)
	add_child(wall_n)

	var wall_w := _make_box(Vector3(0.36, 2.5, 13.0), mat_wall_outer)
	wall_w.position = Vector3(-9.7, 1.4, -0.6)
	add_child(wall_w)

	var wall_e := _make_box(Vector3(0.36, 2.5, 13.0), mat_wall_outer)
	wall_e.position = Vector3(9.7, 1.4, -0.6)
	add_child(wall_e)

	var wall_s := _make_box(Vector3(19.6, 0.48, 0.30), mat_wall_outer)
	wall_s.position = Vector3(0.0, 0.40, 5.8)
	add_child(wall_s)

	var roof_trim_n := _make_box(Vector3(19.9, 0.20, 0.48), mat_trim)
	roof_trim_n.position = Vector3(0.0, 2.74, -7.0)
	add_child(roof_trim_n)

	var roof_trim_w := _make_box(Vector3(0.48, 0.20, 13.2), mat_trim)
	roof_trim_w.position = Vector3(-9.7, 2.74, -0.6)
	add_child(roof_trim_w)

	var roof_trim_e := _make_box(Vector3(0.48, 0.20, 13.2), mat_trim)
	roof_trim_e.position = Vector3(9.7, 2.74, -0.6)
	add_child(roof_trim_e)

	# Warehouse.glb, parked truck.glb, Kenney Industrial neighbors & conveyor line
	_build_external_industrial_props()


func _build_perimeter_fence() -> void:
	var mat_post := _make_mat(Color(0.30, 0.35, 0.42), 0.55, 0.45)
	var mat_rail := _make_mat(Color(0.68, 0.72, 0.78), 0.48, 0.50)

	# North fence posts & rails
	for fx in range(-13, 14, 3):
		var post := _make_box(Vector3(0.14, 1.15, 0.14), mat_post)
		post.position = Vector3(float(fx), 0.65, -9.2)
		add_child(post)
	for ry in [0.55, 1.02]:
		var rail_n := _make_box(Vector3(27.0, 0.08, 0.08), mat_rail)
		rail_n.position = Vector3(0.0, ry, -9.2)
		add_child(rail_n)

	# West & East side fences
	for side_x in [-13.6, 13.6]:
		for fz in range(-9, 9, 3):
			var post_s := _make_box(Vector3(0.14, 1.15, 0.14), mat_post)
			post_s.position = Vector3(side_x, 0.65, float(fz))
			add_child(post_s)
		for ry in [0.55, 1.02]:
			var rail_s := _make_box(Vector3(0.08, 0.08, 17.5), mat_rail)
			rail_s.position = Vector3(side_x, ry, -0.4)
			add_child(rail_s)


func _build_compound_trees() -> void:
	var mat_trunk := _make_mat(Color(0.45, 0.28, 0.14), 0.90, 0.0)
	var mat_leaf_1 := _make_mat(Color(0.22, 0.58, 0.26), 0.85, 0.0)
	var mat_leaf_2 := _make_mat(Color(0.30, 0.68, 0.30), 0.85, 0.0)

	var tree_pts: Array[Vector3] = [
		Vector3(-15.0, 0.14, 7.6), Vector3(-15.0, 0.14, 2.2), Vector3(-15.0, 0.14, -7.8),
		Vector3(15.0, 0.14, 7.6), Vector3(15.0, 0.14, 2.2), Vector3(15.0, 0.14, -7.8),
		Vector3(-10.5, 0.0, 15.8), Vector3(0.0, 0.0, 15.8), Vector3(10.5, 0.0, 15.8)
	]
	for idx in range(tree_pts.size()):
		var tree := Node3D.new()
		tree.position = tree_pts[idx]
		var trunk := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.13
		tm.bottom_radius = 0.19
		tm.height = 1.15
		tm.radial_segments = 6
		trunk.mesh = tm
		trunk.material_override = mat_trunk
		trunk.position = Vector3(0.0, 0.57, 0.0)
		tree.add_child(trunk)

		for k in range(2):
			var cone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.08
			cm.bottom_radius = 0.96 - float(k) * 0.24
			cm.height = 1.25
			cm.radial_segments = 7
			cone.mesh = cm
			cone.material_override = mat_leaf_1 if (idx + k) % 2 == 0 else mat_leaf_2
			cone.position = Vector3(0.0, 1.48 + float(k) * 0.82, 0.0)
			tree.add_child(cone)
		add_child(tree)


func _build_external_industrial_props() -> void:
	# Core Warehouse .glb (normalized height 3.0) beside Namunalar ombori
	var wh_model: Node3D = ModelLoader.load_warehouse(3.0)
	if wh_model != null:
		wh_model.position = Vector3(-12.2, 0.16, -4.0)
		add_child(wh_model)

	# Parked truck.glb on the south sunlit asphalt road (with procedural fallback)
	var parked_truck: Node3D = ModelLoader.load_truck(3.4)
	if parked_truck != null:
		parked_truck.position = Vector3(-7.6, 0.08, 11.4)
		parked_truck.rotation.y = PI * 0.5
		add_child(parked_truck)
	else:
		var mat_truck := _make_mat(Color(0.98, 0.76, 0.10), 0.35, 0.25)
		var fallback_t := _make_box(Vector3(3.2, 1.15, 1.55), mat_truck)
		fallback_t.position = Vector3(-7.6, 0.68, 11.4)
		add_child(fallback_t)

	# Kenney City Industrial neighbor buildings framing the compound
	var bg_specs: Array = [
		{"pos": Vector3(-8.2, 0.0, -13.2), "h": 3.8, "kws": PackedStringArray(["building", "factory", "warehouse", "structure"]), "var": 0, "yaw": 0.0},
		{"pos": Vector3(0.0, 0.0, -13.8), "h": 4.4, "kws": PackedStringArray(["building", "chimney", "factory"]), "var": 1, "yaw": 0.0},
		{"pos": Vector3(8.2, 0.0, -13.2), "h": 3.6, "kws": PackedStringArray(["building", "tank", "silo", "structure"]), "var": 2, "yaw": 0.0},
		{"pos": Vector3(12.2, 0.16, -4.2), "h": 3.2, "kws": PackedStringArray(["building", "silo", "tank", "detail"]), "var": 3, "yaw": -PI * 0.5}
	]
	for sp in bg_specs:
		var b_node: Node3D = ModelLoader.load_industrial_building(sp["kws"] as PackedStringArray, float(sp["h"]), int(sp["var"]))
		if b_node != null:
			b_node.position = sp["pos"] as Vector3
			b_node.rotation.y = float(sp["yaw"])
			add_child(b_node)

	# Kenney Factory conveyor segments linking the interior processing corridor
	for c_idx in range(4):
		var conv: Node3D = ModelLoader.load_factory_prop(PackedStringArray(["conveyor", "pipe"]), 0.65, c_idx)
		if conv != null:
			conv.position = Vector3(-4.5 + float(c_idx) * 3.0, 0.24, -0.82)
			conv.rotation.y = PI * 0.5
			add_child(conv)


func _build_all_rooms() -> void:
	var specs: Array = [
		{"id": "warehouse", "pos": Vector3(-6.3, 0.18, -3.8), "size": Vector3(6.0, 0.12, 5.6), "floor": Color(0.68, 0.60, 0.46)},
		{"id": "cutting",   "pos": Vector3(0.0,  0.18, -3.8), "size": Vector3(6.0, 0.12, 5.6), "floor": Color(0.42, 0.62, 0.72)},
		{"id": "crushing1", "pos": Vector3(6.3,  0.18, -3.8), "size": Vector3(6.0, 0.12, 5.6), "floor": Color(0.72, 0.50, 0.38)},
		{"id": "crushing2", "pos": Vector3(-3.8, 0.18,  2.4), "size": Vector3(10.8, 0.12, 5.8), "floor": Color(0.48, 0.56, 0.68)},
		{"id": "lab",       "pos": Vector3(5.6,  0.18,  2.4), "size": Vector3(7.4, 0.12, 5.8), "floor": Color(0.86, 0.94, 0.96)}
	]

	var mat_div := _make_mat(Color(0.36, 0.42, 0.52), 0.62, 0.12)
	var mat_div_trim := _make_mat(Color(0.96, 0.78, 0.22), 0.40, 0.25)

	for sp in specs:
		var r_id: String = str(sp["id"])
		var r_pos: Vector3 = sp["pos"]
		var r_sz: Vector3 = sp["size"]
		var r_root := Node3D.new()
		r_root.position = r_pos
		add_child(r_root)

		var floor_mesh := _make_box(r_sz, _make_mat(sp["floor"], 0.76, 0.04))
		r_root.add_child(floor_mesh)

		# Low cutaway interior divider border with warm top trim
		var border_n := _make_box(Vector3(r_sz.x, 0.38, 0.14), mat_div)
		border_n.position = Vector3(0.0, 0.22, -r_sz.z * 0.5)
		r_root.add_child(border_n)

		var trim_n := _make_box(Vector3(r_sz.x, 0.06, 0.18), mat_div_trim)
		trim_n.position = Vector3(0.0, 0.43, -r_sz.z * 0.5)
		r_root.add_child(trim_n)

		# 3 Machine slots + 3 Worker slots inside each room
		var machines: Array[Node3D] = []
		var slot_pads: Array[MeshInstance3D] = []
		var workers: Array[Worker3D] = []

		var x_spread: float = minf(2.0, (r_sz.x - 1.6) * 0.34)
		for i in range(3):
			var sx: float = (float(i) - 1.0) * x_spread
			var pad := _make_box(Vector3(1.38, 0.08, 1.38), _make_mat(Color(0.28, 0.33, 0.40), 0.78, 0.0))
			pad.position = Vector3(sx, 0.08, -0.75)
			r_root.add_child(pad)
			slot_pads.append(pad)

			var mach: Node3D = _build_machine_for_room(r_id, i)
			mach.position = Vector3(sx, 0.12, -0.75)
			r_root.add_child(mach)
			machines.append(mach)

			var w := Worker3D.new()
			var vest_col: Color = Color(0.95, 0.96, 0.98) if r_id == "lab" else Color(0.96, 0.52, 0.08)
			var carry: String = "envelope" if (r_id == "crushing2" or r_id == "lab") else "core_box"
			w.setup_route([
				Vector3(sx - 0.55, 0.12, 1.35),
				Vector3(sx + 0.55, 0.12, 1.35),
				Vector3(sx, 0.12, 0.45)
			], 1.85, vest_col, carry)
			r_root.add_child(w)
			workers.append(w)

		var cones: Node3D = _build_hazard_cones(Vector3(0.0, 0.12, 1.1))
		r_root.add_child(cones)

		var lock_cover := _make_box(Vector3(r_sz.x - 0.3, 0.16, r_sz.z - 0.3), _make_mat(Color(0.18, 0.23, 0.32), 0.88, 0.0))
		lock_cover.position = Vector3(0.0, 0.10, 0.0)
		lock_cover.visible = false
		r_root.add_child(lock_cover)

		var lbl := _make_label3d(r_id.to_upper(), Vector3(0.0, 2.55, 0.3), Color(1.0, 0.95, 0.65))
		r_root.add_child(lbl)

		r_root.add_child(_make_click_body("workshop_room", r_id, Vector3(r_sz.x, 2.8, r_sz.z)))

		_room_data[r_id] = {
			"machines": machines,
			"slot_pads": slot_pads,
			"workers": workers,
			"cones": cones,
			"lock_cover": lock_cover,
			"label": lbl
		}


func _build_machine_for_room(room_id: String, slot_idx: int = 0) -> Node3D:
	var m_root := Node3D.new()

	var glb_prop: Node3D = null
	match room_id:
		"warehouse":
			glb_prop = ModelLoader.load_factory_prop(PackedStringArray(["crate", "box", "pallet", "rack"]), 1.15, slot_idx)
		"cutting":
			glb_prop = ModelLoader.load_factory_prop(PackedStringArray(["cutter", "saw", "machine", "robot", "conveyor"]), 1.38, slot_idx)
		"crushing1":
			glb_prop = ModelLoader.load_factory_prop(PackedStringArray(["crusher", "press", "machine", "pipe", "conveyor"]), 1.48, slot_idx)
		"crushing2":
			glb_prop = ModelLoader.load_factory_prop(PackedStringArray(["conveyor", "machine", "robot", "pipe", "box"]), 1.32, slot_idx)
		"lab":
			glb_prop = ModelLoader.load_factory_prop(PackedStringArray(["robot", "scanner", "computer", "machine", "pipe"]), 1.28, slot_idx)

	if glb_prop != null:
		m_root.add_child(glb_prop)
		if room_id != "warehouse":
			_glb_machines.append({"node": m_root, "room_id": room_id, "phase": float(slot_idx) * 1.4})
		return m_root

	var mat_steel := _make_mat(Color(0.84, 0.88, 0.92), 0.25, 0.82)
	var mat_wood := _make_mat(Color(0.70, 0.50, 0.24), 0.82, 0.0)
	var mat_blue := _make_mat(Color(0.20, 0.60, 0.82), 0.38, 0.35)
	var mat_orange := _make_mat(Color(0.92, 0.42, 0.14), 0.42, 0.32)
	var mat_cyan := _make_mat(Color(0.28, 0.88, 1.0), 0.2, 0.2)
	mat_cyan.emission_enabled = true
	mat_cyan.emission = Color(0.20, 0.82, 1.0)
	mat_cyan.emission_energy_multiplier = 1.2

	match room_id:
		"warehouse":
			var rack := _make_box(Vector3(1.15, 1.45, 0.85), _make_mat(Color(0.32, 0.40, 0.52), 0.58, 0.28))
			rack.position = Vector3(0.0, 0.72, 0.0)
			m_root.add_child(rack)
			for k in range(2):
				var crate := _make_box(Vector3(0.92, 0.34, 0.68), mat_wood)
				crate.position = Vector3(0.0, 0.45 + float(k) * 0.55, 0.0)
				m_root.add_child(crate)
		"cutting":
			var table := _make_box(Vector3(1.25, 0.78, 1.05), mat_blue)
			table.position = Vector3(0.0, 0.39, 0.0)
			m_root.add_child(table)
			var saw := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.42
			cyl.bottom_radius = 0.42
			cyl.height = 0.07
			cyl.radial_segments = 14
			saw.mesh = cyl
			saw.material_override = mat_steel
			saw.rotation.z = PI * 0.5
			saw.position = Vector3(0.0, 1.02, 0.0)
			m_root.add_child(saw)
			_saw_blades.append(saw)
		"crushing1":
			var base := _make_box(Vector3(1.25, 0.75, 1.05), mat_orange)
			base.position = Vector3(0.0, 0.38, 0.0)
			m_root.add_child(base)
			var jaw := _make_box(Vector3(0.82, 0.72, 0.78), mat_steel)
			var orig := Vector3(0.0, 1.02, 0.0)
			jaw.position = orig
			m_root.add_child(jaw)
			_jaw_nodes.append({"node": jaw, "origin": orig})
		"crushing2":
			var bench := _make_box(Vector3(1.35, 0.72, 1.05), _make_mat(Color(0.36, 0.48, 0.62), 0.42, 0.38))
			bench.position = Vector3(0.0, 0.36, 0.0)
			m_root.add_child(bench)
			var drum := MeshInstance3D.new()
			var dc := CylinderMesh.new()
			dc.top_radius = 0.36
			dc.bottom_radius = 0.36
			dc.height = 0.92
			dc.radial_segments = 12
			drum.mesh = dc
			drum.material_override = mat_steel
			drum.rotation.x = PI * 0.5
			drum.position = Vector3(0.0, 1.05, 0.0)
			m_root.add_child(drum)
			_pulv_drums.append(drum)
		"lab":
			var desk := _make_box(Vector3(1.35, 0.80, 0.95), _make_mat(Color(0.94, 0.96, 0.99), 0.32, 0.1))
			desk.position = Vector3(0.0, 0.40, 0.0)
			m_root.add_child(desk)
			var spec := _make_box(Vector3(0.68, 0.52, 0.56), mat_cyan)
			spec.position = Vector3(0.0, 1.04, 0.0)
			m_root.add_child(spec)
	return m_root


func _refresh_rooms() -> void:
	var short_names: Dictionary = {
		"warehouse": "OMBOR",
		"cutting": "KESISH",
		"crushing1": "1-MAY",
		"crushing2": "2-MAY",
		"lab": "LAB"
	}

	for r_id in _room_data.keys():
		var rd: Dictionary = _room_data[r_id]
		var st: Dictionary = GameState.workshops.get(r_id, {})
		var cfg: Dictionary = GameState.get_workshop_config(r_id)
		var is_broken: bool = bool(st.get("broken", false))
		var is_unlocked: bool = bool(st.get("unlocked", true))
		var lvl: int = int(st.get("level", 1))
		var m_cnt: int = int(st.get("machines", 1))
		var w_cnt: int = int(st.get("workers", 0))

		var cones: Node3D = rd["cones"]
		cones.visible = is_broken

		var lock_cover: MeshInstance3D = rd["lock_cover"]
		lock_cover.visible = not is_unlocked

		var pads: Array = rd["slot_pads"]
		var machines: Array = rd["machines"]
		var workers: Array = rd["workers"]

		for i in range(3):
			pads[i].visible = is_unlocked and (i < lvl)
			machines[i].visible = is_unlocked and (i < m_cnt)
			workers[i].visible = is_unlocked and (not is_broken) and (i < w_cnt)
			workers[i].is_active = workers[i].visible

		var lbl: Label3D = rd["label"]
		var tag: String = str(short_names.get(r_id, r_id.to_upper()))
		if not is_unlocked:
			lbl.text = "%s • $%s" % [tag, GameState.format_number(float(cfg.get("unlock_cost", 14000.0)))]
			lbl.modulate = Color(0.65, 0.92, 1.0)
		elif is_broken:
			lbl.text = "%s • BUZUK ($%s)" % [tag, GameState.format_number(float(cfg.get("repair_cost", 350.0)))]
			lbl.modulate = Color(1.0, 0.56, 0.24)
		else:
			if r_id == "warehouse":
				lbl.text = "%s • %d/%d" % [tag, GameState.warehouse_cores, GameState.get_warehouse_capacity()]
			elif r_id == "cutting":
				lbl.text = "%s • Lv.%d (%d)" % [tag, lvl, GameState.cut_cores]
			elif r_id == "crushing1":
				lbl.text = "%s • Lv.%d (%d)" % [tag, lvl, GameState.jaw_crushed_cores]
			elif r_id == "crushing2":
				lbl.text = "%s • Lv.%d (%d konv)" % [tag, lvl, GameState.enveloped_samples]
			else:
				lbl.text = "%s • Lv.%d (%d/%d)" % [tag, lvl, m_cnt, lvl]
			lbl.modulate = Color(1.0, 0.95, 0.62)


func _spawn_yard_forklift() -> void:
	var fl := Forklift3D.new()
	fl.setup_route([
		Vector3(-7.5, 0.16, 7.3),
		Vector3(0.0, 0.16, 7.3),
		Vector3(7.5, 0.16, 7.3),
		Vector3(0.0, 0.16, 7.3)
	])
	add_child(fl)


func _build_hazard_cones(center_pos: Vector3) -> Node3D:
	var group := Node3D.new()
	group.position = center_pos
	var mat_cone := _make_mat(Color(1.0, 0.44, 0.06), 0.45, 0.0)
	mat_cone.emission_enabled = true
	mat_cone.emission = Color(1.0, 0.35, 0.0)
	mat_cone.emission_energy_multiplier = 0.55
	for ox in [-0.7, 0.0, 0.7]:
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.22
		cm.height = 0.58
		cm.radial_segments = 8
		cone.mesh = cm
		cone.material_override = mat_cone
		cone.position = Vector3(ox, 0.29, 0.0)
		group.add_child(cone)
	return group


func _make_click_body(sel_type: String, sel_id: String, box_size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("select_type", sel_type)
	body.set_meta("select_id", sel_id)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	col.position = Vector3(0.0, box_size.y * 0.5, 0.0)
	body.add_child(col)
	return body


func _make_label3d(text: String, pos: Vector3, col: Color) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.font_size = 28
	lbl.pixel_size = 0.0075
	lbl.modulate = col
	lbl.outline_size = 7
	lbl.outline_modulate = Color(0.05, 0.07, 0.11)
	lbl.no_depth_test = true
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return lbl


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
