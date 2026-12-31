class_name ModelLoader
extends RefCounted

## Auto-loader helper for optional .glb / .gltf models placed in res://assets/models/.
## If a model file exists, instantiates and returns it; otherwise returns null so
## the caller renders its detailed stylized low-poly procedural 3D mesh with zero errors.

const MODELS_DIR := "res://assets/models/"


static func try_load_model(model_name: String, target_scale: Vector3 = Vector3.ONE) -> Node3D:
	var candidates: Array[String] = [
		MODELS_DIR + model_name + ".glb",
		MODELS_DIR + model_name + ".gltf",
		MODELS_DIR + model_name + ".tscn"
	]
	for path in candidates:
		if ResourceLoader.exists(path):
			var packed: Resource = ResourceLoader.load(path)
			if packed is PackedScene:
				var inst: Node = (packed as PackedScene).instantiate()
				if inst is Node3D:
					var node3d: Node3D = inst as Node3D
					node3d.scale = target_scale
					return node3d
	return null
