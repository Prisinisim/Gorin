# Gorin

Gorin (五輪, "the five rings") was first called Samurai Rank. The old Samurai-Rank play link no longer works; use the one below.

A calm, single-player samurai roguelite RPG that runs in the browser, on a phone or a computer. Create a samurai, climb 35 stages of auto-battle duels, defeat five warlords and become Shogun. You have one life per run, but the Honour you earn carries over, and each clear teaches you one of the five elements.

**Play it: https://prisinisim.github.io/Gorin/**

![A duel in Gorin](docs/screenshot.png)

## How it plays

- **Pick your fights.** Each stage offers three rivals, Easy, Fair or Hard, each with its own reward, strengths and weaknesses. Harder rivals pay more gold and XP. A warlord blocks the road every seventh stage, and the last warlord, the Shogun, pays the most.
- **One life.** The heart at the top is your one life for the run, and the green bar under it is your health. Duels play out on their own. Lose one and the run ends, and closing the game mid-duel restarts that same duel. You can rest once between duels to heal.
- **Auto fight.** Choose easy, fair or hard rivals and the climb fights them for you each stage. It rests when you're hurt and stops at road events or when your health runs low. Healing costs more as you level and as your dojo earns more.
- **A legendary start.** Each run begins with the gods offering three legendary kago, and you take one.
- **Kago from the gods.** Every level-up offers kago (加護, blessings) from eleven gods: Hachiman, Raijin, Fujin, Susanoo, Amaterasu, Tsukuyomi, Inari, and the element gods Magatsuhi (poison), Suijin (water), Kagutsuchi (fire) and Oyamatsumi (earth). There are 54 kago, and each card shows how many kago you already carry from its gods. Holding the right pair of kago lets one of 27 legendary kago appear in your choices, and they turn up often. Kago grow kindred: each is 15% stronger for every other kago you carry from its god, and 10% stronger for each legendary that includes its god, and your gods offer you more often, so one or two god builds beat one of each.
- **Chests and gear.** Five chest tiers drop weapons, armour, helmets and charms in six rarities, from Common to Mythic. Chests grow pricier as you climb and as your dojo earns more, so they stay hard to afford. They open like a slot machine, and you can buy 5, 10 or 25 at once to see the best five pulls. Warlords drop a free chest. Tap any underlined word on an item to see what it does.
- **The forge.** Forge an item to strengthen it for good, or reforge it to reroll its stats and abilities and keep the version you prefer.
- **The dojo.** Tap five times to finish a training and earn gold, then hire and level ten kinds of students who earn it for you, also while you are away (up to two hours). Each level costs 7% more than the last and a student's income jumps at set levels, so a cheaper student is often worth levelling over the newest one. Your students and focus stay after a fall and start over when you move up an ascension.
- **On the road.** Ambushes and road events turn up between duels: a wandering monk, a hidden hot spring, a dice game, an old battlefield, a swordsmith who re-tempers your blade to your level, the white fox, a tea house, a travelling merchant and more. Buttons that cost gold unlock as soon as you have enough.
- **Scouts and bribes.** Pay scouts to find three different rivals. When ambushed, bribe one of the ambushers so their leader starts with 30% less health, or pay them all to let you pass.
- **Retainers.** Hire up to two of six followers per run and train them with gold: a body double, warrior monk, squire, spearman, servant or shinobi, each helping in a different way.
- **Honour and ascension.** Every run earns Honour to spend on lasting upgrades in the Hall of Legacy, and temple offerings turn gold into Honour mid-run. Clearing the climb opens seven ascension levels, each adding a new handicap.
- **The five elements.** Each clear at your next ascension teaches one element, Earth, Water, Fire, Wind and finally Sky, with a lasting bonus and a lesson from an old monk on fear and the road.
- **Curses, the endgame.** Clear the climb at every ascension, up to Ascension 7, and curses open in the Hall: tougher rivals, less gold, no rest, quieter gods, bitter medicine and more, up to 33 heat. Each curse's heat comes from thousands of simulated climbs, so the curses that make the climb hardest are worth the most. Every point of heat adds 5% Honour.
- **The endless climb.** Beat the Shogun and keep climbing past stage 35 for more Honour and an endless record.
- **Daily shrine.** One climb a day with the same rivals and kago for everyone, scored by stages cleared and level. Shared boards for today and all time, plus your own top 5 (setup in ONLINE.md).
- **Collections.** A kago scroll, an armoury, the rivals you have beaten and 19 achievements, five of which open new legendary kago.
- **Three save slots.** Keep up to three samurai, and move a save to another device with a backup code.
- **Calm by design.** Original music and sound in a zen, earthy style: koto, bamboo, water drops and a singing bowl. The menu has sound and visual settings, How to play and the credits.

## Classes

| Class | Strengths |
| --- | --- |
| Ronin | +20% attack, +1 attack per level, +5% critical chance |
| Bushi | +30% health, +20% defence, +8% attack, +4 health per level |
| Merchant | +50% gold (+2% per level), +25% dojo income, and a little more health, attack and defence |

## Running it locally

There is nothing to install or build, but the game needs to be served rather than opened from disk:

```
python3 -m http.server 8000
```

Then open http://localhost:8000 (the Godot build, the main game) or http://localhost:8000/web.html (the older JavaScript version, which no longer gets new features).

Progress is saved in the browser's local storage, so it stays on the device and browser you played on.

## Files

- `index.html` sends visitors to the main game, the Godot browser build in `godot/`.
- `godot-src/` is the Godot project the build is exported from.
- `web.html` is the older JavaScript version of the game, kept as it was before the move to Godot. It loads the styles from `css/` and the scripts from `js/`.
- `js/` holds the JavaScript version's code, split by system. `CLAUDE.md` has the full map.
- `assets/` holds the pictures, with the character art packed in `assets/samurai.pak`.
- `tools/` holds the scripts that pack the art and make the logo, music and sound.
- `classic.html` is the earlier version of the game, kept for reference.
- `godot/` is the exported Godot browser build (the main game), served at https://prisinisim.github.io/Gorin/godot/.

## Credits

Gorin is a game by Prisinisim.

- Helper: TheSmallNut.
- Samurai character art: "Samurai Character" by [ByteBox](https://bytebox.itch.io/samurai-character).
- Rival and yokai art: "Free Samurai Pixel Art Sprite Sheets" and "Free Yokai Pixel Art Character Sprites" by [CraftPix.net](https://craftpix.net/).
- Music and sound effects: original, made for Gorin.
- Fonts: Cinzel, Shippori Mincho and Noto Serif, under the SIL Open Font License 1.1.
- Made with [Godot Engine](https://godotengine.org) (MIT licence).

The in-game menu has the full credits and the engine licence.

## Copyright

© 2026 Prisinisim. All rights reserved.

Gorin, including its code, design, story, writing, music and sound, is the work of Prisinisim. The third-party art, fonts and engine listed above belong to their makers and are used under their own licences. See [LICENSE.md](LICENSE.md).
