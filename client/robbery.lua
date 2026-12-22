-- Threatening the clerk, picking up the bag and emptying the register.
local TILL = 'oddjobs@shop_robbery@rob_till'
local heldSince, askedAt, sentAt, shoutAt, shotAt = nil, 0, 0, 0, 0

local function report(i, kind) TriggerServerEvent('rsg-storerobbery:server:threat', i, kind) end

-- A weapon pointed at the clerk. Knives and bats have no crosshair, so facing the clerk while aiming counts too.
local function threatens(ped, clerk)
    if not IsPedArmed(ped, 7) then return false end
    local player = PlayerId()
    if IsPlayerFreeAimingAtEntity(player, clerk) or IsPlayerTargettingEntity(player, clerk) then return true end
    return IsControlPressed(0, 25) and IsPedFacingPed(ped, clerk, 35.0)
end

local function start(i)
    askedAt = GetGameTimer()
    local res = Callback.await('start', i)
    if res and res.ok then return end
    askedAt = GetGameTimer() + 8000 -- do not repeat the message all the time
    Rob.notify(res and res.err or 'err_generic', 'error', res and res.arg)
end

local function step()
    local i, clerk = Rob.near, Rob.clerk()
    local s = i and Rob.stores[i]
    if not s or not clerk or Rob.run or s.look ~= 'idle' and s.look ~= 'fill' then heldSince = nil return 500 end
    local ped, now = PlayerPedId(), GetGameTimer()
    if IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) or #(GetEntityCoords(ped) - Config.Stores[i].pos) > Config.AimDistance then heldSince = nil return 250 end
    if s.look == 'fill' and now - shotAt > 400 and IsPedShooting(ped) then
        shotAt = now
        report(i, 'shot')
        Rob.say('SHOP_THREATENED')
    end
    if IsPedDeadOrDying(clerk, true) or not threatens(ped, clerk) then heldSince = nil return 0 end
    if s.look == 'idle' then
        heldSince = heldSince or now
        if now - heldSince >= Config.AimSeconds * 1000 and now > askedAt + 1500 then CreateThread(function() start(i) end) askedAt = now end
        return 0
    end
    if now - sentAt > 500 then
        sentAt = now
        report(i, NetworkIsPlayerTalking(PlayerId()) and 'talk' or 'aim')
    end
    if now - shoutAt > 1500 and IsControlJustPressed(0, 38) then
        shoutAt = now
        report(i, 'shout')
        Rob.say('SHOP_HURRYING')
    end
    return 0
end

CreateThread(function()
    while true do
        local ok, wait = pcall(step)
        if not ok then print(('^1[rsg-storerobbery] %s^0'):format(wait)) wait = 5000 end
        Wait(wait)
    end
end)

function Rob.takeBag(i)
    if Rob.call('take', i) then PlaySoundFrontend(-1, 'ROBBERY_MONEY_TOTAL', 'HUD_FRONTEND_CUSTOM_SOUNDSET', true) end
end

function Rob.emptyTill(i)
    local res = Rob.call('till', i)
    if not res then return end
    local ped, d = PlayerPedId(), Config.Stores[i]
    local from = GetEntityCoords(ped)
    TaskTurnPedToFaceCoord(ped, d.pos.x, d.pos.y, d.pos.z, 800)
    Wait(800)
    if Rob.dict(TILL) then TaskPlayAnim(ped, TILL, 'loop', 8.0, -8.0, -1, 1, 0.0, false, false, false) end
    local limit, stopped = GetGameTimer() + res.seconds * 1000, false
    while GetGameTimer() < limit do
        Wait(0)
        BeginTextCommandDisplayHelp('STRING')
        AddTextComponentSubstringPlayerName(L('help_till', math.ceil((limit - GetGameTimer()) / 1000)))
        EndTextCommandDisplayHelp(0, false, false, -1)
        DisableControlAction(0, 24, true)  -- attack
        DisableControlAction(0, 25, true)  -- aim
        if IsControlJustPressed(0, 177) or IsEntityDead(ped) or #(GetEntityCoords(ped) - from) > 1.5 then stopped = true break end
    end
    StopAnimTask(ped, TILL, 'loop', 4.0)
    RemoveAnimDict(TILL)
    if stopped then return end
    if Rob.call('tillDone', i) then PlaySoundFrontend(-1, 'ROBBERY_MONEY_TOTAL', 'HUD_FRONTEND_CUSTOM_SOUNDSET', true) end
end
