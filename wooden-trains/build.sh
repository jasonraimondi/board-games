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

mode="${1:-}"
case "$mode" in
    test)
        "$godot" --headless --import
        run 'Track passed' --headless --script res://tests/track.gd
        run 'Joining passed' --headless --script res://tests/joining.gd
        run 'Traffic passed' --headless --script res://tests/traffic.gd
        run 'Reversing passed' --headless --script res://tests/reversing.gd
        run 'Speeds passed' --headless --script res://tests/speeds.gd --quit-after 60000
        run 'People passed' --headless --script res://tests/people.gd
        run 'Following passed' --headless --script res://tests/following.gd --quit-after 60000
        run 'Saving passed' --headless --script res://tests/saving.gd
        run 'Tables passed' --headless --script res://tests/tables.gd --quit-after 60000
        run 'More passed' --headless --script res://tests/more.gd
        run 'Pieces passed' --headless --script res://tests/pieces.gd
        run 'Moving passed' --headless --script res://tests/moving.gd
        run 'Turns passed' --headless --script res://tests/turns.gd --quit-after 60000
        run 'Toys passed' --headless --script res://tests/toys.gd --quit-after 60000
        run 'Drawers passed' --headless --script res://tests/drawers.gd --quit-after 60000
        run 'Tool passed' --headless --script res://tests/tool.gd --quit-after 60000
        run 'Wood passed' --headless --script res://tests/wood.gd
        run 'Scenery passed' --headless --script res://tests/scenery.gd --quit-after 60000
        run 'Sizes passed' --headless --script res://tests/sizes.gd --quit-after 60000
        run 'Motion passed' --headless --script res://tests/motion.gd --quit-after 60000
        run 'Eraser passed' --headless --script res://tests/eraser.gd --quit-after 60000
        run 'Bins passed' --headless --script res://tests/bins.gd --quit-after 60000
        run 'Walking passed' --headless --script res://tests/walking.gd --quit-after 60000
        run 'Shepherd passed' --headless --script res://tests/shepherd.gd
        run 'Ball passed' --headless --script res://tests/ball.gd --quit-after 60000
        run 'Birds passed' --headless --script res://tests/birds.gd --quit-after 60000
        run 'Carousel passed' --headless --script res://tests/carousel.gd --quit-after 60000
        run 'Herding passed' --headless --script res://tests/herding.gd
        run 'Feeding passed' --headless --script res://tests/feeding.gd
        run 'Visits passed' --headless --script res://tests/visits.gd --quit-after 60000
        run 'Sound passed' --headless --script res://tests/sound.gd
        run 'Castle passed' --headless --script res://tests/castle.gd
        run 'Castle meets passed' --headless --script res://tests/castle_meets.gd
        run 'Night passed' --headless --script res://tests/night.gd --quit-after 60000
        run 'Settings passed' --headless --script res://tests/settings.gd --quit-after 60000
        run 'Crashes passed' --headless --script res://tests/crashes.gd --quit-after 60000
        run 'Rescue passed' --headless --script res://tests/rescue.gd --quit-after 60000
        run 'Joined passed' --headless --script res://tests/joined.gd --quit-after 60000
        run 'Roads passed' --headless --script res://tests/roads.gd --quit-after 60000
        run 'Fences passed' --headless --script res://tests/fences.gd --quit-after 60000
        run 'Water passed' --headless --script res://tests/water.gd
        run 'Boats passed' --headless --script res://tests/boats.gd --quit-after 60000
        run 'Cars passed' --headless --script res://tests/cars.gd
        run 'Alternating passed' --headless --script res://tests/alternating.gd --quit-after 60000
        run 'Passing passed' --headless --script res://tests/passing.gd
        run 'Stations passed' --headless --script res://tests/stations.gd
        run 'Stops passed' --headless --script res://tests/stops.gd --quit-after 60000
        run 'Wash passed' --headless --script res://tests/wash.gd --quit-after 60000
        run 'Chimes passed' --headless --script res://tests/chimes.gd --quit-after 60000
        run 'Cranes passed' --headless --script res://tests/cranes.gd --quit-after 60000
        run 'Loads passed' --headless --script res://tests/loads.gd
        run 'Riders passed' --headless --script res://tests/riders.gd
        run 'Stock passed' --headless --script res://tests/stock.gd --quit-after 60000
        run 'Cabooses passed' --headless --script res://tests/cabooses.gd --quit-after 60000
        run 'Table passed' --headless --script res://tests/table.gd --quit-after 60000
        ;;
    play) "$godot" --import --headless; exec "$godot" ;;
    sounds) run 'Sounds made' --headless --script res://sounds/make.gd ;;
    pictures)
        "$godot" --headless --import
        run 'Pictures saved' --script res://tests/pictures.gd -- "${2:?Name a folder}"
        run 'Table pictures saved' --script res://tests/table_pictures.gd -- "$2"
        run 'Wood pictures saved' --script res://tests/wood_pictures.gd -- "$2"
        run 'Moving pictures saved' --script res://tests/moving_pictures.gd -- "$2"
        run 'Turn pictures saved' --script res://tests/turn_pictures.gd -- "$2"
        run 'Speed pictures saved' --script res://tests/speed_pictures.gd -- "$2"
        run 'Road pictures saved' --script res://tests/road_pictures.gd -- "$2"
        run 'Water pictures saved' --script res://tests/water_pictures.gd -- "$2"
        run 'Fence pictures saved' --script res://tests/fence_pictures.gd -- "$2"
        run 'Scale pictures saved' --script res://tests/scale_pictures.gd -- "$2"
        run 'Scenery pictures saved' --script res://tests/scenery_pictures.gd -- "$2"
        run 'Stock pictures saved' --script res://tests/stock_pictures.gd -- "$2"
        run 'Visit pictures saved' --script res://tests/visit_pictures.gd -- "$2"
        run 'Farm pictures saved' --script res://tests/farm_pictures.gd -- "$2"
        run 'Bin pictures saved' --script res://tests/bin_pictures.gd -- "$2"
        run 'Drawer pictures saved' --script res://tests/drawer_pictures.gd -- "$2"
        run 'Job pictures saved' --script res://tests/job_pictures.gd -- "$2"
        run 'Rail pictures saved' --script res://tests/rail_pictures.gd -- "$2"
        run 'Rescue pictures saved' --script res://tests/rescue_pictures.gd -- "$2"
        run 'Castle pictures saved' --script res://tests/castle_pictures.gd -- "$2"
        run 'Engine pictures saved' --script res://tests/engine_pictures.gd -- "$2"
        ;;
    apk)
        apk="$PWD/build/wooden-trains-debug.apk"
        rm -f "$apk"
        "$godot" --headless --import
        "$godot" --headless --export-debug Android "$apk"
        bash ../scripts/signer.sh apk "$apk" || { mv "$apk" "$apk.wrong-key"; exit 1; }
        shasum -a 256 "$apk"
        ;;
    *) echo "Usage: build.sh test | play | sounds | pictures <folder> | apk" >&2; exit 2 ;;
esac
