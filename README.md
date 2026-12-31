# rsg-storerobbery

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

Store robberies: a quick, illegal way to make money, alone or with friends. The 20 stores, the clerks, what they look like, the animation and the way fear makes them faster are the ones GTA Online uses.

1. Go into one of the 20 stores (24/7, LTD, Rob's Liquor, Liquor Ace, Scoops) with a weapon in your hand and **aim at the clerk** for a second.
2. **Keep the weapon on the clerk.** They only pack while somebody threatens them. The more afraid they are, the faster it goes:
   - talk into your microphone, or press `E` to shout;
   - fire a shot. That scares them most, but it sets off the police alarm at once.
3. **Take the bag** from the counter when it is full.
4. **Get away.** You are paid when you are 250 metres from the store.

Take your weapon off the clerk for 6 seconds and they run to the back, or pull a shotgun (10 to 30% of the time, depending on the store). If the clerk ran or is down, you can empty the register yourself. That takes 12 seconds and gives 60% of the money.

A full bag is worth $120 to $240 in cash and takes 17 to 40 seconds to pack. Whoever carries it gets all of it, so agree on the split first. If you are knocked out on the way, it is gone.

## Install
1. Requires rsg-core 2.13.1 or newer (it adds the Discord channel) and rsg-inventory (it tells the server what is in your hand). rsg-target, rsg-economy and rsg-reputation (1.2.7 adds the text) are used when they run. Add `ensure rsg-storerobbery` to server.cfg after rsg-core and rsg-inventory.
2. No database tables and nothing to import.

Settings: `shared/config.lua`. The stores are in `shared/locations.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

To try it: `/storerobbery 9` (1 to 20, permission `rsg.admin`) makes that store ready, clears your cooldown and sets a waypoint.

See DOCS.md for details.

## Police and reputation
- **Police alarm:** 8 seconds after the start, or at the first shot, everybody working as police is told which store it is and gets a mark on the map for 3 minutes. Turn it off with `Config.PoliceAlert = false`. `Config.MinPolice` can require police to be working first (off).
- Whoever is working as police or medic cannot rob.
- **Reputation:** whoever brings the bag away gets 2 Street points and loses 2 Citizen points, when rsg-reputation is running. Change it with `Config.Reputation`, or set it to `false`.

## Discord log
Uses the shared webhook system of rsg-core, channel `storerobbery`. Set `set rsg_webhook_storerobbery "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: robberies started (`Config.LogStart`), bags brought away with the pay (`Config.LogPaid`), the staff command (`Config.LogAdmin`) and, off by default, bags lost on the way (`Config.LogLost`).

## 1.1.0: security cameras
With rsg-cctv running, the camera of the store decides what the police hear. When it works, they also get a description: how many people it saw and how many had their face covered, with the details in the tablet. When it was shot or the power was cut, they only hear which part of the map it is, without the exact store, the blip or a description. Without rsg-cctv nothing changes.

## 1.2.0: getaway drivers
With rsg-getaway running, another player who drives the car in which the robber gets away earns a cut on top. The robber loses nothing. For other resources: the server event `rsg-storerobbery:server:paid (src, store, amount)` follows every paid robbery.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
