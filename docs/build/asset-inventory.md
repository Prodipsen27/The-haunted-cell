# Night Shift | Visual and audio asset inventory

[Handbook](README.md) · [Game design](game-design.md) · [Gameplay rules](gameplay-logic.md) · [Android release](android-release.md) · [APK findings and production prompts](production-prompts.md)

This is the production inventory for an original portrait horror-defense game. The **launch** scope covers one finished annex, solo and private seven-player matches, one hunter controlled by a human or bot, spectator mode, reconnect, history, and complete match outcomes. It also includes two proposed gameplay improvements from the reference comparison, **tap-to-move during setup** and **spatial construction**. Those two features are still design work. Their asset counts below assume a modular shelter interior with front and rear sockets. The [seven-player spec](seven-player-match.md) adds six child defender seats and two-minute lobby bot fill. The **expansion** section covers additional maps and cosmetic content.

An asset family can include several animation clips, state variants or sound takes. Keep variants in the same family until gameplay and art direction lock. UI states such as disabled controls should generally come from a shared theme, while moving gameplay effects can use Godot particles, shaders or animation tracks.

## Current inventory

| Existing asset or system | Asset status | Production use |
|---|---|---|
| [Annex entrance](../../game/client/art/annex-entrance.webp) | Original generated illustration in the project | Retain as home-screen art. Test legibility and cropping across portrait devices. |
| [Annex floor material](../../game/client/art/annex-floor.webp) | Original generated texture in the project | Retain as a base material for rooms and corridors. |
| [Inter fonts and license](../../game/client/art/Inter-LICENSE.txt) | Two licensed font files | Retain body and headline typography. Verify glyph coverage before adding languages. |
| [Floor plan renderer](../../game/client/floor_plan.gd) | Procedural geometry, character markers, status bars and effects | Retain the server-aligned layout and animation logic. Add production sprites, readable prop silhouettes and stronger visual feedback. |
| [UI theme](../../game/client/presentation.gd) and [app icon](../../game/client/icon.svg) | Theme and prototype icon | Refine the theme. Create release versions of the icon and splash treatment. |
| Music, ambience, sound effects | No shipped audio files found in the client tree | Produce and integrate the full audio set below. |

## Visual assets for launch

### Environment and interactables

| Asset family | Deliverables and variants | Where it appears |
|---|---|---|
| Annex modular tiles | Corridor straight, corner, junction, end cap, wall edge, inner and outer corners, threshold, floor seam, service grate | A cohesive traversable map with logical paths that match the server graph |
| Six shelter interiors | One shared room kit with six distinct dressing sets. Include a floor, walls, door frame, generator bay, front socket, rear socket and unobstructed character space. | Opening selection and in-round shelter view |
| Map landmarks | Control desk with monitors, service entrance with gate, extraction beacon or indicator | Spawn, hunter entry and retreat, extraction finale |
| Lighting kit | Indicator LEDs, ceiling lamps, emergency light, fixture glow, shadow masks, falloff and an unlit state | Threat locations and distinct navigation landmarks |
| Set dressing and decals | Pipes, vents, cable runs, lockers, crates, workbench, warning stripes, room numbers, stains, scuffs and damaged panels | Noninteractive detail along walls and around sockets |
| Build socket kit | Empty, eligible, selected, invalid, occupied, upgrade available and disabled. Add a ghost placement silhouette and a range or coverage overlay. | Tap-to-place and upgrade flow |
| Shutter tiers | Three silhouettes, closed and intact for each, damage overlays by severity, breach fragments, broken opening and temporary repair indicator | Door health and upgrade progression |
| Turret tiers | Two readable silhouettes with movable barrels, base, muzzle point and powered/unpowered indicator | Aiming and firing toward the hunter |
| Generator tiers | Two silhouettes, idle/run animation, power indicator and upgrade transition | Production and room economy |
| Shield module | A proposed separate asset family for spatial construction, with idle, active and depleted states | Produce only if the shield becomes a playable alternative to the generator |

### Characters and animation

| Asset family | Deliverables |
|---|---|
| Child defenders | One shared child sprite rig with six readable character variants. Distinguish their silhouettes, outfits and player markers at gameplay scale. Give self and teammates distinct outlines and labels as well as colors. Use a bot marker with the same corresponding character. |
| Defender clips | Idle, walk or run, enter or secure shelter, operate machinery, claim and build interaction, repair, hit reaction, downed and extraction. Use shared clips where the framing makes variants unnecessary. |
| Hunter | One distinctive silhouette with a containment visor, a portrait for the HUD, a ground shadow, and a separate distortion or glow layer. |
| Hunter clips | Appear, patrol, turn, target telegraph, wind-up, shutter strike, hit reaction, EMP stun, retreat, recover and defeat. |
| Portraits and markers | Player, teammate, bot, hunter, reconnecting and spectating. Use consistent silhouettes and indicators across roster, HUD, results and history. |

For top-down movement, start with four readable facings or a rotatable top-down rig. Add more facings only if the approved rig and camera require them. Keep the character anchor at the feet, the turret anchor at its base, and muzzle and impact attachment points consistent.

### Combat, economy and feedback effects

| Asset family | Required states |
|---|---|
| Room claim and movement | Route trace, tap destination, selection highlight, claim success, contested claim and return-to-desk path |
| Hunter intent | Spawn warning, approach marker, targeted shelter, strike wind-up, low-health or retreat cue and extraction countdown |
| Turret combat | Muzzle flare, tracer or projectile, hit spark, hunter hit flash, dry or unpowered state |
| Shutter damage | Local warning, spark and debris, damaged surface, integrity bar pulse, breach flash and lingering broken state |
| Repair and building | Placement outline, construct completion, upgrade flash, repair particles and restored-integrity pulse |
| Charge sharing | Sender launch, traveling pulse, receiver arrival, transfer confirmation and blocked-capacity feedback |
| Door EMP | Charge-up, pulse ring, stunned outline, remaining stun indicator and cooldown ready cue |
| Economy | Supplies and charge icons, gain and spend feedback, low balance treatment and shared power indicator |
| Outcomes | Hunter defeat effect, extraction signal, shelter lost state and a distinct visual for an interrupted round |

Keep the first local attack warning visible near the affected door and in the HUD. Show a persistent damaged state separately from short impact effects. The whole round should remain legible with audio muted and reduced-motion effects enabled.

### Interface, branding and store presentation

| Screen or kit | Deliverables |
|---|---|
| Brand kit | Title lockup, small wordmark or app mark, launch splash, launcher artwork and adaptive icon layers |
| Home and setup | Entrance art, play-solo and host/join controls, input styling, server address affordance and connection/error states |
| Lobby | Six child roster cards and one hunter card, role preference, two-minute countdown, vacant and occupied seats, ready, host, bot, disconnected, code copy and start feedback |
| Hunter HUD | Role portrait, route and attack controls, targeting and wind-up overlays, cooldown readouts, and hunter result feedback |
| Gameplay HUD | Timer, shelter integrity, hunter health, supplies, charge and teammate health. Provide placement, repair, send charge and EMP icons with cooldown, pending and disabled states. |
| First-round guidance | Room selection cue, first-build cue, approach warning and a short explanation of EMP and power sharing at the point of use |
| Menus and accessibility | Shared panels and dividers, close and back icons, focus/pressed states, pause or leave controls, separate music and SFX controls, reduced-motion control |
| Reconnect and spectator | Last-known-state overlay, progress or reconnecting indicator, elapsed or expiry feedback, spectator label |
| Result and history | Victory, defeat, extraction and interruption treatments, round summary panel, rematch, return and history list empty state |
| Store media | Release icon, feature graphic, portrait screenshots showing room claim, combat, co-op and results, and a gameplay trailer if part of the launch plan |

## Audio assets for launch

### Music and environmental beds

| Family | Deliverables and behavior |
|---|---|
| Main theme | Menu loop with a restrained industrial motif. Optional short intro if it can transition cleanly. |
| Setup | Quiet low-tension loop or motif variation for shelter selection |
| Defense | One base tension layer and one threat layer that can enter when the hunter approaches or attacks |
| Final stretch | An intensifying layer or emergency beat for the final extraction window |
| Results | Distinct short stingers for victory, defeat and extraction. Use a neutral short cue for interrupted matches if needed. |
| Facility ambience | One seamless annex bed with air handling and electrical hum. Add a handful of spaced vents, distant pipe knocks, drips and metal creaks. |
| Local machinery | Generator run, generator upgrade activation and alarm fixture loop or intermittent pulse. Use sound falloff and limit simultaneous loops. |

### Gameplay and UI effects

| Family | Individual cues and useful variation |
|---|---|
| Movement | Defender footfalls on steel and concrete, two to four variations per surface. Hunter footsteps or a distinct drag and approach sound. |
| Doors and occupancy | Shutter close, latch, claim confirmation, conflicted claim, strike, damaged metal groan, breach and debris settle. Provide several strike takes. |
| Hunter | Spawn, target telegraph, wind-up, strike, hit response, stunned sound, retreat, recovery and defeat. Give the wind-up and strike different rhythms. |
| Turrets | Aim or servo tick, two firing signatures, impact material hits, dry or unpowered click, upgrade chime |
| Build and repair | Placement select, construct, tier upgrade, repair start or confirmation, invalid tile and action refused. Mark construction only after server confirmation. |
| Resources and co-op | Soft receipt or spend cue, transfer send, transfer receive, and charge shortage where needed. Skip an audible cue for every passive income tick to avoid constant chatter. |
| Door EMP | Distinct discharge, stun tail and optional cooldown-ready cue. Keep it audible against turret fire and separate from the breach warning. |
| Warnings | Hunter at your door, low integrity, shelter breach and extraction imminent. Pair every critical cue with a visible state. |
| UI | Tap, confirm, back, toggle, error, lobby joined, teammate ready, match start, copy code and rematch |
| Connection | Loss warning and reconnect success. Suppress repeated sounds from every retry or repeated snapshot. |
| Outcome transitions | Extraction sequence, hunter down, last shelter lost and result reveal, coordinated with the result stingers above |

Voice acting is optional. A small set of original radio calls for hunter approach, breach and extraction could add atmosphere in a later pass. Captions or equivalent status labels should accompany any spoken cue that carries gameplay information.

### Audio delivery and integration

Keep uncompressed WAV masters and use Ogg Vorbis for long music and ambience loops in Godot. Short SFX can ship as WAV when their size is acceptable. Preserve clean loop points, give UI sounds and urgent alerts different timbres, and set up separate **Music**, **Ambience**, **SFX**, and **UI** buses. Test with phone speakers and headphones. Trigger combat sounds from confirmed changes, never from every incoming snapshot. Check that reconnecting does not replay old strikes, transfers, or result audio.

## Expansion assets

| Feature | Additional assets when approved |
|---|---|
| Additional maps | For each map, at least one original key illustration, landmark set, room dressing, map thumbnail, lighting palette and ambient loop or variation. Share the core tile and prop kits. |
| New towers or powers | Sprite and chassis or placement footprint, upgrades or variants, icon, activation and cooldown, projectile/impact or area effect, damage/deactivation visuals, and signature audio |
| Additional enemies | Silhouette, readable attack telegraph, movement/hit/defeat clips, portrait, footsteps and a distinct attack sound |
| Public matchmaking and teams | Queue and cancel states, expanded roster, role indicators, reconnect and error feedback, and any new onboarding art |
| Cosmetics and progression | Alternate outfit art and portraits, presentation cards, unlock cues, collection UI and release screenshots. Decide the system before producing this set. |
| Localization | Font fallbacks and glyphs, UI sizing for longer text, localized store media and captions for any speech |

## Production order

1. **Make one shelter feel finished.** Deliver a room interior, door and sockets, the shared child rig with its first two variants, one hunter with attack animation, one turret, one generator, the repair and EMP effects, and the corresponding door, turret and warning sounds. Integrate them into a live round before drawing all six rooms.
2. **Complete the shared kit.** Add the other shelter dressing sets, map landmarks, tiers, transfer effects, ambience, and clear transitions through setup, defense, breach and extraction.
3. **Finish the interface and mix.** Polish lobby, reconnect, spectator, result and history screens. Add the music layers, audio buses, reduced motion and readability checks with sound off.
4. **Prepare the release visuals.** Export Android icon and splash assets. Capture screenshots from the signed candidate. Retest original assets, effects and loudness on actual target phones.

Track each asset with its path, owner, intended state or event, source or license, and whether it has been imported, integrated and checked on a phone. Keep editable masters outside texture atlases, retain font notices, and review source rights before distributing a build.
