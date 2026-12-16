# Seven-player matches

[Handbook](README.md) · [PRD](prd.md) · [Asset inventory](asset-inventory.md)

This describes the seven-seat private match flow in the current source. Earlier implementation and verification documents cover the two-defender prototype.

## Roster and roles

Each match has **seven seats**, with six child defenders and one hunter. A human or a bot can control either role. Keep the same fictional hunter model for both control types and identify bots in the roster. Children work together to claim shelters, earn resources, build defenses and survive extraction. The hunter hunts them through the corridors. Depict breaches and capture with stylized effects and spectator transitions.

Players can prefer **Child**, **Hunter**, or **Either**. An explicit preference reserves an available seat of that type. Assign players who choose Either to vacant child seats first, then the hunter seat when the child team is full. If two people ask for the single hunter seat, the first server-confirmed reservation wins. Show the other player the available roles. The server locks seats and assigns the hunter's controller when the round begins.

## Two-minute bot fill

1. The host starts the countdown in the lobby. The server records a deadline 120 seconds later and publishes it to everyone.
2. Players can join, choose roles and ready up before the deadline. A disconnected or unready player cannot start as a human. Release a disconnected reservation in the lobby. Unready players receive a warning as time runs low.
3. If seven human players fill the roster and are ready, start immediately.
4. At the deadline, retain the ready humans and fill each open or unready seat with a role-appropriate bot. Start once there is at least one ready human. If nobody is ready, stop the countdown and return to the lobby.
5. Readiness, role assignment and bot fill commit on the server in one start transition. A human ready message must be processed before the deadline to count. Late arrivals can join a new lobby.
6. Rematch returns to the lobby and starts a fresh countdown. During a running match, use the existing reconnect rules. The two-minute timer applies to assembling the opening roster.

| Ready humans at start | Filled roster |
|---|---|
| 7, including a human hunter | 6 human children and 1 human hunter. Start early. |
| 6 children, no hunter | 6 human children and 1 bot hunter. Start at the deadline. |
| 1 hunter and 2 children | 1 human hunter, 2 human children and 4 bot children. Start at the deadline. |
| 1 child | 1 human child, 5 bot children and 1 bot hunter. Start at the deadline. |
| 0 | Return to the waiting lobby. |

## Gameplay and presentation work

- The current map has six claimable shelters. Verify all six defenders can settle under the one-defender-per-shelter rule after the roster expands. Rebalance travel routes and the setup window with two opening shelters under contest.
- Use an explicit recipient selection to charge sharing so a child can choose among up to five teammates. Keep the same atomic debit and credit.
- The lobby lists six defender seats and one hunter seat. The board distinguishes defenders by color, labels bot-owned shelters and uses the same hunter sprite for both controllers. Distinct production character art and balance playtests remain open.
- The hunter taps an occupied shelter to set a target. The server routes the hunter and attacks automatically on arrival, applying the same damage, stun and recovery rules for both controllers. The bot hunter uses the same match state and combat constraints.
- Keep each contender's role and controller on the authoritative roster. Persist all human participants in the result history so a seven-player result is accessible to the humans who played it.

## Acceptance cases

| Scenario | Expected outcome |
|---|---|
| Full ready human lobby before the deadline | Start once with seven humans and exactly one hunter. |
| Open child and hunter slots at 119 seconds | Keep waiting and show the remaining second. |
| Empty or unready slots at 120 seconds | Fill every remaining slot once with the right bot role. |
| Ready request and deadline coincide | Only server-processed readiness before the deadline can claim a human seat. The roster never exceeds seven. |
| Two human hunter requests | Only one reservation succeeds. The other player can choose a vacant child seat. |
| All children settle | Six different shelters can be occupied at the same time. |
| All humans leave before start | No match starts. |
| All seven clients or bots share a match | Each receives one roster and the same terminal outcome. Only human participants receive entries in their history. |
