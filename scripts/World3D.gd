extends Node3D

## Oltin Imperiyasi - Main 3D World Controller
## Builds sunlit desert/mountain north & paved city hub south, spawns all 6 field sites,
## 3 city hubs (Baza, Laboratoriya, Kontora), Path3D truck loop, and handles 3D raycast selection.

@onready var camera_rig: CameraRig3D = $CameraRig3D
@onready var hud: CanvasLayer = $HUD
@onready var entities_root: Node3D = $Entities
@onready var fx_root: Node3D = $FloatingFX

var _site_nodes: Dictionary = {}
var _lab_beacon_mat: StandardMaterial3D
var _lab_label: Label3D
var _kontora_label: Label3D
var _floating_labels: Array[Dictionary] = []


func _ready() -> void:
	_build_terrain_and_scenery()
	_build_city_hubs()
	_build_field_sites()
	_build_truck_route()

	camera_rig.tapped.connect(_on_screen_tapped)
	GameState.state_changed.connect(_refresh_world_visuals)
	GameState.floating_text_requested.connect(_spawn_floating_text)

	if hud != null:
		hud.jump_to_map.connect(_on_jump_to_map)
		hud.jump_to_hub.connect(_on_jump_to_hub)
		hud.jump_to_site.connect(_on_jump_to_site)

	_refresh_world_visuals()
	camera_rig.fly_to(Vector3(0.0, 0.0, 2.0), 34.0)


func _process(delta: float) -> void:
	var i: int = _floating_labels.size() - 1
	while i >= 0:
		var item: Dictionary = _floating_labels[i]
		var lbl: Label3D = item["node"]
		var age: float = float(item["age"]) + delta
		item["age"] = age
		if age >= 1.6 or not is_instance_valid(lbl):
			if is_instance_valid(lbl):
				lbl.queue_free()
			_floating_labels.remove_at(i)
		else:
			lbl.position.y += delta * 1.9
			var alpha: float = clampf(1.0 - (age / 1.6), 0.0, 1.0)
			lbl.modulate.a = alpha
			lbl.outline_modulate.a = alpha
		i -= 1


# ==============================================================================
# WORLD & TERRAIN GENERATION (ZERO EXTERNAL ASSETS)
# ==============================================================================

func _build_terrain_and_scenery() -> void:
	var mat_desert := _make_mat(Color(0.84, 0.71, 0.49), 0.95, 0.0)
	var mat_city_ground := _make_mat(Color(0.42, 0.45, 0.49), 0.9, 0.0)
	var mat_road := _make_mat(Color(0.22, 0.24, 0.28), 0.88, 0.0)
	var mat_mountain := _make_mat(Color(0.62, 0.48, 0.34), 0.94, 0.0)
	var mat_peak := _make_mat(Color(0.76, 0.65, 0.50), 0.9, 0.0)

	# Northern Desert Plane
	var desert := _make_box(Vector3(110.0, 0.6, 76.0), mat_desert)
	desert.position = Vector3(0.0, -0.3, -24.0)
	entities_root.add_child(desert)

	# Southern Paved City Hub Plaza
	var city_plaza := _make_box(Vector3(70.0, 0.62, 34.0), mat_city_ground)
	city_plaza.position = Vector3(0.0, -0.29, 17.0)
	entities_root.add_child(city_plaza)

	# Main North-South Highway + East-West City Avenue + Field Spine
	var main_road := _make_box(Vector3(3.2, 0.08, 42.0), mat_road)
	main_road.position = Vector3(0.0, 0.04, -6.0)
	entities_root.add_child(main_road)

	var city_ave := _make_box(Vector3(34.0, 0.08, 3.0), mat_road)
	city_ave.position = Vector3(0.0, 0.04, 17.2)
	entities_root.add_child(city_ave)

	var field_road_1 := _make_box(Vector3(36.0, 0.06, 2.2), mat_road)
	field_road_1.position = Vector3(0.0, 0.03, -10.0)
	entities_root.add_child(field_road_1)

	var field_road_2 := _make_box(Vector3(36.0, 0.06, 2.2), mat_road)
	field_road_2.position = Vector3(0.0, 0.03, -23.5)
	entities_root.add_child(field_road_2)

	# Stylized Desert Mountain Ridge along the far north horizon
	var peaks: Array = [
		[Vector3(-34.0, 0.0, -42.0), 11.0, 14.0],
		[Vector3(-18.0, 0.0, -46.0), 13.0, 18.0],
		[Vector3(0.0, 0.0, -48.0), 15.0, 21.0],
		[Vector3(18.0, 0.0, -45.0), 13.0, 17.0],
		[Vector3(34.0, 0.0, -41.0), 10.5, 13.0],
		[Vector3(-38.0, 0.0, -24.0), 8.5, 10.0],
		[Vector3(38.0, 0.0, -24.0), 8.5, 11.0]
	]
	for p in peaks:
		var pos: Vector3 = p[0]
		var rad: float = float(p[1])
		var h: float = float(p[2])
		var mtn := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = rad * 0.14
		cm.bottom_radius = rad
		cm.height = h
		cm.radial_segments = 6
		mtn.mesh = cm
		mtn.material_override = mat_mountain if h < 16.0 else mat_peak
		mtn.position = pos + Vector3(0.0, h * 0.45, 0.0)
		entities_root.add_child(mtn)


func _build_city_hubs() -> void:
	# 1. Baza (ProcessingBase3D)
	var base := ProcessingBase3D.new()
	base.position = GameState.get_hub_position("baza")
	entities_root.add_child(base)

	# 2. Laboratoriya
	var lab_root := Node3D.new()
	lab_root.position = GameState.get_hub_position("lab")
	entities_root.add_child(lab_root)

	var mat_lab_wall := _make_mat(Color(0.88, 0.92, 0.96), 0.4, 0.1)
	var mat_lab_trim := _make_mat(Color(0.14, 0.56, 0.72), 0.35, 0.3)
	_lab_beacon_mat = _make_mat(Color(0.25, 0.75, 0.95), 0.2, 0.2)
	_lab_beacon_mat.emission_enabled = true
	_lab_beacon_mat.emission = Color(0.20, 0.72, 0.95)
	_lab_beacon_mat.emission_energy_multiplier = 0.8

	var lab_pad := _make_box(Vector3(7.6, 0.24, 6.2), _make_mat(Color(0.30, 0.34, 0.40), 0.9, 0.0))
	lab_pad.position = Vector3(0.0, 0.12, 0.0)
	lab_root.add_child(lab_pad)

	var lab_main := _make_box(Vector3(5.6, 2.6, 4.2), mat_lab_wall)
	lab_main.position = Vector3(0.0, 1.45, 0.0)
	lab_root.add_child(lab_main)

	var lab_band := _make_box(Vector3(5.8, 0.45, 4.4), mat_lab_trim)
	lab_band.position = Vector3(0.0, 2.55, 0.0)
	lab_root.add_child(lab_band)

	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.15
	sm.height = 1.5
	dome.mesh = sm
	dome.material_override = _lab_beacon_mat
	dome.position = Vector3(0.0, 2.95, 0.0)
	lab_root.add_child(dome)

	_lab_label = _make_label3d("2. LABORATORIYA", Vector3(0.0, 4.7, 0.0), Color(0.55, 0.92, 1.0))
	lab_root.add_child(_lab_label)
	lab_root.add_child(_make_click_body("hub", "lab", Vector3(7.6, 4.0, 6.2)))

	# 3. Kontora (Headquarters)
	var kontora_root := Node3D.new()
	kontora_root.position = GameState.get_hub_position("kontora")
	entities_root.add_child(kontora_root)

	var mat_hq := _make_mat(Color(0.18, 0.24, 0.34), 0.45, 0.25)
	var mat_gold := _make_mat(Color(0.95, 0.76, 0.16), 0.25, 0.72)
	var mat_win := _make_mat(Color(0.98, 0.90, 0.55), 0.2, 0.1)
	mat_win.emission_enabled = true
	mat_win.emission = Color(0.95, 0.82, 0.38)
	mat_win.emission_energy_multiplier = 0.65

	var hq_pad := _make_box(Vector3(7.8, 0.24, 6.2), _make_mat(Color(0.30, 0.34, 0.40), 0.9, 0.0))
	hq_pad.position = Vector3(0.0, 0.12, 0.0)
	kontora_root.add_child(hq_pad)

	var hq_tower := _make_box(Vector3(5.2, 4.2, 4.0), mat_hq)
	hq_tower.position = Vector3(0.0, 2.25, 0.0)
	kontora_root.add_child(hq_tower)

	var hq_crown := _make_box(Vector3(5.5, 0.36, 4.3), mat_gold)
	hq_crown.position = Vector3(0.0, 4.45, 0.0)
	kontora_root.add_child(hq_crown)

	for floor_i in range(3):
		var win_strip := _make_box(Vector3(4.4, 0.38, 4.12), mat_win)
		win_strip.position = Vector3(0.0, 1.15 + float(floor_i) * 1.1, 0.0)
		kontora_root.add_child(win_strip)

	_kontora_label = _make_label3d("3. KONTORA", Vector3(0.0, 5.6, 0.0), Color(1.0, 0.86, 0.38))
	kontora_root.add_child(_kontora_label)
	kontora_root.add_child(_make_click_body("hub", "kontora", Vector3(7.8, 5.0, 6.2)))


func _build_field_sites() -> void:
	var mat_pad_locked := _make_mat(Color(0.56, 0.48, 0.38), 0.92, 0.0)
	var mat_pad_open := _make_mat(Color(0.68, 0.56, 0.36), 0.88, 0.0)

	for s_id in GameState.site_order:
		var cfg: Dictionary = GameState.get_site_config(s_id)
		var pos: Vector3 = GameState.get_site_position(s_id)

		var root := Node3D.new()
		root.position = pos
		entities_root.add_child(root)

		# Site terrain pad
		var pad := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 4.4
		cm.bottom_radius = 5.0
		cm.height = 0.32
		cm.radial_segments = 12
		pad.mesh = cm
		pad.material_override = mat_pad_locked
		pad.position = Vector3(0.0, 0.16, 0.0)
		root.add_child(pad)

		# Flag / marker pole
		var flag_pole := _make_box(Vector3(0.14, 2.8, 0.14), _make_mat(Color(0.75, 0.78, 0.82), 0.4, 0.6))
		flag_pole.position = Vector3(-3.0, 1.5, 2.2)
		root.add_child(flag_pole)

		var flag_mat := _make_mat(Color(0.85, 0.32, 0.25), 0.5, 0.0)
		var flag_cloth := _make_box(Vector3(1.1, 0.65, 0.08), flag_mat)
		flag_cloth.position = Vector3(-2.45, 2.55, 2.2)
		root.add_child(flag_cloth)

		# Drilling rig placeholder
		var rig := DrillingRig3D.new()
		rig.position = Vector3(0.0, 0.32, 0.0)
		rig.visible = false
		root.add_child(rig)

		# Gold quarry placeholder
		var quarry := GoldQuarry3D.new()
		quarry.position = Vector3(0.0, 0.24, 0.0)
		quarry.visible = false
		root.add_child(quarry)

		# Site 3D label
		var lbl := _make_label3d(str(cfg.get("name", s_id)), Vector3(0.0, 5.4, 0.0), Color(1.0, 0.96, 0.82))
		root.add_child(lbl)

		# Raycast collider
		root.add_child(_make_click_body("site", s_id, Vector3(9.4, 4.8, 9.4)))

		_site_nodes[s_id] = {
			"root": root,
			"pad": pad,
			"mat_locked": mat_pad_locked,
			"mat_open": mat_pad_open,
			"flag_mat": flag_mat,
			"rig": rig,
			"quarry": quarry,
			"label": lbl
		}


func _build_truck_route() -> void:
	var path := Path3D.new()
	var curve := Curve3D.new()
	# Closed road loop connecting Site #1, Site #2, Site #3, Base, and Lab
	var pts: Array[Vector3] = [
		Vector3(0.0, 0.08, 17.0),
		Vector3(-14.0, 0.08, 17.0),
		Vector3(-14.0, 0.08, 10.5),
		Vector3(0.0, 0.08, 9.0),
		Vector3(0.0, 0.08, -10.0),
		Vector3(-16.0, 0.08, -10.0),
		Vector3(16.0, 0.08, -10.0),
		Vector3(0.0, 0.08, -10.0),
		Vector3(0.0, 0.08, 17.0)
	]
	for pt in pts:
		curve.add_point(pt)
	path.curve = curve
	entities_root.add_child(path)

	var truck1 := CoreTruck3D.new()
	truck1.progress_ratio = 0.05
	path.add_child(truck1)

	var truck2 := CoreTruck3D.new()
	truck2.progress_ratio = 0.55
	path.add_child(truck2)


# ==============================================================================
# VISUAL SYNC & INTERACTION
# ==============================================================================

func _refresh_world_visuals() -> void:
	for s_id in GameState.site_order:
		if not _site_nodes.has(s_id):
			continue
		var entry: Dictionary = _site_nodes[s_id]
		var st: Dictionary = GameState.sites_state[s_id]
		var cfg: Dictionary = GameState.get_site_config(s_id)

		var unlocked: bool = bool(st["unlocked"])
		var quarry_open: bool = bool(st["quarry_open"])
		var rigs: int = int(st["assigned_rigs"])
		var rig_node: DrillingRig3D = entry["rig"]
		var quarry_node: GoldQuarry3D = entry["quarry"]
		var pad: MeshInstance3D = entry["pad"]
		var flag_mat: StandardMaterial3D = entry["flag_mat"]
		var lbl: Label3D = entry["label"]

		pad.material_override = entry["mat_open"] if unlocked else entry["mat_locked"]
		quarry_node.visible = quarry_open
		rig_node.visible = unlocked and (not quarry_open) and rigs > 0
		rig_node.is_drilling = rig_node.visible and bool(st["survey_done"])

		var site_name: String = str(cfg.get("name", s_id))
		if not unlocked:
			flag_mat.albedo_color = Color(0.55, 0.55, 0.58)
			lbl.text = "%s\n[Qulf: $%s]" % [site_name, GameState.format_number(float(cfg.get("unlock_cost", 0.0)))]
			lbl.modulate = Color(0.82, 0.84, 0.88)
		elif quarry_open:
			flag_mat.albedo_color = Color(1.0, 0.80, 0.14)
			var inc: float = GameState.get_site_quarry_income(s_id)
			lbl.text = "%s\nKARYER +$%s/s" % [site_name, GameState.format_number(inc)]
			lbl.modulate = Color(1.0, 0.88, 0.28)
		elif not bool(st["survey_done"]):
			flag_mat.albedo_color = Color(0.28, 0.72, 0.96)
			lbl.text = "%s\nQidiruv %d%%" % [site_name, int(float(st["survey_progress"]) * 100.0)]
			lbl.modulate = Color(0.65, 0.90, 1.0)
		elif GameState.can_open_quarry(s_id):
			flag_mat.albedo_color = Color(0.24, 0.92, 0.48)
			lbl.text = "%s\nKARYERGA TAYYOR! (%.1f g/t)" % [site_name, float(st["assay_grade_gt"])]
			lbl.modulate = Color(0.45, 1.0, 0.62)
		else:
			flag_mat.albedo_color = Color(0.96, 0.64, 0.14)
			var target_d: float = float(cfg.get("target_depth_m", 120.0))
			lbl.text = "%s\n%.0f/%.0fm | Burg'u: %d" % [site_name, float(st["depth_m"]), target_d, rigs]
			lbl.modulate = Color(1.0, 0.95, 0.78)

	# Lab beacon & label
	if _lab_beacon_mat != null:
		if GameState.own_lab_owned:
			_lab_beacon_mat.albedo_color = Color(1.0, 0.82, 0.22)
			_lab_beacon_mat.emission = Color(1.0, 0.75, 0.15)
			_lab_beacon_mat.emission_energy_multiplier = 1.4
		else:
			_lab_beacon_mat.albedo_color = Color(0.25, 0.75, 0.95)
			_lab_beacon_mat.emission = Color(0.20, 0.72, 0.95)
			_lab_beacon_mat.emission_energy_multiplier = 0.8
	if _lab_label != null:
		var lab_tag: String = "SHAXSIY LAB" if GameState.own_lab_owned else "TASHQI LAB"
		var status_str: String = "Tahlil: %d%%" % int((GameState.lab_progress / maxf(0.1, GameState.lab_duration)) * 100.0) if GameState.lab_in_progress else "Namuna: %d" % GameState.crushed_samples
		_lab_label.text = "2. %s\n%s" % [lab_tag, status_str]

	if _kontora_label != null:
		var total_lvls: int = 0
		for v in GameState.kontora_levels.values():
			total_lvls += int(v)
		_kontora_label.text = "3. KONTORA\nXonalar Lv.%d" % total_lvls


func _on_screen_tapped(screen_pos: Vector2) -> void:
	if camera_rig.camera == null:
		return
	var from: Vector3 = camera_rig.camera.project_ray_origin(screen_pos)
	var to: Vector3 = from + camera_rig.camera.project_ray_normal(screen_pos) * 180.0
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_bodies = true
	var result: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return
	var collider: Object = result.get("collider")
	if collider == null or not collider.has_meta("select_type"):
		return
	var sel_type: String = str(collider.get_meta("select_type"))
	var sel_id: String = str(collider.get_meta("select_id"))
	if sel_type == "site":
		_on_jump_to_site(sel_id)
	elif sel_type == "hub":
		_on_jump_to_hub(sel_id)


func _on_jump_to_map() -> void:
	camera_rig.reset_overview()
	if hud != null:
		hud.close_sheet()


func _on_jump_to_hub(hub_id: String) -> void:
	camera_rig.fly_to(GameState.get_hub_position(hub_id), 22.0)
	if hud != null:
		hud.open_hub_sheet(hub_id)


func _on_jump_to_site(site_id: String) -> void:
	camera_rig.fly_to(GameState.get_site_position(site_id), 22.0)
	if hud != null:
		hud.open_site_sheet(site_id)


func _spawn_floating_text(world_pos: Vector3, text: String, color: Color) -> void:
	var lbl := _make_label3d(text, world_pos, color)
	lbl.font_size = 44
	lbl.pixel_size = 0.014
	fx_root.add_child(lbl)
	_floating_labels.append({"node": lbl, "age": 0.0})


# ==============================================================================
# HELPERS
# ==============================================================================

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
	lbl.font_size = 38
	lbl.pixel_size = 0.014
	lbl.modulate = col
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.06, 0.08, 0.12)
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
