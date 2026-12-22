-- The panel, the bag and the register, the police blips, and what the other files share. The server decides everything that matters.
Rob = { stores = {}, run = nil, near = nil, busy = false } -- stores: as the server sees them; run: a bag on its way; near: number of the store the player is at
local panelOn, zone, police = false, nil, {}

function Rob.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'lock' }) end

-- Calls the server and shows what went wrong. Returns the answer, or nil.
function Rob.call(name, ...)
    local res = Callback.await(name, ...)
    if res and res.ok then return res end
    Rob.notify(res and res.err or 'err_generic', 'error', res and res.arg)
end

local function load(request, loaded, name, ms)
    local limit = GetGameTimer() + ms
    request(name)
    while not loaded(name) and GetGameTimer() < limit do Wait(10) end
    return loaded(name)
end
function Rob.model(name)
    local hash = joaat(name)
    return IsModelInCdimage(hash) and load(RequestModel, HasModelLoaded, hash, 8000) and hash or nil
end
function Rob.dict(name) return load(RequestAnimDict, HasAnimDictLoaded, name, 5000) end
function Rob.dead() return IsEntityDead(PlayerPedId()) end

-- How full the bag is right now, between two messages of the server.
function Rob.phase(s) return math.min(1.0, s.phase + s.rate * (GetGameTimer() - s.at) / 1000 / Config.FillSeconds) end

---------------------------------------------------------------- panel
function Rob.panel()
    local s = Rob.near and Rob.stores[Rob.near]
    local show = Rob.run or s and s.id and s.look ~= 'idle'
    if IsPauseMenuActive() or not show then
        if panelOn then SendNUIMessage({ action = 'hide' }) panelOn = false end
        return
    end
    panelOn = true
    local d = { action = 'panel', position = Config.PanelPosition, title = L('panel_title'), rows = {}, bars = {}, hints = {} }
    if Rob.run then
        local p, c = GetEntityCoords(PlayerPedId()), Config.Stores[Rob.run.store].pos
        d.status = L('stage_run')
        d.rows[1] = { L('panel_away'), math.max(0, math.ceil(Config.EscapeDistance - #(vector2(p.x, p.y) - vector2(c.x, c.y)))) .. ' m' }
    else
        d.status = L(s.bag and 'stage_bag' or s.till and 'stage_till' or s.look == 'fight' and 'stage_fight' or s.rate <= 0 and 'stage_aim' or 'stage_fill')
        if s.look == 'fill' then
            d.warn = s.rate <= 0
            d.bars[1] = { L('panel_bag'), math.floor(Rob.phase(s) * 100) }
            d.bars[2] = { L('panel_fear'), math.floor(math.max(0, s.rate - 0.75) * 100 + 0.5) }
            d.hints[1] = { 'E', L('hint_shout') }
        end
        if Config.PoliceAlert then d.rows[1] = { L('panel_alarm'), L(s.alarm and 'alarm_on' or 'alarm_off') } end
    end
    SendNUIMessage(d)
end

CreateThread(function()
    while true do
        Wait(400)
        if panelOn or Rob.near or Rob.run then Rob.panel() end
    end
end)

---------------------------------------------------------------- the bag and the register: rsg-target, or a prompt and the E key
local function useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

-- What can be taken here now: 'bag', 'till' or nil.
local function loot()
    local s = Rob.near and Rob.stores[Rob.near]
    if not s or Rob.run or Rob.busy or Rob.dead() or IsPedInAnyVehicle(PlayerPedId(), false) then return end
    return s.bag and 'bag' or s.till and 'till' or nil
end

local function take()
    local what, i = loot(), Rob.near
    if not what then return end
    Rob.busy = true
    local ok, err = pcall(what == 'bag' and Rob.takeBag or Rob.emptyTill, i)
    Rob.busy = false
    if not ok then print(('^1[rsg-storerobbery] %s^0'):format(err)) end
end

local function dropZone()
    if zone and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeZone(zone.id) end
    zone = nil
end
AddEventHandler('onClientResourceStop', function(res) if res == 'rsg-target' then zone = nil end end)

CreateThread(function()
    while true do
        local wait, what = 500, loot()
        local want = what and useTarget() and Rob.near .. what or nil
        if zone and zone.key ~= want then dropZone() end
        if want and not zone then
            zone = { key = want, id = exports['rsg-target']:addSphereZone({ coords = Config.Stores[Rob.near].pos, radius = 0.8, name = 'rsg-storerobbery', options = {
                { name = 'storerobbery_take', label = L(what == 'bag' and 'target_bag' or 'target_till'), icon = 'fa-solid fa-sack-dollar', distance = Config.Reach + 0.5,
                    canInteract = function() return loot() ~= nil end, onSelect = function() take() end },
            } }) }
        end
        if what and not want and #(GetEntityCoords(PlayerPedId()) - Config.Stores[Rob.near].pos) < Config.Reach + 0.5 then
            wait = 0
            BeginTextCommandDisplayHelp('STRING')
            AddTextComponentSubstringPlayerName(L(what == 'bag' and 'prompt_bag' or 'prompt_till'))
            EndTextCommandDisplayHelp(0, false, true, -1)
            if IsControlJustPressed(0, 38) then take() end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- from the server
local function set(i, s)
    s.at = GetGameTimer()
    Rob.stores[i] = s
end
RegisterNetEvent('rsg-storerobbery:client:store', function(i, s)
    if not Config.Stores[i] then return end
    set(i, s)
    if Rob.near == i then Rob.panel() end
end)
RegisterNetEvent('rsg-storerobbery:client:run', function(run) Rob.run = run Rob.panel() end)
RegisterNetEvent('rsg-storerobbery:client:waypoint', function(i)
    local p = Config.Stores[i] and Config.Stores[i].pos
    if p then SetNewWaypoint(p.x, p.y) end
end)

local function removeBlip(i)
    if police[i] and DoesBlipExist(police[i]) then RemoveBlip(police[i]) end
    police[i] = nil
end
RegisterNetEvent('rsg-storerobbery:client:alarm', function(i)
    local cfg, d = Config.PoliceBlip, Config.Stores[i]
    if not cfg or not d then return end
    removeBlip(i)
    local b = AddBlipForCoord(d.pos.x, d.pos.y, d.pos.z)
    SetBlipSprite(b, cfg.sprite)
    SetBlipColour(b, cfg.colour)
    SetBlipScale(b, cfg.scale)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L('blip_alarm'))
    EndTextCommandSetBlipName(b)
    police[i] = b
    SetTimeout(cfg.seconds * 1000, function() if police[i] == b then removeBlip(i) end end)
end)

CreateThread(function()
    local list
    repeat list = Callback.await('stores') if not list then Wait(5000) end until list
    for i, s in ipairs(list) do if not Rob.stores[i] then set(i, s) end end
end)

-- Back at the character screen.
AddEventHandler('rsg-core:client:dataChanged', function(data)
    if data then return end
    Rob.run = nil
    for i in pairs(police) do removeBlip(i) end
    Rob.panel()
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    dropZone()
    for i in pairs(police) do removeBlip(i) end
end)
