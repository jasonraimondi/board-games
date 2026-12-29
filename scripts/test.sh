#!/bin/bash
# Tests signer.sh and board-install with throwaway keys and a stand-in for board-connect. Board is never contacted.
set -eu
umask 077
cd "$(dirname "$0")"
export JAVA_HOME="${JAVA_HOME:-$HOME/Applications/temurin-17.0.21.1+2.jdk/Contents/Home}"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
tools="$ANDROID_HOME/build-tools/36.1.0"
work=$(mktemp -d "${TMPDIR:-/tmp}/scripts-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
export TMPDIR="$work" BOARD="$work/board"
mkdir "$work/bin" "$BOARD"
failures=0

expect() {
    local what=$1 code=$2 text=$3 got=0
    shift 3
    output=$("$@" 2>&1) || got=$?
    if [ "$got" != "$code" ] || [[ $output != *"$text"* ]]; then
        printf 'FAILED: %s\nexpected exit %s and "%s", got exit %s and:\n%s\n' "$what" "$code" "$text" "$got" "$output"
        failures=$((failures + 1))
    fi
}

cat > "$work/bin/board-connect" <<'STAND_IN'
#!/bin/bash
echo "$*" >> "$BOARD/calls"
case "$1" in
    status) if [ -f "$BOARD/unplugged" ]; then echo 'Error: status failed: context deadline exceeded' >&2; exit 1; fi; echo 'ready: true' ;;
    install) if [ -f "$BOARD/full" ]; then echo 'Error: install failed' >&2; exit 1; fi; echo 'Installed app.' ;;
    launch) if [ "$2" != app ]; then echo "Error: no dev-installed app is addressed by \"$2\"" >&2; exit 1; fi; touch "$BOARD/launched"; echo 'Launched app.' ;;
    logs) cat "$BOARD/old.log"; if [ -f "$BOARD/launched" ]; then cat "$BOARD/new.log"; fi ;;
    screenshot) [ -f "$BOARD/screen.png" ] && cp "$BOARD/screen.png" "$3" ;;
esac
STAND_IN
printf '#!/bin/bash\n' > "$work/bin/sleep"
chmod +x "$work/bin/"*
export PATH="$work/bin:$PATH"

png() { echo "$1" | base64 -d > "$BOARD/screen.png"; }
line() { echo "12-27 $1 V/Godot   ( $2): $3: GodotFragment{558d3b} (019dfee5 id=0x7f070033)"; }
board() {
    rm -f "$BOARD"/*
    line 21:08:13.364 8984 OnResume > "$BOARD/old.log"
    case "$1" in lit) png iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVQI12MQibIBAAEwAKsR1XuDAAAAAElFTkSuQmCC ;; black) png iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVQI12NgYGAAAAAEAAEnNCcKAAAAAElFTkSuQmCC ;; esac
    cat > "$BOARD/new.log"
}
install() { expect "$1" "$2" "$3" ./board-install "$work/game.webapp.zip" "${4:-app}"; }
touch "$work/game.webapp.zip"

line 21:48:16.027 9924 OnResume | board lit
install "a game on the screen" 0 "RUNNING"
{ line 21:48:16.027 9924 OnResume; line 21:48:16.060 9924 OnPause; line 21:48:16.095 9924 OnStop; } | board black
install "both signs of sleep" 5 "stopped after 68 ms"
{ line 23:59:59.970 9924 OnResume; line 00:00:00.038 9924 OnStop; } | board black
install "sleep at midnight" 5 "stopped after 68 ms"
{ line 21:48:16.027 9924 OnResume; line 21:48:16.095 9924 OnStop; } | board lit
install "a quick stop with a lit screen" 6 "NOT SURE"
line 21:48:16.027 9924 OnResume | board black
install "a black screen without a stop" 6 "Perhaps Board is asleep"
{ line 21:48:16.027 9924 OnResume; line 21:48:20.095 9924 OnStop; } | board black
install "a black screen after a late stop" 6 "NOT SURE"
board lit < /dev/null
install "only an old start in the log" 6 "NOT SURE"
line 21:48:16.027 9924 OnResume | board none
install "no screenshot" 6 "There is no usable screenshot"
{ line 21:48:16.027 9924 OnResume; echo '12-27 21:48:17.000 E/AndroidRuntime( 9924): FATAL EXCEPTION: main'; } | board lit
install "a crash" 4 "CRASHED"
{ line 21:48:16.027 9924 OnResume; echo '12-27 21:48:16.030 I/GodotPluginRegistry( 9924): Registering runtime plugin AndroidRuntime'; } | board lit
install "a harmless line that names AndroidRuntime" 0 "RUNNING"
script_error() { printf '12-29 %s E/godot   ( %s): %s\n' "$1" "$2" "SCRIPT ERROR: $3" "$1" "$2" "   at: $4"; }
{
    line 21:48:16.027 9924 OnResume
    script_error 21:48:17.000 9924 "Invalid operands 'int' and 'bool'." "_follow_menu (res://table.gd:173)"
    script_error 21:48:17.016 9924 "A later error." "_draw (res://table.gd:9)"
} | board lit
install "script errors in a running game" 7 "RUNNING, WITH SCRIPT ERRORS: 2."
if [[ $output != *"Invalid operands 'int' and 'bool'."*"_follow_menu (res://table.gd:173)"* ]] || [[ $output == *"A later error."* ]]; then
    echo "FAILED: does not show the first script error alone: $output"
    failures=$((failures + 1))
fi
line 21:48:16.027 9924 OnResume | board lit
script_error 21:08:14.000 8984 "An old error." "_draw (res://table.gd:9)" >> "$BOARD/old.log"
install "a script error of an earlier run" 0 "RUNNING"
line 21:48:16.027 9924 OnResume | board lit
install "a wrong id" 1 "NOT LAUNCHED" other
line 21:48:16.027 9924 OnResume | board lit
touch "$BOARD/full"
install "a refused install" 1 "NOT INSTALLED"
line 21:48:16.027 9924 OnResume | board lit
touch "$BOARD/unplugged"
install "no answer" 3 "NOT REACHABLE"
if grep -q install "$BOARD/calls"; then echo "FAILED: installed on a Board that does not answer"; failures=$((failures + 1)); fi

key="$work/other.keystore"
keytool() { "$JAVA_HOME/bin/keytool" "$@" 2> /dev/null; }
keytool -genkeypair -keystore "$key" -storepass android -keypass android -alias androiddebugkey -keyalg RSA -validity 9 -dname CN=Other
expect "a missing key" 1 "the signing key is missing" ./signer.sh key "$work/none"
expect "another key" 1 "the signing key is not the shared one" ./signer.sh key "$key"

echo '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="fun.test"><uses-sdk android:minSdkVersion="30"/></manifest>' > "$work/AndroidManifest.xml"
"$tools/aapt2" link -I "$ANDROID_HOME/platforms/android-36/android.jar" --manifest "$work/AndroidManifest.xml" -o "$work/other.apk"
PATH="$JAVA_HOME/bin:$PATH" "$tools/apksigner" sign --ks "$key" --ks-pass pass:android "$work/other.apk"
rm -f "$BOARD/calls"
expect "an APK with another signer" 1 "Not signed with the shared key" ./board-install "$work/other.apk" app
expect "a file that is no APK" 1 "Could not read the signer" ./signer.sh apk "$work/game.webapp.zip"
if [ -f "$BOARD/calls" ]; then echo "FAILED: contacted Board for an APK with another signer"; failures=$((failures + 1)); fi

[ "$failures" = 0 ] || exit 1
echo "Script tests passed"
