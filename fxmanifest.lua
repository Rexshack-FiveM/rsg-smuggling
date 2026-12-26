fx_version 'cerulean'
game 'gta5'
name 'rsg-smuggling'
author 'RexShack'
version '1.0.1'
repository 'https://github.com/Rexshack-FiveM/rsg-smuggling'
description 'RSG weapon smuggling for FiveM for GTA V Enhanced: pay for a drop, signal the plane with a flare gun, collect the crates and sell the weapons'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/locations.lua', 'shared/flight.lua' }
client_scripts { 'client/main.lua', 'client/drops.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@rsg-core/shared/economy.lua', 'server/main.lua', 'server/drops.lua', 'server/buyer.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core', 'rsg-inventory' }
