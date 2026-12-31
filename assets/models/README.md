# 3D Models (`assets/models/`)

This folder supports **automatic `.glb` / `.gltf` loading** via `scripts/ModelLoader.gd`.
Drop any matching `.glb` file here and restart the game — it will replace the procedural low-poly mesh automatically with zero code changes!

## Supported Auto-Loaded Filenames
- `worker.glb` -> `scripts/entities/Worker3D.gd`
- `forklift.glb` -> `scripts/entities/Forklift3D.gd`
- `truck.glb` -> `scripts/entities/CoreTruck3D.gd`
- `drilling_rig.glb` -> `scripts/entities/DrillingRig3D.gd`
- `warehouse.glb` -> `scripts/entities/ProcessingBase3D.gd`
- `excavator.glb` -> `scripts/entities/GoldQuarry3D.gd`
- `lab_building.glb` -> `scripts/World3D.gd`
- `kontora_building.glb` -> `scripts/World3D.gd`

When a file is not present, the game renders its built-in multi-part stylized low-poly 3D meshes so pressing **F5** runs immediately with 0 errors.
