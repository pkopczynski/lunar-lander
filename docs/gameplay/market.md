# Market

Every Place's Market: the Commodities, each Place's role for each, and how a Market price is made. Where the Market shows on the Terminal is in [`office.md`](office.md). Terms are defined in [`GLOSSARY.md`](../../GLOSSARY.md). All numbers are placeholders for playtests.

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

  A Place that produces a Commodity is its Producer, one that needs it its Consumer, and otherwise it's neutral. Roles never change. Volatility is how far the Wander may take a price either way; Fragility is how many times the ship's Condition loss a Crate takes (Sturdy ×0, Delicate ×1, Fragile ×2). Neither moves anything yet: prices hold still, and Goods can't be bought yet.
- **Middle price** = Base price × role factor (Producer ×0.7, neutral ×1.0, Consumer ×1.3) × Wander × Saturation × Event factor, kept between 0.3× and 5× the Base price. Wander, Saturation and the Event factor are all ×1 for now.
- **Spread:** a Place asks the Middle price × 1.05 and pays the Middle price × 0.95, in whole euros per Crate (halves round up), so buying and selling at the same Place never pays. At the station, for example, Water (needed) asks €1 229 and pays €1 112, and Alloys (produced) asks €2 205 and pays €1 995.
- **Market time** is the world's time: the Market stops while the Office or the Title screen pauses the world, and runs while a pad's Workshop shows.
- Fuel and passengers aren't Commodities: fuel keeps its own price and each pad's place markup, and the place markup never touches Market prices.
