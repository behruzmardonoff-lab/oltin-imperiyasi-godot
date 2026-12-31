class_name Worker3D
extends Node3D

## Articulated stylized 3D low-poly worker (hard hat, safety vest, swinging arms & legs)
## carrying a 3D wooden core box, sealed white/gold envelope, or working at a desk.

var waypoints: Array[Vector3] = []
var walk_speed: float = 2.3
var vest_color: Color = Color(0.96, 0.50, 0.08)
var hat_color: Color = Color(0.98, 0.84, 0.14)
var carry_type: String = "core_box" # "core_box", "envelope", "none"
var is_active: bool = true
var is_office_staff: bool = false

var _current_wp: int = 0
var _walk_phase: float = 0.0
var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _carry_mesh: Node3D
var _uses_external_model: bool = false
var _external_model_node: Node3D
var _anim_player: AnimationPlayer
var _walk_anim_name: String = ""
var _idle_anim_name: String = ""


func _ready() -> void:
	_walk_phase = randf() * TAU
	var custom_model: Node3D = ModelLoader.load_worker(1.45)
	if custom_model != null:
		add_child(custom_model)
		_uses_external_model = true
		_external_model_node = custom_model
		_detect_external_animations(custom_model)
		_build_carry_prop()
	else:
		_build_mesh()


func _detect_external_animations(model_root: Node3D) -> void:
	_anim_player = ModelLoader.find_animation_player(model_root)
	if _anim_player == null:
		return
	var anims: PackedStringArray = _anim_player.get_animation_list()
	for anim_name in anims:
		var lower: String = anim_name.to_lower()
		if _walk_anim_name == "" and (lower.contains("walk") or lower.contains("run") or lower.contains("move")):
			_walk_anim_name = anim_name
		elif _idle_anim_name == "" and lower.contains("idle"):
			_idle_anim_name = anim_name


func setup_route(points: Array[Vector3], p_speed: float = 2.3, p_vest: Color = Color(0.96, 0.50, 0.08), p_carry: String = "core_box") -> void:
	waypoints = points
	walk_speed = p_speed
	vest_color = p_vest
	carry_type = p_carry
	if waypoints.size() > 0:
		position = waypoints[0]
		_current_wp = 1 % waypoints.size()


func _process(delta: float) -> void:
	if _carry_mesh != null:
		_carry_mesh.visible = is_active and carry_type != "none"

	if not is_active:
		_reset_limbs(delta)
		return

	var speed_mult: float = GameState.get_global_speed_multiplier()

	if waypoints.size() < 2:
		# Subtle typing / working animation in place (for office desks & stations)
		_walk_phase += delta * 6.0 * speed_mult
		if _uses_external_model:
			if _anim_player != null and _idle_anim_name != "":
				_anim_player.speed_scale = speed_mult
				if _anim_player.current_animation != _idle_anim_name:
					_anim_player.play(_idle_anim_name)
			elif _external_model_node != null:
				_external_model_node.position.y = absf(sin(_walk_phase * 0.5)) * 0.02
				_external_model_node.rotation.x = sin(_walk_phase * 0.5) * 0.04
				_external_model_node.rotation.z = lerpf(_external_model_node.rotation.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		else:
			if _left_arm != null:
				_left_arm.rotation.x = -0.9 + sin(_walk_phase) * 0.18
			if _right_arm != null:
				_right_arm.rotation.x = -0.9 - sin(_walk_phase) * 0.18
		return

	var target: Vector3 = waypoints[_current_wp]
	var to_target: Vector3 = target - position
	to_target.y = 0.0
	var dist: float = to_target.length()
	var spd: float = walk_speed * speed_mult

	if dist < 0.14:
		_current_wp = (_current_wp + 1) % waypoints.size()
	else:
		var dir: Vector3 = to_target.normalized()
		position += dir * minf(dist, spd * delta)
		var target_yaw: float = atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 10.0, 0.0, 1.0))

	_walk_phase += delta * 10.5 * speed_mult
	if _uses_external_model:
		if _anim_player != null and _walk_anim_name != "":
			_anim_player.speed_scale = speed_mult
			if _anim_player.current_animation != _walk_anim_name:
				_anim_player.play(_walk_anim_name)
		elif _external_model_node != null:
			# Smooth procedural walk bob & sway when no AnimationPlayer walk track exists
			_external_model_node.position.y = absf(sin(_walk_phase)) * 0.085
			_external_model_node.rotation.z = sin(_walk_phase) * 0.075
			_external_model_node.rotation.x = 0.045 + cos(_walk_phase * 2.0) * 0.03
	else:
		var swing: float = sin(_walk_phase) * 0.65
		if _left_leg != null:
			_left_leg.rotation.x = swing
		if _right_leg != null:
			_right_leg.rotation.x = -swing
		if _left_arm != null:
			_left_arm.rotation.x = -0.78 + swing * 0.15 if carry_type != "none" else -swing * 0.5
		if _right_arm != null:
			_right_arm.rotation.x = -0.78 - swing * 0.15 if carry_type != "none" else swing * 0.5


func _reset_limbs(delta: float) -> void:
	var t: float = clampf(delta * 8.0, 0.0, 1.0)
	if _uses_external_model:
		if _anim_player != null:
			if _idle_anim_name != "" and _anim_player.current_animation != _idle_anim_name:
				_anim_player.play(_idle_anim_name)
			elif _idle_anim_name == "" and _anim_player.is_playing():
				_anim_player.stop()
		if _external_model_node != null:
			_external_model_node.position.y = lerpf(_external_model_node.position.y, 0.0, t)
			_external_model_node.rotation.x = lerpf(_external_model_node.rotation.x, 0.0, t)
			_external_model_node.rotation.z = lerpf(_external_model_node.rotation.z, 0.0, t)
		return
	if _left_leg != null:
		_left_leg.rotation.x = lerpf(_left_leg.rotation.x, 0.0, t)
	if _right_leg != null:
		_right_leg.rotation.x = lerpf(_right_leg.rotation.x, 0.0, t)
	if _left_arm != null:
		_left_arm.rotation.x = lerpf(_left_arm.rotation.x, 0.0, t)
	if _right_arm != null:
		_right_arm.rotation.x = lerpf(_right_arm.rotation.x, 0.0, t)


func _build_carry_prop() -> void:
	if carry_type == "none":
		return
	_carry_mesh = Node3D.new()
	_carry_mesh.position = Vector3(0.0, 0.86, 0.36)
	add_child(_carry_mesh)

	if carry_type == "envelope":
		var env := _make_box(Vector3(0.38, 0.07, 0.28), _make_mat(Color(0.96, 0.96, 0.92)))
		_carry_mesh.add_child(env)
		var seal := _make_box(Vector3(0.12, 0.08, 0.10), _make_mat(Color(0.98, 0.80, 0.16)))
		_carry_mesh.add_child(seal)
	elif carry_type == "core_box":
		var box := _make_box(Vector3(0.50, 0.20, 0.28), _make_mat(Color(0.65, 0.45, 0.22)))
		_carry_mesh.add_child(box)


func _build_mesh() -> void:
	var mat_vest := _make_mat(vest_color)
	var mat_pants := _make_mat(Color(0.16, 0.24, 0.36))
	var mat_boots := _make_mat(Color(0.20, 0.14, 0.10))
	var mat_skin := _make_mat(Color(0.89, 0.72, 0.56))
	var mat_hat := _make_mat(hat_color)
	var mat_hair := _make_mat(Color(0.15, 0.12, 0.10))
	var mat_wood := _make_mat(Color(0.65, 0.45, 0.22))
	var mat_env := _make_mat(Color(0.96, 0.96, 0.92))
	var mat_gold := _make_mat(Color(0.98, 0.80, 0.16))

	var torso := _make_box(Vector3(0.46, 0.56, 0.26), mat_vest)
	torso.position = Vector3(0.0, 0.92, 0.0)
	add_child(torso)

	var head := _make_box(Vector3(0.30, 0.30, 0.30), mat_skin)
	head.position = Vector3(0.0, 1.38, 0.0)
	add_child(head)

	if is_office_staff:
		var hair := _make_box(Vector3(0.32, 0.12, 0.32), mat_hair)
		hair.position = Vector3(0.0, 1.54, 0.0)
		add_child(hair)
	else:
		var hat_top := _make_box(Vector3(0.35, 0.14, 0.35), mat_hat)
		hat_top.position = Vector3(0.0, 1.56, 0.0)
		add_child(hat_top)
		var hat_brim := _make_box(Vector3(0.40, 0.04, 0.44), mat_hat)
		hat_brim.position = Vector3(0.0, 1.50, 0.04)
		add_child(hat_brim)

	_left_leg = Node3D.new()
	_left_leg.position = Vector3(-0.12, 0.62, 0.0)
	add_child(_left_leg)
	var l_leg_m := _make_box(Vector3(0.16, 0.50, 0.18), mat_pants)
	l_leg_m.position = Vector3(0.0, -0.25, 0.0)
	_left_leg.add_child(l_leg_m)
	var l_boot := _make_box(Vector3(0.17, 0.14, 0.24), mat_boots)
	l_boot.position = Vector3(0.0, -0.55, 0.03)
	_left_leg.add_child(l_boot)

	_right_leg = Node3D.new()
	_right_leg.position = Vector3(0.12, 0.62, 0.0)
	add_child(_right_leg)
	var r_leg_m := _make_box(Vector3(0.16, 0.50, 0.18), mat_pants)
	r_leg_m.position = Vector3(0.0, -0.25, 0.0)
	_right_leg.add_child(r_leg_m)
	var r_boot := _make_box(Vector3(0.17, 0.14, 0.24), mat_boots)
	r_boot.position = Vector3(0.0, -0.55, 0.03)
	_right_leg.add_child(r_boot)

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

	_carry_mesh = Node3D.new()
	_carry_mesh.position = Vector3(0.0, 0.94, 0.35)
	add_child(_carry_mesh)

	if carry_type == "envelope":
		var env := _make_box(Vector3(0.42, 0.08, 0.32), mat_env)
		_carry_mesh.add_child(env)
		var seal := _make_box(Vector3(0.14, 0.09, 0.12), mat_gold)
		_carry_mesh.add_child(seal)
	elif carry_type == "core_box":
		var box := _make_box(Vector3(0.58, 0.22, 0.30), mat_wood)
		_carry_mesh.add_child(box)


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
	m.roughness = 0.72
	return m
