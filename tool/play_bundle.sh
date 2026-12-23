#!/bin/bash
# play_bundle.sh <build-name> <build-number>: the Google Play bundle (.aab) of Dev Launcher.
# Builds the Play copy: no self-update from GitHub and no Force stop through the accessibility
# service (lib/services/distribution.dart). It switches `builtFor` to `play` for the build and
# always puts it back. Signs with the upload key named by DARTVEL_ANDROID_KEYSTORE and friends
# (on the SigmaDev server: ~/.config/android-signing/dev_launcher/upload.jks, DEV_LAUNCHER_KEYSTORE_PASSWORD).
# Heavy: run it through the server's ~/heavy.sh.
set -euo pipefail
name=${1:?build name, e.g. 0.1.22}; number=${2:?build number, above every uploaded one}
cd "$(dirname "$0")/.."
file=lib/services/distribution.dart
github='const LauncherDistribution builtFor = LauncherDistribution.github;'
play='const LauncherDistribution builtFor = LauncherDistribution.play;'
grep -qxF "$github" "$file" || { echo "$file does not build the GitHub copy; not touching it" >&2; exit 1; }
trap 'sed -i "s/^${play}\$/${github}/" "$file"' EXIT
sed -i "s/^${github}\$/${play}/" "$file"
grep -qxF "$play" "$file"
dart run dartvel_cli:dartvel build android --format aab --build-name "$name" --build-number "$number"
ls -la build/app/outputs/bundle/release/
