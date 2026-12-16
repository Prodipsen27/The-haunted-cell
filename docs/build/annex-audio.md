# Music, ambience and SFX prompts

[Brief](production-prompts.md) · [Environment](annex-art.md) · [Cast](annex-cast.md)

The APK has 36 indexed WAVs. Header durations include two BGM files at 7.29 and 17.68 seconds, a knock at 0.52, door combat at 0.61, construction at 0.78, upgrade at 1.25, destruction at 1.58 and failure at 3.30 seconds. Names and durations suggest separate cues. They do not reveal the playback order or mix. The following lengths and instruments are proposed for Night Shift.

## Music prompts

Generate instrumental stems with no speech, vocals, borrowed melodies or baked environmental effects. Supply seamless loops without fades. Use the same session for both defense stems.

- **Home and lobby** — “48 seconds, 80 BPM, 16 bars of 4/4. A storm shelter after closing. Muted felt piano plays a falling minor third, answered by a distant bowed glass harmonic. Leave several beats empty between phrases. Tender uncertainty, no percussion or big climax. Return naturally to the opening chord.”
- **Finding shelter** — “24 seconds, 80 BPM, eight bars. Quiet pizzicato bass, brushed cardboard and a ticking wooden ostinato. Curious forward motion, growing urgency without a countdown or alarm. End on a suspended note that can loop.”
- **Defense base** — “48 seconds, 80 BPM, 16 bars in D minor. Low muted cello pulses, dry prepared piano and irregular rests above a sustained fifth. Restrained suspense, little activity in the upper midrange. No sudden hits.”
- **Defense threat** — “Isolated percussion and tremolo overdub for the supplied defense base, identical tempo, length and downbeat. Soft frame drum eighth notes under short bowed metal swells, building in two-bar waves. Leave space for a clear door impact. No bass drone or melody.” Run both stems in sync and fade this one up during local danger.
- **Results** — “One original four-second musical resolution of the lobby minor third. Felt piano and a glass chime settle on an open fifth, soft dawn warmth.” Make a second take for defeat with a descending cello slide and unresolved low piano note. Select by the listener’s team outcome.

## Ambience prompts

- **Annex** — “60-second seamless stereo interior recording. Rain filtered through concrete overhead, distant drainage, very soft duct airflow. Stable room tone, no footsteps, voices, knocks, alarms or musical pitch.”
- **Gate** — “30-second seamless loop of wind moving through a narrow metal grille, faint hollow pressure changes, restrained and distant. No impacts.” Fade by proximity where position is available.
- **Occupied shelter** — “12-second seamless close mechanical loop. Rubber drive belt and small uneven bearing whir with a warm electrical hum. No clicks at the seam.” Play one local loop. Avoid six stacked generators.
- **Extraction** — “Eight-second transition from enclosed ventilation to open morning rain, a distant bird and a gentle release of air. No melody.” Start only when extraction is confirmed.

## One-shot prompt bank

Prefix each row with “Create a single clean, dry, isolated mono game sound for a small phone speaker. Immediate onset, natural short tail, no music, dialogue, room reverb or extra events.” Durations are targets in seconds. Generate separate files for each slash-separated action, with three variations for frequent impacts and steps.

| Event | Sound direction | Seconds |
|---|---|---|
| Tap / back / toggle | Tiny hard plastic tick / softer lower tick / spring switch snapping into place | .08–.18 |
| Confirm / error | Two bright ascending contacts / dull blocked mechanism, no alarm | .25 |
| Lobby join / ready / copy / rematch | Wooden peg drops / small bell answer / paper snap / rewinding latch | .2–.5 |
| Countdown / match start | Dry clock escapement / relay closes and lights power on | .12 / 1.2 |
| Child step | Small rubber sole on damp concrete, then separate takes on thin steel grating | .15–.3 |
| Child interaction | Record the six clothing details in the [cast sheet](annex-cast.md) as individual quiet foley cues | .3 |
| Claim / shutter close | Key turns with a bright catch / rolling slats settle with a padded stop | .35 / .7 |
| Supplies / charge | Soft wooden counter drops / glassy rising electric pluck | .18 |
| Transfer sent / received | Short descending wire glide / matching rising reply | .35 |
| Place / upgrade / destroy | Twin ratchet clicks / winding spring locks higher / housing collapses into loose parts | .45 / .8 / 1 |
| Repair | Wrench half-turn followed by a neat steel catch, lighter than damage | .45 |
| Projector pulse / hit | Short ceramic chirp / dry crackle against thick rubber | .12 / .18 |
| Hunter entry / step | Heavy seal releases with inward suction / weighted boot lands followed by cable scrape | 1.4 / .55 |
| Local target | Two hollow taps on opposite sides of a metal panel, easy to count | .5 |
| Wind-up | Tight rubber stretches into a rising strained metal creak, cut before impact | .6 |
| Shutter strike | Single blunt central thump with a bright sheet-metal snap and brief loose rattle | .45 |
| Critical integrity / breach | Three descending relay ticks / slats tear loose and spill onto concrete | .6 / 1.2 |
| EMP / hunter stunned | Wide electrical snap that rapidly drains away / broken two-note visor buzz | .7 / .45 |
| Hunter hurt / retreat / recover | Muffled suit compression / cable dragging away / inspection lamp warming up | .25 / .9 / .8 |
| Hunter defeated | Empty waterproof fabric crumples and a glass housing settles with a final click | 1.5 |
| Extraction imminent / result reveal | Clear rising station chime / soft card slide and stamp | .9 / .35 |

## Godot handoff

Keep 48 kHz WAV masters. Export Ogg Vorbis for long loops and short WAVs for frequent one-shots. Route to Music, Ambience, SFX and UI buses. Start with claim, local target, wind-up, strike, repair, breach, EMP and retreat. Test those before adding the music.

- Play local target taps once on target change. For another shelter use a quieter filtered impact and flash that room’s marker. Avoid revealing hidden locations through audio.
- Fit the wind-up to the real warning interval. If the server provides no advance cue, omit it until one exists. Stop it immediately on interruption. Never play an impact for a cancelled action.
- Trigger effects once per confirmed event. Use the first snapshot after reconnect as a silent baseline. Avoid resource sounds on every passive tick.
- Test on a single phone speaker with music enabled. Listeners should identify approach, contact and breach without stereo. Repeat with audio muted and verify matching target, damage and breach indicators.
