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

jvm() {
    AGENT_BROWSER_SOCKET_DIR=$(mktemp -d "${TMPDIR:-/tmp}/ptcg.XXXXXX")
    export AGENT_BROWSER_SOCKET_DIR
    (cd android/build && AGENT_BROWSER_DEFAULT_TIMEOUT=5500 ./gradlew testStandardDebugUnitTest --rerun --console plain "$@")
}

table() {
    "$godot" --headless --import
    output=$("$godot" --headless --script res://tests/table.gd --quit-after 12000 2>&1) || { echo "$output"; exit 1; }
    ! echo "$output" | grep -A4 "SCRIPT ERROR" || exit 1
    echo "$output" | grep "Board table passed" || { echo "$output"; exit 1; }
}

mode="${1:-}"
[ $# -eq 0 ] || shift
case "$mode" in
    test) table; jvm; GODOT="$godot" TEST_BROWSERS=1 jvm --tests pokemon.PlayTest.aWholeMatchWithEveryBattleActionOnBoard ;;
    test-all) table; GODOT="$godot" TEST_BROWSERS=1 jvm "$@" ;;
    jvm) jvm "$@" ;;
    table) table ;;
    apk)
        images=$(find card-images/assets/cards -name '*.jpg' | wc -l | tr -d ' ')
        if [ "$images" != 74 ]; then
            echo "Found $images of 74 card images. Run fetch-cards.sh first." >&2
            exit 1
        fi
        apk="$PWD/build/pokemon-debug.apk"
        rm -f "$apk"
        "$godot" --headless --import
        "$godot" --headless --export-debug Family "$apk"
        bash ../scripts/signer.sh apk "$apk" || { mv "$apk" "$apk.wrong-key"; exit 1; }
        shasum -a 256 "$apk"
        ;;
    *) echo "Usage: build.sh test | test-all [gradle options] | jvm [gradle options] | table | apk" >&2; exit 2 ;;
esac
