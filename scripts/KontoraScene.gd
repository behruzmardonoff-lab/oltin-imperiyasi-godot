class_name KontoraScene
extends Node3D

## Scene C: KontoraScene (TV Empire Tycoon cutaway 3D HQ in the city)
## Surrounded by paved city streets, divided into 4 unlockable/expandable cutaway rooms:
##  1) geologlar  (Geologlar xonasi)
##  2) menejerlar (Menejerlar xonasi)
##  3) logistika  (Logistika xonasi)
##  4) sotuv      (Sotuv bo'limi)
## Unlocking a room, buying desks/equipment, and hiring staff visually populates the 3D office!

var _room_data: Dictionary = {}


func _ready() -> void:
	_build_city_block_and_hq_shell()
	_build_kontora_rooms()
	GameState.state_changed.connect(_refresh_rooms)
	_refresh_rooms()


func _build_city_block_and_hq_shell() -> void:
	var mat_asphalt := _make_mat(Color(0.22, 0.25, 0.30), 0.88, 0.0)
	var mat_sidewalk := _make_mat(Color(0.56, 0.58, 0.62), 0.90, 0.0)
	var mat_wall := _make_mat(Color(0.18, 0.24, 0.34), 0.50, 0.20)
	var mat_gold := _make_mat(Color(0.96, 0.78, 0.16), 0.28, 0.68)
	var mat_car_1 := _make_mat(Color(0.84, 0.24, 0.22), 0.35, 0.3)
	var mat_car_2 := _make_mat(Color(0.22, 0.54, 0.86), 0.35, 0.3)

	# Paved city street base
	var street := _make_box(Vector3(72.0, 0.8, 62.0), mat_asphalt)
	street.position = Vector3(0.0, -0.4, 0.0)
	add_child(street)

	# Road lane markings along the south boulevard
	var mat_stripe := _make_mat(Color(0.96, 0.84, 0.28), 0.55, 0.0)
	for dx in range(-26, 28, 4):
		var dash := _make_box(Vector3(1.8, 0.02, 0.22), mat_stripe)
		dash.position = Vector3(float(dx), 0.02, 12.6)
		add_child(dash)

	# Raised city sidewalk block with bright curb
	var sidewalk := _make_box(Vector3(24.0, 0.22, 18.0), mat_sidewalk)
	sidewalk.position = Vector3(0.0, 0.11, 0.0)
	add_child(sidewalk)

	var curb_s := _make_box(Vector3(24.2, 0.25, 0.28), _make_mat(Color(0.84, 0.86, 0.89), 0.82, 0.0))
	curb_s.position = Vector3(0.0, 0.12, 9.05)
	add_child(curb_s)

	# Parked stylized city cars on the south street
	var car1 := _make_box(Vector3(2.8, 0.95, 1.45), mat_car_1)
	car1.position = Vector3(-6.0, 0.52, 10.6)
	add_child(car1)
	var car2 := _make_box(Vector3(2.8, 0.95, 1.45), mat_car_2)
	car2.position = Vector3(5.5, 0.52, 10.6)
	add_child(car2)

	# Cutaway HQ outer walls (tall back/sides, low front cutaway)
	var wall_n := _make_box(Vector3(19.2, 2.6, 0.35), mat_wall)
	wall_n.position = Vector3(0.0, 1.5, -6.8)
	add_child(wall_n)

	var wall_w := _make_box(Vector3(0.35, 2.6, 13.6), mat_wall)
	wall_w.position = Vector3(-9.5, 1.5, 0.0)
	add_child(wall_w)

	var wall_e := _make_box(Vector3(0.35, 2.6, 13.6), mat_wall)
	wall_e.position = Vector3(9.5, 1.5, 0.0)
	add_child(wall_e)

	var wall_s := _make_box(Vector3(19.2, 0.48, 0.30), mat_wall)
	wall_s.position = Vector3(0.0, 0.46, 6.8)
	add_child(wall_s)

	var crown := _make_box(Vector3(19.4, 0.22, 0.46), mat_gold)
	crown.position = Vector3(0.0, 2.9, -6.8)
	add_child(crown)

	# Optional Kenney Industrial city structures framing the HQ block
	_build_city_backdrop_structures()


func _build_city_backdrop_structures() -> void:
	var city_specs: Array = [
		{"pos": Vector3(-13.8, 0.0, -5.5), "h": 4.2, "kws": PackedStringArray(["building", "structure", "factory"]), "var": 0, "yaw": PI * 0.5},
		{"pos": Vector3(-6.2, 0.0, -11.6), "h": 4.8, "kws": PackedStringArray(["building", "structure"]), "var": 1, "yaw": 0.0},
		{"pos": Vector3(6.2, 0.0, -11.6), "h": 4.5, "kws": PackedStringArray(["building", "structure"]), "var": 2, "yaw": 0.0},
		{"pos": Vector3(13.8, 0.0, -5.5), "h": 4.0, "kws": PackedStringArray(["building", "structure", "factory"]), "var": 3, "yaw": -PI * 0.5}
	]
	for sp in city_specs:
		var b_node: Node3D = ModelLoader.load_industrial_building(sp["kws"] as PackedStringArray, float(sp["h"]), int(sp["var"]))
		if b_node != null:
			b_node.position = sp["pos"] as Vector3
			b_node.rotation.y = float(sp["yaw"])
			add_child(b_node)


func _build_kontora_rooms() -> void:
	var specs: Array = [
		{"id": "geologlar",  "pos": Vector3(-4.6, 0.24, -3.2), "carpet": Color(0.32, 0.58, 0.48), "suit": Color(0.20, 0.62, 0.46)},
		{"id": "menejerlar", "pos": Vector3(4.6,  0.24, -3.2), "carpet": Color(0.34, 0.48, 0.70), "suit": Color(0.22, 0.44, 0.82)},
		{"id": "logistika",  "pos": Vector3(-4.6, 0.24,  3.2), "carpet": Color(0.66, 0.52, 0.34), "suit": Color(0.88, 0.54, 0.16)},
		{"id": "sotuv",      "pos": Vector3(4.6,  0.24,  3.2), "carpet": Color(0.64, 0.54, 0.26), "suit": Color(0.92, 0.74, 0.14)}
	]

	var mat_desk := _make_mat(Color(0.80, 0.66, 0.44), 0.52, 0.05)
	var mat_screen := _make_mat(Color(0.32, 0.84, 1.0), 0.2, 0.1)
	mat_screen.emission_enabled = true
	mat_screen.emission = Color(0.25, 0.78, 0.98)
	mat_screen.emission_energy_multiplier = 1.15
	var mat_gold_bar := _make_mat(Color(1.0, 0.84, 0.16), 0.18, 0.88)
	mat_gold_bar.emission_enabled = true
	mat_gold_bar.emission = Color(0.95, 0.72, 0.10)
	mat_gold_bar.emission_energy_multiplier = 0.50

	for sp in specs:
		var r_id: String = str(sp["id"])
		var r_root := Node3D.new()
		r_root.position = sp["pos"]
		add_child(r_root)

		var floor_m := _make_box(Vector3(8.6, 0.10, 5.8), _make_mat(sp["carpet"], 0.80, 0.0))
		r_root.add_child(floor_m)

		var desks: Array[Node3D] = []
		var staff_nodes: Array[Worker3D] = []

		for i in range(3):
			var sx: float = (float(i) - 1.0) * 2.55
			var desk_root := Node3D.new()
			desk_root.position = Vector3(sx, 0.08, -0.8)
			r_root.add_child(desk_root)

			var top := _make_box(Vector3(1.75, 0.14, 0.95), mat_desk)
			top.position = Vector3(0.0, 0.72, 0.0)
			desk_root.add_child(top)
			var leg_l := _make_box(Vector3(0.14, 0.70, 0.82), mat_desk)
			leg_l.position = Vector3(-0.76, 0.35, 0.0)
			desk_root.add_child(leg_l)
			var leg_r := _make_box(Vector3(0.14, 0.70, 0.82), mat_desk)
			leg_r.position = Vector3(0.76, 0.35, 0.0)
			desk_root.add_child(leg_r)
			var mon := _make_box(Vector3(0.68, 0.44, 0.08), mat_screen)
			mon.position = Vector3(0.0, 1.04, -0.22)
			desk_root.add_child(mon)

			# Small gold bar on each Sales room desk (Gold.glb with procedural fallback)
			if r_id == "sotuv":
				var desk_gold: Node3D = _make_gold_bar_node(0.24, mat_gold_bar)
				desk_gold.position = Vector3(0.50, 0.79, 0.14)
				desk_gold.rotation.y = 0.35
				desk_root.add_child(desk_gold)

			desks.append(desk_root)

			var person := Worker3D.new()
			person.is_office_staff = true
			person.vest_color = sp["suit"]
			person.carry_type = "none"
			person.position = Vector3(sx, 0.08, 0.25)
			person.rotation.y = PI
			r_root.add_child(person)
			staff_nodes.append(person)

		# Gold bar display pedestal inside Kontora Sales (sotuv) room
		var gold_display: Node3D = null
		if r_id == "sotuv":
			gold_display = Node3D.new()
			gold_display.position = Vector3(0.0, 0.08, 1.85)
			r_root.add_child(gold_display)

			var ped := _make_box(Vector3(2.2, 0.48, 0.85), _make_mat(Color(0.24, 0.28, 0.36), 0.42, 0.35))
			ped.position = Vector3(0.0, 0.24, 0.0)
			gold_display.add_child(ped)

			var bar_offsets: Array[Vector3] = [
				Vector3(-0.62, 0.48, 0.0),
				Vector3(0.0, 0.48, 0.0),
				Vector3(0.62, 0.48, 0.0),
				Vector3(-0.30, 0.72, -0.02),
				Vector3(0.30, 0.72, -0.02)
			]
			for idx in range(bar_offsets.size()):
				var bar_node: Node3D = _make_gold_bar_node(0.26, mat_gold_bar)
				bar_node.position = bar_offsets[idx]
				bar_node.rotation.y = (float(idx) - 2.0) * 0.08
				gold_display.add_child(bar_node)

		var lock_cover := _make_box(Vector3(8.3, 0.16, 5.5), _make_mat(Color(0.16, 0.20, 0.28), 0.90, 0.0))
		lock_cover.position = Vector3(0.0, 0.10, 0.0)
		r_root.add_child(lock_cover)

		var lbl := _make_label3d(r_id.to_upper(), Vector3(0.0, 2.65, 0.25), Color(1.0, 0.94, 0.50))
		r_root.add_child(lbl)

		r_root.add_child(_make_click_body("kontora_room", r_id, Vector3(8.6, 2.8, 5.8)))

		_room_data[r_id] = {
			"desks": desks,
			"staff": staff_nodes,
			"gold_display": gold_display,
			"lock_cover": lock_cover,
			"label": lbl
		}


func _make_gold_bar_node(target_h: float, fallback_mat: Material) -> Node3D:
	var bar_model: Node3D = ModelLoader.load_gold_bar(target_h)
	if bar_model != null:
		return bar_model
	var holder := Node3D.new()
	var bar_mesh := _make_box(Vector3(target_h * 1.9, target_h, target_h * 0.95), fallback_mat)
	bar_mesh.position = Vector3(0.0, target_h * 0.5, 0.0)
	holder.add_child(bar_mesh)
	return holder


func _refresh_rooms() -> void:
	var short_names: Dictionary = {
		"geologlar": "GEOLOGLAR",
		"menejerlar": "MENEJERLAR",
		"logistika": "LOGISTIKA",
		"sotuv": "SOTUV"
	}

	for r_id in _room_data.keys():
		var rd: Dictionary = _room_data[r_id]
		var st: Dictionary = GameState.kontora.get(r_id, {})
		var cfg: Dictionary = GameState.get_kontora_config(r_id)
		var is_unlocked: bool = bool(st.get("unlocked", false))
		var lvl: int = int(st.get("level", 1))
		var d_cnt: int = int(st.get("desks", 1))
		var s_cnt: int = int(st.get("staff", 0))

		var lock_cover: MeshInstance3D = rd["lock_cover"]
		lock_cover.visible = not is_unlocked

		var gold_display: Node3D = rd["gold_display"]
		if gold_display != null:
			gold_display.visible = is_unlocked

		var desks: Array = rd["desks"]
		var staff_nodes: Array = rd["staff"]
		for i in range(3):
			desks[i].visible = is_unlocked and (i < d_cnt)
			staff_nodes[i].visible = is_unlocked and (i < s_cnt)
			staff_nodes[i].is_active = staff_nodes[i].visible

		var lbl: Label3D = rd["label"]
		var tag: String = str(short_names.get(r_id, r_id.to_upper()))
		if not is_unlocked:
			lbl.text = "%s • $%s" % [tag, GameState.format_number(float(cfg.get("unlock_cost", 650.0)))]
			lbl.modulate = Color(0.76, 0.88, 0.98)
		else:
			var pct: int = int(roundf(GameState.get_kontora_bonus(r_id) * 100.0))
			lbl.text = "%s +%d%% • Lv.%d" % [tag, pct, lvl]
			lbl.modulate = Color(1.0, 0.92, 0.42)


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
