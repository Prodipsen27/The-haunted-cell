# Night Shift | From the main APK to a playable art and sound brief

[Asset inventory](asset-inventory.md) · [Seven-player rules](seven-player-match.md) · [Detailed APK evidence](../apk-analysis.md) · [Environment and visuals](annex-art.md) · [Cast](annex-cast.md) · [Music and SFX](annex-audio.md)

## What the reference actually asks the player to do

Find a room, reach safety, start producing resources, choose what to improve, then respond when the pursuer changes targets. The important visual change is the transition from an **empty space you can enter** to **a working shelter you have to protect**. A player should see that transition on the floor itself, even if the purchase panel is closed.

REA identified the root file `haunteddorm.apk` as the same build examined in the linked report (Android 1.8.6, SHA-256 beginning 5854b7896db7d311, fresh identity evidence ev_5df7e99709b62890325c878d9298c7b41d2fbce1a3563c9da788c1f85166eefb). The earlier REA pass parsed seven focused methods. The complete obfuscated script timed out. This pass also resolved indexed asset paths directly from the APK and read all 36 WAV headers. No reliance on the separate Phaser project.

| Static evidence in this build | Requirement for our game | Acceptance test |
|---|---|---|
| Portrait launcher, 25 grid arrays, room discovery and walkability changes | Make the route from the control desk to each of six entrances legible | Trace every path with the HUD visible at 420 × 720 |
| FindRoom and goBed include destination and door traversal logic | During proposed tap-to-move setup, distinguish selection, travel, and confirmed occupancy | Two children choose one shelter. Only the confirmed owner gets a lit room. The other sees available alternatives |
| Bed and console text describes gold and lightning. Room records contain two balances | Show supplies and charge as distinct resources with visible production and costs | A player short on charge can identify the missing resource without opening help |
| Build records track occupied plots. Separate build, upgrade and destruction audio exists | Show eligible sockets, exact placement, active machinery and loss | Cancel a preview without a spend or build sound. Confirm a purchase once and see its new silhouette |
| Patrol checks rooms and doors. Attack, hit and health-triggered escape paths exist | Show which shutter is targeted, when impact happens and when pressure ends | With sound muted, identify the target and tell a retreat from a defeat |
| Repair, protection and room death handlers exist | Separate incoming damage, repair, EMP suppression and permanent breach | A breached room stops production effects. Repair feedback cannot obscure a breach |
| Local roster generation and automated purchases exist. Win and loss panels are separate | Label bots honestly and wait for the server to announce outcomes | Reconnect during results without duplicating rewards or sound |

## Scope decisions

The APK index includes 155 PNGs, 64 atlases, 34 skeletal files and 20 animation files. Atlas names cover maps, buildings, portraits, matching, skills, hit effects and localized UI. Repeated player_0 through player_5 skeleton names occur in two sets. File counts cannot establish simultaneous player counts. The APK also contains cosmetic, ranking and prize UI. Defer those until a full match feels good.

Our target is six children, six exclusive shelters and one hunter. Start early with seven ready humans or fill open seats with bots after 120 seconds under the [lobby rules](seven-player-match.md). These are Night Shift decisions. The current prototype has six rooms, two defender seats and an AI hunter. Human hunter controls, expanded matchmaking and spatial construction need implementation.

## First production pass

1. Make one playable room using [the art prompts](annex-art.md). Place a child, shutter and generator in it. Keep the existing floor and entrance as references.
2. Animate one [child and the hunter](annex-cast.md). Record a claim, approach, strike, repair and retreat in Godot. Check the actual small board before spending time on portraits.
3. Add [the first sound pass](annex-audio.md). Test one local attack and one distant attack with music playing. Repeat muted.
4. Expand the approved kit to all six rooms and children. Test the busiest possible board with six operating rooms, one targeted shutter and the HUD open. Check bots, spectators and reconnect separately.

This is static evidence. The base APK declares required splits. Live mode availability, audio mix, exact palette, camera behavior and server rules remain unverified. The following prompts define original production choices.
