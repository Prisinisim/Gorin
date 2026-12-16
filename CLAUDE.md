# Samurai Rank

A single-player samurai idle RPG for the browser. Plain HTML, CSS and JavaScript: no framework, no build step, no dependencies.

Live at https://prisinisim.github.io/Samurai-Rank/. GitHub Pages serves the root of `main`, so pushing to `main` deploys.

**Which page is which (since Dec 15):** the main game is now the Godot build. The root `index.html` is only a tiny redirect to `godot/`; don't put game code in it. The JavaScript game described in this file lives in `web.html` (https://prisinisim.github.io/Samurai-Rank/web.html). Everything below that says `index.html` about the JavaScript game means `web.html` now: never rewrite it as a single file, and add new `<script src>` lines there. Godot work goes in `godot-src/`, and `godot/` is only refreshed by a new export.

## Running it

```
python3 -m http.server 8000
```

Then open http://localhost:8000/web.html for the JavaScript game (the root page redirects to the Godot build). Opening `web.html` straight from disk half-works: the samurai lose their custom colours and gear, because the browser will not let a page read pixels from image files loaded off disk.

There are no tests. After a change, load the page, start a run, win a duel, open a chest and click through all five tabs, and check the browser console for errors.

## How the code is put together

The scripts are plain `<script src>` tags listed in `web.html`. They all share one global scope and run top to bottom in that order. This is deliberate: the game keeps its state in a few global variables that are reassigned from many places.

What that means when editing:

- A new file does nothing until it is added to the list in `web.html`.
- Code that runs while a file loads (anything not inside a function) can only use things from files listed above it.
- Functions call each other freely across files once the page has loaded, in any direction.
- Two files must not declare the same top-level `const` or `let` name. The page will fail to load.

Files, in load order:

| File | What is in it |
| --- | --- |
| `js/art.js` | Paths to the pictures in `assets/` and per-frame sprite metadata. Generated data. |
| `js/render/pack.js` | Reads the samurai sprite sheets out of `assets/samurai.pak` at startup (`unpackArt`). |
| `js/core/util.js` | Tiny helpers: DOM lookup, random, number formatting, base colour palettes. |
| `js/render/paint.js` | Painted samurai: recolours the sprite strips per look, draws gear, plays animations. |
| `js/render/sprites.js` | Pixel-art rivals: `sprite()`, their animation ticker, and `foeFig()` (pixel rival or painted samurai). |
| `js/render/fx.js` | Battle effects: slashes, damage numbers, flashes, screen shake. |
| `js/data/cosmetics.js` | Extra colours, unlockable cosmetics, preset looks. |
| `js/data/gear.js` | Names, classes, rarities, weapon and armour names, weapon abilities, chest tiers. |
| `js/data/boons.js` | Gods, boons and legendary boons. |
| `js/data/enemies.js` | Enemy weaknesses and strengths, boss names, and each boss's title, look and lines (`BOSSD`). |
| `js/data/fighters.js` | The CraftPix rivals (`FTR`: frames per animation, yokai names) and which ones appear on each stretch of the climb (`FBAND`). |
| `js/data/progression.js` | Ranks, dojo students, ascension handicaps, Hall of Legacy upgrades. |
| `js/state.js` | Save data (M = permanent, S = current run), load/save, and the economy formulas. |
| `js/systems/stats.js` | Player stats, base weapon/armour generation, item and trait text. |
| `js/systems/enemies.js` | Builds a rival or boss for a stage. |
| `js/ui/customize.js` | Appearance editor used at character creation and on the Hero tab. `shrine()` draws the live preview (samurai on `assets/shrine-stone.svg` under a beam of light, `.shrine` in `css/style.css`), which stays stuck to the top while the options scroll. |
| `js/systems/chests.js` | Chests: rolling loot, buying, and the opening animation. |
| `js/systems/boons.js` | Boon list on the Hero tab, boon offers and the level-up pick screen. |
| `js/ui/shell.js` | The main screen frame: gold display, chest tooltips, tab switching (the `ui` function). |
| `js/systems/events.js` | XP gain, road events, ambushes, and rolling what waits at each stage. |
| `js/systems/legendary-start.js` | Choosing legendary boons before a run. |
| `js/systems/gear.js` | Helmets and charms, gear abilities, item generation and item cards. |
| `js/systems/forge.js` | The Gear tab, forging and reforging. |
| `js/systems/road.js` | Scouts, bribes, the temple and the travelling merchant. |
| `js/systems/retainers.js` | Retainers: up to two hired followers per run, their effects, costs and the Shop card. |
| `js/ui/tabs.js` | The Quest, Dojo, Shop and Hero tabs (and the old Gear tab, tabG0). |
| `js/systems/dialogue.js` | Boss dialogue boxes on the battle stage (`talk`, `bossD`). |
| `js/systems/combat.js` | The duel loop and what happens when it ends. |
| `js/systems/run.js` | End of a run, the Hall of Legacy, and character creation. |
| `js/main.js` | Once-a-second income tick and startup. |

`css/style.css` holds all the styles. `classic.html` is the earlier, self-contained version of the game, kept for reference; nothing else uses it.

`godot/` is an exported Godot browser build of the game, served at `/godot/`. Those files are generated by Godot's export, so do not edit them by hand, and only commit them again when a new web build is wanted (`index.wasm` is 38 MB and every commit of it stays in the history). The Godot project source (Godot 4.5) is in `godot-src/`: change the game there, then export with the "Web" preset to `godot-src/build/web/` and copy the files into `godot/`. See `godot-src/GUIDE.md`. Before opening or exporting the Godot project, run `python3 tools/pack_art.py godot` to unpack the art into `godot-src/art/painted/` and `godot-src/art/fighters/` (both ignored by git; their `.import` files are committed). In the Godot source the pixel rivals are `scripts/sprite_view.gd` (data `FTR`, `FBAND`, `FHUE` in `data.gd`), boss lines are `BOSSD` in `data.gd`, and the big start button, credits and `talk()` dialogue are at the end of `main.gd`. The customise preview is `scripts/shrine_view.gd`, pinned to the top by `shrine()` and `_pin()` in `main.gd`. Facial hair (look key `fh`, men) and makeup (`mk`, women) are drawn by `face_front()` in `scripts/paint.gd`, using `art/face.json`: where the visible lower face sits in each painted frame. That file holds coordinates only (no art) and is made by `python3 tools/face_points.py` after `pack_art.py godot`; run it again if the painted art changes. The Japanese title font `fonts/ShipporiMincho-Bold.ttf` is a small subset, and the browser build has no system fonts to fall back on, so a kanji missing from it shows as a box with its code. After adding Japanese text, run `python3 tools/jp_font.py <unpacked @fontsource/shippori-mincho package>` to rebuild it with every kanji in godot-src. System font fallback is off in the font imports so local test runs show the same boxes the browser would. Every card heading uses `sect(card, title, kanji, description)` in `main.gd` (bold title on the left, a large red kanji seal on the right, as on the Retainers tab), so new cards should use it too and keep one look across the tabs. Plain cards also get `FX.Deco` (gold inner frame, pine or bamboo at a top corner, blossoms or maple leaves at the bottom corner on the same side, alternating left and right), and gear shows a round crest (`FX.Mon`) with its slot's kanji. Sound: `scripts/audio.gd` is the autoload `A` (`A.play(name)`, `A.music("calm"|"battle")`, on/off kept in `G.M` as `mus` and `sfx`). Every sound is made by `python3 tools/make_sounds.py` (needs numpy) into `godot-src/audio/`; the WAVs are ignored by git like the art, so run it before opening or exporting the Godot project. The music's `.import` files set a forward loop and QOA compression. The browser-tab icon is `godot-src/icon.png`; the root pages use copies in `assets/icon/` and `favicon.ico`. An ambush stage shows `ambush_popup()` once (flag `seen` on the rival) and its card uses `_amb_style()` and `amb_banner()` with `FX.Claw`. The element kago (poison Magatsuhi, water Suijin, fire Kagutsuchi, earth Oyamatsumi, wind Fujin) are in `PK`/`LEGD` in `data.gd`, with god lines in `GODL`; their combat effects are in `_hit()` (foe keys `pz` poison stacks, `bn` burn turns, `stun`; your keys `sh` water shield, `stone`, `pg`, `moon`, `gust`). On a phone a tap arrives as a touch and a copied click, so taps that must count once (the chest) ignore a second one within 700 ms.

## Things to know

- **State.** `M` is permanent progress (Honor, legacy upgrades, ascension). `S` is the current run and is `null` between runs. Both are saved together in local storage under the key `samurai-rank-v3` (`js/state.js`). Changing the shape of `S` or `M` can break existing players' saves, so new fields need a safe default when missing.
- **Short names.** The code uses terse names throughout (`pk` = boon rank, `lg` = legacy rank, `CL` = classes, `PK` = boons, `LEGD` = legendary boons, `CH` = chests, `EV` = road events). Follow the existing style in a file.
- **Leftovers from older versions.** `gen0`, `itHTML0` and `tabG0` are the earlier versions of `gen`, `itHTML` and `tabG`. `gen` still calls `gen0` for weapons and armour; `itHTML0` and `tabG0` are unused.
- **Character art is packed.** The player's samurai is ByteBox's "Samurai Character" pack and the rivals are CraftPix's free samurai and yokai packs. Both may be used in the game but not shared as files on their own, so none of it is in the repo as loose pictures. It all lives in `assets/samurai.pak` (lightly scrambled, not encrypted), and `js/render/pack.js` turns it back into in-memory pictures when the game starts (`ARTPAK`). The code still names the original paths (`assets/samurai/idle.webp`, `assets/fighters/kit/attack1.png`); the pack maps those paths to its contents. To edit the art: `python3 tools/pack_art.py unpack /tmp/art`, change the files, `python3 tools/pack_art.py pack /tmp/art`, then delete the folder. Never commit `assets/samurai/` or `assets/fighters/` (both are in `.gitignore`).
- **Pixel rivals.** Bosses stay painted samurai; every other rival gets a CraftPix fighter (`f.fid`, set in `mk()`), chosen by stretch of the climb from `FBAND`. Each strip in `assets/fighters/<id>/` is frames of 128 x 128 side by side; `FTR[id].a` gives how many frames each animation has. Old saves whose rivals have no `fid` still show painted samurai. The game credits ByteBox on the win and loss screens (`CREDITS` in `js/systems/run.js`); keep that.
- **Sprite sheets (layout).** `assets/samurai/<animation>.webp` is the artwork. `assets/samurai/<animation>-groups.webp` marks which body part each pixel belongs to, as a grey level (see `PG` in `js/render/paint.js`). The two must stay pixel-aligned, and the groups file should not be recompressed in a way that shifts its grey levels, or parts will take the wrong colour.
- **UI.** Screens are built as HTML strings and written into `#app`. Each tab function returns `[html, bind]`, where `bind` attaches the click handlers after the HTML is on the page.

- Rivals: every regular rival, people (ashigaru, archers, banner captains) and yokai (tengu, kitsune), uses its CraftPix sprite drawn through SpriteView's ink shader (softer colours, dark outline, linear filter), so no rival shares the player's figure; only the warlord bosses are painted SamuraiView figures. On cards (not the battle stage) SpriteView centres the body itself (`_body_x`), so a held-out sword or bow doesn't push it out of the narrow box.
- Legendary kago: legend_screen shows kago_popup (a dark glowing overlay named "kago_popup" with 3 random legendaries as shining panels); tapping one starts the run with it (LPMAX 1, LPS 0, no foe penalty). GOD_KJ holds each god's kanji. Level-up picks (perk_pick) use the same kago_popup over the road screen (ui() drawn with _no_perk set), with start=false so legendaries show a LEGENDARY line and plain kago show their rank step.
- Web cache: export_presets.cfg head_include adds ?v=<page date> to the index.pck fetch so phones load the newest build.
- Fights bank a win (G.win_fight) as soon as the foe falls, before the closing animation. A reload mid-fight (S["inf"] set) restarts the same duel: main._ready clears inf, shows the road and calls _restart_duel on the rival with that name (health as it was before the fight).
- Difficulty: D.HARD (2.24) multiplies every foe's health and attack in G.mk, easing in over stages 1-3 (half the extra at stage 1). Liam asked for about 5x harder on Dec 15.

- Hall of Honor: buying with Honor or picking an ascension calls `hall(msg, true)`, which keeps the scroll place (`_hold_scroll`) and the same start-button words (`_hall_goq`).
- Fight hits (hit, hurt, crit) are smooth sword slashes made by `slash()` in tools/make_sounds.py (filtered air sweep plus a soft cut), not metal clanks; he asked for "smooth and silky sword slashes".
- Dojo: five taps make one training (`DOJO_TAPS`, `_dojo_taps` in main.gd, button shows "3 / 5"); each finished training pays `G.tap_gold()` once and drops one cherry blossom from the top of the screen (`FX.dojo_rain`, a `DojoRain` node named dojo_rain on main). He asked for this on Dec 15.
- Web sound: export_presets.cfg head_include also wakes sound on the first tap (tracks every AudioContext and resumes it, plays a silent looping audio element and sets `navigator.audioSession.type = 'playback'` so iPhones play sound with the silent switch on). audioSession is set to playback once at load and never switched back (switching it to auto and back silenced the game on his iPhone). Leaving the tab or the browser suspends every AudioContext and pauses that element; coming back or any tap resumes them. Don't mute the Master bus on focus loss from audio.gd: that was also removed after sound went silent. He asked that sound stay in the browser.
- Kago pop-up: the glow is `FX.Glow` (drawn rings, no texture) and the overlay and panels show at once (panels only slide up), after he saw only a washed-out glow and no choices on desktop Chrome (Dec 16). A temporary red error strip in the web head_include helped find the real cause and was removed once he confirmed the fix.

- Kago pop-up layout: the text in each choice has a fixed minimum width, the offer is measured only after its size stops changing (up to 30 frames), and it re-fits at 1.2 s, 2.5 s and on window resize. Measuring on the first frame made the offer tiny and piled at the top on a desktop browser (he confirmed the fix, Dec 16).
- Chest reels: no pay line across the middle (he asked to remove the red line). Each reel is 108 px tall and the landed prize pops to 1.2x (0.12 s out, 0.12 s back, drawn over its neighbours); he said the tap timing and the oomph of each roll are right, keep them.
- Menu (Dec 16, his ask): the round red button in the header's top right (`FX.MenuIcon`) opens `menu()` at the end of `main.gd`: Sound (music and effects on/off and volume, `G.M` keys `mus`, `sfx`, `mvol`, `svol`), Visuals (`vfl` screen flashes, `vsh` screen shake, `vsp` sparks, read by `FX.on()` in `FX.flash`, `FX.quake`, `FX.burst` and the ambush wash), This run (End this run, two taps, not during a duel; it is no longer on the Hero tab), Credits and the Godot engine licence. While the menu is open the page behind does not scroll.
- Credits: the game is his. Credit him as "Prisinisim" (`GAME_BY` in `main.gd`, README). Never credit Claude or an AI anywhere in the game or the repo, and do not add AI co-author lines to commits.
- Fight hits now add the blade to the whoosh: a crisp bite, a fast rising steel hiss and a faint short shimmer at the cut (`slash()` in tools/make_sounds.py), after he said they sounded like wind. Keep the metal short; he disliked ringing bell-like clanks.
- Sound mood: he wants the game calm, earthy and zen, even where the chests are flashy. Pitched effects stay in the music's key (in scale on D, `IN_NOTES`) and use wood, bamboo, koto, water drops (`drop()`) and a singing bowl (`rin()`), not bright little bells; the kago pop-up and level-up (`level`) is one bowl and a slow koto chord, since he heard the old bell run as a slot machine. The music has its own seed in `main()`, so changing an effect never changes the music.
- Endgame and saves (Dec 16, his ask). Save slots: `G.slot` (0 to 2), each slot is its own file (`slot_path()`; slot 0 keeps the old `user://samurai-rank.json`, so old saves carry over), and settings (`SETTINGS` keys) live in `user://samurai-rank-meta.json` with the open slot, shared by all slots. `G.fresh` is true for a slot never played; the intro (`menu("intro")`) shows then. Backup codes: `G.export_code()` / `G.import_code()` ("SR1-" + base64 of gzipped JSON + "-" + raw size), on the menu's Backup code page; phones paste through `_phone_text`. New `M` keys get defaults in `G._after_load()`: `col` (`pk` kago found, `gear` best rarity per slot, `foe` rival kinds and `b0`..`b4` warlords defeated; filled by `sync_col()` on every save and in `win_fight`), `ach` (achievements, `D.ACH`, checked by `check_ach()` on load and at each run's end; each pays Honor once; `D.LOCK` keeps five legendary kago locked until their achievement, see `leg_ok()`), `tot` (counters), `cu` (curses chosen in the Hall, `D.CU`, copied into `S.cu` at run start once `ascMax` >= 1; each rank is one heat, +10% Honor per heat; `G.cu(k)` reads them in `mk`, `_new_riv`, `gold_mult`, `fcost`/`rcost`, `offers`, `stats` and the Rest button), `heatMax`, `deep` (endless record), `daily` (daily shrine scores by UTC date, last 30). Endless climb: after stage 35, `shogun_choice()` offers to keep climbing (`S.clear` = 1; the victory still counts at the end); warlords come round again with "Risen again" titles. Daily shrine: `S.daily` is the date; `_seed_daily()` seeds `new_riv` and `offers` from the date and stage so every player meets the same rivals and kago, at ascension 0 with no curses, one climb per day per slot. Scores are kept on the device (`M.daily`, "Your top 5") and posted to the shared boards (today and all time) in a free Supabase project: `scripts/online.gd` (class `Online`, URL and publishable key at the top; empty means not connected) talks to its `daily_scores` table over plain HTTP. `end_run` leaves the day's row in `M.dpost`; `_daily_post()` sends it when the run ends or the shrine opens, and clears it on success (a duplicate day counts as sent). Setup steps and the table's SQL and rules are in ONLINE.md. Never put the secret or service_role key in the repo. How to play is `D.HOWTO`, paged in `menu("howto", page)`. Collections is `collections_screen()`. The selftest covers all of this in `endgame()`.
