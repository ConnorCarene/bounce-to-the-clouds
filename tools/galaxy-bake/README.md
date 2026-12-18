# Galaxy mutation bake

Blender scripts that bake the Galaxy texture (ColorMap + RoughnessMap per part) used by
`src/shared/MutationTextures.luau`. Copies of the project-files originals, so a machine with only
this repo can re-bake. Needs Blender 5.3 (or `pip install bpy==5.3.0`).

- `build_puff_galaxy.py`: Puff (rebuilds Puff with `build_puff.py`).
- `build_critter_galaxy.py`: the other species; expects `<Species>.blend` next to it.
  `galaxy_nodes()` in `build_puff_galaxy.py` is the shared pattern.
