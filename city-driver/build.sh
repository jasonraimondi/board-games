#!/bin/bash
# Usage: build.sh [--without-game]
# Builds the signed APK from your engine checkout and this folder. See config.example.sh.
set -euo pipefail
umask 077
cd "$(dirname "$0")"
if [ ! -f local/config.sh ]; then echo "Copy config.example.sh to local/config.sh and fill it in." >&2; exit 1; fi
ENGINE='' GAME='' TEXTS=''
source local/config.sh
name=city-driver
case "${1:-}" in
    --without-game) GAME= ;;
    '') if [ -n "$GAME" ]; then name=city-driver-with-game; fi ;;
    *) sed -n 2p "$0" >&2; exit 2 ;;
esac

export JAVA_HOME="${JAVA_HOME:-$HOME/Applications/temurin-17.0.21.1+2.jdk/Contents/Home}"
export PATH="$JAVA_HOME/bin:$PATH"
sdk="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
tools="$sdk/build-tools/36.1.0"
platform="$sdk/platforms/android-35/android.jar"
ndk="$sdk/ndk/28.1.13356709/toolchains/llvm/prebuilt/darwin-x86_64/bin"
key="../texas-holdem/build/home/Library/Application Support/Godot/keystores/debug.keystore"
bash ../scripts/signer.sh key "$key"

work=build/work
engine="$work/engine"
libs="$work/apk/lib/arm64-v8a"
rm -rf "$work"
mkdir -p "$engine" "$libs" "$work/classes" "$work/assets"
cp "$ENGINE"/android/*.java "$ENGINE"/android/*.[ch] "$engine/"
python3 edit-engine.py "$engine" ${TEXTS:+"$TEXTS"}
package=$(sed -n 's/^package \(.*\);/\1/p' "$engine/MainActivity.java")
library=$(sed -n 's/.*loadLibrary("\([^"]*\)").*/\1/p' "$engine/MainActivity.java")

unzip -qj ../sdk/board-godot-sdk-*.zip '*/addon/*/release/board.aar' -d "$work"
unzip -q "$work/board.aar" classes.jar 'jni/arm64-v8a/*' -d "$work/board"
cp "$work"/board/jni/arm64-v8a/*.so "$libs/"

# The left-out file is the engine's version for another platform.
find "$ENGINE/src" -name '*.c' ! -name platform_gasm.c -print0 | xargs -0 "$ndk/aarch64-linux-android29-clang" \
    -std=gnu11 -O2 -DOG_ANDROID -I"$ENGINE/src" -I"$engine" \
    -shared -fPIC -Wl,-z,max-page-size=16384 -o "$libs/lib$library.so" \
    "$engine/backend.c" -lm -llog -landroid -laaudio

javac --release 8 -Xlint:-options -cp "$platform:$work/board/classes.jar" -d "$work/classes" "$engine"/*.java java/*.java
find "$work/classes" -name '*.class' -print0 |
    xargs -0 "$tools/d8" --min-api 29 --lib "$platform" --output "$work/apk" "$work/board/classes.jar"

if [ -n "$GAME" ]; then
    # The download can be a ZIP around the installer.
    if unzip -Z1 "$GAME" 2>/dev/null | grep -qi '\.exe$'; then
        unzip -qojC "$GAME" '*.exe' -d "$work/installer"
        GAME=$(find "$work/installer" -type f)
    fi
    java -cp "$work/classes" "$package.InstallerImport" "$GAME" "$work/assets/gamedata"
fi

sed "s/\"ENGINE\./\"$package./" AndroidManifest.xml > "$work/AndroidManifest.xml"
"$tools/aapt2" compile --dir res -o "$work/res.zip"
"$tools/aapt2" link --manifest "$work/AndroidManifest.xml" -I "$platform" -A "$work/assets" -0 cab \
    -o "$work/unsigned.apk" "$work/res.zip"
(cd "$work/apk" && zip -qr ../unsigned.apk .)
"$tools/zipalign" -f 4 "$work/unsigned.apk" "$work/aligned.apk"

apk="$PWD/build/$name.apk"
"$tools/apksigner" sign --ks "$key" --ks-key-alias androiddebugkey --ks-pass pass:android --key-pass pass:android \
    --v4-signing-enabled false --out "$apk" "$work/aligned.apk"
bash ../scripts/signer.sh apk "$apk"
rm -rf "$work"
shasum -a 256 "$apk"
