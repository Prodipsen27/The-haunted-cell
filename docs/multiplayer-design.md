# Last Light Ferry | Multiplayer implementation specification

**First playable target.** Two phones join one private session, choose the same shelter and see one claim succeed. One player builds a light source. The other settles next door and diverts charge across the canal to keep it running. A server-controlled fog creature moves between docks and can interrupt the transfer. Both phones receive the same ending, including after either one reconnects.

This is an original portrait mobile strategy game. Its rules, setting, layout, player count, timings, protocol and numerical values are proposed starting points. The [APK analysis](apk-analysis.md) documents the observations behind the design.

## 1. Shape of a round

Four keepers occupy a ring of six floating stations. A fifth seat controls the Drift, a moving bank of fog. Keepers restore the ferry signal by accumulating **240 light** before the last departure. The Drift wins by shutting every occupied station down or running out the clock. A keeper can spend scarce charge on their own beacon or send it to a teammate. The Drift can see active links and interrupt one by moving through its source dock.

| Rule | Decision for the first release |
|---|---|
| Players | 2–5 humans in a private lobby. Unfilled seats become clearly marked bots when the host starts. At least one human keeper is required. |
| Co-op | Reserve the Drift for AI. Two to four people control keepers. |
| Versus | One person reserves the Drift. One to four people control keepers. |
| Camera | Portrait overview of the whole harbor. Tap a station to inspect it. No hidden information about positions, health or links. |
| Clock | 10 authoritative ticks per second. 20 seconds to settle, then 300 seconds of fog. No reward for time outside a match. |
| Scope | One map, one shared objective, one active ability per side, private invitations and temporary reconnects. No account progression is needed to play. |

### Why these boundaries follow from the APK

| APK observation | Risk if used directly across devices | Decision |
|---|---|---|
| Timer-driven local roster | Two devices could invent different occupants. | Server holds one roster and names the controller of every seat. |
| Room-indexed resource counters | Two spends could both pass an old affordability check. | Check current balances and commit debit plus construction in one server operation. |
| AI checks rooms and planned expenditures | Running bots on every phone creates divergent decisions. | One server bot per unattended seat, using the same command validators as humans. |
| Local callbacks resolve attack, escape and game over | A delayed animation could change the winner. | Resolve effects at defined ticks and publish one final result. |
| Locale-dependent equipment IDs | A purchase can identify a different item in another language. | The server loads a versioned gameplay catalog. Translation keys only affect presentation. |
| Room discovery and mutable walkability | An accepted route can become invalid mid-action. | Stable dock IDs, server-owned paths and rechecks at arrival. |

## 2. Harbor and controls

The playable graph has six dock junctions `J0…J5` in a cycle, a central pier `P` and six station interiors `S0…S5`. All junctions connect to P. Each station connects only to its own junction. Cycle indices wrap modulo six. Keys are persistent map IDs. A screen resize changes projected coordinates only.

```mermaid
flowchart TB
    S0 --- J0
    S1 --- J1
    S2 --- J2
    S3 --- J3
    S4 --- J4
    S5 --- J5
    J0 --- J1 --- J2 --- J3 --- J4 --- J5 --- J0
    P --- J0
    P --- J1
    P --- J2
    P --- J3
    P --- J4
    P --- J5
```

Draw the ring as a hexagon with J0 at the top and increasing IDs clockwise. Place the station cards outward from their junctions. The pier sits at the center, with a shared signal lens showing progress. In setup, touch an empty station for its route preview and tap **Settle**. Only the server's arrival event grants ownership. Display other approaching keepers as moving markers.

**Movement.** Keepers begin at P and travel P → Ji → Si. Each edge takes 10 ticks. A keeper may change their destination while idle at P. Once traveling, the trip finishes before another order. A failed claim returns the keeper to P in 20 ticks. A settled keeper remains inside until the station fails. The Drift begins at P when fog starts. It travels only on the pier and ring, at 15 ticks per edge. Pick a shortest path by breadth-first search with neighbors sorted by ID. Complete the current edge before replacing a route. The Drift acts at junctions, never inside a station.

**Claim conflicts.** Resolve all arrivals for the same station together. Ignore seats already assigned elsewhere. A station with an owner rejects every new claim. For an empty station, sort eligible arrivals by a cyclic priority starting at `(matchSeed + tick) mod 4` over keeper seats 0–3. The winner activates the station. Losers receive `CLAIM_LOST` with the new owner and their return tick. No currency has been spent. At tick 200 assign each remaining unsettled keeper the lowest vacant station in that same priority order, canceling outstanding trips. Six stations guarantee two spares.

### Screen behavior

| Situation | Visible and actionable state |
|---|---|
| Lobby | Room code, role, connection status, human or bot label, ready toggle and start eligibility. Changing roles clears readiness. |
| Setup | Countdown, available stations, in-transit markers, destination preview and **Settle**. After losing a claim, highlight the nearest two unclaimed destinations. |
| Settled | Shared light and time at top, ring in the center, local integrity and balances above a bottom action tray. Select a slot to view effect, price and any missing requirement. |
| Support | Choose **Send charge**, then a lit neighboring station. Show arrival tick, delivery amount and the route highlight. A broken line and text identify interruption. |
| Drift | Tap a junction to preview travel time, tap again to commit. Show the next erosion pulse and surge cooldown. |
| Connection lost | Keep the last confirmed board visible, label it reconnecting and disable spending. Replace it atomically after a full state arrives. |
| Station lost | The keeper watches the shared board and can inspect surviving teammates. Never issue bot orders from a spectator. |
| Result | Show winning side, cause, completion time, team light, each keeper's delivered charge and each station's survival time. Rematch creates a fresh match ID. |

Use text or shape in addition to color for control, connection and damage indicators. Keep important actions at least 48 logical pixels across, respect device insets, and offer reduced motion. A button press can animate immediately. Ownership, payment and destruction visuals wait for confirmation.

## 3. Server rules

### Time and phases

| Tick | Phase | Rules |
|---|---|---|
| Before 0 | Lobby | Host chooses co-op or versus. All human seats must be ready. Freeze roster, map, seed and rule hash on start. |
| 0–199 | Setup | Travel and claims only. A claim grants the starter kit once. No production or damage yet. |
| 200 | Fog begins | Finish fallback assignments, create the Drift and enable orders. First production and damage pulse is tick 210. |
| 210–3200 inclusive | Fog | Resolve movement every tick. Resolve production, erosion and emission every 10 ticks. Tick 3200 is the 300th and last pulse. |
| On terminal decision | Finished | Freeze state, commit result and expose it for rejoin. Reject further gameplay commands. |

### Station ledger

Every new station starts with 80/80 integrity, 24 scrap, 6 charge, a free dynamo, an empty beacon socket and two empty utility sockets. Scrap and charge are integers capped at 150 and 40. Excess production dissipates. The team light counter starts at zero. Save the actual credited and delivered values for statistics.

| Catalog ID | Price in scrap / charge | Prerequisite | Effect |
|---|---:|---|---|
| `beacon_1` | 16 / 2 | Empty beacon socket | Every third global pulse consume 2 charge and add 1 light if funded. |
| `beacon_2` | 38 / 8 | Beacon 1 | Replace the old output with 2 light for 3 charge on the same schedule. |
| `dynamo_2` | 30 / 3 | Starter dynamo | Raise charge generation from 1 to 2 per pulse. |
| `salvage` | 22 / 2 | Free utility socket | Raise scrap production from 2 to 3 per pulse. |
| `seal` | 26 / 4 | Free utility socket | Reduce each incoming erosion pulse by 2, to a minimum of 1. |
| `mender` | 34 / 5 | Free utility socket | After damage, spend 1 charge to restore up to 2 missing integrity on a surviving station. |
| `reinforce` | 28 / 4 | Base hull | Increase capacity and current integrity by 30 once. |

Each utility is unique per station. A utility occupies its socket for the round. Upgrades replace the previous tier and grant no retroactive income. There is no sale path in these rules. Purchases take effect in the same tick before production, so a player must already have the quoted resources. A missing resource blocks the whole operation. A lone survivor with a tier-two beacon has a theoretical ceiling of 200 light over a full round, which makes early cooperation valuable.

**Keeper ability — divert charge.** A keeper can send 6 charge to an active station at the next or previous ring index. Both stations must be active and the Drift must be away from the source junction. Require at least 6 free receiver capacity at issue. Debit 6 immediately, create a transfer due in 20 ticks and set the source cooldown to 80 ticks. A source can have at most one pending transfer. Crossing or occupying the source junction during transit cancels it. Losing either endpoint also cancels it. Canceled charge dissipates. On arrival deliver up to remaining capacity and record the actual amount. Transfers resolve before normal production. Cooldowns persist after cancellation.

**Drift pressure.** A stationary Drift at the junction of an active station deals 5 integrity loss on each pulse. From pulse 121 onward it deals 7, and from pulse 241 onward it deals 9. An edge in transit deals zero. A Drift that arrives and stops on a pulse can deal damage immediately. A route passing through a junction interrupts transfers there even if the Drift continues onward. The Drift can hold its position indefinitely.

**Drift ability — surge.** At an occupied junction, spend a ready cooldown to add 4 erosion to the next three pulses. Record the target junction and a pulse count. Leaving that junction cancels the remaining bonus. The cooldown ends 180 ticks after casting. Apply the seal reduction after the bonus. Show the affected station a three-segment warning.

**Defensive use of transfers.** If a station receives at least 1 charge while the Drift is at its junction, the incoming light also restores up to 12 missing integrity immediately. Only one restoration per receiving station per tick is allowed. A second transfer on the same tick still delivers charge. This gives keepers a reason to reserve charge for a neighbor facing a surge.

**Failure and success.** At zero integrity mark a station lost, clear its outgoing and incoming transfers, disable its production and move its keeper to watching. A mender cannot revive a lost station. At the end of every tick, first award keepers victory at 240 or more light. Otherwise the Drift wins when zero active stations remain during fog or when tick 3200 ends. A final valid emission counts on the deadline. A station destroyed on that pulse cannot emit.

### Tick execution order

1. Read the server's monotonic clock, advance exactly one integer tick and apply pending controller changes. Close the input batch. Late arrivals enter the next tick.
2. Advance existing travel, collect junction crossings, resolve keeper arrivals and claims, and perform the phase transition if due. Interrupt affected transfers before delivering any due at this tick. Resolve deliveries by ascending source ID, including any defensive restoration.
3. Run eligible bot decisions. Merge accepted human and bot requests in cyclic seat order, one gameplay command per seat per tick. Validate each against the state left by earlier commands. Start new travel after collecting crossings. Check same-tick crossing flags when accepting a transfer.
4. If this is a pulse, credit scrap and charge, resolve erosion and remove destroyed stations. Apply menders, then eligible beacon emissions in station ID order. Evaluate every surviving station before deciding the result.
5. Evaluate the terminal conditions. Increment the world revision once for the tick. Record command outcomes and publish state or the final result.

Use integer arithmetic. Global pulse number equals `(tick - 200) / 10` on eligible ticks only. A cooldown with `readyTick = 500` is usable at 500. A rejected order consumes no materials or cooldown. A new command accepted on a pulse can affect that pulse. A transfer sent after the movement step cannot arrive until its future due tick.

### Numerical checks for a first playtest

* At tick 200 a keeper buys a beacon. The remaining balance is 8 scrap and 4 charge. At 210 and 220 production raises it to 12 and 6. At 230 it reaches 14 and 7 before the first emission, then 14 and 5 with one team light.
* Three uninterrupted tier-one beacons produce 240 light on pulse 240, tick 2600. Four reach it on pulse 180, tick 2000. Two produce 200 by the deadline. These upper bounds ignore attrition and expenditure.
* A bare 80-integrity station survives 15 early pulses and fails on pulse 16 of uninterrupted contact. A seal lowers early erosion to 3, extending that count to 27. A funded mender plus seal reduces the net loss to 1 until charge runs out. Destruction precedes repair.
* A station starting a pulse with 3 integrity, seal and mender still fails to base erosion of 5. The shielded damage is exactly 3. This case catches accidental revival when effects are reordered.

Record whether support is useful, whether adjacent claims dominate and how long eliminated players wait. The values above establish deterministic test cases. Win rates require playtesting.

## 4. Implementation boundaries

Use a 2D portrait client and a single authoritative match process per room. A practical first implementation uses TypeScript for rules, a Laya-compatible renderer for Android and a Node server with a WebSocket transport. The rules module depends on integer state and commands only. It can run headlessly for tests. A process can own multiple rooms as long as a given match has one writer.

```mermaid
flowchart LR
    A["Phone A"] <-->|"commands / state"| G["Session gateway"]
    B["Phone B"] <-->|"commands / state"| G
    G --> M["Match queue · one writer"]
    AI["Server bots"] --> M
    M --> S["Tick simulation"]
    S --> P["Snapshot publisher"]
    P --> G
    S --> R["Final results · unique match ID"]
```

| Data | Sole writer | Client responsibility |
|---|---|---|
| Identity and seat lease | Session gateway | Store the opaque reconnect credential in app-private storage. |
| Lobby and ready state | Room owner process | Render the server roster and send role preferences. |
| Time, travel and location | Simulation | Interpolate between confirmed edges and display remaining time. |
| Scrap, charge, purchases, effects, health and result | Simulation | Draw confirmed values and pending actions. |
| Bot choices | Server bot controller | Mark bot-controlled seats, including temporary takeovers. |
| Zoom, camera, sound, locale and reduced motion | Device | Save preferences locally. |

### Minimal state contract

| Record | Required fields |
|---|---|
| Match | `matchId, protocol, rulesHash, mapId, seed, phase, tick, revision, teamLight, result` |
| Seat | `seatId, role, controller, connectionEpoch, controlFromTick, lastProcessedSeq, stationId, status` |
| Movement | `seatId, from, to, departTick, arriveTick, remainingRoute, pendingDestination` |
| Station | `stationId, ownerSeat, status, integrity, maxIntegrity, scrap, charge, hullTier, dynamoTier, beaconTier, utilitySlots, divertReadyTick, buildRevision` |
| Transfer | `transferId, sourceId, targetId, amount, dueTick` |
| Drift | `seatId, junction, movement, surgeJunction, surgePulsesLeft, surgeReadyTick` |
| Result | `matchId, winner, reason, finishedTick, finalRevision, teamLight, perSeatStats` |

Use `null` for missing ownership, destination or result. Keepers have seats 0–3. The Drift occupies seat 4. Station IDs are 0–5. A movement record replaces a stationary position for the duration of travel. A lost station retains its owner for statistics. Keep credentials, handshake challenges and cached command receipts out of public snapshots. Increment buildRevision only after structural changes, so regular income cannot invalidate an open build menu.

## 5. Protocol and reconciliation

Use one ordered, encrypted WebSocket connection per device. A private-room code locates the lobby. A session credential binds the device to its seat. The server assigns the acting seat from the connection. Reject incompatible protocol versions and rule hashes before readiness. Hash a canonical serialization of gameplay rules, map, timing and catalog, excluding translated strings and presentation assets.

| Direction | Message | Fields and effect |
|---|---|---|
| Client → server | `create`, `join` | Protocol, rules hash, preferred role and room code for join. Return a seat and private reconnect credential. |
| Client → server | `ready`, `start` | Desired ready state or host start request with expected lobby revision. Refuse a stale roster. |
| Server → client | `roster` | Lobby revision, roles, owners, connectivity and readiness. Publish on every lobby change. |
| Server → client | `begin` | Match ID, server tick, seed, map, rule hash and full state. |
| Client → server | `command` | Match ID, connection epoch, monotonically increasing sequence, operation and typed arguments. |
| Server → client | `receipt` | Sequence, processing tick, status, reason and committed revision. Send only to the issuer. |
| Server → client | `state` | Full public match state, current tick and revision. Include the receiver's last processed sequence separately. |
| Client → server | `resume` | Match ID, private credential and last seen sequence. Rotate the credential on success and send a new epoch, state and recent receipts. |
| Server → client | `finished` | Final state and committed result. A second delivery replaces the same result view. |

### Gameplay command catalog

| Operation | Arguments | Server checks beyond identity and sequence |
|---|---|---|
| `settle` | `stationId` | Setup, keeper at pier, valid unowned destination. Check ownership again on arrival. |
| `build` | `stationId, itemId, slot, expectedBuildRevision` | Fog, active owner, legal socket and prerequisite, correct revision, sufficient balances. Slots are `beacon`, `dynamo`, `hull`, `utility0` and `utility1`. |
| `divert` | `targetId` | Active owner, adjacent live target, source safe, sufficient charge, capacity and cooldown. Infer source from seat. |
| `travel` | `junctionId` | Fog, Drift seat, legal destination. Route to J0–J5 or P. A changed order replaces the pending destination at the next node. |
| `surge` | Empty | Fog, stationary Drift at an active station, cooldown ready. Infer target from state. |

Example of an already settled keeper purchasing the first beacon:

```json
{
  "type": "command",
  "matchId": "m17",
  "epoch": 1,
  "seq": 2,
  "op": "build",
  "args": {
    "stationId": 3,
    "itemId": "beacon_1",
    "slot": "beacon",
    "expectedBuildRevision": 0
  }
}
```

```json
{
  "type": "receipt",
  "matchId": "m17",
  "seq": 2,
  "tick": 200,
  "status": "accepted",
  "revision": 201
}
```

In this trace the world starts at revision 0 before tick 0. At revision 201 station 3 has build revision 1, 8 scrap, 4 charge and beacon tier 1. The receipt retires the request. The state message supplies the balances. If state arrives first, render its values and suppress any second deduction on receipt.

### Exact retry behavior

1. Bound incoming frames to 4 KiB. Validate the envelope, argument shape, type, finite integer ranges, known operation and current match and epoch. Discard unknown fields by rejecting the frame. Do not advance sequence on a malformed envelope.
2. Each seat starts with sequence 1. Maintain one pending command per seat. Duplicate pending sequences with the same payload share a result. A new sequence while busy gets `BUSY` and may retry. A gap gets `EXPECTED_SEQ` with the next expected number. Neither consumes a sequence.
3. Cache the last 64 processed outcomes by match, seat and sequence with a canonical operation-and-arguments digest. A repeated sequence with identical content gets the previous receipt. A different payload gets `SEQ_CONFLICT`. Older evicted requests get `RESYNC` and the full state. Never reapply them.
4. At execution time recheck control, state, cost and target. Record a final rejection such as `WRONG_PHASE`, `NOT_OWNER`, `STALE_BUILD`, `OCCUPIED`, `INSUFFICIENT`, `BLOCKED` or `COOLDOWN` with the processed sequence. Both accepted and final rejected commands advance the watermark. A failed room arrival is a later state event because the original travel itself succeeded.
5. Store debit, upgrade, build revision, receipt and watermark in the same single-writer step. Publish after the tick finishes. During reconnect use the new epoch for any retry and compare the original operation digest. A bot has its own command stream and never advances a human watermark.

### State delivery and mobile reconnect

* Publish a full snapshot every two ticks, immediately after a claim, controller change or terminal event, and upon resume. Combine multiple triggers in a tick. At a target 4 KiB per snapshot and five regular sends per second, budget about 20 KiB/s per phone and 100 KiB/s for five before overhead and extra sends. Measure actual encoded payloads.
* Discard older revisions. Render movement 200 ms behind the latest estimated server clock, interpolate along the confirmed edge and clamp at its end. Never extrapolate into ownership or combat. Drop superseded unsent snapshots for a slow connection. Keep receipts and final results ordered.
* Exchange a heartbeat every 2 seconds. After 6 seconds without a response, or an explicit transport close, mark disconnected. Existing travel and production continue. At 30 ticks after disconnection grant bot control. Keep the human seat reserved for 600 ticks after disconnection. At expiry make the bot permanent for that round.
* On authorized resume before expiry, atomically replace the old connection, rotate epoch and activate human control at the next tick. Cancel unprocessed old-epoch input and pending bot decisions for that tick. Return the last processed human sequence. If a tap was unprocessed, let the player confirm it again against current state. A completed transfer or cooldown survives handoff.
* Lobby host departure transfers host controls to the lowest connected human seat. A running match has no dependency on the host phone. If all humans disconnect, continue through the longest outstanding reservation, then abandon the match if nobody returns. An already finished result takes precedence.
* Persist results under a unique match ID before announcing victory. A retry of the same finalization reads the existing record. During a write failure, freeze simulation and retry from the same pending result. The prototype keeps live rooms in memory. If the process dies before a durable result, mark that room interrupted and award nothing. A completed result can be retrieved after restart using its authorized session record.

## 6. Bot behavior and test plan

**Keeper bot.** Every 10 ticks, choose at most one action. During setup prefer a free station next to an occupied friendly station and break ties by station ID. During fog buy a first beacon, then prioritize an affordable seal under attack, a mender if already sealed and under attack, or a transfer to an adjacent active beacon with fewer than 2 charge when the sender has at least 12. Otherwise save for a dynamo upgrade, then a beacon upgrade. If no action is legal, wait. Read the same public snapshot available to a human.

**Drift bot.** Every 10 ticks consider active stations. Assign 4 points per beacon tier, add 3 if a transfer is leaving the station, add 2 if integrity is below half, then subtract one point per shortest-path edge. Choose the highest score, breaking ties by station ID. Hold a selected target for at least 40 ticks unless it fails. Travel toward it, then surge when ready. Avoid issuing a fresh order while already traveling to that target.

### End-to-end acceptance cases

| Case | Inputs | Required observation |
|---|---|---|
| 01 · Two live clients | A and B join the same room on different devices. With seed 0, seats 0 and 1 request S3 at tick 0. | Both arrive at 20. Seat 0 owns S3. Seat 1 returns to P at 40. Both boards show exactly one owner and one starter kit. |
| 02 · Fallback | One human never settles. Another is returning at tick 200. | All four keepers receive unique stations. No delayed arrival can steal one. |
| 03 · Retry | Deliver the sample build twice, then repeat the same sequence with a different catalog ID. | One debit, one upgrade, identical receipts for duplicates and a conflict for the changed payload. |
| 04 · Stale menu | Open a build menu, let takeover change the socket and submit the old revision after return. | Reject with `STALE_BUILD`. No debit or cooldown change. |
| 05 · Transfer race | Schedule delivery for tick 260. The Drift crosses the source on tick 260. | Cancel before credit. Source spent 6 once. Target receives only its normal production. |
| 06 · Capacity | A destination has 34 charge at dispatch and 35 immediately before receipt. | Credit 5, record 5 delivered and cap at 40 after production. |
| 07 · Destruction | A sealed, powered station has 3 integrity before an early attack. Mender and beacon are due. | Lose the station. No repair or light from it. |
| 08 · Deadline | Set team light to 239 before tick 3200 with a surviving funded tier-one beacon. Repeat with no funded beacon. | First run ends at 240 with keeper victory. Second ends by timeout. |
| 09 · Handoff | Close a client at 400. Resume at 450 and submit stale input from the prior connection. | Bot starts at 430. Human takes over at 451. Exactly one controller can change the station per tick. |
| 10 · Expiry | Disconnect at 400 and attempt to reclaim at 1000. | Reservation has expired. The bot remains the sole actor for that seat. |
| 11 · Mixed devices | Different locales, portrait aspect ratios and frame rates. Apply the same server snapshots to both. | Identical logical IDs, costs, positions, balances and terminal result. Both devices can operate the bottom tray. |
| 12 · Network stress | Inject 200 ms round-trip latency, irregular 500 ms stalls, a lost connection after a committed spend and one 15-second background interval. | No duplicate spend. On resume, compare normalized public state at a common revision. |
| 13 · Result retry | Interrupt acknowledgement after result storage. Reopen on both devices. | One durable row, same winner and result ID on both devices. |
| 14 · Bot parity | Replay the same ordered inputs including bot commands with a fixed rules hash and seed. | Equal state hash after each tick, excluding credentials and wall-clock timestamps. Report the first differing field. |
| 15 · Coordinated rescue | Two neighbors deliver on the same early pulse to an unsealed, unmodified station at 3 integrity and 0 charge under ordinary attack. | Both deliveries fit. Restore 12 once, then take 5 damage. The station survives with 10 integrity. |

### Build sequence

1. **Prove shared ownership.** Implement a headless room, fixed clock, two clients, claims and full snapshots. Pass cases 01 and 02 before adding art. Show match ID, revision, seat and owner on a debug overlay.
2. **Prove economic correctness.** Add the catalog, receipts, caps, production and role checks. Verify the tick-230 example and cases 03–04. Log sequence, tick, reason and before/after balances for each processed purchase.
3. **Make the round finish.** Implement the Drift, transfer interruption, menders, tiers, objectives and both bots. Pass cases 05–08 and 14. Play one human-versus-human session and one co-op session.
4. **Handle mobile interruptions.** Add heartbeat, epoch handoff, resume and durable results. Pass cases 09–13. Measure snapshot sizes, queue depth and tick duration under five connected clients.
5. **Finish presentation.** Replace temporary geometry with original harbor art, distinct sound cues for arrival and interruption, readable cooldowns and a reduced-motion mode. Repeat the two-device test with the debug overlay hidden.

The release criterion is one completed round from a private invitation through a reconnect to an identical server-recorded outcome on two independently controlled phones.
