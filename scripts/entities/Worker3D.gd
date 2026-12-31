class_name Worker3D
extends Node3D

## Articulated 3D low-poly worker (hard hat, torso, swinging arms & legs,
## carrying a 3D wooden core box) walking between Warehouse -> Core Cutting -> Crushing.

var waypoints: Array[Vector3] = []
var walk_speed: float = 2.6
var _current_wp: int = 0
var _walk_phase: float = 0.0
var _is_working: bool = false

var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _core_box: MeshInstance3D


func _ready() -> void:
	_build_mesh()


func setup_route(points: Array[Vector3]) -> void:
	waypoints = points
	if waypoints.size() > 0:
		position = waypoints[0]
		_current_wp = 1 % waypoints.size()


func _process(delta: float) -> void:
	var has_work: bool = (not GameState.core_cutting_broken and GameState.warehouse_cores > 0) \
		or (not GameState.crushing_broken and GameState.cut_cores > 0) \
		or (GameState.warehouse_cores > 0 and not GameState.core_cutting_broken)
	_is_working = has_work

	if _core_box != null:
		_core_box.visible = _is_working

	if not _is_working or waypoints.size() < 2:
		_reset_limbs(delta)
		return

	var target: Vector3 = waypoints[_current_wp]
	var to_target: Vector3 = target - position
	to_target.y = 0.0
	var dist: float = to_target.length()
	var spd: float = walk_speed * GameState.get_global_speed_multiplier()

	if dist < 0.15:
		_current_wp = (_current_wp + 1) % waypoints.size()
	else:
		var dir: Vector3 = to_target.normalized()
		position += dir * minf(dist, spd * delta)
		var target_yaw: float = atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 10.0, 0.0, 1.0))

	_walk_phase += delta * 10.0 * GameState.get_global_speed_multiplier()
	var swing: float = sin(_walk_phase) * 0.65
	if _left_leg != null:
		_left_leg.rotation.x = swing
	if _right_leg != null:
		_right_leg.rotation.x = -swing
	if _left_arm != null:
		_left_arm.rotation.x = -0.75 + swing * 0.15
	if _right_arm != null:
		_right_arm.rotation.x = -0.75 - swing * 0.15


func _reset_limbs(delta: float) -> void:
	var t: float = clampf(delta * 8.0, 0.0, 1.0)
	if _left_leg != null:
		_left_leg.rotation.x = lerpf(_left_leg.rotation.x, 0.0, t)
	if _right_leg != null:
		_right_leg.rotation.x = lerpf(_right_leg.rotation.x, 0.0, t)
	if _left_arm != null:
		_left_arm.rotation.x = lerpf(_left_arm.rotation.x, 0.0, t)
	if _right_arm != null:
		_right_arm.rotation.x = lerpf(_right_arm.rotation.x, 0.0, t)


func _build_mesh() -> void:
	var mat_vest := _make_mat(Color(0.95, 0.52, 0.08))
	var mat_pants := _make_mat(Color(0.16, 0.24, 0.36))
	var mat_skin := _make_mat(Color(0.88, 0.70, 0.55))
	var mat_hat := _make_mat(Color(0.98, 0.82, 0.12))
	var mat_wood := _make_mat(Color(0.62, 0.43, 0.22))

	# Torso (high-vis vest)
	var torso := _make_box(Vector3(0.46, 0.56, 0.26), mat_vest)
	torso.position = Vector3(0.0, 0.92, 0.0)
	add_child(torso)

	# Head
	var head := _make_box(Vector3(0.30, 0.30, 0.30), mat_skin)
	head.position = Vector3(0.0, 1.38, 0.0)
	add_child(head)

	# Hard hat dome + brim
	var hat_top := _make_box(Vector3(0.34, 0.14, 0.34), mat_hat)
	hat_top.position = Vector3(0.0, 1.56, 0.0)
	add_child(hat_top)
	var hat_brim := _make_box(Vector3(0.40, 0.04, 0.42), mat_hat)
	hat_brim.position = Vector3(0.0, 1.50, 0.03)
	add_child(hat_brim)

	# Articulated Legs
	_left_leg = Node3D.new()
	_left_leg.position = Vector3(-0.12, 0.62, 0.0)
	add_child(_left_leg)
	var l_leg_m := _make_box(Vector3(0.16, 0.60, 0.18), mat_pants)
	l_leg_m.position = Vector3(0.0, -0.30, 0.0)
	_left_leg.add_child(l_leg_m)

	_right_leg = Node3D.new()
	_right_leg.position = Vector3(0.12, 0.62, 0.0)
	add_child(_right_leg)
	var r_leg_m := _make_box(Vector3(0.16, 0.60, 0.18), mat_pants)
	r_leg_m.position = Vector3(0.0, -0.30, 0.0)
	_right_leg.add_child(r_leg_m)

	# Articulated Arms
	_left_arm = Node3D.new()
	_left_arm.position = Vector3(-0.30, 1.12, 0.0)
	add_child(_left_arm)
	var l_arm_m := _make_box(Vector3(0.13, 0.48, 0.14), mat_vest)
	l_arm_m.position = Vector3(0.0, -0.22, 0.0)
	_left_arm.add_child(l_arm_m)

	_right_arm = Node3D.new()
	_right_arm.position = Vector3(0.30, 1.12, 0.0)
	add_child(_right_arm)
	var r_arm_m := _make_box(Vector3(0.13, 0.48, 0.14), mat_vest)
	r_arm_m.position = Vector3(0.0, -0.22, 0.0)
	_right_arm.add_child(r_arm_m)

	# Wooden Core Sample Box held in front
	_core_box = _make_box(Vector3(0.56, 0.22, 0.30), mat_wood)
	_core_box.position = Vector3(0.0, 0.94, 0.34)
	add_child(_core_box)


func _make_box(sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	return mi


func _make_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.75
	return m
