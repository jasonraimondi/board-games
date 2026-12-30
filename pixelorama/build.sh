#!/bin/bash
# Usage: build.sh test <folder for pictures> | apk
set -eu
umask 077
mode="${1:-}"
case "$mode" in
    test) mkdir -p "${2:?Name a folder}"; out="$(cd "$2" && pwd)" ;;
    apk) ;;
    *) sed -n 2p "$0" >&2; exit 2 ;;
esac
cd "$(dirname "$0")"
games="$(cd .. && pwd)"
key="$games/texas-holdem/build/home/Library/Application Support/Godot/keystores/debug.keystore"
if [ "$mode" = apk ]; then bash "$games/scripts/signer.sh" key "$key"; fi
bash fetch.sh
build="$PWD/build"
godot="$build/godot/Godot.app/Contents/MacOS/Godot"
cd build/pixelorama
rm -f src/Board/data.zip
(cd pixelorama_data && zip -qrXD ../src/Board/data.zip Brushes Palettes Patterns)

if [ "$mode" = test ]; then
    home="$build/test-home"
    data="$home/Library/Application Support/pixelorama"
    rm -rf "$home"
    mkdir -p "$data"
    export HOME="$home" CFFIXED_USER_HOME="$home"
    "$godot" --headless --import
    printf '[autoload]\n\nDrive="*res://board/tests/drive.gd"\n\n[input_devices]\n\npointing/emulate_touch_from_mouse=true\n' > "$data/override.cfg"
    "$godot" --windowed --resolution 1920x1080 -- "$out" > "$out/drive.log" 2>&1 &
    app=$!
    ( sleep 150; kill "$app" 2>/dev/null ) &
    watchdog=$!
    result=0
    wait "$app" || result=$?
    pkill -P "$watchdog" || true
    grep -E '^(ok|FAILED)|failed$|SCRIPT ERROR|Parse Error' "$out/drive.log" || result=1
    exit "$result"
fi

export JAVA_HOME="${JAVA_HOME:-$HOME/Applications/temurin-17.0.21.1+2.jdk/Contents/Home}"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export PATH="$JAVA_HOME/bin:$PATH"
work="$build/home"
export HOME="$work" CFFIXED_USER_HOME="$work" ANDROID_USER_HOME="$work/ah" GRADLE_USER_HOME="$work/gradle"
data="$work/Library/Application Support/Godot"
mkdir -p "$data/export_templates" "$ANDROID_USER_HOME"
ln -sfn "$build/godot/4.8.stable" "$data/export_templates/4.8.stable"
# With a Java path, Godot makes a new key when it finds none, so the settings name the shared one.
cat > "$data/editor_settings-4.8.tres" <<END
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/debug_keystore = "$key"
export/android/shutdown_adb_on_exit = false
END
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$key"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
apk="$build/pixelorama-board.apk"
rm -f "$apk"
"$godot" --headless --import
"$godot" --headless --export-release Android "$apk"
bash "$games/scripts/signer.sh" apk "$apk" || { mv "$apk" "$apk.wrong-key"; exit 1; }
shasum -a 256 "$apk"
