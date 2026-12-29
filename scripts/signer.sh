#!/bin/bash
# Usage: signer.sh key <keystore> | apk <apk>
# Fails unless the file belongs to the one signing key that all Godot games share.
set -eu
shared=2f62a5ecc12ac8ceff0fd22cbc0a2e9d8a212518b26d35d9fd82bd2fb83c5909
export JAVA_HOME="${JAVA_HOME:-$HOME/Applications/temurin-17.0.21.1+2.jdk/Contents/Home}"
export PATH="$JAVA_HOME/bin:$PATH"
sdk="${ANDROID_HOME:-$HOME/Library/Android/sdk}"

is_shared() {
    [ -f "$1" ] && [ "$(keytool -exportcert -keystore "$1" -storepass android -alias androiddebugkey 2>/dev/null | shasum -a 256 | cut -d' ' -f1)" = "$shared" ]
}

case "${1:-}" in
    key)
        if is_shared "$2"; then exit; fi
        if [ -f "$2" ]; then found="is not the shared one"; else found="is missing"; fi
        echo "Stopped before the build: the signing key $found. Board would refuse the update." >&2
        main="$(cd "$(git -C "$(dirname "$0")" rev-parse --path-format=absolute --git-common-dir)/.." && pwd)"
        source="$main/texas-holdem/build/home/Library/Application Support/Godot/keystores/debug.keystore"
        if [ "$source" != "$2" ] && is_shared "$source"; then
            printf 'Copy the shared key from the main checkout, then build again:\n  mkdir -p "%s" && cp -p "%s" "%s"\n' "$(dirname "$2")" "$source" "$2" >&2
        else
            printf 'The shared key is not in the main checkout either:\n  %s\nStop and ask Jason to restore it from his copy. A new key cannot replace it.\n' "$source" >&2
        fi
        exit 1
        ;;
    apk)
        if ! certificates=$("$sdk/build-tools/36.1.0/apksigner" verify --print-certs "$2"); then
            echo "Could not read the signer of $2" >&2
            exit 1
        fi
        if [ "$(echo "$certificates" | sed -n 's/.*certificate SHA-256 digest: //p')" != "$shared" ]; then
            echo "Not signed with the shared key, so it cannot update the installed app: $2" >&2
            exit 1
        fi
        ;;
    *) sed -n 2p "$0" >&2; exit 2 ;;
esac
