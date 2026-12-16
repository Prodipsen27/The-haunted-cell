# Product requirements

[Handbook](README.md) · [Game design](game-design.md) · [Verification](verification.md)

## Target roster

The [seven-player match specification](seven-player-match.md) defines the next version. Six child defenders face one hunter. Either role can be human-controlled or bot-controlled. Seven ready humans start immediately. Otherwise the lobby fills unclaimed or unready seats with bots after two minutes.

## Current prototype baseline

A short co-op horror defense game for friends on Android. Each player is responsible for a room, but helping a neighbor can keep the team alive long enough for extraction. The first milestone is a complete private match between two independently controlled phones.

The current prototype supports two human defenders and one server-controlled hunter. Six claimable rooms support different opening choices. A 20-second claim phase precedes five minutes of active defense. The first playable has one map and a single difficulty. A human hunter is part of the seven-player target.

## Prototype requirements

| ID | Requirement | Acceptance |
|---|---|---|
| P01 | Create or join a private room through a short code | Two devices see the same roster and ready state. A third player cannot take a reserved seat. |
| P02 | Claim a room through travel | Two arrivals at the same room produce exactly one owner. The other player can choose again. |
| P03 | Earn and spend supplies on defense | Both devices agree on income, item tiers, door damage and spending outcomes. |
| P04 | Fight a server-controlled hunter | Both devices see the same target changes, breaches and eliminations. |
| P05 | Send spare power to a teammate | Both balances change together once. The recipient can use the power on a later command. |
| P06 | Rejoin a running match | A returning player receives their seat and current world. Already committed purchases stay committed once. |
| P07 | Finish and rematch | Both devices receive the same winner and reason. A rematch has a new match ID and fresh balances. |
| P08 | Play in portrait with accessible feedback | All actions fit the supported portrait viewports and critical states use text or shape as well as color. |
| P09 | Handle service interruption | A room lost to a process restart shows an interrupted match. Completed results remain retrievable. |

## Prototype scope

Private invitations, guest sessions, one difficulty, one original map, server bots and reconnect. Guest identity lasts for the local session. A bot can take over a disconnected defender. Spectating begins on elimination. There is no mid-match replacement by a new human.

The seven-player target adds a human hunter and allows all six shelters to be occupied by separate players. Public discovery remains separate. Storefronts, accounts, ads, voice chat and ranked play are outside the first release.

## Playtest questions

Recruit pairs and record whether they can join without guidance, recover from a contested room, explain the two resources and recognize why they won or lost. Track lobby-to-start time, first successful build, transfer attempts, reconnect outcomes and elapsed time between first breach and game end. Capture tick timings and transport metrics without logging room secrets. Provisional goals are two-player setup in under one minute and at least one meaningful build decision before first contact. Treat balance as provisional until pairs have tested both adjacent and distant room openings.
