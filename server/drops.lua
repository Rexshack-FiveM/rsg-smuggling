-- From the flare to the empty crates.
local core = exports['rsg-core']
local S = Smuggling
local P = Config.Police
local BATCH = 'rsg-smuggling:client:'

-- What is in one crate.
local function fill(k)
    local list = {}
    for _ = 1, k.guns do
        local roll = math.random() * k.total
        for i, w in ipairs(k.pool) do
            roll = roll - w.chance
            if roll < 0 or i == #k.pool then
                list[#list + 1] = { name = w.item, count = 1, metadata = { filed = true } } -- no serial number to trace
                local a = Config.Ammo[w.item]
                if a and exports['rsg-inventory']:Items(a[1]) then list[#list + 1] = { name = a[1], count = a[2] } end
                break
            end
        end
    end
    return list
end

local function elapsed(d) return GetGameTimer() - d.start end
local function view(d)
    local crates = {}
    for n, c in ipairs(d.crates) do crates[n] = { spot = c.spot, gone = c.gone or nil } end
    return { id = d.id, place = d.place, elapsed = elapsed(d), crates = crates }
end
function S.sendDrops(src)
    local cid, g, list = core:GetCitizenId(src), S.gangOf(src), {}
    for _, d in pairs(S.drops) do
        local v = view(d)
        v.mine = cid ~= nil and S.mayUse(d.order, cid, g) or nil
        list[#list + 1] = v
    end
    TriggerClientEvent(BATCH .. 'drops', src, list)
end

local function alert(place)
    if not P.alert then return end
    local at = Config.Places[place].at
    local a, r = math.random() * 2 * math.pi, math.random() * P.offset
    local pos = vector3(at.x + math.cos(a) * r, at.y + math.sin(a) * r, at.z)
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if S.officer(id) then TriggerClientEvent(BATCH .. 'police', id, pos) end
    end
end

function S.launch(o)
    local k, crates = S.kinds[o.kind], {}
    local order = { 1, 2, 3, 4 }
    for i = 4, 2, -1 do local j = math.random(i) order[i], order[j] = order[j], order[i] end
    for n = 1, k.crates do crates[n] = { spot = order[n], items = fill(k) } end
    local d = { id = o.id, order = o, place = o.place, start = GetGameTimer(), plan = Flight.plan(o.place), crates = crates }
    local _, down = Flight.drop(d.plan, k.crates)
    d.stop = down + Config.Crate.minutes * 60000
    S.drops[d.id] = d
    for _, id in ipairs(GetPlayers()) do S.sendDrops(tonumber(id)) end
    return d
end

-- The client says it fired. The place, the order and the gun in their hand are checked here.
S.on('flare', function(src)
    local pos = S.posOf(src)
    local cid = core:GetCitizenId(src)
    if not pos or not cid or core:IsDead(src) ~= false or GetPlayerRoutingBucket(src) ~= 0 then return S.fail('err_generic') end
    local gun = exports['rsg-inventory']:GetCurrentWeapon(src)
    if not gun or gun.name ~= Config.Flare.gun then return S.fail('err_generic') end
    local g = S.gangOf(src)
    for id, o in pairs(S.orders) do
        if S.mayUse(o, cid, g) and S.flat(pos, Config.Places[o.place].at) <= Config.Radius + 5.0 then
            if not o.staff and not S.enoughPolice() then
                o.scared = true
                return S.fail('err_scared')
            end
            S.orders[id] = nil
            S.setState(id, 'flown')
            S.launch(o)
            S.tell(o, 'plane_coming', 'success')
            alert(o.place)
            S.log(Config.LogFlights, 'flight', src, 'Smuggler plane called in', 'warn', { { name = 'Order', value = ('%s (%d)'):format(o.kind, id) }, { name = 'Place', value = tostring(o.place) } })
            return { ok = true }
        end
    end
    return S.fail('err_no_order')
end)

---------------------------------------------------------------- the crates
local function crateOf(id, n)
    local d = S.drops[math.tointeger(id) or 0]
    n = math.tointeger(n)
    local c = d and n and d.crates[n]
    if not c or c.gone then return end
    local _, down = Flight.drop(d.plan, n)
    if elapsed(d) < down then return end
    return d, c, n
end
local function spotOf(d, c) return Config.Places[d.place].spots[c.spot] end
function S.letGo(src) for _, d in pairs(S.drops) do for _, c in ipairs(d.crates) do if c.by == src then c.by = nil end end end end

S.on('crateOpen', function(src, id, n)
    local d, c = crateOf(id, n)
    if not d then return S.fail('err_gone') end
    local bad = S.check(src, spotOf(d, c), Config.Reach, true)
    if bad then return bad end
    local now = GetGameTimer()
    if c.by and c.by ~= src and now - c.at < (Config.Crate.seconds + 5) * 1000 then return S.fail('err_busy') end
    S.letGo(src)
    c.by, c.at = src, now
    return { ok = true, seconds = Config.Crate.seconds, police = S.officer(src) }
end)
S.on('crateStop', function(src) S.letGo(src) return { ok = true } end)

local function over(d)
    S.drops[d.id] = nil
    S.setState(d.id, 'done')
    TriggerClientEvent(BATCH .. 'over', -1, d.id)
end
local function empty(d, c, n)
    c.gone = true
    TriggerClientEvent(BATCH .. 'gone', -1, d.id, n)
    for _, x in ipairs(d.crates) do if not x.gone then return end end
    over(d)
end

S.on('crateTake', function(src, id, n)
    local d, c, i = crateOf(id, n)
    if not d then return S.fail('err_gone') end
    if c.by ~= src or GetGameTimer() - c.at < Config.Crate.seconds * 1000 - 300 then return S.fail('err_generic') end
    c.by = nil
    local bad = S.check(src, spotOf(d, c), Config.Reach, true)
    if bad then return bad end
    if not d.touched then
        d.touched = true
        S.setState(d.id, 'opened') -- from now on a restart does not pay the order back
    end
    if S.officer(src) then
        c.items = {}
        empty(d, c, i)
        local sum = math.floor(Economy.Price('fare', P.seize))
        if sum > 0 and core:AddMoney(src, 'bank', sum, 'job:police') then S.notify(src, 'seized', 'success', 'shield', sum) end
        S.reputation(src, P.reputation, 1, 'job_police')
        S.log(Config.LogCrates, 'seized', src, 'Smuggled crate seized', 'success', { { name = 'Order', value = ('%s (%d)'):format(d.order.kind, d.id) } })
        return { ok = true }
    end
    local stay, got, names = {}, 0, {}
    local items = c.items
    c.items = {} -- nothing can be handed out twice, whatever happens below
    for _, it in ipairs(items) do
        local ok, done = pcall(function() return exports['rsg-inventory']:AddItem(src, it.name, it.count, it.metadata) end)
        if ok and done == true then
            got = got + 1
            names[#names + 1] = ('%dx %s'):format(it.count, it.name)
        else stay[#stay + 1] = it end
    end
    c.items = stay
    if got == 0 then return S.fail('err_room') end
    local mine = S.mayUse(d.order, core:GetCitizenId(src), S.gangOf(src))
    S.log(Config.LogCrates, 'crate', src, mine and 'Smuggled crate opened' or 'Smuggled crate stolen', 'warn', { { name = 'Order', value = ('%s (%d), %s'):format(d.order.kind, d.id, d.order.cid) }, { name = 'Taken', value = table.concat(names, ', ') } })
    if #stay == 0 then empty(d, c, i) end
    S.notify(src, #stay > 0 and 'crate_part' or 'crate_taken', #stay > 0 and 'info' or 'success')
    S.showBuyer(src)
    return { ok = true }
end)

function S.tickDrops()
    for _, d in pairs(S.drops) do
        if elapsed(d) > d.stop then
            S.tell(d.order, 'crates_gone', 'info')
            over(d)
        end
    end
end

exports('GetDrops', function() -- { { id, place, coords, crates } }: planes under way and crates on the ground
    local list = {}
    for _, d in pairs(S.drops) do
        local n = 0
        for _, c in ipairs(d.crates) do if not c.gone then n = n + 1 end end
        list[#list + 1] = { id = d.id, place = d.place, coords = Config.Places[d.place].at, crates = n }
    end
    return list
end)
