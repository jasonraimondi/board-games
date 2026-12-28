#!/bin/bash
set -eu
cd "$(dirname "$0")"
sdk=board-godot-sdk-v1.0.0-beta.1
templates="$HOME/Library/Application Support/Godot/export_templates/4.6.3.stable"
main="$(cd "$(git rev-parse --git-common-dir)/.." && pwd)"
mkdir -p assets/models build android card-images/assets/cards
touch build/.gdignore card-images/.gdignore
if [ ! -d addons/board_sdk ]; then
    unzip -q "../sdk/$sdk.zip" "$sdk/addon/addons/board_sdk/*" -d build
    mkdir -p addons
    mv "build/$sdk/addon/addons/board_sdk" addons/
fi
if [ ! -f assets/models/arcade_v1.4.2.tflite ]; then
    cp "$main/scrap-salvo/public/model.tflite" assets/models/arcade_v1.4.2.tflite
fi
echo '513ee18dada151991770884cab3ac5b31c9b84c489b484a7b3fec174d3e34cad  assets/models/arcade_v1.4.2.tflite' | shasum -a 256 -c -
if [ ! -d android/build ]; then
    unzip -q "$templates/android_source.zip" -d android/build
    touch android/build/.gdignore
    echo '4.6.3.stable' > android/.build_version
    cd android/build
    chmod +x gradlew
    echo 'distributionSha256Sum=f397b287023acdba1e9f6fc5ea72d22dd63669d59ed4a289a29b1a76eee151c6' >> gradle/wrapper/gradle-wrapper.properties
    echo 'android.builder.sdkDownload=false' >> gradle.properties
    echo "apply from: '../../native/table.gradle'" >> build.gradle
    perl -pi -e 's/29\.0\.14206865/28.1.13356709/' config.gradle
    perl -pi -e "s/^(\s*id 'org\.jetbrains\.kotlin\.)android('.*)\$/\$&\n\$1plugin.serialization\$2/" settings.gradle build.gradle
    perl -pi -e 's|</application>|<meta-data android:name="org.godotengine.plugin.v2.PokemonTable" android:value="fun.boardtable.pokemon.TablePlugin"/>\n    </application>|' src/main/AndroidManifest.xml
fi
