# rsg-smuggling: technical notes

## Loads and prices
| Load | Price | Street level | Crates | Weapons | Average worth |
|---|---|---|---|---|---|
| `pistols` | $2,000 | 0 | 2 | 4 | about $3,430 |
| `smgs` | $3,500 | 1 | 2 | 4 | about $5,680 |
| `rifles` | $8,000 | 2 | 3 | 6 | about $11,670 |

`Config.Orders` holds the loads and the chance of every weapon, `Config.Prices` what the buyer pays, `Config.Ammo` the ammunition that comes with each weapon. A worn weapon brings less, down to `Config.WornPrice` of its price. The cost of a load and the buyer's prices follow the fare multiplier of rsg-economy.

## Items
Added when missing: `weapon_flaregun` (400 g) and `ammo_flare` (40 g, stack 10). The contact hands out what is missing with an order, and once more for each order when it was lost.

## Weapons without a serial number
Weapons from the crates have `metadata.filed = true`. rsg-inventory shows "Filed off" in place of the number, and rsg-weaponplant has no record of them. The buyer only takes weapons with this mark, so weapons from shops and the plant cannot be sold there.

## The plane and the crates
- They are not network entities. The server sends the place and the time since the flare; `shared/flight.lua` gives the position at any moment, on the server and in every game. There is nothing for a cheater to spawn, move or delete, and the plane cannot be shot down.
- The plane is a Titan (`titan2`), or a Velum when the game does not know it. Models must not be in `BlockedModels` of rsg-anticheat.
- The contents of a crate are drawn on the server and never sent to players.
- The server checks position, routing bucket, death, handcuffs, job, opening time and that one person opens a crate at a time. What does not fit in the bag stays in the crate.

## Where the places come from
- Drop zones, crate spots and flight directions: the game's own crate drop event (`am_crate_drop.c`).
- Buyers: places the game uses for weapon deliveries (`gb_gunrunning.c`). Contact: McKenzie Field (`gb_smuggler.c`).
- The script of the Agents of Sabotage smuggling job (`fm_content_arms_trafficking.c`) gave the idea and the crate model. Its own drop zones are not in the script: they come from Rockstar's servers.

## Database
`rsg_smuggling`: one row for each paid order. `state` is `ordered`, `flown` (plane called in), `opened` (first crate opened), `done`, `expired` or `refunded`. Refunded orders do not count for the limits. An order is marked as refunded before the money is paid, so it cannot be paid twice.

## Money
Ledger reasons: `shop:smuggling` (an order), `refund:smuggling`, `crime:smuggling` (weapons sold; rsg-core pays it as dirty money), `job:police` (a seized crate, $150).

## Reputation
1 `street` point up and 1 `citizen` point down for each weapon sold (`crime_smuggling`). 2 `citizen` and 2 `law` points for a seized crate (`job_police`).

## Exports (server)
`GetDrops()`: list of `{ id, place, coords, crates }` for planes under way and crates on the ground.

## To check in game
- Where the contact and the eight buyers stand and which way they face (the direction is an estimate).
- The flight of the plane over hills, its propellers and its sound.
- Where the crates land, the parachutes and the flares beside the crates.
- Loading and firing the flare gun with a player who is not staff: rsg-anticheat never checks staff.

Tested outside the game: the server files with the real rsg-inventory, rsg-gangs and rsg-anticheat on a MariaDB database, the client files with stand-ins for the game, and the page in a browser.

## Languages
`locales/`: en, de, el, es, fr, ja, nl, pl, pt-br, ro (`setr rsg_locale`).

## 1.0.1: fixes
- When a second plane comes, the plane and crates of the first drop no longer vanish for a moment.
- Unused code is gone.
