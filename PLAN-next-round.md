# HackerManye: Zero Trace — next round plan (updated 2026-12-01 late)

Source: `H:\Documents\Obsidian Notes\Game Modding\Mod ideas- hackermanye.md`.
**User decision (2026-12-01): build all 3 tiers, one session per tier, in order.** Tier 1 and Tier 2 are required for the contest; Tier 3 may slip to a post-contest update if needed.
Dates: contest deadline Dec 13 23:59 UTC; aim to upload Tier 1+2 by Dec 9 (moderation takes days). The Dec 2 ModKit/game update may need a re-check of the 14 existing hacks first.

## Already in the mod (14 hacks before Tier 1; 21 after)
Overload Device, Bypass Lock, Lock Down, Hack Register, Hijack Car, Remote Drive, Skim Funds, Wipe My Record, Plant Evidence, Plant Messages, Get Fired, Pay Raise, Pay Cut, Ruin Visit. Trace = vanilla Crime_Hacking (cool-down, report at 100, police arrest). Toasts start with `[ZERO TRACE]`.

## Session 1 — Tier 1: game systems (Lua + data)   ~Dec 2–4
| # | Feature | How |
|---|---|---|
| 0 | Re-check after the Dec 2 update | Load Modtest, smoke-test the 14 hacks, confirm the new toast prefix shows. |
| 1 | **Hacker rank + street cred** (rank 1–10) | Lua state saved with `on_savegame`/`on_loadgame`. XP for clean hacks and contracts. A hacking arrest costs 1 rank and some cred. Rank raises payouts and unlocks the riskier hacks. Keep the state in one module with a small read API, because the Tier 2 app will display it. |
| 2 | **Dark Net contracts** | Procedural 1–3 step jobs built from our own hacks against real nearby targets (e.g. "Get <Zoi> fired at <bakery>", "Skim the register at <shop>", "Frame <Zoi>"). Pay and step count scale with rank. Until Tier 2, a phone option "Check Contracts" plus toasts is the interface. |
| 3 | **Risk scaling** | Heat: many hacks in a short time multiply trace. Government hacks (Wipe, Plant Evidence, Court) only work near the police station or courthouse lot and can fail (no fail chance at max rank). A fail means a trace spike. |
| 4 | **New hacks** | Blackmail (talk: they pay, relationship drops). Frame for Cheating (fake text to their partner). Tip Off Police (after Plant Evidence). Camera Feed (CCTV01: report what nearby Zois are doing, fewer witnesses for a while). Court Records and School Grades: research the API first; drop them if there's no hook. |
| 5 | **"I'm in the mainframe..." line** | Shown when a big hack starts. |
| 6 | **Compatibility pass** | ZoiWorks Organized Crime / Protect & Serve, Car Steal Balance: confirm no shared overrides (we only Append and use events); note Hijack Car's vanilla Crime_Stealing; list it in the description. |

### Session 1 status (2026-12-02) — built, verified and packaged. Tier 2 bridge messages `zt_state_req` / `zt_contract` are in (see HANDOFF "RESUME HERE")
| # | Status |
|---|---|
| 0 | Dec 2 update **not out yet** (build from Nov 9). On the current build: `[ZERO TRACE]` prefix confirmed; Skim, Wipe, Lock Down, Hack Register re-run. **Redo the full smoke test (now 21 hacks) after the update.** |
| 1 | Done, verified. `B2/ZeroTraceRank.lua`, read API `Rank.get/toJson/summary`. `on_savegame`/`on_loadgame` never fire in this build, so XP/cred/counters are saved as entity tags (verified across a menu save + reload). Heat and the running job are not saved. |
| 2 | Done, verified (offer, status, drop, steps, JOB COMPLETE payout). Phone option "Check Contracts". |
| 3 | Done, verified (heat x1.12/x1.38; gov hacks on or within 25 m of police station / court / city hall; firewall fail spike; fail chance 45% → 0% at rank 10). |
| 4 | Blackmail, Frame for Cheating, Tip Off Police, Tap Camera Feed: done, verified. **Court Records → "Seal Court Records"** (drops open charges + pending sentence): verified on charges. **School Grades → "Hack School Grades"** (+30 exam prep per household student): only the "no students" path verified. |
| 5 | Done, verified (speech bubble over the hacker). |
| 6 | Done: every patch is an Append, Lua uses only events + Zoi bindings (no overrides). ZoiWorks mods exist on Nexus but weren't installed/tested together; Car Steal Balance not found online. Description says so. |

## Session 2 — Tier 2: the HackerManye phone app (UI Mod)   ~Dec 5–7
**Must live inside the native phone and work with inZOI Smartphone Extended** (Nexus 1756, by UrbanZoi). That mod has no API: it pages the native home-screen grid, so apps that place their icon *in* the native phone get pages for free. Apps that draw an overlay icon (ZashApp) show on every page; avoid that.
- **RESOLVED (see `TIER2-phone-findings.md`):** in-phone apps are B1 Lua building native UMG widgets and adding the icon to the phone's `B1WrapBox_App_Middle` grid. It is not a UI Mod; the notes below about UI Mods are superseded.
- (Old note) Phone apps are Lua + a UI Mod (Zoigram ships `lua/` + `ui/` folders). The ModKit and official docs only name a `ui_injection` trigger ("game requests UI injection at a known spot... only when the slot contract is known"). **The phone slot contract is undocumented.**
- **Step 1 (prerequisite):** read the `ui/` folder of a working phone-app mod to learn the slot name and manifest fields. Candidates: Zoigram (Nexus 1474), Dreami (Nexus 1534), OnlyZois, Street Dealer. The user downloads one; we read it (we don't run it). Then test with Smartphone Extended installed (download already at `H:\Downloads\Mods\InZOI Smartphone Extended V1.1.1 ...\PhonePages_8WTSDW`).
- App content: synthwave/terminal look; rank, cred and trace bars; a Contracts tab; a nearby-targets radar list (radius grows with rank); cyan/amber/red alerts; a hacking mini-game (timed code match) that gets harder on harder targets.
- Data bridge: the UI reads game state through `inzoi.cli.execute` / `inzoi.data`; how it gets our Lua state is part of the Step 1 spike (game events, `uimod.cfg_*`, or a CLI the Lua exposes).
- UIMod authoring doc: `C:\Games\inZOIModKit\inZOIModKit\Data\Tools\mcp\modkit\workspace_docs\ws_uimod.md`; official: https://mod-docs.playinzoi.com/docs/modkit-docs/modkit/project/uimod/01-overview
- Same mod, same project (`ZeroTrace_B5204066`), so it counts for the contest entry.

## Idea (2026-12-02): Bubbly smear / boost campaign
The game has a native social app, **Bubbly** (public feed, posts with tags like #Fraud #Caution, likes, comments, DMs). Seen in a user screenshot: an anonymous "[Warning] Someone posted that they got scammed by <Zoi>" post. Hack idea: "Smear Campaign" / "Boost Campaign" from the HackerManye app posts a fake scam/cheating/praise post about a target and shifts their reputation. It replaces the old "smear campaign once the idol system ships" item.
- Research first (not started): Bubbly is not in the ModKit CLI catalog or table list we have (pre-Dec 2 dump). Re-dump the tables on the new build and look for Bubbly/SNS/feed tables and commands.
- Likely hook: the existing **Rumor** system (`Rumor`, `RumorEvent`, `Script_Rumor` tables; rumors have strength, positive/negative ratios, spread by talk, run scripts). Check whether Bubbly posts are generated from rumors or crime events. If so, a custom `ZT_Rumor_Scam` row plus a script to start it could produce the post.
- Fit: after Tier 2 lands, before Tier 3 assets (it's Lua/data, no Blender needed).

### Research results (2026-12-02, live game on the new build)
**Prerequisite:** the local ModKit (Epic build 20261026, files from Nov 30) is older than ModKit 0.12.0, so it has no SNS/Fame/Idol types or tables. Update it in the Epic Games Launcher before building any of this. The live game already exposes `FB2Script_SNS` and `FB2Script_Fame` to Lua.

**How Bubbly posts work (all data-driven, no hard-coded C++ path needed):**
- `SNSEventFeed` row = one post: `bodyTextList` (String Table text ids), `hashTagKeys` (rows in `SNSHashTag`, e.g. `NPCCybercrime`, `NPCHacking`, `NPCPastControversy`, `NPCFactCheck`), `speaker` (`SNSFeedSpeaker` row, e.g. `SNSFeed_Id_News_1`), `feedPhoto` (`SNSPhoto` row), `replySetId` (`SNSReply`), `likeMin/likeMax`, `priority`.
- A script posts it with the execute `AddEventFeed` (s1 = feed row) on the subject Zoi. Lua: `FB2Script_SNS.Execute_AddEventFeed`.
- Vanilla chain: rumor `Rumor_Bad_2_MoneyTheft` → script `SNS_RumorFeed_Offense_Trigger` (40%, cool-down) → buff `Buff_SNS_RumorFeed_Offense_CoolTime` → script `SNS_EventFeed_Rumor_Offense` → `AddEventFeed SnsFeed_Common_Offense_Fame0..5` (picked by the Zoi's fame level). There's also a vanilla `SnsFeed_City_Crime_Cyber` post (#Cybercrime #Hacking).
- Useful vanilla posts: `SnsFeed_Common_Offense/Adultery/Bullying_Fame0..5`, `SnsFeed_Scandal_DatingRumor/Affair/PastCrime/Incident/InsiderRumor`, `SnsFeed_Response_DenyFail`, `SnsFeed_Team_MemberLeave`, `SnsFeed_Debut_ShowcaseF`.

**Reputation / fame:**
- Execute `ApplyFameEvent` (s1 = `FameEvent` row, f1 = multiplier). Rows set `famePoint` plus `reputationGrade` (Low/Middle/High) and `reputationDirection` (Positive/Negative). Examples: `Fame_Low_Reputation_Negative_Low` (idol "RepDown"), `Fame_High_Reputation_Negative_Middle` (a negative rumor spreading), `Fame_Middle_Reputation_Negative_High` (fraud/theft). Positive ones exist for a Boost Campaign.
- Notable: vanilla already counts `Object_Karma_ATM01_Hacking` and `Object_Karma_FakeNews` as negative-reputation acts.

**Planned hacks (feasible with Append-only data + Lua):**
1. **Smear Campaign:** append our own `SNSEventFeed` rows (`ZT_Smear_Scam/Cheating/PastCrime`, our own text and hashtags such as #Exposed #Leaked) → Lua `Execute_AddEventFeed` on the target + `Execute_ApplyFameEvent` with a negative row. Bigger hit on famous targets. The vanilla Scandal posts can be the fallback if custom rows fail.
2. **Boost Campaign:** the same with positive rows (fan-page post + positive reputation).
3. **Leak to Bubbly (idols):** on an idol, post `SnsFeed_Scandal_*`, apply `Idol_CC_RepDown`-style fame events, maybe `RemoveFan`.
4. **Sabotage the Stage** (the "mess up equipment" idea): the stage result scripts (`Idol_Stage_NewSong_Finish` etc.) grade S/A/B/C/F from the buffs `Buff_Idol_StageReady_High/Mid`, `TeamProjectProgress("Idol")`, team friendship average and fame level. Hacking the sound board before a show = remove the StageReady buff (and/or lower team progress) → a worse grade, the "empty seats" milestone and the F feed post. Hook: hack the stage/speaker object, or run on the idol before `Idol_Stage_*_Finish`. Needs an in-game test with an idol household (AdamEntertainment).
5. Possible extras: `AddEvalScore` negative / `SetIdolEvaluationResult` for trainee evaluations, and the `SnsFeed_City_Crime_Cyber` post when our hacker gets caught (flavor).
- Open questions for the build session: custom `SNSHashTag`/`SNSFeedSpeaker` rows, whether a custom `feedPhoto` needs a texture asset (reuse `SNSPhoto_Scandal_Issue` first), and whether `AddEventFeed` works from Lua (FB1Execute) the same as from a Script row. If it doesn't, use a Script row of our own and run it with the existing Script-runner pattern.

## Session 3 — Tier 3: assets   Dec 8+ (can become a post-contest update)
Battlestation chair + 42" Matrix-screen terminal (animated shader), custom animations (phone flick, panic wipe), original hacker outfits (trench coat, hoodie, techwear vibes), an online smear/boost campaign once the idol system ships, the secret-agent/ZIA merge, and a Protect & Serve dispatch hook. Needs Blender (not installed yet).

## Upload
After Session 2: update the description and thumbnail, package, upload on the user's go-ahead (target Dec 9). Tier 3 ships as an update if it isn't ready.
