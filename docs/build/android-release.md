# Android production release

[Handbook](README.md) · [TRD](trd.md) · [Build phases](implementation.md) · [Verification](verification.md)

## Engine and services

Build the portrait 2D game in Godot 4 with GDScript. Start with the Compatibility renderer and profile on the oldest supported phone. Pin a stable engine version and its matching export templates in CI. Pin Node.js LTS on the authoritative server. Use the existing JSON WebSocket protocol over TLS. Keep combat, money, ownership and match results on the server. The app ships with a production endpoint and displays a version mismatch before joining an incompatible match.

## Android toolchain and deliverables

1. Install Godot, its matching export templates, OpenJDK 17 and the Android SDK packages listed for the pinned Godot release. Configure the SDK and JDK paths in Godot. Enable Android network access in the export preset.
2. Choose your own permanent Android package ID. Configure portrait orientation, arm64-v8a, increasing version codes and the target API required by Play at submission. Keep separate staging and production presets and package IDs so both can be installed together.
3. Create and secure the release signing material. Keep passwords and keystore files out of source control. Use your release key for direct distribution and configure the Play upload key and Play App Signing for the store. Keep a recoverable backup and verify signing continuity for upgrades on each channel.
4. Export a signed release APK for direct device installation. Enable the Android Gradle build and export a signed AAB for Play Console. Publish first to internal testing. Install from that track on test devices to verify the actual distributed build.
5. Record artifact hashes, version code, signing certificate identifiers, server deployment version and rules hash. Verify an upgrade from the last distributed version. Complete the Play listing and required declarations before rollout.

See [Godot Android export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html) and [Android Gradle builds](https://docs.godotengine.org/en/stable/tutorials/export/android_gradle_build.html).

## Hosting and rollout

Deploy the Node service on a cloud container or VM with a public domain, TLS, health checks, logs and automatic process restart. A single-region launch can use the documented SQLite design on a persistent volume with backup and a tested restore. Active matches live in memory and are interrupted by a process crash. Drain before planned deploys. Before adding match workers, use shared durable storage and route each match to a single authoritative worker for its lifetime.

Maintain staging and production separately. Run a staging match over Wi-Fi and mobile data, test background/resume and server loss, and load test against the intended launch concurrency. Set alerts on tick delay, reconnect failures and result-write failures. Keep the server compatible with the previous production client during staged rollout, or gate unsupported versions before lobby entry. Roll back the server image if matchmaking or results regress. Keep installed clients on a supported protocol throughout rollback.

Production acceptance requires a signed APK and Play AAB, live matchmaking from separate networks, durable results, a verified upgrade and recovery through a lost connection. Track crash rate, join success and final result commits during staged rollout.
