# The Career persists as one versioned JSON file, built and restored by a `CareerSave` node, in a pinned custom user dir

The Career is saved to `career.json` in `user://`, one JSON file with an integer `version` and a chain of migrations (one step per format change, so a save from any older release loads). A `CareerSave` node in `main.tscn`, not an autoload, builds the save from the Career's owners (the Economy, the Hangar, the planet clock) on every Career change and restores them in its `_ready()`; it owns the file and its folder, and never decides gameplay. Each write goes to a temporary file that is then renamed, so a failed write never corrupts the last good save. The project pins a custom user-dir name, `one-small-delivery-pk`, so the save folder is unique on itch.io's shared origin and no longer follows `config/name`. Every start opens on the Title screen, where CONTINUE resumes the saved Career and NEW CAREER deletes the save and loads a fresh main scene.

**Status:** accepted. Decided in [#90](https://github.com/pkopczynski/lunar-lander/issues/90), resting on the research in [#89](https://github.com/pkopczynski/lunar-lander/issues/89) (JSON is the only Godot format inert on untrusted input; the web build syncs `user://` on file close); landed by [#110](https://github.com/pkopczynski/lunar-lander/issues/110). Supersedes [ADR 0003](0003-run-state-in-scene-nodes.md)'s consequence "nothing persists across runs"; ADR 0003's rule (Career state lives in scene nodes, with no autoload or mutable static state) and [ADR 0004](0004-one-test-seam-the-main-scene.md) hold.

## Why

A Career that vanishes with the tab gives no reason to save up or come back. Keeping the state in scene nodes and building the save from them keeps one owner per piece of state: the save is a read of the owners, and a New career is still just a fresh scene. JSON reads back numbers as floats, so money is read back with `int()`. Pinning the user dir before the first save ships means renaming the game never loses a save.

## Consequences

- Every release that changes the save format bumps `CareerSave.VERSION` and adds a migration step; wiping saves is never routine.
- New Career state must be added to the save (and to a migration for older saves). Flight physics, Tester mode and a Test flight are never saved; no time passes while the game is closed.
- A New career no longer reloads with `reload_current_scene()`: it instantiates a fresh main scene that keeps the save folder and skips the Title screen, then swaps it in (`SceneTree.change_scene_to_node()`).
- A flight closed mid-way is an Abandoned flight, settled on the next load ([#111](https://github.com/pkopczynski/lunar-lander/issues/111), format version 2): undocking saves a flight-under-way marker with the ship's fuel and Condition then, which the `CareerSave` restores like any saved state; the cancellation itself stays the Economy's decision (`Economy.cancel_mission(true)`), so the `CareerSave` still decides no gameplay. A corrupt save is set aside as `career.bad.json`; a save from a newer version is never written over or deleted.
- The save folder is injectable before the scene is ready: tests point it at a throwaway folder outside `user://`, so a test run never touches a player's save, and the capture tool turns saving off.
