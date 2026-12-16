# Verification and release evidence

[Handbook](README.md) · [PRD](prd.md) · [Rules](gameplay-logic.md) · [Protocol](protocol.md)

Create a seeded fixture builder that can start at a specific tick and set controlled positions, resources and cooldowns. Run rule checks without sockets. Use two separate test clients for protocol tests and two physical phones for the release smoke test.

| Case | Requirement | Setup and expected outcome |
|---|---|---|
| V01 | P01 | Host, join, ready both, start. Second join from a third guest is refused. Change readiness and submit start with an earlier lobby revision. Only the current revision can start. |
| V02 | P02 | Seed 0. Both submit Room 0 at tick 0. Desk → N → Room 0 arrives at tick 20. Seat 0 owns and receives one starter kit. Seat 1 returns at tick 40. |
| V03 | P02 | Neither defender arrives by tick 200. Both are assigned distinct open rooms in seat order and all unfinished travel is canceled. |
| V04 | P03 | Buy turret 1 at 200 then pulse at 210 with no contact. Check 10 supplies and 5 charge. Send duplicate command before and after the receipt. Debit exactly once. |
| V05 | P03 | Use an old build revision after an upgrade. Expect STALE_BUILD and equal balances before and after the rejection. |
| V06 | P04 | Hunter stands at a room with 4 HP and a funded turret. The shutter is at 1 HP. Turret defeats hunter before erosion. |
| V07 | P04 | Hunter survives a shot at 45 HP on its first retreat opportunity. It retreats, deals no erosion that pulse and heals only at the end of the service-entrance wait. |
| V08 | P05 | Transfer from 12 charge to a room at 35. Final balances before production are 7 and 40. Repeat with receiver at 36. Both ledgers stay unchanged. |
| V09 | P06 | Disconnect at 500 after a committed buy and before receipt. Bot activates at 530. Resume at 550. At 551 only the human can act. A replay receives the original outcome. |
| V10 | P06 | Resume at tick 1100 after disconnection at 500. The seat has expired. A stale epoch cannot command from another connection. |
| V11 | P07 | With one room alive at tick 3200, compare 11 and 12 shutter HP under 11 erosion. Expect defender loss and extraction respectively. |
| V12 | P07 | Lose transport after final commit. Rejoin, retrieve identical outcome, then rematch. Match IDs and inventories differ. The result table contains one row for the old match. |
| V13 | P08 | Check 360×640, a tall portrait phone and a device with display cutouts. Reduce animation and mute sound. Every essential state remains visible and actionable. |
| V14 | P09 | Restart before result storage and after it. First match returns INTERRUPTED. Second returns its committed result. |
| V15 | P06 | Add 200 ms round-trip delay, occasional 500 ms stalls and a 15-second background interval. Compare the two public states at a common revision after resume. |
| V16 | P03 | Replay a complete command stream with fixed seed. Include rejected commands and bot choices. Compare per-tick hashes and report first differing tick. |

## Release record

Record build and rule hashes, device and OS, endpoint used, match IDs, command traces for failures, and observed p95 tick duration and snapshot size. Capture the contested claim, the reconnect after a committed purchase, and the final result on both clients. Release only after every applicable case has evidence and both physical devices complete an uninterrupted and an interrupted match.
