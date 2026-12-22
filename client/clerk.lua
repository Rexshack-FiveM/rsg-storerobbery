-- The clerks. Every game has its own copy, which acts out what the server says, so nothing here is worth cheating with.
local DICT = 'mp_am_hold_up'
local SCENE = 'holdup_victim_20s'
local SHOWN = 45.0                                    -- metres from which a clerk exists
local HANDOVER = 0.92                                 -- the part of the animation at which the bag is packed
local VOICES = { [0] = 'MP_M_SHOPKEEP_01_PAKISTANI_MINI_01', [1] = 'MP_M_SHOPKEEP_01_LATINO_MINI_01', [2] = 'MP_M_SHOPKEEP_01_CHINESE_MINI_01' }
local group = select(2, AddRelationshipGroup('RSG_STORE_CLERK'))
SetRelationshipBetweenGroups(5, group, joaat('PLAYER'))
local loggedIn = exports['rsg-core']:GetPlayerData() ~= nil
AddEventHandler('rsg-core:client:dataChanged', function(data) loggedIn = data ~= nil and data ~= false end)
local here = nil                                      -- { i, ped, till, bag, scene, look, home, heading }

function Rob.clerk() return here and here.ped, here end

local function say(line)
    local head = Config.Stores[here.i].looks[1][1]
    PlayPedAmbientSpeechWithVoiceNative(here.ped, line, VOICES[head] or VOICES[0], 'SPEECH_PARAMS_FORCE', true)
end
Rob.say = function(line) if here and not IsPedDeadOrDying(here.ped, true) then say(line) end end

local function origin(part)
    local d = Config.Stores[here.i]
    return GetAnimInitialOffsetPosition(DICT, part, d.pos.x, d.pos.y, d.pos.z, 0.0, 0.0, d.heading, 0.0, 2),
        GetAnimInitialOffsetRotation(DICT, part, d.pos.x, d.pos.y, d.pos.z, 0.0, 0.0, d.heading, 0.0, 2)
end

local function remove(ent) if ent and DoesEntityExist(ent) then DeleteEntity(ent) end end

local function dropBag() if here.bag then remove(here.bag) here.bag = nil end end

-- The game may have put a shopkeeper of its own here.
local function strangers(pos)
    local model = joaat('mp_m_shopkeep_01')
    for _, ped in ipairs(GetGamePool('CPed')) do
        if ped ~= here.ped and GetEntityModel(ped) == model and not IsPedAPlayer(ped) and #(GetEntityCoords(ped) - pos) < 4.0 then
            SetEntityAsMissionEntity(ped, true, true)
            DeleteEntity(ped)
        end
    end
end

local function makePed()
    local d, model = Config.Stores[here.i], Rob.model('mp_m_shopkeep_01')
    if not model or not Rob.dict(DICT) then return false end
    local pos, rot = origin(SCENE)
    strangers(pos)
    local ped = CreatePed(4, model, pos.x, pos.y, pos.z - 1.0, rot.z, false, true)
    SetModelAsNoLongerNeeded(model)
    if ped == 0 then return false end
    here.ped, here.home, here.heading = ped, pos, rot.z
    for n, part in ipairs({ 0, 2, 3, 4, 8 }) do SetPedComponentVariation(ped, part, d.looks[n][1], d.looks[n][2], 0) end
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedRelationshipGroupHash(ped, group)
    SetPedDropsWeaponsWhenDead(ped, false)
    SetPedMaxHealth(ped, 200)
    SetEntityHealth(ped, Config.Shotgun.health)
    SetPedCanRagdollFromPlayerImpact(ped, false)
    SetRagdollBlockingFlags(ped, 16)
    FreezeEntityPosition(ped, true)
    local room = GetInteriorAtCoords(pos.x, pos.y, pos.z)
    if room ~= 0 then RetainEntityInInterior(ped, room) end
    return true
end

-- The register that opens in the animation takes the place of the one in the store.
local function makeTill()
    local model, d = Rob.model('p_till_01_s'), Config.Stores[here.i]
    if not model then return end
    local pos, rot = origin(SCENE .. '_till')
    CreateModelHide(d.pos.x, d.pos.y, d.pos.z, 0.5, joaat('prop_till_01'), true)
    here.hidden = true
    here.till = CreateObjectNoOffset(model, pos.x, pos.y, pos.z, false, false, false)
    SetEntityRotation(here.till, rot.x, rot.y, rot.z, 2, true)
    FreezeEntityPosition(here.till, true)
    SetModelAsNoLongerNeeded(model)
end

local function leave()
    if not here then return end
    local h = here
    here = nil
    remove(h.ped) remove(h.bag) remove(h.till)
    if h.hidden then
        local p = Config.Stores[h.i].pos
        RemoveModelHide(p.x, p.y, p.z, 0.5, joaat('prop_till_01'), false)
    end
    RemoveAnimDict(DICT)
end

---------------------------------------------------------------- what a clerk does
local function anim(name, flag) TaskPlayAnim(here.ped, DICT, name, 4.0, -4.0, -1, flag, 0.0, false, false, false) end

local function startScene()
    local d, model = Config.Stores[here.i], Rob.model('p_poly_bag_01_s')
    if not here or not DoesEntityExist(here.ped) then return end
    dropBag()
    here.scene = CreateSynchronizedScene(d.pos.x, d.pos.y, d.pos.z, 0.0, 0.0, d.heading, 2)
    SetSynchronizedSceneHoldLastFrame(here.scene, true)
    FreezeEntityPosition(here.ped, false)
    TaskSynchronizedScene(here.ped, here.scene, DICT, SCENE, 4.0, -1.5, 157, 16, 1000.0, 0)
    if here.till then PlaySynchronizedEntityAnim(here.till, here.scene, SCENE .. '_till', DICT, 4.0, -4.0, 137, 1000.0) end
    if model then
        local pos = origin(SCENE .. '_bag')
        here.bag = CreateObjectNoOffset(model, pos.x, pos.y, pos.z, false, false, false)
        SetEntityVisible(here.bag, false, false)
        SetEntityCollision(here.bag, false, false)
        PlaySynchronizedEntityAnim(here.bag, here.scene, SCENE .. '_bag', DICT, 4.0, -4.0, 137, 1000.0)
        SetModelAsNoLongerNeeded(model)
    end
end

-- Keeps the animation where the server says it is.
local function followScene(s)
    if not here.scene or not IsSynchronizedSceneRunning(here.scene) then return end
    local want, at = (s.look == 'bag' and 1.0 or Rob.phase(s)) * HANDOVER, GetSynchronizedScenePhase(here.scene)
    if math.abs(want - at) > 0.04 then SetSynchronizedScenePhase(here.scene, want) end
    SetSynchronizedSceneRate(here.scene, s.look == 'bag' and 0.0 or s.rate / Config.FillSeconds * HANDOVER * GetAnimDuration(DICT, SCENE))
    if here.bag and want > 0.44 then SetEntityVisible(here.bag, true, false) end
end

local LOOKS = {}
function LOOKS.idle() end
function LOOKS.fill(first)
    if not first then say('SHOP_SCARED_START') end
    startScene()
end
function LOOKS.bag(first)
    if first then startScene() SetSynchronizedScenePhase(here.scene or -1, HANDOVER) end
    TaskHandsUp(here.ped, -1, 0, -1, true)
    if not first then say('SHOP_SCARED_END') end
end
function LOOKS.cower()
    dropBag()
    anim('cower_loop', 1)
end
function LOOKS.fled(first)
    local ped, c = here.ped, Config.Stores[here.i].cower
    dropBag()
    ClearPedTasks(ped)
    FreezeEntityPosition(ped, false)
    if first then
        SetEntityCoordsNoOffset(ped, c.x, c.y, c.z + 1.0, false, false, false)
        return anim('cower_loop', 1)
    end
    say('SCREAM_PANIC')
    TaskFollowNavMeshToCoord(ped, c.x, c.y, c.z, 2.0, -1, 0.25, 0, c.w)
    here.running = GetGameTimer() + 12000
end
function LOOKS.fight(_, s)
    local ped = here.ped
    dropBag()
    ClearPedTasks(ped)
    FreezeEntityPosition(ped, false)
    GiveWeaponToPed(ped, joaat('WEAPON_PUMPSHOTGUN'), 50, false, true)
    SetPedAccuracy(ped, Config.Shotgun.accuracy)
    SetPedCombatAttributes(ped, 46, true) -- never gives up
    SetPedFleeAttributes(ped, 0, false)
    say('SHOP_BRAVE')
    -- Only the copy in the game of the one they are after shoots; the others just show it.
    if s.by == GetPlayerServerId(PlayerId()) then return TaskCombatPed(ped, PlayerPedId(), 0, 16) end
    local player = GetPlayerFromServerId(s.by or 0)
    if player ~= -1 then TaskAimGunAtEntity(ped, GetPlayerPed(player), -1, false) end
end
function LOOKS.dead(_, s)
    if not s.bag then dropBag() end -- a packed bag stays on the counter
    if not IsPedDeadOrDying(here.ped, true) then
        ClearPedTasksImmediately(here.ped)
        FreezeEntityPosition(here.ped, false)
        SetEntityHealth(here.ped, 0)
    end
end

local function apply(s)
    if here.look == s.look then return end
    local first = here.look == nil
    -- Back to normal, or a store that staff made ready: a fresh clerk.
    if not first and s.look == 'idle' then
        remove(here.ped)
        dropBag()
        here.reported, here.scene = nil, nil
        if not makePed() then return end
    end
    here.look = s.look
    here.running = nil
    LOOKS[s.look](first, s)
end

local function step()
    local pos, best, gap = GetEntityCoords(PlayerPedId()), nil, SHOWN
    if loggedIn then
        for i, d in ipairs(Config.Stores) do
            local dist = #(pos - d.pos)
            if dist < gap and Rob.stores[i] then best, gap = i, dist end
        end
    end
    if here and here.i ~= best then leave() end
    Rob.near = best and gap < 15.0 and best or nil
    if not best then return 1000 end
    if not here then
        here = { i = best }
        if not makePed() then here = nil return 5000 end
        makeTill()
    end
    local s, ped = Rob.stores[best], here.ped
    if IsPedDeadOrDying(ped, true) and s.look ~= 'dead' then
        if not here.reported then
            here.reported = GetGameTimer()
            TriggerServerEvent('rsg-storerobbery:server:down', best)
        elseif GetGameTimer() - here.reported > 4000 then -- the server did not count it: a new clerk
            leave()
        end
        return 400
    end
    apply(s)
    if s.look == 'fill' or s.look == 'bag' then followScene(s) end
    if here.running then
        local c = Config.Stores[best].cower
        if #(GetEntityCoords(ped) - vector3(c.x, c.y, c.z)) < 1.8 or GetGameTimer() > here.running then
            here.running = nil
            anim('cower_loop', 1)
        end
    end
    if s.look == 'idle' and not here.greeted and gap < 6.0 then
        here.greeted = true
        say('SHOP_GREET')
    end
    return s.look == 'fill' and 200 or 400
end

CreateThread(function()
    while true do
        local ok, wait = pcall(step)
        if not ok then print(('^1[rsg-storerobbery] %s^0'):format(wait)) wait = 5000 end
        Wait(wait)
    end
end)

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then leave() end end)
