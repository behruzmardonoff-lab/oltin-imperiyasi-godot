class_name ModelLoader
extends RefCounted

## Auto-loader & AABB normalizer for 3D .glb / .gltf models in res://assets/models/.
## Features:
## - Exact asset mapping for core entities (workers, truck, warehouse, rocks, gold)
## - Automatic bounding-box (AABB) normalization to target height or horizontal length
## - Feet / bottom surface aligned cleanly to y = 0.0 and centered on X/Z
## - Dynamic DirAccess scanning with keyword matching for Kenney Factory & Industrial packs
## - Graceful null fallback when any file or pack folder is absent (0 errors)

const MODELS_DIR := "res://assets/models/"
const KENNEY_FACTORY_DIR := "res://assets/models/kenney_factory_kit_3.0/Models/GLB format/"
const KENNEY_INDUSTRIAL_DIR := "res://assets/models/kenney_city-kit-industrial_2.0/Models/GLB format/"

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

static var _dir_cache: Dictionary = {}
static var _scene_cache: Dictionary = {}


static func try_load_model(model_name: String, target_scale: Vector3 = Vector3.ONE) -> Node3D:
	if ASSET_MAP.has(model_name):
		var mapped_path: String = str(ASSET_MAP[model_name])
		var mapped_node: Node3D = load_normalized_path(mapped_path, 0.0, 0.0)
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
	return load_normalized_path(str(ASSET_MAP["worker_field"]), target_height, 0.0)


static func load_truck(target_length: float = 3.2) -> Node3D:
	return load_normalized_path(str(ASSET_MAP["truck"]), 0.0, target_length, true)


static func load_warehouse(target_height: float = 3.2) -> Node3D:
	return load_normalized_path(str(ASSET_MAP["warehouse"]), target_height, 0.0)


static func load_rock(target_height: float = 1.1) -> Node3D:
	return load_normalized_path(str(ASSET_MAP["rock_medium"]), target_height, 0.0)


static func load_gold_rocks(target_height: float = 0.95) -> Node3D:
	return load_normalized_path(str(ASSET_MAP["gold_rocks"]), target_height, 0.0)


static func load_gold_bar(target_height: float = 0.28) -> Node3D:
	return load_normalized_path(str(ASSET_MAP["gold"]), target_height, 0.0)


static func load_factory_prop(keywords: PackedStringArray, target_height: float = 1.35, variant_index: int = 0) -> Node3D:
	var path: String = find_pack_model_path(KENNEY_FACTORY_DIR, keywords, variant_index)
	if path == "":
		return null
	return load_normalized_path(path, target_height, 0.0)


static func load_industrial_building(keywords: PackedStringArray, target_height: float = 3.2, variant_index: int = 0) -> Node3D:
	var path: String = find_pack_model_path(KENNEY_INDUSTRIAL_DIR, keywords, variant_index)
	if path == "":
		return null
	return load_normalized_path(path, target_height, 0.0)


static func load_mapped_model(
	key: String,
	target_height: float = 0.0,
	target_length: float = 0.0,
	align_long_axis_z: bool = false,
	extra_yaw_rad: float = 0.0
) -> Node3D:
	if not ASSET_MAP.has(key):
		return null
	return load_normalized_path(str(ASSET_MAP[key]), target_height, target_length, align_long_axis_z, extra_yaw_rad)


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


static func scan_glb_files(dir_path: String) -> PackedStringArray:
	if _dir_cache.has(dir_path):
		return _dir_cache[dir_path] as PackedStringArray

	var files: PackedStringArray = PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir_path):
		_dir_cache[dir_path] = files
		return files

	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		_dir_cache[dir_path] = files
		return files

	var seen: Dictionary = {}
	var base_dir: String = dir_path if dir_path.ends_with("/") else dir_path + "/"
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and not fname.begins_with("."):
			var clean_name: String = fname
			if clean_name.ends_with(".remap"):
				clean_name = clean_name.substr(0, clean_name.length() - 6)
			var lower: String = clean_name.to_lower()
			if (lower.ends_with(".glb") or lower.ends_with(".gltf")) and not seen.has(clean_name):
				seen[clean_name] = true
				files.append(base_dir + clean_name)
		fname = dir.get_next()
	dir.list_dir_end()

	files.sort()
	_dir_cache[dir_path] = files
	return files


static func find_pack_model_path(pack_dir: String, keywords: PackedStringArray, variant_index: int = 0) -> String:
	var all_files: PackedStringArray = scan_glb_files(pack_dir)
	if all_files.is_empty():
		return ""

	for kw in keywords:
		var needle: String = kw.to_lower()
		var matches: PackedStringArray = PackedStringArray()
		for full_path in all_files:
			var fname: String = full_path.get_file().to_lower()
			if fname.contains(needle):
				matches.append(full_path)
		if not matches.is_empty():
			var idx: int = absi(variant_index) % matches.size()
			return matches[idx]

	return ""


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
