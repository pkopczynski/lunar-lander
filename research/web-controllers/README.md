# How controllers behave in Godot web builds

Research for [How controllers behave in Godot web builds](https://github.com/pkopczynski/lunar-lander/issues/246). It records facts only; [Controller layout for flight](https://github.com/pkopczynski/lunar-lander/issues/253) chooses the layout.

Checked on 2026-12-27 against Godot 4.7.2 (tag `4.7.2-stable`, local build `ed1daf0bf`) and this repo at `4368f74`. Engine paths below are relative to that tag. **[ran]** marks what a headless run of the local engine showed. **[inferred]** marks a conclusion drawn from source that nobody has watched happen. No physical controller and no browser build was tested.

## Short answer

- A controller can't play the game today. It turns, thrusts and moves the cursor, but **no controller button confirms or cancels**: `ui_accept` and `ui_cancel` are keyboard-only in 4.7.2. A controller can't get past the Title screen.
- The left stick and the D-pad already do both turning (left/right) and thrust (up).
- Turning is already analogue in code; thrust is on or off.
- One push of the stick can move a menu cursor several steps, because the menus count every stick event.
- A controller appears only after the player presses something on it. The browser decides the mapping, and the game can't tell an Xbox pad from a PlayStation one through Godot's API.

## 1. Which actions have controller bindings

Defaults, from [`input_map.cpp` lines 451–512](https://github.com/godotengine/godot/blob/4.7.2-stable/core/input/input_map.cpp#L451-L512). **[ran]** with this project loaded, listing `InputMap.action_get_events()`: same result.

| Action | Controller binding | Deadzone | Used for here |
|---|---|---|---|
| `ui_up` | D-pad up, left stick up | 0.5 | main engine, menus |
| `ui_down` | D-pad down, left stick down | 0.5 | menus |
| `ui_left`, `ui_right` | D-pad, left stick | 0.5 | turning, menus |
| `ui_accept` | **none** (Enter, keypad Enter, Space) | 0.5 | every confirm |
| `ui_cancel` | **none** (Escape) | 0.5 | every back |
| `ui_select` | Y / Triangle (and Space) | 0.5 | not used by the game |
| `parachute`, `side_thrust_left`, `side_thrust_right`, `reverse_thrust`, `restart`, `office` | **none** | 0.2 | flight; `project.godot`, `[input]` |

- The missing buttons are the same in the tags 4.5, 4.6 and 4.7 and on `master`, so an engine update doesn't fix this.
- `ui_*` events can be changed in Project Settings, but the actions can't be removed ([ProjectSettings docs](https://github.com/godotengine/godot/blob/4.7.2-stable/doc/classes/ProjectSettings.xml#L1312-L1315)).
- `reverse_thrust` is bound to the physical Down key, not to `ui_down`. So stick or D-pad down does **not** fire reverse thrust.
- Space is both `ui_accept` and `parachute`. `office.gd:346` keeps them apart in flight by ignoring events that are also `parachute`. An accept button that shares a button with the parachute would be treated the same way.

Without any binding for accept:

- Title screen: up and down move, nothing chooses (`title_screen.gd:106-117`).
- Terminal: the cursor moves; opening, buying, confirming and leaving need the keyboard (`office.gd:377-394`).

## 2. How the game reads input

| Input | Call | Digital or analogue |
|---|---|---|
| Main engine | `Input.is_action_pressed("ui_up")`, `lander.gd:509` | digital |
| Turning | `Input.get_axis("ui_left", "ui_right")`, `lander.gd:787` | analogue |
| Turning while Docked | the same, `lander.gd:1075` | analogue |
| Side thrusters | `Input.get_axis(...)`, `lander.gd:582` | analogue |
| Reverse thrust | `Input.is_action_pressed(...)`, `lander.gd:587` | digital |
| Parachute, R | `event.is_action_pressed(...)`, `lander.gd:334-338` | one event |
| Menus | `event.is_action_pressed(...)` in every screen's `handle_input()` | one event |
| Holding left/right in the Market | `Input.is_action_pressed(...)`, `market_screen.gd:223` | digital, own repeat |

### Analogue turning and the deadzone

An action's strength is 0 below the deadzone, then rises evenly from 0 to 1 ([`input_event.cpp` lines 1145–1160](https://github.com/godotengine/godot/blob/4.7.2-stable/core/input/input_event.cpp#L1145-L1160)). With today's 0.5 **[ran]**:

| Stick, sideways | 0.3 | 0.5 | 0.6 | 0.71 | 0.75 | 1.0 |
|---|---|---|---|---|---|---|
| Turn strength | 0 | 0 | 0.2 | 0.41 | 0.5 | 1.0 |

- Keys and the D-pad always give 0 or 1. Full stick gives the same turn rate as a key, so a stick adds finer control but no extra speed.
- Each axis has its own deadzone, because the game uses `get_axis()` and not `get_vector()`. Godot's docs call the resulting square shape less good for two axes used together ([controllers guide](https://docs.godotengine.org/en/stable/tutorials/inputs/controllers_gamepads_joysticks.html)).
- Stick at full tilt up and to the right (0.71, 0.71): engine on, turn at 41% **[ran]**. On a stick limited to a circle the most turn available with the engine on is about 73% (0.87, 0.5), worked out from the same formula. Thrust also starts by accident once the stick is 0.5 up during a turn.
- Godot's default deadzone is 0.5. Its docs use 0.2 as the example that hides stick drift (same guide).

### Side thrusters would waste fuel at part strength

`side_jet()` returns the analogue strength and the push scales with it, but `fire_jet()` burns fuel at the full rate however small the push is (`lander.gd:538-539`, `605-607`). Keys never show this. A stick or trigger bound to side thrust would.

### Menus and the stick

- `InputEvent.is_action_pressed()` ignores only echoes, and a stick event is never an echo ([`input_event.cpp` lines 54–58 and 90–92](https://github.com/godotengine/godot/blob/4.7.2-stable/core/input/input_event.cpp#L54-L92)). So it is true for **every** stick event past the deadzone.
- **[ran]** One push down and back, sampled as 8 values, gave 6 "pressed" events. In the menus that is up to 6 steps **[inferred]**.
- Godot's own Controls avoid this by also asking `Input.is_action_just_pressed_by_event()` ([`viewport.cpp` lines 2340–2380](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/main/viewport.cpp#L2340-L2380)). The game draws its own menus, so it doesn't get that.
- The D-pad gives one event per press. It never repeats while held (controllers guide, "Echo events").
- The same applies to any one-event action (`parachute`, `restart`, `office`) bound to an analogue trigger or stick.

### Prompts name keys only

- `Press R for recovery`: `lander.gd:210-217`.
- `O  ENTER THE OFFICE`, `O  ENTER THE WORKSHOP`, `TEST FLIGHT — R ENDS IT`: `hud.gd:39-46`.
- `RETURN` and `ESC` in the Terminal's key hints: the `Screen` hints in `office.gd`, `market_screen.gd:109-110`, `tester.gd:43`.
- The controls on the upgrades: `SPACE OPENS…`, `A PUSHES RIGHT, D LEFT`, `DOWN`: `upgrade.gd:75-77`.

## 3. What the browser does

### Support

| | Chrome, Edge | Firefox | Safari |
|---|---|---|---|
| Gamepad API | 35 / 12 | 29 | 10.1, also iOS |
| Vibration (`vibrationActuator`) | 68 | no | 16.4 on macOS, not iOS |
| `gamepad` permissions policy | 103 | no | no |

Source: MDN compatibility data for [`getGamepads`](https://github.com/mdn/browser-compat-data/blob/main/api/Navigator.json), [`Gamepad`](https://github.com/mdn/browser-compat-data/blob/main/api/Gamepad.json) and [`Permissions-Policy`](https://github.com/mdn/browser-compat-data/blob/main/http/headers/Permissions-Policy.json).

### A press before the pad appears

- `getGamepads()` returns an empty list until the player uses the pad, to limit fingerprinting ([W3C Gamepad](https://www.w3.org/TR/gamepad/#dom-navigator-getgamepads)). Godot's docs say the same: not detected until a button is pressed ([Exporting for the Web](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html#gamepads)).
- Firefox also accepts a stick move of 0.1 or more ([`GamepadManager.cpp`](https://github.com/mozilla-firefox/firefox/blob/main/dom/gamepad/GamepadManager.cpp), `AXIS_FIRST_INTENT_THRESHOLD_VALUE`).
- So `Input.get_connected_joypads()` being empty at the start doesn't mean there is no pad. The `Input.joy_connection_changed` signal says when one appears; the web build raises it from the browser's `gamepadconnected` event ([`display_server_web.cpp` lines 862–875](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/display_server_web.cpp#L862-L875)).
- Whether that first press also acts in the game isn't certain. Godot polls state, so a button still held on the next frame counts as pressed **[inferred]**.

### Where the page is hosted

- Godot's docs require a secure context: HTTPS, or `localhost` for testing ([Exporting for the Web](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html#gamepads), [MDN](https://developer.mozilla.org/en-US/docs/Web/Security/Defenses/Secure_Contexts)). Chromium today only counts insecure use ([`navigator_gamepad.cc`](https://github.com/chromium/chromium/blob/main/third_party/blink/renderer/modules/gamepad/navigator_gamepad.cc)).
- Inside an iframe the pad works by default: the policy's default is `*`. A host can switch it off ([W3C, Permissions Policy](https://www.w3.org/TR/gamepad/#permission-policy)). Godot then sees no pads and raises no error ([`library_godot_input.js` lines 181–194](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/js/libs/library_godot_input.js#L181-L194)).

### Focus loss

- **Hidden tab:** browsers pause `requestAnimationFrame` in most cases ([MDN](https://developer.mozilla.org/en-US/docs/Web/API/Window/requestAnimationFrame)), and Godot's web main loop runs on it, so the game and its polling stop.
- **Visible but unfocused window:** Chrome checks that the page is visible, and Firefox that the tab isn't in the background, not that it has focus (sources above). So the pad can still fly the ship **[inferred]**. Safari stops watching pads when the view becomes inactive ([`UIGamepadProvider.cpp`](https://github.com/WebKit/WebKit/blob/main/Source/WebKit/UIProcess/Gamepad/UIGamepadProvider.cpp), `viewBecameInactive`).
- **Godot's setting `ignore_joypad_on_unfocused_application`** is new in 4.7 and off by default ([PR 115119](https://github.com/godotengine/godot/pull/115119)). It looks useless on the web in 4.7.2: it depends on `application_focused`, which only the application focus notifications change ([`scene_tree.cpp` lines 934–942](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/main/scene_tree.cpp#L934-L942)), and nothing under `platform/web` sends them **[inferred]**.
- **Held keys have the same gap.** The browser's `blur` calls `release_pressed_events()`, which returns early while `application_focused` is true ([`input.cpp` lines 1600–1604](https://github.com/godotengine/godot/blob/4.7.2-stable/core/input/input.cpp#L1600-L1604)). A key held while the window loses focus can stay pressed. Godot has an open report of this, for the web editor ([issue 126632](https://github.com/godotengine/godot/issues/126632)).
- **Unplugging the pad** releases every action it held ([`input.cpp` lines 683–695](https://github.com/godotengine/godot/blob/4.7.2-stable/core/input/input.cpp#L683-L695)). Nothing pauses the game.

## 4. Mappings

- On the web Godot uses its own controller code. Desktop builds use SDL 3 since 4.5, so a pad can behave differently in the editor and in the browser (controllers guide). An SDL driver for the web was tried and dropped ([PR 109645](https://github.com/godotengine/godot/pull/109645)).
- If the browser reports `mapping: "standard"`, Godot uses one shared "Standard Gamepad Mapping" and names the pad that. If not, it builds an ID from the OS, vendor and product and looks for it in its list of web pads ([`get_guid`, lines 260–299](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/js/libs/library_godot_input.js#L260-L299); [`godotcontrollerdb.txt`, "Web"](https://github.com/godotengine/godot/blob/4.7.2-stable/core/input/godotcontrollerdb.txt)). A pad in neither passes through raw, so buttons may be wrong; `Input.is_joy_known()` is then false.
- **Brand:** for a standard pad `get_joy_name()` returns the shared name, and `get_joy_info()` is always empty on the web ([Input docs](https://github.com/godotengine/godot/blob/4.7.2-stable/doc/classes/Input.xml#L178-L191)). Godot's API therefore can't choose between "A" and "Cross" for a prompt. The browser's own `Gamepad.id` has a name, readable through `JavaScriptBridge`, but its format differs per browser.
- **Button position is what is standard, not its label.** Godot's A is the bottom face button on every standard pad ([W3C, Remapping](https://www.w3.org/TR/gamepad/#remapping)).
- **Triggers** arrive as analogue axes on standard pads (`TRIGGER_LEFT`, `TRIGGER_RIGHT`), not buttons ([`display_server_web.cpp` lines 987–996](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/display_server_web.cpp#L987-L996)).
- **The Guide/Home button never arrives** on a standard pad: it is button 16, and Godot copies only 0–15 ([`library_godot_input.js` line 681](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/js/libs/library_godot_input.js#L681)).

## 5. Known Godot web issues

| Issue | State | Effect here |
|---|---|---|
| [Vibration does nothing on the web, 96985](https://github.com/godotengine/godot/issues/96985) | open; the fix, [PR 114344](https://github.com/godotengine/godot/pull/114344), was closed unmerged | no rumble |
| [Input stops after the first events, 107697](https://github.com/godotengine/godot/issues/107697) | fixed in 4.5 | none |
| [Triggers dead on the web, 81758](https://github.com/godotengine/godot/issues/81758) | fixed in 4.4 | none |
| [Actions stuck in Chrome, 82732](https://github.com/godotengine/godot/issues/82732) | fixed in 4.2 | none |
| [Firefox swaps X and Y on a Logitech F710, 92811](https://github.com/godotengine/godot/issues/92811) | closed: also seen outside Godot | X and Y are the risky pair |
| [Xbox 360 pad unknown in Firefox on Mac, 32831](https://github.com/godotengine/godot/issues/32831) | open since 3.1; 4.7.2 now reads Firefox's ID format | unknown |

Godot's docs warn that quality varies between browsers and suggest asking players to try another one (controllers guide, "Web").

## 6. How to test

1. **Automated, no pad:** build `InputEventJoypadButton` or `InputEventJoypadMotion` and send it with `Input.parse_input_event()`. This works headless, so it fits `tests/`. It covers bindings, deadzones and menu steps, not browser mappings.
2. **Pad alone:** open [hardwaretester.com/gamepad](https://hardwaretester.com/gamepad), which Godot's docs name, in the same browser. If a button is wrong there, the game can't be the cause.
3. **Pad with Godot:** the [Joypads demo](https://github.com/godotengine/godot-demo-projects/tree/master/misc/joypads), exported for the web.
4. **The game in a browser:** serve the export on `localhost`. A desktop run doesn't count, because it uses SDL. Check: first press, each button, both triggers, one stick push in a menu, unplugging, switching windows.

## Not verified

- Anything with a real pad or in a running web build, including the first-press and focus behaviour marked **[inferred]**.
- Which common pads each browser reports as `standard`, and whether X and Y are still swapped in Firefox.
- Whether the host chosen for the playtest allows `gamepad` in its iframe.
