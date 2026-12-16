# Game and interface design

[Handbook](README.md) · [PRD](prd.md) · [Gameplay logic](gameplay-logic.md)

## Round decisions

Start at the control desk. Claim one of six isolation rooms. An occupied room maintains a generator that supplies materials and charge. Choose between a stronger shutter, more damage and a deeper economy. During an attack, time a manual repair and decide whether to send spare charge to the other room. The hunter retreats when badly wounded, giving both occupants time to rebuild their economy. Defenders win by defeating it or surviving until extraction.

## Annex floor plan

Use a top-down portrait plan with a central corridor. The logical map is a graph. Diagonal visual lines or animations never create additional edges.

```mermaid
flowchart TB
    N --- E
    E --- Q
    Q --- S
    S --- W
    W --- M
    M --- N
    Desk --- N
    Desk --- S
    Entrance[Service entrance] --- W
    N --- R0[Room 0]
    E --- R1[Room 1]
    M --- R2[Room 2]
    Q --- R3[Room 3]
    W --- R4[Room 4]
    S --- R5[Room 5]
```

Room IDs 0–5 connect to N, E, M, Q, W and S respectively. M and Q are the west and east passages. The client labels shelters 1–6. The desk is defender spawn. The service entrance is the hunter spawn and retreat point. Room markers display owner, shutter integrity and support availability. Panels open over the bottom portion of the view while leaving the selected room and threat marker visible.

## Screens and controls

| Surface | Primary actions | Feedback |
|---|---|---|
| Home | Host, join code, open settings | Show join error under the code field and preserve typed input |
| Lobby | Copy code, ready, start | Show both seats and connection state. Explain any disabled start control. |
| Claim phase | Tap room, review travel time, confirm | Distinguish in-transit, claimed and contested. After a lost claim, return to the desk and highlight open rooms. |
| Defense | Select own room, build or upgrade, repair | Show both costs, affordability, prerequisites, current tier and cooldown. Pending buttons show the action awaiting confirmation. |
| Support | Select teammate, confirm transfer | Preview debit and credit. Confirm the transfer after authoritative state arrives. |
| Spectator | Inspect either room and hunter status | Keep the world and countdown visible. Disable gameplay controls. |
| Reconnect | Automatic resume, leave match | Display last confirmed board with a connection banner. Restore the appropriate phase on resume. |
| Result | Review outcome, rematch if host | Show extraction, hunter defeated or defenders lost, plus team damage, repair and transfer totals. |

Use 48 dp touch targets and safe insets. Provide separate music and effects volume, reduced motion, and text labels for damage, ownership and cooldowns. Keep game content legible at 360×640 logical pixels. Validate a tall phone and a cutout device as well.

## Art and sound

Use a decommissioned industrial annex with green emergency lights and painted steel shutters. Defenders appear as maintenance staff with readable silhouettes. The hunter reads as a moving distortion behind a translucent containment visor. The map should remain understandable with effects muted. Reserve high-contrast amber for threats and cyan for available support, alongside icons and labels. Give breach warnings a short sound with a visual equivalent. Prototype with geometric markers before commissioning original art.
