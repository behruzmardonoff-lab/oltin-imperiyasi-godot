extends Node3D

## Oltin Imperiyasi - 3-Scene 3D World Manager
## Cleanly switches between:
##  - "dala"    -> FieldDepotScene (Truck Depot top-down 3D style, 4 dynamic biomes)
##  - "sexlar"  -> WorkshopsScene  (TV Empire cutaway 3D rooms)
##  - "kontora" -> KontoraScene    (TV Empire cutaway 3D city HQ)

const FIELD_SCENE := preload("res://scenes/FieldDepotScene.tscn")
const WORKSHOPS_SCENE := preload("res://scenes/WorkshopsScene.tscn")
const KONTORA_SCENE := preload("res://scenes/KontoraScene.tscn")

@onready var camera_rig: CameraRig3D = $CameraRig3D
@onready var hud: CanvasLayer = $HUD
@onready var entities_root: Node3D = $Entities
@onready var fx_root: Node3D = $FloatingFX
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $SunLight

var _active_scene_name: String = ""
var _active_scene_node: Node3D = null
var _floating_labels: Array[Dictionary] = []


func _ready() -> void:
	ModelLoader.ensure_initialized()
	camera_rig.tapped.connect(_on_screen_tapped)
	GameState.floating_text_requested.connect(_spawn_floating_text)
	GameState.contract_started.connect(_on_contract_started)

	if hud != null:
		hud.switch_scene_requested.connect(switch_to_scene)

	switch_to_scene("dala")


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
			lbl.position.y += delta * 2.0
			var alpha: float = clampf(1.0 - (age / 1.6), 0.0, 1.0)
			lbl.modulate.a = alpha
			lbl.outline_modulate.a = alpha
		i -= 1


func switch_to_scene(scene_name: String) -> void:
	if _active_scene_name == scene_name and _active_scene_node != null:
		return

	if _active_scene_node != null and is_instance_valid(_active_scene_node):
		_active_scene_node.queue_free()
		_active_scene_node = null

	_active_scene_name = scene_name
	match scene_name:
		"sexlar":
			_active_scene_node = WORKSHOPS_SCENE.instantiate() as Node3D
			entities_root.add_child(_active_scene_node)
			camera_rig.fly_to(Vector3(0.0, 0.0, 0.4), 22.5)
			_apply_lighting("industrial")
		"kontora":
			_active_scene_node = KONTORA_SCENE.instantiate() as Node3D
			entities_root.add_child(_active_scene_node)
			camera_rig.fly_to(Vector3(0.0, 0.0, 0.6), 22.0)
			_apply_lighting("city")
		_:
			_active_scene_name = "dala"
			_active_scene_node = FIELD_SCENE.instantiate() as Node3D
			entities_root.add_child(_active_scene_node)
			camera_rig.fly_to(Vector3(0.0, 0.0, 0.2), 23.0)
			_apply_lighting(GameState.get_active_biome())


func _on_contract_started(_contract_id: String, biome: String) -> void:
	if _active_scene_name == "dala":
		_apply_lighting(biome)
	else:
		switch_to_scene("dala")


func _apply_lighting(theme: String) -> void:
	if sun_light != null:
		sun_light.shadow_enabled = true
		sun_light.shadow_bias = 0.03
		sun_light.shadow_blur = 1.25

	if world_env == null or world_env.environment == null or world_env.environment.sky == null:
		return
	var sky_mat: Material = world_env.environment.sky.sky_material
	if not (sky_mat is ProceduralSkyMaterial):
		return
	var psm: ProceduralSkyMaterial = sky_mat as ProceduralSkyMaterial

	match theme:
		"red_canyon":
			psm.sky_top_color = Color(0.42, 0.36, 0.64)
			psm.sky_horizon_color = Color(0.96, 0.64, 0.42)
			psm.ground_horizon_color = Color(0.76, 0.42, 0.26)
			if sun_light != null:
				sun_light.light_color = Color(1.0, 0.86, 0.70)
				sun_light.light_energy = 1.40
		"alpine_mountains":
			psm.sky_top_color = Color(0.18, 0.48, 0.86)
			psm.sky_horizon_color = Color(0.80, 0.90, 0.98)
			psm.ground_horizon_color = Color(0.52, 0.58, 0.52)
			if sun_light != null:
				sun_light.light_color = Color(0.98, 0.99, 1.0)
				sun_light.light_energy = 1.32
		"frozen_north":
			psm.sky_top_color = Color(0.24, 0.48, 0.78)
			psm.sky_horizon_color = Color(0.84, 0.93, 1.0)
			psm.ground_horizon_color = Color(0.82, 0.89, 0.96)
			if sun_light != null:
				sun_light.light_color = Color(0.90, 0.96, 1.0)
				sun_light.light_energy = 1.25
		"city", "industrial":
			psm.sky_top_color = Color(0.28, 0.60, 0.92)
			psm.sky_horizon_color = Color(0.94, 0.93, 0.86)
			psm.ground_horizon_color = Color(0.58, 0.66, 0.52)
			if sun_light != null:
				sun_light.light_color = Color(1.0, 0.97, 0.89)
				sun_light.light_energy = 1.42
		_:
			# golden_desert
			psm.sky_top_color = Color(0.24, 0.56, 0.90)
			psm.sky_horizon_color = Color(0.97, 0.87, 0.70)
			psm.ground_horizon_color = Color(0.88, 0.76, 0.56)
			if sun_light != null:
				sun_light.light_color = Color(1.0, 0.96, 0.85)
				sun_light.light_energy = 1.38


func _on_screen_tapped(screen_pos: Vector2) -> void:
	if camera_rig.camera == null or hud == null:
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

	if sel_type == "field_depot":
		hud.open_field_sheet()
	elif sel_type == "workshop_room":
		hud.open_workshop_room_sheet(sel_id)
	elif sel_type == "kontora_room":
		hud.open_kontora_room_sheet(sel_id)


func _spawn_floating_text(scene_name: String, world_pos: Vector3, text: String, color: Color) -> void:
	if scene_name != _active_scene_name:
		return
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = world_pos
	lbl.font_size = 42
	lbl.pixel_size = 0.015
	lbl.modulate = color
	lbl.outline_size = 9
	lbl.outline_modulate = Color(0.06, 0.08, 0.12)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fx_root.add_child(lbl)
	_floating_labels.append({"node": lbl, "age": 0.0})
