# Retail Empire — Cozy Shop (Godot 2D prototype)

A relaxed, top-down retail simulator: start at a street stall, physically stock shelves, serve customers, hire employees and grow into a five-location retail chain. No customer patience timers, paid services, backend server or Python runtime required.

## Run on Windows

1. Install or extract the **standard Godot 4.3+** editor (not .NET): https://godotengine.org/download/windows/.
2. Extract this project ZIP into a separate folder. Do not overwrite the earlier web, Tkinter or 3D projects.
3. In Godot Project Manager select **Import**, choose `project.godot` in this folder, and select **Import & Edit**. Press **F5** to run. The main scene is rendered by its script, so the editor's 2D canvas may look empty before running.
4. Click inside the game window once to give it keyboard focus. WASD uses physical key positions; arrow keys also work. F11 toggles fullscreen.

Visuals use third-party pixel-art and audio packs (see `CREDITS.md`; they must not be redistributed publicly). No API keys or network access are needed. Compatibility renderer is selected for broad hardware support.

## Play

- **WASD / arrows:** walk around furniture. **E:** use the highlighted nearby object.
- **Deliveries (upper left):** Q/R chooses a product. E pays for a six-unit box. Carry it to the correct shelf and press E. Stock only increases after unpacking.
- **Shelf:** E unpacks matching boxes. Q/R lowers/raises its retail price in $0.25 steps. Prices remain between cost and twice the reference retail price.
- **Checkout (right):** wait briefly for a customer to walk up, then E to sell the displayed order from shelf stock. If stock or budget is insufficient, restock/lower price or F to skip. No countdown or patience limit.
- **Office (upper right):** E opens actions. 1 closes the day when all orders have been resolved and no box is carried; 2 upgrades; 3 hires cashier; 4 hires stock assistant; 5 toggles automatic ordering; 6 opens a branch. N twice starts a new game. Esc closes a panel.
- **Tab:** demand intelligence, R resets learning only. **M:** town map, **H:** help.

## Progression and economy

All currency is integer USD cents, displayed as dollars. Start with $120 and five units of each of three products. Prices, costs, expenses, unlock thresholds and hiring costs are defined in `scripts/economy.gd`.

| Format | Minimum day | Investment | Products |
|---|---:|---:|---|
| Street stall | 1 | — | Coffee, snacks, water |
| Small shop | 3 | $40 | + juice |
| Mini-market | 6 | $80 | + fruit |
| Supermarket | 10 | $140 | Higher demand |
| Retail chain | 15 | $240 | Opens second location |

Upgrade costs require a two-day operating reserve (calculated at the current format). New categories include six starter units as part of the investment. Each additional branch costs $100 plus the reserve, up to five total. The cashier costs $18 to hire and $3/day, the stock assistant $12 and $2.50/day. Both unlock at Small shop. The cashier handles valid orders automatically while the shop view is active; if the order cannot be served, the player must fix the issue or skip it. The assistant can buy recommended quantities at dawn while reserving one day of expenses. Staff are optional; there is no real-time pressure. Store formats increase the number of customers on the following day. The town map represents five physical locations, not five upgrade cards.

## Data and adaptation

No external services. Demand is synthetic and reproducible: a seeded RNG generates each order's product, quantity and budget from the day, format and branch. Four recurring market conditions alter product selection weights (e.g., sunny afternoons favor water). This is not a trained model or a real retail dataset.

For each resolved order, whether sold or skipped, the requested quantity is counted. The total requested units across all locations are the adaptation signal. At the end of the day:

```
forecast_next = 0.65 * forecast_previous + 0.35 * requested_units
suggested_order = max(0, ceil(forecast_next * 1.25) - stock)
```

Initial forecasts are 2 units per product per day. R in the Tab screen resets forecasts to 2 units per active location, clears last-observation display, and preserves cash, stock, staff and day. Today's already observed demand is preserved, so the next day-end can still learn from it. The table shows the previous estimate, requested units, updated estimate and recommended quantities. Automatic purchases display ordered vs suggested units and log the underlying forecast and prior stock. Requested demand includes unserved orders, preventing stockouts from automatically appearing as low demand. The forecast changes restocking decisions, not the deterministic market generator.

## State / reset

`user://retail_cozy_2d_v1.json` stores current day, cash, shelf inventory, delivery box, prices, orders and cursor, forecasts, observation counts, daily financial history, staff, auto-order flag and location count. Godot typically places this under `%APPDATA%/Godot/app_userdata/Retail Empire - Cozy Shop/` on Windows. Saving occurs after economic actions. Character position is not saved; the player respawns in the aisle. The previous project uses another save path and is not modified. Office N twice resets the entire game; Tab R resets only learning.

## Architecture and design decisions

- `main.tscn`: entry scene.
- `scripts/shop.gd`: top-down scene, input, rectangle-based movement collision, drawing, context prompts, NPC approach animation, and management overlays. No dependence on physical keyboard layout for WASD.
- `scripts/economy.gd`: pure RefCounted model for money, inventory, order generation, upgrades, demand learning and JSON persistence. It can be tested independently of the scene.
- `tests/test_economy.gd`: Godot headless test runner, no test framework installation.

The visual design separates physical work in the store from compact management panels. The office requires walking to a physical location, but analytics and the map can be opened anywhere. The dollar-cent representation avoids floating point rounding for monetary totals. Profit is sales minus cost of sold goods and daily expenses, not cash change; investments and unsold inventory use cash without being counted as operating expenses. Checkout money is credited immediately and not again at close.

## Verify

Run the game and try the following: move using WASD/arrows; bump into a shelf; collect a coffee box, try a wrong shelf, then unpack it at coffee; serve a customer; skip an order; close day; check Tab for changed forecasts; exit and relaunch; check persisted cash and inventory; reset forecasts; reach day 3 and upgrade; hire staff and toggle auto-stock. After reaching Retail chain, open further branches and check the map.

For automated checks, use a Godot executable with console/headless support. From the project directory:

```powershell
& 'C:\path\to\Godot_v4.x-stable_win64_console.exe' --headless --path . --script res://tests/test_economy.gd
```

On Linux with Godot on PATH:

```sh
godot --headless --path . --script res://tests/test_economy.gd
```

A nonzero exit code indicates a failed check. The tests cover checkout accounting, restocking, missed demand, learning/reset, upgrades, wages, automation reserve and save/load. They pass (18 checks, 0 failures) on Godot 4.3 headless. `tests/smoke.gd` additionally renders all five store tiers to PNG; the full game was checked by rendering, not by a long manual play-through, so please report any gameplay issue.

## Known limitations

Only the original shop is walkable. Branch sales are simulated at close using shared stock and pricing; branches have no individual interiors, staffing or independently learned demand. The current customer walks toward the counter and waits; other queue sprites are illustrative. No real-time shopping path through every shelf, no building placement, sound effects, or animation assets yet. The store expands visually by unlocking two shelves and changing format labels rather than growing the floorplan. Prices/demand and progression are illustrative and need playtesting. Negative cash can result from operating losses; there is no formal bankruptcy or loan mechanic. JSON save files are local, single-player, and not hardened against manual tampering or interrupted writes.

## AI history / submission

AI was used to design and generate the starter project and tests. The conversation includes older unsuccessful directions (web, desktop, 3D), which were superseded by this Godot 2D architecture. Export the actual relevant chat messages and replies in order; remove personal data, credentials and unrelated job-search discussion. This README is not a substitute for the requested AI interaction history. Include actual screenshots from a running Godot build and verify behavior before submission.


## v0.2 - art and sound pass
* Real pixel-art sprites replace the procedural shapes (shelves, counters, characters, products, rugs, wallpaper).
* Animated characters (4 directions, idle + walk) for the player, customers and staff.
* Sound effects on delivery, stocking, sales, hiring, upgrades and closing the day; background music (**P** toggles it).
* Asset credits and license notes: see `CREDITS.md`.
* `tests/smoke.gd` renders extra game states to PNGs (run with a display, not `--headless`).

## v0.3 - the shop grows with your business
* Tier 0 **Street stall**: open-air stall with a striped awning on a paved town block, concrete floor.
* Tier 1 **Small shop**: walls, windows and a wooden floor, same compact floor plan.
* Tier 2 **Mini-market**: the building opens up to the full hall (brick walls).
* Tier 3 **Supermarket**: tile floor, wall chillers and a gondola aisle.
* Tier 4 **Retail chain**: second aisle and promo stands.
* On every upgrade the layout changes, the player is moved to the new start spot and a message appears in the log.
* `tests/smoke.gd` renders all five tiers to PNGs.

## Quick review path (about 3 minutes)

1. Walk to the register (right), press **E** to sell the first customer; press **Tab** to see demand estimates.
2. Walk to the office (top right), press **E**, then **7** (demo boost) and **2** (expand). Repeat to see all five formats: stall, small shop, mini-market, supermarket, retail chain.
3. **Tab** then **R** resets only the learned demand; office **N** twice resets everything.

## Known limitations

* Adaptation changes restocking recommendations and automatic orders only; the customer generator is deterministic and does not react to it.
* Prices do not adapt automatically (manual Q/R only).
* Branches are counted and shown on the town map, but have no separate interior.
* Only the cashier and stock assistant exist as staff; customers use 5 recolored sprites.
* Balance has not been tuned by long play sessions.

## Automated checks

* `tests/test_economy.gd` - economy model (headless): 18 checks.
* `tests/playthrough.gd` - scripted play-through with real key events (needs a display): sale, restock, Tab insights, close day, demo boost, all five tiers, branch, save/load: 15 checks, all passing on Godot 4.3.
* `tests/smoke.gd` - renders every tier to PNG. Screenshots are in `docs/screenshots/`.
