# Market

Every Place's Market: the Commodities, each Place's role for each, how a Market price is made, and buying and selling Goods. Where the Market shows on the Terminal is in [`office.md`](office.md). Terms are defined in [`GLOSSARY.md`](../../GLOSSARY.md). All numbers are placeholders for playtests.

- **Places:** the station and the Valley, Mine and Metropolis pads. Each has its own Market, and every Market lists all six Commodities.
- **Commodities**, priced per Crate (100 kg), from the cheapest Base price up:

  | Commodity | Base price | Value tier | Volatility | Fragility | Station | Valley | Mine | Metropolis |
  |---|---|---|---|---|---|---|---|---|
  | Water | €900 | Bulk | Steady (±5%) | Sturdy | needs | – | produces | needs |
  | Ore | €1 200 | Bulk | Moderate (±12%) | Sturdy | needs | – | produces | – |
  | Food | €2 400 | Staple | Steady (±5%) | Delicate | – | produces | needs | needs |
  | Alloys | €3 000 | Staple | Moderate (±12%) | Sturdy | produces | needs | – | needs |
  | Medicine | €6 600 | Precious | Swingy (±25%) | Fragile | – | produces | needs | – |
  | Electronics | €7 500 | Precious | Swingy (±25%) | Fragile | needs | needs | needs | produces |

  A Place that produces a Commodity is its Producer, one that needs it its Consumer, and otherwise it's neutral. Roles never change. Volatility is how far the Wander may take a price either way; Fragility is how many times the ship's Condition loss a Crate takes (Sturdy ×0, Delicate ×1, Fragile ×2). Neither moves anything yet: prices move only with the pilot's own deals (Saturation), and Crates aren't damaged yet.
- **Middle price** = Base price × role factor (Producer ×0.7, neutral ×1.0, Consumer ×1.3) × Wander × Saturation × Event factor, kept between 0.3× and 5× the Base price. Wander and the Event factor are ×1 for now; Saturation moves with each deal (below).
- **Spread:** a Place asks the Middle price × 1.05 and pays the Middle price × 0.95, in whole euros per Crate (halves round up), so buying and selling at the same Place never pays. At the station, for example, Water (needed) asks €1 229 and pays €1 112, and Alloys (produced) asks €2 205 and pays €1 995.
- **Buying and selling** happen at every Place, for the ship in service: Docked at the station (TRADE's MARKET tab) or Landed on a pad (its Workshop's MARKET, Unloading included), see [`office.md`](office.md); never during Loading or in flight. Each Place deals at its own prices, and a deal moves only that Place's. A deal is priced **Crate by Crate**: each Crate bought multiplies that Place and Commodity's Middle price by 1.004 before the next Crate is priced (its Saturation), and each Crate sold divides it by 1.004, compounding, so a big deal gets a worse average. The quote and the deal agree, and the Saturation stays after the deal (it doesn't fade yet). Stock and demand are unlimited. Money moves at once, one Bank account line per deal, naming the Place (`GOODS  STATION  BUY 24 ALLOYS`, `GOODS  MINE  SELL 12 ORE`). At the station, 24 Alloys cost €2 205 for the first Crate up to €2 417 for the last, €55 426 in all.
- **Goods aboard:** Crates belong to the owned ship they're in, 100 kg each, and are part of its Load: they count in its total mass, its fuel cap, the maximum capacity (Goods and Cargo together), the full-Tank cargo, `OVERLOADED` and `FUEL LIMITED`. The **Room** is how many more Crates fit under the maximum capacity (less any Contracts' Cargo) and the Maximum weight (less the Contract load; fuel not counted). Goods stay aboard across any number of trips until sold: Unloading (at the right pad or a wrong one), cancelling a mission, a free flight and Recovery after Stranded leave them. They never stop an offer from being accepted other than by taking capacity. A purchase may leave more fuel than the new fuel cap; it isn't sold back yet. For now a crash keeps the Goods, and selling a ship takes its Goods with it, unpaid.
- **Credit limit:** a purchase of Goods may take the balance down to −€20 000, also from a balance already in debt; past it the deal is refused with `NOT ENOUGH CREDIT: €x SHORT`. Selling Goods always works. Fuel, Repair, Recovery and fees may still go deeper; ships, upgrades and repacks still can't be bought below €0.
- **Market time** is the world's time: the Market stops while the Office or the Title screen pauses the world, and runs while a pad's Workshop shows.
- Fuel and passengers aren't Commodities: fuel keeps its own price and each pad's place markup, and the place markup never touches Market prices.
