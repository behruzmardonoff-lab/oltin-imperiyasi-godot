class_name ModelLoader
extends RefCounted

## Recursive .glb / .gltf auto-loader & AABB normalizer for res://assets/models/.
## Features:
## - Recursively scans res://assets/models/ (including nested Kenney pack subfolders)
## - Handles raw .glb/.gltf as well as .glb.import and .glb.remap (Editor + Android exports)
## - Automatic bounding-box (AABB) normalization to target height or horizontal length
## - Feet / bottom surface aligned cleanly to y = 0.0 and centered on X/Z
## - Prints a single concise discovery summary line on startup
## - Graceful null fallback when any file or pack folder is absent (0 errors)

const MODELS_DIR := "res://assets/models/"

const ASSET_MAP: Dictionary = {
	"worker": "res://assets/models/worker_field.glb",
	"worker_field": "res://assets/models/worker_field.glb",
	"truck": "res://assets/models/truck.glb",
	"warehouse": "res://assets/models/warehouse.glb",
	"rock": "res://assets/models/Rock Medium.glb",
	"rock_medium": "res://assets/models/Rock Medium.glb",
	"gold_rocks": "res://assets/models/Gold rocks.glb",
	"gold": "res://assets/models/Gold.glb"
}

static var _initialized: bool = false
static var _all_glb_paths: PackedStringArray = PackedStringArray()
static var _by_filename_lower: Dictionary = {}
static var _kenney_factory_paths: PackedStringArray = PackedStringArray()
static var _kenney_industrial_paths: PackedStringArray = PackedStringArray()
static var _scene_cache: Dictionary = {}


static func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_all_glb_paths = PackedStringArray()
	_by_filename_lower = {}
	_kenney_factory_paths = PackedStringArray()
	_kenney_industrial_paths = PackedStringArray()

	var seen: Dictionary = {}
	_scan_recursive(MODELS_DIR, seen)

	# Also probe known ASSET_MAP paths via ResourceLoader.exists() for packed Android exports
	for key in ASSET_MAP.keys():
		var mapped_path: String = str(ASSET_MAP[key])
		if not seen.has(mapped_path) and ResourceLoader.exists(mapped_path):
			_register_glb(mapped_path, seen)

	_all_glb_paths.sort()
	_kenney_factory_paths.sort()
	_kenney_industrial_paths.sort()

	var has_worker: String = "OK" if _resolve_core_path("worker_field") != "" else "FALLBACK"
	var has_truck: String = "OK" if _resolve_core_path("truck") != "" else "FALLBACK"
	var has_warehouse: String = "OK" if _resolve_core_path("warehouse") != "" else "FALLBACK"
	var has_rock: String = "OK" if _resolve_core_path("rock_medium") != "" else "FALLBACK"
	var has_gold: String = "OK" if (_resolve_core_path("gold_rocks") != "" or _resolve_core_path("gold") != "") else "FALLBACK"
	print(
		"ModelLoader: found %d .glb files (worker=%s, truck=%s, warehouse=%s, rock=%s, gold=%s, kenney_factory=%d, kenney_industrial=%d)" % [
			_all_glb_paths.size(),
			has_worker,
			has_truck,
			has_warehouse,
			has_rock,
			has_gold,
			_kenney_factory_paths.size(),
			_kenney_industrial_paths.size()
		]
	)


static func _scan_recursive(dir_path: String, seen: Dictionary) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return

	var base_dir: String = dir_path if dir_path.ends_with("/") else dir_path + "/"
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			if dir.current_is_dir():
				_scan_recursive(base_dir + entry + "/", seen)
			else:
				var clean_name: String = entry
				if clean_name.ends_with(".import"):
					clean_name = clean_name.substr(0, clean_name.length() - 7)
				elif clean_name.ends_with(".remap"):
					clean_name = clean_name.substr(0, clean_name.length() - 6)
				var lower: String = clean_name.to_lower()
				if lower.ends_with(".glb") or lower.ends_with(".gltf"):
					_register_glb(base_dir + clean_name, seen)
		entry = dir.get_next()
	dir.list_dir_end()


static func _register_glb(full_path: String, seen: Dictionary) -> void:
	if seen.has(full_path):
		return
	seen[full_path] = true
	_all_glb_paths.append(full_path)

	var fname_lower: String = full_path.get_file().to_lower()
	if not _by_filename_lower.has(fname_lower):
		_by_filename_lower[fname_lower] = full_path

	var path_lower: String = full_path.to_lower()
	if path_lower.contains("factory"):
		_kenney_factory_paths.append(full_path)
	elif path_lower.contains("industrial"):
		_kenney_industrial_paths.append(full_path)


static func _resolve_core_path(key: String) -> String:
	ensure_initialized()
	if ASSET_MAP.has(key):
		var exact_path: String = str(ASSET_MAP[key])
		var exact_file_lower: String = exact_path.get_file().to_lower()
		if _by_filename_lower.has(exact_file_lower):
			return str(_by_filename_lower[exact_file_lower])
		if ResourceLoader.exists(exact_path):
			return exact_path
	var key_glb: String = key.to_lower() + ".glb"
	if _by_filename_lower.has(key_glb):
		return str(_by_filename_lower[key_glb])
	return ""


static func try_load_model(model_name: String, target_scale: Vector3 = Vector3.ONE) -> Node3D:
	ensure_initialized()
	var resolved: String = _resolve_core_path(model_name)
	if resolved != "":
		var mapped_node: Node3D = load_normalized_path(resolved, 0.0, 0.0)
		if mapped_node != null:
			mapped_node.scale = target_scale
			return mapped_node

	var candidates: Array[String] = [
		MODELS_DIR + model_name + ".glb",
		MODELS_DIR + model_name + ".gltf",
		MODELS_DIR + model_name + ".tscn"
	]
	for path in candidates:
		var loaded: Node3D = _instantiate_scene(path)
		if loaded != null:
			loaded.scale = target_scale
			return loaded
	return null


static func load_worker(target_height: float = 1.45) -> Node3D:
	var path: String = _resolve_core_path("worker_field")
	if path == "":
		return null
	return load_normalized_path(path, target_height, 0.0)


static func load_truck(target_length: float = 3.4) -> Node3D:
	var path: String = _resolve_core_path("truck")
	if path == "":
		return null
	return load_normalized_path(path, 0.0, target_length, true)


static func load_warehouse(target_height: float = 3.0) -> Node3D:
	var path: String = _resolve_core_path("warehouse")
	if path == "":
		return null
	return load_normalized_path(path, target_height, 0.0)


static func load_rock(target_height: float = 1.6) -> Node3D:
	var path: String = _resolve_core_path("rock_medium")
	if path == "":
		return null
	return load_normalized_path(path, target_height, 0.0)


static func load_gold_rocks(target_height: float = 0.95) -> Node3D:
	var path: String = _resolve_core_path("gold_rocks")
	if path == "":
		return null
	return load_normalized_path(path, target_height, 0.0)


static func load_gold_bar(target_height: float = 0.28) -> Node3D:
	var path: String = _resolve_core_path("gold")
	if path == "":
		return null
	return load_normalized_path(path, target_height, 0.0)


static func load_factory_prop(keywords: PackedStringArray, target_height: float = 1.35, variant_index: int = 0) -> Node3D:
	ensure_initialized()
	if _kenney_factory_paths.is_empty():
		return null
	var path: String = _match_paths_by_keywords(_kenney_factory_paths, keywords, variant_index)
	if path == "":
		# Fallback to any Kenney Factory model so real 3D props still appear
		path = _kenney_factory_paths[absi(variant_index) % _kenney_factory_paths.size()]
	return load_normalized_path(path, target_height, 0.0)


static func load_industrial_building(keywords: PackedStringArray, target_height: float = 3.4, variant_index: int = 0) -> Node3D:
	ensure_initialized()
	if _kenney_industrial_paths.is_empty():
		return null
	var path: String = _match_paths_by_keywords(_kenney_industrial_paths, keywords, variant_index)
	if path == "":
		path = _kenney_industrial_paths[absi(variant_index) % _kenney_industrial_paths.size()]
	return load_normalized_path(path, target_height, 0.0)


static func _match_paths_by_keywords(pool: PackedStringArray, keywords: PackedStringArray, variant_index: int) -> String:
	for kw in keywords:
		var needle: String = kw.to_lower()
		var matches: PackedStringArray = PackedStringArray()
		for full_path in pool:
			var fname: String = full_path.get_file().to_lower()
			if fname.contains(needle):
				matches.append(full_path)
		if not matches.is_empty():
			return matches[absi(variant_index) % matches.size()]
	return ""


static func load_normalized_path(
	res_path: String,
	target_height: float = 0.0,
	target_length: float = 0.0,
	align_long_axis_z: bool = false,
	extra_yaw_rad: float = 0.0
) -> Node3D:
	var inst: Node3D = _instantiate_scene(res_path)
	if inst == null:
		return null
	return normalize_node3d(inst, target_height, target_length, align_long_axis_z, extra_yaw_rad)


static func normalize_node3d(
	inst: Node3D,
	target_height: float = 0.0,
	target_length: float = 0.0,
	align_long_axis_z: bool = false,
	extra_yaw_rad: float = 0.0
) -> Node3D:
	var wrapper := Node3D.new()
	var rot_pivot := Node3D.new()
	var norm_holder := Node3D.new()
	wrapper.add_child(rot_pivot)
	rot_pivot.add_child(norm_holder)
	norm_holder.add_child(inst)

	var aabb: AABB = compute_hierarchy_aabb(inst)
	var scale_factor: float = 1.0
	if aabb.size != Vector3.ZERO:
		if target_length > 0.0:
			var horiz_len: float = maxf(aabb.size.x, aabb.size.z)
			if horiz_len > 0.0001:
				scale_factor = target_length / horiz_len
		elif target_height > 0.0:
			if aabb.size.y > 0.0001:
				scale_factor = target_height / aabb.size.y

		norm_holder.scale = Vector3.ONE * scale_factor
		var center: Vector3 = aabb.get_center()
		# Center horizontally on X/Z and place bottom-most point cleanly at y = 0.0
		norm_holder.position = Vector3(
			-center.x * scale_factor,
			-aabb.position.y * scale_factor,
			-center.z * scale_factor
		)

		var yaw: float = extra_yaw_rad
		if align_long_axis_z and aabb.size.x > aabb.size.z * 1.15:
			yaw += PI * 0.5
		rot_pivot.rotation.y = yaw

	return wrapper


static func compute_hierarchy_aabb(root: Node3D) -> AABB:
	var state: Dictionary = {"has_bounds": false, "aabb": AABB()}
	_accumulate_aabb(root, Transform3D.IDENTITY, state)
	if bool(state["has_bounds"]):
		return state["aabb"] as AABB
	return AABB()


static func _accumulate_aabb(node: Node, parent_xform: Transform3D, state: Dictionary) -> void:
	var current_xform: Transform3D = parent_xform
	if node is Node3D:
		current_xform = parent_xform * (node as Node3D).transform

	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var local_aabb: AABB = mi.mesh.get_aabb()
			if local_aabb.size != Vector3.ZERO:
				var world_aabb: AABB = current_xform * local_aabb
				if not bool(state["has_bounds"]):
					state["aabb"] = world_aabb
					state["has_bounds"] = true
				else:
					state["aabb"] = (state["aabb"] as AABB).merge(world_aabb)

	for child in node.get_children():
		_accumulate_aabb(child, current_xform, state)


static func find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var found: AnimationPlayer = find_animation_player(child)
		if found != null:
			return found
	return null


static func _instantiate_scene(res_path: String) -> Node3D:
	if res_path == "" or not ResourceLoader.exists(res_path):
		return null
	var packed: PackedScene = null
	if _scene_cache.has(res_path):
		packed = _scene_cache[res_path] as PackedScene
	else:
		var res: Resource = ResourceLoader.load(res_path)
		if res is PackedScene:
			packed = res as PackedScene
			_scene_cache[res_path] = packed
	if packed == null:
		return null
	var inst: Node = packed.instantiate()
	if inst is Node3D:
		return inst as Node3D
	if inst != null:
		inst.queue_free()
	return null
