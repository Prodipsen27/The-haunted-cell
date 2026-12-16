# Technical requirements and architecture

[Handbook](README.md) · [Protocol](protocol.md) · [Gameplay logic](gameplay-logic.md) · [Implementation](implementation.md)

## Stack and topology

Use Godot 4 and GDScript for the Android client. Render the board in Node2D and build menus and the action tray with Control nodes. Use WebSocketPeer over WSS for the JSON protocol. Keep TypeScript and Node.js for authoritative simulation and guest sessions. Local development and the hosted release run the same game rules. See the [Android release plan](android-release.md).

```mermaid
flowchart LR
 A[Phone A] <-->|WebSocket| G[Session gateway]
 B[Phone B] <-->|WebSocket| G
 G --> Q[Per-match queue]
 Q --> S[Authoritative tick loop]
 H[Server bot] --> Q
 S --> P[Snapshot publisher]
 P --> G
 S --> D[Result database]
```

| Module | Responsibility |
|---|---|
| rules | Accept a serializable state and ordered inputs. Advance one tick and return changes and results. Keep wall time, sockets, rendering and storage outside. |
| catalog | Map graph, version, item prices, fixed rules and schema validation at startup. |
| gateway | Credential handling, strict message parsing, rate limiting, connection epochs and session routing. |
| match service | Lobby, match creation, monotonic scheduling, input admission, seat leases, snapshots and result writes. |
| client | Connection state, confirmed snapshot replacement, movement interpolation, action UI and local settings. |
| tests | Fixed seed traces, protocol validation, two-client integration and phone acceptance. |

## Timing, data and recovery

Use one writer per match. The scheduler uses elapsed monotonic time with a 100 ms step. Process at most five catch-up ticks before yielding to I/O. Record backlog and terminate an interrupted match if backlog persists above 20 ticks for five seconds. Never jump tick numbers. Receipt processing uses server tick, independent of client device time.

Keep active matches in process memory. Store guest session hashes, membership and final results durably in SQLite for a single instance. Store match ID, winner, reason, final tick, stats and final public snapshot in one result row. The unique match ID makes repeated finalization idempotent. Freeze state if result storage fails and retry before broadcasting a terminal result. On restart mark durable active memberships without results as interrupted. Deploy one instance until room routing and shared persistence are explicitly designed.

Store portable JSON integers, stable node and catalog IDs, and normalized map data. Validate reciprocal edges, legal spawns, connected rooms, safe bounds, positive costs, and catalog prerequisites at load time. Compute a rules hash over canonical map and catalog data and a simulation version. Translate display text independently.

## Operational targets

- Run 10 concurrent matches locally with two clients per match. Target p95 rule processing below 10 ms per tick across all rooms.
- Send public state at 5 Hz plus significant transitions. Measure actual bandwidth against a 4 KiB snapshot target. Coalesce unsent snapshots. Close a slow socket if reliable traffic exceeds 64 KiB of application and transport backlog.
- Use short-lived private codes for lookup and independent high-entropy seat credentials for access. Rate-limit connection attempts by IP and join attempts by session. Validate legal operation, identity, seat, phase, costs, coordinates and revision before mutation.
- Track active matches, tick backlog, processing time, outbound queue, reject reasons, reconnect recovery and result writes. Tag telemetry with match ID and seat, excluding raw credentials and room codes.
- Expose health and build version. Before deployment check that the client protocol and rules version match the server. Drain active matches during planned releases or wait for their deadline plus result commit.
