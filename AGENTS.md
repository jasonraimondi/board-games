# Games for Board

## Before you write code for Board

- **Read the SDK's agent guide in full before code that uses Board input, pause, saves, start-up or packaging.** Searching the SDK source instead has missed rules that it states.
  - Godot: `<game>/addons/board_sdk/AGENTS.md`. Before `prepare.sh` has unpacked it: `unzip -p sdk/board-godot-sdk-*.zip '*/addon/addons/board_sdk/AGENTS.md'`.
  - Web: `<game>/node_modules/@board.fun/web-sdk/AGENTS.md`, after `npm ci`.
- **Build new games in Godot.** Use the Web SDK only for a clear reason, such as a quick experiment, and name that reason to the user first. Move an existing web game only when the user asks.
- **Choose the language by where the game is played.**
  - A game with phones must be a Godot game: a Web SDK app cannot host them, because it can only make outbound HTTPS and WSS connections. Read `hex-isle/docs/phone-join.md` before you design one.
  - In a Godot game, GDScript draws the table and takes its touches. A game played only on Board is GDScript alone.
  - Add Kotlin only for phones or complex hidden rules, and then keep server and rules together there. Godot has no built-in web server; Android's libraries do that job. Each phone gets only what its player may see, and the Board screen never receives a hidden hand. The compiler and fast JVM tests suit a big rulebook and thousands of test matches without Board or Godot. The cost is a second language, a slower build and glue code.
  - Web SDK games are TypeScript.
- **Give Board's settings button a menu.** Every game sets a pause context at start and handles Quit; without a context a tap on the button does nothing. In Godot, wait until `Board.session.are_services_ready()` is true: a context set earlier, as the guide's `_ready()` example does, is dropped without an error.
- **Keep x 1824–1904, y 16–96 clear on every 1920×1080 screen.** Board draws the settings button there, over the game, and it cannot be moved.
- **Give every Godot build an Exit that works even when start-up fails**, diagnostic builds too. `board-connect stop <id>` frees a stuck app.
- **Arcade Pieces:** `docs/arcade-pieces.md` says which `glyphId` is which Robot or Spaceship, its color, and what its angle means. Read it before a game reacts to a certain Piece, its color or its direction.
- **Web taps:** one finger tap on Board can arrive twice, from the SDK and as a WebView click. Act on one of them, as `reef-pairs/src/board.ts` does. Set `touch-action` on the root element, because a tap in a gap between buttons can zoom the page.
- **Web dragging:** contacts arrive about 60 times a second. Keep rule calculations and layout or style reads out of that handler, and measure four simultaneous drags at 6x CPU slowdown after any change to drawing or motion.

## What only Board can show

`isOnDevice` is false on the Mac, so browser play skips the code that Board runs. Test that code with simulated contacts: no Pieces, one Piece, and a finger only. `reef-pairs/tests/board.test.ts` has a bridge stub to copy. Godot tests replace the Android plugin with a stand-in.

In Godot 4.6 a Kotlin `Boolean` returned by a plugin reaches GDScript as an int, and `int == bool` is a script error: wrap it in `bool()` before a comparison, and make stand-ins return an int.

Report these as "not tested on Board" until someone has tried them there since your change: touch and Piece tracking, drag feel, the settings button, and the start of the Android plugin.

## Builds and installs

- End a playable change with a packed build (`.webapp.zip` or `.apk`) and its path. Commit its source, or say plainly that it is uncommitted.
- After a finished playable change, add one to three screenshots as `docs/screenshots/README.md` says. Pokémon screenshots stay out of git, because the repository is public and they show copyrighted cards: put them in `$AI_NOTEBOOK_PATH/_bulk/board-fun/pokemon-screenshots/`.
- **Every change reaches `main` through a pull request.** Push your branch and open the PR as a draft; neither needs approval. Put work that builds on an open PR on top of it with `gh stack`. The repository is public: read the whole diff for private data before each push.
- Install and merge only after the user approves it for that build. In the same question, ask whether Board is awake.
- Install with `scripts/board-install <file> <id>`. It checks an APK's signer, launches, and says running, running with script errors, asleep, crashed, not reachable or not sure. Look at the screenshot it names, also when it says running. A sleeping Board still reports `ready` and "Launched": ask the user to wake Board, then run `board-connect launch <id>` and take a new screenshot.
- **All Godot games share one signing key**, and Board accepts an update only with that key. It is in the main checkout, ignored by git: `texas-holdem/build/home/Library/Application Support/Godot/keystores/debug.keystore`. Never delete or clean `texas-holdem/build/` there. If the key is missing, stop and ask; a new key cannot replace it.

## What the user wants from every game

- From the first playable build, show in large form, readable from every side of the table: whose turn it is, the one next step, whom the table waits for, and at the end who won.
- In a game with phones, players can do every action for their own seat on the phone as well as on Board, and the first tap counts. Only private choices are on the phone alone.
- The games are for the user's family on home Wi-Fi. Plain HTTP on a private address is accepted; do not hold up play for encryption, key storage or store rules. See `texas-holdem/docs/adr/0001-serve-phones-from-board.md`.
- Check rules and their tests against the printed rulebook or card, not against a plan or memory. A `RULES.md` names its source at the top, or says that it is unchecked.
- A game's rules, research and decisions go in `<game>/` or `<game>/docs/`, linked from its README, not in the notebook. Plans, handoffs and reviews still go to the notebook.

## Worktrees and this Mac

- A new worktree lacks the files that git ignores. A web game needs its own `public/model.tflite` to pack: copy that game's from the main checkout, or `scrap-salvo`'s (Arcade v1.4.2) if it has none.
- A worktree has no signing key, or an old wrong one. `build.sh` then stops before an APK build and prints the copy command. A new Godot game's `build.sh` needs the same two `scripts/signer.sh` checks, and gives Godot a Java path only for an APK build: with one, Godot makes a new key without a warning.
- Rebase with `--no-update-refs`. The user's git config otherwise moves other local branches too.
- Other sessions commit in the main checkout. Just before you commit there, check the branch, and commit only your own files, by path.
- Run one full browser suite or simulation at a time, across all agents. A test that fails and then passes on a rerun is a finding: report it with its cause.
