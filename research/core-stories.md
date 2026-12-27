# How games give a sandbox a randomly drawn core story

Research for [#234](https://github.com/pkopczynski/lunar-lander/issues/234), under the map [#233 Core stories](https://github.com/pkopczynski/lunar-lander/issues/233). The question: how do sandbox and trading games give each run or career a story of its own, with a cast and a voice, without a scripted arc? Four parts: how the story is drawn, how it shows itself, how it colours random events, and how it changes the rules late in a run. The game it feeds has short sessions, a hand-written Event pool with Rumours and Follow-ups, News, Debt notices, and a Career saved in one JSON file.

Researched 2026-12-27. Each section names its sources and how far to trust them.

## Source reliability

| Game | Source | Trust |
|---|---|---|
| RimWorld | The game's own storyteller definitions, `Core/Defs/Storyteller/Storytellers.xml`, as copied into the [RimTrans repo](https://github.com/RimWorld-zh/RimTrans/blob/master/Core/Defs/Storyteller/Storytellers.xml) (last pushed Dec 2022, so about version 1.4); the English storyteller texts in Ludeon's own [RimWorld-ru translation repo](https://github.com/Ludeon/RimWorld-ru/blob/master/Core/DefInjected/StorytellerDef/Storytellers.xml) | High: shipped data. The RimTrans copy is third-party, but its texts match Ludeon's repo |
| RimWorld | Tynan Sylvester quoted in [Rock Paper Shotgun, 2016](https://www.rockpapershotgun.com/2016/08/12/how-rimworld-generates-great-stories) | Medium-high: the developer's own words, chosen by a journalist |
| RimWorld | [RimWorld Wiki, AI Storytellers](https://rimworldwiki.com/wiki/AI_Storytellers) | Medium: community wiki. Used only where it agrees with the defs |
| FTL | The game's `data/sector_data.xml`, as copied into a [third-party repo](https://github.com/andrewzhurov/brawl-haus/blob/master/resources/public/ftl-assets/data/sector_data.xml) (Advanced Edition era) | Medium-high: shipped data with the developers' own comments, but a copy someone else hosts |
| FTL | [GDC 2013 postmortem write-up](https://www.gamedeveloper.com/design/designing-without-a-pitch---an-em-ftl-em-postmortem) | High for intent, but it says nothing about events or sectors |
| Stellaris | Paradox dev diaries, read in full from Paradox's own Steam announcements ([Steam news API, app 281990](https://api.steampowered.com/ISteamNews/GetNewsForApp/v2/?appid=281990)): #30 *Late Game Crises* (Henrik Fåhraeus, 18 Apr 2016), #155 *Origins* (26 Sep 2019); #160 *Origins Full Reveal* via [devtrackers](https://devtrackers.gg/stellaris/p/b5b0e971-dev-diary-160-origins-full-reveal) | High for intent at the time of writing; Paradox has changed crises since, and the official wiki refused automated fetches |
| Sunless Sea | Failbetter's [game page](https://www.failbettergames.com/games/sunless-sea), [content-update notes](https://www.failbettergames.com/sunless-sea-content-updates) and [Designing in the open, part 1](https://www.failbettergames.com/news/designing-in-the-open-part-1-maiden-voyage) (that post is about *Sunless Skies*) | High, but brief: none of them describes the ambition picker in detail. The fan wiki refused automated fetches |
| Fallen London (storylets) | Failbetter, [Echo Bazaar narrative structures, part two](https://www.failbettergames.com/news/echo-bazaar-narrative-structures-part-two); Emily Short (who wrote for Failbetter), [Beyond branching](https://emshort.blog/2016/04/12/beyond-branching-quality-based-and-salience-based-narrative-structures/) (2016) and [Storylets: you want them](https://emshort.blog/2019/11/29/storylets-you-want-them/) (2019) | High: the studio, and a practitioner who coined some of the terms |
| Caves of Qud | [Official Caves of Qud wiki, Sultan history](https://wiki.cavesofqud.com/wiki/Sultan_history); Grinblat & Bucklew, [*Subverting Historical Cause & Effect*](https://pcgworkshop.com/archive/grinblat2017subverting.pdf) (FDG 2017, title and abstract only: the PDF couldn't be read here) | Medium-high: the wiki is community-written but documents the generator closely |
| Starsector | Fractal Softworks blog, [Colony Crises](https://fractalsoftworks.com/2023/11/24/colony-crises/) (24 Nov 2023), seen only through search excerpts (the site refused automated fetches); [Starsector wiki, Colony threats](https://starsector.wiki.gg/wiki/Colony_threats) | Medium: the developer's post was not read in full; the wiki marks itself current to 0.98a |
| Wildermyth | The developers' [official wiki, Event Types](https://wildermyth.com/wiki/Event_Types) (a modding reference) | High for how events are picked |
| Elite Dangerous | Frontier, [Powerplay 2.0 Q&A](https://www.elitedangerous.com/en-US/news/powerplay-20-qa) and [Ascendancy update notes](https://www.elitedangerous.com/update-notes/4-0-19-0), seen through search excerpts | Medium: official, but only excerpts were read |

Not covered: Weird West and roguelite run modifiers (Hades' Pact, Slay the Spire's Ascension). Neither turned up a primary source on story in the time spent, and both tune difficulty rather than story.

## 1. RimWorld: a storyteller is a character who owns the event schedule

**How it's drawn.** Not drawn: the player picks one of three storytellers at game start. Each is a `StorytellerDef` with a name, a portrait (`portraitLarge`, `portraitTiny`) and a one-paragraph description ([Storytellers.xml](https://github.com/RimWorld-zh/RimTrans/blob/master/Core/Defs/Storyteller/Storytellers.xml)). The community wiki adds that you can switch storytellers mid-game without penalty ([wiki](https://rimworldwiki.com/wiki/AI_Storytellers)).

**How it shows itself.** As a face and a voice in its description, written as a person with intentions ([Ludeon's English strings](https://github.com/Ludeon/RimWorld-ru/blob/master/Core/DefInjected/StorytellerDef/Storytellers.xml)):

- Cassandra "creates story events on a classic increasing curve of challenge and tension. She'll push you with dangerous events, then give breathing room, then come back to push once more."
- Phoebe "gives lots of time between disasters to build your colony. But beware - at high difficulties, she'll hit as hard as anyone."
- Randy "doesn't follow rules. … he doesn't care if they make a story of triumph or utter hopelessness. It's all drama to him", with a warning that he "will sometimes send extremely difficult or unfair groups of events at you."

After the start screen the storyteller never speaks again. The personality lives in the rhythm of events, and the player reads intent into it. Sylvester calls this apophenia: "players extract more story meaning from a game event" than the mechanics hold, and "just two lines of code choosing a random thought creates a reason, a connection" ([RPS](https://www.rockpapershotgun.com/2016/08/12/how-rimworld-generates-great-stories)).

**How it colours events.** All three draw from the same incident pool. They differ only in a few numbers over the shared categories ([Storytellers.xml](https://github.com/RimWorld-zh/RimTrans/blob/master/Core/Defs/Storyteller/Storytellers.xml)):

- Cassandra: big threats on an on/off cycle, `onDays 4.6`, `offDays 6.0`, 1–2 incidents per on-phase, none before day 11.
- Phoebe: the same cycle stretched to `onDays 8.0`, `offDays 8.0`, exactly one incident, none before day 13.
- Randy: no cycle. A `RandomMain` comp rolls about one incident a day (`mtbDays 1.00`) by category weights (`Misc 5.2`, `ThreatBig 1.0`, `ThreatSmall 0.7` …), scales each by a random `0.5~1.5`, and forces a big threat at least every 13 days.

The shared base def adds a curve that softens threats early (`pointsFactorFromDaysPassed`: ×0.70 at day 10, ×1.00 by day 40) and an "adaptation" score that drops when colonists are lost or downed and raises threats while the colony does well (`pointsFactorFromAdaptDays`: ×0.4 to ×1.6).

**Late in a run.** No rule changes. Pressure scales with time and wealth instead (the curves above).

**Caution.** A Hacker News commenter (not Sylvester, low trust) argues that the storyteller throws random events with no deeper connection to the other systems ([thread](https://yahnd.com/theater/r/youtube/VdqhHKjepiE/)). That is the risk of a personality that only sets the pacing.

## 2. FTL: the sector sets which events can happen

**How it's drawn.** The map of sectors is random. A sector is one of four types (Civilian, Hostile, Nebula, Unknown), and each type holds a list of sector descriptions: Hostile holds `REBEL_SECTOR`, `PIRATE_SECTOR`, `MANTIS_SECTOR`, `MANTIS_HOME`, `ROCK_SECTOR` … ([sector_data.xml](https://github.com/andrewzhurov/brawl-haus/blob/master/resources/public/ftl-assets/data/sector_data.xml)). Descriptions carry `minSector` (Engi home not before sector 2, Rock home not before 4) and `unique="true"` (at most once a run).

**How it shows itself.** By name, by music track (`<trackList>`: Mantis sectors play `mantis`, `debris`, `void`), and by who you meet.

**How it colours events.** Each sector description is a recipe of event lists with a min and max count. A generic sector draws `STORE` 1–2, `NEUTRAL_CIVILIAN` 2–4, `HOSTILE_CIVILIAN` 4–6 and so on. A Mantis sector swaps the same slots for its own variants, `STORE_MANTIS`, `NOTHING_MANTIS`, `DISTRESS_BEACON_MANTIS`, `HOSTILE_MANTIS` 6–7, `NEUTRAL_MANTIS` 6–7, while still pulling generic `ITEMS`. Each sector also sets how rare each crew race is in stores (`<rarityList>`). A homeworld adds a one-off chain, such as `ENGI_UNLOCK_1` (×1) in `ENGI_HOME` ([sector_data.xml](https://github.com/andrewzhurov/brawl-haus/blob/master/resources/public/ftl-assets/data/sector_data.xml)).

So the "cast" is a faction, and it shows up by replacing generic slots with its own variants of the same kinds of event, keeping the run's structure intact.

**Late in a run.** The last sector is a different place with different rules: `FINAL` (`minSector="7"`, unique, its own `laststand` track) has only `STORE` ×1, `BOSS_REPAIR_STATION` ×3, `BOSS_HOSTILE` ×6 and `BOSS_NEUTRAL` 7–10 ([sector_data.xml](https://github.com/andrewzhurov/brawl-haus/blob/master/resources/public/ftl-assets/data/sector_data.xml)). A late-game change in FTL means a new event list, not a new system.

## 3. Stellaris: origins are a fixed background, crises are a random late threat

**Origins: a background, chosen.** "Origins is a new feature that is very similar to Civics, and will now represent your empire's background. An empire can only select one Origin, and an Origin cannot be changed." Paradox says they "facilitate a lot more player stories and player fantasies" ([DD #155](https://api.steampowered.com/ISteamNews/GetNewsForApp/v2/?appid=281990)). Some set up a story with a deadline built into the background: in Doomsday, "your homeworld is doomed and it will explode after 64 years, so you need to find a new home for your species". In Lost Colony, "another empire with the same species as you will exist somewhere in the galaxy" ([DD #160](https://devtrackers.gg/stellaris/p/b5b0e971-dev-diary-160-origins-full-reveal)). The player picks the origin, so it isn't a draw, but it shows how one fixed background can plant a story event far into the run.

**Crises: random, late, and on purpose.** Dev diary #30 states the intent ([DD #30](https://api.steampowered.com/ISteamNews/GetNewsForApp/v2/?appid=281990)):

- Why: to keep the game "interesting and challenging past that crucial point when you often tend to lose interest in most strategy games and feel that you've already won", through "random occurrences that can upset your plans even at a very late stage."
- How often: "you will usually see one of the possible late game crises every time you play, but the chances increase the longer it takes you to win. However, it's very rare to see more than one in the same game."
- What it brings: threats "can offer opportunities as well as posing an enormous danger", for example "it might be possible to reverse engineer some really unique technologies from these galactic threats".
- What it's tied to: one crisis grows from the player's own choices. Using "risky" technologies like Robot Workers raises the odds of a machine uprising: "the more sentient Robot Pops there are in the galaxy, the higher the risk".

Patterns: one crisis per game, drawn late and at random. Its odds rise with time and with the player's own risky choices. It changes the rules (new enemies, new technologies), and it brings opportunity as well as threat. Each crisis has its own cast and look: forum readers of the diary point out portraits and ships unique to crisis races (Paradox forum, low trust).

## 4. Sunless Sea and Fallen London: an ambition, and storylets that remember

**Ambitions.** The captain's "life's ambition: be it wealth, fame, or the quest for your father's bones" is the run's goal ([game page](https://www.failbettergames.com/games/sunless-sea)). It is chosen at character creation (VICE's launch review lists the three: exploring and writing a book, finding the father's remains, getting rich; [VICE](https://www.vice.com/en/article/sunless-sea-is-the-first-essential-video-game-of-2015-214)). Failbetter's notes add:

- Father's Bones is "a more story-rich way to win the game", and "different background choices will give different stories and endings" ([content updates](https://www.failbettergames.com/sunless-sea-content-updates), 29 Dec 2014).
- Two ambitions can't be chosen at all. Kingdom is found in play ("you don't need to select it at game start"), and Exaltation "cannot be selected at game start, only found in-game" and "will cost your captains' lineage dearly" ([content updates](https://www.failbettergames.com/sunless-sea-content-updates), Feb 2015).

So a story can be something the player discovers during the run rather than a menu choice. And a background changes which version of an ambition's story they get.

**Legacies.** Consequences carry over from one captain to the next ("Pass on resources from one generation to the next", [game page](https://www.failbettergames.com/games/sunless-sea)). In *Sunless Skies* a Legacy is meant to "carry consequence from one generation to the next" ([Designing in the open](https://www.failbettergames.com/news/designing-in-the-open-part-1-maiden-voyage)).

**Storylets keep it consistent.** Failbetter's structure: storylets are "discrete chunks of narrative that can be played in any order", "every object in EB is a quality", and "qualities *tell storylets what to do*". A "questicle" is "a series of connected storylets controlled by a quality" ([Narrative structures, part two](https://www.failbettergames.com/news/echo-bazaar-narrative-structures-part-two)). Emily Short's summary: a storylet is a piece of content, "prerequisites that determine when the content can play", and "effects on the world state that result after the content has played"; to track a story, "give yourself a progress stat or quality to count how far you are through the story" ([Storylets](https://emshort.blog/2019/11/29/storylets-you-want-them/)). Storylets "can be extended after they've been written" (same).

Her warnings: content "tends to be uninteresting until there are a fair number of storylets in the database". Salience-picked content ("pick a bit of content out of a large pool" that best fits the moment) can land a weak ending unless the selection is weighted toward the dramatic arc ([Beyond branching](https://emshort.blog/2016/04/12/beyond-branching-quality-based-and-salience-based-narrative-structures/)). And storylet stories that branch "without ever recombining" explode combinatorially ([Storylets](https://emshort.blog/2019/11/29/storylets-you-want-them/)).

## 5. Caves of Qud: a generated history, revealed in fragments

At world generation, Qud writes the lives of five sultans: each gets an origin, eight life events drawn from 17 types, extra events to make sure they become sultan and touch every region of their period, and a death. A sixth sultan, Resheph, is "a guaranteed sultan who appears in every playthrough and always has the same fixed events" ([Sultan history](https://wiki.cavesofqud.com/wiki/Sultan_history)).

The player never sees it all at once. Histories are secrets that fill a Journal section as they're found: at shrines, on engraved objects, traded in the Water Ritual, by divining trash. The same event can turn up in two tones: "gospel" accounts, and tomb inscriptions that tell it "in a more praising tone and sometimes vary in detail". The generated history also leaves things in the world: relics, renamed places, and a "recover relic" quest ([Sultan history](https://wiki.cavesofqud.com/wiki/Sultan_history)).

Patterns: a fixed hand-written spine (Resheph) with generated variation around it. The story is revealed piece by piece, so learning it is part of play. One event can be told in different voices.

## 6. Starsector: crises tied to what the player does, resolved into permanent rules

Starsector 0.97 turned "Hostile Activity" into **Colony Crises**. Each major faction has a crisis with its own trigger; some can be averted by a deal or by disrupting the faction's military, and after each crisis the timer resets to a random value ([Fractal Softworks blog](https://fractalsoftworks.com/2023/11/24/colony-crises/), seen through search excerpts). The wiki adds the mechanics ([Colony threats](https://starsector.wiki.gg/wiki/Colony_threats), medium trust):

- **Build-up:** a colony that meets a crisis's criteria builds points over time. At 500 "an aggressive faction will start preparing their attack", and at 600 the attack begins. Most threats wait until a colony reaches size 4.
- **Triggers come from the player's own play.** The Hegemony reacts to AI core use, Tri-Tachyon to competition in commodities, the Sindrian Diktat to competition in fuel, the Persean League to colony size.
- **Resolving one changes the rules for good:** "unfettered use of AI" (Hegemony), +25% fuel export income (Diktat), a trade agreement that raises Accessibility (Tri-Tachyon), Piracy Respite on all colonies (pirates, after a fight or a deal with a named pirate lord, Jorien Kanta).

Patterns: the story's late chapter is triggered by the player's success, foreshadowed by a visible build-up, and resolved by force *or* by a deal with a named character. Its outcome is a lasting rule change, not an ending.

## 7. Wildermyth and Elite Dangerous, briefly

- **Wildermyth** picks events by situation and fit: it "searches the database of events for all the stories that could fit the situation" and picks one at random. Events have roles (Hero, Foes, Hook…) that it casts from the party, and relationship quests centre on a "hook", a personality trait written by earlier events ([Event Types](https://wildermyth.com/wiki/Event_Types)). Its designer describes a hand-made central story with procedural events around it ([GDC 2022 session, abstract](https://gdcvault.com/play/1027614/Independent-Games-Summit-Session-Getting)).
- **Elite Dangerous** gives its factions faces through Powerplay: the player pledges to a named Power, and each Power offers "distinct perks for your support" (Felicia Winters raises salvage payouts in her systems), with ships of that Power showing up in its space ([Ascendancy notes](https://www.elitedangerous.com/update-notes/4-0-19-0); [Powerplay 2.0 Q&A](https://www.elitedangerous.com/en-US/news/powerplay-20-qa)). The faction is chosen and can be left, so it is a side the player takes, not a drawn story.

## Patterns across the games

1. **A character owns the event schedule** (RimWorld). The same event pool, run by three named personalities with different numbers, reads as three different stories.
2. **The faction swaps its own variants into generic slots** (FTL). A Mantis sector keeps the shape of a sector (a store, quiet beacons, distress calls, fights) but fills each slot with a Mantis version, so a run's structure stays the same while its cast changes.
3. **One late threat per game, drawn at random, odds rising with time** (Stellaris crises). It shakes up a game that feels won, brings opportunity as well as danger, and is "very rare" to repeat in a game.
4. **The background plants a story far ahead** (Stellaris origins: Doomsday's 64-year fuse; Lost Colony's kin empire). One fixed choice at the start sets up a later event.
5. **Some stories are found, not chosen** (Sunless Sea's hidden ambitions; Qud's histories revealed shard by shard). Learning the story is part of play.
6. **Qualities and prerequisites keep it consistent** (Fallen London storylets). Each piece of story checks the state, then changes it, so later pieces can't contradict earlier ones and can call back to them.
7. **Late crises grow from the player's success and resolve into a permanent rule** (Starsector colony crises), with a visible build-up and a choice between fighting and dealing with a named character.
8. **A fixed hand-written spine plus random variation** (Qud's Resheph, Wildermyth's central story): the guaranteed part carries the meaning, the random part makes each run different.

## What this suggests for our game

Initial assumptions for the spec, to be tuned by playtesting. They respect the map's standing rules: the story is random, never chosen, and one per Career; early play is the same for every story.

1. **Four Core stories at first, one per voice:** a mafia-like syndicate, a passive-aggressive corporation, a dry bank and an AGI lender. Each is a hand-written bundle: a creditor (the name behind the Credit limit), a fixed cast of 2–3 named characters, a voice (Debt notice texts and a News byline style), 4–6 own Event pool entries, weights on the shared entries, and one late-game rule. A few deep stories beat many thin ones (Stellaris has a handful of crises, RimWorld three storytellers), and a hand-written cast, like Qud's Resheph, suits a pool this size better than generated names.
2. **Drawn uniformly at New career, and not the same as the last Career if the game can tell** (Stellaris: "very rare to see more than one"; variety between Careers is the point). Save the story's id with the Career. An older save gets one drawn on load, with story progress at zero, which fits the planned save-version bump and migration (ADR 0011).
3. **Revealed in two layers.** The voice is known from the start: New career opens with a short note in the story's voice from the creditor behind the Credit limit, much as RimWorld shows the storyteller's face and blurb at the start. The plot is found in play: what the creditor wants comes out through its Rumours, News and Debt notices over the Career (Qud's fragments, Sunless Sea's hidden ambitions). The player always knows *who*, and learns *what* by playing.
4. **Market events: swap variants into slots, weight the shared pool, keep the structure.** Like FTL's `STORE_MANTIS` in a `STORE` slot, each story's entries are variants of the shared kinds (a Rumour → event → Follow-up chain, a glut, a shortage) that name the cast. The shared entries stay drawable for every story, so early markets behave the same, and a story only multiplies their weights, as RimWorld's `categoryWeights` do (say ×0.5–×2: the syndicate makes strikes likelier, the AGI solar storms). Keep the existing draw rules: no two events on the same Place and Commodity, never the last entry drawn.
5. **Debt notices: same facts and rules, the story's words.** The amount, the deadline, Confiscation at 50% and Bankruptcy stay identical for every story: only the text, the signature and perhaps an accent colour change. Each stage (first notice, Confiscation, Bankruptcy, the BANKRUPT screen) gets one template per story with the same slots (`€55 000`, `10 H`). Origins in Stellaris are the model: a different story on the same mechanics. Unequal debt rules would make the draw feel unfair.
6. **Consistency through a few saved story qualities, storylet-style.** Save with the Career: the story id, a story stage (0–3), and a set of flags for story events that have fired (and cast states, such as an arrested director). Each story entry has prerequisites (stage ≥ n, flag set or not set) and effects (set a flag, advance the stage), as storylets do (Short: content, prerequisites, effects). That stops contradictions ("director arrested", then "director opens new fab") and lets later texts, including Debt notices, call back to what happened ("after the smelter business, we expected better of you"). Keep the chains short and converging, never branching trees (Short's warning about combinatorial explosion).
7. **What "late game" means: a stage the story reaches, from Career time and the player's success, with a visible build-up.** Advance the stage when both a minimum of Market time has passed and a progress measure is met (net worth or fleet size), like RimWorld's day gates and Starsector's points thresholds. Announce the late stage with a Rumour first (Starsector's "preparing their attack" at 500 before 600). Stellaris's odds rise "the longer it takes you to win": a Career doing well should reach it, not one stuck in debt.
8. **Late-game rules: one per story, an opportunity with a price, that leaves a lasting change.** Following Stellaris ("opportunities as well as … danger") and Starsector (resolutions grant permanent perks):
   - **Syndicate:** a very expensive contraband Commodity that only it buys or sells, with a Confiscation risk on arrival.
   - **Corporation:** a set of exclusive supply Contracts with penalties for missing them.
   - **Bank:** a new credit tier, or bonds that pay out over time, with tighter Debt clock terms.
   - **AGI lender:** a special ship, or AGI cores worth a fortune that the AGI wants back.

   Each ends in a resolution (the contract fulfilled, the debt bought out, the AGI appeased) that changes one rule for the rest of the Career, and the Career carries on. Whether a resolution also counts as an *ending* is the map's open question. The patterns here argue for a lasting change over a game-over.
9. **Avoid:**
   - Letting the player choose or reroll the story (Stellaris origins and Sunless Sea ambitions are chosen; the map rules that out).
   - Changing early-game rules or debt mechanics by story.
   - Randy-style unpaced late shocks with no warning: every late-stage event gets a Rumour first.
   - A voice that is only text: pure flavour falls flat (the RimWorld critique), so tie each story to prices and one rule.
   - Generated cast names, or stories too big to write well with four of them.
   - Branching story trees.
   - Story text that ignores what already happened: check the flags.
