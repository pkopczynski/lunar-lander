# The parachute's canopy is its own body on a line, in the Lander's own physics

Once the LANDING PARACHUTE is out, its canopy is a light body of its own (`parachute.gd`, the `Parachute` node, drawn after the ship and before the Foreground) with drag against still air, joined to an anchor on the top of the hull by one shroud line of fixed length that is taut or slack. Drag acts on the canopy, never on the ship. A taut line stops the canopy moving further from the anchor with one impulse shared between the canopy and the ship by their masses, applied to the ship at the anchor through its centre of mass (`Lander.apply_impulse_at()`), so the ship hangs and swings under it like a pendulum and a hanging ship never spins freely. A slack line does nothing. The canopy meets the hull and every solid the hull can hit (never decor, ADR 0005), and is torn by a hard hit and draped by a gentle one.

**Status:** accepted. Decided in the grilling on [#119](https://github.com/pkopczynski/lunar-lander/issues/119) (The landing parachute and its repack), which replaced its first model: drag on the ship's own velocity, with the canopy only drawn.

## Why

The player should see and feel the parachute: the ship swinging under it, the canopy leaning and lagging behind the ship's motion, and the canopy draping over the hull or tearing when the ship flies into it. Drag on the ship's velocity can't give any of that. Godot joints or a `RigidBody2D` canopy would need the ship to be a rigid body too, but the Lander is a `CharacterBody2D` that solves its own contacts and flies kinematically (ADR 0009). So the canopy and the line join that same hand-written physics.

## Consequences

- The Lander steps the canopy every Flying frame after gravity and thrust, before its own move, and releases it on every state change. While the canopy is out, Left/Right turn the ship by torque (`Lander.PARACHUTE_TURN` of the ground's), and the air and the line damp its spin (`Parachute.SWING_DAMPING`).
- The steady fall is a tuning target, not a formula on the ship: the canopy's drag is sized from its own weight so a ship at the reference mass still settles at 70 px/s (about 87 px/s with 5 t aboard).
- The canopy is the only other body in the game's flight physics. It has its own contact rules (its dome is its shape for hits; a hit only when it newly meets the hull or a solid; solids push it back out every step, so it slides along them; a draped canopy never holds the ship) and its own tuning (`Parachute.MASS_SHARE`, `WEIGHT_SHARE`, `LINE_LENGTH`, `TEAR_SPEED`, `REFILL_SPEED`).
- Wind ([#171](https://github.com/pkopczynski/lunar-lander/issues/171)) would be the air's own velocity in the canopy's drag.
