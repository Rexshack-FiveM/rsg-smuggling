-- The contact and the buyer, the page, the orders, the flare and the panel. The server decides everything that matters.
Smug = { orders = {}, busy = false }
local page, opening, panelOn = nil, false, false -- page: the person whose page is open
local loggedIn = exports['rsg-core']:GetPlayerData() ~= nil
local blips = {}                      -- contact, buyer, police and one for each order
local buyerTill = 0                   -- the buyer is on the map until this game time
local FLARE = joaat(Config.Items[Config.Flare.gun] and Config.Items[Config.Flare.gun].weapon.hash or 'WEAPON_FLAREGUN')

function Smug.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'box' }) end
function Smug.model(name)
    local hash = joaat(name)
    if not IsModelInCdimage(hash) then return end
    RequestModel(hash)
    local limit = GetGameTimer() + 8000
    while not HasModelLoaded(hash) and GetGameTimer() < limit do Wait(10) end
    return HasModelLoaded(hash) and hash or nil
end
function Smug.firstModel(list)
    for _, name in ipairs(list) do
        local hash = Smug.model(name)
        if hash then return hash end
    end
end
function Smug.useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end
function Smug.prompt(key, ...)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key, ...))
    EndTextCommandDisplayHelp(0, false, true, -1)
end
function Smug.zone(pos) return GetLabelText(GetNameOfZone(pos.x, pos.y, pos.z)) end
function Smug.blip(pos, cfg, key)
    local b = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(b, cfg.sprite)
    SetBlipColour(b, cfg.colour)
    SetBlipScale(b, cfg.scale)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandSetBlipName(b)
    return b
end
function Smug.unblip(b) if b and DoesBlipExist(b) then RemoveBlip(b) end end
local function near(pos, range)
    local me = GetEntityCoords(PlayerPedId())
    return #(vector2(me.x, me.y) - vector2(pos.x, pos.y)) < range and math.abs(me.z - pos.z) < 6.0
end

---------------------------------------------------------------- the page and the mouse
local function closePage()
    if not page then return end
    page = nil
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end
Smug.closePage = closePage
function Smug.paged() return page ~= nil end

-- Keeps push-to-talk working while the page has the mouse: the game ignores every other control meanwhile.
local function hold(who)
    page = who
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    CreateThread(function()
        while page do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true)
            if IsEntityDead(PlayerPedId()) or not near(page.pos, Config.Distance + 1.5) then closePage() end
            Wait(0)
        end
    end)
end

local function fetch(who)
    local res = Callback.await(who.call)
    if not res or not res.ok then return nil, res and res.err or 'err_generic', res and res.arg end
    res.page = who.call
    for _, o in ipairs(res.orders or {}) do o.area = Smug.zone(Config.Places[o.place].at) end
    return res
end
local function talk(who)
    local ped = PlayerPedId()
    if opening or page or Smug.busy or IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) or IsPauseMenuActive() then return end
    opening = true
    local res, err, arg = fetch(who)
    opening = false
    if not res then return Smug.notify(err, 'error', arg) end
    if who.ped then PlayPedAmbientSpeechNative(who.ped, 'GENERIC_HI', 'SPEECH_PARAMS_FORCE') end
    hold(who)
    SendNUIMessage({ action = 'open', labels = LocaleTable(), data = res })
end
local function reply(name, call, args, done)
    RegisterNUICallback(name, function(d, cb)
        if not page or type(d) ~= 'table' then return cb({ ok = false, err = 'err_generic' }) end
        local res = Callback.await(call, args(d)) or { ok = false, err = 'err_generic' }
        done(res)
        cb(res)
    end)
end
local function closeWhenOk(res) if res.ok then closePage() end end
reply('order', 'order', function(d) return d.kind, d.source end, closeWhenOk)
reply('flares', 'flares', function() end, closeWhenOk)
reply('ask', 'ask', function() end, closeWhenOk)
reply('sell', 'sell', function(d) return d.slots end, function() end)
RegisterNUICallback('close', function(_, cb) cb({}) closePage() end)

---------------------------------------------------------------- the contact and the buyer. Every game has its own copy of them
local people = {
    { call = 'open', pos = Config.Contact.pos, models = { Config.Contact.model }, target = 'target_contact', prompt = 'prompt_contact', scenario = 'WORLD_HUMAN_SMOKING' },
    { call = 'buyer', target = 'target_buyer', prompt = 'prompt_buyer', scenario = 'WORLD_HUMAN_STAND_IMPATIENT' },
}
local buyer = people[2]

local function removePerson(who)
    if not who.ped then return end
    if who.zone and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeLocalEntity(who.ped, { 'smuggling_' .. who.call }) end
    if DoesEntityExist(who.ped) then DeleteEntity(who.ped) end
    who.ped, who.zone = nil, nil
end
local function makePerson(who)
    local at = who.pos
    local model = Smug.firstModel(who.models)
    if not model or who.pos ~= at then return end -- the buyer moved while it loaded
    local ok, z = GetGroundZFor_3dCoord(at.x, at.y, at.z + 1.5, false)
    local ped = CreatePed(26, model, at.x, at.y, ok and z or at.z, at.w, false, false)
    SetModelAsNoLongerNeeded(model)
    if ped == 0 then return end
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    SetPedCanRagdoll(ped, false)
    FreezeEntityPosition(ped, true)
    TaskStartScenarioInPlace(ped, who.scenario, 0, true)
    who.ped = ped
end

CreateThread(function()
    if Config.Contact.blip then
        blips.contact = Smug.blip(Config.Contact.pos, Config.Contact.blip, 'blip_contact')
        SetBlipAsShortRange(blips.contact, true)
    end
    while true do
        local wait = 1000
        for _, who in ipairs(people) do
            if who.ped and (not loggedIn or not near(who.pos, 80.0) or not DoesEntityExist(who.ped)) then removePerson(who) end
            if loggedIn and who.pos and not who.ped and near(who.pos, 60.0) then makePerson(who) end
            if who.ped and Smug.useTarget() then
                if not who.zone then
                    who.zone = true
                    exports['rsg-target']:addLocalEntity(who.ped, { { name = 'smuggling_' .. who.call, label = L(who.target), icon = 'fa-solid fa-box', distance = Config.Distance,
                        canInteract = function() return page == nil and not Smug.busy end, onSelect = function() CreateThread(function() talk(who) end) end } })
                end
            elseif who.ped and not page and not Smug.busy and near(who.pos, Config.Distance) and not IsPedInAnyVehicle(PlayerPedId(), false) then
                wait = 0
                Smug.prompt(who.prompt)
                if IsControlJustPressed(0, 38) then CreateThread(function() talk(who) end) end
            end
        end
        if blips.buyer and GetGameTimer() > buyerTill then
            Smug.unblip(blips.buyer)
            blips.buyer = nil
        end
        Wait(wait)
    end
end)
-- A restarted rsg-target has forgotten them; the loop above adds them again.
AddEventHandler('onClientResourceStop', function(res) if res == 'rsg-target' then for _, who in ipairs(people) do who.zone = nil end end end)

local function markBuyer()
    Smug.unblip(blips.buyer)
    blips.buyer = buyer.pos and Smug.blip(buyer.pos, Config.Buyer.blip, 'blip_buyer') or nil
end
RegisterNetEvent('rsg-smuggling:client:buyer', function(at, model)
    if page == buyer then closePage() end
    removePerson(buyer)
    buyer.pos, buyer.models = Config.Buyers[at], { Config.Buyer.models[model] }
    if GetGameTimer() < buyerTill then
        markBuyer()
        Smug.notify('buyer_moved', 'info', Smug.zone(buyer.pos))
    end
end)
RegisterNetEvent('rsg-smuggling:client:showBuyer', function()
    if not buyer.pos then return end
    local fresh = GetGameTimer() > buyerTill
    buyerTill = GetGameTimer() + Config.Buyer.blipMinutes * 60000
    markBuyer()
    if fresh then Smug.notify('buyer_at', 'info', Smug.zone(buyer.pos)) end
end)

---------------------------------------------------------------- the orders and the flare
local function dropOrderBlips()
    for key, b in pairs(blips) do
        if type(key) == 'number' then
            Smug.unblip(b)
            blips[key] = nil
        end
    end
end
RegisterNetEvent('rsg-smuggling:client:orders', function(list)
    local had = {}
    for _, o in ipairs(Smug.orders) do had[o.id] = true end
    dropOrderBlips()
    Smug.orders = list or {}
    for _, o in ipairs(Smug.orders) do
        o.till = GetGameTimer() + o.left * 1000
        local at = Config.Places[o.place].at
        blips[o.id] = Smug.blip(at, { sprite = 501, colour = 47, scale = 0.9 }, 'blip_place')
        if o.mine and not had[o.id] then SetNewWaypoint(at.x, at.y) end
    end
end)

CreateThread(function()
    local asked = 0
    while true do
        local wait = 1000
        if #Smug.orders > 0 then
            local me = PlayerPedId()
            if GetSelectedPedWeapon(me) == FLARE then
                wait = 0
                if IsPedShooting(me) and GetGameTimer() - asked > 1500 then
                    asked = GetGameTimer()
                    CreateThread(function()
                        local res = Callback.await('flare')
                        if not res or not res.ok then Smug.notify(res and res.err or 'err_generic', 'error') end
                    end)
                end
            else wait = 250 end
        end
        Wait(wait)
    end
end)

RegisterNetEvent('rsg-smuggling:client:police', function(pos)
    exports['rsg-core']:Notify({ description = L('police_alert', Smug.zone(pos)), type = 'warn', icon = 'shield' })
    local cfg = Config.Police.blip
    if not cfg then return end
    Smug.unblip(blips.police)
    local b = AddBlipForRadius(pos.x, pos.y, pos.z, cfg.radius)
    SetBlipColour(b, cfg.colour)
    SetBlipAlpha(b, cfg.alpha)
    blips.police = b
    SetTimeout(cfg.seconds * 1000, function()
        if blips.police ~= b then return end
        Smug.unblip(b)
        blips.police = nil
    end)
end)

---------------------------------------------------------------- panel
local function clock(ms)
    local s = math.max(0, ms // 1000)
    return ('%d:%02d'):format(s // 60, s % 60)
end
local function panel()
    local d = not page and not IsPauseMenuActive() and Smug.mine() or nil
    local o = not d and not page and not IsPauseMenuActive() and Smug.orders[1] or nil
    if not d and not o then
        if panelOn then SendNUIMessage({ action = 'hide' }) panelOn = false end
        return
    end
    panelOn = true
    local msg = { action = 'panel', position = Config.PanelPosition, title = L('panel_title') }
    if o then
        local at = Config.Places[o.place].at
        msg.status = L(near(vector3(at.x, at.y, GetEntityCoords(PlayerPedId()).z), Config.Radius) and 'stage_fire' or 'stage_go')
        msg.rows = { { L('panel_place'), Smug.zone(at) }, { L('panel_time'), clock(o.till - GetGameTimer()) } }
    else
        msg.status = L(d.landed and 'stage_crates' or 'stage_plane')
        msg.rows = { { L('panel_place'), Smug.zone(Config.Places[d.place].at) }, { L('panel_crates'), tostring(d.count) }, { L(d.landed and 'panel_time' or 'panel_drop'), clock(d.time) } }
    end
    SendNUIMessage(msg)
end
CreateThread(function()
    while true do
        Wait(500)
        if #Smug.orders > 0 or panelOn or next(Smug.drops) then panel() end
    end
end)

---------------------------------------------------------------- coming and going
CreateThread(function()
    Wait(500)
    TriggerServerEvent('rsg-smuggling:server:hello')
end)
local function clean()
    closePage()
    for _, who in ipairs(people) do removePerson(who) end
    dropOrderBlips()
    Smug.orders, buyerTill = {}, 0
    for _, key in ipairs({ 'buyer', 'police' }) do
        Smug.unblip(blips[key])
        blips[key] = nil
    end
    Smug.clearDrops()
end
AddEventHandler('rsg-core:client:dataChanged', function(data)
    local was = loggedIn
    loggedIn = data ~= nil and data ~= false
    if was and not loggedIn then clean() end
end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    clean()
    Smug.unblip(blips.contact)
end)
