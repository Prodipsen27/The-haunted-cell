# Night Shift | Build handbook

Night Shift is a working title for a portrait mobile horror strategy game. Defenders race to claim rooms in a closed research annex, earn supplies and wire defenses before a roaming entity breaches the occupied rooms.

| Document | Owns |
|---|---|
| [PRD](prd.md) | Audience, scope, requirements and release criteria |
| [Seven-player matches](seven-player-match.md) | Target roles, the two-minute lobby timer and bot fill |
| [Asset inventory](asset-inventory.md) | Visual art, animation, audio, UI and store media |
| [Game design](game-design.md) | Map, player choices, screens, controls and original art direction |
| [Gameplay logic](gameplay-logic.md) | Authoritative timing, formulas, bots and edge cases |
| [TRD](trd.md) | Stack, service boundaries, data ownership and deployment |
| [Network protocol](protocol.md) | Lobby, commands, snapshots, retries and reconnect |
| [Implementation phases](implementation.md) | Build order, tasks and milestone exit checks |
| [Android release](android-release.md) | Engine, APK/AAB signing, production hosting and rollout |
| [Verification](verification.md) | Fixtures, acceptance cases and release evidence |

Start with the PRD. Implement the rules before the client presentation, then follow the phase gates in order. Change gameplay numbers in the rules document and catalog together. Change network fields in the protocol and its validation tests together. Acceptance tests cite requirement IDs from the PRD.

The [APK research](../apk-analysis.md) explains the genre and implementation observations that informed this project. The [ferry design](../multiplayer-design.md) is a separate concept whose networking patterns informed this handbook. All rules and values for Night Shift live in this handbook.
