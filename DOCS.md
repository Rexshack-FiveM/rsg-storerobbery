# rsg-storerobbery documentation

> **For FiveM for GTA V Enhanced only.**

## Overview
Robberies of 20 stores. The server decides which registers have money, how full the bag is, whether the clerk is still there, who has the bag and what it pays. Clients report that they threaten the clerk and act out what the server says.

## Requirements
rsg-core 2.13.1 or newer (Discord channel `storerobbery`) and rsg-inventory (weapon in hand). Optional: rsg-target (without it a prompt and the E key are used), rsg-voice, rsg-economy, rsg-reputation.

## A robbery
| `look` | What happens |
|---|---|
| `idle` | The clerk is at the counter |
| `fill` | The clerk packs while somebody threatens them |
| `bag` | The bag is on the counter |
| `fight` | The clerk was let go and has a shotgun |
| `fled` | The clerk ran to the back. The register can be emptied by hand |
| `dead` | The clerk is down. The register can be emptied by hand, or the packed bag taken |
| `cower` | The robbery is over |

- **Speed:** 0.75 while the clerk is threatened, plus fear, up to 1.75 (the limits the game uses). A full bag takes `FillSeconds` divided by the speed. Talking keeps fear at `Fear.talk`; a shout or a shot adds to it; it fades by `Fear.fade` a second. Nobody threatening: speed 0, and after `LetGoSeconds` the clerk runs or fights.
- Friends can threaten the clerk or take the bag. Only the one who starts gets a cooldown.
- The robbery ends without pay when no player who could take the money has been within 40 metres for 45 seconds, or after 10 minutes.
- The clerk is back after `ClerkMinutes`, the money after `StoreCooldown`. Both count from the end of the robbery.
- Shooting a clerk in a store that cannot be robbed (empty register, cooldown, on duty) gives nothing. The clerk is back after `ClerkMinutes`.
- Buying in the stores of rsg-inventory is not changed by a robbery.

## Getting away
The carrier has to be `EscapeDistance` metres from the store within `EscapeMinutes`. Being knocked out, logging out or running out of time loses the bag.

## Pay
- A random amount from `Config.Pay`, times rsg-economy's fare multiplier, to `Config.PayTo`. Ledger reason: `crime:storerobbery`.
- Emptied by hand: `RegisterShare` percent of it.

## Configuration
`shared/config.lua`:
| Option | Purpose |
|---|---|
| `PlayerCooldown`, `StoreCooldown`, `ClerkMinutes` | Timers in minutes |
| `MinPolice` | Players working as police needed to start (0: none) |
| `BlockedJobs`, `Harmless` | Jobs that cannot rob, and items in hand that scare nobody |
| `AimDistance`, `AimSeconds` | How close, and how long to aim to start |
| `FillSeconds`, `LetGoSeconds`, `Fear` | How fast the bag fills and when the clerk is let go |
| `Shotgun` | Accuracy and health of a clerk who fights |
| `RegisterSeconds`, `RegisterShare` | Emptying the register by hand |
| `UseTarget`, `Reach` | rsg-target or prompts, and the distance |
| `EscapeDistance`, `EscapeMinutes` | Getting away |
| `Pay`, `PayTo` | What is in the register |
| `Reputation` | Points per track for whoever is paid, negative to take them (`{ street = 2, citizen = -2 }`), or `false`. Needs rsg-reputation 1.2.7 |
| `PoliceAlert`, `PoliceJob`, `AlarmSeconds`, `PoliceBlip` | The alarm |
| `Ace`, `TestCommand` | Staff command and its permission |
| `PanelPosition` | `right`, `left`, `top-left` or `top` |
| `LogStart`, `LogPaid`, `LogLost`, `LogAdmin` | Discord log switches |

`shared/locations.lua` holds the stores: name, register, where the clerk runs to, `fight` (percent) and what the clerk wears.

## Commands
`/storerobbery <1-20>` (`Config.TestCommand`, permission `Config.Ace`): makes a store ready, clears your cooldown and sets a waypoint.

## Exports
Server: `IsCarrying(src)` (has a bag from a store), `IsBeingRobbed(number)`, `GetStores()` (list of `{ name, robbed, empty }`).

## Database
None. Nothing to import. Robberies and cooldowns are not kept after a restart.

## Security
- Distance, routing bucket, weapon in hand, job and being alive are checked on the server for every step, and callbacks and reports are rate limited.
- The server cannot see where a player aims, so a modified client can claim to threaten the clerk without aiming, or claim that the clerk was hit. It still has to stand at the counter with a weapon. The speed limit and the register timer are measured on the server, so it gains no time or money beyond what a normal player can get.
- A bag is taken off the player before it is paid, and getting away faster than 70 m/s on average is not paid until that time has passed.
- The clerks exist only in each player's own game. Nothing is spawned over the network, so rsg-anticheat's spawn limits do not apply.

## Notes
- Check in game: where the clerks stand, the packing animation with register and bag, aiming with a knife or bat, how hard the shotgun clerk is, where the clerk runs to, and reaching the register by hand.
- Push-to-talk works during a robbery, and talking counts as shouting at the clerk.
- Languages: en, de, el, es, fr, ja, nl, pl, pt-br, ro.

## Discord log
Uses the shared webhook system of rsg-core, channel `storerobbery`. Set `set rsg_webhook_storerobbery "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Events: `start`, `paid`, `lost`, `admin` (`Config.LogStart`, `LogPaid`, `LogLost`, `LogAdmin`). Use `/webhooktest storerobbery` to check it.

## 1.1.0: security cameras
With rsg-cctv running, the camera of the store decides what the police hear. When it works, they also get a description: how many people it saw and how many had their face covered, with the details in the tablet. When it was shot or the power was cut, they only hear which part of the map it is, without the exact store, the blip or a description. Without rsg-cctv nothing changes.

## 1.2.0: getaway drivers
With rsg-getaway running, another player who drives the car in which the robber gets away earns a cut on top. The robber loses nothing. For other resources: the server event `rsg-storerobbery:server:paid (src, store, amount)` follows every paid robbery.

## Support
https://buymeacoffee.com/rexshack · https://rexshack.tebex.store
