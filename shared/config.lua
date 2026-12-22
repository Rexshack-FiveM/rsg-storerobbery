Config = {}

-- Who can rob, and how often.
Config.PlayerCooldown = 20   -- minutes before the same character can start another robbery. Helping in someone else's is always possible
Config.StoreCooldown = 30    -- minutes before the same store has money again
Config.ClerkMinutes = 5      -- minutes after a robbery before the clerk is back at the counter
Config.MinPolice = 0         -- players working as police needed before a store can be robbed (0: none)
Config.BlockedJobs = { 'police', 'ambulance' } -- whoever is working one of these cannot rob or threaten
Config.Harmless = { 'weapon_flashlight' }      -- items in hand that do not scare anybody

-- Threatening the clerk.
Config.AimDistance = 7.0     -- metres from the counter
Config.AimSeconds = 1.0      -- hold the weapon on the clerk this long to start
Config.FillSeconds = 30      -- to fill the bag at normal speed. The slowest is 25% below that speed, the fastest 75% above it
Config.LetGoSeconds = 6      -- nobody threatens the clerk for this long: they run, or fight back (fight in shared/locations.lua)
Config.Fear = {
    talk = 0.6,              -- speed while somebody talks into their microphone
    shout = 0.25,            -- added by a press of the shout key
    shot = 0.35,             -- added by a shot. It also sets off the alarm at once
    fade = 0.1,              -- lost again every second
}
Config.Shotgun = { accuracy = 10, health = 160 } -- a clerk who fights back. 100 is dead, 200 is a normal player at full health

-- The clerk ran or is down: the register can be emptied by hand.
Config.RegisterSeconds = 12
Config.RegisterShare = 60    -- percent of what the clerk would have packed

Config.UseTarget = true      -- rsg-target for the bag and the register; without it a prompt and the E key are used
Config.Reach = 2.0           -- metres from the bag and the register

Config.EscapeDistance = 250.0 -- get the bag this far from the store to be paid
Config.EscapeMinutes = 10     -- or it is lost

-- What is in the register, in dollars. rsg-economy's fare multiplier is applied on top.
Config.Pay = { min = 120, max = 240 }
Config.PayTo = 'cash'        -- 'cash' or 'bank'

-- Reputation for a finished robbery (needs rsg-reputation): points per track. Negative numbers take reputation away. false for none.
Config.Reputation = { street = 2, citizen = -2 }

-- The alarm tells everybody working as police which store it is.
Config.PoliceAlert = true
Config.PoliceJob = 'police'
Config.AlarmSeconds = 8      -- after the start. A shot sets it off at once
Config.PoliceBlip = { sprite = 161, colour = 47, scale = 1.0, seconds = 180 } -- on their map; false for none

Config.Ace = 'rsg.admin'     -- permission for the staff command
Config.TestCommand = 'storerobbery' -- /storerobbery <1-20>: makes that store ready, clears your cooldown and sets a waypoint (false for none)

Config.PanelPosition = 'right' -- the on-screen panel: 'right', 'left', 'top-left' or 'top'

-- Discord log (rsg-core webhook channel "storerobbery").
Config.LogStart = true
Config.LogPaid = true
Config.LogLost = false       -- a bag that was lost on the way
Config.LogAdmin = true       -- the staff command
