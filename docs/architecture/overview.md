# Architecture overview

How the game's scripts group into systems, which way they depend on each other, and who owns which state. Each script's role is in its header comment, the cross-cutting gotchas in the root [`README.md`](../../README.md), and the rules each system implements in [`docs/gameplay/`](../gameplay/); this page is the map between them. Terms are defined in [`GLOSSARY.md`](../../GLOSSARY.md), and their relationships in [`domain-model.md`](domain-model.md).

## Shape

One Godot 4.7 project, GDScript only, one scene (`main.tscn`). Every script sits at the repo root; tests in `tests/`, the capture tool in `tools/`. Each script either is attached to a node in `main.tscn`, is a node another script builds at runtime, or is a plain data class (`RefCounted`) with no node.

## Scene tree

`main.tscn`; names in parentheses are nodes a script adds at runtime.

```
Main (Node2D)                  world.gd; draws the surface gradient behind everything
├── (MeshInstance2D) ×2        world.gd adds the deep-space and night star layers at runtime
├── (Moons)                    moons.gd; world.gd adds it at runtime and builds the current location's Moons in it (an AnchoredParallax holding a Polygon2D each)
├── (Clouds)                   clouds.gd; world.gd adds it at runtime and builds the current location's clouds in it (one AnchoredParallax of Polygon2Ds per depth; its wisps go in its near node, added after the Foreground)
├── (Backdrop)                 backdrop.gd; world.gd adds it at runtime and builds the current location's ridges in it (an AnchoredParallax holding a Polygon2D each)
├── (Activity)                 activity.gd; world.gd adds it at runtime and builds the current location's warning lights and slow movers in it (one AnchoredParallax per Backdrop depth)
├── (Vehicles)                 vehicles.gd; world.gd adds it at runtime and builds the current location's flying vehicles in it (one AnchoredParallax per depth of hulls, each with its light and trail)
├── Ground (StaticBody2D)      flat floor, wider than the world; world.gd moves it to the current location's height
│   ├── Polygon2D              visual; scenery, dimmed at night
│   ├── CollisionShape2D
│   └── Pad (Polygon2D)        visual only; world.gd sets its shape and puts it at the current location's pad centre
│       └── (Beacon)           beacon.gd; world.gd adds it at runtime: the pad's edge lights and their glows
├── PlanetClock (Node)         planet_clock.gd; the local time, the current location and the drift count; pauses with the tree
├── Terrain (StaticBody2D)     empty; world.gd builds the current location's terrain (scenery) here, afresh on each location change
├── (CityLights)               city_lights.gd; world.gd adds it at runtime, just after Terrain: the window mesh, neon signs and warning lights
├── Mountains (StaticBody2D)   empty; world.gd adds both mountains' colliders and, per location, their visuals (scenery) at runtime
├── Station (StaticBody2D)     station.gd; adds its wall polygons at runtime
├── Lander (CharacterBody2D)   lander.gd; flies the ship in service, which the Hangar hands it (fly()) and docks (start_docked())
│   ├── Body (Polygon2D)       ship type's hull, set at runtime by fly()
│   ├── Flame (Polygon2D)      ship type's flame, shown while thrusting
│   ├── LeftJetFlame, RightJetFlame, NoseJetFlame (Polygon2D)
│   │                          the SIDE THRUSTERS' and REVERSE THRUST's flames, shaped from the hull by fly()
│   ├── CollisionPolygon2D     same hull as Body
│   └── Camera (Camera2D)      camera.gd
├── Parachute (Node2D)        parachute.gd; at the origin, drawn in world coordinates after the ship and before the Foreground; the canopy and line once it's out, stepped by the Lander (ADR 0010)
├── Hangar (Node)              hangar.gd; process mode Always (its fuel pump runs behind the Office); the owned ships in their berths and the ship in service; its _ready() puts SPARROW 1 in service
├── UI (CanvasLayer)
│   ├── Message (Label)        shows Docked!/Landed!/Crashed!/Stranded!, hidden in flight
│   └── Hud (Control)          hud.gd; full-rect, draws itself on the right edge, the clock top right, the O hint bottom left, the News line along the bottom
├── Economy (Node)             economy.gd; process mode Always, so it keeps running while the Office pauses the tree
├── Market (Node)              market.gd; default (pausable) process mode: market time stops while the Office or the Title screen pauses the tree
├── Office (CanvasLayer)       office.gd; layer 10, process mode Always; pauses the tree while showing (not as a pad's Workshop)
│   └── Terminal (Control)     full-rect; office.gd draws the Terminal and popups on it
├── Tester (CanvasLayer)       tester.gd; layer 20 (above the Office), process mode Always; Tester mode and the Tester panel
│   └── Panel (Control)        full-rect, ignores the mouse; tester.gd draws the Tester panel on it while it's open
├── CareerSave (Node)          career_save.gd; process mode Always; restores the saved Career in _ready() and writes career.json on every Career change
├── TitleCamera (Camera2D)     process mode Always; the Title screen's view of the Location's pad, current only while it shows
├── TitleScreen (CanvasLayer)  title_screen.gd; layer 15, process mode Always; every start opens on it; pauses the tree while showing
│   └── Screen (Control)       full-rect, ignores the mouse; title_screen.gd draws the Title screen on it
└── (Foreground)               foreground.gd; world.gd adds it at runtime, last, so it's drawn over the ship; an AnchoredParallax holding a Polygon2D per silhouette
```

## Systems

| System | Scripts | Owns |
|---|---|---|
| **Flight** | `lander.gd`, `camera.gd`, `station.gd`, `ship_type.gd`, `upgrade.gd` | The ship's state (Flying, Landed, Docked, Crashed, Stranded), position, mass and Load (the Contract load the Economy sets, plus what the ship in service carries itself), burning the fuel in tank of the ship in service (and refuelling it for free on the pad), and wearing its Condition on hits and Hard landings; the station maze and parking spot; the ship type table and the upgrade table. |
| **Hangar** | `hangar.gd`, `owned_ship.gd` | The owned ships (four berths), the ship in service, the per-type name counters (run state, ADR 0003) and the station's fuel pump. `OwnedShip` is data: its Ship type, name, fuel in tank, Condition, fitted upgrades and each fitted tier's wear (time flown and wrecks), its effective numbers (type + upgrades), its Goods (Crates per Commodity, each Delicate or Fragile one with its Crate condition, changed only through `Hangar.load_goods()`, `transfer_goods()`, `wear_goods()`, `confiscate_goods()` and `wreck()`; their mass is `carried_mass()`, its own part of the Load, and they leave a Room, `room_for()`), fuel cap, fuel price, value, removal refunds and sale price. The Hangar also owns Handling (`handling_left`, the seconds a deal in Goods or a Transfer still holds the ship in service, pushed to `Lander.handling_time_left` like the pump's time), wears the ship in service's upgrades each frame it's Flying (not on a Test flight), and holds a Test flight's snapshot (`test_flight`). |
| **Surface** | `world.gd`, `location.gd`, `mountain_look.gd` | Building the current location: ground, pad, terrain, the Mountains' look, and hosting the decor. The location table (pure data). |
| **Planet clock and sky** | `planet_clock.gd`, `sky_look.gd` | Local time, the current location and the drift count (`PlanetClock`); time → sky look, a pure step (`SkyLook`). |
| **Decor** | `backdrop.gd`, `skyline.gd`, `moons.gd`, `clouds.gd`, `foreground.gd`, `beacon.gd`, `city_lights.gd`, `activity.gd`, `vehicles.gd`, `anchored_parallax.gd`, `decor_kit.gd` | Collider-free scenery, built per location and tinted by the sky. |
| **Economy** | `economy.gd`, `transport_offer.gd`, `transaction.gd` | Balance, transactions, offer pool, Contracts, the delivery phase and the Debt clock (seconds in debt, the last stage shown, seconds since; it counts only while the tree isn't paused, and `due_stage()` says what the next arrival shows). `TransportOffer` is pure data plus the offer generator; `Transaction` is one balance change and how it reads. |
| **Market** | `market.gd`, `commodity.gd`, `event_pool.gd` | Every Place's Market: per Place and Commodity pair, the Wander and the Saturation, both moving in world time (`world_time`, seconds while the tree runs: a Wander step every 30 s within the Volatility band, Saturation fading with a 6-minute half-life; a seedable `rng`; neither emits `changed`), the price formula (Middle price, ask and pay), deals priced Crate by Crate (`quote()`, a `Market.Quote`; `trade()` makes a deal's Saturation stick and emits `changed`), and each Place's last-seen prices: recorded with a world-time stamp every frame the ship in service is Docked or Landed there (it reads the Lander's state and the PlanetClock's location) and after each deal, live while there (`seen_ask()`, `seen_pay()`, `price_age_hours()`), and the Market events under way (`events`, each a `Market.Event`: its Event pool entry, start and rolled hold; each Effect's factor rises, holds and fades in world time and multiplies into the Middle price; an event ends on its own in `advance()`), the pending Follow-ups (`pending`: rolled once due in `advance()`, apart from the timer, firing through `fire()`, skipped on a pair an unrelated event moves, taking over a pair the parent still moves from its current factor), with the draw (`fire_next()`: weighted, skipping busy pairs and `last_drawn`) and the event timer that calls it (`next_draw`, a world time: 3–5 min into a New career, then 6–12 min after each drawn event ends), `fire_named()` (tests) and `add_event()` (the CareerSave's restore); firing emits `changed`. Each firing also adds a News item (`news_list`, the last 8, newest first: headline, direction line from `direction_line()`, world-time stamp), sets `news_unseen` and emits `news`; a Market screen showing clears it (`read_news()`, from the Office). `world_time` is not a second planet clock ([ADR 0002](../adr/0002-one-planet-clock.md)): it counts real seconds of play only to pace price moves and stamp what was seen, and never sets the local time, the sky or a deadline. `Commodity` is the Commodity table, pure data: Base price, Value tier, Volatility, Fragility and each Place's role. `EventPool` is the Event pool, pure data: each entry's headline, Effects, weight and Follow-up. |
| **Office** | `office.gd`, `terminal_palette.gd`, `shipyard_screen.gd`, `hangar_screen.gd`, `upgrades_screen.gd`, `fuel_screen.gd`, `transfer_screen.gd`, `transport_offers_screen.gd`, `market_screen.gd`, `bank_account_screen.gd`, `red_overlay.gd`, `debt_notice.gd`, `bankrupt_screen.gd`, `expandable_list.gd`, `version.gd` | The Terminal UI: screens, popups, input while paused, and the TRADE screen's tabs (MARKET, drawn by `MarketScreen`, and OFFERS, the Transport offers screen). Screens are `RefCounted` helpers the Office creates and draws on its one `Terminal` control. The same Office is every pad's **Workshop**: its `place` (the Landed pad's `Location`, null at the station) picks the `TerminalPalette` (green or orange), the header, the Ship page's actions (only FUEL, REPAIR and MARKET, no UPGRADES), the prices (the pad's place markup) and the Market's Place (its MARKET is the same `MarketScreen`, without the TRADE tabs); there's no second Terminal. The game's one end screen, BANKRUPT (`BankruptScreen`), is also drawn on it: after the BANKRUPTCY Debt notice it covers the Terminal and takes every key until TITLE SCREEN opens the Title screen. It and the Debt notice (`DebtNotice`) are both a `RedOverlay`: red over either palette, one button, every key taken. |
| **HUD** | `hud.gd` | Fuel bar, mass, clock line, deadline and payout float, the Tester tag, the Test flight label, the News line. Read-only. |
| **Career save and Title screen** | `career_save.gd`, `title_screen.gd` | The save file `career.json` and its folder (`CareerSave`, the only reader and writer of `user://`; [ADR 0011](../adr/0011-career-saved-as-one-versioned-json-file.md)): it builds the save from the Economy, the Hangar (Goods included), the Market and the planet clock and restores them when the scene is ready, never deciding gameplay; on Bankruptcy (`Economy.bankrupt`, decided by the Economy) it deletes the save at once and writes nothing more for that Career. The Title screen (`TitleScreen`): CONTINUE, NEW CAREER and its confirmation, and starting a New career (a fresh main scene that keeps the save folder). |
| **Tester** | `tester.gd` | Tester mode (on or off, for the page session only), the Tester panel and its Tester options (each switch's ON/OFF). It changes the game only through the owners' public operations: `Hangar.top_up()` and `repair()`, `Lander.immune`, `return_to_station()` and `reset_to_pad()`, `Economy.make_tester_adjustment()`, `Market.fire_next()` (NEXT MARKET EVENT). |

## Dependencies

Nodes find each other by fixed `NodePath`s (`$"../Lander"`); there is no autoload or service locator. Arrows mean "holds a reference to and calls":

```
Office ──► Lander, Hangar, Economy, PlanetClock, Market
Hangar ──► Lander
Economy ─► Lander, Hangar, PlanetClock, Market  (Market read only: Confiscation prices Goods with its pay(), never trades)
Market ──► Lander, PlanetClock  (read only: where the ship is Docked or Landed, for last-seen prices)
Hud ─────► Lander, Economy, PlanetClock, Office, Tester, Hangar, Market  (read only)
Office ──► Tester  (read only: the header's tag), TitleScreen (the house icon opens it)
CareerSave ► Economy, Hangar, Market, PlanetClock, Lander, Office  (reads them; restores them once, when the scene is ready; an Abandoned flight is settled by Economy.cancel_mission(true) and shown by Office.flight_abandoned)
TitleScreen ► Office, CareerSave, Economy, Hangar, Tester, Lander, PlanetClock, UI
Tester ──► Lander, Hangar, Economy, Office, Market
World ───► PlanetClock, Lander, every decor script
Lander ──► World (current pad, World constants), Station, Ground
Camera ──► Lander (its parent), World and Station constants
```

- **Data tables sit at the bottom.** `Location`, `ShipType`, `Upgrade`, `Commodity`, `OwnedShip`, `TransportOffer`, `Transaction`, `SkyLook`, `MountainLook` and `Skyline` hold no node references. `Location` does name the decor scripts' inner data types (`Backdrop.Ridge`, `Clouds.Cloud`, …), so the location table depends on the decor scripts' data shapes, not their nodes.
- **`World` has no per-location code.** Everything location-specific is data in `location.gd`; the World builds whatever the current `Location` lists.
- **The Lander flies an `OwnedShip`, never a bare `ShipType`.** It reads the ship in service's effective numbers (`ship.thrust()`, `ship.tank()`…), and its `ship_type`, `dry_mass` and `fuel` read through to that ship. It doesn't know the Hangar: the Hangar hands it the ship with `fly()`, docks it with `start_docked()` and, after fitting or removing paint, repaints it with `repaint()`.
- **The Lander doesn't know the Economy, the Hangar or the Office.** They drive it through its public methods (`hold()`, `release()`, `start_docked()`, `start_loading()`, `finish_loading()`, `show_status()`, `lift_off_blocked`, `pump_time_left`) and hear from it only through signals.
- **`PlanetClock` and `SkyLook` know nothing of what reads them** (no sky, HUD or contracts in the clock; no clock or World in `SkyLook`).
- One reach upward: `economy.gd` and `office.gd` `preload("res://hud.gd")` for its `format_kg()` formatter.

## Signals

| Signal | Emitted when | Handled by |
|---|---|---|
| `PlanetClock.location_changed` | `move_to()`: a mission starts, or drift moves on | `World.show_location()` rebuilds the surface |
| `Lander.landed_on_pad` | Landed on the current pad (real landing or the Tester panel's Back to pad) | `Economy.start_unloading()` (ignored unless delivering), then `Office.arrive_on_pad()` (notes a due Debt clock stage, then `ask_to_enter_workshop()`: holds the ship, asks "ENTER THE WORKSHOP?", or "FINISH TEST FLIGHT?" during a Test flight; with a stage due either answer opens the Workshop on its Debt notice) |
| `Lander.docked_at_station` | Docked and finished easing upright | `Office.ask_to_enter()` ("FINISH TEST FLIGHT?" instead during a Test flight; with a Debt clock stage due either answer opens the Office on its Debt notice) |
| `Lander.crashed` | Entered Crashed | `Hangar.wreck()` (the ship in service becomes a Wreck, which wears its fitted upgrades, and loses every Crate aboard: `Lander.show_crates_lost()` names them in the Crashed message), then `Economy.settle_crash()` (Failed contracts, recovery fee) |
| `Lander.stranded` | Entered Stranded | `Economy.settle_crash()` (Failed contracts, recovery fee); no Wreck |
| `Lander.damaged` | A hit or a Hard landing took Condition without crashing | `Hangar.wear_goods()` (the ship in service's Delicate and Fragile Crates wear down; `Lander.show_crates_lost()` shows `3 CRATES LOST`), then `show_loss()` in `hud.gd` (the `−6%` flash), then `Tester.repair_after_loss()` (Auto-repair) |
| `Lander.parachute_used` | SPACE opened the ship in service's packed parachute (opened or torn) | `Hangar` (the ship in service's parachute is used until a Parachute repack) |
| `Tester.changed` | Tester mode, a switch or the panel changed | The HUD and the Office's Terminal redraw their tag |
| `Lander.recovery_requested` | R while Crashed or Stranded | `Office.recover()`: `Hangar.recover()` docks the ship, the Office opens, on the Debt notice when a Debt clock stage is due |
| `Economy.changed`, `Hangar.changed`, `Market.changed` | A Career change: a Transaction, accepting or removing a Contract, the start of loading; a purchase, sale, Ship swap, fitting, removal, repair, repack or Goods loaded or taken off; a deal's Saturation; a Market event fired; News read | `CareerSave.request()`: one write at the end of the frame (none during a Test flight) |
| `Lander.undocked` | Lifted off out of the parking spot | `CareerSave.start_flight()`: sets the flight-under-way marker (not during a Test flight) and requests a write; `landed_on_pad`, `docked_at_station`, `crashed` and `stranded` go to `CareerSave.end_flight()`, after their other handlers: it clears the marker and requests a write |
| `Market.news` | A Market event fired: a new News item | `show_news()` in `hud.gd` (the News line along the bottom for 6 s) |
| `Economy.paid_out` | Unloading finished and Contracts were settled | `show_payout()` in `hud.gd`, and `show_payout()` in `office.gd` (only while a Workshop shows) |
| `Economy.bankrupt` | `fire_debt_stage(BANKRUPTCY)`: the Career is over ([ADR 0012](../adr/0012-bankruptcy-ends-the-career.md)) | `CareerSave.end_career()`: deletes the save at once, before the BANKRUPTCY notice shows, and writes nothing more (`ended`) |
| `Economy.offer_expired` | An offer timed out | `TransportOffersScreen.on_offer_expired()` |

## Who may change what

| State | Owner | Changed only through |
|---|---|---|
| Current location | `PlanetClock.location` | `move_to()` (via `start_mission()` or drift). The World follows the signal; never set it elsewhere. |
| Local time | `PlanetClock.minutes` | Its own tick, and `start_mission()` re-rolling it within a start period. See [ADR 0002](../adr/0002-one-planet-clock.md). |
| Ship state | `Lander.state` | `Lander.enter()`. Held, loading, lift-off-blocked, the pump's time left, the Handling time left, immune and indestructible are flags beside the state, set by the Office, the Economy, the Hangar or the Tester. |
| Delivery phase | `Economy.phase` | One function per transition, each checking the phase it leaves (see [domain-model.md](domain-model.md#mission-and-delivery-phase)). |
| Money, offers, Contracts | `Economy` | `accept()`, `remove_contract()`, `finish_unloading()`, `cancel_mission()`, `settle_crash()`, `pay_for_ship()`, `get_paid_for_ship()`, `pay_for_upgrade()`, `get_refund_for_upgrade()` (then `take_off_upgrade()`: the fuel above the smaller cap sold back and the Hangar's `remove()`, as Confiscation also does), `get_refund_for_replaced()`, `pay_for_repair()`, `pay_for_fuel()`, `pay_for_goods()`, `handle_crates()` (the fuel a deal or Transfer pushes past the cap sold back, and Handling started), `make_tester_adjustment()` (also at `start_loading()`, selling back fuel above the cap); each balance change records exactly one Transaction per ship or Contract. The Debt clock: ticked by the Economy itself, reset by `record()` at €0 or above, a stage marked shown by `fire_debt_stage()` (from the Office's arrival handlers: docking, landing on a pad, `recover()`), which for Confiscation runs `confiscate()` through the Hangar's `berthed()`, `confiscate_goods()`, `remove()` and `sell()`, pricing Goods with the Market's `pay()` without trading (one Transaction per lot) and for Bankruptcy emits `bankrupt`, and set by `set_debt_time()` for tests. |
| Market prices: each Place and Commodity pair's Wander and Saturation, each Place's last-seen prices and their stamp, the world time, the Market events under way, the pending Follow-ups, the last entry drawn, the event timer's next draw, the News and whether any is unseen | `Market` | its own `_physics_process()` (Wander steps, Saturation fading, events ending, Follow-ups rolling and firing, and the event timer's draws at `next_draw`, while the tree runs; recording the board of the Place the ship is at), `fire_next()` (the draw; the Tester panel's NEXT MARKET EVENT), `fire_named()` (tests), `schedule_first_draw()` (a New career, and an older save on load), `read_news()` (the Office, while a Market screen shows), `trade()` after a deal (the Saturation, and the board seen), `see_all()` (a New career, and an older save on load), and `set_wander()` / `set_saturation()` / `set_seen()` for tests' setup and the CareerSave's restore. The Office reads prices (`ask()`, `pay()`, `role()`, `quote()`) and, on a deal, calls `Economy.pay_for_goods()`, `Hangar.load_goods()`, `Economy.handle_crates()` (the fuel sold back and Handling, also after a Transfer) and `Market.trade()` in that order. |
| Owned ships, the ship in service, name counters | `Hangar` | Its named operations: `buy()`, `sell()`, `put_in_service()` (the Ship swap), `start_test_flight()` and `end_test_flight()` (a Test flight: the tested ship in service only for the test, its fuel, Condition and parachute pack and the ship in service put back at the end), `add_ship()`, `wreck()` (on a crash), `recover()`, `repair()`, `fit()` (an upgrade already paid for, any it replaces already refunded) and `remove()` (an upgrade already refunded, its line stepping back a tier), each repainting the Lander for the ship in service, `fuel_above_cap_without()` (what removing an upgrade sells back), `refuel()` (fuel already paid for: at once into a berth, pumped into the ship in service), `top_up()` (Tester mode's free Auto-refuel), `load_goods()` (Crates of Goods already paid for, aboard or off, the worst first), `transfer_goods()` (a Transfer: Crates between two owned ships, each keeping its Crate condition), `confiscate_goods()` (Confiscation's Crates, the best first, already paid for by the Economy), `handle()` and `finish_handling()` (Handling: holding the ship in service while Crates move), `wear_goods()` (on a hit or Hard landing: Crate condition; nothing else changes Goods but `transfer_goods()`, `confiscate_goods()` and `wreck()`: no Contract settlement, Unloading, cancelling or Recovery touches them). The Office's Shipyard, Hangar, upgrades and fuel screens call them (and the Economy's for the money) and never edit an `OwnedShip`. The Workshop calls the same operations for the Landed ship, passing its place to the Economy. The exceptions: the Lander burns the fuel in tank of the ship in service (it never adds any), and wears its Condition on hits and Hard landings; the Hangar itself wears the ship in service's upgrades while it's Flying. |
| The save file `career.json` | `CareerSave` | `request()` / `write()` (temporary file, then renamed), `delete()` (a New career), `end_career()` (Bankruptcy: deletes it, then no more writes). It restores the owners above once, when the scene is ready: the owned ships (their Goods included) through `Hangar.restore()`, each Market pair through `set_wander()` / `set_saturation()`, its `world_time`, `last_drawn`, `next_draw` and `news_unseen` directly (`schedule_first_draw()` for a save without `next_draw`), the events under way through `add_event()`, the pending Follow-ups through `add_follow_up()`, the News through `add_news()` and each Place's last-seen prices through `set_seen()` (`see_all()` first, for a save without them), the Economy's balance, Transactions, offers, Contracts, delivery fields and Debt clock directly, then `Economy.resume()` for the phase, and the clock's local time and drift directly with its location through `move_to()`; with the flight-under-way marker set it settles the Abandoned flight (the ship's fuel and Condition at undocking, `Economy.cancel_mission(true)`, `Office.flight_abandoned`). A corrupt save is renamed `career.bad.json`; a newer version's is left alone and never written. That's the only time Career state is set from outside its owners' operations. |
| Sky | none (derived) | The World pulls `SkyLook.at(minutes)` once per in-game minute and pushes it to every decor script's `show_sky()`. |

## Frame and pause model

- **Gameplay ticks in `_physics_process`** (Lander, PlanetClock, Economy, World's sky check and drift feed), so `--fixed-fps 60` tests are deterministic. Decor movement (clouds, vehicles, Activity) and the Office's animations use `_process`.
- **The Office pauses the whole tree** while showing. The Economy runs with process mode Always (offer timers keep running), and so does the Hangar (fuel keeps pumping); the planet clock and the Market stay pausable (time stops, and with it the market's). See [ADR 0003](../adr/0003-run-state-in-scene-nodes.md).
- **A pad's Workshop doesn't pause anything:** the planet clock, the Economy (offers, unloading) and the pump run on. Instead the Office holds the Lander (`hold()`) from the "ENTER THE WORKSHOP?" question until No or leaving, and marks every input event handled while the Workshop shows, so no key (R) reaches the flight behind it. It drops the question if the ship stops being Landed.
- **The Tester panel stops everything** while it's open: it pauses the tree (remembering whether the Office had), and also disables the Economy and the Hangar, the two nodes that run while paused, so the delivery clock, offer expiry, loading, unloading and the pump stop too; closing it puts their process modes and the pause back as they were. It takes every key in `_input`, before the Office's and the Lander's `_unhandled_input`, so nothing behind it reacts. Teleports done meanwhile take effect at once, but what follows them (the docking tween's "ENTER THE OFFICE?", the flight) waits for it to close. The Office's Workshop question drops itself without unpausing (`drop_question()`), so a teleport from it can't unpause the panel's stop.
- **The Title screen pauses the tree** and, like the Tester panel, disables the Economy, the Hangar and the Tester while it shows, so no time passes and no key reaches anything behind it (it takes every key in `_input`). It makes `TitleCamera` current and hides `UI`; leaving it gives the view back to the Lander's camera.
- **Only a New career reloads the scene;** a crash never does, and a page load continues the saved Career. Recovery resets only the ship's place and the view in place; see [ADR 0008](../adr/0008-career-replaces-the-run.md) (and ADR 0003 for why Career state lives in scene nodes).
- **Ready order matters:** `Station` must stay above `Lander`, `Hangar` below `Lander` and above `UI`, `Economy` and `Office`, `Tester` below `Lander` (Auto-refuel tops up after the Lander burns), `CareerSave` below the Career's owners (it restores them in its `_ready()`, before the World, the parent, is ready) and `TitleScreen` below `CareerSave`, in `main.tscn` (see the README's Gotchas).

## Building a location

`PlanetClock.move_to()` → `location_changed` → `World.show_location(to)`:

1. Moves and resizes the `Ground` body (the only landable collider) and the pad on it.
2. Builds each decor script afresh from the location's data, anchored on `to.pad_top()`, then applies the current sky.
3. Dresses the Mountains in `to.mountains` (their colliders never change) and rebuilds `Terrain` (colliders and visuals) from `to.terrain`.

Adding a location means adding data to `location.gd` and listing it in `Location.ALL` (which is also the drift order); its Foreground must keep the Approach corridor rules in [`docs/gameplay/world-and-scenery.md`](../gameplay/world-and-scenery.md) (Foreground).

## Rendering rules

- **Solid vs decor** is a hard boundary: only `Ground`, `Mountains` and `Terrain` collide, and solids keep their own material colours. See [ADR 0005](../adr/0005-solid-terrain-vs-decor.md).
- **Parallax decor lives in an `AnchoredParallax` anchored on the pad's top**, never moved by hand from the camera. See ADR 0005.
- **Decor is built once per location, then only tinted or moved** until the location changes. See [ADR 0006](../adr/0006-decor-tinted-never-rebuilt.md).
- **`World.shown_decor()` and `World.shown_stars()`** list what's drawn, for tests; each decor script contributes through `listed_decor()`. See [ADR 0004](../adr/0004-one-test-seam-the-main-scene.md).

## Conventions without a recorded reason

These are consistent in the code but no issue or ADR says why. Treat them as the current pattern, and record a reason (or a change) in an ADR if you touch them:

- Game content (ship types, locations, Commodities, decor layouts) is GDScript data in `static var` tables (`ShipType.ALL`, `Upgrade.ALL`, `Location.ALL`, `Commodity.ALL`), not Godot resource files.
- The Terminal is drawn by hand on one `Control` (`_draw` calls), not built from Godot UI controls.
