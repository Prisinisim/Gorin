extends Node
## All fixed game data: classes, items, chests, boons, bosses, events.
## Same numbers as the browser version of the game (first called Samurai Rank).

const NS := 35        # stages in a run
const BE := 7         # a boss every 7 stages
const LATE := 0.008   # late-game enemy scaling
const HARD := 2.37    # foes x this in health and attack (about 5x the damage you take per fight)

var ARM := ["#a3262a", "#2e4a8a", "#2f6b4f", "#4a4a52", "#7a4fa0", "#c27a2c", "#1b6f8a", "#d4af37", "#e8e4d8", "#4d5d73", "#2a2a30"]
var ACC := ["#d9b24c", "#e8e4d8", "#1c1c24", "#c0462e", "#5fb3b3", "#b87333", "#8f1d2c", "#2d6a4f", "#f4d35e"]
var SKIN := ["#f1d2b3", "#d9a679", "#8d5a3b"]

## Earned luxuries: unlocked by reaching a level (lv) or an ascension (asc).
var UL := [
	{"k": "mt", "v": 1, "n": "Mantle", "lv": 5},
	{"k": "cr", "v": 1, "n": "Gold crescent crest", "lv": 8},
	{"k": "bs", "v": 1, "n": "Twin back swords", "lv": 11},
	{"k": "fn", "v": 1, "n": "Gilded finish", "lv": 14},
	{"k": "cr", "v": 2, "n": "Dragon crest", "lv": 16},
	{"k": "sun", "v": 1, "n": "Red sun halo", "asc": 1},
	{"k": "au", "v": 1, "n": "Spirit aura", "asc": 3},
	{"k": "fn", "v": 2, "n": "Obsidian finish", "asc": 5},
]

var PRE := [
	{"n": "Indigo Ashigaru", "a": "#4d5d73", "c": "#1c1c24", "h": 0, "m": 0, "x": 0, "o": 2},
	{"n": "Crimson Shogun", "a": "#a3262a", "c": "#d9b24c", "h": 2, "m": 1, "x": 0, "o": 2},
	{"n": "Rain Ronin", "a": "#2a2a30", "c": "#c0462e", "h": 3, "m": 0, "x": 1, "o": 1},
]

var GN := ["Kenji", "Haru", "Raiden", "Goro", "Tomoe", "Ayame", "Shiro", "Masa"]
var FN := ["Takeda", "Oda", "Mori", "Sanada", "Date", "Hattori", "Kuroda", "Ishida"]

var CL := {
	"ronin": {"n": "Ronin", "d": "+20% attack, +1 attack per level, +5% critical chance", "atk": 1.2, "hp": 1.0, "def": 1.0, "gold": 1.0, "crit": 0.05, "pa": 1, "ph": 0},
	"bushi": {"n": "Bushi", "d": "+30% health, +20% defence, +8% attack, +4 health per level", "atk": 1.08, "hp": 1.3, "def": 1.2, "gold": 1.0, "crit": 0.0, "pa": 0, "ph": 4},
	"merchant": {"n": "Merchant", "d": "+50% gold (+2% per level), +25% dojo income, +15% health, +12% attack, +10% defence", "atk": 1.12, "hp": 1.15, "def": 1.1, "gold": 1.5, "crit": 0.0, "pa": 0, "ph": 0, "idle": 1.25, "gpl": 0.02},
}

var RN := ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic"]
var RC := ["#8d97a6", "#3fae68", "#3b8fe0", "#a24bd6", "#e8891c", "#e0405f"]
var RMU := [0.5, 0.8, 1.2, 1.8, 2.7, 4.0]
var SELLB := [6, 15, 40, 110, 300, 800]

var WN := [
	["Bamboo Sword", "Rusty Katana", "Iron Tanto", "Hunter’s Blade", "Dull Wakizashi"],
	["Steel Katana", "Fine Wakizashi", "Ashigaru Blade", "Temple Sword", "Hunter’s Odachi"],
	["Folded-Steel Katana", "Mountain Cleaver", "Crane Blade", "Storm Tachi", "Heron Odachi"],
	["Thunder Katana", "Oni Slayer", "Frostfang Blade", "Shadow Wakizashi", "Heron Tachi"],
	["Kusanagi", "Dragon-Tooth Katana", "Phoenix Blade", "Muramasa’s Echo", "Moonlit Tachi"],
	["Masamune", "Amaterasu’s Edge", "Void Katana", "Celestial Tachi", "Kitsune Fang"],
]
var AN := [
	["Straw Cloak", "Cloth Robe", "Hemp Vest", "Padded Jacket", "Wanderer’s Garb"],
	["Leather Do", "Hide Vest", "Ashigaru Armour", "Cotton Haori", "Bamboo Plate"],
	["Lamellar Armour", "Iron Do", "Temple Guard Plate", "Sentinel Harness", "Mountain Mail"],
	["Samurai Do", "Oni Plate", "Crane Armour", "Thunder Lamellar", "Shadow Garb"],
	["Dragon Plate", "Phoenix Armour", "Moonlit Do", "Daimyo’s Harness", "Jade Lamellar"],
	["Shogun Plate", "Celestial Armour", "Amaterasu Do", "Void Harness", "Kitsune Garb"],
]

var AB_NAMES := {"crit": "Critical chance", "leech": "Lifesteal", "pierce": "Armour piercing", "dodge": "Evasion", "gold": "Gold find", "wis": "Wisdom", "mend": "Mending"}
## Which abilities each kind of gear can roll.
var ABP := {"w": ["crit", "leech", "pierce"], "a": [], "k": ["crit", "dodge", "mend"], "o": ["gold", "wis", "crit", "leech", "dodge", "mend", "pierce"]}
## Short descriptions for game words. Tap (or hover) an underlined word on an item to read one.
var WD := {
	"atk": ["Attack", "How hard each strike lands. A foe’s Defence blocks part of it."],
	"def": ["Defence", "Blocks part of every hit you take."],
	"hp": ["Health", "How much damage you can take. It carries over between fights, so heal in the Shop."],
	"roll": ["Roll", "How lucky this item’s stats came out, from 80% to 125% of normal for its rarity and level. On charms it also scales the abilities."],
	"lvl": ["Item level", "Your level when the item was found. Higher levels give bigger stats and a better sell price."],
	"forge": ["Forged", "Each forge level adds 10% to this item’s stats for good."],
	"r0": ["Common", "The plainest rarity. No abilities."],
	"r1": ["Uncommon", "A little stronger than Common. No abilities."],
	"r2": ["Rare", "Clearly stronger, and rolls 1 ability."],
	"r3": ["Epic", "Much stronger, and rolls 1 ability."],
	"r4": ["Legendary", "Top-tier stats, and rolls 2 abilities."],
	"r5": ["Mythic", "The rarest and strongest gear, with 2 abilities."],
	"crit": ["Critical chance", "Chance for your strike to deal 1.8 times its damage."],
	"leech": ["Lifesteal", "Heals you for this share of the damage you deal."],
	"pierce": ["Armour piercing", "Ignores this share of the foe’s Defence (up to 80%)."],
	"dodge": ["Evasion", "Chance to dodge a foe’s strike completely (up to 35% from gear)."],
	"gold": ["Gold find", "Extra gold from every fight you win."],
	"wis": ["Wisdom", "Extra XP from every fight you win, so you level up faster."],
	"mend": ["Mending", "Heals this share of your health after each win."],
}
var SN := {"w": "Weapon", "a": "Armour", "k": "Helmet", "o": "Charm"}
var SLOTS := ["w", "a", "k", "o"]
var KN := [
	["Straw Jingasa", "Cloth Hachimaki", "Wicker Hat", "Bamboo Cap", "Leather Headband"],
	["Iron Jingasa", "Ashigaru Helm", "Padded Hood", "Lacquered Cap", "Riveted Helm"],
	["Steel Kabuto", "Crested Helm", "Mountain Helm", "Temple Guard Helm", "Heron Kabuto"],
	["Oni Mask Helm", "Thunder Kabuto", "Crane Crest", "Shadow Hood", "Frost Kabuto"],
	["Dragon Kabuto", "Phoenix Crest", "Moonlit Helm", "Daimyo’s Kabuto", "Jade Mempo"],
	["Shogun’s Kabuto", "Celestial Crest", "Amaterasu Helm", "Void Mempo", "Kitsune Mask"],
]
var ON := [
	["Paper Omamori", "Wooden Bead", "River Stone", "Cord Knot", "Rice Charm"],
	["Silk Omamori", "Fox Bell", "Pine Token", "Prayer Beads", "Copper Coin"],
	["Shrine Omamori", "Crane Talisman", "Jade Bead", "Lucky Daruma", "Wind Bell"],
	["Oni Ward", "Thunder Seal", "Moon Rabbit Charm", "Koi Talisman", "Tengu Feather"],
	["Dragon Pearl", "Phoenix Feather", "Inari’s Key", "Golden Maneki", "Mirror Shard"],
	["Magatama of Dawn", "Celestial Seal", "Amaterasu’s Tear", "Void Pearl", "Nine-Tail Charm"],
]
var BRB := ["His second takes your silver and waters his sake.", "A servant loosens the lacing on his armour.", "His cook is paid to make the rice very heavy tonight.", "A pickpocket lifts his lucky charm."]

var CH := [
	{"n": "Bronze chest", "k": "銅", "p": 70, "w": [60, 28, 9, 3, 0, 0], "u": 1},
	{"n": "Silver chest", "k": "銀", "p": 240, "w": [30, 38, 22, 9, 1, 0], "u": 1},
	{"n": "Gold chest", "k": "金", "p": 800, "w": [10, 25, 35, 22, 7, 1], "u": 6},
	{"n": "Jade chest", "k": "翠", "p": 3200, "w": [0, 10, 30, 35, 20, 5], "u": 15},
	{"n": "Dragon chest", "k": "龍", "p": 12000, "w": [0, 0, 15, 35, 35, 15], "u": 24},
]
## Chests: price growth per stage, and seconds of dojo income added to each chest’s price (cut 30% on Dec 20, his ask).
const CHG := 1.06
var CHT := [31.5, 105.0, 336.0, 1050.0, 3360.0]
## Healer: seconds of dojo income in the price, plus more per level.
const HLT := 15.0
const HLL := 1.5
var CC := ["#b87333", "#b8c0cc", "#e0b84a", "#3fb58a", "#c0392b"]
var CD := ["#7a4a22", "#7d8794", "#a8842a", "#26785a", "#7a1f1f"]

var GOD := {
	"hach": {"n": "Hachiman", "t": "War", "c": "#d9503f"},
	"rai": {"n": "Raijin", "t": "Thunder", "c": "#e0b82e"},
	"fuj": {"n": "Fujin", "t": "Wind", "c": "#2fb5a0"},
	"sus": {"n": "Susanoo", "t": "Storm", "c": "#4a90e2"},
	"ama": {"n": "Amaterasu", "t": "Sun", "c": "#ef8f2a"},
	"tsu": {"n": "Tsukuyomi", "t": "Moon", "c": "#a95bd8"},
	"ina": {"n": "Inari", "t": "Fortune", "c": "#6fb34a"},
	"mag": {"n": "Magatsuhi", "t": "Poison", "c": "#8a9a1e"},
	"sui": {"n": "Suijin", "t": "Water", "c": "#2b8fd0"},
	"kag": {"n": "Kagutsuchi", "t": "Fire", "c": "#e2531c"},
	"oya": {"n": "Oyamatsumi", "t": "Earth", "c": "#8d6a3f"},
}
## Who each god is, in a line, for the Kago card.
var GODL := {
	"mag": "Kami of calamity, born from the filth of the underworld",
	"sui": "Kami of rivers, wells and rain",
	"kag": "Kami of fire, whose birth burned his mother",
	"oya": "Kami of the mountains, elder of the earth",
	"fuj": "Kami of the wind, who carries the winds in a bag",
}

var PK := {
	"edge": {"g": "hach", "n": "Banner of War", "d": "Every third strike you make rallies your banner and deals 25% more damage", "m": 5},
	"draw": {"g": "hach", "n": "Iaijutsu", "d": "Your first strike each duel deals double damage", "m": 1},
	"breaker": {"g": "hach", "n": "Armour Breaker", "d": "Each strike cracks the foe’s armour, lowering its defence by 4% for the rest of the duel (up to 40%)", "m": 3},
	"thun": {"g": "rai", "n": "Thunderclap", "d": "12% chance per strike to call lightning for +50% of your attack", "m": 3},
	"eagle": {"g": "rai", "n": "Storm Eye", "d": "Each strike that isn’t a critical hit raises your next strike’s critical chance by 6%, until you land one", "m": 3},
	"rage": {"g": "rai", "n": "Thunder Drum", "d": "After you are hit, your next strike deals 25% more damage", "m": 3},
	"wind": {"g": "fuj", "n": "Wind Step", "d": "An enemy strike that would take more than 15% of your health is dodged on the wind, once per duel (twice at II, three times at III)", "m": 3},
	"kaeshi": {"g": "fuj", "n": "Kaeshi", "d": "20% chance to counter-strike when hit", "m": 2},
	"gale": {"g": "fuj", "n": "Gale Blade", "d": "15% chance per strike for a second quick slash at half damage", "m": 3},
	"skin": {"g": "sus", "n": "Serpent Hide", "d": "Enemy strikes that would take less than 4% of your health glance off your scales and do nothing", "m": 5},
	"vigor": {"g": "sus", "n": "Iron Body", "d": "12% of each hit you take is held back and seeps in over your next turns. Whatever is still held when you win is never taken", "m": 5},
	"scales": {"g": "sus", "n": "Orochi Scales", "d": "Take 1% less damage for every 10% of health you are missing", "m": 3},
	"blood": {"g": "ama", "n": "Sun’s Mercy", "d": "Each of your strikes heals 2% of your health. Healing past full health sears the foe for twice the extra", "m": 3},
	"resolve": {"g": "ama", "n": "Dawn Renewal", "d": "Recover 15% health after each victory. Win without falling below half health and your next duel’s first strike is a sure critical hit", "m": 3},
	"meditate": {"g": "ama", "n": "Calm Breath", "d": "After you rest, your first strike in the next duel is followed by a calm second cut at 60% damage (120% at II)", "m": 2},
	"second": {"g": "tsu", "n": "Undying Spirit", "d": "Once per duel, survive a fatal blow at 1 health", "m": 1},
	"luck": {"g": "tsu", "n": "Lucky Charm", "d": "Every fifth chest you open is blessed, and every item in it rises one rarity (every fourth at II, every third at III)", "m": 3},
	"fortune": {"g": "ina", "n": "Merchant’s Eye", "d": "Each win has a 12% chance to turn up a gold koban that doubles that duel’s gold", "m": 3},
	"scholar": {"g": "ina", "n": "Scholar of War", "d": "Your first win against each kind of rival in a run gives double XP (triple at II, four times at III)", "m": 3},
	"dojo": {"g": "ina", "n": "Dojo Blessing", "d": "Your students cheer every win: each win pays 15 seconds of your dojo’s income", "m": 4},
	"venom": {"g": "mag", "n": "Venom Edge", "d": "15% chance per strike to poison the foe. Poison stacks up to 5, and each stack eats 2% of their health every turn", "m": 3},
	"rot": {"g": "mag", "n": "Festering Curse", "d": "When a poisoned foe dies, the rot spreads: your next foe starts with a third of its poison stacks (two thirds at II)", "m": 2},
	"miasma": {"g": "mag", "n": "Yomi Miasma", "d": "When a poisoned foe strikes you, there is a 20% chance it breathes in the miasma and gains another poison stack", "m": 3},
	"tide": {"g": "sui", "n": "Flowing Water", "d": "Heal 2% of your health at the start of each of your turns", "m": 3},
	"mist": {"g": "sui", "n": "Rain Veil", "d": "Start each duel behind a water shield worth 10% of your health", "m": 3},
	"under": {"g": "sui", "n": "Undertow", "d": "15% chance per strike to pull the foe off balance, so they lose their next attack", "m": 2},
	"ember": {"g": "kag", "n": "Ember Blade", "d": "15% chance per strike to set the foe ablaze: they burn for a quarter of your attack each turn, for 3 turns", "m": 3},
	"blaze": {"g": "kag", "n": "Wildfire", "d": "The longer a foe burns, the hotter the fire: each turn it keeps burning makes its burn 20% stronger", "m": 3},
	"kindle": {"g": "kag", "n": "Kindling", "d": "When a foe’s burn runs out, its embers burst for 40% of your attack", "m": 2},
	"stone": {"g": "oya", "n": "Rooted Stance", "d": "Each hit you take adds a stone stack (up to 5) that raises your defence 4% for the duel", "m": 3},
	"quake": {"g": "oya", "n": "Earthshaker", "d": "Your strikes add 15% of your defence as extra damage", "m": 3},
	"boulder": {"g": "oya", "n": "Unmoving Mountain", "d": "The first enemy strike each duel does no damage (the first two at rank II)", "m": 2},
	# more base kago, two for each god
	"valour": {"g": "hach", "n": "Warlord’s Bane", "d": "Bosses begin each duel already wounded, missing 8% of their health", "m": 3},
	"discipline": {"g": "hach", "n": "Steel Discipline", "d": "Every fifth enemy strike is parried for no damage (every fourth at II, every third at III), and you strike back for 20% of your attack", "m": 3},
	"spark": {"g": "rai", "n": "Static Edge", "d": "Your critical hits arc a spark that strikes again for 30% of your attack", "m": 3},
	"storm": {"g": "rai", "n": "Storm Front", "d": "Thunderclap lightning has a 25% chance to leave the foe numb, so it loses its next attack", "m": 2},
	"tailwind": {"g": "fuj", "n": "Tailwind", "d": "Each dodge heals 4% of your health", "m": 3},
	"swallow": {"g": "fuj", "n": "Swallow Cut", "d": "Each time you dodge, you cut back at once for 40% of your attack", "m": 3},
	"coil": {"g": "sus", "n": "Serpent Coil", "d": "The first time you fall below half health in a duel, the serpent strikes: the foe is crushed for 40% of your attack and loses its next attack", "m": 3},
	"molt": {"g": "sus", "n": "Shed Skin", "d": "Once per duel, when you fall below 30% health, heal 15% of your health", "m": 2},
	"dawnlight": {"g": "ama", "n": "First Light", "d": "Heal 6% of your health as each duel begins", "m": 3},
	"flare": {"g": "ama", "n": "Solar Flare", "d": "Your critical hits heal 3% of your health", "m": 3},
	"shade": {"g": "tsu", "n": "Moon Shadow", "d": "The first time you fall below 30% health in a duel, you slip into shadow and dodge the next strike (two at II, three at III)", "m": 3},
	"harvest": {"g": "tsu", "n": "Night Harvest", "d": "Win a duel with less than 25% health left and it pays double gold and XP (under 40% at II)", "m": 2},
	"bale": {"g": "ina", "n": "Rice Bale", "d": "Each win packs a rice ball (you can carry one per rank). Start a duel below half health and you eat one, healing 20%", "m": 2},
	"tithe": {"g": "ina", "n": "Fox Tithe", "d": "Each chest you buy has an 8% chance that the fox slips your gold back to you", "m": 3},
	"rotting": {"g": "mag", "n": "Rotting Touch", "d": "Your strikes deal 4% more for each poison stack on the foe", "m": 2},
	"nightshade": {"g": "mag", "n": "Nightshade", "d": "Foes start each duel with a poison stack", "m": 2},
	"ripple": {"g": "sui", "n": "Ripple", "d": "When your water shield breaks, the foe is pulled off balance and loses their next attack", "m": 1},
	"current": {"g": "sui", "n": "Strong Current", "d": "Undertow also strikes for 30% of your attack", "m": 2},
	"smoke": {"g": "kag", "n": "Smokescreen", "d": "Setting a foe ablaze fills the air with smoke, and its next strike misses (the first fire each duel; every fire at II)", "m": 2},
	"hearth": {"g": "kag", "n": "Hearth Fire", "d": "Every duel opens with the foe ablaze for 2 turns (3 at II, 4 at III)", "m": 3},
	"bedrock": {"g": "oya", "n": "Bedrock", "d": "No single enemy strike can take more than 30% of your health (25% at II, 20% at III)", "m": 3},
	"landslide": {"g": "oya", "n": "Landslide", "d": "When your stone reaches a full stack, your next strike brings the mountain down: it spends all stone and deals 20% of your attack for each stack", "m": 2},
}

var LEGD := {
	"tempest": {"g": ["rai", "fuj"], "req": ["thun", "wind"], "n": "Kusanagi’s Tempest", "d": "Every dodge unleashes lightning for 80% of your attack, and Thunderclap triggers 10% more often"},
	"thunderdraw": {"g": ["hach", "rai"], "req": ["draw", "eagle"], "n": "Raijin’s Opening", "d": "Your first strike each duel is a guaranteed critical hit and deals triple damage"},
	"radiance": {"g": ["ama", "hach"], "req": ["blood", "edge"], "n": "Amaterasu’s Radiance", "d": "Sun’s Mercy heals double, and you deal 15% more damage while above 70% health"},
	"orochi": {"g": ["sus", "fuj"], "req": ["scales", "kaeshi"], "n": "Yamata Coils", "d": "Take 12% less damage and counter-strike 20% more often"},
	"moonveil": {"g": ["tsu", "ama"], "req": ["second", "resolve"], "n": "Moonveil Rebirth", "d": "Undying Spirit revives you at 40% health, and Dawn Renewal heals double"},
	"windfall": {"g": ["ina", "tsu"], "req": ["fortune", "luck"], "n": "Inari’s Windfall", "d": "+25% gold from wins and +15% chance for chest items to upgrade a rarity"},
	"garrison": {"g": ["hach", "ina"], "req": ["breaker", "dojo"], "n": "Hachiman’s Garrison", "d": "+50% dojo income and +10% attack"},
	"maelstrom": {"g": ["sus", "rai"], "req": ["vigor", "thun"], "n": "Susanoo’s Maelstrom", "d": "+25% health, and your lightning heals you for half of its damage"},
	"plague": {"g": ["mag", "sus"], "req": ["venom", "scales"], "n": "Orochi’s Venom", "d": "Every strike poisons, and poison stacks up to 10"},
	"moontide": {"g": ["sui", "tsu"], "req": ["tide", "second"], "n": "Tide of the Moon", "d": "Flowing Water heals double, and once per duel a water shield worth 25% of your health rises when you fall below 30%"},
	"pyre": {"g": ["kag", "hach"], "req": ["ember", "edge"], "n": "Kagutsuchi’s Pyre", "d": "Every critical hit sets the foe ablaze, and your burns deal double damage"},
	"mountain": {"g": ["oya", "sus"], "req": ["stone", "vigor"], "n": "Mountain King", "d": "Stone builds twice as fast, and you send back 20% of the damage you take"},
	"cyclone": {"g": ["fuj", "rai"], "req": ["gale", "eagle"], "n": "Fujin’s Cyclone", "d": "Gale Blade strikes twice as often, and after each dodge your next strike deals 40% more"},
	# more legendaries, so most pairs of gods can meet
	"miresong": {"g": ["mag", "sui"], "req": ["venom", "tide"], "n": "Song of the Mire", "d": "Poison stacks up to 7, and Flowing Water heals 1% more for each poison stack on the foe"},
	"ashfall": {"g": ["kag", "oya"], "req": ["ember", "quake"], "n": "Ashfall", "d": "Burning foes lose a quarter of their defence, and Earthshaker adds 25% of your defence instead of 15%"},
	"steamveil": {"g": ["sui", "kag"], "req": ["mist", "blaze"], "n": "Veil of Steam", "d": "Your water shield is twice as big, and your strikes deal 20% more while it holds"},
	"blackwind": {"g": ["mag", "fuj"], "req": ["miasma", "wind"], "n": "Black Wind", "d": "Each dodge poisons the foe, and poisoned foes miss 8% of their strikes"},
	"bloodmoon": {"g": ["hach", "tsu"], "req": ["edge", "shade"], "n": "Blood Moon", "d": "+15% attack, and once you survive a fatal blow your strikes deal double for the rest of the duel"},
	"goldhearth": {"g": ["ina", "kag"], "req": ["fortune", "hearth"], "n": "Golden Hearth", "d": "+30% gold from wins and +10% attack"},
	"riverstone": {"g": ["sui", "oya"], "req": ["under", "stone"], "n": "River Stone", "d": "Start each duel with 2 stone stacks, and each stack adds 2% to Undertow’s chance"},
	"sunforge": {"g": ["ama", "kag"], "req": ["flare", "ember"], "n": "Sun Forge", "d": "Burning foes take 20% more from your strikes, and each burn heals you for half its damage"},
	"thunderbrand": {"g": ["rai", "kag"], "req": ["spark", "kindle"], "n": "Thunder Brand", "d": "Lightning sets the foe ablaze, and your burns deal 50% more damage"},
	"foxtrick": {"g": ["ina", "fuj"], "req": ["tithe", "swallow"], "n": "Fox Trickster", "d": "+8% chance to dodge and +20% gold from wins"},
	"deeproot": {"g": ["oya", "ama"], "req": ["bedrock", "dawnlight"], "n": "Deep Roots", "d": "+20% health, and First Light heals double"},
	"seaserpent": {"g": ["sus", "sui"], "req": ["coil", "current"], "n": "Sea Serpent", "d": "Below half health your strikes deal 25% more, and Undertow comes twice as often"},
	"venomstorm": {"g": ["mag", "rai"], "req": ["rotting", "thun"], "n": "Venom Storm", "d": "Each bolt of lightning adds two poison stacks"},
	"ironwill": {"g": ["hach", "oya"], "req": ["discipline", "landslide"], "n": "Iron Will", "d": "Stone stacks up to 8, and each stack adds 2% to your attack"},
}

var TW := {"wound": ["Wounded", "25% less health"], "clumsy": ["Clumsy", "misses 20% of strikes"], "bare": ["Unarmoured", "30% less defence"], "rusty": ["Rusty blade", "20% less attack"]}
var TS := {"plate": ["Plate armour", "40% more defence"], "fury": ["Fury", "25% more attack"], "counter": ["Counter-strike", "25% chance to hit back"], "regen": ["Regeneration", "heals 3% health per turn"], "duelist": ["Duelist", "20% critical hits"], "standfast": ["Stand fast", "survives one fatal blow"]}

var BOSS := ["Tomoe the Bandit Queen", "Kuro the Iron Monk", "Oda the Warlord", "Akechi the Shadow", "Shogun Ashikaga"]
var RK := ["Ashigaru", "Samurai", "Hatamoto", "Gokenin", "Taisho", "Karo", "Daimyo", "Bannerman", "Warlord", "Shogun"]
## Dojo students: name, first price, gold per second at level 1.
## Scaled like Clicker Heroes' heroes: each next student costs and earns in the same ratios as the next hero,
## a level costs 7% more than the last, income doubles at each MS milestone, then x4 every 25 levels from 200
## (x10 at each thousand).
var DB := [["Training Dummy", 15, 0.06], ["Apprentice", 75, 0.264], ["Spear Novice", 300, 0.888], ["Archer", 1200, 2.94],
	["Sensei", 6000, 11.71], ["Shrine Keeper", 30000, 44.7], ["Ronin Swordsman", 120000, 130.3], ["Mountain Monk", 750000, 565.7],
	["Grandmaster", 4500000, 2232.0], ["Kensei", 30000000, 9384.0]]
## Kindred kago: each kago grows KIN stronger for every other kago you carry from its god,
## and KINL stronger for every legendary you carry that its god is part of.
const KIN := 0.15
const KINL := 0.1
var MS := [10, 25, 50, 75, 100, 125, 150, 175]
const DGROW := 1.07
var ASC := ["Enemies have 12% more health", "Enemies have 8% more attack", "Enemies have one fewer weakness", "Rest heals 20% instead of 30%", "Enemies hit 10% harder", "Chests cost 25% more", "Bosses gain an extra strength and 25% more health"]
var LG := [
	{"k": "dmg", "n": "Bushido Spirit", "d": "+5% damage per rank", "m": 10},
	{"k": "hp", "n": "Iron Constitution", "d": "+5% health per rank", "m": 10},
	{"k": "gold", "n": "Golden Legacy", "d": "+10% gold per rank", "m": 10},
	{"k": "idle", "n": "Dojo Heritage", "d": "+10% dojo income per rank", "m": 10},
	{"k": "start", "n": "Wealthy Start", "d": "+100 starting gold per rank", "m": 5},
]
var RO := ["", "I", "II", "III", "IV", "V"]
var RAR := ["Common", "Rare", "Epic", "Heroic", "Heroic"]

## Road events: kanji, title, description, and the choices (the outcomes live in game.gd).
var EV := {
	"monk": {"k": "僧", "t": "A wandering monk", "d": "A komusō, his face hidden under a woven basket hat, plays his shakuhachi flute by the road and holds out a begging bowl.", "o": ["Give alms", "Walk past"]},
	"onsen": {"k": "湯", "t": "A hidden hot spring", "d": "Steam curls up from an onsen tucked among mountain rocks. Snow monkeys watch you from the far side.", "o": ["Bathe", "Train on the trail"]},
	"dice": {"k": "賽", "t": "Chō or han", "d": "In a smoky roadside hut, gamblers shake two dice under a bamboo cup. \"Even or odd, samurai? Double or nothing.\"", "o": ["Bet on chō (even)", "Bet on han (odd)", "Leave the table"]},
	"field": {"k": "戦", "t": "An old battlefield", "d": "Torn banners and rusted armour lie in the tall grass where two clans once clashed.", "o": ["Search the fallen", "Bow and pay respects"]},
	"smith": {"k": "鍛", "t": "The village swordsmith", "d": "An old smith at a glowing forge offers to re-temper your blade to match your strength, with a free forge level.", "o": ["Have it sharpened", "Decline"]},
	"kitsune": {"k": "狐", "t": "The white fox", "d": "At a mossy Inari shrine, a white fox sits between the stone guardians and stares at you. Locals say it rewards the generous.", "o": ["Leave an offering", "Bow and leave"]},
	"tea": {"k": "茶", "t": "A tea house on the Tōkaidō", "d": "The tea master invites you to kneel for a quiet ceremony while rain taps the paper screens.", "o": ["Share tea", "Listen to rumours"]},
	"merchant": {"k": "商", "t": "A travelling merchant", "d": "A pack-laden peddler waves you over. Under the oilcloth is one fine piece. He will not wait for you.", "o": ["Buy it", "Haggle", "Walk on"]},
	"ronin": {"k": "浪", "t": "A hungry ronin", "d": "A thin masterless samurai blocks the bridge. \"Pay the toll, or draw your sword.\"", "o": ["Pay him", "Draw your sword"]},
}
var AMB := ["Bandits burst out of the bamboo!", "Arrows hiss from the tree line, and a rider charges!", "A blade flashes from the shadows of a shrine gate!", "Someone leaps from the rooftops above the road!"]

## Every item name with its rarity, for the spinning chest reels.
var POOL: Array = []

func _ready() -> void:
	for i in 6:
		for n in WN[i]:
			POOL.append({"n": n, "r": i})
	for i in 6:
		for n in AN[i]:
			POOL.append({"n": n, "r": i})
	for i in 6:
		for n in KN[i] + ON[i]:
			POOL.append({"n": n, "r": i})

## Retainers: followers hired for one run (RETAINERS_MARK).
var RT := {
	"kag": {"k": "影", "n": "Kagemusha", "r": "Body double"},
	"soh": {"k": "僧", "n": "Sōhei", "r": "Warrior monk"},
	"wak": {"k": "若", "n": "Wakatō", "r": "Squire"},
	"yar": {"k": "槍", "n": "Yari ashigaru", "r": "Spearman"},
	"chu": {"k": "僕", "n": "Chūgen", "r": "Servant"},
	"shi": {"k": "忍", "n": "Shinobi", "r": "Spy"},
}
var RTK := ["kag", "soh", "wak", "yar", "chu", "shi"]

## Warlords: title, look and lines (BOSSD in js/data/enemies.js). A line starting with "@" is the player's.
var BOSSD := [
	{"ti": "Queen of the Mountain Pass",
		"lk": {"a": "#7a4fa0", "c": "#f4d35e", "s": "#d9a679", "h": 3, "m": 0, "x": 1, "o": 1, "mt": 1},
		"intro": ["This pass belongs to me. Every traveller pays the toll, in coin or in blood.", "@I carry no coin for bandits.", "Then you will pay the other way."],
		"rage": "You fight like a real warrior. Good. I was getting bored.",
		"lose": "Hah... take the pass, then. The road ahead is crueller than I am.",
		"win": "Another toll paid."},
	{"ti": "Abbot of the Iron Temple",
		"lk": {"a": "#4a4a52", "c": "#b87333", "s": "#8d5a3b", "h": 1, "m": 1, "x": 0, "o": 0, "fn": 2, "au": 1},
		"intro": ["I have broken a hundred blades on this staff. Turn back, child.", "@Then mine will be the hundred and first.", "Pride is the heaviest armour. Let us see you carry it."],
		"rage": "The iron in me wakes!",
		"lose": "Your blade is sharper than my faith. Go with the gods.",
		"win": "Pray for a wiser next life."},
	{"ti": "Demon King of the Sixth Heaven",
		"lk": {"a": "#a3262a", "c": "#d9b24c", "s": "#f1d2b3", "h": 2, "m": 1, "x": 0, "o": 2, "cr": 1, "bs": 1, "mt": 1},
		"intro": ["Kneel, and I may let you carry my banner.", "@I kneel to no warlord.", "Then you will lie down instead."],
		"rage": "Enough games. Burn it all!",
		"lose": "So this is how the flame goes out.",
		"win": "Hang this one's helmet with the others."},
	{"ti": "The Traitor's Shadow",
		"lk": {"a": "#2a2a30", "c": "#8f1d2c", "s": "#f1d2b3", "h": 0, "m": 1, "x": 0, "o": 2, "au": 1},
		"intro": ["You never heard me coming. No one ever does.", "@I hear you now.", "Then listen closely. It is the last thing you will hear."],
		"rage": "The shadows close in!",
		"lose": "The shadow fades with the dawn.",
		"win": "Betrayal is quick. So was your end."},
	{"ti": "Shogun of the Realm",
		"lk": {"a": "#e8e4d8", "c": "#d9b24c", "s": "#f1d2b3", "h": 2, "m": 1, "x": 0, "o": 2, "cr": 2, "sun": 1, "fn": 1, "mt": 1, "bs": 1},
		"intro": ["So the little ronin has climbed my mountain.", "@I came for your seat, Shogun.", "Many came. Their bones hold up my castle walls.", "Draw, and let us end this."],
		"rage": "You dare wound the Shogun? Feel the might of the realm!",
		"lose": "The realm is yours. Rule it better than I did.",
		"win": "The throne remains mine."},
]

## CraftPix pixel rivals (FTR in js/data/fighters.js): frame counts per animation, 128px frames.
## "hu": takes a random hue; "nm": yokai names.
var FTR := {
	"sam": {"n": "Ashigaru", "hu": 1, "a": {"idle": 6, "attack1": 4, "attack2": 5, "attack3": 4, "block": 2, "hurt": 3, "dead": 6}},
	"arc": {"n": "Archer", "hu": 1, "a": {"idle": 9, "attack1": 5, "attack2": 5, "attack3": 6, "hurt": 3, "dead": 5}},
	"cmd": {"n": "Banner captain", "hu": 1, "a": {"idle": 5, "attack1": 4, "attack2": 5, "attack3": 4, "block": 2, "hurt": 2, "dead": 6}},
	"kar": {"n": "Karasu tengu", "nm": ["Kurohane", "Kagetsume", "Sobo", "Ukiha", "Yamigarasu"], "a": {"idle": 6, "attack1": 6, "attack2": 4, "attack3": 3, "hurt": 3, "dead": 6}},
	"yam": {"n": "Yamabushi tengu", "nm": ["Tarobo", "Hakuun", "Kongobo", "Akahana", "Sojobo's disciple"], "a": {"idle": 6, "attack1": 3, "attack2": 6, "attack3": 4, "hurt": 3, "dead": 6}},
	"kit": {"n": "Kitsune", "nm": ["Kuzunoha", "Tamamo", "Byakko", "Akogi", "Kohaku"], "a": {"idle": 8, "attack1": 10, "attack2": 10, "attack3": 7, "hurt": 2, "dead": 10}},
}
## Which rivals each stretch of 7 stages can bring.
var FBAND := [["sam", "arc", "cmd"], ["sam", "arc", "cmd"], ["cmd", "arc", "kar"], ["kar", "yam", "cmd"], ["yam", "kit", "kar"]]
var FHUE := [0, 0, 35, 150, 200, 280, 320]

## The big start button: a kanji and a call to battle.
var GOQ := [["抜刀", "Draw your blade"], ["出陣", "March to battle"], ["武士道", "Heed the call of Bushidō"], ["剣の道", "Walk the Way of the Sword"]]
const CREDITS := "Credits · Samurai character art: “Samurai Character” by [url=https://bytebox.itch.io/samurai-character]ByteBox[/url]. Rival and yokai art: “Free Samurai Pixel Art Sprite Sheets” and “Free Yokai Pixel Art Character Sprites” by [url=https://craftpix.net/]CraftPix.net[/url]."
const COPY := "© 2026 Prisinisim. All rights reserved."

## The five elements (godai). Clear the climb once to master Earth, then one more element for each
## clear at a higher ascension. The fifth, the Sky, is the ending: one with all five.
## Each mastered element is a badge with a bonus that lasts for every run after (see G.ring()).
const GODAI := [
	{"k": "chi", "b": "+10% health", "kj": "地", "n": "Earth", "t": "The Way of Earth",
		"s": "At the foot of the mountain an old monk is sweeping the temple steps. He does not look up.\n\n“You were afraid of this road before you ever set foot on it,” he says. “Tell me. Was the climb as heavy as your fear of it?”\n\nYou think of every duel you dreaded. Each one was over in a breath. The dread had lasted for days.\n\n“Earth does not worry about the rain,” he says, and goes back to his sweeping. “Stand like that.”"},
	{"k": "sui", "b": "+3% lifesteal", "kj": "水", "n": "Water", "t": "The Way of Water",
		"s": "The monk is waiting by the stone basin, watching a single drop fall.\n\n“You fought as if every blow could break you. Water is struck all day and is never broken. It gives way, and then it comes back.”\n\nHe hands you the bamboo ladle. “When you lose, lose the way water loses to a stone. Then find the way around it.”"},
	{"k": "ka", "b": "+10% attack", "kj": "火", "n": "Fire", "t": "The Way of Fire",
		"s": "Night at the temple. The monk feeds the fire one stick at a time.\n\n“You wanted the prize at the summit so badly that you forgot to look at the road. Fire does not long for the wood. It simply burns.”\n\nHe pokes the embers and they flare. “What you are chasing has walked beside you the whole way. Burn now. There is no other time to burn.”"},
	{"k": "fu", "b": "+4% evasion", "kj": "風", "n": "Wind", "t": "The Way of Wind",
		"s": "On the highest ridge the wind tears your banner from its pole, and you let it go.\n\nThe monk laughs for the first time. “Good. The wind owns nothing, so nothing can be taken from it. Hold your life too tightly and you spend it afraid of losing it.”\n\n“Fear is the heaviest thing you carry,” he says. “Set it down, and see how fast you climb.”"},
	{"k": "ku", "b": "+10% gold, +5% health and attack", "kj": "空", "n": "Sky", "t": "The Way of the Sky",
		"s": "Above the clouds there is no enemy left, and no monk. Only open sky, and a temple bell ringing somewhere far below.\n\nNow you understand. Earth taught you to stand. Water taught you to yield. Fire taught you to burn. Wind taught you to let go. And the sky holds all of them, the way it holds every cloud, afraid of none.\n\nThe suffering you ran from was never as large as your fear of it. The treasure was never waiting at the top. It was the climb, and the one who climbed.\n\n[b]You are one with the five elements.[/b]",
		"after": "The mountain is still here, and so is the road. The higher ascensions wait for anyone who climbs for the joy of climbing."},
]

## A quiet line on the defeat screen, one at random.
const SAYINGS := [
	"The duel you feared took one breath. The fear of it took a week.",
	"The mountain does not count your falls. Only you do.",
	"A blade that is afraid of the stone never learns to cut.",
	"Fear of losing is a small defeat before the duel begins. Set it down and draw again.",
	"Water is struck all day and is never broken.",
	"The road is the teacher, and every fall is one of its lessons.",
	"Pain passes like weather. Fear of pain is a roof you carry everywhere.",
	"Your heart already knows where the summit is. Listen, and climb.",
]


# ---------- curses, achievements, intro (the endgame) ----------
## Curses: the endgame, chosen in the Hall once every ascension is cleared. m is the most ranks;
## h is the heat each rank adds, set from the balance simulator (tests/sim.gd --each): the harder a
## curse made simulated climbs, the more heat it is worth. Every heat adds 5% Honour. Calibrated Dec 17 at Ascension 7 with ten legendaries and all five elements:
## about 1.2 stages lost per heat (Thick Hides and Sharp Steel hit hardest).
var CU := {
	"hp": {"n": "Thick Hides", "k": "厚", "d": "Rivals have %d%% more health", "per": 15, "m": 4, "h": [3, 2, 1, 1]},
	"atk": {"n": "Sharp Steel", "k": "鋭", "d": "Rivals have %d%% more attack", "per": 10, "m": 4, "h": [2, 2, 2, 1]},
	"boss": {"n": "Warlord’s Pride", "k": "傲", "d": "Warlords have %d%% more health", "per": 25, "m": 3, "h": [1, 2, 1]},
	"gold": {"n": "Empty Purse", "k": "貧", "d": "You earn %d%% less gold", "per": 15, "m": 3, "h": [1, 1, 1]},
	"amb": {"n": "Restless Road", "k": "伏", "d": "Ambushes come twice as often", "per": 0, "m": 1, "h": [1]},
	"rest": {"n": "No Sleep", "k": "眠", "d": "You can’t rest between duels", "per": 0, "m": 1, "h": [1]},
	"forge": {"n": "Greedy Smith", "k": "鍛", "d": "Forging and reforging cost 50% more", "per": 0, "m": 1, "h": [1]},
	"kago": {"n": "Quiet Gods", "k": "黙", "d": "The gods offer two kago instead of three", "per": 0, "m": 1, "h": [1]},
	"crit": {"n": "Dull Eye", "k": "鈍", "d": "Your critical chance is halved", "per": 0, "m": 1, "h": [1]},
	"heal": {"n": "Bitter Medicine", "k": "苦", "d": "The healer charges %d%% more", "per": 50, "m": 2, "h": [1, 1]},
	"chest": {"n": "Sealed Chests", "k": "封", "d": "Treasure chests cost %d%% more", "per": 30, "m": 2, "h": [2, 1]},
	"first": {"n": "Swift Blades", "k": "速", "d": "Rivals always strike first", "per": 0, "m": 1, "h": [2]},
}

## Legendary kago that start locked; each opens with the achievement named here.
var LOCK := {"moontide": "boss1", "pyre": "boss3", "mountain": "clear", "plague": "kago20", "cyclone": "asc3"}

## Achievements: name, what to do, and the Honour it pays once.
var ACH := {
	"duel1": {"n": "First Blood", "d": "Win your first duel.", "h": 5},
	"boss1": {"n": "The Pass Is Open", "d": "Defeat the first warlord.", "h": 10},
	"amb10": {"n": "Eyes in the Bamboo", "d": "Win 10 ambushes.", "h": 15},
	"boss3": {"n": "Iron and Shadow", "d": "Reach stage 22.", "h": 15},
	"clear": {"n": "Shogun", "d": "Clear all 35 stages.", "h": 25},
	"kago20": {"n": "Many Blessings", "d": "Find 20 different kago.", "h": 20},
	"gods": {"n": "Favour of Every God", "d": "Find a kago from each of the eleven gods.", "h": 25},
	"scroll": {"n": "The Full Scroll", "d": "Find every kago, legendaries included.", "h": 60},
	"myth": {"n": "Mythic Steel", "d": "Find a Mythic item.", "h": 15},
	"armoury": {"n": "Full Armoury", "d": "Find a Legendary or better item for every slot.", "h": 25},
	"foes": {"n": "Know Your Enemy", "d": "Defeat every kind of rival and all five warlords.", "h": 30},
	"asc3": {"n": "Rising Heat", "d": "Reach Ascension 3.", "h": 25},
	"asc7": {"n": "Seventh Heaven", "d": "Unlock Ascension 7.", "h": 50},
	"heat5": {"n": "Burning Road", "d": "Clear the climb with 10 heat of curses.", "h": 40},
	"heat15": {"n": "Inferno", "d": "Clear the climb with every curse at full rank.", "h": 100},
	"deep50": {"n": "Beyond the Map", "d": "Reach stage 50 on the endless climb.", "h": 30},
	"deep70": {"n": "Cloud Walker", "d": "Reach stage 70 on the endless climb.", "h": 60},
	"daily1": {"n": "Shrine Visitor", "d": "Finish a daily shrine climb.", "h": 10},
	"daily7": {"n": "Seven Dawns", "d": "Finish 7 daily shrine climbs.", "h": 30},
}

var INTRO := "The old shogun is dead, and five warlords hold the mountain road to his empty seat.\n\nYou are a samurai at the foot of the mountain, with a bamboo sword and one life. Climb thirty-five stages, earn the blessings of the gods, and take the seat for yourself.\n\nAn old monk keeps the temples along the road. Each time you reach the top, he will teach you one of the five rings: earth, water, fire, wind and sky.\n\nIf you fall, your Honour remains, and the next climb starts a little stronger."

## What the daily shrine boards send and keep, shown before a first shrine climb and in the Menu.
## Keep it true to scripts/online.gd and G.end_run's "dpost" row.
var PRIVACY := "Gorin sends two small things, and nothing else.\n\n[b]Shrine scores.[/b] When a daily shrine climb ends, Gorin sends one row to the shared boards: the name you typed for your samurai, your score, stages and level, the date, and a random ID this save made for itself so the board knows which scores are yours. Anyone who opens the boards can see that row. It cannot be changed or deleted from inside the game.\n\n[b]Visits.[/b] Once a day when you play, Gorin sends that same random ID, the date and the day this save began, so the maker can count how many players come back. These rows are never shown; only totals by day can be read. You can turn this off in the Menu with Count my visits.\n\nThe random ID says nothing about who you are. No account is needed, and nothing else from your save or device is sent.\n\nThe boards and the counter are kept by Supabase, and the game is served by GitHub Pages. Like any website, they see the network address of the connection. Your saves stay on your device.\n\nIf you would rather not appear on the boards, use a name you are happy to share, or skip the daily shrine."

var HOME := "Gorin can sit on your home screen like an app and open full screen, without the browser's bars.\n\n[b]iPhone or iPad:[/b] open Gorin in Safari or Chrome, tap the Share button, then [b]Add to Home Screen[/b].\n[b]Android:[/b] open Gorin in Chrome, tap the three dots, then [b]Add to home screen[/b] or [b]Install app[/b].\n[b]Computer:[/b] in Chrome or Edge, use the install button at the end of the address bar.\n\nOn iPhone and iPad, the home screen Gorin keeps its own saves, apart from the browser's. To bring a climb across, copy a backup code here (Menu, Backup code) and paste it in the home screen Gorin."

## How to play, one page at a time: kanji, title, text.
var HOWTO := [
	["道", "The climb", "Each stage, choose one of three rivals: Easy, Fair or Hard. Harder rivals pay more gold and XP. A warlord blocks the road every seventh stage, and some stages hide an ambush you can’t turn down."],
	["闘", "Duels", "Duels play out on their own. Health, attack, defence and critical chance decide them. Read each rival’s weaknesses and strengths before you choose. Lose a duel and the run ends, so rest when you’re hurt."],
	["加護", "Kago", "Each level, the gods offer kago, blessings that change how you fight. Two kago from the right pair of gods can open a legendary kago. Every kago grows stronger for each other kago you carry from its god, and for each legendary its god is part of, so build around one or two gods. The gods you follow also offer more often."],
	["刀", "Gear and gold", "Buy chests in the Shop and wear the best weapon, armour, helmet and charm in Gear, then forge them stronger. Train in the Dojo for gold, and hire retainers to fight beside you."],
	["誉", "Honour", "When a run ends you earn Honour. Spend it in the Hall of Legacy on lasting upgrades. Clear the climb to open ascensions, curses, the endless climb and more Honour. The daily shrine gives everyone the same climb each day."],
]
