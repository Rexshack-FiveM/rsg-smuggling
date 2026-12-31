# rsg-smuggling
Weapon smuggling for the RSG FiveM framework (GTA V Enhanced). A player or a gang pays a contact for a drop, fires a flare gun at a remote place, and a plane drops crates with weapons that have no serial number.

## How it works
1. The smuggler stands at McKenzie Field in Grapeseed (icon on the map). Pick one of three loads and pay in cash or from the gang bank (rsg-gangs, members who may take money out).
2. You get a flare gun and two flares, and one of 14 remote places on your map. You have 45 minutes. Any member of your gang can go.
3. Load the flare gun and fire it there. The police get an alert with a rough area, and the plane comes about one to two minutes later.
4. The crates come down on parachutes. **Everybody** can see the plane, the crates and their flares, and whoever opens a crate first keeps what is in it. Officers on duty can seize crates for a reward.
5. Keep the weapons or sell them to the buyer, who moves to another place every 90 minutes. The money is dirty money (rsg-carwash launders it). Weapons with a serial number are refused.

## Limits
- 4 drops in a real day for the whole server, 2 for a gang, 1 for a character, 2 at the same time.
- 1 officer has to be on duty to order and for the plane to come. When the plane stays away for that reason until the time runs out, the money is paid back. After a server restart, orders without an opened crate are paid back too.
- All of it is in `shared/config.lua`.

## Install
1. Put `rsg-smuggling` in `resources` and add `ensure rsg-smuggling` after `rsg-gangs` in server.cfg. The table and the two items are made automatically; `sql/rsg-smuggling.sql` can be imported by hand.
2. Needs rsg-core and rsg-inventory 2.20.0. The weapons come from rsg-weaponplant; any that are missing are left out of the crates.
3. **Update rsg-anticheat to 1.5.0 or newer first.** Older versions ban a player for firing a flare gun.
4. Optional: rsg-gangs 1.2.0 (gang bank), rsg-police, rsg-reputation, rsg-economy, rsg-target, rsg-cctv.

## Test
Staff (`rsg.admin`): `/smuggling pistols 1` gives a free order for place 1 (1 to 14; `smgs` and `rifles` too) without police or limits. `/smuggling buyer` shows the buyer on the map.

Nothing has been tested in game yet. See "To check in game" in DOCS.md.

## Discord log
Channel `smuggling`: `set rsg_webhook_smuggling "https://discord.com/api/webhooks/..."` in server.cfg (or the default `set rsg_webhook`). Logged: orders and refunds, planes, crates, sales and the staff command (`Config.LogOrders`, `LogFlights`, `LogCrates`, `LogSales`, `LogAdmin`).

## 1.0.1: fixes
- When a second plane comes, the plane and crates of the first drop no longer vanish for a moment.
- Unused code is gone.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
