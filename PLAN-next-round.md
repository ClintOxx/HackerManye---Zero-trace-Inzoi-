# HackerManye: Zero Trace — next round plan (updated 2026-12-01 late)

Source: `H:\Documents\Obsidian Notes\Game Modding\Mod ideas- hackermanye.md`.
**User decision (2026-12-01): build all 3 tiers, one session per tier, in order.** Tier 1 and Tier 2 are required for the contest; Tier 3 may slip to a post-contest update if needed.
Dates: contest deadline Dec 13 23:59 UTC; aim to upload Tier 1+2 by Dec 9 (moderation takes days). The Dec 2 ModKit/game update may need a re-check of the 14 existing hacks first.

## Already in the mod (14 hacks)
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

## Session 2 — Tier 2: the HackerManye phone app (UI Mod)   ~Dec 5–7
**Must live inside the native phone and work with inZOI Smartphone Extended** (Nexus 1756, by UrbanZoi). That mod has no API: it pages the native home-screen grid, so apps that place their icon *in* the native phone get pages for free. Apps that draw an overlay icon (ZashApp) show on every page; avoid that.
- **RESOLVED (see `TIER2-phone-findings.md`):** in-phone apps are B1 Lua building native UMG widgets and adding the icon to the phone's `B1WrapBox_App_Middle` grid. It is not a UI Mod; the notes below about UI Mods are superseded.
- (Old note) Phone apps are Lua + a UI Mod (Zoigram ships `lua/` + `ui/` folders). The ModKit and official docs only name a `ui_injection` trigger ("game requests UI injection at a known spot... only when the slot contract is known"). **The phone slot contract is undocumented.**
- **Step 1 (prerequisite):** read the `ui/` folder of a working phone-app mod to learn the slot name and manifest fields. Candidates: Zoigram (Nexus 1474), Dreami (Nexus 1534), OnlyZois, Street Dealer. The user downloads one; we read it (we don't run it). Then test with Smartphone Extended installed (download already at `H:\Downloads\Mods\InZOI Smartphone Extended V1.1.1 ...\PhonePages_8WTSDW`).
- App content: synthwave/terminal look; rank, cred and trace bars; a Contracts tab; a nearby-targets radar list (radius grows with rank); cyan/amber/red alerts; a hacking mini-game (timed code match) that gets harder on harder targets.
- Data bridge: the UI reads game state through `inzoi.cli.execute` / `inzoi.data`; how it gets our Lua state is part of the Step 1 spike (game events, `uimod.cfg_*`, or a CLI the Lua exposes).
- UIMod authoring doc: `C:\Games\inZOIModKit\inZOIModKit\Data\Tools\mcp\modkit\workspace_docs\ws_uimod.md`; official: https://mod-docs.playinzoi.com/docs/modkit-docs/modkit/project/uimod/01-overview
- Same mod, same project (`ZeroTrace_B5204066`), so it counts for the contest entry.

## Session 3 — Tier 3: assets   Dec 8+ (can become a post-contest update)
Battlestation chair + 42" Matrix-screen terminal (animated shader), custom animations (phone flick, panic wipe), original hacker outfits (trench coat, hoodie, techwear vibes), an online smear/boost campaign once the idol system ships, the secret-agent/ZIA merge, and a Protect & Serve dispatch hook. Needs Blender (not installed yet).

## Upload
After Session 2: update the description and thumbnail, package, upload on the user's go-ahead (target Dec 9). Tier 3 ships as an update if it isn't ready.
