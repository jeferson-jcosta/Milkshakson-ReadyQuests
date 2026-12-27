# Changelog - Milkshakson - Ready Quests

## Unreleased
- **Fix: quests under "Unknown location" that do have a place** (e.g. Alas, Andorhal; Bijou's Belongings; Elven Legends). The game's data still comes first (map pin, the game's map, a dungeon name). When the game gives no place, the optional **QuestieDB** is asked, by ID, where the objectives still to do are; the zone names come from the game, and the tooltip says where the place came from. Finished objectives no longer count.
- **Reputation quests** (e.g. Barkskin Beginnings, in Mount Hyjal): placed only when every quest that gives that reputation is of one same zone; otherwise "Unknown location".
- **"Several places"**: a new group for quests whose objectives are in different zones; the zones are listed under the quest's name.
- **Dire Maul and Blackrock Spire** are recognized as dungeons (the game names their maps by wing).
- **Never a guessed place:** the quest log header is no longer used as the place of a quest (it is only a category, often the giver's city). Not known by the game nor by QuestieDB = "Unknown location".

## 2.20.0
- **Fix: quests of other places under "On this map" inside a dungeon** (Felwood, Winterspring and Blackrock Depths quests listed in The Shaper's Terrace). Being on the dungeon's map is no longer enough: the quest must be filed under that dungeon, or be a dungeon quest not filed under another one. Otherwise it goes to its own zone, or to "Unknown location" when the game gives no other place.
- **Diagnostics "Quest places"** (`/rq debug where`) also shows the instance, the quest's type and whether the game lists it on your map.
- **Diagnostics "LFG / Group Finder"** (`/rq debug lfg`): what QuestieDB and the Group Finder answer, and the last listing attempt.
- **"LFG" menu** (right click on a quest in progress, was "Ask for help"): **General + Local Defense** with one click, and **Open the Group Finder** on its listing tab (you list yourself there: on Forever the game refuses listings made by an addon).
- **Quest name in English too:** on a client that is not English, messages read "LFG [quest] / [English name]" for players of other languages, when the optional QuestieDB is installed.

## 2.19.2
- **Fix: Lua error when talking to some NPCs:** when the game hides the NPC (secret value), the quest chain learner no longer compares it (it errored "attempt to compare a secret string value").

## 2.19.1
- **Dungeon quests no longer under the giver's city:** a dungeon quest in progress was grouped under its quest log header, which can be only the giver's city (e.g. "Fair Reward" under Ironforge). It is now grouped by the dungeon only when the game says it (the quest's map pin, the game's map for the quest, or a header the game's own map list names as a dungeon, such as Maraudon); otherwise under "Unknown location". The "In <dungeon>" line follows the same rule.

## 2.19.0
- **Use button for the item a quest names:** a quest in progress without a quest-log usable item now gets the use button on its row when an item in your bags with a "Use:" effect is tied to it by the game or named (whole name) in its objectives or description, e.g. "Meet at the Grave" and the Videre Elixir. Same secure button as the game's quest items (your click), with count and cooldown.
- **Options in tabs:** the settings page is grouped in tabs (one subject per tab) instead of one long page; the open tab is kept when you change the language (shared MilkshaksonUI v16).
- **Where to do a quest: only when the game says it, on its own line.** A quest in progress shows "In <place>" on a line under its name, only when the game itself places it in a dungeon or cave (the quest's map pin or the game's map for the quest). Dungeon Journal data and the quest log header no longer decide it (before, a quest filed under Un'Goro Crater said "In Sunken Temple"). The Journal's "inside / before the portal" tags were removed for the same reason.

## 2.18.0
- **Abandoning a quest lists its items:** after you abandon a quest (from Ready Quests or the game's quest log), a window shows only the items of that quest still in your bags (items the game ties to it, its usable item, items named in its objectives or description; also when the quest log uses the old abandon API, or when only the game's "quest removed" tells it), each with a Delete button: two clicks, one stack per click. Items another quest still names and items that start a quest are never listed; no item, no window. Option "On abandoning a quest, list its items to delete" (on).
- **Quest items diagnostics:** Options > Diagnostics > "Quest items" (`/rq debug items`) lists what the game says about each quest item in your bags.
- **Clean useless quest items:** a quest icon above your open backpack lists the quest items no quest in your log uses, each with Delete. An item is kept off this list when any quest text names it, even by one word of its name ("Khan"). Option "\"Clean useless quest items\" button on the bags" (on).

## 2.17.4
- **Fixed: a quest in progress shown as a quest of the place where it is turned in** (Gosmologia under Ironforge). When the game marks no map spot for a quest in progress, its map for the quest and its log header can be the turn-in's, not where you do it: such a quest is now under "Unknown location", without a distance, and its tooltip says the game does not mark where to do it.

## 2.17.3
- **Fixed: "Milkshakson-ReadyQuests tried to perform an action only available to the Blizzard UI".** The game's quest tracker is now only made invisible while this window is open (never hidden by the addon), and the quest partners channel is kept out of the chat windows with the game's own function instead of the chat windows' code. Everything works as before.
- The game's tracker stays invisible while this window is open even when the game fades it back in by itself (combat, quest updates).
- **Quest partners:** only quests you do here are offered: never dungeon / raid quests (game tag or Forever Dungeon Journal), and only quests whose map is the zone you are in (teleporting to Stormwind no longer offers a partner for a dungeon quest done elsewhere).

## 2.17.2
- **Translation packs:** a separate addon (for example "Milkshakson-Translations") can add a new language without changing this one; the language picker in the options lists it (shared MilkshaksonUI v15, see README).
- **Game names in the game's language:** the dungeon a quest is for ("In Razorfen Downs") now comes from the game by its instance ID, so a Portuguese client shows the Portuguese name (it came in English from Forever Dungeon Journal's data). Item names in the tooltip come from the game too; the Journal's sentences go through the Journal's own translation.

## 2.17.1
- **Inside the instance or before its portal** (dungeon quests in progress): "Uldaman: before the portal" / "Uldaman: inside". The game does not say it, so this comes only from **Forever Dungeon Journal (optional)**, and only when its text says so or names a boss of that dungeon; the tooltip shows its sentence per objective. Without it, the tooltip says the dependency.
- **Quests in progress show where to do them, ready ones where to turn them in.** A dungeon quest still in progress shows "In Uldaman" (the dungeon it is for, Forever Dungeon Journal) instead of the turn-in; once ready it shows "Turn in outside" / "Turn in inside". The turn-in of a quest in progress is in its tooltip.
- **The dungeon tag says where you turn the quest in:** "Turn in outside" / "Turn in inside" (it said only "Outside" / "Inside", read as where the quest is). The tooltip no longer says "Objectives inside the dungeon": neither the game nor Forever Dungeon Journal says where the objectives are (Solution to Doom's tablet is not placed anywhere in the data).
- "This zone" only when the game places the quest there (its map or its pin). A quest the game gives no place for is never "this zone" just because its quest log header has your zone's name (the header is only the quest's category: Pearl Diving is under Badlands, its map is Stranglethorn).
- **Fix: inside a dungeon, only its quests are "here".** A quest the log files under the dungeon's name but whose map is elsewhere and is not a dungeon quest (Replacement Phial under "Uldaman", its map Arathi Highlands) no longer shows as inside.
- **Fix: quests from another zone listed as "this zone".** A quest's pin can sit on a neighbouring zone's map: the Uldaman quests are pinned at the bottom of Loch Modan's map (Uldaman is under the Loch Modan / Badlands border), so in Loch Modan they were listed as "this zone". Now the zone of a quest is the game's own map for it (the one the world map opens for that quest: Badlands for Uldaman); the pin only gives the position. The route's next step is never used as a quest's place. Options > Diagnostics > "Quest places" (`/rq debug where`) lists, per quest, what the game says.
- **Fix: "Inside" / "Outside" always means where you turn the quest in.** A dungeon quest still in progress showed "Inside" (its objectives are in the dungeon) even when you turn it in outside (Uldaman: Power Stones, Solution to Doom, Reclaimed Treasures...); now it shows the turn-in side (Forever Dungeon Journal).
- **Fix:** the Zone tab title inside a dungeon showed "?" instead of the dungeon name.

## 2.17.0
- **Class and Professions tabs** (your class icon / a profession icon, with the count): your class quests (Ready / In progress), and your profession quests grouped by profession. From the quest log, where the game files them under your class or a profession name. `/rq tab class` · `/rq tab prof`.
- **Tabs are icons now** (Ready = yellow ?, Active = grey ?, Zone = map, All = quest book, Class, Professions) with the count beside; the name shows on hover.
- **Fix:** fishing, cooking and first aid quests were not recognised as profession quests when you had no second primary profession.

## 2.16.0

- **Windows fit your monitor:** on a smaller screen (or a bigger UI scale) a window bigger than the screen gets smaller / scaled down to fit and stays inside the screen; again when the resolution or UI scale changes (shared MilkshaksonUI v14).

- **What's new window redesigned:** header in the addon's theme color with its icon, a card per version, headings, quotes and bullets (shared MilkshaksonUI v13). README with emoji headings.
- **Theme switch in the window header** (faction crest, between search and gear): click Alliance / Horde, right click back to your faction. Shared Theme.lua updated.

## 2.15.0
- **Quest Completist** (optional, if installed): a quest button on the title line opens it on your zone, and every zone header shows that zone's **done / total** from Completist (green when complete; in the Zone tab, on its first group); click it to open Completist on that zone. Option on by default.
- **Fair play notice** at the top of the options page (and in About): the addon follows the game's rules, only shows what the game already tells you, every action needs your own click. MilkshaksonUI v12.

## 2.14.1
- **Fix: lag in some zones** (e.g. Riverglades). A quest the game shows on no map made every quest log update search every map of the continent (hundreds of map lookups several times a second). Now each update only looks at your map, your zone and the maps the quests were found on; the search over every map runs only when a quest is accepted / removed / turned in or you change zone, at most every 10 s, and a quest that is on no map is not searched again until something changes. XP gains no longer rescan quest locations, refreshes are grouped (0.5 s), the 2 s distance refresh is skipped while you stand still, and nothing is scanned while the window is turned off.
- **Fix: lag from rewards that never load.** Reading a quest's rewards selects it in the quest log, which makes the game send another quest log update; a reward item whose data never arrived was read again on every update (a loop, twice a second). Now it is read again only when the item data arrives or after a growing pause (5 s up to 60 s).
- **Fix: lag from Shortest Path Forever travel times** (measured in game: 87% of the addon's time, single route searches up to 350 ms). Route searches no longer run inside the list refresh: one quest at a time in the background (every 0.4 s), the list shows the last known time meanwhile, and a quest is searched again only after you walked about 80 yards (or its spot changed), at most every 20 s. New option Options > Route > **Travel times and nearest-first order** (on) turns route searches off.
- Options > Diagnostics > **Performance** (`/rq debug perf`): events received and time spent (refresh, quest locations, routes, rewards) since the last check.

## 2.14.0
- **About** button in Options: what the addon does and its commands, in your language (same text as the GitHub and CurseForge pages). MilkshaksonUI v11.
- **Alliance / Horde theme** for the windows (Options > Appearance: my faction / Alliance blue / Horde red), like Trader and Phone.

## 2.13.0
- Money shows with the gold / silver / copper coin icons, like the bags.
- **What's new** popup: after an update, the release notes of the new version show once (Options > "What's new" shows them again; a checkbox turns it off). MilkshaksonUI v10.
- **Gold icon on rewards** that are not an upgrade but are worth good money (vendor price, or the Auction House price if Auctionator is installed — the higher). Threshold in Options > List (silver; 0 = by your level). The item tooltip shows the vendor / AH value.
- Options: changing the language changes the options page right away (it used to need /reload) — MilkshaksonUI v9.

## 2.12.0
- Title bar: collapse button, title, search, options gear and close button all centered on the same line.
- Messages also appear in **Milkshakson-Phone**'s "Milkshakson-Addons" chat when Phone is installed (optional) — Phone replaces the game's chat, so they were invisible there.
- Options > **Diagnostics**: buttons for `/rq debug`, `debug taxi`, `debug kind`, `list` and `help`; Quest partners has a "Partners diagnostics" button (`/rq debug partners`).

## 2.11.1
- Quest partners: nothing is sent and the hidden channel is not joined inside instances or while the game locks chat (encounters), so a blocked call can't make the game offer to disable addons.

## 2.11.0
- **Quest partners (BETA):** players with Ready Quests in the same zone who have the same kill quest or group/elite quest find each other. A box shows who and which quest, with **Invite** / **Whisper**; one of the two (never both) whispers the other automatically (option, at most once per player every 15 min). Talks over a hidden chat channel (`MilkshaksonRQ`) with addon messages: only the zone and quest IDs are sent. Options > Quest partners (on by default), `/rq partners`, `/rq debug partners`. BETA: not yet confirmed in game that Forever delivers addon messages on a custom channel.
- Title bar: **Options** button (gear) next to the search button; both icons are now centered on the title line.

## 2.10.1
- Also hides **QuestMaster**'s and **EllesmereUI**'s quest trackers while the window is shown (Options > Tracker, one option each; optional, detected by frame name).
- New installs hide the other trackers (game, Questie, QuestMaster, EllesmereUI) by default while the window is shown. Existing settings are kept; the two new options start on for everyone.

## 2.10.0
- Options: "Buy me a coffee" moved to the top of the page, highlighted, with PayPal and PIX buttons that show the link ready to copy (addons can't open the browser). Shared UI library v8.
- Reward upgrade check now prefers stat weights over item level: **Pawn**, else **GearQuest Forever** (stat score for your spec), else item level. A higher item level with worse stats is no longer shown as an upgrade when one of those addons is installed. Configurable in Options > List (Auto / Pawn / GearQuest / Item level); a chosen addon that is not installed falls back to the next. The tooltip says which one decided (e.g. "GearQuest 80 > 50").
- Zone headers get a small grey **gryphon** (Alliance) or **wyvern** (Horde) when the zone has a flight point of your faction (or neutral) you haven't discovered yet. Hover: the list with distances; click: waypoint to the nearest (route with Shortest Path Forever / TomTom when installed). Game API only (`C_TaxiMap`). Option in Options > List (on by default). `/rq debug taxi` shows what the game reports.

## 2.9.4
- Ready dungeon quests turned in outside (Forever Dungeon Journal) are no longer listed "On this map" inside the dungeon just because the quest log files them under its name. If the game points at the dungeon, they are grouped by the turn-in place instead (Mythology of the Titans -> Ironforge), without a distance to the wrong spot.
- Dungeon quests still in progress show **Inside** (their objectives are in the dungeon) even when they are turned in outside, e.g. Mythology of the Titans and Past Due (book in Scarlet Monastery, turn-in in Ironforge / Dalaran). The tooltip says "Objectives inside the dungeon" and where the turn-in is. Once ready, the tag shows the turn-in side as before.

## 2.9.3
- Right-click menu: **LFM** (looking for more) when you are in a group that still has room. Posts the quest link and your group size (e.g. 3/5) in a chat channel you joined or /say. 30 s cooldown per channel.
- `/rq debug` output also opens in a copy window (Ctrl+A, Ctrl+C) and is saved in the SavedVariables, since the chat can't be copied.

## 2.9.2
- Clicking a quest now opens it on the map. "Go there" (route / waypoint) stays in the right-click menu.
- Class and profession quests get an icon (your class icon / the profession icon) and a tooltip line, when the game files them in the quest log under your class or one of your professions. Option to hide it.

## 2.9.1
- **Search**: magnifier button in the title bar opens a search box below the tabs (hidden by default). Filters every tab by quest name, objectives or zone (all words must match, case-insensitive). Esc or the button again closes and clears it; the magnifier turns yellow while a filter is active.
- Quest titles use the game's difficulty colour, as in the quest log: red/orange above you, yellow on level, green easy, grey trivial (per quest from the game, otherwise by level). Failed quests stay red.

## 2.9.0
- Quests with a usable item (torch, bottle, etc.) get a button on the right of their row to use it, with cooldown and charges, like the game's tracker. In combat the list keeps its layout while these buttons are shown (changes apply when combat ends), and scrolling/dragging waits for the end of combat.
- Distance and travel time on quest rows are now optional (Options > List, off by default); always in the tooltip, sorting unchanged.
- Resizing by the corner keeps the height you set (the window no longer shrinks back to the list), and the window stays pinned by its top-left corner, so it no longer re-centres vertically. Option "Shrink the window to fit the list" brings the old behaviour back.
- **Lock size** is a separate option (and `/rq lock size`): "Lock position" no longer hides the resize grip. Existing settings keep their behaviour (a locked window starts with its size locked too).
- Inside a dungeon, in a group: **Share** button in the window. Left-click shares this dungeon's quests, right-click every quest that can be shared (one per second). Also `/rq share` and `/rq share all`.
- Right-click menu: **Share with party** is always listed. When it can't be used it is greyed out with the reason (not in a group / the game says the quest can't be shared). Works with both the modern and the classic quest log API; prints a confirmation.
- Dungeon/raid quests in progress (game quest tag) are grouped under the dungeon the game files them under in the quest log (Uldaman, Scarlet Monastery), instead of the zone around the entrance (e.g. Loch Modan, Tirisfal Glades).
- Tooltip: the money reward is labelled "Money" / "Dinheiro" instead of "Gold" / "Ouro" (it can be silver or copper).

## 2.8.0
- Right-click menu: **Ask for help** on quests in progress. Posts the quest link and the objectives still missing in party/raid, any chat channel you joined (General, LookingForGroup...) or /say. 30 s cooldown per channel.
- Quest chains no longer use Questie. Sources: the game's quest lines (now asked with the quest's map), Forever Dungeon Journal's chains when that addon is installed (optional), and links learned while you play (the same NPC offers or gives you a quest right after you turn one in; kept per account).
- Chain shown with an icon instead of the word: icon + "2/5" when the whole chain is known, icon + "3" (step) for learned chains. Tooltip: step, "Comes after" / "Next".
- `/rq debug` shows the chain and its source (questline / fdj / learned) for every quest.

## 2.7.2
- Fix: quests whose turn-in is in a neighbouring zone were grouped under the wrong zone (e.g. Theramore quests under The Barrens). The POI now goes to the zone it actually sits in.
- `/rq debug` shows which map listed each quest.

## 2.7.1
- Dungeon quests show whether the turn-in is **Inside** or **Outside** the dungeon (tag and tooltip). Uses Forever Dungeon Journal's quest data when installed (it knows NPCs the map places at the entrance), otherwise the map at the turn-in spot.

## 2.7.0
- Tabs: **Ready**, **Active** (in progress, with objectives), **Zone** (quests of your current zone) and **All** (whole log by zone), with a quest count on each tab.
- Group headers collapse/expand with a click (remembered per tab).
- Switches to the Ready tab by itself when a quest gets completed (optional).
- Click an in-progress quest to route to its objective area (Shortest Path Forever / TomTom).
- Right-click menu on quests: go there, open on map, track/untrack, share with party, abandon.
- Options to hide Questie's tracker and the game's quest tracker while the window is shown.
- "Hide when empty" now means an empty quest log.
- `/rq tab ready|active|zone|all`.
- Collapse/expand button (+/-) like Questie's tracker; `/rq min`.
- Inside dungeons, distances are measured from where you entered, so the list keeps its order.
- The All tab shows quests/log size (e.g. 28/40).
- Moves below Forever Dungeon Journal's run tracker (bosses window) while it covers the window, and goes back when it closes.

## 2.6.2
- `/mrq debug` shows the saved options.

## 2.6.1
- Turn-ins inside dungeons/caves are found (dungeon/cave maps and your current map are scanned).
- Quest type tag from the game (`[Dungeon]`, `[Raid]`, `[Group]`).
- `/mrq debug` diagnostic command.

## 2.6.0
- Options panel (Options > AddOns > Milkshakson > Ready Quests).
- Turn-in place tags: `Dungeon` / `Cave`.
- Quest chain tag (`Chain 2/4`) from quest lines or Questie's database.
- "Buy me a coffee" section (PayPal / PIX).

## 2.5.0
- Reward item icons with the real item tooltip (Pawn and GearQuest lines show), Shift to compare, Ctrl-click preview.

## 2.4.0
- Reward tags: level up, XP, gold, item upgrades (Pawn or item level).
- Groups sorted by the easiest turn-in (travel time or distance), not always the current map first.

## 2.3.0
- Resizable window with scrolling.

## 2.2.0
- Grouped by turn-in location ("On this map" first), distance, Shortest Path Forever / TomTom integration, route through all turn-ins.

## 2.1.0
- English by default with language packs (ptBR included).

## 2.0.0
- Lists quests in the log that are ready to turn in.
