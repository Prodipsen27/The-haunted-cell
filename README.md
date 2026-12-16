# Night Shift | 1v6 Asymmetric Shelter Survival

Private matches support up to seven players: six defenders and one hunter (**Solo Defender**, **Solo Hunter**, or private 1v6 lobbies with instant or two-minute bot fill).

- **Direct Movement, Camera & Fog of War:** Move with **WASD / Arrow keys**, the on-screen **virtual thumbstick**, or tap-to-move. Press **Tab / M** or **Cam** to toggle between the zoomed-in follow camera (with raycasted wall line-of-sight, directional flashlight cones, and acoustic sound ripples through fog) and the tactical annex overview.
- **Spatial Tile Building & Shelter Perks:** Arm a build tool and tap any interior floor tile (or double-tap to auto-place). Build up to three **Sentry Turrets** (with spatial firing arcs and hallway crossfire), **Aux Generators**, **Arc Capacitors** (+15 Charge cap and +2 supercharged damage to adjacent turrets), and **Repair Drones**. Each shelter (`LAUNDRY`, `RADIO`, `PUMP`, `FIRST AID`, `ARCHIVE`, `PANTRY`) grants a unique passive perk.
- **Corridor Objectives & Evacuation:** Unlatch your door to collect hallway **Salvage Crates** (+22S/+8C), restore the central **Main Breaker** during blackouts (+18S/+10C), or hit **EVAC** before your shutter shatters to flee on foot to a vacant shelter or an unlatched ally's room.
- **Playable Hunter & Evolution:** Human and bot Hunters earn XP from combat across Levels 1–4, unlocking **Feral Lunge** (+65% speed burst), **Jammer Roar** (disables nearby turrets), and **Corridor Blackout** (trips the main breaker).

See the [build handbook](docs/build/README.md) for subsequent combat, economy, reconnect and release work.

## Run on this computer

Use Node.js 24 and Godot 4.8. From this directory:

```sh
npm ci
npm test
npm start
```

The server stores results in `results.sqlite` in its working directory. Set `RESULTS_DB` to a file on persistent storage when deploying. Run one server instance per database.

For a one-player round, open the client, set the server address and choose **Play solo**. Five bot teammates and a bot hunter fill the other seats immediately. To play with a friend, keep the private room flow.

Run `godot --path client` in one terminal per player. Host a private match in the first client, then use its code on the other clients. Ready up and start the countdown from the host. Choose from six shelters. Tap the same shelter on both floor plans to try a contested claim. The map displays both defenders, shutter health, turret fire and the hunter’s target.

## Run the Android debug build over a private LAN

Start the server with `HOST=0.0.0.0 npm start` on a trusted network. Install the debug APK on each device, then replace the default loopback server address in the app with `ws://<server-lan-ip>:8080`. Both devices need a route to that IP. The production deployment will use WSS and authenticated sessions.

To rebuild the APK after changes:

```sh
godot --headless --path client --editor --import
godot --headless --path client --export-debug Android night-shift-debug.apk
```

The debug preset uses ARM64 and the temporary package ID `org.nightshiftgame.prototype`. If Wi-Fi drops during a match, keep the app open. The round continues, and the client retries while your seat is reserved for up to 60 seconds after the server detects the disconnect. After the result, either player can tap **Play again**. The rematch opens a fresh countdown. Ready up again to keep your seat. Open **Match history** from the main menu to see the last ten recorded rounds for this app installation on the selected server. Completed results survive a restart. Rounds interrupted by one are marked accordingly. Restarting the server still ends live matches, and force-closing the app loses its reconnect credential. Clearing app data removes the guest key needed to retrieve its history. Update all clients and the server together because the handshake changed.

## Live desktop preview

Run `npm run preview` from this directory. It opens the same Godot client used by the APK and starts an isolated loopback server with bot teammates. Click **Play preview**, then tap a shelter. Combat, construction and transfers use the normal match protocol. Closing the game window also stops its preview server. This mode keeps its results in memory and does not write to your LAN profile or result database.
