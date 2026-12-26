-- Weapon smuggling. The server owns all of it: orders, limits, what is in the crates, where they are and who may open them. The plane and
-- the crates themselves are drawn by every player's own game, from the same sums (shared/flight.lua), so there is nothing to spawn or steal.
-- This file: helpers, the orders and the refunds. drops.lua: the flare, the plane and the crates. buyer.lua: selling and the staff command.
local core = exports['rsg-core']
local RES = GetCurrentResourceName()
local C = Config.Contact.pos

Smuggling = {
    ready = false,
    orders = {},   -- [id] = { id, cid, gang, kind, place, paid, source, name, till, spare, scared, staff }: paid, waiting for the flare
    drops = {},    -- [id] = a plane under way or crates on the ground, see drops.lua
    recent = {},   -- { id, cid, gang, at }: what counts for the limits of today
    kinds = {},    -- [key] = the order from the config, with only the weapons that exist
}
local S = Smuggling
local blocked, busy = {}, {}
local staffId = 0
for _, job in ipairs(Config.BlockedJobs) do blocked[job] = true end

function S.fail(err, arg) return { ok = false, err = err, arg = arg } end
function S.notify(src, key, kind, icon, ...) core:Notify(src, { description = L(key, ...), type = kind, icon = icon or 'box' }) end
function S.flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end
function S.posOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped), ped end
end
function S.int(v, min, max)
    v = math.tointeger(v)
    return v and v >= min and v <= max and v or nil
end
local function started(name) return GetResourceState(name) == 'started' end
-- Cuffed or in jail (rsg-police).
local function held(src)
    if not started('rsg-police') then return false end
    local ok, yes = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and yes == true
end
local function jobOf(src)
    local j = core:GetJob(src)
    return j and j.name or ''
end
-- With rsg-police only officers on duty count.
function S.officer(src)
    if jobOf(src) ~= Config.Police.job then return false end
    return not started('rsg-police') or exports['rsg-police']:IsOnDuty(src) == true
end
function S.isBlocked(src) return blocked[jobOf(src)] == true end
function S.enoughPolice()
    if Config.MinPolice <= 0 then return true end
    local n = 0
    for _, id in ipairs(GetPlayers()) do if S.officer(tonumber(id)) then n = n + 1 end end
    return n >= Config.MinPolice
end
function S.log(on, event, src, title, level, fields) if on then core:Log('smuggling', event, { src = src, title = title, level = level, fields = fields }) end end
function S.reputation(src, list, times, reason)
    if type(list) ~= 'table' or not started('rsg-reputation') then return end
    CreateThread(function()
        for track, points in pairs(list) do
            S.guard(function()
                if points > 0 then exports['rsg-reputation']:Add(src, track, points * times, reason)
                elseif points < 0 then exports['rsg-reputation']:Remove(src, track, -points * times, reason) end
            end)
        end
    end)
end
function S.guard(fn, ...)
    local ok, res = pcall(fn, ...)
    if not ok then print(('^1[rsg-smuggling] %s^0'):format(tostring(res))) end
    return ok, res
end
function S.gangOf(src)
    if not started('rsg-gangs') then return end
    local ok, g = pcall(function() return exports['rsg-gangs']:GetGang(src) end)
    return ok and g or nil
end

-- One request at a time for each player: some of them wait for the database.
function S.on(name, fn)
    Callback.register(name, function(src, ...)
        if not S.ready or busy[src] then return S.fail('err_wait') end
        busy[src] = true
        local ok, res = S.guard(fn, src, ...)
        busy[src] = nil
        return ok and res or S.fail('err_generic')
    end)
end

-- On their feet, alive, free and in the normal world, within reach of a place. police: officers on duty may do it too.
-- Returns what is wrong, or nil.
function S.check(src, at, range, police)
    local pos, ped = S.posOf(src)
    if not pos or not core:GetCitizenId(src) or core:IsDead(src) ~= false or GetPlayerRoutingBucket(src) ~= 0 then return S.fail('err_generic') end
    if GetVehiclePedIsIn(ped, false) ~= 0 or S.flat(pos, at) > range + 2.0 or math.abs(pos.z - at.z) > 6.0 then return S.fail('err_far') end
    if held(src) then return S.fail('err_cuffed') end
    if blocked[jobOf(src)] and not (police and S.officer(src)) then return S.fail('err_job') end
end

---------------------------------------------------------------- the orders
local function levelOk(src, need)
    if need <= 0 or not started('rsg-reputation') then return true end
    local ok, has = pcall(function() return exports['rsg-reputation']:HasLevel(src, 'street', need) end)
    return ok and has == true
end

local function midnight()
    local d = os.date('*t')
    return os.time({ year = d.year, month = d.month, day = d.day, hour = 0 })
end
-- How many drops are left today: for everybody, for this character and for their gang (nil without one).
local function left(cid, gang)
    local from, all, own, ours = midnight(), 0, 0, 0
    for i = #S.recent, 1, -1 do
        local r = S.recent[i]
        if r.at < from then table.remove(S.recent, i)
        else
            all = all + 1
            if r.cid == cid then own = own + 1 end
            if gang and r.gang == gang then ours = ours + 1 end
        end
    end
    local M = Config.Limits
    return math.max(0, M.server - all), math.max(0, M.player - own), gang and math.max(0, M.gang - ours) or nil
end
local function forget(id) for i = #S.recent, 1, -1 do if S.recent[i].id == id then table.remove(S.recent, i) end end end

function S.mayUse(o, cid, gang) return o.cid == cid or gang ~= nil and o.gang == gang.id end

-- The orders this player can fire a flare for: their own and their gang's.
local function ordersFor(src)
    local cid, g, list = core:GetCitizenId(src), S.gangOf(src), {}
    if not cid then return list end
    for _, o in pairs(S.orders) do
        if S.mayUse(o, cid, g) then list[#list + 1] = { id = o.id, kind = o.kind, place = o.place, left = math.max(0, o.till - os.time()), mine = o.cid == cid } end
    end
    table.sort(list, function(a, b) return a.left < b.left end)
    return list
end
function S.sendOrders(src) TriggerClientEvent('rsg-smuggling:client:orders', src, ordersFor(src)) end
-- Everybody an order concerns: whoever paid and the members of their gang who are here.
function S.partners(o)
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        local cid = core:GetCitizenId(id)
        if cid and S.mayUse(o, cid, o.gang ~= 0 and S.gangOf(id) or nil) then list[#list + 1] = id end
    end
    return list
end
function S.tell(o, key, kind, ...)
    for _, id in ipairs(S.partners(o)) do
        S.notify(id, key, kind, 'box', ...)
        S.sendOrders(id)
    end
end

function S.count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
function S.freePlace(place)
    local used = {}
    for _, o in pairs(S.orders) do used[o.place] = true end
    for _, d in pairs(S.drops) do used[d.place] = true end
    if place then return not used[place] and place or nil end
    local free = {}
    for i in ipairs(Config.Places) do if not used[i] then free[#free + 1] = i end end
    return #free > 0 and free[math.random(#free)] or nil
end

S.on('open', function(src)
    local bad = S.check(src, C, Config.Distance)
    if bad then return bad end
    local cid, g = core:GetCitizenId(src), S.gangOf(src)
    local all, own, ours = left(cid, g and g.id)
    local offers = {}
    for i, k in ipairs(Config.Orders) do
        offers[i] = { kind = k.key, price = math.floor(Economy.Price('fare', k.price, 'cost')), crates = k.crates, weapons = k.crates * k.guns, need = not levelOk(src, k.level) and k.level or nil }
    end
    return { ok = true, orders = ordersFor(src), offers = offers, left = all, own = own, ours = ours, gang = g and g.name or nil,
        limits = { Config.Limits.server, Config.Limits.player, Config.Limits.gang }, police = S.enoughPolice(), minutes = Config.OrderMinutes }
end)

local function need(src, name, count)
    local lack = count - (exports['rsg-inventory']:GetItemCount(src, name) or 0)
    return lack > 0 and lack or 0
end
-- The flare gun and the flares they do not have yet. False when they cannot carry them.
local function giveFlares(src)
    local F = Config.Flare
    local gun, ammo = need(src, F.gun, 1), need(src, F.ammo, F.count)
    if gun > 0 and not exports['rsg-inventory']:AddItem(src, F.gun, 1) then return false end
    if ammo > 0 and not exports['rsg-inventory']:AddItem(src, F.ammo, ammo) then
        if gun > 0 then exports['rsg-inventory']:RemoveItem(src, F.gun, 1) end
        return false
    end
    return true, gun + ammo, function() -- takes them back
        if gun > 0 then exports['rsg-inventory']:RemoveItem(src, F.gun, gun) end
        if ammo > 0 then exports['rsg-inventory']:RemoveItem(src, F.ammo, ammo) end
    end
end

-- Pays an order back. Yields, and keeps trying for a while: rsg-gangs may still be starting, or the character may be loading.
local function payBack(o)
    if o.paid <= 0 then return true end
    for _ = 1, 40 do
        if o.source == 'gang' then
            local ok, done, err = pcall(function() return exports['rsg-gangs']:BankAdd(o.gang, o.paid, 'refund:smuggling', L('gang_note')) end)
            if ok and done == true then return true end
            if ok and err == 'gone' or GetResourceState('rsg-gangs') == 'missing' then o.source = 'cash' end -- no gang any more: whoever ordered it gets the money
        end
        if o.source ~= 'gang' then
            local src
            for _, id in ipairs(GetPlayers()) do if core:GetCitizenId(tonumber(id)) == o.cid then src = tonumber(id) end end
            if src and core:AddMoney(src, 'cash', o.paid, 'refund:smuggling') then return true end
            if not src and core:OfflineMoney(o.cid, 'cash', o.paid, 'refund:smuggling') then return true end
        end
        Wait(15000)
    end
    print(('^1[rsg-smuggling] could not pay back order %d: $%d to %s %s^0'):format(o.id, o.paid, o.source == 'gang' and 'gang' or 'character', o.source == 'gang' and o.gang or o.cid))
    return false
end
-- Marks the order first, so that it can never be paid back twice.
function S.refund(o, why)
    forget(o.id)
    CreateThread(function()
        S.guard(function()
            if o.id > 0 and MySQL.update.await("UPDATE rsg_smuggling SET state = 'refunded' WHERE id = ? AND state IN ('ordered', 'flown')", { o.id }) ~= 1 then return end
            local ok = payBack(o)
            S.log(Config.LogOrders, 'refund', nil, ok and 'Smuggling order paid back' or 'Smuggling order could NOT be paid back', ok and 'info' or 'alert',
                { { name = 'Order', value = ('%s (%d)'):format(o.kind, o.id) }, { name = 'Character', value = o.cid }, { name = 'Amount', value = ('$%d %s'):format(o.paid, o.source) }, { name = 'Why', value = why } })
        end)
    end)
end
function S.setState(id, state) if id > 0 then MySQL.update('UPDATE rsg_smuggling SET state = ? WHERE id = ?', { state, id }) end end

function S.open(src, kind, place, o)
    o.kind, o.place, o.till, o.spare, o.name = kind, place, os.time() + Config.OrderMinutes * 60, true, GetPlayerName(src)
    S.orders[o.id] = o
    return o
end

local ordering = false
S.on('order', function(src, key, source)
    local bad = S.check(src, C, Config.Distance)
    if bad then return bad end
    local k = type(key) == 'string' and S.kinds[key]
    if not k or source ~= 'cash' and source ~= 'gang' then return S.fail('err_generic') end
    if ordering then return S.fail('err_wait') end
    if not levelOk(src, k.level) then return S.fail('err_level', k.level) end
    if not S.enoughPolice() then return S.fail('err_police') end
    local cid, g = core:GetCitizenId(src), S.gangOf(src)
    if source == 'gang' and not g then return S.fail('err_no_gang') end
    for _, o in pairs(S.orders) do if o.cid == cid then return S.fail('err_open') end end
    local all, own, ours = left(cid, g and g.id)
    if all <= 0 then return S.fail('err_limit_server') end
    if own <= 0 then return S.fail('err_limit_player') end
    if ours and ours <= 0 then return S.fail('err_limit_gang') end
    local place = S.freePlace()
    if S.count(S.orders) + S.count(S.drops) >= Config.Limits.open or not place then return S.fail('err_full') end
    local price = math.floor(Economy.Price('fare', k.price, 'cost'))

    ordering = true
    local ok, res = S.guard(function()
        local had, gave, undo = giveFlares(src)
        if not had then return S.fail('err_room') end
        if source == 'gang' then
            local paid, err = exports['rsg-gangs']:BankTake(src, price, 'shop:smuggling', L('gang_note'))
            if not paid then
                undo()
                return S.fail(({ err_rank = 'err_rank', err_funds = 'err_gang_bank' })[err] or 'err_generic')
            end
        elseif not core:RemoveMoney(src, 'cash', price, 'shop:smuggling') then
            undo()
            return S.fail('err_cash')
        end
        local o = { cid = cid, gang = g and g.id or 0, paid = price, source = source }
        local now = os.time()
        local saved, id = pcall(MySQL.insert.await, 'INSERT INTO rsg_smuggling (citizenid, gang, kind, paid, source, state, created) VALUES (?, ?, ?, ?, ?, ?, ?)',
            { cid, o.gang, key, price, source, 'ordered', now })
        if not saved or not id then
            staffId = staffId - 1
            o.id, o.kind = staffId, key
            undo()
            S.refund(o, 'the database did not save it')
            return S.fail('err_generic')
        end
        o.id = id
        S.recent[#S.recent + 1] = { id = id, cid = cid, gang = o.gang, at = now }
        S.open(src, key, place, o)
        S.tell(o, 'ordered', 'success')
        if gave > 0 then S.notify(src, 'got_flares', 'info', 'fire') end
        S.log(Config.LogOrders, 'order', src, 'Smuggling drop ordered', 'warn', { { name = 'Order', value = ('%s (%d)'):format(key, id) }, { name = 'Paid', value = ('$%d %s'):format(price, source) }, { name = 'Gang', value = g and g.name or '-' } })
        return { ok = true }
    end)
    ordering = false
    return ok and res or S.fail('err_generic')
end)

-- Lost the flare gun or the flares: once for each order.
S.on('flares', function(src)
    local bad = S.check(src, C, Config.Distance)
    if bad then return bad end
    local cid = core:GetCitizenId(src)
    for _, o in pairs(S.orders) do
        if o.cid == cid and o.spare then
            local ok, gave = giveFlares(src)
            if not ok then return S.fail('err_room') end
            if gave == 0 then return S.fail('err_has_flares') end
            o.spare = false
            return { ok = true }
        end
    end
    return S.fail('err_no_flares')
end)

---------------------------------------------------------------- once a second
local function tick(now)
    for id, o in pairs(S.orders) do
        if now > o.till then
            S.orders[id] = nil
            if o.scared then -- the pilot turned round because no police were on duty: not their fault
                S.tell(o, 'expired_refund', 'info')
                S.refund(o, 'no police on duty')
            else
                S.tell(o, 'expired', 'error')
                S.setState(id, 'expired')
            end
        end
    end
end

local function items()
    for name, def in pairs(Config.Items) do
        if not exports['rsg-inventory']:Items(name) then
            local ok, err = exports['rsg-inventory']:AddItemDefinition(name, def)
            print(ok and ('^2[rsg-smuggling] added the item %s^0'):format(name) or ('^1[rsg-smuggling] could not add the item %s: %s^0'):format(name, tostring(err)))
        end
    end
    local missing = {}
    for _, k in ipairs(Config.Orders) do
        local pool, total = {}, 0
        for _, w in ipairs(k.pool) do
            if exports['rsg-inventory']:Items(w.item) and w.chance > 0 then
                pool[#pool + 1] = w
                total = total + w.chance
            else missing[w.item] = true end
        end
        if total > 0 then S.kinds[k.key] = { key = k.key, price = k.price, level = k.level, crates = math.max(1, math.min(4, k.crates)), guns = k.guns, pool = pool, total = total } end
    end
    for name in pairs(missing) do print(('^3[rsg-smuggling] %s is not in rsg-inventory and is left out of the crates (rsg-weaponplant adds the weapons)^0'):format(name)) end
end

MySQL.ready(function()
    if not S.guard(function()
        if Config.AutoDatabase then MySQL.query.await((LoadResourceFile(RES, 'sql/rsg-smuggling.sql') or ''):match('CREATE TABLE.-;')) end
        for _ = 1, 60 do -- the items are read from the database by rsg-inventory, and rsg-weaponplant may still be adding its own
            if started('rsg-inventory') and next(exports['rsg-inventory']:Items() or {}) then break end
            Wait(500)
        end
        if GetResourceState('rsg-weaponplant') ~= 'missing' then
            for _ = 1, 20 do
                if exports['rsg-inventory']:Items('weapon_smg') then break end
                Wait(500)
            end
        end
        items()
        for _, r in ipairs(MySQL.query.await("SELECT id, citizenid, gang, kind, paid, source, state, created FROM rsg_smuggling WHERE created >= ? OR state IN ('ordered', 'flown', 'opened')", { midnight() }) or {}) do
            if r.state == 'ordered' or r.state == 'flown' then S.refund({ id = r.id, cid = r.citizenid, gang = r.gang, kind = r.kind, paid = r.paid, source = r.source }, 'the server restarted')
            else
                if r.state == 'opened' then S.setState(r.id, 'done') end
                if r.state ~= 'refunded' and r.created >= midnight() then S.recent[#S.recent + 1] = { id = r.id, cid = r.citizenid, gang = r.gang, at = r.created } end
            end
        end
    end) then return end
    S.ready = true
    for _, id in ipairs(GetPlayers()) do if core:GetCitizenId(tonumber(id)) then S.sendAll(tonumber(id)) end end
    while true do
        Wait(1000)
        S.guard(tick, os.time())
        S.guard(S.tickDrops)
        S.guard(S.tickBuyer)
    end
end)

---------------------------------------------------------------- coming and going
function S.sendAll(src)
    S.sendOrders(src)
    S.sendDrops(src)
    S.sendBuyer(src)
end
local helloAt = {}
RegisterNetEvent('rsg-smuggling:server:hello', function() -- the client script started
    local src, now = source, GetGameTimer()
    if helloAt[src] and now - helloAt[src] < 2000 then return end
    helloAt[src] = now
    if S.ready and core:GetCitizenId(src) then S.sendAll(src) end
end)
AddEventHandler('rsg-core:server:playerLoaded', function(src) if S.ready then S.sendAll(src) end end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src)
    S.letGo(src)
    TriggerClientEvent('rsg-smuggling:client:orders', src, {})
end)
AddEventHandler('playerDropped', function()
    S.letGo(source)
    busy[source], helloAt[source] = nil, nil
end)
function S.staffOrder() staffId = staffId - 1 return staffId end
