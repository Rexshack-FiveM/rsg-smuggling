-- The plane, the parachutes and the crates, drawn by this game alone from the time since the flare (shared/flight.lua), and opening a crate.
local drops = {}  -- [id] = { id, place, t0, plan, mine, crates = { { spot, gone, obj, chute, fx, blip, sound, settled, zone } }, veh }
Smug.drops = drops
local FX, SEE = 'core', 400.0
local C, P = Config.Crate, Config.Plane

local function spotOf(d, c) return Config.Places[d.place].spots[c.spot] end
local function drop(e) if e and DoesEntityExist(e) then DeleteEntity(e) end end

local function forgetCrate(c)
    if c.zone and GetResourceState('rsg-target') == 'started' and c.obj and DoesEntityExist(c.obj) then exports['rsg-target']:removeLocalEntity(c.obj, { 'smuggling_crate' }) end
    c.zone = nil
    drop(c.obj)
    drop(c.chute)
    if c.fx then StopParticleFxLooped(c.fx, false) end
    if c.sound then
        StopSound(c.sound)
        ReleaseSoundId(c.sound)
    end
    c.obj, c.chute, c.fx, c.sound, c.settled = nil, nil, nil, nil, nil
end
local function forgetDrop(d)
    for _, c in ipairs(d.crates) do
        forgetCrate(c)
        Smug.unblip(c.blip)
    end
    drop(d.veh)
    d.veh = nil
    drops[d.id] = nil
end
function Smug.clearDrops()
    local list = {}
    for _, d in pairs(drops) do list[#list + 1] = d end
    for _, d in ipairs(list) do forgetDrop(d) end
end

RegisterNetEvent('rsg-smuggling:client:drops', function(list)
    -- Every new drop sends the whole list. What is on the screen already stays, so that it does not vanish for a moment.
    local new = {}
    for _, d in ipairs(list or {}) do new[d.id] = d end
    local old = {}
    for id, d in pairs(drops) do if not new[id] or new[id].mine ~= d.mine then old[#old + 1] = d end end
    for _, d in ipairs(old) do forgetDrop(d) end
    for id, d in pairs(new) do
        if not drops[id] then
            d.t0, d.plan = GetGameTimer() - d.elapsed, Flight.plan(d.place)
            drops[id] = d
        end
    end
end)
RegisterNetEvent('rsg-smuggling:client:gone', function(id, n)
    local c = drops[id] and drops[id].crates[n]
    if not c then return end
    c.gone = true
    forgetCrate(c)
    Smug.unblip(c.blip)
    c.blip = nil
end)
RegisterNetEvent('rsg-smuggling:client:over', function(id) if drops[id] then forgetDrop(drops[id]) end end)

-- For the panel: the newest drop of this player or their gang.
function Smug.mine()
    local best
    for _, d in pairs(drops) do if d.mine and (not best or d.t0 > best.t0) then best = d end end
    if not best then return end
    local t, count = GetGameTimer() - best.t0, 0
    for _, c in ipairs(best.crates) do if not c.gone then count = count + 1 end end
    local _, down = Flight.drop(best.plan, #best.crates)
    local landed = t >= down
    return { place = best.place, count = count, landed = landed, time = landed and down + C.minutes * 60000 - t or down - t }
end

---------------------------------------------------------------- the plane
local loading = false
local function makePlane(d, pos)
    if loading then return end
    loading = true
    CreateThread(function()
        local model = Smug.firstModel(P.models)
        loading = false
        if not model or drops[d.id] ~= d or d.veh then return end
        local veh = CreateVehicle(model, pos.x, pos.y, pos.z, 0.0, false, false)
        SetModelAsNoLongerNeeded(model)
        if veh == 0 then return end
        SetEntityAsMissionEntity(veh, true, true)
        SetEntityCollision(veh, false, false)
        SetEntityInvincible(veh, true)
        SetVehicleEngineOn(veh, true, true, false)
        SetHeliBladesFullSpeed(veh)
        ControlLandingGear(veh, 3)
        SetVehicleLights(veh, 2)
        SetEntityLodDist(veh, 3000)
        SetVehicleDoorsLocked(veh, 2)
        d.veh = veh
    end)
end

-- Returns true while the plane has to be moved every frame.
local function plane(d, t, me)
    local pos = Flight.plane(d.plan, t)
    if not pos or #(me - pos) > P.range then
        drop(d.veh)
        d.veh = nil
        return false
    end
    if not d.veh or not DoesEntityExist(d.veh) then
        d.veh = nil
        makePlane(d, pos)
        return true
    end
    local ahead = Flight.plane(d.plan, t + 50) or pos
    local v = (ahead - pos) * 20.0
    local level = math.sqrt(v.x * v.x + v.y * v.y)
    SetEntityCoordsNoOffset(d.veh, pos.x, pos.y, pos.z, false, false, false)
    if level > 1.0 then SetEntityRotation(d.veh, math.deg(math.atan(v.z, level)), 0.0, GetHeadingFromVector_2d(v.x, v.y), 2, true) end
    SetEntityVelocity(d.veh, v.x, v.y, v.z)
    return true
end

---------------------------------------------------------------- the crates
local making = {}
local function makeCrate(d, c, pos, falling)
    if making[c] then return end
    making[c] = true
    CreateThread(function()
        local model = Smug.firstModel(C.models)
        local cloth = falling and Smug.model('p_cargo_chute_s') or nil
        making[c] = nil
        if not model or drops[d.id] ~= d or c.gone or c.obj then return end
        local spot = spotOf(d, c)
        c.obj = CreateObjectNoOffset(model, pos.x, pos.y, pos.z, false, false, false)
        SetEntityHeading(c.obj, spot.w)
        FreezeEntityPosition(c.obj, true)
        SetEntityInvincible(c.obj, true)
        SetEntityLodDist(c.obj, 600)
        SetModelAsNoLongerNeeded(model)
        if cloth then
            c.chute = CreateObjectNoOffset(cloth, pos.x, pos.y, pos.z, false, false, false)
            SetEntityCollision(c.chute, false, false)
            SetEntityLodDist(c.chute, 600)
            AttachEntityToEntity(c.chute, c.obj, 0, 0.0, 0.0, 0.1, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
            SetModelAsNoLongerNeeded(cloth)
        end
    end)
end
local function smoke(c)
    if c.fx or not C.smoke then return end
    RequestNamedPtfxAsset(FX)
    if not HasNamedPtfxAssetLoaded(FX) then return end
    local p = GetEntityCoords(c.obj)
    UseParticleFxAsset(FX)
    c.fx = StartParticleFxLoopedAtCoord('exp_grd_flare', p.x + 0.9, p.y, p.z + 0.1, 0.0, 0.0, 0.0, 1.0, false, false, false, false)
end

-- Returns true while it is on its way down near this player.
local function crate(d, c, n, t, me)
    if c.gone then return false end
    local spot = spotOf(d, c)
    local pos, down = Flight.crate(d.plan, n, vector3(spot.x, spot.y, spot.z), t)
    if not pos then return false end
    if d.mine and not c.blip and C.blip then c.blip = Smug.blip(spot, C.blip, 'blip_crate') end
    if #(me - pos) > SEE then
        if c.obj then forgetCrate(c) end
        return false
    end
    if not c.obj or not DoesEntityExist(c.obj) then
        if c.obj then forgetCrate(c) end
        makeCrate(d, c, pos, not down)
        return not down
    end
    if not down then
        SetEntityCoordsNoOffset(c.obj, pos.x, pos.y, pos.z, false, false, false)
        return true
    end
    if not c.settled and HasCollisionLoadedAroundEntity(c.obj) then
        c.settled = true
        SetEntityCoordsNoOffset(c.obj, spot.x, spot.y, spot.z + 0.6, false, false, false)
        PlaceObjectOnGroundProperly(c.obj)
        FreezeEntityPosition(c.obj, true)
        if c.chute then
            local chute = c.chute
            c.chute = nil
            SetTimeout(1500, function() drop(chute) end)
        end
        c.sound = GetSoundId()
        PlaySoundFromEntity(c.sound, 'Crate_Beeps', c.obj, 'MP_CRATE_DROP_SOUNDS', false, 0)
    end
    if c.settled then smoke(c) end
    return false
end

CreateThread(function()
    while true do
        local wait = 1000
        if next(drops) then
            wait = 250
            local me, now = GetEntityCoords(PlayerPedId()), GetGameTimer()
            for _, d in pairs(drops) do
                local t = now - d.t0
                if plane(d, t, me) then wait = 0 end
                for n, c in ipairs(d.crates) do if crate(d, c, n, t, me) then wait = 0 end end
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- opening one
local function open(d, n)
    local ped = PlayerPedId()
    if Smug.busy or Smug.paged() or IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) then return end
    Smug.busy = true
    local res = Callback.await('crateOpen', d.id, n)
    if not res or not res.ok then
        Smug.busy = false
        return Smug.notify(res and res.err or 'err_generic', 'error')
    end
    local c, at = d.crates[n], GetEntityCoords(ped)
    if c.obj and DoesEntityExist(c.obj) then TaskTurnPedToFaceEntity(ped, c.obj, 600) end
    TaskStartScenarioInPlace(ped, 'PROP_HUMAN_BUM_BIN', 0, true)
    SendNUIMessage({ action = 'progress', seconds = res.seconds, text = L(res.police and 'seizing' or 'opening_crate') })
    local till, ok = GetGameTimer() + res.seconds * 1000, true
    while GetGameTimer() < till do
        Wait(0)
        Smug.prompt('prompt_cancel')
        for _, control in ipairs({ 21, 22, 24, 25, 30, 31, 140, 141, 142 }) do DisableControlAction(0, control, true) end
        if IsControlJustPressed(0, 73) or IsEntityDead(ped) or c.gone or #(GetEntityCoords(ped) - at) > 1.5 then ok = false break end
    end
    SendNUIMessage({ action = 'progress' })
    ClearPedTasks(ped)
    res = Callback.await(ok and 'crateTake' or 'crateStop', d.id, n)
    Smug.busy = false
    if ok and (not res or not res.ok) then Smug.notify(res and res.err or 'err_generic', 'error') end
end

CreateThread(function()
    while true do
        local wait = 1000
        if next(drops) then
            wait = 300
            local ped = PlayerPedId()
            local me, target = GetEntityCoords(ped), Smug.useTarget()
            for _, d in pairs(drops) do
                for n, c in ipairs(d.crates) do
                    if c.settled and c.obj then
                        if target then
                            if not c.zone then
                                c.zone = true
                                exports['rsg-target']:addLocalEntity(c.obj, { { name = 'smuggling_crate', label = L('target_crate'), icon = 'fa-solid fa-box-open', distance = Config.Reach,
                                    canInteract = function() return not Smug.busy end, onSelect = function() CreateThread(function() open(d, n) end) end } })
                            end
                        elseif not Smug.busy and not Smug.paged() and #(me - GetEntityCoords(c.obj)) < Config.Reach and not IsPedInAnyVehicle(ped, false) then
                            wait = 0
                            Smug.prompt('prompt_crate')
                            if IsControlJustPressed(0, 38) then CreateThread(function() open(d, n) end) end
                        end
                    end
                end
            end
        end
        Wait(wait)
    end
end)
AddEventHandler('onClientResourceStop', function(res) if res == 'rsg-target' then for _, d in pairs(drops) do for _, c in ipairs(d.crates) do c.zone = nil end end end end)
