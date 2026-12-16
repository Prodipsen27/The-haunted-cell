# Six children and one hunter

[Brief](production-prompts.md) · [Environment](annex-art.md) · [Audio](annex-audio.md)

## Child model sheets

Combine the base prompt with one row per generation. Approve one child first, then use that sheet as the proportions reference for the other five.

> Original hand-painted 2D game character turnaround on a neutral flat background. A resourceful school-age child caught in a storm shelter after lights-out. Fully clothed in practical oversized rain gear, sturdy shoes, expressive brows, slightly large head, compact three-head-tall proportions, short limbs and mitten-like hands. Brave but visibly listening. Show the same child facing front, right, back and left with feet on one baseline, identical proportions, relaxed hands clear of torso. Strong outer contour, broad cel shadows, cool navy recesses and warm upper-left light. Keep one signature shape visible from overhead. No writing, equipment floating beside them, scenery or cast shadows.

| Child | Append this direction | Idle gesture | Sound detail |
|---|---|---|---|
| Mina | Dark bob, triangular yellow rain hood, navy boots, small square satchel. The hood makes a wide triangle behind her chin. | Pulls hood close | Soft raincoat fold |
| Dev | Round teal earmuffs over short tight curls, charcoal jacket, pale rubber soles. Keep both ear discs visible from above. | Lifts one ear cup | Padded click |
| Jo | Rust-orange rolled sleeping mat strapped horizontally above a short pack, cropped hair and sage poncho. | Shifts pack higher | Canvas creak |
| Isha | Two high rounded hair buns, lavender windbreaker and cream high-tops. Preserve the gap between buns. | Looks over shoulder | Nylon swish |
| Ravi | Flat projecting mint cap brim, dark blue dungarees over striped sleeves, broad work shoes. | Tips brim upward | Rubber squeak |
| Noor | Tall folded coral knit hat, long navy duffle coat with two ivory toggles and a round crossbody pouch. | Holds pouch still | Muted buckle tap |

Names and outfits are proposed cosmetics. All six share reach, timing and abilities. Any child can take any shelter. Add bot, teammate, self and connection badges in the UI.

**Gameplay sprite prompt**

> Use the attached approved character sheet. Redraw this exact outfit as one full-body gameplay sprite viewed from above at a shallow angle, facing downscreen, both shoes visible. Simplify to five major color masses with a dark outer rim. Transparent background, centered feet, no shadow or light bloom. Preserve the signature head or shoulder shape at 32 pixels.

**Portrait prompt**

> Same approved child, chest-up square crop, face turned slightly toward the corridor, warm desk light on one cheek and a cool rim on the other. Keep headwear inside the central 80 percent for circular cropping. Give me one alert expression, plain transparent background.

## Hunter concept — The Inspector

> Design a single supernatural storm-shelter inspector for a hand-painted overhead mobile horror game. A tall, hollow municipal rain suit holds itself upright. Its head is a heavy rectangular containment visor with one thin amber inspection slit. One shoulder rises into a sloping enamel rain guard. The opposite sleeve hangs too low, trailing a short loop of insulated cable. Wide coat hem splits into two heavy flaps above oversized rubber boots. A faded safety stripe bends around the torso like a closed eye. Deep petroleum blue, tarnished brass, dirty bone enamel. No face inside, exposed anatomy, blood, weapons, text or logos. Quiet, methodical menace. Show front, side and rear at equal scale with a separate close study of the visor.

**Board sprite**

> From the approved Inspector sheet make one overhead sprite facing downscreen, approximately one and a half child heights. Emphasize the uneven shoulders, rectangular visor and weighted sleeve. Keep the feet planted, silhouette legible as a solid black cutout. Transparent background. Separate the visor light, contact shadow and cable for animation.

**Hunter selection portrait**

> Square close-up of the empty inspection visor reflected in rain-streaked safety glass. One narrow amber slit points toward the viewer. The raised shoulder enters from the lower right. Strong rectangular silhouette with generous crop margins. No interface elements.

## Animation direction

Use these as short clip briefs with approved key art. Lock the camera, pivots and scale. For gameplay, animate shared cutout parts or draw consistent keyframes. Drive position from match state. Keep a separate shadow at the feet.

| Clip | Action and synchronization |
|---|---|
| Child idle / travel | Small breathing loop, then a quick compact run with alternating foot contacts. No forward drift in the source cycle. |
| Claim / enter | Reach for latch, glance back, step inside. Light the room only on confirmation. |
| Operate / build / repair | Distinct looping crank, single two-hand push and alternating short wrench turns. End on neutral pose when interrupted. |
| Hit / down / extract | Flinch, sit behind the shelter lip, or look up and wave toward dawn. Keep elimination non-graphic. |
| Appear / patrol / turn | Gate opens around a motionless visor. One heavy step, sleeve follows late. Visor leads the torso into a turn. |
| Target / wind-up | Slit narrows toward one shutter. Shoulder rises and sleeve draws back. Hold this silhouette until impact or cancellation. |
| Strike / recoil | Coat snaps forward, glove contacts the threshold, cable swings past. Align contact with confirmed damage. |
| Hit / EMP | Brief shoulder kick for ordinary hits. During EMP the visor becomes a broken line and the suit freezes upright. Cancel any pending strike pose. |
| Retreat / recover | Step backward while facing the door, then turn for the gate. Visor slowly relights during recovery. |
| Defeat | Empty suit folds flat and visor goes dark. No return to idle. |

First test all seven silhouettes together in grayscale at board scale. Check that the hunter never covers the target health bar. Human and bot hunters use the same visual warnings.
