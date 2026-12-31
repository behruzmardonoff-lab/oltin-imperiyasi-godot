# 3D Models (`assets/models/`)

This folder is ready for drop-in `.glb` / `.gltf` 3D assets to replace the built-in stylized low-poly `MeshInstance3D` procedural placeholders.

## Recommended Swap Targets
- `drilling_rig.glb` -> used by `scripts/entities/DrillingRig3D.gd`
- `core_truck.glb` -> used by `scripts/entities/CoreTruck3D.gd`
- `worker.glb` -> used by `scripts/entities/Worker3D.gd`
- `processing_base.glb` -> used by `scripts/entities/ProcessingBase3D.gd`
- `gold_quarry.glb` -> used by `scripts/entities/GoldQuarry3D.gd`
- `lab_building.glb` / `kontora_building.glb` -> used by `scripts/World3D.gd`

All current entities construct clean procedural low-poly meshes in code so the project runs immediately with zero external dependencies.
