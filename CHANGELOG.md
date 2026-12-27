# Changelog

## 2.6.1

- New: on WoW Forever, 20 more quests, 15 of them the level 60 class quests of the Horde in Mount Hyjal ("Blood Pact", "A Kingly Tribute", "The Path of Frost"...).
- Fixed: on WoW Forever, about 55 quests that did not say where they end now show it, with its spot on the map.
- New: Ruins of Lordaeron also shows "A Recipe For Death", the chain "The New Plague" requires.

## 2.6.0

- New: right-click a quest in the map quest log to choose **Show in Completao!!** (with a chain summary tooltip), see a one-line Completao!! chain status on quest row hover, or **Alt+Click** any quest in the log even without Quest Log sync.
- New: quest offer preview card next to the NPC quest window (`QUEST_DETAIL`) showing whether an offered quest is a standalone quest, a cross-zone dead end, a skippable breadcrumb, or the start of a chain, along with downstream XP/gold, dungeon/raid/class unlocks, chain level range, notable item rewards, and a button to open it in Completao!! (`/completao check <questID>` previews any quest manually).
- Fixed: on WoW Forever, about 25 more quests show their experience reward.

## 2.5.2

- Fixed: on WoW Forever, about 50 more quests show their rewards.

## 2.5.1

- New: on WoW Forever, the new dungeons have their quests: The Drowned City, Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold and Shaper's Terrace, about 100 quests, around 50 of them shown nowhere before. The City of Dalaran keeps its dungeon quests; the city's own quests (Unstable Magic and the like) stay in Alterac Mountains. The entrances of all nine new dungeons are marked at their spot, not just their zone.
- Fixed: a reward of a fraction of reputation (37.5 with a racial bonus) is shown rounded.

## 2.5.0

- New: works with OpenMap. On its seamless map the marker on the world map shows wherever the spot is in view, not only when the map underneath is the quest's zone, and Completao!! has a button in OpenMap's menu and tray: a click switches the marker on or off, a right-click opens Completao!!'s window.
- New: quest route. A button (a map) in the focus window's title bar and in the main window's header lists the quests in your log, nearest first, each with where to go next: its nearest objective left, or the turn-in once it is done. Filters keep only the tracked quests, only the completed ones, or both. Tick the ones you want and Navegao!! plans one route through them all, flights, boats and hearthstone included (quests turned in to the same NPC are one stop). Without Navegao!! the button tells you where to get it.
- Fixed: the Feast of Winter Veil never showed in the Events section: its quests were filed, with those of Hallow's End, Love is in the Air and the Harvest Festival, under one "Seasonal" entry. Each of those holidays now has an entry of its own, with its name.

## 2.4.1

- New: on WoW Forever, about 270 quests get spots on the map from World of Tools: Database that they lacked: around 90 get their objectives (about 10 in Riverglades), and about 110 where they start and 170 where they end, many in Ironforge and Orgrimmar. They only fill what is missing; the quests' own data stays as it is.

## 2.4.0

- Fixed: on WoW Forever, about 750 quests had no rewards at all (none in Riverglades): their experience, money, items and reputation now show, from World of Tools: Database and Questie's database. Fewer than 80 quests are left with none.
- New: the quest helpers can be switched off one by one (Preferences, Tracker & Waypoints, under "Quest helpers"): the focus window, TomTom's arrow, the game's waypoint and the marker on the world map. With the focus window off, the focused quest still moves the waypoint; with TomTom's arrow off, the game's waypoint is used even with TomTom installed. "Quest helpers" still turns them all off at once.
- Fixed: with "Sync with Blizzard Quest Log" on, the main window could jump to another zone by itself. It followed every change of the quest log's selection, including the game's own (after a turn-in the log selects its first quest) and other addons'; now only your clicks on a quest in the log open it.
- Fixed: the Darkmoon Faire never showed in the Events section. All its quests are repeatable, and the side panel left out every entry with nothing to count in its progress bar; it now shows any entry with quests you can see.
- New: a double click on the main window's header bar minimizes or restores it, as the minimize button does.
- New: with Navegao!! installed (a separate sat-nav addon), the quest details' "Waypoint" becomes "Navigate" and clicking an objective in the focus window plans a route there (flights, boats, zeppelins and hearthstone included) instead of a straight-line waypoint; the right-click menu adds "Navigate" and "Add to route". The waypoints the focus window moves on its own stay as they were.
- New: right-click a quest and choose "Ignore" to put it aside for good (a profession's quests you will never do, for instance). An ignored quest leaves the progress bars (the entry's and the header's) and no longer counts as work left, so the bars can be filled without it; it stays in the tree and the lists, faded (struck through in the lists), and "Stop ignoring" brings it back. A new filter, "Hide ignored", takes them out of the views. A quest done anyway counts as done again.
- New: "Hide the focus window in combat" (Preferences, Tracker & Waypoints; off by default). The window hides when a fight starts, and comes back when it ends.
- New: "Clicking a quest in Questie's tracker opens it here" (Preferences, Tracker & Waypoints; off by default). A click on a quest in Questie's tracker (or "Show in Quest Log" in its menu) opens that quest in Completao!! instead of the game's quest log; quests Completao!! doesn't know still open in the quest log.
- New: about 120 more quests per client have a spot on the map for their objectives: items that are only sold (at a vendor in the quest's own zone when there is one there, so the thread for "Kodo Hide Bag" is in Thunder Bluff, not Booty Bay), items that come out of another item, the spots the quest database marks by hand ("Fish for Gaffer Jacks"), and around 50 of Forever's new quests ("The Restless Dead", "The Great Outdoors"...).
- Fixed: an objective found in several zones in equal measure now points to the one where the quest is given, not to an arbitrary one: "Investigate the Blue Recluse" (and, on TBC Anniversary, "The Binding") sent Stormwind's mages and warlocks to Undercity, and "The Great Outdoors" pointed to a campfire in Dun Morogh instead of the one by its giver.

## 2.3.0

- Fixed: a quest's objective in the details panel showed in English even on a translated client, while the description below it was already in that language; it now uses the client's own objective text (from the quest log) when the quest is in your log.
- New: `CompletaoAPI.AddLocale`, same as the addon's own `ns.AddLocale`, so a separate language-pack addon can add translations without touching Completao's files.
- Fixed: "No quests are saved." (the empty Saved Quests panel) had no translation in esES, frFR, itIT or ptBR; it showed in English even on those clients.
- New: a quest's title, objective and description, once the client has given them in your language, are remembered (per account, per locale) instead of asked for again every session — titles for any quest, objectives and descriptions for the ones you've had in your log at least once. `/completao cache` shows how many of each are cached and how much space they take.

## 2.2.0

- New: "Saved Quests", a side panel view below Tracked Quests for quests kept on purpose, in your log or not, to look up at any time. The quest details' "Open quest" button is now "Save" / "Unsave" (it works without the quest in the log, which is the point); "Open quest" stays in the right-click menu.
- Fixed: a chain's view and its pinned window only followed prerequisites inside the entry you opened it from, so a questline that runs from one zone into the next (or out into a dungeon) showed only its own piece. It now shows the chain whole, wherever its quests are registered.
- Fixed: Save / Unsave in the quest details didn't update the "Saved Quests" count in the side panel until you switched views; it now updates right away.

## 2.1.0

- New: "Pin" (next to "Back to all quests" in the chain view) puts the chain into its own small floating window, up to 5 at once, stacked and foldable one click at a time (an accordion: opening one folds whichever was open). It resizes, zooms and pans like the main tree, and its size and zoom are remembered. Saved between sessions. A quest in it focuses it (Focus window), same as the tracker.
- Fixed: zoomed out, the quest names in the tree were too small to read. Below 75 % each quest shows its name alone, bigger and on up to two lines (hover it for the rest).
- Fixed: on Russian, Korean and Chinese clients, quest and zone names showed as empty boxes in the new window; the text now uses the game's own font for the client's language.
- New: the focus window can use a parchment background instead of obsidian (Preferences, Tracker & Waypoints tab).
- Fixed: the focus window's parchment background had too little margin and too little contrast to read; its burnt rim is now thinner and the text sits further clear of it.
- Fixed: the focus window's title on parchment was still hard to read on grey or pale quests; it now darkens further.

## 2.0.0

- New: `/completao shots [entry id]` takes the screenshots of the CurseForge page by itself (main window, chain, details, full-screen tree, list, search, log, tracked, focus window, each preferences tab, minimap button, TomTom arrow and map marker); after a `/reload`, `node tools/shots.mjs` crops them into `images/screencaps/`.
- New: a whole new look for the main window ("Cartographic Codex"): dark obsidian with a fine gold frame, a header with the compass medallion, the title plate and your overall progress, and a side panel on burnt parchment.
- New: the side panel puts the four views first, each with a count (quests in the log, tracked, ready to turn in), and a filter box to find a zone, dungeon or class by name; every entry shows a thin bar of how much of it is done.
- New: a quest's details open in a drawer on the right, on parchment, so the table or the tree stays in sight beside it; its actions are plates with one word and an icon (Focus, Waypoint, Chain, Open, Map, Abandon), the full action in their tooltip.
- New: chain trees read top to bottom and draw each quest as a stone plate with a halo in its status color (the one in your log pulses); locked quests show a padlock and stay readable, and connections go gold where you have already been, with an arrow down into each quest. Zoom buttons and "Center on my current quest" sit in the tree's corner.
- New: a Tree | List switch next to the filters: List shows the entry's quests in a table (status, level, zone, distance, XP, rewards, sortable), handy for big zones; it is remembered per character.
- New: "Chains only" in the tree's filters hides the loose quests.
- New: a button in the tree's corner puts the tree on the whole screen, without the side panel or the list; again (or closing the window) puts it back.
- New: a tree smaller than the view is drawn in its middle, and dragging from a quest moves the view too (a click without moving still opens it).
- New: quests of a chain show a chain icon after their name, in the tables and in their details; a click on it opens that chain.
- Changed: the same filters in every view (the tree, the zone list, the search, the quest log, the tracked quests and the ones to turn in): the same options, in the same words ("Hide low level", "Hide completed"...) and the same meaning, plus the reward type and "only with item rewards", which were only in the search. Each view keeps its own (changing "Chains only" in one does not touch the others) unless "Same filters in every view" is ticked in the preferences (Profile / Data); "Show other faction" is always one for all. A line under the toolbar says which filters are on, and a click on it opens them.
- New: the quest log, tracked and to-turn-in tables have their own title box, which searches only that view; the zone list uses the toolbar's box, which only reaches that zone.
- Fixed: distances read in meters outside the US region (and in yards in it), as the game's waypoint and TomTom do, whatever the client's language; before, an English client in Europe read yards. A "Distance units" setting in the preferences (General) forces meters or yards.
- New: a quest that needs another one from a different zone or dungeon says so: its node reads "Requires: <quest>" in red, and its details list it in red as a link (with a chain icon) that opens that quest's tree. "The New Plague" now requires "A Recipe For Death (3/3)".
- New: picking a quest of a chain shows that chain alone, with its name in the title; "Back to all quests" returns to the whole tree.
- New: in a quest's details, where it starts and ends has a map pin to click instead of the coordinates.
- Changed: next to the quest drawer, the table hides its least needed columns (rewards, money, XP...) so quest titles stay readable.
- New: the focused quest window is lighter: no heavy border, its title bar (padlock, Auto, close) only shows with the mouse over it, an arrow and the distance point to the step the waypoint is on, a thin bar behind each objective shows how far along it is, and "Also here" folds away with a click.
- New: the preferences come in four tabs (General, Interface & Opacity, Tracker & Waypoints, Profile / Data) with filled sliders, and the maintenance buttons (reset window, zoom, filters; what's new) at the foot.
- New: the search table shows each quest's status icon, with a parchment header and alternate row shading.

## 1.9.2

- Fixed: on WoW Forever, since the game stopped giving the realm name, "Consolidate alts" left out the characters that had not logged in since, and could count the character you play, or an alt, twice ("Completed by" could name yourself). An unknown realm now goes with any: all your characters are together again, each once, from its newest copy.

## 1.9.1

- New: 132 more quests of WoW Forever, from the public quest databases as they are now, many of them in Orgrimmar, Ironforge, Feralas and The Hinterlands.
- Fixed: on WoW Forever, about 40 quests are listed in a better place (Mount Hyjal, Riverglades, Shen'dralas, Darkspear Islands, class quests and dungeons), and about 60 have their faction or race corrected. Names, levels, steps and the quests some need first are updated too.
- Data: a few small quest fixes for Classic Era and TBC Anniversary, and the rewards of more Forever quests.

## 1.9.0

- New: "Group by" in the Quest Log, Tracked Quests and Quests to Turn In views: the quests can be grouped by zone, level, status (ready to turn in or in progress) or section (dungeons, zones, class quests...). Inside each group they keep the order chosen in the table header, and the groups follow it too when it sorts by the same thing (by level, or by zone in "Where"). A click on a group folds or unfolds it. Each view remembers its own grouping.
- Fixed: the zones Forever adds have their entry in Zones with all their quests: Riverglades (it had none), Darkspear Islands, Shen'dralas and Mount Hyjal, and Zephras Isle now also has the quests the databases list for it. Zephras Isle shows once.
- Fixed: almost 300 quests of Forever that the databases file under no zone show in the zone of the NPC who gives them (or takes them in): more than a hundred in Mount Hyjal, and others in Riverglades, Shen'dralas, Azshara, Stranglethorn and more. The quests of The Shaper's Terrace show in Un'Goro Crater.

## 1.8.0

- Changed: "Account-wide" is no longer a filter of the tree but an addon-wide setting, "Consolidate alts": the on/off switch in the window's title bar. With it on, the whole addon looks at all your characters as one: what any of them has done counts as completed (also for the quests it unlocks), and the quests, class and race entries, professions and factions of all of them are shown. "Completed by" lists every character who did a quest, each in its class color. The quests too low or too high are still the ones of the character you play, and the Quest Log, Tracked Quests and Quests to Turn In views stay its own. Only the characters of the same realm go together (never a Hardcore one with a normal one). Each character is remembered once it logs in with this version, to know its race, faction and professions; the "Account-wide" setting carries over.
- Changed: the tree's filters (hide low level, too high, completed, repeatable, show other faction) are in a "Filters" drop-down next to the search box, which counts the ones that are on and, while any is, starts with "Clear filters". So are the options of "Search quests": include low level, too high and completed, only quests with item rewards and, under them, the reward type and subtype.
- Changed: "Hide repeatable" is now "Hide repeatable done": it only hides the repeatable quests you have already turned in once (recorded from this version on); the ones you have never done still show.
- Fixed: "Important Heirlooms" (The Hall of Thanes) shows for the Horde too; the databases had it as Alliance only. With "Consolidate alts" on, a quest another character has done always shows, whatever the data says of its faction, race or class.

## 1.7.0

- New: "Account-wide" filter, for alt players: the quests any of your characters has done count as completed in the trees, the progress and the search, with "Completed by <name>" in their tooltip and details. Each character is remembered once it logs in with this version. What the character itself can take still goes by its own quests.
- New: repeatable quests stand out: their title is blue in the trees, they carry an R in lists ("[30R]") and say "Repeatable" in their details. A new "Hide repeatable" filter puts them aside, and they no longer count in the progress (the game never marks them done).
- New: quests that are lost by taking another one first. A lead-in (like "Westbrook Garrison Needs Help!", gone once you take "Riverpaw Gnoll Bounty" from Deputy Rainer) and quests that exclude each other now warn you under "Careful" in their details and tooltip, also on the quest that would make the lead-in disappear. Once lost they show in red as "No longer available" and leave the progress.
- New: "Quest helpers" can be switched off (Preferences, shift-click on the minimap button, or `/completao helpers`) for those who quest without help and only want the lists of what is left: no focus window, waypoints, arrows or map markers pop up while questing. The main window and its buttons stay as they are.
- Data: the quests and rewards, as the public databases have them now.

## 1.6.5

- Changed: every library quest is under "Books" now, also the few that were under "Special" ("Greater Friend of the Library" and others).
- Data: the quests, as the public databases have them now.

## 1.6.4

- Data: the quests, as the public databases have them now.

## 1.6.3

- Data: the quests, as the public databases have them now.

## 1.6.2

- New: "Quests to Turn In" in the side panel, under "Tracked Quests": every quest in your log that is ready to turn in, tracked or not, nearest first, each with its turn-in under it.
- Data: the quests, as the public databases have them now.

## 1.6.1

- Fixed: the quest search slowed the game down, up to freezing it, above all while moving with the table open or sorting it by distance. The search table now only draws the rows in view (filled again as you scroll), walking only updates the distances, and the search no longer asks the game for the data of every quest it lists.

## 1.6.0

- New: a button in the focus window's title bar, beside the padlock, puts the focus back on the nearest tracked quest, as Auto in its right-click menu does.
- New: "Live focus" (Preferences, off by default): the focused quest changes by itself as you play, to whichever tracked quest has its next step nearest (the quests by the same spot stay listed under "Also here"). Another quest has to be clearly nearer to take the focus, nothing changes in combat, and a quest you focus by hand stays until you get to it.

## 1.5.2

- Fixed: on WoW Forever, "Completao has been blocked from an action only available to the Blizzard UI" when entering the game, followed by errors on the nameplates and action bars. The addon no longer writes to the game's quest log API, which tainted the game's own interface.

## 1.5.1

- Data: the quests, as the public databases have them now.

## 1.5.0-beta

- New: Classic Era support (`Completao_Vanilla.toc`), with the quests of the public databases for that client. Not yet tested in the game.
- New: TBC Anniversary support (`Completao_TBC.toc`): the Burning Crusade dungeons, raids and Eye of the Storm, Outland zones, Blood Elf and Draenei quests. Not yet tested in the game.
- Fixed: on Classic Era and TBC the quests with objectives that have no place in the data (herbs, items) now take the spot the game marks for them, so they show under "Also here" with the other quests of the same area (and "Also here" now reaches 320 yards instead of 150: a quest's spot is the middle of where it is done). `/completao here` says why each quest of the log does or doesn't.
- Changed: with nothing focused (after a turn-in, say), autofocus picks the nearest of the tracked quests, whether its next step is an objective or a turn-in. It used to prefer any objective to a turn-in, however much nearer.
- Fixed: a quest with no objectives (deliver a letter, speak to someone) counts as ready to turn in as soon as it is taken: the focus window shows its turn-in and puts the waypoint on who takes it, instead of an empty window with no waypoint.
- New: on Classic Era and TBC the addon keeps the list of tracked quests itself (a quest is tracked as you take it), in step with Questie's tracker when it is on. Track / Untrack in a quest's menu, and shift-click on a quest of the log does the same.
- Fixed: on Classic Era and TBC Anniversary quests had no rewards: their items, money and experience now show in the quest's details and the tree, and the search lists the reward types and finds quests by them. The experience is worked out as the server does and may differ a little from the game's.
- Changed: the addon is simply called Completao!! now (no longer "Completao!!: Forever"), ahead of support for other Classic clients.

## 1.4.3

- Data: the quests, as the public databases have them now.
- New: the quests of the books lying around the world (the ones you hand in to the librarians of Stormwind and Undercity) have a "Books" entry under Miscellaneous. They used to be in no entry at all.
- Fixed: the names of the entries under Events and Miscellaneous (Seasonal, Lunar Festival, Epic...) are now translated.

## 1.4.2

- Data: the rewards of a few more quests, as the public databases have them now.

## 1.4.1

- New: each quest box in the chain view also shows, at its bottom left, the money the quest gives and small icons of the items it gives (up to five, as many as fit; hover one to see the item), without making the boxes any bigger.
- Fixed: the quests of another class (a shaman quest for a hunter) no longer show up as available in the search.

## 1.4.0

- New: each quest box in the chain view shows the experience the quest gives, in its bottom-right corner, so you no longer have to open the quest and scroll down to read it. The boxes are a little taller to make room for it.

## 1.3.0

- New: the focus window now lists, under "Also here:", the other tracked quests with something to do near the step you are working on (the miniboss's quest and the 10 critters beside it), with their objectives. Clicking one sets the waypoint on it. When you are away from that spot it says "Also there:" instead, and switches by itself as you walk to or from it.
- New: a key to target the quest's creatures (Key Bindings, "Target quest creatures and turn-in NPCs"), and the preferences option "Tab targets quest creatures and turn-in NPCs first" (off by default) to use Tab for it. With no target and out of combat it targets by name the NPC who takes a quest that is ready to turn in once you are close to him, and otherwise the creatures of the unfinished objectives of the focused quest (the ones to kill, and the ones that drop the item asked for; also for the quests listed under "Also here:"). With a target, in combat, or with nothing to target around, it is the normal "target the nearest enemy". The game does not let addons change the target by themselves, so it takes a key press.
- The preferences window is wider and shorter: two columns, with the related options grouped under headings (general, main window, quest log, focus).

## 1.2.4

- Data: new quests and the rewards of more quests, as the public databases have them now.

## 1.2.3

- New: "Hide Blizzard's objective tracker" in the preferences (off by default). The game puts the tracker back on every login and reload; with the option on, it is hidden again each time.

## 1.2.2

- Data: new quests and the rewards of more quests, as the public databases have them now.

## 1.2.1

- Fix: the welcome windows of several addons no longer show their text, buttons and links through each other when they open together: each one opens in front, with all its content, and a click brings it forward.

## 1.2.0

- Fixed: a reward that the data lists both as a choice and as a fixed reward (Deviate Hides, for one) showed twice in the quest details, under "choose one" and again under "you will also receive". It now shows once, among the choices.
- New: "Untrack" in the right click menu of a quest that is on the objective tracker, to take it off without leaving the window.

## 1.1.1

- Fixed: no waypoint for the quests of Zephras Isle (and any other zone whose map id is past 2500).
- Fixed: quests that start or end at a world object or an item had no spot on the map; they now take the object's place, or where the item is found.
- Fixed: a quest ready to turn in with no turn-in spot in the data (a Craftsman's Writ, for one) now takes the place the game marks for it, so the focus window sets its waypoint.

## 1.1.0

- New: a click on the focus window opens the tracked quests with the details of the focused quest open under the table, as after a click on its row.
- Fixed: a quest opened from elsewhere (a search result, "View chain", another addon) is shown with its whole chain, lit with the green path, even when the filters (low level, too high, completed) would hide it. Touching a filter goes back to the normal view.
- New: a small public API for other addons, `CompletaoAPI` (`HasQuest(questID)`, `ShowQuest(questID)` opens the window on that quest).
  Fabrikao!! uses it for the "View Quest" button of the recipes that come from a quest.

## 1.0.7

- Data: rewards (gold, experience, reputation and items) of about 100 more quests, as the public databases have them now.

## 1.0.6

- Fixed: the window comes above the windows of the author's other addons when it is shown or clicked (it was drawn under their contents and looked see-through).
- Fixed: the welcome window is opaque, so when the welcome windows of several of the author's addons open together each one hides the previous one instead of showing through it.

## 1.0.5

- New: the welcome window links to the other addons of the same author, to copy and paste in a browser.
- New: the marker on the world map is now a navigation-style pin with the Completao icon in its head, like Fabrikao's,
  instead of the gold "!". The point of the pin is on the spot.

## 1.0.4

- New: inside a dungeon or raid, Autofocus only picks quests that are done in it, and the focus menu
  (right click) lists only those too.
- Data: about 100 new quests from the latest Forever patch, among them the Syndicate chain (Syndicate Sabotage,
  The Syndicate Sting...) and more shaman Call of Air quests.

## 1.0.3

- Fixed: with a lot of zoom, dragging the tree (or the scroll wheel) did not reach the right or bottom edge. The
  client limited the scroll to the unzoomed size of the tree; it now follows the zoom.

## 1.0.2

- New: in the focus window's right click menu, each quest shows its status icon: the "?" when it is ready to turn
  in, the "..." while it is still in progress.
- New: an Opacity slider in the preferences sets the window's opacity at rest, for those who find the trees hard
  to see. The fade while moving and in combat starts from it, never going above it.
- Fixed: the window's background was slightly see-through even at full opacity, so the game world showed behind the
  trees. It now has a solid background; the Opacity slider is what makes it see-through.

## 1.0.1

- Fix: the quest details always show the same buttons (Focus, Open quest, Waypoint, Show on map, View chain
  and the new Abandon quest). The ones that don't apply to the quest are greyed out instead of disappearing,
  such as View chain for a quest that is not in a chain. The right click menu has the same options in
  the same order, leaving out the ones that don't apply.
- New: the tables (search, quest log, tracked) have an XP column, sortable like Money. The quest details always
  list the experience, as 0 for a quest that gives none.

## 1.0.0

- First stable release: Completao!! is no longer labelled a beta.
- Data: updated to the latest Forever quest data. About 430 new quests, among them the class quest chains
  (Call of Earth/Fire/Water, Taming the Beast, Divine Grace, A Lesson in Divinity...), the Camping 101
  profession quests, the Great Cat Spirit druid quests and many new zone quests. Also "A Sealed Crate"
  and "An Unfortunate End".
- Data: changed quests follow Forever: levels, XP and rewards (reward items that became a choice, new reward
  items, the Craftsman's Writ turn-in item), class and faction restrictions, objective locations, and chain
  steps (e.g. the Desperate Prayer chain is renumbered).

## 0.10.0-beta

- New: right click on a quest, in a tree or in a table, opens a menu with what is usually done with it: Focus (or
  Stop focus), Open quest, Set waypoint, Show on map (or Show entrance), View chain (from a table) and Abandon quest.
  Right click no longer focuses the quest straight away.
- Fix: three quests (A Friend of the Family 7/8, For Further Study and Key to the City) showed page code
  at the end of their description. The text is clean now, and a test keeps generated quest text free of it.
- Fix: the scroll bar of the main view (the quest tree) is hidden when the tree fits, counting the zoom,
  and the tree and the quest details take the room it leaves instead of keeping a gap at the right.
  The same goes for the quest details text, the tables and the what's new window.

## 0.9.0-beta

- New: **Follow Blizzard's quest tracker** (Preferences, on by default): when you focus a quest in
  Blizzard's quest tracker or quest log, the focus window takes it too, and Autofocus leaves it
  be.
- New: **Focusing here also sets Blizzard's quest tracker** (Preferences, on by default): a quest
  you focus in Completao, or that Autofocus picks, becomes Blizzard's focused quest too.

## 0.8.0-beta

- New: the objectives of a quest in your log that the data has no place for (such as the new Forever quests)
  take the spot the game itself gives for the quest, the one the minimap shows: waypoint, distance and map pin
  work for them. It is one point per quest, and only while you carry it.
- Fix: the objective texts the game writes as "1/1 Raider's Bow" no longer show the count in front.

## 0.7.0-beta

- New: a right click on the minimap button opens the Preferences (its tooltip lists the clicks).
- Data: updated to the Forever beta update of October 1 (level cap 30). New quests, such as
  "Kyle's Gone Missing!" in Mulgore and the first quests of Excavation Site: Wetlands, the
  Dalaran dungeon and the new Wetlands, Hillsbrad, Duskwood and Thousand Needles zone quests.
- Data: changed quests follow Forever: levels and rewards (e.g. "Snowbound", "Chakuyak"),
  class and faction restrictions, and the turn-in NPCs of the Undercity quest chain.
- Fix: placeholder quests that Forever never shipped no longer show up in the lists.
- Excavation Site: Wetlands is now listed as levels 26-31.
- Changed: a right click on the focus window (or on one of its objectives) now opens a
  menu instead of jumping to the nearest quest: **Auto** (the nearest tracked quest, as
  before; the Autofocus setting is not touched) and, under it, your tracked quests by
  distance, nearest first, with their level in the difficulty color and the D (dungeon)
  or + (elite) mark. The focused one is ticked. A quest chosen from the menu stays
  focused when Autofocus is on. A click outside closes the menu.

## 0.6.0-beta

- New: French (`frFR`), German (`deDE`), Italian (`itIT`) and Brazilian
  Portuguese (`ptBR`) interface. The addon description is translated too.
- New: the names of dungeons and raids follow the client's language (the game's own
  names; a few that the game names differently are translated by the addon).
- New: a quest's objectives in the steps list use the game's text, in the client's language,
  when the game gives it (in the log, or out of it once the client has loaded the quest).
- Note: the translations are a first pass and may not be exact. Some names can't be
  obtained yet (e.g. the new Forever instances, and the quest objective texts and NPC names
  the game doesn't hand over), so those stay in English. Corrections are welcome on GitHub.

## 0.5.0-beta

- New: with Autofocus on, a quest you just accepted that is a direct turn-in
  (ready the moment you take it) takes the focus from a quest still in
  progress when its turn-in is nearer than what that quest needs next.
- Fix: the Preferences texts wrap inside the window instead of running out of it.
- New: a right click on the focus window (or on one of its objectives) moves
  the focus to the nearest other tracked quest, by what each needs next, with
  the waypoint. Autofocus leaves a quest chosen that way alone.
- New: **Hide empty or completed categories** (Preferences,
  off by default): the side panel leaves out the zones, dungeons and other
  entries where everything is done or nothing is available to you now (not
  done, your level, requirements met), and the categories left with none. The
  counts next to each category follow. The entry you are looking at stays
  until you leave it. What doesn't count as something to do:
  - holiday quests outside the events section: the ones also listed there (the
    Lunar Festival elders, level 60 but open from level 1, filed under their
    dungeons) and other event ones (Darkmoon Faire, the Gurubashi arena, the
    Ahn'Qiraj war effort, Commendation Signets, some of Forever's new seasonal
    quests);
  - the quests of a dungeon, raid or battleground when you are more than 10
    levels under its minimum (e.g. Alterac Valley's "Launch the Attack!");
  - a profession's quests (Fishing, Alchemy...) without that profession; the
    crafting writs need any crafting one;
  - the class and race entries that aren't yours (the panel lists them all to
    look at, but only your class and race have anything to do; with "Show
    other faction", the other faction's races too).

## 0.4.0-beta

- New: **focus window** -- right-click a quest in Tracked Quests (or press
  **Focus** in its details) to get a small floating window with its status
  icon, title and objectives with live progress ("Boars 0/5"); done objectives
  go grey and struck through, and once all are done they are replaced by
  "Turn in <quest> (<npc>)". The waypoint goes on the nearest objective left
  and follows you through the quest; when the quest is turned in or abandoned
  the window stays, saying no quest is focused and to click to choose
  another (its X closes it). It has a "Focused Quest" title bar, can be moved
  (the place is saved; reset with the other window positions) unless locked
  with the padlock at its top left, and clicking an objective sets the
  waypoint on it, while a click on the rest of it opens the main window on
  Tracked Quests. In combat it lets every click through.
- Fix: with a quest's details open under Search, Quest Log or Tracked Quests,
  the quest tree no longer shows through the table.
- New: **Autofocus tracked quests** (Preferences, off by default): the focus
  window picks its quest by itself, by how near each tracked quest's next step
  is (its nearest objective left, or its turn-in once ready):
  - with nothing focused (at login, after a turn-in or an abandon, or when a
    quest is accepted), the quest with the nearest objective; if no quest has an
    objective to do, the nearest turn-in;
  - with the focused quest ready to turn in, the tracked quest with the
    nearest objective or turn-in (its own included);
  - a quest still in progress keeps the focus, whatever you accept or however
    near the others are; one you focused by hand while already ready stays too.
  Quests whose distance can't be told (no known spot) are left out, and if none
  is left the window says "No quest focused" for you to click and choose.
  Closing the window or unfocusing by hand pauses it until you focus a quest.
- Fix: "hide too high" only hides quests you can't take yet (their minimum
  level is above yours). Quests with a high level but a low minimum, like a
  level 60 one you can pick up at level 10, are no longer hidden, nor drawn
  translucent in the tree.
- Fix: scroll bars (side panel, tree, tables, quest details, what's new) are
  hidden when there is nothing to scroll, instead of sitting there greyed out.
  When the side panel's list fits (for instance collapsed to its icons), the
  room its bar used goes to the main area, so the views sit closer to the
  buttons.
- Fix: on a flight path the main window no longer turns translucent or
  click-through "while moving": it stays as it is, to read on the trip.
- Change: with TomTom, a new waypoint replaces the one the addon set before
  instead of piling up.

## 0.3.0-beta

- New: **Tracked Quests** view under Quest Log, with the quests in your
  objective tracker; under each one its objectives with live progress (done
  ones checked, the next one in gold, only the turn-in once it is ready).
  Click an objective to set the waypoint on it -- the one in use is marked
  until the waypoint changes.
- New: clicking a quest in Search, Quest Log or Tracked Quests opens its
  details below the table, with a **View chain** button (for quests that are
  part of a chain) that takes you to its tree.
- New: a **Distance** column with the live distance to each quest's next
  step (meters, or yards in US/UK English clients); sort by it and the table
  re-sorts as you move.
- New: quest titles carry a `[level]` prefix, with `D` for dungeon quests and
  `+` for elite ones, and a status icon (ready / in progress) in the quest log
  and tracked views.
- New: **Sync with Blizzard Quest Log** -- besides opening and closing with
  the log, selecting a quest in it opens that quest (and its chain).
- New: click-through in combat and/or while moving (separate settings), and a
  separate window opacity in combat.
- New: the table's sort order is remembered, and going to Search, Quest Log
  or Tracked Quests collapses the sections.
- Fix: the game's quest log selection no longer loops back into the window.

## 0.2.0-beta

- New: **Battlegrounds**, **Events** and **Miscellaneous** sections, and quests
  for the raids; the generator moved to Forever's own quest database, so many
  quests that were missing before (or filed under the wrong dungeon) are now in.
- New: **Zones**, **Class Quests**, **Professions** and **Races** sections, so
  every quest that isn't tied to a dungeon or raid has a home too.
- New: quest steps -- each objective gets its own waypoint, with a dropdown to
  pick which one, and live progress next to it; **Show on map** and the
  waypoint buttons follow whichever step is selected.
- New: a check mark on quests that are ready to turn in, both in the tree and
  the quest log table.
- New: a dungeon-door badge on quests done inside an instance, and a dragon
  head badge on elite quests (recommended with a group), on the tree and in
  the quest panel and tooltip.
- New: the quest panel shows the recommended level next to the required one,
  and both are colored the way the game colors that level for your character.
- New: quest rewards (items, money, reputation) in the quest panel, and a long
  description at the end, read live from the quest log.
- New: global quest search and a Quest Log view, as a sortable table (name,
  level, zone, money) with a money column and an items-only filter; the whole
  window layout is responsive to its size.
- New: tree filters -- title search, and hiding low level, too high or
  completed chains; the chain of the selected quest is highlighted, the rest
  dimmed.
- New: a Preferences window: per-character or shared settings, opening the
  window together with the quest log, always opening on the quest log (or
  remembering where you left it), and key bindings.
- New: the window and its trees redraw as you level up, accept, abandon or
  turn in a quest, so they never go stale.
- Fix: quests only ever done inside a dungeon aren't marked as such if the
  particular quest never sends you in; "too high" also catches quests the
  game itself would show in red; several map coordinates fixed, including a
  wrong pond for "Altered Beings".

## 0.1.0-beta

First version.

- New: the window uses the same portrait frame as Embolsao, with the addon's
  icon, and its title shows the version.

- New: a window (`/completao`, `/cpl` or the minimap button) with a
  collapsible **Dungeons** and **Raids** side panel. Every entry shows its level
  range, how many of its quests you have done, and a NEW tag for what Forever
  adds.
- New: each dungeon or raid draws its quests as a chain tree, left to right by
  prerequisite. Colors show completed, in progress, available and locked
  quests, and only your faction's quests appear. Drag the background to pan.
- New: click a quest for its panel: requirements (met in green, missing in red),
  objective, description, and who starts and ends it with zone and coordinates.
  The panel can be maximized over the whole tree.
- New: **Waypoint: start / turn-in** buttons set a TomTom waypoint (or the game's
  own waypoint without TomTom).
- New: **Show on map** opens the world map on the quest giver and marks the spot
  with a bouncing gold "!". If nobody is known to hand the quest out -- it
  starts inside the instance -- it becomes **Show entrance** and points at the
  door of the dungeon.
- New: **Open quest** opens the quest log on a quest you have accepted.
- New: the window can be moved and resized; its position, size, open section
  and selected dungeon are remembered per character.
- New: minimap button (click to open, drag to move; `/completao minimap` hides
  it) and an icon in the AddOns list.
- New: English and Spanish (`esES`/`esMX`) interface.
- Data: every Classic dungeon has its quests, generated from Questie's
  database; of Forever's new instances The Hall of Thanes and Ruins of
  Lordaeron have theirs, from public quest databases. The other new dungeons and
  the new raids are empty until their quests are published.
