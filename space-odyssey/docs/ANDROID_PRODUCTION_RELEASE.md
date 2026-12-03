# GigaOrbit Android signing and release qualification

Status: proposed release configuration, not a signed production artifact or device qualification.
The RC4 gameplay merge is 811e53c913eb2e40da3ec84804f87211accca080.

## Stable identity
Android Production uses com.giga3enterprise.gigaorbit, ARM64, version 1.0.0/code 1,
and no internet or network-state permission. This is a proposed new production package,
not an update to previous QA apps; keep their data intact. Increment version/code for
future releases. Confirm the package identity and distribution signing plan before first publication.
Google Play App Signing and sideloaded APKs must use compatible app-signing certificates for
in-place updates; do not assume the Play upload key equals the app-signing key.

## Owner-controlled signing key
If a permanent app key already exists, reuse it; do not generate a replacement.
Otherwise, on a trusted computer outside the repository create a key once:
```sh
keytool -genkeypair -v -keystore "$HOME/gigaorbit-release.p12" -storetype PKCS12 -alias gigaorbit -keyalg RSA -keysize 2048 -validity 10000
keytool -list -v -keystore "$HOME/gigaorbit-release.p12" -alias gigaorbit
```
Store encrypted backups independently. Record the certificate SHA-256 in a trusted release record.
Never paste or commit the private key, passwords, or base64 key contents. Supply the Godot release
environment variables using a trusted local terminal or a protected CI environment; PR CI must remain
debug-only and must never receive production keys.

With Godot 4.4.1, export templates, Android SDK, and build tools on PATH:
```sh
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$HOME/gigaorbit-release.p12"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=gigaorbit
read -rs -p "Release password: " GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD; echo
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
read -r -p "Recorded certificate SHA-256: " GIGAORBIT_RELEASE_CERT_SHA256
export GIGAORBIT_RELEASE_CERT_SHA256
bash scripts/export_production_android.sh
unset GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
```
The script verifies certificate identity, archive and alignment, production package, ARM64, offline
permissions and non-debuggable output. It does not publish. Do not distribute an old output
if a new export fails.

## Tecno Spark 10 Pro qualification (manual, before distribution)
Record build SHA, APK checksum, package, Android OS, device, video, and pass/fail for each:
- Clean install from RC4 test APK alongside existing QA apps; no account or internet required.
- Airplane mode: cold start, crew selection, launch, four ascent stages, orbit, manual and guided
  course correction, Moon approach, landing gear, braking, touchdown, and surface exploration.
- Hold joystick while pressing brake/gear/interact in both finger orders; release or background
  with controls held, then resume without stuck input.
- Drive rover, brake, collect samples, return, repair antenna, plant flag, receive first-clear reward;
  replay without duplicate first-clear rewards.
- Unlock Mars, complete surface research, then verify Europa/Titan and orbital routes to Jupiter,
  Saturn and Neptune as unlocked.
- Adjust music, effects, radio, camera and zoom; pause/resume; force-stop and restore checkpoints.
- Run at least 20 minutes; measure sustained FPS (target >=30), frame stalls, thermal behavior,
  memory, and crashes; report actual results, not assumed performance.
- On permanent-signed builds, install v1 and upgrade to a higher version code using the same
  certificate; check that saves and purchases remain intact. Do not uninstall previous QA apps.

Release gate: automated checks, production signing verification, physical qualification,
and explicit distribution approval must all be recorded. A green debug export alone is not
a production release.
