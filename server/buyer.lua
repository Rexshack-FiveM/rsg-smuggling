-- The buyer, who only takes weapons without a serial number, and the staff command.
local core = exports['rsg-core']
local S = Smuggling
local B = Config.Buyer
local at, model, since = math.random(#Config.Buyers), 1, os.time()

function S.sendBuyer(src) TriggerClientEvent('rsg-smuggling:client:buyer', src, at, model) end
-- Puts the buyer on this player's map for a while.
function S.showBuyer(src) TriggerClientEvent('rsg-smuggling:client:showBuyer', src) end

function S.tickBuyer()
    if os.time() - since < B.minutes * 60 or #Config.Buyers < 2 then return end
    for _, id in ipairs(GetPlayers()) do
        local pos = S.posOf(tonumber(id))
        if pos and S.flat(pos, Config.Buyers[at]) < 80.0 then return end
    end
    local to = math.random(#Config.Buyers - 1)
    at = to >= at and to + 1 or to
    model, since = math.random(#B.models), os.time()
    S.sendBuyer(-1)
end

local function worth(name, durability)
    local base = Config.Prices[name]
    return base and math.floor(Economy.Price('fare', math.floor(base * math.max(Config.WornPrice, math.min(1.0, (durability or 100) / 100))))) or nil
end
local function filed(it) return it and Config.Prices[it.name] and type(it.metadata) == 'table' and it.metadata.filed == true end

S.on('ask', function(src) -- the contact tells where the buyer is
    local bad = S.check(src, Config.Contact.pos, Config.Distance)
    if bad then return bad end
    S.showBuyer(src)
    return { ok = true }
end)

local function stock(src)
    local list = {}
    for name in pairs(Config.Prices) do
        for _, slot in ipairs(exports['rsg-inventory']:GetSlotsWithItem(src, name) or {}) do
            local it = exports['rsg-inventory']:GetSlot(src, slot)
            local def = exports['rsg-inventory']:Items(name)
            if filed(it) then list[#list + 1] = { slot = slot, name = name, label = def and def.label or name, state = math.floor(it.durability or 100), price = worth(name, it.durability) } end
        end
    end
    table.sort(list, function(a, b) return a.slot < b.slot end)
    return list
end

S.on('buyer', function(src)
    local bad = S.check(src, Config.Buyers[at], Config.Distance)
    if bad then return bad end
    return { ok = true, stock = stock(src) }
end)

S.on('sell', function(src, picks)
    local bad = S.check(src, Config.Buyers[at], Config.Distance)
    if bad then return bad end
    if type(picks) ~= 'table' or #picks == 0 or #picks > 100 then return S.fail('err_generic') end
    local seen, sold, sum = {}, {}, 0
    for i = 1, #picks do
        local slot = S.int(picks[i], 1, 1000)
        local it = slot and not seen[slot] and exports['rsg-inventory']:GetSlot(src, slot)
        if it and filed(it) then
            seen[slot] = true
            local price = worth(it.name, it.durability)
            if exports['rsg-inventory']:RemoveItem(src, it.name, 1, nil, slot) then
                sold[#sold + 1] = it
                sum = sum + price
            end
        end
    end
    if #sold == 0 then return S.fail('err_nothing') end
    if not core:AddMoney(src, Config.PayTo, sum, 'crime:smuggling') then
        for _, it in ipairs(sold) do exports['rsg-inventory']:AddItem(src, it.name, 1, it.metadata) end
        return S.fail('err_generic')
    end
    S.notify(src, 'sold', 'success', 'money', #sold, sum)
    S.reputation(src, Config.Reputation, #sold, 'crime_smuggling')
    local names = {}
    for i, it in ipairs(sold) do names[i] = it.name end
    S.log(Config.LogSales, 'sale', src, 'Smuggled weapons sold', 'warn', { { name = 'Weapons', value = table.concat(names, ', ') }, { name = 'Paid', value = '$' .. sum } })
    return { ok = true, stock = stock(src) }
end)

-- Staff: /smuggling <kind> [place], /smuggling buyer
if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src == 0 then return print('Use this command in game.') end
        if not IsPlayerAceAllowed(src, Config.Ace) then return S.notify(src, 'err_access', 'error') end
        local cid = core:GetCitizenId(src)
        if not S.ready or not cid then return S.notify(src, 'err_generic', 'error') end
        if args[1] == 'buyer' then return S.showBuyer(src) end
        local want = args[2] and S.int(tonumber(args[2]), 1, #Config.Places)
        local place = (want or not args[2]) and S.freePlace(want or nil)
        if not S.kinds[args[1] or ''] or not place then return S.notify(src, 'usage', 'info', 'info', Config.TestCommand, #Config.Places) end
        for id, o in pairs(S.orders) do if o.staff and o.cid == cid then S.orders[id] = nil end end -- the one before
        local o = S.open(src, args[1], place, { id = S.staffOrder(), cid = cid, gang = 0, paid = 0, source = 'cash', staff = true })
        for name, count in pairs({ [Config.Flare.gun] = 1, [Config.Flare.ammo] = Config.Flare.count }) do
            local lack = count - (exports['rsg-inventory']:GetItemCount(src, name) or 0)
            if lack > 0 then exports['rsg-inventory']:AddItem(src, name, lack) end
        end
        S.tell(o, 'staff_order', 'success', place)
        S.log(Config.LogAdmin, 'admin', src, 'Smuggling drop given by staff', 'admin', { { name = 'Order', value = o.kind }, { name = 'Place', value = tostring(place) } })
    end, false)
end
