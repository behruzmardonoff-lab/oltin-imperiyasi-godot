class_name FieldDepotScene
extends Node3D

## Scene A: FieldDepotScene (Truck Depot top-down 3D style)
## - Up to 3 Drilling Rigs (1/3, 2/3, 3/3) on dedicated pads
## - Animated 3D CoreTruck3D pickups driving along a Path3D yard road
## - 3D field workers loading wooden core boxes
## - 4 dynamic biomes: golden_desert (300m), red_canyon (500m), alpine_mountains (1000m), frozen_north (2000m)

var _mat_ground: StandardMaterial3D
var _mat_cliff_low: StandardMaterial3D
var _mat_cliff_top: StandardMaterial3D
var _mat_road: StandardMaterial3D
var _mat_tree_leaf: StandardMaterial3D
var _mat_rock: StandardMaterial3D

var _pad_rigs: Array[DrillingRig3D] = []
var _pad_empty_beacons: Array[MeshInstance3D] = []
var _pad_gold_piles: Array[Node3D] = []
var _pad_labels: Array[Label3D] = []
var _core_crates: Array[Node3D] = []
var _contract_label: Label3D


func _ready() -> void:
	_init_biome_materials()
	_build_depot_terrain()
	_build_drilling_pads()
	_build_loading_bay_and_workers()
	_build_yard_truck_route()

	GameState.state_changed.connect(_refresh_visuals)
	GameState.contract_started.connect(_on_contract_started)
	apply_biome(GameState.get_active_biome())
	_refresh_visuals()


func _init_biome_materials() -> void:
	_mat_ground = _make_mat(Color(0.86, 0.72, 0.46), 0.94, 0.0)
	_mat_cliff_low = _make_mat(Color(0.70, 0.50, 0.30), 0.92, 0.0)
	_mat_cliff_top = _make_mat(Color(0.82, 0.65, 0.42), 0.90, 0.0)
	_mat_road = _make_mat(Color(0.58, 0.44, 0.28), 0.94, 0.0)
	_mat_tree_leaf = _make_mat(Color(0.24, 0.52, 0.26), 0.88, 0.0)
	_mat_rock = _make_mat(Color(0.56, 0.48, 0.40), 0.92, 0.0)


func apply_biome(biome_id: String) -> void:
	match biome_id:
		"red_canyon":
			_mat_ground.albedo_color = Color(0.78, 0.42, 0.26)
			_mat_cliff_low.albedo_color = Color(0.62, 0.24, 0.14)
			_mat_cliff_top.albedo_color = Color(0.84, 0.48, 0.30)
			_mat_road.albedo_color = Color(0.48, 0.26, 0.18)
			_mat_tree_leaf.albedo_color = Color(0.32, 0.46, 0.20)
			_mat_rock.albedo_color = Color(0.58, 0.28, 0.18)
		"alpine_mountains":
			_mat_ground.albedo_color = Color(0.46, 0.56, 0.44)
			_mat_cliff_low.albedo_color = Color(0.38, 0.42, 0.48)
			_mat_cliff_top.albedo_color = Color(0.92, 0.95, 0.98)
			_mat_road.albedo_color = Color(0.36, 0.38, 0.40)
			_mat_tree_leaf.albedo_color = Color(0.14, 0.36, 0.22)
			_mat_rock.albedo_color = Color(0.44, 0.48, 0.52)
		"frozen_north":
			_mat_ground.albedo_color = Color(0.84, 0.90, 0.96)
			_mat_cliff_low.albedo_color = Color(0.52, 0.68, 0.82)
			_mat_cliff_top.albedo_color = Color(0.94, 0.97, 1.0)
			_mat_road.albedo_color = Color(0.54, 0.62, 0.70)
			_mat_tree_leaf.albedo_color = Color(0.34, 0.58, 0.62)
			_mat_rock.albedo_color = Color(0.60, 0.72, 0.84)
		_:
			# golden_desert
			_mat_ground.albedo_color = Color(0.86, 0.72, 0.46)
			_mat_cliff_low.albedo_color = Color(0.70, 0.50, 0.30)
			_mat_cliff_top.albedo_color = Color(0.82, 0.65, 0.42)
			_mat_road.albedo_color = Color(0.58, 0.44, 0.28)
			_mat_tree_leaf.albedo_color = Color(0.24, 0.52, 0.26)
			_mat_rock.albedo_color = Color(0.56, 0.48, 0.40)


func _on_contract_started(_contract_id: String, biome: String) -> void:
	apply_biome(biome)
	_refresh_visuals()


func _refresh_visuals() -> void:
	var active_rigs: int = GameState.field_rigs_count
	var drilling: bool = not GameState.contract_completed_ready
	for i in range(3):
		var built: bool = i < active_rigs
		_pad_rigs[i].visible = built
		_pad_rigs[i].is_drilling = built and drilling
		_pad_empty_beacons[i].visible = not built
		if i < _pad_gold_piles.size():
			_pad_gold_piles[i].visible = built
		if built:
			_pad_labels[i].text = "BURG'U #%d • Lv.%d" % [i + 1, GameState.field_rig_level]
			_pad_labels[i].modulate = Color(1.0, 0.92, 0.40)
		else:
			_pad_labels[i].text = "+ BURG'U #%d" % (i + 1)
			_pad_labels[i].modulate = Color(0.75, 0.90, 1.0)

	var visible_crates: int = mini(_core_crates.size(), maxi(1, int(ceil(float(GameState.field_cores) / 2.0))))
	for i in range(_core_crates.size()):
		_core_crates[i].visible = i < visible_crates

	var cfg: Dictionary = GameState.get_active_contract_config()
	var target_d: float = float(cfg.get("target_depth_m", 300.0))
	var status_str: String = "BAJARILDI!" if GameState.contract_completed_ready else "%.0f/%.0fm" % [GameState.contract_depth_m, target_d]
	_contract_label.text = "YUKLASH • %s • %d kern" % [status_str, GameState.field_cores]


func _build_depot_terrain() -> void:
	var ground := _make_box(Vector3(70.0, 0.8, 56.0), _mat_ground)
	ground.position = Vector3(0.0, -0.4, 0.0)
	add_child(ground)

	# Depot gravel yard pad
	var yard := _make_box(Vector3(21.0, 0.14, 15.5), _make_mat(Color(0.46, 0.44, 0.40), 0.92, 0.0))
	yard.position = Vector3(0.0, 0.07, -1.2)
	add_child(yard)

	# Yard perimeter road
	var road_s := _make_box(Vector3(24.0, 0.08, 2.8), _mat_road)
	road_s.position = Vector3(0.0, 0.06, 7.6)
	add_child(road_s)
	var road_w := _make_box(Vector3(2.8, 0.08, 16.0), _mat_road)
	road_w.position = Vector3(-11.2, 0.06, 0.8)
	add_child(road_w)
	var road_e := _make_box(Vector3(2.8, 0.08, 16.0), _mat_road)
	road_e.position = Vector3(11.2, 0.06, 0.8)
	add_child(road_e)

	# Stepped cliffs framing the northern & side horizons
	var cliffs: Array = [
		[Vector3(-14.0, 0.0, -15.5), Vector3(12.0, 4.6, 7.0)],
		[Vector3(0.0, 0.0, -17.0), Vector3(15.0, 6.2, 8.0)],
		[Vector3(14.5, 0.0, -15.5), Vector3(12.0, 5.0, 7.0)],
		[Vector3(-19.5, 0.0, -5.0), Vector3(7.0, 4.0, 11.0)],
		[Vector3(19.5, 0.0, -5.0), Vector3(7.0, 4.2, 11.0)]
	]
	for cl in cliffs:
		var pos: Vector3 = cl[0]
		var sz: Vector3 = cl[1]
		var b_step := _make_box(sz, _mat_cliff_low)
		b_step.position = pos + Vector3(0.0, sz.y * 0.5, 0.0)
		add_child(b_step)
		var t_sz := Vector3(sz.x * 0.62, sz.y * 0.36, sz.z * 0.62)
		var t_step := _make_box(t_sz, _mat_cliff_top)
		t_step.position = pos + Vector3(0.0, sz.y + t_sz.y * 0.45, 0.0)
		add_child(t_step)

	# Trees & boulders using biome materials
	var tree_pts: Array[Vector3] = [
		Vector3(-14.5, 0.0, 3.5), Vector3(-13.8, 0.0, -8.5),
		Vector3(14.5, 0.0, 3.5), Vector3(14.2, 0.0, -8.2),
		Vector3(-8.5, 0.0, -11.2), Vector3(8.5, 0.0, -11.2)
	]
	var mat_trunk := _make_mat(Color(0.42, 0.27, 0.15), 0.9, 0.0)
	for tp in tree_pts:
		var tree := Node3D.new()
		tree.position = tp
		var trunk := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.14
		tm.bottom_radius = 0.20
		tm.height = 1.1
		tm.radial_segments = 6
		trunk.mesh = tm
		trunk.material_override = mat_trunk
		trunk.position = Vector3(0.0, 0.55, 0.0)
		tree.add_child(trunk)
		for k in range(2):
			var cone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.06
			cm.bottom_radius = 1.0 - float(k) * 0.24
			cm.height = 1.3
			cm.radial_segments = 6
			cone.mesh = cm
			cone.material_override = _mat_tree_leaf
			cone.position = Vector3(0.0, 1.5 + float(k) * 0.85, 0.0)
			tree.add_child(cone)
		add_child(tree)

	# Perimeter rocks & boulders (Rock Medium.glb varied 1.2..2.8 scale & random Y rotation)
	var rock_specs: Array = [
		{"pos": Vector3(-13.2, 0.0, -2.5), "h": 1.45},
		{"pos": Vector3(13.4, 0.0, -2.0), "h": 1.85},
		{"pos": Vector3(-4.2, 0.0, -11.0), "h": 1.35},
		{"pos": Vector3(4.5, 0.0, -11.0), "h": 1.65},
		{"pos": Vector3(-14.6, 0.0, 6.2), "h": 1.25},
		{"pos": Vector3(14.8, 0.0, 6.0), "h": 1.40},
		{"pos": Vector3(-9.6, 0.0, -10.8), "h": 2.15},
		{"pos": Vector3(9.8, 0.0, -10.6), "h": 2.05},
		{"pos": Vector3(-15.4, 0.0, -9.2), "h": 2.75},
		{"pos": Vector3(15.6, 0.0, -9.0), "h": 2.55},
		{"pos": Vector3(-16.2, 0.0, 1.5), "h": 2.25},
		{"pos": Vector3(16.2, 0.0, 1.2), "h": 2.40}
	]
	for rs in rock_specs:
		var rp: Vector3 = rs["pos"]
		var rh: float = float(rs["h"])
		var ryaw: float = randf_range(0.0, TAU)
		var rock_model: Node3D = ModelLoader.load_rock(rh)
		if rock_model != null:
			rock_model.position = rp
			rock_model.rotation.y = ryaw
			add_child(rock_model)
		else:
			var r := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = rh * 0.52
			sm.height = rh * 0.78
			sm.radial_segments = 6
			sm.rings = 3
			r.mesh = sm
			r.material_override = _mat_rock
			r.position = rp + Vector3(0.0, rh * 0.28, 0.0)
			r.rotation.y = ryaw
			add_child(r)

	# Glittering gold ore clusters inside the Field site (Gold rocks.glb & Gold.glb with fallback)
	_build_field_gold_clusters()


func _build_field_gold_clusters() -> void:
	var mat_gold_ore := _make_mat(Color(1.0, 0.82, 0.14), 0.22, 0.82)
	mat_gold_ore.emission_enabled = true
	mat_gold_ore.emission = Color(0.95, 0.72, 0.10)
	mat_gold_ore.emission_energy_multiplier = 0.65

	var ore_spots: Array = [
		{"pos": Vector3(-8.8, 0.14, -5.8), "h": 1.05, "yaw": 0.4, "bar": false},
		{"pos": Vector3(-3.3, 0.14, -6.8), "h": 0.90, "yaw": 1.8, "bar": false},
		{"pos": Vector3(3.3, 0.14, -6.8), "h": 0.95, "yaw": 2.9, "bar": false},
		{"pos": Vector3(8.8, 0.14, -5.8), "h": 1.10, "yaw": 4.2, "bar": false},
		{"pos": Vector3(6.6, 0.14, 2.8), "h": 0.90, "yaw": 0.9, "bar": false},
		{"pos": Vector3(5.6, 0.14, 3.6), "h": 0.42, "yaw": 0.5, "bar": true}
	]
	for sp in ore_spots:
		var opos: Vector3 = sp["pos"]
		var oh: float = float(sp["h"])
		var oyaw: float = float(sp["yaw"])
		var use_bar: bool = bool(sp["bar"])
		var ore_model: Node3D = ModelLoader.load_gold_bar(oh) if use_bar else ModelLoader.load_gold_rocks(oh)
		if ore_model == null and use_bar:
			ore_model = ModelLoader.load_gold_rocks(oh)
		if ore_model != null:
			ore_model.position = opos
			ore_model.rotation.y = oyaw
			add_child(ore_model)
		else:
			var nug := _make_box(Vector3(oh * 0.75, oh * 0.55, oh * 0.68), mat_gold_ore)
			nug.position = opos + Vector3(0.0, oh * 0.28, 0.0)
			nug.rotation = Vector3(0.2, oyaw, 0.15)
			add_child(nug)


func _build_drilling_pads() -> void:
	var mat_pad := _make_mat(Color(0.36, 0.39, 0.44), 0.84, 0.0)
	var mat_stripe := _make_mat(Color(0.98, 0.78, 0.14), 0.45, 0.15)
	var mat_beacon := _make_mat(Color(0.28, 0.76, 0.98), 0.25, 0.1)
	mat_beacon.emission_enabled = true
	mat_beacon.emission = Color(0.25, 0.75, 1.0)
	mat_beacon.emission_energy_multiplier = 1.1
	var mat_gold_ore := _make_mat(Color(1.0, 0.84, 0.16), 0.20, 0.85)
	mat_gold_ore.emission_enabled = true
	mat_gold_ore.emission = Color(0.95, 0.74, 0.10)
	mat_gold_ore.emission_energy_multiplier = 0.65

	var pad_positions: Array[Vector3] = [
		Vector3(-6.2, 0.14, -4.4),
		Vector3(0.0, 0.14, -5.2),
		Vector3(6.2, 0.14, -4.4)
	]
	var label_x_nudges: Array[float] = [0.55, 0.0, -0.55]

	for i in range(3):
		var pad_root := Node3D.new()
		pad_root.position = pad_positions[i]
		add_child(pad_root)

		var slab := _make_box(Vector3(4.6, 0.22, 4.6), mat_pad)
		slab.position = Vector3(0.0, 0.11, 0.0)
		pad_root.add_child(slab)

		var border := _make_box(Vector3(4.8, 0.08, 0.18), mat_stripe)
		border.position = Vector3(0.0, 0.24, 2.25)
		pad_root.add_child(border)

		var rig := DrillingRig3D.new()
		rig.position = Vector3(0.0, 0.22, 0.0)
		pad_root.add_child(rig)
		_pad_rigs.append(rig)

		# Glittering gold ore pile right on each active drilling pad
		var pad_gold := Node3D.new()
		pad_gold.position = Vector3(1.45, 0.22, 1.35)
		var g_rock: Node3D = ModelLoader.load_gold_rocks(0.75)
		if g_rock != null:
			g_rock.rotation.y = float(i) * 1.3
			pad_gold.add_child(g_rock)
		else:
			var fallback_ore := _make_box(Vector3(0.62, 0.42, 0.56), mat_gold_ore)
			fallback_ore.position = Vector3(0.0, 0.21, 0.0)
			fallback_ore.rotation = Vector3(0.2, 0.6, 0.15)
			pad_gold.add_child(fallback_ore)
		var g_bar: Node3D = ModelLoader.load_gold_bar(0.32)
		if g_bar != null:
			g_bar.position = Vector3(-0.55, 0.0, 0.28)
			g_bar.rotation.y = 0.4
			pad_gold.add_child(g_bar)
		pad_root.add_child(pad_gold)
		_pad_gold_piles.append(pad_gold)

		var beacon := _make_box(Vector3(1.1, 0.32, 1.1), mat_beacon)
		beacon.position = Vector3(0.0, 0.42, 0.0)
		pad_root.add_child(beacon)
		_pad_empty_beacons.append(beacon)

		var lbl := _make_label3d("BURG'U #%d" % (i + 1), Vector3(label_x_nudges[i], 5.1, 0.0), Color(1.0, 0.92, 0.45))
		pad_root.add_child(lbl)
		_pad_labels.append(lbl)

		pad_root.add_child(_make_click_body("field_depot", "pad_%d" % (i + 1), Vector3(4.8, 4.8, 4.8)))


func _build_loading_bay_and_workers() -> void:
	var mat_bay := _make_mat(Color(0.30, 0.34, 0.40), 0.82, 0.1)
	var mat_trailer := _make_mat(Color(0.92, 0.94, 0.96), 0.42, 0.1)
	var mat_roof := _make_mat(Color(0.96, 0.72, 0.12), 0.42, 0.2)
	var mat_wood := _make_mat(Color(0.68, 0.48, 0.24), 0.84, 0.0)

	# Core Loading Bay platform
	var bay := _make_box(Vector3(7.6, 0.28, 3.8), mat_bay)
	bay.position = Vector3(0.0, 0.22, 3.2)
	add_child(bay)

	# Field core storage building (warehouse.glb normalized height 3.0 -> Kenney fallback -> procedural cabin)
	var storage_model: Node3D = ModelLoader.load_warehouse(3.0)
	if storage_model == null:
		storage_model = ModelLoader.load_industrial_building(PackedStringArray(["building", "shed", "structure", "detail"]), 2.6, 0)
	if storage_model != null:
		storage_model.position = Vector3(-6.4, 0.14, 3.0)
		add_child(storage_model)
	else:
		var cabin := _make_box(Vector3(3.6, 1.9, 2.2), mat_trailer)
		cabin.position = Vector3(-5.8, 1.05, 3.0)
		add_child(cabin)
		var roof := _make_box(Vector3(3.8, 0.24, 2.4), mat_roof)
		roof.position = Vector3(-5.8, 2.1, 3.0)
		add_child(roof)

	# Stacked wooden core boxes at loading bay (Kenney crate/box/pallet .glb with procedural fallback)
	for i in range(6):
		var col_i: int = i % 3
		var row_i: int = int(floor(float(i) / 3.0))
		var crate_model: Node3D = ModelLoader.load_factory_prop(PackedStringArray(["crate", "box", "pallet"]), 0.44, i)
		if crate_model != null:
			crate_model.position = Vector3(-1.4 + float(col_i) * 1.1, 0.36 + float(row_i) * 0.44, 3.2)
			add_child(crate_model)
			_core_crates.append(crate_model)
		else:
			var crate := _make_box(Vector3(0.86, 0.34, 0.50), mat_wood)
			crate.position = Vector3(-1.4 + float(col_i) * 1.1, 0.52 + float(row_i) * 0.36, 3.2)
			add_child(crate)
			_core_crates.append(crate)

	# Compact 1-line Loading Bay banner (crisp, non-overlapping on 9:16)
	_contract_label = _make_label3d("YUKLASH • 0/300m", Vector3(0.0, 2.8, 3.2), Color(1.0, 0.96, 0.72))
	add_child(_contract_label)

	var click_bay := Node3D.new()
	click_bay.position = Vector3(0.0, 0.14, 3.2)
	click_bay.add_child(_make_click_body("field_depot", "loading_bay", Vector3(8.0, 3.2, 4.2)))
	add_child(click_bay)

	# 3 Animated Field Workers carrying wooden core boxes from drill pads to loading bay
	var w1 := Worker3D.new()
	w1.setup_route([Vector3(-6.0, 0.14, -1.6), Vector3(-2.0, 0.14, 1.6), Vector3(-1.2, 0.14, 2.6)], 2.3, Color(0.96, 0.50, 0.08), "core_box")
	add_child(w1)

	var w2 := Worker3D.new()
	w2.setup_route([Vector3(0.0, 0.14, -2.0), Vector3(0.4, 0.14, 1.4), Vector3(0.0, 0.14, 2.6)], 2.4, Color(0.95, 0.82, 0.12), "core_box")
	add_child(w2)

	var w3 := Worker3D.new()
	w3.setup_route([Vector3(6.0, 0.14, -1.6), Vector3(2.2, 0.14, 1.6), Vector3(1.2, 0.14, 2.6)], 2.2, Color(0.26, 0.84, 0.40), "core_box")
	add_child(w3)


func _build_yard_truck_route() -> void:
	var path := Path3D.new()
	var curve := Curve3D.new()
	var pts: Array[Vector3] = [
		Vector3(-11.2, 0.12, 7.6),
		Vector3(11.2, 0.12, 7.6),
		Vector3(11.2, 0.12, -5.8),
		Vector3(9.4, 0.12, -6.4),
		Vector3(11.2, 0.12, 7.6),
		Vector3(-11.2, 0.12, 7.6)
	]
	for pt in pts:
		curve.add_point(pt)
	path.curve = curve

	# CRITICAL GODOT 4.8 ORDER: add Path3D to tree -> add PathFollow3D -> set progress_ratio
	add_child(path)

	var t1 := CoreTruck3D.new()
	path.add_child(t1)
	t1.progress_ratio = 0.06

	var t2 := CoreTruck3D.new()
	path.add_child(t2)
	t2.progress_ratio = 0.54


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
	lbl.font_size = 30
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
