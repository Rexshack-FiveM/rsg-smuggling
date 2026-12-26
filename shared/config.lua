Config = {}

Config.AutoDatabase = true   -- create the table on start (false: import sql/rsg-smuggling.sql yourself)
Config.UseTarget = true      -- rsg-target for the contact, the crates and the buyer; without it a prompt and the E key are used
Config.Distance = 2.5        -- metres from the contact and the buyer
Config.Reach = 3.0           -- metres from the middle of a crate

-- Who takes the orders: at the McKenzie Field hangar, as in the game.
Config.Contact = { pos = vector4(2116.57, 4763.28, 40.16, 25.0), model = 'g_m_m_armboss_01', blip = { sprite = 90, colour = 47, scale = 0.8 } } -- blip: false for none

-- What can be ordered. Every crate holds `guns` weapons, drawn from `pool`, and one box of ammunition for each.
--   price   what the contact wants, in cash or from the gang bank
--   level   Street level needed (rsg-reputation; 0: none, also when it does not run)
--   crates  2 to 4
--   pool    chance: how often a weapon is drawn, compared with the others. Weapons that are not in rsg-inventory are left out
Config.Orders = {
    { key = 'pistols', price = 2000, level = 0, crates = 2, guns = 2, pool = {
        { item = 'weapon_vintagepistol', chance = 30 }, { item = 'weapon_combatpistol', chance = 30 }, { item = 'weapon_heavypistol', chance = 25 },
        { item = 'weapon_pistol50', chance = 10 }, { item = 'weapon_revolver', chance = 5 } } },
    { key = 'smgs', price = 3500, level = 1, crates = 2, guns = 2, pool = {
        { item = 'weapon_microsmg', chance = 35 }, { item = 'weapon_dbshotgun', chance = 20 }, { item = 'weapon_pumpshotgun', chance = 25 }, { item = 'weapon_smg', chance = 20 } } },
    { key = 'rifles', price = 8000, level = 2, crates = 3, guns = 2, pool = {
        { item = 'weapon_smg', chance = 20 }, { item = 'weapon_compactrifle', chance = 40 }, { item = 'weapon_assaultrifle', chance = 25 }, { item = 'weapon_carbinerifle', chance = 15 } } },
}

-- What the buyer pays for a weapon without a serial number, in good condition. A worn one brings less. rsg-economy's fare multiplier is applied.
-- Anything that has a serial number is refused, so weapons from a shop or the plant cannot be sold here.
Config.Prices = {
    weapon_vintagepistol = 650, weapon_combatpistol = 750, weapon_heavypistol = 950, weapon_pistol50 = 1300, weapon_revolver = 1400,
    weapon_microsmg = 1300, weapon_dbshotgun = 1350, weapon_pumpshotgun = 1500, weapon_smg = 1600,
    weapon_compactrifle = 1900, weapon_carbinerifle = 2100, weapon_assaultrifle = 2200,
}
Config.WornPrice = 0.3       -- the least part of the price for a worn out weapon
Config.PayTo = 'cash'        -- 'cash' or 'bank'. The ledger reason starts with crime:, so rsg-core pays it as dirty money

-- The box of ammunition that comes with each weapon.
Config.Ammo = {
    weapon_vintagepistol = { 'ammo_9', 21 }, weapon_combatpistol = { 'ammo_9', 24 }, weapon_heavypistol = { 'ammo_45', 18 }, weapon_pistol50 = { 'ammo_45', 18 },
    weapon_revolver = { 'ammo_45', 12 }, weapon_microsmg = { 'ammo_9', 32 }, weapon_dbshotgun = { 'ammo_shell', 8 }, weapon_pumpshotgun = { 'ammo_shell', 12 },
    weapon_smg = { 'ammo_9', 60 }, weapon_compactrifle = { 'ammo_rifle', 30 }, weapon_assaultrifle = { 'ammo_rifle', 30 }, weapon_carbinerifle = { 'ammo_556', 30 },
}

-- How many drops there are. Days are real days, by the clock of the server, and are remembered after a restart.
Config.Limits = {
    server = 4,              -- all players together, so that the weapons plant stays the main source
    gang = 2,                -- members of one gang together
    player = 1,              -- one character
    open = 2,                -- orders and planes at the same time
}
Config.MinPolice = 1         -- officers on duty (rsg-police) needed to order, and for the plane to come (0: none)
Config.BlockedJobs = { 'police', 'ambulance', 'fire' } -- whoever is working one of these cannot order, take crates or sell
Config.OrderMinutes = 45     -- to get to the place and fire the flare. After that the money is lost

-- The flare gun. The contact hands it over with the order. Added to the items when missing.
Config.Flare = { gun = 'weapon_flaregun', ammo = 'ammo_flare', count = 2 }
Config.Items = {
    weapon_flaregun = { label = 'Flare gun', weight = 400, stack = 1, description = 'Fires a bright signal into the air.', weapon = { hash = 'WEAPON_FLAREGUN', ammo = 'ammo_flare', clip = 1, wear = 1.0 } },
    ammo_flare = { label = 'Signal flare', weight = 40, stack = 10, description = 'For a flare gun.' },
}
Config.Radius = 80.0         -- metres from the middle of the place at which the pilot sees the flare

-- The plane. Every game shows its own copy at the same place, so nobody can shoot it down or steal it.
Config.Plane = {
    models = { 'titan2', 'velum' }, -- the first one the game knows. Must not be in rsg-anticheat's BlockedModels
    wait = 20,               -- seconds after the flare
    speed = 55.0,            -- metres per second
    height = 110.0,          -- metres above the place when it drops the crates
    leave = 45,              -- seconds it can be seen flying away
    range = 2500.0,          -- metres at which players see it
}
Config.Crate = {
    models = { 'm24_2_prop_m42_weaponcrate_02a', 'ex_prop_adv_case_sm', 'prop_box_ammo02a' },
    fall = 28,               -- seconds under the parachute
    seconds = 8,             -- to open one
    minutes = 15,            -- they lie there this long
    smoke = true,            -- a burning flare beside each one
    blip = { sprite = 478, colour = 47, scale = 0.8 }, -- only for whoever ordered it, and their gang
}

-- The buyer moves to another place after this many minutes, when nobody is with them.
Config.Buyer = { models = { 'g_m_m_armlieut_01', 'g_m_m_chicold_01', 'g_m_y_mexgoon_02' }, minutes = 90, blip = { sprite = 110, colour = 47, scale = 0.9 }, blipMinutes = 30 }

Config.Police = {
    job = 'police',
    alert = true,            -- tell them when a plane is called in
    offset = 150,            -- the circle on their map is this many metres off at most ...
    blip = { colour = 47, alpha = 110, radius = 300.0, seconds = 600 }, -- ... and this big. false for none
    seize = 150,             -- dollars for an officer on duty for each crate they seize, to the bank (fare multiplier applied)
    reputation = { citizen = 2, law = 2 }, -- for each crate; false for none
}

-- Reputation for each weapon sold (needs rsg-reputation): points per track. Negative numbers take reputation away. false for none.
Config.Reputation = { street = 1, citizen = -1 }

Config.PanelPosition = 'right' -- the on-screen panel: 'right', 'left', 'top-left' or 'top'

Config.Ace = 'rsg.admin'     -- permission for the staff command
Config.TestCommand = 'smuggling' -- /smuggling <pistols|smgs|rifles> [place], /smuggling buyer (false for none)

-- Discord log (rsg-core webhook channel "smuggling").
Config.LogOrders = true      -- paid orders and refunds
Config.LogFlights = true     -- a plane was called in
Config.LogCrates = true      -- crates opened and seized
Config.LogSales = true
Config.LogAdmin = true       -- the staff command
