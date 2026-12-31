# City Driver

The Board part of a driving game from 1997, for one player. It puts an open-source engine, in its Android port, on Board: a pause menu with Quit behind Board's settings button, an Exit button, touch controls sized for the table, and nothing under the settings button.

**This folder is not a whole game.** You supply two things yourself:

- a checkout of the engine's Android port, version 0.7.1. It is other people's work under GPL-3.0.
- the game file from your own copy of the game. It is copyrighted: never share, commit or upload it, or an APK that contains it.

There is no picture of it here, because its screen shows that commercial game, which belongs to somebody else.

Deliberately not here: the engine's source, the game file or anything from it, a built APK, screenshots, and the names and addresses that you put in the local configuration.

## Build on this Mac

Needs Temurin 17, Python 3 and the Android SDK and NDK versions in `build.sh`. The Board library comes from `../sdk/`.

```sh
mkdir -p local && cp config.example.sh local/config.sh   # then fill it in; git ignores local/
bash build.sh                  # build/city-driver-with-game.apk, or city-driver.apk when GAME is empty
bash build.sh --without-game   # build/city-driver.apk
```

Without a game file inside, import yours from the app's first screen. That needs a file picker on the device. If `TEXTS` is empty, the engine's own names and wording stay on its screens.

It installs as `fun.boardtable.citydriver`, with the signing key that the Godot games share. `build.sh` refuses any other key and prints the command that copies the right one.

## How it fits together

The engine checkout is never changed. `build.sh` copies its Android files, and `edit-engine.py` connects the copy to `java/`:

| File | Contents |
|---|---|
| `java/BoardApp.java` | Attaches the Board menu to each screen, and holds the sizes and helpers that the edits call |
| `java/BoardMenu.java` | Board's settings button and its pause menu |
| `java/BundledGame.java` | Unpacks a game file that was built into the APK |
| `edit-engine.py` | The edits. Each names a short anchor, and a different engine version stops the build |

Not tested on Board: touch, the settings button and its menu.
