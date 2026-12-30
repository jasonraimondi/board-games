# Wooden Trains

A wooden train set for the whole family, on Board. Draw track with a finger, take a train from a box at either side, put it on the track and tap it: it drives. There are no turns, no goals and no winner, and everybody builds at once. The table is still there after a restart. In progress.

It is a Godot game in GDScript alone, for fingers only.

## Sound

| What happens | Sound |
|---|---|
| A piece of track is laid, or the game adds pieces to join two ends | a soft wooden click |
| A piece or a train is put down or put away | a knock |
| A tap starts a train | a short wooden whistle |
| A train hits the end of the track | a bump |
| Trains drive | one quiet rolling for the whole table, fuller with more trains, silent when all stand |

Many pieces laid at once are one click, and clicks that follow each other fast are softer. The numbers for that are in `feel.gd`.

**On or off:** touch Board's settings button at the top right, then "Turn sound off" or "Turn sound on". Board remembers it in `user://settings.cfg`, apart from the table.

**Under Board's menu** the sound rests. Board tells a game when the menu closes, but not when it opens. So the sound stops when a finger touches the settings button, and comes back when the menu closes or at the next touch on the table. The speed test is silent too.

`sound.gd` watches the table and decides what is heard; nothing else in the game calls for a sound. The files in `sounds/` are made by `sounds/make.gd`. To change one, change its numbers there and run `bash build.sh sounds`.

## Build on this Mac

Use Godot 4.6.3 with its Android export templates, Temurin 17, and the Android SDK paths in `build.sh`.

```sh
bash build.sh test               # all tests
bash build.sh play               # a window; the mouse is a finger
bash build.sh sounds             # makes the files in sounds/ again
bash build.sh pictures <folder>  # saves pictures of the game
bash build.sh apk                # build/wooden-trains-debug.apk, and checks its signer
```

`prepare.sh` runs first every time. It takes the Board SDK from `../sdk/`, the Android template from the installed export templates, and the Arcade model from `scrap-salvo/public/model.tflite` in the main checkout. The SDK reads no touches without a model, although this game uses only fingers.

**Signing key.** `build.sh apk` works only with the one key that all Godot games share. If it is missing here, the script stops and prints the command that copies it.

The typeface is Roboto, under the license in `font/OFL.txt`.
