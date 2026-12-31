#!/bin/bash
set -eu
umask 077
cd "$(dirname "$0")"
bash prepare.sh
godot="$HOME/Applications/Godot-4.6.3.app/Contents/MacOS/Godot"
export JAVA_HOME="$HOME/Applications/temurin-17.0.21.1+2.jdk/Contents/Home"
export ANDROID_HOME="$HOME/Library/Android/sdk"
export PATH="$JAVA_HOME/bin:$PATH"
work="$PWD/build/home"
templates="$HOME/Library/Application Support/Godot/export_templates"
export HOME="$work" CFFIXED_USER_HOME="$work" ANDROID_USER_HOME="$work/ah" GRADLE_USER_HOME="$work/gradle"
data="$work/Library/Application Support/Godot"
mkdir -p "$data" "$ANDROID_USER_HOME"
# With a Java path, Godot makes a new signing key whenever none is there.
java=
if [ "${1:-}" = apk ]; then
    bash ../scripts/signer.sh key "$data/keystores/debug.keystore"
    java="$JAVA_HOME"
fi
if [ ! -e "$data/export_templates" ]; then ln -s "$templates" "$data/export_templates"; fi
cat > "$data/editor_settings-4.6.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$java"
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/shutdown_adb_on_exit = false
EOF

run() {
    local passed="$1"
    shift
    output=$("$godot" "$@" 2>&1) || { echo "$output"; exit 1; }
    if echo "$output" | grep -qE 'SCRIPT ERROR|Parse Error' || ! echo "$output" | grep "$passed"; then
        echo "$output"
        exit 1
    fi
}

gradle() { (cd android/build && ./gradlew --console plain "$@"); }

mode="${1:-}"
case "$mode" in
    test)
        gradle macTable testStandardDebugUnitTest --rerun
        "$godot" --headless --import
        run 'Table passed' --headless --script res://tests/table.gd --quit-after 40000
        ;;
    browsers)
        # The path of a socket has to be short.
        AGENT_BROWSER_SOCKET_DIR=$(mktemp -d /tmp/hex-isle.XXXXXX)
        export AGENT_BROWSER_SOCKET_DIR
        gradle macTable
        "$godot" --headless --import
        run 'Phones passed' --script res://tests/phones.gd -- "${2:?Name a folder for pictures}"
        ;;
    play)
        gradle macTable
        "$godot" --import --headless
        exec "$godot" --script res://tests/play.gd
        ;;
    pictures)
        gradle macTable
        "$godot" --headless --import
        run 'Pictures saved' --script res://tests/pictures.gd -- "${2:?Name a folder}"
        ;;
    apk)
        apk="$PWD/build/hex-isle-debug.apk"
        rm -f "$apk"
        "$godot" --headless --import
        "$godot" --headless --export-debug Android "$apk"
        bash ../scripts/signer.sh apk "$apk" || { mv "$apk" "$apk.wrong-key"; exit 1; }
        shasum -a 256 "$apk"
        ;;
    *) echo "Usage: build.sh test | browsers <folder> | play | pictures <folder> | apk" >&2; exit 2 ;;
esac
