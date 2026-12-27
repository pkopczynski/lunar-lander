# Domain model

How the game's concepts relate, how they change over time, and which rules always hold. Each term's definition lives in [`GLOSSARY.md`](../../GLOSSARY.md) and isn't repeated here; the rules live in [`docs/gameplay/`](../gameplay/) and the numbers in the scripts' constants.

## Relationships

```
Career (a New career → saved on every change, continued from the Title screen, through crashes and Recovery)
├── Bank account ──< Transaction          one per change of the balance, newest first
├── Transport offer pool ──< Transport offer
│                               │ accept            ▲ remove (before loading)
│                               ▼                   │
├── Contracts ──────────────< Contract ─────────────┘
│       all share one Destination
├── Hangar ──< Owned ship ──► Ship type        name counted per type, never reused
│                  ├──< Fitted upgrade ──► Upgrade   one per line, until removed; each tier's wear
│                  ├── parachute packed or used (meaningful only with one fitted)
│                  └──< Goods: Crates per Commodity (with Crate condition), until sold or a crash
│     └── in service ──► Ship (Lander): one Ship state, Load; flies the
│                        owned ship's effective numbers and its fuel in tank
├── Market: per Place (station + 3 pads) × Commodity, Wander and Saturation; per Place, its last-seen prices and stamp; world time; the Market events under way and their pending Follow-ups; the last entry drawn (`last_drawn`) and the event timer's next draw (`next_draw`); the last 8 News items and whether any is unseen
└── Planet clock: Local time + current Location + drift count

Mission = Destination + Start period + 0..n Contracts (0 = Free flight)
Location table: Valley → Mine → Metropolis (also the drift order)
  each Location: pad, ground, terrain, Mountains' look, decor, Location profile
```

- **Transport offer and Contract are the same object** (`TransportOffer`); accepting moves it from `Economy.offers` to `Economy.contracts`. Settling it makes a `Transaction`, which is also what a ship purchase or sale, an upgrade or its removal refund, a repair, a Parachute repack, fuel or a deal in Goods makes.
- **Current location and Destination are different things.** The current location is the clock's (`PlanetClock.location`); the destination is the Contracts' (`Economy.destination()`) or, on a free flight, the Office's choice. Drift can separate them mid-delivery.
- **The ship in service is an Owned ship, not a Ship type.** The Lander flies it; its numbers are the owned ship's effective numbers: its Ship type's with every fitted upgrade's factors (Tank, thrust, burn) and dry-mass changes, and the flight-aid jets its fitted SIDE THRUSTERS or REVERSE THRUST give it (`Upgrade.jet_thrust_share`, `jet_burn_share`; the Lander fires them) (`OwnedShip.dry_mass()`, `tank()`, `thrust()`, `burn_rate()`). An Upgrade is read-only data like a Ship type (`Upgrade.ALL`); a fitted upgrade belongs to one owned ship until it's removed or replaced, and each fitted tier carries its own wear (`OwnedShip.wear`). Owned ships live in the Hangar's berths (four); the Shipyard adds one (full tank, not in service), selling takes one away, and a Ship swap puts another owned ship in service, each keeping its own fuel. Only the ship in service is in the world (the parking spot); the others exist only as Hangar state.
- **Goods belong to an owned ship**, not to the Career: Crates per Commodity on the `OwnedShip`, changed only by `Hangar.load_goods()` after a deal at the Market (paid through the Economy), by `Hangar.transfer_goods()` (a Transfer between two owned ships, each Crate keeping its Crate condition), by `Hangar.wear_goods()` (Crate condition, on a hit or Hard landing), by Confiscation (`Hangar.confiscate_goods()`, the best first, paid through the Economy) and by a crash (`Hangar.wreck()` loses them all). They're part of that ship's Load and stay aboard through every Contract's end (Unloading, cancelling, Recovery, a Ship swap); the Market deals only with the ship in service.
- **A crash doesn't end the Career.** It makes the ship in service a Wreck (Condition 0%) and is settled at once; R is Recovery, in place, with no scene reload ([ADR 0008](../adr/0008-career-replaces-the-run.md)).
- **The Career is saved, never decided, by the `CareerSave`.** It reads the Career's owners (Economy, Hangar, planet clock) into `career.json` on every Career change and restores them when the scene is ready; the ship in service always comes back Docked at the station ([ADR 0011](../adr/0011-career-saved-as-one-versioned-json-file.md)). A save closed mid-flight is an Abandoned flight: the `CareerSave` restores the ship as it undocked and hands the Contracts to `Economy.cancel_mission(true)`, which settles them, once (see "Flight under way" below). A corrupt save is set aside as `career.bad.json`; a newer version's is never written over or deleted.
- **A Mission has no single object in code.** It's the Office's `start_mission()` (destination and start period applied to the clock), the Economy's phase, and the Lander's Load together.

## Where each concept lives

| Concept | Code |
|---|---|
| Ship type, Sparrow / Mule / Halo | `ShipType`, `ShipType.ALL` |
| Owned ship, Hangar, in service | `OwnedShip`, `Hangar.ships`, `Hangar.in_service` |
| Ship states | `Lander.State`, changed by `Lander.enter()` |
| Location, Valley / Mine / Metropolis, Location profile | `Location`, `Location.ALL`, `Location.Profile` |
| Local time, Start period, drift | `PlanetClock.minutes`, `PlanetClock.StartPeriod`, `PlanetClock.drift` |
| Transport offer, Contract | `TransportOffer` |
| Transaction | `Transaction` (a settled, cancelled or Failed contract, a ship purchase or sale, an upgrade or its removal refund, a recovery fee, a repair, a Parachute repack, fuel, a Tester adjustment) |
| Ship price, value, sale price | `ShipType.price`, `OwnedShip.value()`, `OwnedShip.sale_price()` |
| Upgrade, fitted upgrade, removal refund | `Upgrade`, `Upgrade.ALL`; `OwnedShip.upgrades`, `wear`, `removal_refund()` |
| Parachute packed or used, Parachute repack | `OwnedShip.parachute_packed`, `has_parachute()`, `repack_price()`; `Hangar.repack()`; `Lander.parachute_open` |
| Deployment, draped, torn (the canopy in flight) | `Parachute.state` (`DEPLOYING`, `OPEN`, `DRAPED_ON_HULL`, `DRAPED_ON_SOLID`), `Parachute.release()` |
| Wreck, recovery fee, repair cost | `OwnedShip.is_wreck()`, `recovery_fee()`, `repair_cost(place)` |
| Workshop, place markup | `Office` with its `place` (a pad's `Location`) and `TerminalPalette.WORKSHOP`; `Location.markup` |
| Crash settlement, Recovery, Repair | `Economy.settle_crash()`, `Hangar.wreck()` / `recover()` / `repair()`, `Office.recover()` |
| Bank account, offer pool, Contracts, delivery phase | `Economy` |
| Load | `Lander.load_mass`: the Contract load (`Lander.contract_load`, filled when loading finishes and cleared only by the Economy; `Economy.contract_load_mass()` before that) plus the ship in service's own `OwnedShip.carried_mass()` (its Goods, 100 kg a Crate), which no Contract clears |
| Sky look | `SkyLook` |
| Career save, Title screen, Continue, New career | `CareerSave` (`career.json`, `VERSION`, `migrate()`), `TitleScreen` |
| Abandoned flight | `CareerSave.flight_under_way` (the marker), `abandon_flight()`; `Economy.cancel_mission(true)`; `Office.flight_abandoned` |

## Lifecycles

### Mission and delivery phase

`Economy.Phase`; each transition is one function that returns early unless it's in the phase it leaves.

```
NONE ──start_loading()──► LOADING ──finish_loading()──► DELIVERING ──start_unloading()──► UNLOADING
 ▲                                                         │                                   │
 ├───────────────── cancel_mission() (at the station) ─────┤                                   │
 └───────────────── settle_crash() (a crash) ──────────────┘                                   │
 └────────────────────────────────────── finish_unloading() ───────────────────────────────────┘
```

- A free flight never leaves NONE: the Office releases the ship and nothing is loaded.
- Contracts can be accepted and removed only in NONE. Nothing can be accepted while DELIVERING (`MISSION UNDER WAY`).
- `start_unloading()` fires on the first landing on any current pad while DELIVERING; later landings are ignored.

### Flight under way

The `CareerSave`'s marker, saved with the Career (`flight_under_way`, from save version 2):

```
none ──undocked (not a Test flight)──► under way {fuel, condition at undocking}
 ▲                                          │
 └── landed_on_pad, docked_at_station, ─────┤
     crashed, stranded                      │
 └── restored with it set: Abandoned flight ┘
```

- Restored with it set: the ship in service gets the marker's fuel and Condition back (Docked at the station, as every restore), `Economy.cancel_mission(true)` cancels a DELIVERING mission's Contracts for the cancellation fee, each Transaction `abandoned`, and the Office's main screen shows `FLIGHT ABANDONED — CONTRACTS CANCELLED` until it closes (a free flight: no fee, no line); and the settled Career is saved at once, so it's settled only once.
- Lifting off a pad doesn't set it: only undocking does. While the Office is open the ship is Docked, so leaving it for the Title screen is never an Abandoned flight.

### Debt clock

`Economy.debt_seconds`, `debt_stage` (`Economy.DebtStage`) and `stage_seconds`, saved with the Career (from save version 6):

```
not in debt ──a Transaction leaves the balance below €0──► in debt (counting)
     ▲                                                         │ 5 min in debt
     │                                                         ▼
     │                                              first notice due ──next arrival──► FIRST_NOTICE shown
     │                                                                                       │ 5 min since shown
     │                                                                                       ▼
     │                                              Confiscation due ──next arrival──► CONFISCATION shown
     │                                                                          (lots sold; still in debt: counting on)
     │                                                                                       │ 5 min since shown
     │                                                                                       ▼
     │                                              Bankruptcy due ──next arrival──► BANKRUPTCY shown
     │                                                                          (save deleted; BANKRUPT end screen;
     │                                                                           the Career is over: no way back)
     │                                                                                       
     └──── a Transaction leaves the balance at €0 or above (from any stage before BANKRUPTCY) ┘
```

- The clock counts only while the tree isn't paused (`Economy.tick_debt_clock()`): never while the Office, the Title screen or the Tester panel shows, but in flight and in a Workshop.
- A stage is only ever **due** (`Economy.due_stage()`); nothing happens in flight. It fires on the next arrival (Docked, Landed or Recovery, never a Test flight's), at most one per arrival, and counts as shown when its Debt notice appears (`Economy.fire_debt_stage()`), which starts `stage_seconds`. Confiscation is due 5 min after FIRST_NOTICE was shown, Bankruptcy 5 min after CONFISCATION was shown; nothing follows Bankruptcy.
- **Confiscation** (`Economy.confiscate()`, run by `fire_debt_stage(CONFISCATION)` after the stage is marked shown, so a debt it pays resets the clock as usual) sells the spare assets at `CONFISCATION_SHARE` (50%) of their worth through the Hangar's public operations (`Hangar.berthed()`, `remove()`, `sell()`), one Transaction (`Transaction.Kind.CONFISCATION`) per lot, stopping the moment the balance is at €0 or above. Its groups go in order, each a Callable that takes the next lot or returns null: Goods (`confiscate_crates()`, through `Hangar.confiscate_goods()`: berthed ships' Crates, then the ship in service's, one lot per ship and Commodity, the best Crate first and Crate by Crate, at half the pay price of the Place where the ship is × the Crate condition, never calling `Market.trade()`, so prices and Saturation don't move), upgrades fitted to berthed ships (highest removal refund first; the fuel above a smaller cap is sold back as removing by hand does), then berthed ships (highest sale price first, worked out after their upgrades are gone). An asset worth €0 is skipped, and a berthed ship still holding Goods (only Crates worth €0 can be left) isn't taken.
- **The ship in service and its upgrades are never confiscated**, so the pilot can always fly the debt down.
- **Bankruptcy ends the Career** ([ADR 0012](../adr/0012-bankruptcy-ends-the-career.md)): `fire_debt_stage(BANKRUPTCY)` emits `Economy.bankrupt`, and the `CareerSave` deletes the save at once, before the BANKRUPTCY notice shows, and writes nothing more for this Career (`CareerSave.ended`), so quitting can't undo it. The Economy decides it; the CareerSave only deletes. After UNDERSTOOD the Office's BANKRUPT end screen (`BankruptScreen`) takes every key until TITLE SCREEN opens the Title screen, where CONTINUE is dimmed and NEW CAREER loads a fresh main scene without asking. BANKRUPTCY is never saved, and there is no deadline after it (`Economy.has_debt_deadline()`).
- The reset is in `Economy.record()`, the one way the balance changes.

### Transport offer

Generated (destination drawn first by pool share, the rest from that destination's Location profile) → listed with a time left → **expires**, or is **accepted** as a Contract (its time stops) → **removed** before loading (back to the pool in number order, same number, same time left) or **settled** at unloading, cancellation or a crash while it's aboard (gone for good, one Transaction).

### Owned ship

Bought (full tank, 100%, no upgrades) → in service or in a berth → **upgraded** and **upgrades removed** (any time in a berth; the ship in service only without Contracts; never a Wreck; removing is allowed in debt) → **damaged** by hits and Hard landings while in service (each takes some Condition; the Lander wears it, as it burns the fuel) → **wrecked** by a crash while in service (0%, still in service) → **repaired** (always back to 100%; a Wreck keeps its upgrades) → … → **sold** (never while in service; its upgrades go with it, paid as their removal refunds). A Wreck can't be put in service, and the Office can't be left while the ship in service is one.

### Ship states

Exactly one of Flying, Landed, Docked, Crashed, Stranded, changed only by `Lander.enter()`, which starts each state fresh. These flags sit beside the state and are set from outside:

| Flag | Set by | Effect |
|---|---|---|
| `held` | Office (`hold()` / `release()`) | Frozen: no input. Set while "ENTER THE OFFICE?", "ENTER THE WORKSHOP?" or "FINISH TEST FLIGHT?" asks, while a pad's Workshop shows, and in the Office or a Workshop entered with O (`Office.can_open_by_key()`: Docked and free, or Landed and free). Cleared by `enter()`. |
| `loading` | Economy via `start_loading()` / `finish_loading()` | Docked ship can't turn or undock. Adds no fuel. |
| `pump_time_left` | Hangar's pump (`refuel()`, ticked even behind the Office) | While above 0 the ship can't undock or lift off; the message shows `Pumping fuel… 6s`. Not cleared by `enter()`. |
| `handling_time_left` | Hangar's Handling (`handle()`, ticked even behind the Office; `finish_handling()` on a Ship swap or Test flight) | While above 0 the ship can't undock or lift off; the message shows `Handling goods… 3s`. Not cleared by `enter()`. |
| `lift_off_blocked` | Economy (unloading) | Landed ship can't lift off. Not cleared by `enter()`, so a ship settling back stays grounded. |
| `indestructible` | Hangar (`start_test_flight()` / `end_test_flight()`) | A Test flight: no hit, Hard landing, tip-over or crash counts (as the Tester panel's `immune`), and never Stranded. Not cleared by `enter()`. |

A ship touching the pad's ground stays Flying while it settles: the landing bands are judged when it comes onto the pad (from the air or sliding), and it enters Landed once at rest there inside the bands' tilt (`Lander.rest_on_ground()`), carrying a Hard landing's loss into the Landed title. A ship resting on a solid off the pad stays Flying and can take off again; resting tipped over (90° or more for 2 s) anywhere enters Crashed. Resting there with an empty tank (and not tipped over) enters Stranded. Crashed and Stranded last until R: Recovery puts the ship (a Wreck after a crash) Docked at the station (`Lander.start_docked()`), which starts Docked fresh.

### Market event

`Market.Event`, one per firing (`Market.fire()`: the draw `fire_next()`, a Follow-up's `follow()`, or `fire_named()` in tests), each a News item:

```
fired ──► rise (×1, or the parent's factor it took over, → peak over EVENT_RISE) ──► hold (peak, a rolled EVENT_HOLD_MIN–MAX)
      ──► fade (peak → ×1 over EVENT_FADE) ──► end (removed in Market.advance(); no News)
```

- Each Effect follows that curve on its pairs; events on one pair multiply. An Effect handed over to the event's Follow-up (`Event.handed`) moves nothing from then on.
- A Rumour (no Effects) runs the same time and moves nothing. Everything runs on world time, so it pauses while the Office or the Title screen shows.
- A drawn event's end sets the event timer: `next_draw` is DRAW_GAP_MIN–MAX after it.

### Follow-up

`Market.Pending`, set when an entry with a Follow-up fires:

```
pending (due at the start + its delay) ──due, rolled (Market.roll_follow_ups())──┬─ fails its chance ──► forgotten (no News)
                                                                                  └─ comes up ──► follow() ─┬─► fired (a Market event, with News)
                                                                                                             └─► skipped (no News)
```

- Skipped when one of its Effects would move a pair an unrelated event under way moves. On a pair its parent (the newest event under way of the entry it follows) still moves, the Effect takes over from the parent's factor there instead.
- It fires apart from the event timer: it never moves `next_draw` or `last_drawn`, and it can outlast its parent.

## Invariants

Each rule below holds in the code today; the parenthesis says where it's enforced.

- **One destination per mission.** All Contracts share it; an offer for another destination is a misfit (`TransportOffer.misfit_reason()`, rechecked in `Economy.accept()`).
- **Capacity counts the Contracts.** Seats and maximum capacity are checked against what's left after accepted Contracts; fuel never blocks an offer (`Economy.misfit_reason()`).
- **No ship swap while there are Contracts** (`HangarScreen.action_reason()`). Buying is allowed with Contracts: it doesn't change the ship in service.
- **The floor: the ship in service can't be sold**, so the player always owns at least one ship, and it can always be repaired on credit (`HangarScreen.action_reason()`, asserted in `Hangar.sell()`). The one game over is Bankruptcy (see Debt clock), and even then the ship in service is never taken.
- **A ship holding Goods can't be sold**, so Goods are never lost by accident: they're sold or moved by a Transfer first (`HangarScreen.action_reason()`, asserted in `Hangar.sell()`). A Wreck holds none (a crash loses them) and takes no part in a Transfer.
- **Debt only through Recovery, Repair and fuel (except Tester adjustments):** they may take the balance below €0 (`Economy.settle_crash()`, `pay_for_repair()`, `pay_for_fuel()`). Buying a ship needs the balance to stay ≥ €0 after paying, and a free berth (`ShipyardScreen.reason()`, `Economy.shortfall()`, `Hangar.full()`); so does buying an upgrade (`UpgradesScreen.reason_for()`) or a Parachute repack (`HangarScreen.action_reason()`). Selling and removing an upgrade are allowed in debt.
- **No flight in a Wreck:** a Wreck can't be put in service, and the Office can't be left (Escape, START, START LOADING) while the ship in service is one (`HangarScreen.action_reason()`, `Office.leave_reason()`).
- **Every change of the balance is one Transaction** (`Economy.record()`; Tester adjustments too, `Economy.make_tester_adjustment()`), and names are never reused: each Ship type counts its owned ships' numbers up, past sold ones (`Hangar.last_numbers`).
- **Mass:** total = dry mass + fuel + Load, and fuel ≤ fuel cap = min(Tank, Maximum weight − dry mass − Load) (`Lander.total_mass()`, `OwnedShip.fuel_cap()`). Fuel is kept in kg and shown in litres at 0.8 kg/l (`OwnedShip.KG_PER_LITRE`), so the cap in litres is the same rule. Buying never goes past the cap (`FuelScreen.highest()`, counting fuel still being pumped); START LOADING sells back and pumps out the fuel above the cap for the Load (`Economy.start_loading()`), so it can sit above the new cap only until pumping ends, with the ship held docked meanwhile. The Load joins the mass only when loading finishes.
- **Fuel is never free (except Tester mode's Auto-refuel, `Hangar.top_up()`):** only the Hangar adds fuel, paid first, one Transaction per purchase or sell-back (`FuelScreen.confirm()`, `Economy.pay_for_fuel()`, `Hangar.refuel()`), bought at the station or in a pad's Workshop for the Landed ship. Docking, landing, loading, Recovery and a Ship swap add none. The station and every pad's Workshop buy fuel back, at `OwnedShip.buy_back_price()`; a purchase of Goods that pushes the fuel past the fuel cap sells the excess back the same way (`MarketScreen.confirm()`).
- **Upgrades:** each fits at most once per ship, one tier per line, tiers bought in order; fitting one takes the place of the tier below it and removes everything it REPLACES, paying each replaced line's removal refund (`OwnedShip.fitted_after()`, `has_fitted()`, `line_refund()`, `Hangar.fit()`). Removing one takes off only the top tier of its line, which steps back to the tier below (`OwnedShip.fitted_without()`, `Hangar.remove()`), for its removal refund, and sells back the fuel above the new fuel cap (`Hangar.fuel_above_cap_without()`). Buying and removing are blocked for a Wreck and for the ship in service with Contracts; only buying is blocked by money (`UpgradesScreen.reason_for()`).
- **The parachute's pack is owned-ship state:** whether an owned ship's parachute is packed belongs to the owned ship (`OwnedShip.parachute_packed`), changed only by the Hangar: the Lander only reports an opening (`parachute_used`, opened or torn), the Hangar uses the ship in service's pack, and a Parachute repack (`Hangar.repack()`, paid first through `Economy.pay_for_repack()`) packs it again. Whether the canopy is out, and how (its Deployment, open, draped on the hull or a solid), is flight state: the `Parachute` node's, stepped and released only by the Lander, released by every state change (ADR 0010). A draped canopy never holds the ship. A parachute comes packed when fitted (`OwnedShip.refit()`); packed or used, it is worth the same. A repack is allowed with Contracts, since it changes no mass, but never for a Wreck or in debt (`HangarScreen.action_reason()`). Saved with the Career once the Career is saved (not built yet).
- **Wear is only time flown and wrecks:** each fitted tier counts the seconds the ship spends Flying (not held, not on a Test flight) while in service with it fitted (`Hangar._physics_process()`, `OwnedShip.wear_for()`) and the crashes that wreck the ship with it fitted (`Hangar.wreck()`, `OwnedShip.wear_by_wreck()`); a tier starts unworn when fitted and loses its wear when removed (`OwnedShip.refit()`). Nothing else wears it. Its removal refund = its step price × (75% less 1 point per whole minute flown, never below 25%, less 10 points per wreck, never below 0%) (`OwnedShip.removal_refund()`). The wear is never shown, only the money.
- **Dry-mass floor:** dry mass = the Ship type's dry mass + every fitted upgrade's change, never below 70% of the type's (`OwnedShip.DRY_MASS_FLOOR`).
- **Value** = the Ship type's price + what every fitted upgrade cost (all tiers of its line; a replaced or removed upgrade no longer counts) (`OwnedShip.value()`), unchanged by wear, so repair prices count upgrades at their full price; the recovery fee counts only the type's price.
- **Sale** = 50% of the Ship type's price + every fitted tier's removal refund − the repair cost, never below €0 (`OwnedShip.sale_price()`), so it drifts down with wear.
- **Prices are base × Ship type × place:** an upgrade is its base price × the type's upgrade multiplier (`Upgrade.price(type)`; bought only at the station); fuel per litre is `FUEL_PRICE_CENTS` × the place markup × the type's fuel multiplier, rounded to the cent; a repair is missing Condition × repair rate × value × the place markup (`OwnedShip.fuel_price(place)`, `repair_cost(place)`). The place is a pad's `Location` (`Location.markup`: Valley 1.5, Metropolis 1.75, Mine 2) or null for the station (1). Transactions record the place and its markup.
- **No lift-off or undocking while Handling:** a deal in Goods or a Transfer holds the ship in service for its Handling, 1 s per 1 000 kg of Crates moved plus the time to pump out any fuel sold back with them (`Hangar.handle()`, `handling_time()`, `Economy.handle_crates()`); the money and the Crates move at once, only the ship waits. The Hangar alone counts it down (`Hangar.handling_left`, pushed to `Lander.handling_time_left`, which `Lander.lift_off()` checks); a Ship swap or Test flight ends it at once (`finish_handling()`).
- **A ship Landed on a pad is never Stranded,** even with an empty tank: Stranded needs resting off the pad (`Lander.rest_on_ground()`), and the pad's Workshop sells it fuel.
- **The current location changes only through `PlanetClock.move_to()`**, and a location change never changes the local time. Only starting a mission re-rolls the time ([ADR 0002](../adr/0002-one-planet-clock.md)).
- **Drift never swaps a visible surface** (`PlanetClock.count_drift()` waits for `World.surface_in_view()` to be false).
- **Time is presentation only.** It sets the sky and how deadlines are shown; deadlines and penalties count real seconds from the end of loading (`Economy.delivery_time`).
- **Settlement:** a delivered Contract pays its reward less the overdue penalty, never below €0, and €0 away from its destination; a cancelled one pays minus its cancellation fee (25%); a Failed contract (aboard in a crash or when Stranded) pays minus its failure fee (50%). Each is settled on its own, one Transaction each (`TransportOffer.settlement()`, `cancellation()`, `failure()`). A crash or Stranded also charges the recovery fee (5% of the Ship type's price), one Transaction; a free flight's costs only that (`Economy.settle_crash()`, on `crashed` and `stranded`).
- **Only the pad is landed on.** Coming down onto the ground on the pad is judged by the landing bands: safe, a Hard landing (losing up to 25% Condition by the worst touchdown; to 0% is a crash) or crashed (`Lander.touch_down()`); the ship lands once it settles. Any other contact (the ground off the pad, Mountains, terrain, station) damages the ship by the impact speed of its hardest-hitting point and bounces it as a rigid body, and is a crash only above the crash speed or when it takes Condition to 0% (`Lander.touch()`); the ship stays Flying. The pad and all decor have no collider ([ADR 0005](../adr/0005-solid-terrain-vs-decor.md), [ADR 0009](../adr/0009-contact-damages-and-bounces.md)).
- **Condition changes only by a hit, a Hard landing, a crash (0%) or a repair (100%)** (`Lander.touch()`, `Lander.touch_down()`, `Hangar.wreck()`, `Hangar.repair()`). Stranded keeps it. Tester mode's Auto-repair is a free repair after each loss, and its Immune (`Lander.immune`) stops every loss and crash. A Test flight's ship loses none either, and its Condition is put back after it anyway.
- **A Test flight never changes the Career:** it starts only without Contracts and for a ship that isn't a Wreck (`HangarScreen.action_reason()`); the Hangar snapshots the tested ship's fuel, Condition and parachute pack and the ship in service at the start and puts them back at the end (`Hangar.start_test_flight()`, `end_test_flight()`), the Lander is indestructible meanwhile (`Lander.indestructible`: no wear, no crash, never Stranded), the Hangar wears no upgrade, and the Office swaps the Office's and Workshops' questions for `FINISH TEST FLIGHT?` and keeps O off, so nothing is bought, sold, accepted or delivered. While one is under way `Hangar.in_service` is the tested ship and `Hangar.test_flight` holds the snapshot: the `CareerSave` writes nothing until it's over, so closing the tab mid-test leaves the Career as it was.
- **Every New career starts the same:** the Office, SPARROW 1 in service and Docked, €20 000 in the Bank account, a fresh offer pool from `#001`, the Valley at an Evening minute ([ADR 0003](../adr/0003-run-state-in-scene-nodes.md)). Only NEW CAREER on the Title screen begins one (deleting the save, then a fresh scene); a page load continues the saved Career, and a crash and Recovery never start over ([ADR 0008](../adr/0008-career-replaces-the-run.md), [ADR 0011](../adr/0011-career-saved-as-one-versioned-json-file.md)).
- **A draw never stacks or repeats:** `fire_next()` never picks an entry that would move a pair an event under way moves, nor the last entry drawn (`last_drawn`); with no such entry it fires nothing and tries again next frame.
- **A price stays within 0.3×–5× its Base price,** however many events push it (`Market.middle()` clamps the Middle price, Event factor included).
- **A save never runs time on:** no time passes while the game is closed or the Title screen shows; offers keep the time left and the clock the local time they were saved with. Flight physics, Tester mode and a Test flight are never saved.
