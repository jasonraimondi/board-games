#!/bin/bash
set -eu
cd "$(dirname "$0")"
originals="$PWD/build/card-originals"
cards="$PWD/card-images/assets/cards"
mkdir -p "$originals" "$cards"
touch build/.gdignore card-images/.gdignore
numbers=$(jq -r '[.[] | select(.name | IN("Overgrowth", "Zap!", "Brushfire", "Blackout", "Haymaker", "Rain Dance", "Better Machamp", "Dazed and Confused", "Damage Swap", "Buzzapdos")).cards[].number] | unique[]' decks.json)
for number in $numbers; do
    file="$originals/$number.png"
    if [ ! -f "$file" ]; then
        curl --fail --silent --show-error --proto '=https' --max-filesize 5000000 \
            --output "$file.part" "https://images.pokemontcg.io/base1/${number}_hires.png"
        mv "$file.part" "$file"
    fi
done
(cd "$originals" && shasum -a 256 --quiet -c ../../card-images.sha256)
for number in $numbers; do
    sips -s format jpeg -s formatOptions 80 "$originals/$number.png" --out "$cards/$number.jpg" > /dev/null
done
echo "$(echo "$numbers" | wc -w | tr -d ' ') card images in $cards"
