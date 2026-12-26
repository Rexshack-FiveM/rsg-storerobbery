-- Store robberies. The server owns all of it: which stores have money, how full the bag is, whether the clerk is still there, who has
-- the bag and what it pays. Clients only say that they are threatening the clerk; the fastest and slowest speed are fixed here.
local core = exports['rsg-core']
local STEP = 500                       -- ms between two looks at a robbery
local SLOWEST, FASTEST = 0.75, 1.75    -- as in the game
local stores = {}                      -- [i] = { look, empty, rob, clerkAt, openAt }
local runs = {}                        -- [src] = a bag on its way
local cooldown = {}                    -- [citizenid] = time of the last robbery
local last = {}                        -- [src] = { [what] = time of the last report }
local nextId = 0

for i in ipairs(Config.Stores) do stores[i] = { look = 'idle' } end
local blocked, harmless = {}, {}
for _, job in ipairs(Config.BlockedJobs) do blocked[job] = true end
for _, name in ipairs(Config.Harmless) do harmless[name] = true end

local function fail(err, arg) return { ok = false, err = err, arg = arg } end
local function notify(src, key, kind, icon, ...) core:Notify(src, { description = L(key, ...), type = kind, icon = icon or 'lock' }) end
local function flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end
local function posOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped), ped end
end
local function int(v, min, max)
    v = math.tointeger(v)
    return v and v >= min and v <= max and v or nil
end
local function gap(src, i)
    local pos = posOf(src)
    return pos and #(pos - Config.Stores[i].pos) or math.huge
end
-- On their feet, not in a vehicle, in the normal world and this close to the counter.
local function near(src, i, dist)
    local _, ped = posOf(src)
    return ped ~= nil and core:IsDead(src) == false and GetPlayerRoutingBucket(src) == 0 and GetVehiclePedIsIn(ped, false) == 0 and gap(src, i) <= dist + 1.5
end
local function jobOf(src)
    local j = core:GetJob(src)
    return j and j.name
end
local function armed(src)
    if GetResourceState('rsg-inventory') ~= 'started' then return false end
    local w = exports['rsg-inventory']:GetCurrentWeapon(src)
    return w ~= nil and not harmless[w.name]
end
local function log(on, event, src, title, level, fields)
    if on then core:Log('storerobbery', event, { src = src, title = title, level = level, fields = fields }) end
end
local function storeField(i) return { name = 'Store', value = ('%d, %s'):format(i, Config.Stores[i].name) } end

---------------------------------------------------------------- what the players see
local function view(i)
    local s = stores[i]
    local r = s.rob
    return { look = s.look, empty = s.empty, id = r and r.id, by = r and r.target, phase = r and r.phase or 0, rate = r and r.rate or 0,
        till = r and r.till or nil, bag = r and r.bag or nil, alarm = r and r.alarmed or nil }
end
local function sync(i) TriggerClientEvent('rsg-storerobbery:client:store', -1, i, view(i)) end
-- Changes of speed only matter to those who can see them.
local function syncNear(i)
    local v = view(i)
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if gap(id, i) < 80.0 then TriggerClientEvent('rsg-storerobbery:client:store', id, i, v) end
    end
end

local function police()
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if jobOf(id) == Config.PoliceJob then list[#list + 1] = id end
    end
    return list
end
-- What the security cameras of rsg-cctv make of the alarm: nil (no cameras, or no rsg-cctv), true (they saw it) or false (they are dark, and
-- the police already got a vague warning instead of this one).
local function cameras(site, people)
    if GetResourceState('rsg-cctv') ~= 'started' then return nil end
    local ok, res = pcall(function() return exports['rsg-cctv']:Alarm(site, people, 'robbery') end)
    if ok then return res end
end
local function alarm(i, r)
    if r.alarmed then return end
    r.alarmed = true
    if not Config.PoliceAlert then return end
    local people = {}
    for src in pairs(r.seen or {}) do people[#people + 1] = src end
    if cameras('store:' .. i, people) == false then return end
    core:NotifyJob(Config.PoliceJob, { description = L('police_alert', Config.Stores[i].name), type = 'warn', icon = 'shield' })
    if Config.PoliceBlip then for _, src in ipairs(police()) do TriggerClientEvent('rsg-storerobbery:client:alarm', src, i) end end
end

---------------------------------------------------------------- a robbery
-- The robbery is over: the register stays empty for a while and the clerk comes back.
local function finish(i, look)
    local s, now = stores[i], os.time()
    s.rob, s.look, s.empty = nil, look or s.look, true
    s.clerkAt = now + Config.ClerkMinutes * 60
    s.openAt = now + Config.StoreCooldown * 60
    sync(i)
end

-- Starts a robbery, or says why not.
local function begin(src, i)
    local s, cid, now = stores[i], core:GetCitizenId(src), os.time()
    if not cid or s.look ~= 'idle' then return fail('err_generic') end
    if blocked[jobOf(src) or ''] then return fail('err_job') end
    if runs[src] then return fail('err_carrying') end
    if s.empty then return fail('err_empty') end
    local wait = (cooldown[cid] or 0) + Config.PlayerCooldown * 60 - now
    if wait > 0 then return fail('err_cooldown', math.ceil(wait / 60)) end
    if Config.MinPolice > 0 and #police() < Config.MinPolice then return fail('err_police') end
    cooldown[cid] = now
    nextId = nextId + 1
    local ms = GetGameTimer()
    s.rob = { id = nextId, by = src, target = src, value = math.random(Config.Pay.min, Config.Pay.max), phase = 0.0, rate = SLOWEST, fear = 0.0,
        seen = { [src] = { at = ms } }, threatAt = ms, tickAt = ms, startedAt = now, alarmAt = now + Config.AlarmSeconds, lastNear = now }
    log(Config.LogStart, 'start', src, 'Store robbery started', 'warn', { storeField(i) })
    return { ok = true }
end

Callback.register('start', function(src, i)
    i = int(i, 1, #stores)
    if not i or not near(src, i, Config.AimDistance) then return fail('err_generic') end
    if not armed(src) then return fail('err_weapon') end
    local res = begin(src, i)
    if res.ok then
        stores[i].look = 'fill'
        sync(i)
    end
    return res
end)

-- True when this player did not report the same thing within the last ms.
local function slow(src, what, ms)
    local now = GetGameTimer()
    last[src] = last[src] or {}
    if last[src][what] and now - last[src][what] < ms then return false end
    last[src][what] = now
    return true
end

-- kind: 'aim', 'talk' (aiming and talking), 'shout' (the key) or 'shot'.
RegisterNetEvent('rsg-storerobbery:server:threat', function(i, kind)
    local src = source
    i = int(i, 1, #stores)
    local r = i and stores[i].rob
    if not r or stores[i].look ~= 'fill' then return end
    local wait = (kind == 'aim' or kind == 'talk') and 300 or kind == 'shout' and 1400 or kind == 'shot' and 350 or nil
    if not wait or not slow(src, wait == 300 and 'aim' or kind, wait) then return end
    if not near(src, i, Config.AimDistance) or blocked[jobOf(src) or ''] or not armed(src) then return end
    local now = GetGameTimer()
    r.seen[src] = { at = now, talk = kind == 'talk' }
    r.threatAt = now
    if kind == 'shout' or kind == 'shot' then r.fear = math.min(FASTEST - SLOWEST, r.fear + Config.Fear[kind]) end
    if kind == 'shot' then alarm(i, r) end
end)

-- The clerk was hit. Every game has its own clerk, so whoever hits theirs says so.
RegisterNetEvent('rsg-storerobbery:server:down', function(i)
    local src = source
    i = int(i, 1, #stores)
    if not i or not slow(src, 'down', 1000) or not near(src, i, 25.0) or not armed(src) then return end
    local s = stores[i]
    if s.look == 'dead' then return end
    if not s.rob and not (s.look == 'idle' and begin(src, i).ok) then
        s.look, s.clerkAt = 'dead', os.time() + Config.ClerkMinutes * 60 -- nothing to take, but the clerk is down for everybody
        return sync(i)
    end
    s.look = 'dead'
    if not s.rob.bag then s.rob.till = true end
    alarm(i, s.rob)
    sync(i)
end)

local function giveBag(src, i, share)
    local r = stores[i].rob
    runs[src] = { store = i, id = r.id, at = os.time(), value = math.floor(r.value * share) }
    alarm(i, r)
    finish(i, stores[i].look == 'bag' and 'cower' or nil)
    TriggerClientEvent('rsg-storerobbery:client:run', src, { store = i })
    notify(src, 'bag_taken', 'success', 'star')
    return { ok = true }
end

local function canTake(src, i)
    if not i or not stores[i].rob or not near(src, i, Config.Reach + 1.0) then return fail('err_generic') end
    if blocked[jobOf(src) or ''] then return fail('err_job') end
    if runs[src] then return fail('err_carrying') end
end

Callback.register('take', function(src, i)
    i = int(i, 1, #stores)
    local bad = canTake(src, i)
    if bad then return bad end
    if not stores[i].rob.bag then return fail('err_generic') end
    return giveBag(src, i, 1)
end)

-- Emptying the register by hand: one person at a time, and the time is measured here.
Callback.register('till', function(src, i)
    i = int(i, 1, #stores)
    local bad = canTake(src, i)
    if bad then return bad end
    local r, now = stores[i].rob, GetGameTimer()
    if not r.till then return fail('err_generic') end
    if r.work and r.work.src ~= src and now - r.work.at < (Config.RegisterSeconds + 3) * 1000 then return fail('err_busy') end
    r.work = { src = src, at = now }
    return { ok = true, seconds = Config.RegisterSeconds }
end)
Callback.register('tillDone', function(src, i)
    i = int(i, 1, #stores)
    local bad = canTake(src, i)
    if bad then return bad end
    local r = stores[i].rob
    if not r.till or not r.work or r.work.src ~= src or GetGameTimer() - r.work.at < Config.RegisterSeconds * 1000 - 300 then return fail('err_generic') end
    return giveBag(src, i, Config.RegisterShare / 100)
end)

---------------------------------------------------------------- the way home
local function endRun(src)
    local run = runs[src]
    if not run then return end
    runs[src] = nil
    TriggerClientEvent('rsg-storerobbery:client:run', src, nil)
    return run
end

local function lose(src, key)
    local run = endRun(src)
    if not run then return end
    notify(src, key, 'error')
    log(Config.LogLost, 'lost', src, 'Store robbery bag lost', 'info', { storeField(run.store), { name = 'Why', value = key } })
end

local function reputation(src)
    if type(Config.Reputation) ~= 'table' or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        for track, points in pairs(Config.Reputation) do
            local ok, err = pcall(function()
                if points > 0 then exports['rsg-reputation']:Add(src, track, points, 'crime_storerobbery')
                elseif points < 0 then exports['rsg-reputation']:Remove(src, track, -points, 'crime_storerobbery') end
            end)
            if not ok then print(('^1[rsg-storerobbery] reputation failed: %s^0'):format(err)) end
        end
    end)
end

local function pay(src)
    local run = endRun(src) -- before paying, so a bag is never paid twice
    if not run then return end
    local sum = math.floor(Economy.Price('fare', run.value))
    if sum <= 0 or not core:AddMoney(src, Config.PayTo, sum, 'crime:storerobbery') then return notify(src, 'err_generic', 'error') end
    notify(src, 'paid', 'success', 'money', sum)
    TriggerEvent('rsg-storerobbery:server:paid', src, run.store, sum) -- rsg-getaway pays whoever drove them
    reputation(src)
    log(Config.LogPaid, 'paid', src, 'Store robbed', 'success', { storeField(run.store), { name = 'Paid', value = '$' .. sum } })
end

---------------------------------------------------------------- twice a second
-- Nobody threatens the clerk any more.
local function letGo(i, r)
    local best, least = nil, 15.0
    for src in pairs(r.seen) do
        local d = gap(src, i)
        if d < least and core:IsDead(src) == false then best, least = src, d end
    end
    if best and math.random(100) <= Config.Stores[i].fight then
        stores[i].look, r.target, r.fightAt = 'fight', best, os.time()
        notify(best, 'clerk_fights', 'warn', 'warn')
    else
        stores[i].look, r.till = 'fled', true
        if best then notify(best, 'clerk_fled', 'warn', 'info') end
    end
    alarm(i, r)
    sync(i)
end

local function tickFill(i, r)
    local now = GetGameTimer()
    local dt = math.min(now - r.tickAt, 2000) / 1000
    r.tickAt = now
    local threatened, talk = false, false
    for src, t in pairs(r.seen) do
        if now - t.at < 1500 and core:IsDead(src) == false then
            threatened, talk = true, talk or t.talk
        end
    end
    r.fear = math.max(0.0, r.fear - Config.Fear.fade * dt)
    if talk then r.fear = math.max(r.fear, math.min(FASTEST - SLOWEST, Config.Fear.talk)) end
    if now - r.threatAt > Config.LetGoSeconds * 1000 then return letGo(i, r) end
    r.rate = threatened and math.min(FASTEST, SLOWEST + r.fear) or 0.0
    r.phase = math.min(1.0, r.phase + r.rate * dt / Config.FillSeconds)
    if r.phase >= 1.0 then
        stores[i].look, r.bag, r.rate = 'bag', true, 0.0
        for src in pairs(r.seen) do if near(src, i, 15.0) then notify(src, 'bag_ready', 'success', 'star') end end
        return sync(i)
    end
    syncNear(i)
end

local function tickStore(i, s, now)
    local r = s.rob
    if not r then
        if s.clerkAt and now >= s.clerkAt then
            s.clerkAt, s.look = nil, 'idle'
            sync(i)
        end
        if s.openAt and now >= s.openAt then
            s.openAt, s.empty = nil, nil
            sync(i)
        end
        return
    end
    if not r.alarmed and now >= r.alarmAt then
        alarm(i, r)
        syncNear(i)
    end
    if s.look == 'fill' then return tickFill(i, r) end
    if s.look == 'fight' and (core:IsDead(r.target) ~= false or gap(r.target, i) > 40.0 or now - r.fightAt > 90) then
        s.look, r.till = 'fled', true -- the one they were after is gone
        sync(i)
    end
    -- Nobody comes for the money any more.
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if gap(id, i) < 40.0 and core:IsDead(id) == false and not blocked[jobOf(id) or ''] then r.lastNear = now break end
    end
    if now - r.lastNear > 45 or now - r.startedAt > 600 then finish(i, s.look == 'bag' and 'cower' or nil) end
end

local function tickRun(src, run, now)
    if core:IsDead(src) ~= false then return lose(src, 'lost_dead') end
    local pos, took = posOf(src), now - run.at
    if not pos then return end
    if took > Config.EscapeMinutes * 60 then return lose(src, 'lost_time') end
    local away = flat(pos, Config.Stores[run.store].pos)
    if away >= Config.EscapeDistance and took >= away / 70 and GetPlayerRoutingBucket(src) == 0 then pay(src) end
end

local function guarded(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then print(('^1[rsg-storerobbery] %s^0'):format(tostring(err))) end
end

CreateThread(function()
    while true do
        Wait(STEP)
        local now, list = os.time(), {}
        for i, s in ipairs(stores) do guarded(tickStore, i, s, now) end
        for src in pairs(runs) do list[#list + 1] = src end
        for _, src in ipairs(list) do if runs[src] then guarded(tickRun, src, runs[src], now) end end
    end
end)

Callback.register('stores', function()
    local list = {}
    for i in ipairs(stores) do list[i] = view(i) end
    return list
end)

-- Staff: /storerobbery <1-20>
if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src == 0 then return print('Use this command in game.') end
        if not IsPlayerAceAllowed(src, Config.Ace) then return notify(src, 'err_access', 'error') end
        local i = int(tonumber(args[1]), 1, #stores)
        if not i then return notify(src, 'usage', 'info', 'info', Config.TestCommand, #stores) end
        stores[i] = { look = 'idle' }
        local cid = core:GetCitizenId(src)
        if cid then cooldown[cid] = nil end
        sync(i)
        TriggerClientEvent('rsg-storerobbery:client:waypoint', src, i)
        notify(src, 'store_ready', 'success', 'info', i, Config.Stores[i].name)
        log(Config.LogAdmin, 'admin', src, 'Store made ready by staff', 'admin', { storeField(i) })
    end, false)
end

---------------------------------------------------------------- coming and going
local function gone(src)
    last[src] = nil
    endRun(src)
    for _, s in ipairs(stores) do
        local r = s.rob
        if r then
            r.seen[src] = nil
            if r.work and r.work.src == src then r.work = nil end
            if r.target == src then r.target = 0 end -- IsDead(0) is nil, so a clerk who was fighting them runs
        end
    end
end
AddEventHandler('rsg-core:server:playerUnloaded', gone)
AddEventHandler('playerDropped', function() gone(source) end)

exports('IsCarrying', function(src) return runs[tonumber(src)] ~= nil end)   -- has a bag from a store on them
exports('IsBeingRobbed', function(i) return stores[i] ~= nil and stores[i].rob ~= nil end)
exports('GetStores', function()
    local list = {}
    for i, d in ipairs(Config.Stores) do list[i] = { name = d.name, robbed = stores[i].rob ~= nil, empty = stores[i].empty == true } end
    return list
end)
