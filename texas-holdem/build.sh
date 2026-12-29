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
case "${1:-}" in
    test|family-test) ;;
    *) bash ../scripts/signer.sh key "$data/keystores/debug.keystore"; java="$JAVA_HOME" ;;
esac
if [ ! -e "$data/export_templates" ]; then ln -s "$templates" "$data/export_templates"; fi
cat > "$data/editor_settings-4.6.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$java"
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/shutdown_adb_on_exit = false
EOF
"$godot" --headless --import
if [ "${1:-}" = family ]; then
    apk="$PWD/build/family-v15-debug.apk"
    rm -f "$apk"
    "$godot" --headless --export-debug Family "$apk"
    bash ../scripts/signer.sh apk "$apk" || { mv "$apk" "$apk.wrong-key"; exit 1; }
    exit
fi
if [ "${1:-}" = test ] || [ "${1:-}" = family-test ]; then
    "$godot" --headless --script res://tests/touch.gd
    for mode in tap timer; do
        output=$("$godot" --headless --script res://tests/exit.gd -- "$mode")
        echo "$output" | grep "Exit check: $mode"
    done
    AGENT_BROWSER_SOCKET_DIR=$(mktemp -d "${TMPDIR:-/tmp}/holdem.XXXXXX")
    export AGENT_BROWSER_SOCKET_DIR
    filters=()
    if [ "$1" = family-test ]; then
        filters=(--tests 'family.*')
    fi
    (cd android/build && TEST_BROWSERS=1 AGENT_BROWSER_DEFAULT_TIMEOUT=5500 ./gradlew testStandardDebugUnitTest --rerun --console plain "${filters[@]}")
    "$godot" --headless --script res://tests/motion.gd
    output=$("$godot" --headless --script res://tests/family.gd --quit-after 3000)
    echo "$output" | grep "Family Board controls passed"
    exit
fi
if [ "${1:-}" = rsa ]; then
    "$godot" --headless --export-debug "RSA comparison" "$PWD/build/rsa-comparison-v5-debug.apk"
    exit
fi
if [ "${1:-}" = setup ] || [ "${1:-}" = keys ]; then
    "$godot" --headless --export-debug "Key setup" "$PWD/build/key-setup-v4-debug.apk"
    if [ "$1" = keys ]; then
        "$godot" --headless --export-debug "Key verify" "$PWD/build/key-verify-v6-debug.apk"
    fi
    exit
fi
"$godot" --headless --export-debug Android "$PWD/build/symbols-debug.apk"
