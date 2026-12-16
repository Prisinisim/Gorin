# Gorin

Gorin (五輪, "the five rings") was first called Samurai Rank. The repository keeps its old name so the play link stays the same.

A single-player samurai idle RPG that runs in the browser. Create a samurai, climb 35 stages of auto-battle duels, defeat five warlords, and become Shogun. You have one life per run, but the Honour you earn carries over.

**Play it: https://prisinisim.github.io/Samurai-Rank/**

![A duel in Gorin](docs/screenshot.png)

## How it plays

- **Pick your fights.** Most stages offer a choice of Easy, Fair or Hard rival, each with different rewards, strengths and weaknesses. Every seventh stage is a warlord boss.
- **One life.** Lose a duel and the run ends. Closing the game mid-duel counts as fleeing, which is also a defeat.
- **Kago from the gods.** Every level-up offers a choice of kago (加護, blessings) from seven gods. Gods you already follow show up more often, and holding the right pair lets one of eight legendary kago appear in your choices.
- **Legendary start.** Begin a run with up to three legendary kago already in hand. Each one makes every foe 20% stronger.
- **Chests and gear.** Five chest tiers drop weapons, armour, helmets and charms in six rarities, from Common to Mythic. Chests open like a slot machine, and you can buy 5, 10 or 25 at once to see the best five pulls. Bosses drop a free chest. Tap any underlined word on an item to see what it does.
- **The forge.** Forge an item to strengthen it for good, or reforge it to reroll its stats and abilities and keep the version you prefer.
- **The dojo.** Train for gold by tapping, then hire students who earn it for you, including while you are away (up to two hours).
- **On the road.** Ambushes and road events turn up between duels: a wandering monk, a hidden hot spring, a dice game, a travelling merchant and more.
- **Scouts and bribes.** Pay scouts to find three different rivals. When ambushed, bribe one of the ambushers so their leader starts with 30% less health, or pay them all to let you pass.
- **Retainers.** Hire up to two followers per run and train them with gold: a body double, warrior monk, squire, spearman, servant or shinobi, each helping in a different way.
- **Honour and ascension.** Every run earns Honour to spend on permanent upgrades in the Hall of Legacy, and temple offerings turn gold into Honour mid-run. Beating the game unlocks ascension levels, each adding a new handicap, up to seven.
- **Curses.** After your first clear, add curses in the Hall, Hades style: tougher rivals, less gold, no rest, quieter gods. Every point of heat adds 10% Honour.
- **The endless climb.** Beat the last warlord and keep climbing past stage 35 for more Honour and an endless record.
- **Daily shrine.** One climb a day with the same rivals and kago for everyone, scored by stages cleared and level. Shared boards for today and all time, plus your own top 5 (setup in ONLINE.md).
- **Collections.** A kago scroll, an armoury, the rivals you have beaten and 19 achievements, five of which open new legendary kago.
- **Three save slots.** Keep up to three samurai, and move a save to another device with a backup code.

## Classes

| Class | Strengths |
| --- | --- |
| Ronin | Attack and critical hits |
| Bushi | Health and defence |
| Merchant | Gold and dojo income |

## Running it locally

There is nothing to install or build, but the game needs to be served rather than opened from disk:

```
python3 -m http.server 8000
```

Then open http://localhost:8000 (the Godot build) or http://localhost:8000/web.html (the JavaScript version).

Progress is saved in the browser's local storage, so it stays on the device and browser you played on.

## Files

- `index.html` sends visitors to the main game, the Godot browser build in `godot/`.
- `godot-src/` is the Godot project the build is exported from.
- `web.html` is the JavaScript version of the game. It loads the styles from `css/` and the scripts from `js/`.
- `js/` holds the game code, split by system. `CLAUDE.md` has the full map.
- `assets/` holds the pictures.
- `classic.html` is the earlier version of the game, kept for reference.
- `godot/` is the exported Godot browser build (the main game), served at https://prisinisim.github.io/Samurai-Rank/godot/.

## Credits

Gorin is a game by Prisinisim.

- Helper: TheSmallNut.
- Samurai character art: "Samurai Character" by [ByteBox](https://bytebox.itch.io/samurai-character).
- Rival and yokai art: "Free Samurai Pixel Art Sprite Sheets" and "Free Yokai Pixel Art Character Sprites" by [CraftPix.net](https://craftpix.net/).
- Music and sound effects: original, made for Gorin.
- Fonts: Shippori Mincho and Noto Serif, under the SIL Open Font License 1.1.
- Made with [Godot Engine](https://godotengine.org) (MIT licence).

The in-game menu has the full credits and the engine licence.

## Copyright

© 2026 Prisinisim. All rights reserved.

Gorin, including its code, design, story, writing, music and sound, is the work of Prisinisim. The third-party art, fonts and engine listed above belong to their makers and are used under their own licences. See [LICENSE.md](LICENSE.md).
