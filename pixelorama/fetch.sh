#!/bin/bash
# Usage: fetch.sh
# Puts into build/ what git does not hold: Pixelorama v1.2.5 with our part added, Godot 4.8 with
# its Android files, and the Board library from the SDK.
set -eu
cd "$(dirname "$0")"
commit=06c1a93b7d6c78f7220e115719665585592fcaef
app=build/pixelorama
godot=build/godot

get() {
    curl -fL --retry 3 -sS -o "$godot/$1" "https://github.com/godotengine/godot/releases/download/4.8-stable/$1"
    echo "$2  $godot/$1" | shasum -a 512 -c -
}

mkdir -p "$app" "$godot"
if [ ! -d "$app/.git" ]; then git init -q "$app"; fi
if ! git -C "$app" cat-file -e "$commit^{commit}" 2>/dev/null; then
    git -C "$app" fetch -q --depth 1 https://github.com/Orama-Interactive/Pixelorama.git "$commit"
fi
git -C "$app" -c advice.detachedHead=false checkout -qf "$commit"
# Without --unidiff-zero, git refuses a patch that quotes no lines around a change.
git -C "$app" apply --unidiff-zero "$PWD/upstream/board.patch"
mkdir -p "$app/src/Board" "$app/board/tests"
cp src/* "$app/src/Board/"
cp tests/* "$app/board/tests/"

if [ ! -d "$godot/Godot.app" ]; then
    get Godot_v4.8-stable_macos.arm64.zip 3df1db4f3b3ecfaf9d759166e3129881a3cf88e3c2ad9190cbd6d7831c42826aa13aa468e71d83c27368c6fabd0f5689b6902ce3ce350e60a04ac081ae8991b5
    unzip -qo "$godot/Godot_v4.8-stable_macos.arm64.zip" -d "$godot"
    rm "$godot/Godot_v4.8-stable_macos.arm64.zip"
fi
if [ ! -f "$godot/4.8.stable/version.txt" ]; then
    get Godot_v4.8-stable_export_templates.tpz 1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed497fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307
    unzip -qoj "$godot/Godot_v4.8-stable_export_templates.tpz" 'templates/android*' templates/version.txt -d "$godot/4.8.stable"
    rm "$godot/Godot_v4.8-stable_export_templates.tpz"
fi

android="$app/android/build"
if [ ! -f "$app/android/.build_version" ]; then
    rm -rf "$app/android"
    mkdir -p "$android"
    unzip -q "$godot/4.8.stable/android_source.zip" -d "$android"
    touch "$android/.gdignore"
    echo distributionSha256Sum=6f74b601422d6d6fc4e1f9a1ab6522f642c2fdcbc15ae33ebd30ba3d7198e854 >> "$android/gradle/wrapper/gradle-wrapper.properties"
    echo 'android.builder.sdkDownload=false' >> "$android/gradle.properties"
    # Stored without compression, Pixelorama's files open in seconds instead of minutes.
    echo "android.androidResources.noCompress += ['pck', 'sparsepck']" >> "$android/build.gradle"
    # The NDK version that the other games use. The build only strips libraries with it.
    perl -pi -e 's/29\.0\.14206865/28.1.13356709/' "$android/config.gradle"
    # Without a version here, this part asks for build tools that the other games do not need.
    perl -pi -e 's/^(\s*)compileSdk = versions.compileSdk\n/$&$1buildToolsVersion = versions.buildTools\n/' "$android/dataLib/build.gradle"
    unzip -qoj ../sdk/board-godot-sdk-*.zip '*/addon/*/release/board.aar' -d build
    unzip -qo build/board.aar classes.jar 'jni/arm64-v8a/*' -d build/board
    cp build/board/classes.jar "$android/libs/release/board.jar"
    mkdir -p "$android/src/main/jniLibs"
    cp -R build/board/jni/arm64-v8a "$android/src/main/jniLibs/"
    # Written last: it marks the folder as complete.
    cp "$godot/4.8.stable/version.txt" "$app/android/.build_version"
fi
cp java/*.java "$android/src/main/java/com/godot/game/app/"
