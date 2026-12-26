-- Where the plane and the crates are at a given moment. Used by the server (when has a crate landed?) and by every player's game, so
-- that all of them see the same without anything being sent on the way. Times are milliseconds after the flare.
Flight = {}
local P, C = Config.Plane, Config.Crate
local GAP = 900 -- between two crates

-- from, over: positions; arrive: when it is above the place.
function Flight.plan(place)
    local z = Config.Places[place]
    local over = vector3(z.at.x, z.at.y, z.at.z + P.height)
    local dist = #(over - z.from)
    return { from = z.from, over = over, start = P.wait * 1000, arrive = P.wait * 1000 + dist / P.speed * 1000, dir = (over - z.from) / dist }
end

-- Position of the plane, or nil when it is not there yet or gone. It climbs after the drop.
function Flight.plane(plan, t)
    if t < plan.start or t > plan.arrive + P.leave * 1000 then return end
    if t <= plan.arrive then return plan.from + (plan.over - plan.from) * ((t - plan.start) / (plan.arrive - plan.start)) end
    local s = (t - plan.arrive) / 1000
    local level = vector3(plan.dir.x, plan.dir.y, 0.0)
    level = level / #level
    return plan.over + level * (P.speed * s) + vector3(0.0, 0.0, 10.0 * s)
end

-- When crate number n (of this drop) leaves the plane, and when it is on the ground.
function Flight.drop(plan, n)
    local out = plan.arrive + (n - 1) * GAP
    return out, out + C.fall * 1000
end

-- Position of a crate on its way down to `to`, or nil while it is still in the plane.
function Flight.crate(plan, n, to, t)
    local out, down = Flight.drop(plan, n)
    if t < out then return end
    if t >= down then return to, true end
    local a = Flight.plane(plan, out)
    return a + (to - a) * ((t - out) / (down - out)), false
end
