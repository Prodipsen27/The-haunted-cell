# Implementation sequence

[Handbook](README.md) · [PRD](prd.md) · [TRD](trd.md) · [Verification](verification.md)

## Phase 0 · Repository and shared rules

1. Initialize a TypeScript workspace with rules and server packages plus a Godot client project. Provide commands for local development, tests, build and lint. Every package builds from a clean installation.
2. Encode the graph and catalog from the design docs. Define state types, cloneable fixtures and a canonical rules hash.
3. Implement a CLI runner accepting a seed and tick-indexed inputs. Print the final result and optional state hashes.

**Exit.** CI runs the rules suite and replays the same trace twice with identical state hashes. Add the rectangular mobile viewport fixture now.

## Phase 1 · Two clients and ownership

1. Build lobby sessions, ready/start, match IDs and state broadcast.
2. Implement movement, contested arrival priority and setup timeout assignments.
3. Make the board, room inspection and outcome feedback usable with temporary labels.
4. Run one match in two Godot client instances and another on two phones against the same development service.

**Exit.** P01 and P02 pass. Each phone can independently affect the shared simulation. A conflict yields exactly one starter kit.

## Phase 2 · Construction and pressure

1. Implement production, affordability, upgrades, repairs and transfers. Keep a balance assertion around every test pulse.
2. Add hunter navigation, scoring, turret interaction, retreat, breaches and result ordering.
3. Present the action tray, damage indicators, attack warnings and result screen. Add the rematch flow.
4. Record three complete matches including extraction or hunter defeat and a defender loss.

**Exit.** P03–P05 and P07 pass. All three terminal reasons are exercised with deterministic fixtures.

## Phase 3 · Network recovery and hosting

1. Add heartbeat, seat leases, temporary defender bot, epoch changes and reliable receipts.
2. Persist memberships and results. Test a restart before and after a result commit.
3. Run latency and slow-consumer scenarios. Measure scheduling, queue limits and bandwidth.
4. Deploy the backend to a staging endpoint over TLS, then verify backgrounding and rejoining on Android.

**Exit.** P06 and P09 pass, including a lost receipt immediately after a purchase. Confirm no double debit and no duplicate result.

## Phase 4 · Presentation and release candidate

1. Replace prototype markers with original art and audio. Check phone insets, readable warnings and reduced motion.
2. Measure joining and first decisions in paired playtests. Adjust balance through versioned catalog edits and rerun deterministic cases.
3. Package for Android and test install, cold launch, Wi-Fi to mobile-network transition, background, audio interruption and rematch.
4. Record a build hash and the completed release checklist. Promote a compatible, signed client and server pair using the [Android release plan](android-release.md).

**Exit.** All PRD requirements verified on two supported phones. Record unresolved balance issues before wider testing.

## Phase 5 · Human hunter

Add a third lobby seat with an explicit role. Introduce hunter travel and ability commands, server validation and role-specific controls. Keep combat timing and authority in the shared simulation. Design its balance and disconnect behavior as a separate rules revision. Retest co-op before enabling versus.
