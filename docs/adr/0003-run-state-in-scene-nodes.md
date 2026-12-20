# Run state lives in scene nodes, and restart reloads the scene

All of a run's state (the Bank account, offers, Contracts, the planet clock, the ship) lives in nodes of `main.tscn`, with no autoloads and no mutable static state. Restart is `reload_current_scene()`, so a new run starts clean just because the scene reloads. The Office pauses the tree while it shows. Whatever must keep running behind it opts in with process mode Always (the Economy, so offer timers run on). Whatever must stop stays pausable (the planet clock).

**Status:** accepted. Recorded on 2026-11-06, after the fact. Amended by [ADR 0008](0008-career-replaces-the-run.md): the run is now a Career, R no longer restarts, and a crash is recovered in place; state still lives in scene nodes, and a fresh start still reloads the scene. Amended by [ADR 0011](0011-career-saved-as-one-versioned-json-file.md): the Career now persists in a save file, built from and restored into those scene nodes by a `CareerSave` node.

## Why

Stated in [#16](https://github.com/pkopczynski/lunar-lander/issues/16) (Implementation Decisions): "Restart stays a scene reload. All economy state lives in scene nodes: no autoload, no static state. A new run starts clean simply because the scene reloads." The pause split is stated in #16 (Economy "process mode Always, so the Office pausing the tree never freezes it") and [#39](https://github.com/pkopczynski/lunar-lander/issues/39) (the clock "pauses with the tree, so it stops while the office shows").

Reconstructed, not recorded: the alternative was an autoload singleton, which survives a reload and would need its own reset code for every field.

## Consequences

- ~~Nothing persists across runs~~: superseded by [ADR 0011](0011-career-saved-as-one-versioned-json-file.md). The Career is saved to one JSON file and restored into the scene nodes when the scene is ready; a New career deletes the save and loads a fresh scene.
- Static state is limited to data built once when its script loads and only read after that: the tables `ShipType.SPARROW`/`MULE`/`HALO`/`ALL`, `Upgrade.ALL` and its named upgrades (`Upgrade.STRONGER_ENGINE`…), `Location.VALLEY`/`MINE`/`METROPOLIS`/`ALL`, `Commodity.ALL` and its named Commodities (`Commodity.WATER`…), `SkyLook.KEYFRAMES` and `Skyline.DEPTHS`, and the shared `Clouds.shading_texture`. Game code never reassigns them or changes their entries or fields, so they carry nothing from one run to the next. Nothing enforces this (they're `static var`s because GDScript can't build objects in a `const`; root README, Code conventions). The exceptions are tests: `tests/test_office.gd` appends a temporary ship type to `ShipType.ALL`, and `tests/test_upgrades.gd` temporary upgrades to `Upgrade.ALL`, each erasing them again.
- `SceneTree.paused` survives a reload, so the new scene's Title screen sets it again in `_ready()` (root README, Gotchas).
