# Multiplayer protocol

[Handbook](README.md) · [TRD](trd.md) · [Gameplay logic](gameplay-logic.md) · [Verification](verification.md)

## Lobby and session

Use versioned JSON over WebSocket. Client frames are at most 4 KiB. Validate object shape, required fields and integer bounds. Reject unknown commands. A six-character room code locates an open lobby. Use a separately generated seat secret and keep its hash server-side. Persist the secret in app-private storage on Android and prefer same-origin session cookies for the mobile web build.

| Message | Fields and effect |
|---|---|
| create | Client sends protocol and rules hash. Server assigns host seat 0 and returns room code and seat credential. |
| join | Client sends protocol, rules hash and room code. Server assigns seat 1 if open. |
| ready | Client sends boolean and expected lobby revision. Server updates readiness for the authenticated seat. |
| roster | Server sends lobby revision, host, seat occupancy, readiness and connection state. |
| start | Host sends expected lobby revision. Both seats must be present, connected and ready. Starting freezes the roster. |
| begin | Server sends match ID, connection epoch, rule hash, seed and initial public state. |
| rematch | Host requests a new lobby with both prior seats invited through their existing sessions. Both ready flags reset. The next start generates a new match ID. |

Readiness clears on a lobby disconnect. The remaining guest becomes host if the old host leaves. Reject stale lobby revisions and return the latest roster. Expire empty lobbies after five minutes. The host connection has no authority over a running match.

## Game commands

A command contains type, matchId, epoch, seq, op and args. Derive the actor from the authenticated connection. Reject mismatched match IDs or epochs before admitting input. Each operation below uses the [server rules](gameplay-logic.md).

| Operation | Arguments | Additional validation |
|---|---|---|
| claim | roomId | Setup, at desk, room exists and is unowned |
| build | itemId, expectedBuildRevision | Defense, room active, catalog item legal, prerequisite and funds available |
| repair | Empty object | Defense, active room, integrity missing, supplies and cooldown available |
| transfer | Empty object | Defense, both rooms active, sufficient sender charge and receiver capacity |

The authenticated seat owns its build, repair and transfer source. A successful build increments a separate build revision. Passive income, repair and damage leave it unchanged. The client displays costs from the shared versioned catalog and uses the latest confirmed build revision.

## Admission and delivery

- Human sequence starts at 1. Each seat may have one pending input. Process the next expected sequence once, including final game-rule rejection. Stale epoch, sequence gaps and queue busy responses do not consume a sequence. Same sequence and same arguments returns the same outcome. A changed payload on an admitted sequence yields SEQ_CONFLICT.
- Keep the last 64 outcomes per seat and their payload digests. For older duplicates return RESYNC and the current watermark. Pending duplicates share the original completion. Send a receipt with sequence, accepted or rejected status, reason, processed tick, and resulting world revision. Example reasons include WRONG_PHASE, OCCUPIED, STALE_BUILD, INSUFFICIENT, COOLDOWN and CAPACITY.
- Publish full public state every two ticks and after a claim, controller change or finish. A snapshot includes match ID, revision, tick, phase, positions and travel, room entities, hunter, and final result if present. Include only the receiver's human watermark. Use full snapshots for the MVP. Never include session secrets.
- Client ignores an older revision and replaces confirmed state atomically. Use a 200 ms movement interpolation buffer and clamp at the last confirmed edge. Disable repeated spend while a command is pending. A receipt resolves UI state, while the snapshot supplies actual balances. Match state changes only through snapshots.

## Reconnect

Heartbeat every two seconds. Disconnect after six seconds without a reply or on transport close. Continue simulation. After 30 ticks without connection activate the defender bot. The seat remains reserved until 600 ticks after disconnect. At the expiry tick the bot becomes permanent. If both humans are gone, abandon only after both leases have expired, unless the match already finished.

A resume presents match ID, seat credential and last seen revision. Verify ownership, rotate the active connection epoch, invalidate the old socket and return current state, watermark and retained receipts. Keep the seat secret stable for the life of the match so a lost resume response is retryable. Transfer control to the human at the next tick and cancel old-epoch pending input. Bots have independent sequencing. Before sending another action the client reconciles with the watermark. An uncommitted action can be chosen again from current state. A completed result is returned from the durable record after restart. An unfinished room lost to restart returns INTERRUPTED.
