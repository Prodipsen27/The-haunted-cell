# Gameplay logic

[Handbook](README.md) · [Game design](game-design.md) · [TRD](trd.md) · [Verification](verification.md)

## Time and state

Run at 10 ticks per second, starting at tick 0. Setup is ticks 0–199. Defense begins at 200 and ends by 3200. A pulse occurs every 10 ticks from 210 through 3200 inclusive. Use integer values throughout. A cooldown is ready at or after its stored expiry tick. World revision starts at 0 before tick 0 and increments once per processed tick.

| Record | Fields |
|---|---|
| Match | ID, seed, phase, tick, revision, deadline, rule hash, result |
| Defender | Seat 0 or 1, status, controller, travel, room ID, command watermark |
| Room | Owner, shutter HP and tier, turret tier, generator tier, supplies, charge, build revision, repair ready tick |
| Hunter | HP, state, location, edge travel, target room, retreat ready tick |
| Travel | From, to, arrival tick, queued route. Standing location is empty while on an edge. |

## Claim and movement

Each defender begins at Desk. A claim command is legal while standing at Desk in setup and targeting an unowned room. The server computes the shortest path with equal routes ordered lexicographically by node ID. Each edge costs 10 ticks. Begin traversing the first edge when the command succeeds. Consecutive edges start at the preceding arrival tick.

A room is granted upon arrival. If arrivals tie for one open room, seat priority begins with (seed + tick) mod 2. The losing defender returns automatically by the same route, with the same edge costs. Once at Desk, they can claim again. At tick 200, cancel unfinished claims and assign unseated defenders to lowest-ID vacant rooms in seat order. A defender gets the starter kit once. Settled defenders stay in their rooms until eliminated.

## Economy and defense

A claimed room starts with 24 supplies, 8 charge, a tier-one generator, a tier-one shutter at 72 HP and an empty turret slot. Balance caps are 160 supplies and 40 charge. Base production credits 2 supplies and 1 charge per pulse. The upgraded generator makes 3 supplies and 2 charge. Income ends on breach. All costs are checked and debited atomically.

| Catalog ID | Supplies / charge | Requires | Result |
|---|---:|---|---|
| turret_1 | 16 / 4 | Empty turret slot | Deals 4 damage per eligible pulse |
| turret_2 | 36 / 8 | Turret 1 | Deals 7 damage per eligible pulse |
| shutter_2 | 28 / 6 | Shutter 1 | Raises cap to 108 and adds 36 current HP |
| shutter_3 | 44 / 10 | Shutter 2 | Raises cap to 152 and adds 44 current HP |
| generator_2 | 32 / 5 | Generator 1 | Increases production on subsequent pulses, including this tick if a pulse is due |

A turret fires only when the hunter is stationed at its room junction and the room has at least 1 charge. Each shot costs 1 charge. It fires before erosion. A valid repair spends 6 supplies to restore up to 16 missing HP. Repair has a 65-tick cooldown. Full integrity rejects the action. A defender may transfer exactly 5 charge to the other active room once every 80 ticks. Reject if the sender lacks 5 or the receiver has less than 5 headroom. The credit is immediate. The receiver's earlier or later execution order within the tick determines whether they can spend it that tick.

## Active defense and solo play

Door EMP is available against a hunting, stationary attacker at the player's own shutter. It costs 6 charge, starts an 18-second cooldown and blocks the next three one-second erosion pulses. The hunter stays in place while stunned and funded turrets keep firing. Invalid or unaffordable attempts do not spend charge. Saving enough charge for the EMP competes with upgrading or sharing power.

Solo mode uses the same match rules and fills seat 1 on the server. The teammate checks for actions every second. It looks for a free shelter after three seconds, favors repair when it can restore the full 16 HP, uses EMP when its shutter is critical, and builds from the shared catalog. It can share charge when the human is low. Solo rounds appear in the same guest history as co-op rounds.

## Hunter

The hunter appears at the service entrance at tick 200 with 180 HP. It cannot enter rooms. Each edge takes 15 ticks. It evaluates targets when idle and once every 50 ticks while attacking. Score active rooms as 12 minus path length in edges plus 4 if the shutter is at or below half HP, minus 2 per turret tier. Ties favor the lower room ID. A change during travel waits until the hunter reaches its planned junction. Elimination of the target invalidates it immediately. Before scoring, the pathfinder excludes all room interiors and the desk.

While stationary at a target junction, erosion starts at 7 HP per pulse, rises to 9 from tick 1400 and 11 from tick 2600. An arrival can attack immediately on a pulse if no edge begins from that junction. At HP 45 or lower, the hunter retreats after taking turret damage unless it has already retreated twice. Cancel erosion that pulse. At the service entrance wait 30 ticks, restore 65 HP up to the cap, and select a target again. Turrets may still fire when the hunter is stationary at a room junction while retreating. A hunter at zero HP never retreats or attacks.

## Ordered tick

1. Apply controller transitions. Move characters, resolve claim arrivals, and enter defense at tick 200.
2. Ingest at most one command per defender. Process seats in cyclic order starting at (seed + tick) mod 2. A bot submits through the same rules. Failed commands change no resources or cooldowns.
3. On a pulse, credit room production. Fire eligible turrets. If the hunter survives, evaluate retreat, then erosion. When a shutter reaches zero, mark that room breached and its owner eliminated. That room's ledger freezes.
4. Resolve the result in order. Hunter at zero means defender victory. Zero active defenders in defense means hunter victory. At tick 3200 any surviving defender means extraction victory. After finalization the state stops advancing.

A bot controlling a defender checks every 10 ticks. In setup it claims the lowest unowned room while idle. In defense it repairs below half HP, buys an affordable first turret, then upgrades the shutter if under attack, generator otherwise, and finally the turret. It tries priorities in order and sends at most one legal command. Its controller state never routes through a guest connection.

## Worked cases

- A turret bought at tick 200 brings the ledger to 8 supplies and 4 charge. With no hunter contact, tick 210 ends at 10 supplies and 5 charge.
- Against a hunter with 4 HP, a funded tier-one turret ends the round before the hunter can destroy a shutter at 1 HP on that pulse.
- At tick 3200, an active defender with 11 shutter HP and an unfunded turret loses if the hunter is at its door. A defender starting with 12 HP survives at 1 and wins by extraction.
