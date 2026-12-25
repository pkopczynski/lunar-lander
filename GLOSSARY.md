# One Small Delivery

A 2D lander game: the ship lifts off a planet's surface, climbs into gravity-free deep space and parks at a space station.

## Career

**Career**:
The one continuing game: the bank account and its transactions, the owned ships, the transport offers and contracts, and the planet clock. It's saved in the browser on every change and survives closing the tab. A crash doesn't end it; only a new career begins a new one.
_Avoid_: Run, save, game

**Title screen**:
The screen every start opens on, with CONTINUE and NEW CAREER over the paused scenery of the career's location; reached from the office through the house icon.
_Avoid_: Main menu, start screen

**Continue**:
Resuming the saved career from the title screen.
_Avoid_: Load game, resume

**New career**:
Starting over from the title screen: the saved career is deleted and a fresh one begins with SPARROW 1 and €20 000. It asks first when a career is saved.
_Avoid_: Restart, new game, reset

**Abandoned flight**:
A flight under way when the game closed. On the next load the ship is back Docked at the station, undamaged, with the fuel it had at undocking, and each contract aboard is cancelled for the cancellation fee, marked ABANDONED. An abandoned free flight costs nothing.
_Avoid_: Interrupted flight, disconnect

**Recovery**:
Bringing the ship back to the station after a crash or when Stranded, for a recovery fee of 5% of its ship type's price: R after a crash or while Stranded. It happens in place: the ship (a wreck after a crash, keeping its condition when Stranded) is Docked at the station, still in service, and the office opens; the clock, location and transport offers carry on.
_Avoid_: Respawn, retry, restart, towing

**Tester mode**:
The hidden switch, turned on and off by typing TESTER, that makes the tester panel available for the page session. Never saved, never marks the career.
_Avoid_: Cheat mode, debug mode, god mode, dev tools

**Tester panel**:
The overlay listing the tester options, opened with backquote while tester mode is on. It pauses everything while open.
_Avoid_: Debug menu, cheat menu

**Tester option**:
One row of the tester panel, either a switch (stays ON/OFF) or an action (runs once).

**Tester adjustment**:
A transaction made by the tester panel's money options.

## World

**Surface**:
The bottom area of the world, where gravity pulls the ship down. It holds the ground, the pad and the mountains.
_Avoid_: Bottom space, atmosphere, planet area

**Deep space**:
The top area of the world, with no gravity. It holds the station.
_Avoid_: Top space, space, orbit

**Border**:
The horizontal line between the surface and deep space.
_Avoid_: Boundary, edge, atmosphere line

**Mountains**:
Solid side walls of the lower surface, the same shape at every location but dressed in each location's own look. Touching them damages the ship by its impact speed.
_Avoid_: Side borders, cliffs

**Backdrop**:
The scenery drawn behind a location's surface, with no collision, each location its own: distant ranges, Tatra-like peaks and forested hills behind the Valley, Himalaya-like peaks behind the Mine, a far skyline behind the Metropolis.
_Avoid_: Mountains (the solid side walls), background mountains

**Foreground**:
Scenery drawn in front of the ship, with no collision. It may hide the ship, or the pad, for a moment as the view moves.
_Avoid_: Overlay, front layer

**Moons**:
The other bodies in the planet's sky, seen from the surface: the same few at every location, each location showing them in its own place in the sky. Faint by day, clear at night. They stay in their spot in the sky as the ship flies around, sinking out of view as it climbs, long before the Border, so deep space never shows them.
_Avoid_: Planets (the planet is the one the ship lands on), sky bodies

**Approach corridor**:
The column above the pad, a little wider than the pad on each side, which the Foreground never covers at any height, so the way down to the pad always stays in sight. Outside it the Foreground may hide the ship.
_Avoid_: Landing zone, safe zone

**Vehicles**:
The Metropolis's distant flying craft, in lanes at several heights and depths of its sky, each leaving a fading trail of light. Only scenery: the ship flies through them.
_Avoid_: Aircraft, traffic (on its own), trails (a trail is part of a vehicle)

**Border band**:
The strip around the border where gravity fades out. A ship too slow to cross is bounced back to the side it came from.

**Disturbance**:
The brief jolt of crossing the border: for a moment the controls don't respond while the nose wobbles, and the ship ends up turned a little, nose and path together. Slower crossings are disturbed more.
_Avoid_: Turbulence, glitch, shake (that's the camera)
_Avoid_: Transition zone, atmosphere

**Soft wall**:
A world edge that steers the ship back inside instead of crashing it.
_Avoid_: Bumper, invisible wall

**Steering**:
The world briefly slowing the ship down: it damps the ship's speed and pushes it back, but never turns its nose, so the player keeps Left/Right control. (Crossing the border also brings a disturbance, which does turn it.) This happens at soft walls and just after crossing the border.
_Avoid_: Autopilot, assist

**Zoom punch**:
The brief, dramatic camera zoom-in when the ship crosses the border, easing back out afterwards.
_Avoid_: Zoom pulse, dolly

**Pad**:
The marked spot where the ship can land: on the ground, or on a rooftop in the Metropolis. Every location has one, and landing on the destination's pad delivers the contracts.
_Avoid_: Landing zone, base

**Beacon**:
The pulsing lights on a pad's edges that show where it is. Never dimmed by the sky's darkness; their glow is faint by day and strongest at night. Scenery only: they have no collision.
_Avoid_: Landing lights, marker

**Location**:
The place on the planet currently below the station, whose surface the ship flies down to: the Valley, the Mine or the Metropolis. It changes when a mission starts, and by itself after the ship has spent two whole days in deep space, to the next one in turn.
_Avoid_: Level, map, destination (that's where a contract is to be delivered)

**Valley**:
The location the game started with: flat ground between the mountains, with the pad in the middle and the backdrop behind.
_Avoid_: Mountains (that's the solid side walls), Tatras

**Mine**:
The open-pit mine location: stepped benches cut down into the ground, with the pad on the pit floor, and one solid crane whose arm reaches over the left benches. The benches and the crane are solid: touching them damages the ship by its impact speed; the cranes in its Backdrop are only scenery.
_Avoid_: Quarry, pit

**Metropolis**:
The futuristic city location: buildings of several heights, with the pad on a rooftop, the only place the ship can land there. A solid building, the street, the antenna and the pad's roof beside the pad are solid but not landed on: touching them damages the ship by its impact speed. It comes after the Mine in drift order.
_Avoid_: City (on its own), downtown

**Location profile**:
What a location's transport offers are like: its share of the pool, how often they carry passengers, cargo or both, how many passengers and how much cargo, their titles, and how well they pay compared with the Valley.
_Avoid_: Offer table, difficulty

**Local time**:
The planet's clock at the current location, shown in the HUD as HH:MM. A whole day lasts twelve real minutes. It runs whenever the office isn't showing, and carries on unchanged when the location changes. It decides how the sky looks, and nothing else.
_Avoid_: Clock (on its own), game time, mission time

**Start period**:
The part of the day a mission starts in, chosen in the office: Morning, Day, Evening or Night, each six hours long. Starting loading sets the local time to a random minute within it.
_Avoid_: Time of day, start time

**Station**:
The structure spanning the top of deep space and forming the world's ceiling. Inside is a maze leading to the parking spot. Touching any of its walls damages the ship by its impact speed.
_Avoid_: Space station maze, base

**Parking spot**:
The box inside the station where the ship docks.
_Avoid_: Dock, slot, destination

## Office

**Office**:
The player's transport company office on the station, where every career begins and where recovery after a crash brings the player back. There the player buys ships in the shipyard, chooses the ship in service in the hangar, trades at the station's market, takes on transport offers and checks the bank account.
_Avoid_: Menu, shop

**Terminal**:
The retro green-on-black screen in the office that shows the shipyard, the hangar, the trade screen (the market and transport offers) and the bank account, with the balance always in its header. The same terminal in orange is a pad's workshop.
_Avoid_: Monitor, display, console

**Workshop**:
The terminal in orange on black, with white values and red errors, on every location's pad, headed with the pad's location (`MINE PAD // WORKSHOP`). Landing asks whether to enter it, and the player may ask again while the ship stays landed. It sells the landed ship fuel and a full repair at the pad's place markup, on credit if need be, buys fuel back at 90% of the station price, and trades goods at the pad's own market, without stopping the world. No repack there.
_Avoid_: Garage, pad shop, service station

**Place markup**:
How many times the station's price a pad's workshop charges for fuel and repair: Valley ×1.5, Metropolis ×1.75, Mine ×2. The station's is 1.
_Avoid_: Surcharge, pad price, tax

**Main screen**:
The terminal's home screen, with four tiles: shipyard, hangar, trade and bank account. Every visit to the office starts here, and the player leaves the office from here.
_Avoid_: Menu, home, dashboard

**Shipyard**:
The terminal screen where ship offers are bought. A bought ship goes into a free berth of the hangar with a full tank, not into service.
_Avoid_: Shop, ship selection

**Ship page**:
The hangar's screen for one owned ship, with its status, its fitted upgrades and its actions (put in service, upgrades, fuel, repair, sell).
_Avoid_: Ship details, garage

**Ship selection**:
Retired: replaced by the shipyard (buying) and the hangar (choosing the ship in service).

**In service**:
The owned ship (not the ship type) currently in the parking spot: the one the player flies when leaving the office. It can't be sold.
_Avoid_: Current ship, active ship

**Bank account**:
The pilot's money, in euros, and the transactions that made it. It starts at €20 000 with every career. Recovery, repair and fuel may take it below €0 (debt); buying a ship never does.
_Avoid_: Wallet, credits, score

**Ship offer**:
One ship type on sale in the shipyard, with its picture, characteristics and price (a full tank included).
_Avoid_: Offer (on its own), listing, card, product

**Ship swap**:
Putting another owned ship in service from its ship page: free and instant, and each ship keeps its own fuel. The ship swapped out stays in its berth. Not possible while the player has contracts.
_Avoid_: Respawn, change ship

**Test flight**:
A free flight in any owned ship but a wreck, started from its ship page and from the station, to try it before relying on it. The ship can't be damaged, crash or be stranded, and its fuel, condition and parachute are put back as they were afterwards; it makes no transactions, delivers nothing, takes no offers and offers no workshop. R, landing on a pad or docking asks whether to finish it. Not possible while the player has contracts. The ship in service stays in service: a ship from a berth takes the parking spot only for the test.
_Avoid_: Trial, practice flight, demo

**Trade screen**:
The terminal screen behind the main screen's TRADE tile, with two tabs: the station's market and transport offers. It opens on the market.
_Avoid_: Trade desk (that names only the market's layout), exchange

## Market

**Place**:
The station, or one of the three pads. Each place has its own market.
_Avoid_: Location (that names only the surface below the station, never the station), stop, port

**Market**:
What one place asks and pays for every commodity. Every place's market lists all six commodities, and its stock and demand never run out.
_Avoid_: Shop, exchange, store

**Commodity**:
One kind of goods traded at the markets: water, ore, food, alloys, medicine or electronics. Fuel and passengers aren't commodities.
_Avoid_: Good (singular), item, product, resource

**Crate**:
The unit commodities are traded and carried in: 100 kg, priced per crate.
_Avoid_: Box, unit, container

**Crate condition**:
How undamaged a delicate or fragile crate is, from 100% (as bought) to 0% (lost). Hits and hard landings wear it down by the ship's condition loss × its fragility; a place pays its price × the crate's condition. It never recovers.
_Avoid_: Crate health, spoilage

**Producer**:
A place that produces a commodity, so it's cheap there (×0.7). Shown on the market as PRODUCES.
_Avoid_: Supplier, source

**Consumer**:
A place that needs a commodity, so it's dear there (×1.3). Shown on the market as NEEDS.
_Avoid_: Buyer, sink

**Neutral**:
A place that neither produces nor needs a commodity (×1.0). Each place's role for each commodity never changes.

**Value tier**:
How costly a commodity is: bulk (water, ore), staple (food, alloys) or precious (medicine, electronics).
_Avoid_: Class, grade, rarity

**Volatility**:
How far a commodity's price may wander either way: steady (±5%), moderate (±12%) or swingy (±25%).
_Avoid_: Risk, variance

**Fragility**:
How hard a rough landing is on a commodity's crates: sturdy (never harmed), delicate (as much as the ship's condition loss) or fragile (twice it). The market marks delicate commodities with an egg icon and fragile ones with a cracked glass.
_Avoid_: Durability, sensitivity

**Base price**:
A commodity's price per crate before any place's role or the market's movements: water €900, ore €1 200, food €2 400, alloys €3 000, medicine €6 600, electronics €7 500.
_Avoid_: List price, standard price

**Middle price**:
The price between what a place asks and what it pays: the base price × the place's role × the market's movements (wander, saturation and any market event's effects), kept between 0.3× and 5× the base price.
_Avoid_: Mid, fair price

**Market price**:
What a place asks (sells a crate for) or pays (buys a crate for), in whole euros.
_Avoid_: Quote, rate

**Goods**:
The crates of commodities an owned ship carries, bought and sold at the markets. They belong to the ship they're in, count in its load, and stay aboard across any number of trips until sold or moved by a transfer: unloading, cancelling a mission, a free flight, recovery after being stranded and a ship swap never take them off.
_Avoid_: Cargo (that's carried for a contract), stock, inventory

**Wander**:
How far a place's price for a commodity has drifted on its own: a random step every 30 real seconds while the world runs (never while the office shows), pulled back toward the middle and kept within the commodity's volatility, at every place whether the pilot is there or not. A new career starts each at a random point in its band.
_Avoid_: Drift (that's the planet clock's), fluctuation, noise

**Saturation**:
How far the pilot's own deals have pushed a place's price for a commodity: each crate bought multiplies its middle price by 1.004, each crate sold divides it by 1.004, compounding, so a deal is priced crate by crate and a big one gets a worse average. It fades back toward none with a half-life of 6 minutes while the world runs.
_Avoid_: Slippage, price impact

**Market event**:
Something happening on the planet that pushes particular commodities' prices at particular places up or down for a while: each of its effects rises from ×1 to its peak over 2 real minutes, holds there 6 to 10, then fades back over 8, and the event ends. Its time is world time, so it stands still while the office shows. One comes from a draw out of the event pool: on its own, 3 to 5 minutes into a new career and then 6 to 12 minutes after the last drawn one ends, or at once from the tester panel's NEXT MARKET EVENT.
_Avoid_: Crisis, incident

**Event pool**:
The hand-written list of every market event that can happen: each entry has a headline, up to three effects, a weight for the draw (none for an entry that only ever follows another) and at most one follow-up. The draw picks by weight, never the entry it picked last, and never one that would move a commodity at a place another event already moves.
_Avoid_: Event table, event deck

**Rumour**:
A market event with no effects: a warning sign that moves no prices but may lead to the real event as its follow-up, so the pilot can position early and gamble on it. Its news has no direction line, and one that comes to nothing gets no further news.
_Avoid_: False alarm, hint

**Follow-up**:
The market event another may lead to: rolled once at its chance when its delay from its parent's start is up, apart from the event timer. On a commodity and place its parent still moves it takes over, starting from the price's current factor there so it flows without a jump; one that would move a pair an unrelated event moves is skipped. A follow-up that doesn't fire is never news.
_Avoid_: Sequel, chain event

**Effect**:
One price a market event moves: a commodity at one place, or at every place, and the peak factor it's pushed to. It multiplies into the middle price on top of the wander and saturation, still kept between 0.3× and 5× the base price.
_Avoid_: Modifier, impact

**News**:
What the market screens, and briefly the HUD in flight, tell of the planet: one item per market event's start, its headline and which way it sends which commodities' prices where (`ORE AND MEDICINE PRICES RISING AT THE MINE`, none for a rumour), never by how much. The last 8 are kept with their age, read like a price age. News that came since a market screen last showed is unseen, and tags TRADE and the workshop's MARKET. It never refreshes last-seen prices.
_Avoid_: Headlines, feed, ticker

**Last-seen prices**:
A place's asking and paying prices for every commodity as the pilot saw them when last docked or landed there, with their price age. While the ship is there they're live, the pilot's own deals included; they freeze on undocking or take-off, and flying past records nothing. A new career starts having seen all four places. They're the career's, so a ship swap changes nothing.
_Avoid_: Remote prices, live prices

**Price age**:
World time since a place's last-seen prices were recorded, shown in in-game time: 30 real seconds is an hour, whole hours rounded down (`3 H AGO`), in days past a day (`2 D AGO`), and `NOW` for the place the ship is at. It never grows while the office shows.
_Avoid_: Staleness

**Room**:
How many more crates an owned ship can take: under its maximum capacity, less any contracts' cargo, and under its maximum weight, less the contract load (fuel not counted).
_Avoid_: Space, free capacity

**Transfer**:
Moving crates of one commodity between a berthed owned ship and the ship in service, either way, at the station: limited by the receiving ship's room, free (no transaction), taking handling time on the ship in service, allowed with contracts, never with a wreck. Fuel it pushes past the receiving ship's fuel cap is sold back, as in a purchase.
_Avoid_: Move, swap (that's the ship swap)

**Handling**:
Moving crates aboard or off in a deal or a transfer: it holds the ship in service 1 s per 1 000 kg of crates, plus the time to pump out any fuel the deal sells back, while the money moves at once. Loading and unloading count only passengers and cargo.
_Avoid_: Loading (for goods), transfer time

**Fuel buy-back**:
The fuel a purchase of goods would push past the fuel cap, sold back automatically: warned of in red first, pumped out at 500 l/s during handling, and booked as its own fuel transaction at the buy-back price (the station price at the station, 90% of it × the ship type's fuel multiplier on a pad).
_Avoid_: Fuel dump, refund

**Credit limit**:
How far a purchase of goods may take the balance below €0: down to −€20 000, also from a balance already in debt. The check counts the net cost: the goods less any fuel buy-back. Selling goods always works; fuel, repairs, recovery and fees may still go deeper, and ships, upgrades and repacks can't be bought below €0 at all.
_Avoid_: Overdraft, loan

**Debt clock**:
How long the balance has been below €0 without a break, in real seconds of play: it runs in flight and in a workshop, never while the office or title screen shows. After 5 minutes in debt the first debt notice is due; it shows only on the next arrival (Docked, Landed or Recovery, never a test flight's). Any transaction that leaves the balance at €0 or above resets it, so a new debt starts again from the first notice. Saved with the career.
_Avoid_: Debt timer, countdown

**Debt notice**:
The red full-screen panel over the terminal that a due stage of the debt clock shows on arrival, opening the office (or the pad's workshop, even after No) by itself. The first one, DEBT NOTICE, says what the pilot owes and that their spare assets will be confiscated if they don't pay it back within 10 H. Only RETURN on its one button, UNDERSTOOD, closes it. The second, CONFISCATION, lists the lots confiscation took and whether the debt is paid. The last, BANKRUPTCY, says the career is over and leads to the BANKRUPT end screen.
_Avoid_: Warning, popup, alert

**Confiscation**:
The debt clock's second stage, due 5 minutes after the first debt notice was shown and firing on the next arrival: the pilot's spare assets are sold at half what the pilot would get for them, lot by lot, until the balance reaches €0. First goods: the crates aboard berthed ships, then those aboard the ship in service, the best crate first and crate by crate, each at half what the place where it is pays × its crate condition, without moving market prices or saturation; the crates of one commodity from one ship are one lot, `12 CRATES ORE`. Then the upgrades fitted to berthed ships (highest removal refund first), then the berthed ships themselves, wrecks included (highest sale price first); an asset worth €0 is skipped. The ship in service and its upgrades are never taken. Each lot is its own transaction, `CONFISCATED  MULE 2`. If the debt is paid the debt clock resets; if not, it carries on toward bankruptcy.
_Avoid_: Seizure, repossession, foreclosure

**Bankruptcy**:
The debt clock's last stage and the game's one game over, due 5 minutes after the confiscation notice was shown and firing on the next arrival if the pilot is still in debt. The career is over: its save is deleted at once, so quitting can't undo it. The BANKRUPTCY debt notice (`YOU STILL OWE €8 000. YOUR CAREER IS OVER.`) leads to the BANKRUPT end screen (the debt, how long the career lasted, ships owned, contracts delivered), whose TITLE SCREEN button opens the title screen with CONTINUE dimmed; NEW CAREER starts over without asking.
_Avoid_: Game over, death, bust

**Spread**:
The gap between what a place asks (the middle price + 5%) and what it pays (− 5%), so buying and selling at the same place never pays.
_Avoid_: Margin, fee, commission

## Transport

**Transport offer**:
A job on the terminal, not yet accepted: carry passengers, cargo or both from the station to its destination's pad. It is only available for a limited time.
_Avoid_: Offer (on its own), job, mission

**Contract**:
A transport offer the player has accepted. All contracts accepted together share one destination and are delivered in one flight. A contract stays accepted when transport offers expire or the player leaves the office; before loading, the player can remove it, and it goes back to the transport offers.
_Avoid_: Order, accepted offer

**Cancellation**:
Giving up all of a mission's contracts at once, back in the office after loading, for a cancellation fee instead of a payout: 25% of each contract's reward, taken from the bank account. The load comes off at once, the mission ends, and the contracts are gone for good (they don't go back to the transport offers).
_Avoid_: Removing (that's dropping one contract before loading), abort, refund

**Failed contract**:
A contract aboard a ship that crashed or was stranded, settled for a failure fee instead of a payout: 50% of its reward, taken from the bank account, one transaction each, marked failed. A free flight charges none.
_Avoid_: Lost contract, cancellation (that's on purpose, in the office)

**Mission**:
Everything from the start of loading until the player next enters the office: loading, the delivery flight, unloading and the way back. A mission has one destination and a start period chosen in the office.
_Avoid_: Delivery (that's only the flight from loading to landing), trip, run (retired: the whole game is the career)

**Free flight**:
A mission with no contracts: the player picks its destination and start period in the office and flies wherever they like, with nothing to deliver.
_Avoid_: Practice, sandbox, empty mission

**Destination**:
Where a mission goes: the location its contracts are to be delivered to, fixed when each transport offer appears, or, on a free flight, the location the player chose. Starting the mission takes the ship's surface there.
_Avoid_: Target, location (that's wherever the surface is right now)

**Deadline**:
How long the player has to deliver a contract, counted from when loading finishes.
_Avoid_: Time limit, expiry (that's how long a transport offer stays available)

**Overdue**:
A delivery still under way after its deadline has passed.
_Avoid_: Late (on its own), expired

**Loading**:
Putting the load aboard at the parking spot, after the player accepts their contracts. The ship stays docked and held until it finishes, and the deadline starts counting then. Loading never adds fuel: fuel above the fuel cap for the load is sold back at the station price as loading starts and pumped out meanwhile.
_Avoid_: Boarding, embarking

**Unloading**:
Taking the contract load off on the destination's pad (never the goods), which starts by itself when the ship lands there with contracts aboard. Landing on any other location's pad unloads too, but the contracts pay nothing. The ship can't lift off until it finishes; the pad adds no fuel, but the workshop sells it meanwhile.
_Avoid_: Delivery (the whole flight), disembarking

**Payout**:
What a contract pays into the bank account once unloaded: its reward less a penalty for each whole second overdue, never below €0, and nothing at all when unloaded away from its destination. Each contract is settled on its own.
_Avoid_: Reward (that's before the penalty), income, score

**Transaction**:
One line in the bank account for anything that changed the balance: fuel bought or sold back (`FUEL  STATION  2 000 L`, or `FUEL  MINE  2 000 L` from a pad's workshop, opening to show the owned ship, the litres and kg, the price per litre, the ship type's factor when it isn't 1, the place and its place markup when it isn't 1), a ship purchase or sale (naming the owned ship, opening to show its price, or its ship type's price, the selling share, its upgrades' removal refunds and the repair cost), an upgrade (`UPGRADE — SPARROW 1`, opening to show the upgrade, its base price and the ship type's factor when it isn't 1), a removal refund (`UPGRADE REMOVED — SPARROW 1`, opening to show only the owned ship, the upgrade and the payout), a recovery fee (naming the owned ship, opening to show its ship type's price and the fee's share), a repair (naming its place, `REPAIR  STATION` or `REPAIR  MINE`, opening to show the owned ship, the condition restored, the repair rate, the value, the place and its place markup when it isn't 1), a deal in goods (`GOODS  STATION  BUY 24 ALLOYS` or `SELL 3 ALLOYS`, opening to show the commodity, the crates, the owned ship, the first to the last crate's price and the average), or a delivered, cancelled or failed contract: its payout (negative for a cancellation fee), opening to show its reward, penalty (or, when unloaded away from its destination, the wrong destination taking the whole reward), the flight's deadline it was settled against and the landing, both as local times, and the location it was delivered to (and its destination, when they differ). A cancelled contract's shows its reward, the cancellation fee and that it was cancelled instead; a failed contract's its reward, the failure fee and that it failed. A tester adjustment (`TESTER`) opens to say it's one.
_Avoid_: Receipt, entry, log

**Load**:
Everything carried aboard that counts toward the ship's weight: the contract load, plus what the ship carries itself, its goods.
_Avoid_: Cargo (for the whole load), payload, freight

**Contract load**:
The part of the load carried for the contracts: passengers and cargo together. Unloading, cancelling a mission, a crash and being stranded take it off; never the goods.
_Avoid_: Load (when only the contracts' part is meant)

**Cargo**:
Goods carried for a contract, measured only by mass.
_Avoid_: Load (for goods alone), freight

## Ship

**Ship type**:
A kind of ship with its own shape, dry mass, maximum weight, tank, passenger seats, maximum capacity, thrust and turn rate, its price in the shipyard and its multipliers on other prices: fuel (Sparrow ×1, Mule ×0.6, Halo ×1.3), repair (its repair rate) and upgrades (Sparrow ×1, Mule ×1.3, Halo ×2.5). The game has three: the Sparrow, the Mule and the Halo.
_Avoid_: Model, class, variant

**Owned ship**:
A ship the player owns: its ship type, its name (the type and a number counting up per type, never reused, even after a sale: SPARROW 1, MULE 2), its fuel in tank, its condition, its fitted upgrades and whether its parachute is packed. It flies with its ship type's numbers plus all its fitted upgrades. Its value is its ship type's price plus what its fitted upgrades cost.
_Avoid_: Fleet ship

**Upgrade**:
A change bought for one owned ship that changes how it flies or looks: a landing parachute, side thrusters, reverse thrust, a bigger tank, a stronger or thriftier engine, paint. Each has a category (flight aids, capacity, feature unlocks, paint), a price per ship type (its base price × the ship type's upgrade multiplier) and a dry-mass change, and may replace other upgrades or unlock a feature.
_Avoid_: Mod, part, module, slot

**Upgrade offer**:
One upgrade on a ship's upgrades screen, with its price for that ship's type, or FITTED once it's fitted (and its removal refund), and what buying it would change.
_Avoid_: Upgrade listing

**Fitted upgrade**:
An upgrade bought for an owned ship: on it until removed or replaced, never moved to another ship, kept by a wreck, and counted at its full price in its value. Buying an upgrade that replaces it pays its removal refund.
_Avoid_: Installed upgrade, equipped upgrade

**Upgrade line**:
Upgrades that are tiers of one another. A ship has at most one tier of a line, bought in order; an upgrade with no other tiers is a one-tier line.
_Avoid_: Upgrade tree, upgrade path

**Tier**:
An upgrade's step in its line. Each tier is priced as the step up from the one below, and buying it takes the place of the tier below.
_Avoid_: Level, rank

**Hangar**:
Where the player's owned ships are kept at the station, seen only on the terminal as a table of berths. Only the ship in service shows in the parking spot.
_Avoid_: Fleet, garage

**Berth**:
One place for an owned ship in the hangar, which has four; the ship in service takes one too. Buying needs a free berth.
_Avoid_: Slot

**Wreck**:
An owned ship that crashed: condition 0%. It is recovered to the station, can't fly or be put in service until repaired, and keeps everything else. While the ship in service is a wreck, the player can't leave the office.
_Avoid_: Destroyed ship, dead ship

**Condition**:
How undamaged an owned ship is, from 100% (new) to 0% (a wreck). Hits and hard landings wear it down; it has no effect on flight, never harms Cargo, and wears down Delicate and Fragile Goods.
_Avoid_: Health, HP, hull

**Impact speed**:
The ship's speed into a surface it touches, which sets the damage: none below 15 px/s, then rising in a straight line up to 50% of condition just under the crash speed.

**Crash speed**:
The impact speed above which touching a solid is a crash: 120 px/s.

**Hard landing**:
A touchdown on the pad past a safe landing limit but inside every crash limit (falling 50 → 80 px/s, sideways 25 → 40 px/s, tilt 15° → 25°). The ship lands and delivers, but loses up to 25% of its condition, by the worst of the three bands.
_Avoid_: Rough landing, bad landing

**Removal refund**:
What removing a fitted upgrade pays: its price × a share that starts at 75%, falls 1 percentage point per minute flown down to 25%, and 10 more points per wrecking crash, down to 0%. The player sees only the money, never the wear.
_Avoid_: Resale value, trade-in

**Removing an upgrade**:
Taking a fitted upgrade off an owned ship on its upgrades screen, for its removal refund. Removing a tier steps its line back to the tier below.
_Avoid_: Selling an upgrade, uninstalling, unfitting

**Deployment**:
The landing parachute's canopy unfurling and filling with air after it opens, taking a moment before it slows the ship fully.
_Avoid_: Tearing open, bursting

**Draped**:
A landing parachute's canopy lying over the ship or the ground after a gentle hit, giving no drag until it fills again.
_Avoid_: Fouled, tangled

**Torn**:
A landing parachute that failed for good: opened too fast or out of the air, or hit too hard by the ship or the ground. It still used the pack.
_Avoid_: Ruptured, burst

**Side thrusters**:
A flight-aid upgrade: two small jets on the hull's sides that push the ship sideways at 10% of its main thrust without turning its nose, burning 30% of the main burn. A fires the left jet, pushing the ship right; D the right jet, pushing it left.
_Avoid_: RCS, strafe, lateral thrusters

**Reverse thrust**:
A flight-aid upgrade: a jet in the nose that pushes the ship backward, out of its nose, at 20% of its main thrust, burning 50% of the main burn. DOWN fires it.
_Avoid_: Retro-rocket, braking engine

**Parachute repack**:
The paid service that makes an owned ship's used landing parachute ready again, bought on its ship page in the hangar for 10% of that ship's parachute price. Any opening of the parachute (opened, torn or cut away) uses it until then.
_Avoid_: Refill, reload

**Repair**:
Restoring an owned ship's condition, from its ship page in the hangar or, for the landed ship, in a pad's workshop: instant and always back to 100%, for the missing condition × its ship type's repair rate × its value × the place markup (1 at the station). Allowed with contracts and in debt.
_Avoid_: Fix, service

**Repair rate**:
The share of an owned ship's value that a whole 100% of condition costs to repair: Sparrow 25%, Mule 15%, Halo 30%.
_Avoid_: Repair cost (that's the euros for one repair)

**Selling a ship**:
Giving up an owned ship that isn't in service and holds no goods for half its ship type's price plus its fitted upgrades' removal refunds, less its repair cost, never below €0. The fuel in its tank earns nothing. Allowed in debt.
_Avoid_: Scrapping, trading in

**Sparrow**:
The small, light, quick triangle ship. It's the ship type the game started with.
_Avoid_: Triangle, default ship

**Mule**:
The long, heavy, slow boxy cargo ship with a rounded nose, with the engine on a short side.
_Avoid_: Cargo ship, rectangle

**Halo**:
The ring-shaped ship. It's open at the front and has its engine at the back, and sits between the other two on every characteristic.
_Avoid_: Doughnut, ring

**Dry mass**:
The ship's mass without fuel: its ship type's, plus or minus what its fitted upgrades add or take off, never below 70% of the ship type's.
_Avoid_: Empty weight, base mass

**Maximum weight**:
The heaviest a ship type may be in total: dry mass, fuel and load together. Load comes first, so a heavy load leaves less room for fuel.
_Avoid_: Max load, payload

**Tank**:
How much fuel a ship type holds when full, in litres (Sparrow 6 000 l, Mule 15 000 l, Halo 10 000 l). Fuel weighs 0.8 kg a litre; amounts of fuel are shown in litres, with kg second.
_Avoid_: Capacity (on its own), fuel max

**Refuelling**:
Buying fuel for an owned ship on its fuel screen, in the hangar at the station price or in a pad's workshop for the landed ship at the pad's price, paid at once, then pumped into the ship in service at 500 l/s (a ship in a berth is filled at once). While it pumps, the ship can't undock or lift off. The hangar and every workshop buy fuel back (selling back): the hangar at the station price, a workshop at 90% of the station price × the ship type's fuel multiplier, with no place markup. Docking, landing and loading never add fuel.
_Avoid_: Filling up, topping up

**Maximum capacity**:
The most cargo and goods together a ship type can take at all. A transport offer whose cargo would go past it, with the goods aboard, is overloaded and can't be accepted.
_Avoid_: Cargo capacity (on its own), max load

**Full-Tank cargo**:
The most cargo a ship can carry and still have room for a full tank under its maximum weight, given the passengers aboard. It shrinks with each passenger and is never above the maximum capacity. Cargo past it is allowed, but limits the fuel.
_Avoid_: Cargo limit, comfortable load, safe cargo

## Ship states

A ship is always in exactly one of these five states.

**Flying**:
The ship is in free flight, under the player's control. It's the state between leaving the pad or the parking spot and landing, docking or crashing, and it includes resting on a solid off the pad, from where the ship can take off again.
_Avoid_: Airborne, in flight, free

**Landed**:
The ship is resting on the pad after a touchdown that went past no landing band (a safe one, or a hard landing), once it has settled onto its legs and come to rest. The pad adds no fuel; landing asks whether to enter the workshop. A landed ship is never stranded, even with an empty tank.
_Avoid_: Touched down, parked

**Docked**:
The ship is resting inside the parking spot. This is the deep-space counterpart of Landed. From the moment the office popup shows (once the ship has finished easing upright after docking) until the player declines to enter the office or leaves it, a Docked ship is held: it ignores the controls. During loading it also ignores the controls. A docked ship never refuels by itself: fuel is bought in the hangar.
_Avoid_: Parked, landed (in deep space)

**Crashed**:
The ship hit a solid above the crash speed, took a hit or a hard landing that left its condition at 0%, touched down on the pad past a landing band, or rested tipped over (90° or more from upright for 2 s, so a Mule on its side counts). Simply touching a solid is no longer a crash. The ship in service becomes a wreck, the crash is settled at once (the recovery fee, and failed contracts for any contracts aboard), and the ship stays Crashed until the player presses R for recovery.
_Avoid_: Destroyed, dead

**Stranded**:
Resting on a solid off the pad with an empty tank, which ends only by recovery. The stop is settled at once like a crash (the recovery fee, and failed contracts for any contracts aboard), but the ship keeps its condition and isn't a wreck.
_Avoid_: Stuck, out of gas
