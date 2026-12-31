class_name Forklift3D
extends Node3D

## Yellow 3D Forklift shuttling wooden core pallets inside the Processing Base yard
## with spinning wheels, lifting mast/forks, and flashing amber roof beacon.

var waypoints: Array[Vector3] = []
var move_speed: float = 3.2
var _current_wp: int = 0
var _pause_timer: float = 0.0
var _wheels: Array[MeshInstance3D] = []
var _fork_carriage: Node3D
var _pallet: Node3D
var _beacon_mat: StandardMaterial3D
var _anim_time: float = 0.0


func _ready() -> void:
	var custom_model: Node3D = ModelLoader.try_load_model("forklift", Vector3.ONE)
	if custom_model != null:
		add_child(custom_model)
	else:
		_build_mesh()


func setup_route(points: Array[Vector3]) -> void:
	waypoints = points
	if waypoints.size() > 0:
		position = waypoints[0]
		_current_wp = 1 % waypoints.size()


func _process(delta: float) -> void:
	_anim_time += delta
	if _beacon_mat != null:
		var pulse: float = 0.5 + 0.5 * sin(_anim_time * 9.0)
		_beacon_mat.emission_energy_multiplier = 0.6 + pulse * 2.0

	if waypoints.size() < 2:
		return

	if _pause_timer > 0.0:
		_pause_timer -= delta
		if _fork_carriage != null:
			var lift: float = 0.25 + 0.35 * sin((1.0 - maxf(0.0, _pause_timer)) * PI)
			_fork_carriage.position.y = lerpf(_fork_carriage.position.y, lift, clampf(delta * 8.0, 0.0, 1.0))
		return

	if _fork_carriage != null:
		_fork_carriage.position.y = lerpf(_fork_carriage.position.y, 0.24, clampf(delta * 8.0, 0.0, 1.0))

	var target: Vector3 = waypoints[_current_wp]
	var to_target: Vector3 = target - position
	to_target.y = 0.0
	var dist: float = to_target.length()
	var spd: float = move_speed * GameState.get_global_speed_multiplier() * (1.0 + GameState.get_manager_bonus("logistika_boshligi"))

	if dist < 0.2:
		_current_wp = (_current_wp + 1) % waypoints.size()
		_pause_timer = 0.75
		if _pallet != null:
			_pallet.visible = (_current_wp % 2 == 1)
	else:
		var dir: Vector3 = to_target.normalized()
		var step: float = minf(dist, spd * delta)
		position += dir * step
		var target_yaw: float = atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 8.0, 0.0, 1.0))
		for w in _wheels:
			w.rotate_x(step * 2.8)


func _build_mesh() -> void:
	var mat_yellow := _make_mat(Color(0.98, 0.74, 0.08), 0.35, 0.25)
	var mat_dark := _make_mat(Color(0.15, 0.17, 0.22), 0.8, 0.2)
	var mat_steel := _make_mat(Color(0.66, 0.70, 0.76), 0.3, 0.75)
	var mat_wood := _make_mat(Color(0.66, 0.47, 0.24), 0.85, 0.0)
	_beacon_mat = _make_mat(Color(1.0, 0.56, 0.05), 0.2, 0.0)
	_beacon_mat.emission_enabled = true
	_beacon_mat.emission = Color(1.0, 0.55, 0.05)
	_beacon_mat.emission_energy_multiplier = 1.6

	# Main body & rear counterweight (front is +Z)
	var body := _make_box(Vector3(1.12, 0.52, 1.55), mat_yellow)
	body.position = Vector3(0.0, 0.52, -0.15)
	add_child(body)

	var counterweight := _make_box(Vector3(1.16, 0.62, 0.45), mat_dark)
	counterweight.position = Vector3(0.0, 0.58, -0.92)
	add_child(counterweight)

	# Roll cage pillars & roof
	for sx in [-0.46, 0.46]:
		for sz in [-0.62, 0.34]:
			var post := _make_box(Vector3(0.08, 0.96, 0.08), mat_dark)
			post.position = Vector3(sx, 1.24, sz)
			add_child(post)

	var roof := _make_box(Vector3(1.02, 0.08, 1.08), mat_dark)
	roof.position = Vector3(0.0, 1.74, -0.14)
	add_child(roof)

	var beacon := _make_box(Vector3(0.18, 0.16, 0.18), _beacon_mat)
	beacon.position = Vector3(0.0, 1.86, -0.45)
	add_child(beacon)

	# Front vertical mast
	for sx in [-0.34, 0.34]:
		var mast := _make_box(Vector3(0.10, 1.75, 0.12), mat_dark)
		mast.position = Vector3(sx, 1.05, 0.68)
		add_child(mast)

	# Lifting fork carriage + wooden core pallet
	_fork_carriage = Node3D.new()
	_fork_carriage.position = Vector3(0.0, 0.24, 0.78)
	add_child(_fork_carriage)

	var backplate := _make_box(Vector3(0.86, 0.42, 0.08), mat_steel)
	backplate.position = Vector3(0.0, 0.22, 0.0)
	_fork_carriage.add_child(backplate)

	for sx in [-0.26, 0.26]:
		var tine := _make_box(Vector3(0.10, 0.06, 0.92), mat_steel)
		tine.position = Vector3(sx, 0.04, 0.46)
		_fork_carriage.add_child(tine)

	_pallet = Node3D.new()
	_pallet.position = Vector3(0.0, 0.10, 0.50)
	_fork_carriage.add_child(_pallet)
	var p_base := _make_box(Vector3(0.95, 0.10, 0.85), mat_wood)
	_pallet.add_child(p_base)
	for i in range(2):
		var crate := _make_box(Vector3(0.82, 0.26, 0.34), mat_wood)
		crate.position = Vector3(0.0, 0.18 + float(i) * 0.28, 0.0)
		_pallet.add_child(crate)

	# 4 Wheels
	var wheel_offsets: Array[Vector3] = [
		Vector3(-0.62, 0.26, 0.36),
		Vector3(0.62, 0.26, 0.36),
		Vector3(-0.58, 0.24, -0.68),
		Vector3(0.58, 0.24, -0.68)
	]
	for off in wheel_offsets:
		var wheel := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.24
		cyl.bottom_radius = 0.24
		cyl.height = 0.18
		cyl.radial_segments = 10
		wheel.mesh = cyl
		wheel.material_override = mat_dark
		wheel.rotation.z = PI * 0.5
		wheel.position = off
		add_child(wheel)
		_wheels.append(wheel)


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
