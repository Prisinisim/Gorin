# Gorin in Godot

This is the Godot 4.5 project for Gorin (first called Samurai Rank), the main game. It has:

- the painted ByteBox samurai, recoloured for your look, with your headgear, mask, hair, facial hair or makeup, crests, mantle, back swords, halo and aura drawn on
- CraftPix pixel rivals that change with each stretch of the climb (ashigaru and archers, banner captains, crow and mountain tengu, then kitsune), with their own attack, hurt and death animations
- five warlords with their own looks, titles and lines of dialogue before, during and after the duel
- one life per run (the heart at the top) and a green health bar
- a legendary kago chosen from three at the start of each run, and kago from eleven gods at every level-up
- one-tap chests with the slot-machine reveal, gear in four slots, the forge and reforging
- surprise ambushes, road events, scouts, bribes, the temple, the travelling merchant and six retainers
- the dojo, which keeps earning while you're away (up to 2 hours) and keeps your students after a fall
- the Hall of Legacy, seven ascensions, curses, the five elements story and the endless climb
- the daily shrine with shared boards, collections and achievements, three save slots and backup codes
- original calm music and sound, and a menu with sound and visual settings, How to play and the credits

## 1. Install Godot

1. Go to https://godotengine.org/download and download **Godot 4.5** (the standard version, not .NET).
2. Unzip it. There is no installer: the Godot program is ready to run.

Any 4.5.x version works. A newer 4.x version will also open the project; it may offer to upgrade it, which is fine.

## 2. Open and play

1. Clone the repo, or unzip a copy of the project, somewhere you'll keep it. Run the two commands in step 4 first.
2. Start Godot. In the Project Manager, choose **Import**, pick the `project.godot` file in the unzipped folder, then **Import & Edit**.
3. The first open takes a minute while Godot imports the art.
4. Press **F5** (or the play button at the top right) to play.

The window is phone-shaped. You can resize it; wider windows show pagodas at the sides, like the browser version.

## 3. Publish it to the web

### Export

1. In Godot, open **Project > Export**.
2. The **Web** preset is already set up. If Godot says export templates are missing, click **Manage Export Templates**, then **Download and Install**.
3. Click **Export Project**, keep the file name `index.html`, and save into an empty folder, for example `build/web`. Untick **Export With Debug**.

The preset uses the "no threads" web build, so it works on GitHub Pages and itch.io without special server settings.

### Try it on your computer first

Browsers won't run a Godot game opened straight from a file. In Godot, click the small **Remote Debug / Run in Browser** button (the icon of a screen with an HTML5 badge, top right) to try the web build locally.

### Put it on GitHub Pages

In your Gorin repo the Godot build is the main game: the root `index.html` just forwards visitors to the `godot/` folder. The JavaScript version is kept at `web.html` and the old game at `classic.html`. To publish a new Godot build:

1. In your repo on GitHub, choose **Add file > Upload files**.
2. Drag in a folder named `godot` that holds everything from your export folder (`index.html`, `index.js`, `index.pck`, `index.wasm` and the icons).
3. Commit. After a minute or two it plays at `https://<your-username>.github.io/<repo name>/godot/`.

Replace the files already in `godot/` with the new export's files, and the main link plays the new build.

### Or put it on itch.io

1. Zip the contents of your export folder (the files, not the folder around them).
2. On itch.io create a new project, set **Kind of project** to **HTML**, upload the zip and tick **This file will be played in the browser**.
3. Set the viewport to 540 × 960, or tick **Mobile friendly**.

## 4. Keep the art in the game, not in a public repo

The ByteBox and CraftPix frames are not stored in this repo as loose files. Before you open the project the first time, run this from the repo root to unpack them into `art/painted/` and `art/fighters/`:

```
python3 tools/pack_art.py godot
python3 tools/make_sounds.py
```

The first unpacks the art. The second makes the music and sound effects into `audio/` (it needs numpy). Those files are ignored by git, so they stay on your computer.

`art/face.json` (where the face sits in each painted frame, for beards and makeup) is committed. If the painted art ever changes, run `python3 tools/face_points.py` after unpacking to rebuild it.


The ByteBox and CraftPix art may be used in your game, but not shared on its own. An exported game is fine to publish. Don't upload this whole project folder (with `art/`) to a public repo; keep the project on your computer or in a private repo, and publish only the export.

## What's where

| Folder | What it holds |
| --- | --- |
| `scripts/data.gd` | All the game data: classes, kago, legendary kago, chests, dojo students, events, curses, achievements, the five elements, names, colours |
| `scripts/game.gd` | The game rules: stats, foes, rewards, chests, events, saving |
| `scripts/main.gd` | Every screen, the fights and the chest opening |
| `scripts/paint.gd`, `shaders/recolor.gdshader` | Recolouring the painted samurai and drawing the gear |
| `scripts/samurai_view.gd` | One animated samurai on screen |
| `scripts/fx.gd`, `scripts/ui_theme.gd` | Slashes, sparks, health bars, the header lantern, colours and fonts |
| `art/` | The ByteBox frames, the battle scene and the chest rays |
| `tests/selftest.gd` | A test that clicks through every screen and saves screenshots |

Easy things to tweak: `D.HARD` in `scripts/data.gd` (how much tougher every foe is, now 2.24), and `LPMAX` and `LPS` in `scripts/game.gd` (how many legendary kago a run starts with, now 1, and how much stronger foes get per legendary, now 0).

Gold sinks, also in `scripts/game.gd`: `fcost` and `fmax` (forge price and how far each rarity can be forged), `rcost` (reforge price), `scost`, `bcost` and `pcost` (scouts, bribes and paying off an ambush), `tcost_t` and `t_hon` (temple offering price and Honour), `mi_p` (travelling merchant price). New helmet and charm names are `KN` and `ON` in `scripts/data.gd`.

The first save slot lives in Godot's user folder (`user://samurai-rank.json`), the other two slots and the settings in files beside it. They are separate from the JavaScript version's save.

## Running the screen test

From a terminal in the project folder:

```
godot --path . -- --selftest
```

It plays through the screens, fights, a chest and the end screens, and saves screenshots to `/tmp/shots/` (change `out` at the top of `tests/selftest.gd` on Windows). It starts with a fresh test save, so back up `samurai-rank.json` first if you have a run going.

## Retainers
Six followers can be hired in the Shop, two at a time per run: Kagemusha (body double), Sōhei (warrior monk), Wakatō (squire), Yari ashigaru (spearman), Chūgen (servant) and Shinobi (spy). Their names live in `D.RT` in data.gd. Their strength per level is in `G.rt_v()` and their prices in `G.rt_hire()` and `G.rt_train()` in game.gd. The fight effects are in `fight()` and `_hit()` in main.gd.
