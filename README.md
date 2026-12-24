# -NOMAD-LIFE-SIMULATOR
## Steppe prototype 0.14 (Godot 4.8 stable)

Open the project and run V4. The original V3 scene remains available.
Follow the bearing from the UAZ nose. Stop within 18 m and press Job
at the ger, lake, ger again, then market. Rest at the ger for eight
game hours. Buy sheep there between jobs for ₮8000. The herd caps at
ten. Deliveries raise the payout bonus through level 11. Each day lasts
four minutes and each season lasts three days. Performance mode hides
precipitation while wet and snowy roads still affect grip.

F5 or SAVE records progress and position locally. Stop and switch off
the engine before F9 or LOAD. Older vehicle-only saves retain the current
career. Back up user://vehicle_save.cfg before trying the prototype.

### Convoy
On trusted local Wi-Fi one player selects LAN then Host. Others enter
the host's local IP and press Join. Allow UDP 24714 on the private network.
Leave disconnects. Up to four participants share vehicle poses only.
Remote cars are visual proxies without collisions. Jobs, money, weather
and saves are local. No public matchmaking, authentication or dedicated
server. Do not expose the port to the internet.

### Verification and Android
Run bash tests/run.sh on Linux with Godot 4.8 on PATH. The runner uses
temporary user data and a local UDP port. The integration test moves the
car directly between objectives. Drive the route manually before release.
Compare frame time and memory on PC and an actual Android device, check
pedals, clutch, camera, keyboard, UI overlap, save reload and LAN reconnect.

The Android preset uses provisional package mn.bcaju.nomadlife and code 14.
With Android SDK, JDK 17, debug keystore and matching Godot export
templates configured, create build/ and run
godot --headless --export-debug Android build/nomad.apk.
Debug artifacts are for testing only. Confirm package ownership and version
code, use a private release key outside Git, verify the signature and test
installation and upgrade before distribution. No automatic publishing.
