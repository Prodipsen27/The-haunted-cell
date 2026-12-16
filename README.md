# Night Shift | Hunter combat

The build lets two players host or join a private lobby, ready up and claim rooms on a shared server. The server grants exactly one owner per room on arrival. An unsuccessful defender walks back to the desk. At 20 seconds, remaining defenders receive open rooms automatically. Once rooms are assigned, each occupied room generates supplies and charge every second. Use the action tray to build and upgrade turrets, shutters and generators. The server-controlled hunter patrols the corridors and attacks shutters. Repair damaged shutters with supplies. When the hunter is at your shutter, spend six charge on **Door EMP** to stop three attacks while turrets keep firing. The ability has an eighteen-second cooldown. Confirm **Send charge** to give your teammate five charge, with an eight-second cooldown. You can send power only while both shelters are intact and the recipient has room for it. A breached defender watches the match while their teammate can still win. Defeat the hunter or survive until extraction.

See the [build handbook](../docs/build/README.md) for subsequent combat, economy, reconnect and release work.

## Run on this computer

Use Node.js 24 and Godot 4.8. From this directory:

```sh
npm ci
npm test
npm start
```

The server stores results in `results.sqlite` in its working directory. Set `RESULTS_DB` to a file on persistent storage when deploying. Run one server instance per database.

For a one-player round, open the client, set the server address and choose **Play solo**. A server-controlled teammate claims its own shelter and builds, repairs and shares charge. To play with a friend, keep the private room flow.

In two other terminals, run `godot --path client`. In the first instance, host a match and read its code. Enter that code in the second instance, ready up in both, and start from the host. Choose from six shelters. Tap the same shelter on both floor plans to try a contested claim. The map displays both defenders, shutter health, turret fire and the hunter’s target.

## Run the Android debug build over a private LAN

Start the server with `HOST=0.0.0.0 npm start` on a trusted network. Install the debug APK on each device, then replace the default loopback server address in the app with `ws://<server-lan-ip>:8080`. Both devices need a route to that IP. The production deployment will use WSS and authenticated sessions.

To rebuild the APK after changes:

```sh
godot --headless --path client --editor --import
godot --headless --path client --export-debug Android night-shift-debug.apk
```

The debug preset uses ARM64 and the temporary package ID `org.nightshiftgame.prototype`. If Wi-Fi drops during a match, keep the app open. The round continues, and the client retries while your seat is reserved for up to 60 seconds after the server detects the disconnect. After the result, either player can tap **Play again**. Both players ready up before the host starts a new round. Open **Match history** from the main menu to see the last ten recorded rounds for this app installation on the selected server. Completed results survive a restart. Rounds interrupted by one are marked accordingly. Restarting the server still ends live matches, and force-closing the app loses its reconnect credential. Clearing app data removes the guest key needed to retrieve its history. Update both clients and the server together because the handshake changed.

## Live desktop preview

Run `npm run preview` from this directory. It opens the same Godot client used by the APK and starts an isolated loopback server with an automated teammate. Click **Play preview**, then tap a shelter. Combat, construction and transfers use the normal match protocol. Closing the game window also stops its preview server. This mode keeps its results in memory and does not write to your LAN profile or result database.
