# Environment, gameplay visuals and interface prompts

[Brief](production-prompts.md) · [Characters](annex-cast.md) · [Sound](annex-audio.md)

## Shared direction

Paste this paragraph before each gameplay art prompt. Attach the existing [floor](../../game/client/art/annex-floor.webp) for material continuity and the [entrance](../../game/client/art/annex-entrance.webp) for mood.

> Paint a 2D mobile survival game set in a municipal storm shelter during a monsoon blackout. Orthographic overhead view with shallow visible front faces, straight parallel walls, no vanishing point. Hand-painted enamel, damp concrete, rounded steel corners, broad graphic shadows, restrained grain. Ink blue #101C2B recesses, slate #354A59 floors, warm ivory #FFE2AB occupied rooms, mint #68E1CA available interactions, vermilion #FF6552 danger. Light falls from upper left. Reserve the brightest values for moving actors and the threatened threshold. Quiet edges, clear center. No text, logos, baked HUD, gore, perspective tilt or atmospheric haze across playable space.

## Board concept only

> Portrait 7:12 cutaway of a sealed underground annex. Two columns of three equally important shelter interiors face inward toward a continuous circulation loop. A small staffed-looking but empty control desk sits on a central north–south shortcut. A grated service gate enters from the west. Show six unmistakable single thresholds. One room is dark and vacant, four hum with warm working lights, one is under attack with a bowed shutter. Give each room one recognizable wall object. Leave top and bottom quiet for controls. Make the eye go first to the bending door, then to the alternate escape route.

Use this to review composition. Keep the playable geometry in [floor_plan.gd](../../game/client/floor_plan.gd). Paint individual layers below so ownership, lighting and damage can change independently.

## Modular environment

Generate each quoted item separately. Start with 256 px square tile masters and transparent prop cutouts. Match facing and pivot to the existing board before final export.

- **Floor** — “Seamless square of cool matte concrete with two broad slab joints and faint water marks. Matching opposite edges, flat illumination, no isolated focal point.”
- **Paths** — “One square overhead maintenance corridor tile, walkway centered, raised cable channels at edges, open ends exactly half tile width, neutral light, perfectly aligned edge seams.” Repeat for straight, elbow, T, cross and cap. Rotate and check seams in engine.
- **Room shell** — “Empty rectangular cutaway shelter, clipped steel corners, warm insulated wall panels, one centered doorway on the inner side, front defense mount and rear utility bay, a free central lane. Transparent beyond perimeter. No machinery or actors.” Make a mirrored shell with consistent lighting.
- **Desk** — “Low crescent dispatch console with two chunky blank CRTs, coiled handset and a little brass bell. Distinct crescent silhouette, transparent surround.” Export screen glow separately.
- **Entry** — “Heavy recessed service gate, striped lip, deep black gap and chain pulley above. One displaced slat suggests something just entered.” Separate gate leaf and black recess.
- **Extraction** — “Caged rotating beacon above a recessed stair marker, frosted glass, broad white light wedge on a separate layer.” Animate the sweep in Godot.

### Six dressing prompts

Append one row to “Make a single transparent rear-wall prop cluster for the same shelter, occupying the outer quarter only. Preserve the door, sockets and walking space.” IDs follow the server junction order. Room identity stays fixed when occupants change.

| Shelter | Prompt |
|---|---|
| 1 · N | Laundry alcove, two round enamel washer windows, folded ochre towel, a curved drain hose |
| 2 · E | Radio booth, wide perforated speaker, dark waveform glass and bent copper aerial |
| 3 · M | Pump room, blue elbow pipe with one large red valve wheel, shallow drip tray |
| 4 · Q | First aid store, pale mint folding stretcher, closed canvas satchel and neatly stacked bandages |
| 5 · W | Archive, squat filing drawers, one open drawer with cream index cards and a heavy binder |
| 6 · S | Emergency pantry, stacked orange water cans, steel shelf and one small camping kettle |

## Interactive layers

- **Shutter** — “Isolated overhead roll-down security shutter, thick frame and an obvious seam, same width and hinge anchors across tiers. Draw tier one with narrow ribs, tier two with a broad crossbar, tier three with interlocking chevrons.” Export individual tiers. Add separate dent, split seam, broken frame and bright repair clamp overlays.
- **Generator** — “Compact hand-wound dynamo with a big exposed flywheel and one glass charge cell. Upgrade adds a second cell and a wider belt housing. Separate wheel and indicator strip, transparent background.” Stop rotation when inactive.
- **Turret** — “Toy-like automated light projector on a heavy circular foot, ivory lens hood and mint power tab. Second tier has a paired lens. Separate rotating head and fixed foot on identical centered canvases.”
- **Effects** — “Single isolated graphic effect on transparency, sharp readable silhouette, bright center with short tapered fragments, no scenery.” Request separately for a metal impact fan, repair glints, charge spark, extraction dust and broken shutter debris. Draw the EMP expanding ring, target wedge and range guides procedurally. Keep effects below health bars.
- **Sockets** — Use Godot outlines for an empty bracket, eligible plus, selected solid rim, blocked slash and occupied footprint. Show placement as a translucent copy of the real prop. Show costs as live text.

## Interface

> Create a family of bold two-tone municipal safety pictograms with rounded corners, identical optical weight, centered within a 24-unit square with two units of padding. One isolated symbol, transparent background, no letters or numbers, readable in monochrome.

Run once per symbol using supply crate, charged cell, shutter, wrench, generator, projector, outgoing charge, EMP ripple, child backpack, hunter visor, bot chip, ready check, broken connection, spectator eye, mute and rematch arrow. Test silhouettes at 24 px. Use Inter and Godot controls for all labels and timers.

> Portrait lobby backdrop, straight-on view of an annex check-in wall with six small brass hooks and a separate locked inspection window. A storm glows through wired glass. Dark quiet center for live roster cards. No people, typography or painted buttons.

> Results illustration, same stairwell and composition in two lighting states. For survival show dawn on wet stairs and six hooks in warm light. For defeat show the emergency lamp extinguished and the inspector’s reflection in the glass. Keep central third quiet for live results.

Check narrow phone crops, grayscale ownership cues and reduced motion. Keep warning shapes visible when glow is disabled.
