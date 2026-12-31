class_name CameraRig3D
extends Node3D

## Smooth touch/mouse pan, pinch/wheel zoom, right-click/two-finger orbit,
## clamped polar angle, and Lumber Inc.-style ~45-degree isometric framing on frame 1.

signal tapped(screen_pos: Vector2)

@export var min_zoom: float = 12.0
@export var max_zoom: float = 52.0
@export var min_pitch_deg: float = -66.0
@export var max_pitch_deg: float = -24.0
@export var pan_bounds_min: Vector2 = Vector2(-22.0, -26.0)
@export var pan_bounds_max: Vector2 = Vector2(22.0, 18.0)

var _target_pos: Vector3 = Vector3(-0.5, 0.0, 1.0)
var _target_yaw: float = deg_to_rad(18.0)
var _target_pitch: float = deg_to_rad(-45.0)
var _target_zoom: float = 28.0

var _is_panning: bool = false
var _is_orbiting: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _drag_distance: float = 0.0

var _touches: Dictionary = {}
var _prev_pinch_dist: float = 0.0
var _prev_two_center: Vector2 = Vector2.ZERO

@onready var _pivot: Node3D = $Pivot
@onready var camera: Camera3D = $Pivot/Camera3D


func _ready() -> void:
	global_position = _target_pos
	rotation.y = _target_yaw
	if _pivot != null:
		_pivot.rotation.x = _target_pitch
	if camera != null:
		camera.position = Vector3(0.0, 0.0, _target_zoom)
		camera.current = true


func _process(delta: float) -> void:
	var t: float = clampf(delta * 9.0, 0.0, 1.0)
	global_position = global_position.lerp(_target_pos, t)
	rotation.y = lerp_angle(rotation.y, _target_yaw, t)
	if _pivot != null:
		_pivot.rotation.x = lerpf(_pivot.rotation.x, _target_pitch, t)
	if camera != null:
		camera.position.z = lerpf(camera.position.z, _target_zoom, t)


func fly_to(world_pos: Vector3, zoom_dist: float = -1.0) -> void:
	_target_pos = _clamp_pos(Vector3(world_pos.x, 0.0, world_pos.z))
	if zoom_dist > 0.0:
		_target_zoom = clampf(zoom_dist, min_zoom, max_zoom)


func reset_overview() -> void:
	_target_pos = Vector3(-0.5, 0.0, -2.0)
	_target_yaw = deg_to_rad(18.0)
	_target_pitch = deg_to_rad(-45.0)
	_target_zoom = 34.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_panning = true
				_press_pos = mb.position
				_drag_distance = 0.0
			else:
				if _is_panning and _drag_distance < 12.0:
					tapped.emit(mb.position)
				_is_panning = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_is_orbiting = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_zoom = clampf(_target_zoom - 2.8, min_zoom, max_zoom)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_zoom = clampf(_target_zoom + 2.8, min_zoom, max_zoom)

	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if _is_panning:
			_drag_distance += mm.relative.length()
			_pan_by_screen_delta(mm.relative)
		elif _is_orbiting:
			_orbit_by_screen_delta(mm.relative)

	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 1:
				_press_pos = st.position
				_drag_distance = 0.0
			elif _touches.size() == 2:
				_init_two_finger_gesture()
		else:
			if _touches.size() == 1 and _drag_distance < 14.0:
				tapped.emit(st.position)
			_touches.erase(st.index)
			if _touches.size() == 2:
				_init_two_finger_gesture()

	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		_touches[sd.index] = sd.position
		if _touches.size() == 1:
			_drag_distance += sd.relative.length()
			_pan_by_screen_delta(sd.relative)
		elif _touches.size() >= 2:
			_handle_two_finger_drag()


func _init_two_finger_gesture() -> void:
	var pts: Array = _touches.values()
	if pts.size() < 2:
		return
	var p0: Vector2 = pts[0]
	var p1: Vector2 = pts[1]
	_prev_pinch_dist = p0.distance_to(p1)
	_prev_two_center = (p0 + p1) * 0.5


func _handle_two_finger_drag() -> void:
	var pts: Array = _touches.values()
	if pts.size() < 2:
		return
	var p0: Vector2 = pts[0]
	var p1: Vector2 = pts[1]
	var dist: float = p0.distance_to(p1)
	var center: Vector2 = (p0 + p1) * 0.5

	if _prev_pinch_dist > 1.0:
		var pinch_delta: float = dist - _prev_pinch_dist
		_target_zoom = clampf(_target_zoom - pinch_delta * 0.07, min_zoom, max_zoom)

	var center_delta: Vector2 = center - _prev_two_center
	_orbit_by_screen_delta(center_delta)

	_prev_pinch_dist = dist
	_prev_two_center = center


func _pan_by_screen_delta(screen_delta: Vector2) -> void:
	var scale_factor: float = _target_zoom * 0.0022
	var right: Vector3 = Vector3(cos(_target_yaw), 0.0, -sin(_target_yaw))
	var forward: Vector3 = Vector3(sin(_target_yaw), 0.0, cos(_target_yaw))
	var move: Vector3 = (-right * screen_delta.x - forward * screen_delta.y) * scale_factor
	_target_pos = _clamp_pos(_target_pos + move)


func _orbit_by_screen_delta(screen_delta: Vector2) -> void:
	_target_yaw -= screen_delta.x * 0.006
	_target_pitch = clampf(
		_target_pitch - screen_delta.y * 0.005,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)


func _clamp_pos(pos: Vector3) -> Vector3:
	return Vector3(
		clampf(pos.x, pan_bounds_min.x, pan_bounds_max.x),
		0.0,
		clampf(pos.z, pan_bounds_min.y, pan_bounds_max.y)
	)
