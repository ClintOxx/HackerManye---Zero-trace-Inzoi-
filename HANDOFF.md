# ZeroTrace handoff (written 2026-12-01)

## Goal
- Contest: KRAFTON "Script Mod Starter Sprint" (Lua). Deadline 2026-12-13 23:59 UTC; aim to publish on CurseForge by ~Dec 9 (moderation takes days). Uploads paused until the Dec 2 ModKit update. Rules: https://mod-docs.playinzoi.com/docs/modkit-docs/contest/official-rules
- Entry: **Zero Trace**, Watch Dogs-style hacking. Later it folds into a secret-agent mod (missions, double life, Hitman/007-style traps and gear, original assets only). After the contest: model a car in Blender (not installed yet). Sims-style favorites later.
- Full vision: phone/device hacking of devices, doors, cars (maybe remote-drive via a hidden Zoi), businesses, crime records, phones/relationships, framing.

## Setup
- ModKit: C:\Games\inZOIModKit (must be open). MCP: http://localhost:11213/mcp (registered as `inzoi-modkit` in user scope).
- Game: D:\SteamLibrary\steamapps\common\inZOI. Game MCP: http://127.0.0.1:11212/mcp (not registered in Claude Code; reached via tools\game.ps1). Mods: H:\Documents\inZOI\Mods.
- Test save: slot "Modtest" (folder/file 20261201-070005). Household 20520, player Mitchell Bennett 20522. Throwaway: saving over it is fine without asking (`game_goto_lobby save=true` saves to the same folder).
- PC: RTX 5070 Ti, 40 GB RAM. C: ~44 GB free, F: ~383 GB free.
- Both MCP servers (`inzoi-modkit`, `inzoi-game`) are connected directly in the `H:\Documents\Modding Dev` workspace; use them first.
- Fallback tools\ scripts (PowerShell 7): `tool.ps1 <modkit_tool> '<json args>'`, `game.ps1 <game_tool> '<json args>'`, `shot.ps1 -Name x` (in-game screenshot to JPEG). catalog.py/api2.py search the API files on disk.

## Project state
- ModKit project `ZeroTrace_B5204066`, Script workspace `ZeroTrace`.
  - `B2/ZeroTraceHacks.lua`: sabotage, frame, wipe, skim, plantMessages, isAdult, trace meter (caught at 100 → crime score on hacker).
  - `B2/Main.lua`: subscribes to game event `interaction.finished` and runs the matching hack (copy in tools\Main_event.lua). No manifest bindings.
- Menu rows: `ZT_Phone_Skim`, `ZT_Phone_WipeSelf` (table InteractionBag, copied from Self_SmartPhone_Check, listed in ObjectSelectionSet SelfCharacter) and `ZT_Talk_Frame`, `ZT_Talk_Messages` (InteractionBag_Talk, copied from Co_Youth_Both_Break_Low_LovePoint with CoopId Co_Store_01, listed in TalkSelection Conflict).
- Packaged and installed; all four verified working in game.

## Option names (fixed 2026-12-01)
Raw text in DisplayInfo.DisplayTextId shows blank; it must be a String Table key. How it was fixed:
- Created String Table `Plugins/ZeroTrace/String/mod_ST_InteractionBag_B5204066` (Content Browser > right-click > Miscellaneous > String Table; file `Content/String/mod_ST_InteractionBag_B5204066.uasset`), namespace `ST_InteractionBag_B5204066` (same convention as Sample_DataMod's `mod_ST_InteractionBag_b4b7c25f` / `ST_InteractionBag_b4b7c25f`).
- Keys `mod_InteractionBag_DisplayInfo_<RowId>_DisplayTextId`: ZT_Phone_Skim = "Skim Funds", ZT_Phone_WipeSelf = "Wipe My Record", ZT_Talk_Frame = "Plant Evidence", ZT_Talk_Messages = "Plant Messages".
- The 4 rows' DisplayInfo.DisplayTextId set to those keys; saved; packaged.
- Verified in Modtest: `interaction_list_available` on an NPC shows "Plant Evidence" / "Plant Messages"; `l10n_get` resolves the two phone keys to "Skim Funds" / "Wipe My Record". (No visual check of the phone menu yet.)
- Packaging exports the table to `non_ufs/StringTableExport/<asset>.json` (`TableId` + `Entries`). New text = add a row in the String Table editor, save, package.
- Optional: add hint text (DisplayInfo has no hint field on our rows; vanilla talk rows show a `hint`), and translations later.

## Menu list patches are Appends (2026-12-01)
- `ObjectSelectionSet_patch.autosave.json`: two `Append` entries to `ObjectSelectionSet[Id=SelfCharacter].SelectionSets[StateGroupId=Normal].InteractionBagList`, Values `"ZT_Phone_Skim"` and `"ZT_Phone_WipeSelf"`.
- `TalkSelection_patch.autosave.json`: two `Append` entries to `TalkSelection[Id=Conflict].InteractionBagList`, Values `"ZT_Talk_Frame"` and `"ZT_Talk_Messages"`.
- **One item per Append entry, plain string Value.** An array Value in a mod file only appends its first element (found the hard way).
- Written by hand (Python, UTF-16 LE + BOM, CRLF, tabs). The ModKit then shows "JsonPatch changed externally, reload?" for each file: click **Yes**. Don't `modkit_set_data` these lists again or it writes a whole-list Override back.
- Patch methods the game accepts: Override / Append / Insert. Query selectors must be `[Key=Value]` (the runtime `data_patch` tool rejects `[0]`). Append adds at the end of the list.
- Close the game before `modkit_package` (a package run while the game was open showed "Packaging failed!").
- Backup of the old Override patches: `%TEMP%\zt_backup`.
- Verified after a fresh launch + Modtest load: SelfCharacter list = vanilla + ZT_Phone_Skim, ZT_Phone_WipeSelf; Conflict talk list = vanilla + ZT_Talk_Frame, ZT_Talk_Messages (names show).

## NPC autonomy (checked 2026-12-01)
- `autonomy_diagnose_interaction` (NPC 19674): none of the 4 hacks is an autonomy candidate. Talk hacks drop out at candidate collection; phone hacks drop out at the SelfCharacter self-list gate. Rows keep `AutonomyAgingConditionFlags = 0` (copied from the vanilla rows).
- Safety net in `B2/Main.lua`: `onFinished` only runs a hack when the actor is the possessed Zoi (`entity.get_possessed` via `inzoi.cli.execute`). So an NPC or autonomous household member finishing a ZT interaction (forced, or via other mods) does nothing.
- Tested: NPC forced to run ZT_Phone_Skim, money stayed 22,512; player ran it, money went to 23,012.
- Vanilla condition command `IsPlayerCharacter` (see Condition_Enqueue `GoHome_Auto_PC_EnqueueCondition`) exists if a data-side gate is ever wanted.
- Test tip: the game can come back at time speed 0; use `environment_pause enable=false` + `environment_time_speed 1`. No money-read tool: read the HUD from `screenshot_capture` (crop bottom-right).

## Trace meter = vanilla Crime_Hacking (done 2026-12-01)
- Save/load verified: saved over Modtest (`game_goto_lobby save=true`, same folder 20261201-070005), reloaded: Mitchell 97, Sadie 35, histories intact. The open arrest choice card was not restored. Modtest now starts with Mitchell at trace 97 and Sadie at 35.
Verified in Modtest (read scores with `entity_reflect Component=Crime`):
- Skim: Mitchell 0 -> 25, history entry `ZT_Phone_Skim`; money +500.
- Cool-down: 25 -> 22 on the hour; later 100 -> 97.
- Plant Evidence on Sadie 19192: Mitchell +35, Sadie 0 -> 35 with a history entry pointing at Mitchell.
- Plant Messages +20, Skim +25 -> capped at 100 -> report fired: entity tags `Crime_Hacking_CriminalBehavior` (3 days) and `Pay_Find_Hacking`.
- `Buff_Witness_Call_Police` (50% roll, missed; added by hand to test) -> 5 game-min later patrol officer Byeol Cha 19803 arrived and ran `Self_Police_Arrest` on Mitchell -> vanilla arrest choice card ("You have just been arrested by the police at the scene of a crime...").
- Not verified: the "Trace N/100" toast (the game's "AddMoney 500 cheat applied" toast showed; ours was not caught in screenshots). Check by eye.
- Talk hacks need the target nearby and free: `movement_summon` + `interaction_clear_queue cancel_current=true` on the NPC first, or the talk sits in WaitTalkPositioning.
- `Crime_patch.autosave.json` (hand-written, UTF-16): 4 `Append`s to `Crime[Id=Crime_Hacking].CriminalBehaviors`, one per hack: TalkInteractionBagIds [ZT_x], score Skim 25 / Wipe 30 / Frame 35 / Messages 20.
- The game processes talk bags itself (`OnInteractionSequenceFinished(bag, target, bIsTalk=true)`). Lua calls the same method for the phone hacks (`commitCrime`). Frame calls it on the *target's* crime component, so the target gets booked for hacking.
- Vanilla effects per criminal act (Script_Crime `Crime_Hacking_CriminalBehavior`): Crime skill exp, tag `Pay_Find_Hacking` 180 min, 5% `Buff_Witness_Call_Police`. At score 100 (`CrimeScoreReportThreshold`) `Crime_Hacking_CrimeReport` runs: tag `Crime_Hacking_CriminalBehavior` for 4320 min, 50% `Buff_Witness_Call_Police`.
- Crime scores are part of the saved crime component, so trace persists across save/load with no extra code.
- Cool-down: Main.lua `time.hour_changed` -> `AddCrimeScore(Crime_Hacking, -3)` on the possessed Zoi (clamped at 0).
- Wipe: `ResetAllCrimeScores` then the wipe's own trace (30).
- Old Lua-only `traceByHacker` table removed.
- Gotcha: a ModKit modal dialog (e.g. "JsonPatch changed externally") blocks every ModKit MCP call (timeouts) until answered.
- Gotcha: computer-use `open_application` on the editor exe launched a second, bare Unreal Editor (PID 32468, project browser). Killing it was blocked; ask the user to close it.

## Other TODO before submitting
- Review the CurseForge description and thumbnail drafts; create the CurseForge project and upload (user's call).
- Ask Discord #script-mod-help about AI-assisted mods.

## Polish (2026-12-01, done and verified)
- Verified: Skim pays +500 Mew via `ZT_Skim_Payout` (transaction `IncomeDefault` 500), no crash; Wipe clears tags; toast "ZeroTrace: record wiped. Trace 30/100" found with `ui_find`.
- Toast path that works: B2 `send_to_client(playerId, "zt_toast", text)` -> `B1/Zoi/ZeroTraceToast.lua` (manifest binding B1 / Zoi / `*`) `on_lua_message` -> `toast.show`. B1/Main.lua does NOT receive messages (unbound script).
- Skim money: was `currency.add_money` (cheat; shows "AddMoney 500 cheat applied"). `FB2CurrencyComponent:AddCurrency` from Lua did nothing; `AddCurrencyByCurrencyId` from Lua CRASHED the game (access violation). Now a data script `ZT_Skim_Payout` (Script_Crime; `IsPlayerCharacter` condition, `AddCurrency` S1=Mew F1=500) runs via `ZT_Phone_Skim.FinishScriptIds`. Lua skim only logs the crime + toast.
- Wipe: `ZT_WipeSelf_ClearTags` (Script_Crime) via `ZT_Phone_WipeSelf.FinishScriptIds` removes all `Pay_Find_*` and `Crime_*_CriminalBehavior` tags. Verified: tags gone, trace 97 -> 30.
- Toasts: `toast.show` is a B1 (game-thread) command and silently does nothing from B2 Lua (that is why no trace toast ever showed before).
- Engine screenshots do NOT capture the toast layer. Check toasts with `ui_find Text=ZeroTrace` (toast window ui_type MsgBox).
- Read money with `entity_reflect entity_id=20520 Component=Currency` (Mew balance + transaction history).
- Lua lifecycle also has `on_savegame`/`on_loadgame` for mod-owned save data (not used yet).
- CurseForge drafts: `curseforge/description.md`, `curseforge/thumbnail_512.png` (from in-game shot `zt_before.png`, Mitchell at home desk). Not uploaded; uploads need the user's go-ahead (and the Dec 2 ModKit update).
- Modtest state now (saved 2026-12-01 ~13:10): Mitchell free (jail flag fixed), owns a Used Z-Car, at Dowon Police Station area, evening; trace likely high, run Wipe My Record first when testing.

## World hacks (2026-12-01)
- New rows: Interaction `ZT_Hack_Object` (copy of Object_Change_State_Broken_to_Normal, action SmartPhone_Check_A, no scripts). Bags: `ZT_Device_Overload`, `ZT_Door_Bypass`, `ZT_Biz_HackRegister` (InteractionBag), `ZT_Car_Hijack` (InteractionBag_Vehicle, copy of Crime_StealVehicle_Drive: A = ZT_Hack_Object, B = Crime_StealVehicle_Drive, no 5% fail, no crime-level gate). Hints in `ActionHintTextForSLM`.
- Effects are data scripts on bag `FinishScriptIds`: `ZT_Device_Break` (Target ChangeState Broken), `ZT_Door_GrantKey` (AddBuff `ZT_Buff_MasterKey`, 180 min; buff add script `ZT_MasterKey_On` = SetDoorPrivilege 1, finish/cancel `ZT_MasterKey_Off` = 0), `ZT_Register_Skim` (IsPlayerCharacter -> AddCurrency Mew 1000). Lua `objectHack` logs the crime + toast.
- Menus (ObjectSelectionSet Appends, generated from a game dump of the table): devices TV01, LGOLEDFlex, Computer01, Laptop01, PCCafeComputer, Microwave01, Fridge01/02/04, KitchenRange01, Induction01, WashingMachine01, Dryer01 (all state groups except Broken/Ghost/Fire/Garbage/ElectricityCutoff); doors Door01-04/09, Gate01-04; registers POS01, DEV_POS01 (world shops use DEV_POS01); cars DrivableVehicle*, ConvertibleCar, ClassicCar, Sedan01, SUV01, IONIQ9, NEXO, STARIA, PickupTruck01, CASPER.
- Trace: Device 10, Door 15, Car 30, Register 40.
- Verified in Modtest: Overload broke the fridge (only Repair/Replace left) + crime logged; Bypass Lock -> Master Key buff, `doorPrivilegeReasons ["Script"]`, revoked after a 3h time skip; Hack Register at AZ Convenience Store (POS 11549) +1000 Mew + toast.
- NOT verified: Hijack Car. The game MCP can't target vehicles (`interaction.execute` -> NoneAvailableInteractionObject even for vanilla Crime_StealVehicle_Drive). Needs a manual click on a parked car.
- Dumping a big table: `data_table_get_all Alias=ObjectSelectionSet` saves to a file; copy to %TEMP%\oss.json.
- `CCTV01` / `JailCCTV01` objects exist (idea: "hack cameras").

## Lock Down + business hacks (2026-12-01)
- **Lock Down** (`ZT_Door_LockDown`, InteractionBag, no scripts, trace 20): Lua `lockDoor` sets `FB2DoorObject:SetAccessiblePermissionGroup(Nobody)` for 6 in-game hours (`tickDoors` hourly). Using it on a locked door unlocks it (`ResetAccessiblePermissionGroup`). The game resets door access on its own sometimes, so `enforceLocks` re-locks on every `interaction.finished` and every hour. Verified: locked after a 2h time skip (`CheckPermission` false for NPC and owner).
- **Re-tested 2026-12-01 evening:** lock survives save/reload (door 11693 still `Nobody`), but using Lock Down again after the reload RE-LOCKED instead of unlocking. Cause: `GetAccessiblePermissionGroup()` returns a map `{[EB1DoorPermissionMode]=EB1DoorPermissionGroup}` (reflect shows `{user:"Nobody"}`), so comparing it to the enum was always false. The returned map is a userdata `TMap`: `groups[mode]` errors ("__index chain too long"), `pairs` does nothing; `groups:Find(mode)` works (1 = Nobody, 4 for an open door). `door:IsNobodyAllowDoor()` is true when locked down, false otherwise (probed on 11693 vs 3576). Fix: `isLockedDown(door)` = `IsNobodyAllowDoor()` or `Find(mode) == Nobody`. **Verified after repackage:** loaded the save with 11693 locked, Lock Down -> door back to `All`. Modtest re-saved with the door unlocked (Mitchell trace ~40, trial still pending in that save).
- Probe workflow that avoids a game restart: write `lua/B2/Main.lua` in `ZeroTraceTest_2OAAHZ` with `luamod_write_file`, `luamod_mount` (or `luamod_reload Target=b2`), read `ZTDBG` lines from `%LOCALAPPDATA%\BlueClient\Saved\inzoi_lua.log` (B2 `print` does land there, prefixed `[ZeroTr/B2]`), then unmount. The probe file is left as a stub.
- The lock is door save data (`FB1DoorObjectSaveData.AccessiblePermissionGroup`), but `ZeroTrace.lockedDoors` is not saved. So the toggle reads the door (`GetAccessiblePermissionGroup() == Nobody`) and a reload never leaves a door stuck; after a reload the 6h timer is gone and the door stays locked until Lock Down is used again. (This toggle fix is packaged but not re-tested in game.)
- **Business talk hacks** (InteractionBag_Talk, shown on on-duty staff/customers of household businesses): `ZT_Talk_GetFired` (35), `ZT_Talk_PayRaise` (20), `ZT_Talk_PayCut` (20), `ZT_Talk_RuinVisit` (15). Conditions `ZT_Cond_TargetIsBizEmployee` / `...Customer` (Condition_Interaction_Talk, `HouseholdBizRole`). Listed in TalkSelection `Conflict` and, for the three staff hacks, `HouseholdBiz` (on-duty staff only show the HouseholdBiz talk list; `NotWorkingBizStaff_Talk_Category` hides Conflict).
- Each has its own CoopTalk row `ZT_Coop_*` (copy of Co_Store_01). **Talk bag `FinishScriptIds` don't get the talk partner as Target; vanilla runs talk effects from `CoopTalk.CoopTalkInfo.FinishScriptIds`.** Ruin Visit uses that (`ZT_Biz_RuinVisit`: ModifyPurchaseDesire -100, AddCustomerSatisfaction ServiceExcellence/Friendliness -30). Verified: purchase desire 100 -> 20.
- **Staff commands (`FireHouseholdBizEmployee`, `AdjustHouseholdBizSalaryLevel`) only work when the other party is the business's manager** (FB2Script_HouseholdBiz docs: "NonBaseObject must be the biz manager"). So the staff coops have no finish scripts and Lua `ZeroTrace.staffHack` runs the vanilla command as the manager: target -> `GetLocatedSiteId()` -> `FB2HouseholdBizManager:FindHouseholdBizBySiteEntityIdPtr(site).BizManagerEntityId` -> `inzoi.FB2ScriptContext(manager, target, EB1ScriptReason.None)` + `FB1Execute{BaseObject=Target, Command, S1}` -> `inzoi.FB2Script_HouseholdBiz["Execute_"..command](ctx, exe)`.
- Verified at Gozne Bakery (biz 18569, site 806, manager 18568; Gangnam_BusinessSite4, open 10:00-18:00) on Juhyeon 19432: Pay Raise Normal -> High, Pay Cut High -> Normal, Get Fired removed him from the employee list; all with toasts.
- Test tips: the player's autonomy steals the queue (`autonomy_set_enable false` on Mitchell for tests). Several hacks in a row push trace past 100 and get Mitchell arrested; run Wipe My Record between tests.

## >>> RESUME HERE (2026-12-01, ~22:15) <<<
- **Mod renamed to "HackerManye: Zero Trace"** (user's spelling; their notes also say "HackerMayne"). uplugin FriendlyName was already set in the source; all toast prefixes changed from `ZeroTrace:` to `[ZERO TRACE]` (22 strings in workspace/lua; backup `%TEMP%\zt_backup_rename`). Validated, saved, packaged; installed uplugin shows the new name. Toasts not yet seen in game. Project id / folder / Lua module names stay `ZeroTrace_B5204066` / `ZeroTrace*` (internal ids, don't rename).
- **Next-round plan: `PLAN-next-round.md`.** User decision: build all 3 tiers, one session per tier, in order (Tier 1 game systems → Tier 2 phone app → Tier 3 assets; Tier 3 may slip). Tier 2 must sit inside the native phone and work with inZOI Smartphone Extended (Nexus 1756; no API, it just pages the native grid). Solved from Zoigram's plain-text Lua: in-phone apps are B1 Lua building native UMG widgets, with the icon added to the phone's `B1WrapBox_App_Middle` grid. Not a UI Mod. Details in `TIER2-phone-findings.md`.
- UIMod workspace exists in the ModKit (HTML/JS panel, keybind / interaction_menu / game_event triggers, `inzoi.cli.execute`); doc `C:\Games\inZOIModKit\inZOIModKit\Data\Tools\mcp\modkit\workspace_docs\ws_uimod.md`.

## Earlier resume notes (2026-12-01, late evening)
All 14 hacks are verified in game. Done this session: Remote Drive (2 routing fixes), Hijack Car, Lock Down toggle-after-reload (fixed), CurseForge description updated to 14 hacks (`curseforge/description.md`). Empty-car Remote Drive DROPPED with the user's agreement (see "Empty-car branch: feasibility").
- Toast polish DONE: leaving the driving view clears toasts, so "link closed" is now shown 4 s later. New `B1/ZeroTraceDelayed.lua` (shared module: `show`, `later`, `tick`); `B1/Main.lua` `on_tick(self, dt)` counts it down (dt is in seconds, ~60 ticks/s, measured with the probe). Bound `on_tick` in `B1/Zoi/ZeroTraceToast.lua` did NOT show the toast (unclear whether bound scripts tick), so the countdown lives in Main. Verified: C -> Exit Vehicle -> back to Yui + toast.
- CurseForge description rewritten for readability (quick start, one table per menu with trace, short bullets). User liked the content, found the old one hard to read.
- Thumbnail: user wants a synthwave "hacker" style image (purple neon grid, starfield, chrome title) with a **Zoi** instead of a person, title text **"HackerManye : Zero Trace"**. User may make it themselves. Unconfirmed whether the mod itself is renamed.
- NEXT SESSION: plan the user's new features (likely from `H:\Documents\Obsidian Notes\Game Modding\Mod ideas.md`). Then CurseForge upload after the Dec 2 ModKit update (user's go-ahead).

## Earlier resume notes (2026-12-01, evening)
**Remote Drive (driver branch) is VERIFIED in game.** Test: Yui 18940 (moved into Mitchell's household for the test, NOT saved) used Remote Drive while Mitchell sat in his Used Z-Car -> control switched to Mitchell in the car, Yui got Crime_Hacking +25 (history target 20522); drove at 43 km/h with W; `ExitVehicle` (interaction on Mitchell, target = car) -> control back to Yui + toast "ZeroTrace: they left the car. Remote link closed."
- **Bug found and fixed:** B1 bound scripts (Zoi `*`) only receive `send_to_client` messages for Zois of the **player's household**. With a hacker from another household nothing happened (no toast either), and the exit message (sent to the NPC driver) would have been lost, leaving the player stuck in the driver. Fix in `B2/Main.lua`: `ZeroTrace.remoteHackerId` remembers the household hacker; `zt_remote` from the hijacked driver and every `zt_exit_vehicle` are sent to that id instead (B1 still checks the driver id from the message content). Packaged.
- Not tested: using Remote Drive again from inside the car to disconnect (phone use while driving may not be possible), and a driver from another household (possessing those works; routing no longer depends on the driver's household).
- **Player exit while driving = press C** (Vehicle Interaction; F6 shows the driving key guide: WASD move, F horn, M map, C vehicle menu, Tab camera, V HUD). C opens a VEHICLE menu: Exit Vehicle / Open Window / Turn On Lights. Clicking the car or portrait does nothing in driving view. Via MCP: `ExitVehicle_Player` with target = the Zoi itself (condition `CanExitVehicle_Player`: Self IsInVehicle, Target IsPlayerCharacter, Self not IsVehicleDriving); `ExitVehicle` with target = car also works.
- **Second fix:** the C-menu exit never reached `interaction.finished` (likely ends as canceled when the car despawns), so the switch-back didn't fire. `B2/Main.lua` now sends `zt_exit_vehicle` on **`interaction.started`** of the exit bags (`ZeroTrace.startHandle`). Verified after repackaging: C -> Exit Vehicle -> control back to Yui. The "link closed" toast was not seen that time (possibly cleared by the camera switch; the MCP-exit run did show it). Minor polish item.
- Range check verified: hacker 129 m from the car -> toast "no one is driving nearby" (range is 100 m).
- `ui_click` can't click ObjectInteraction list entries (SelfHitTestInvisible); use a computer-use click at the entry centre (3840x2160 rect / 2.637 for the 1456-wide screenshot frame).
- Toasts last 6 s: call `ui_find Text=ZeroTrace` within a few seconds.
- NPCs at Dowon Police Station are mostly on-duty officers (work schedule overrides queued actions); NPCs without a household car drop `Self_SpawnVehicle`.

Older steps (kept for reference):
1. Launch game, `game_load` Modtest (folder/file 20261201-070005). Unpause + `environment_time_speed 1`.
2. Stage a driver: Mitchell 20522 `interaction_execute Self_SpawnVehicle` (target self), wait ~15s, then `Self_WalkToMyVehicle` (target self). He sits in his Used Z-Car in manual-driving mode (speedometer shows; W/S drive, verified 28 km/h).
3. Check `entity_get_vehicle_info` on his car shows `driver_id:20522` (car id changes per spawn; `entity_scan_vehicles ref=pawn radius=5`).
4. `entity_possess` a nearby adult NPC as the "hacker" (must be within 100 m of the car). Then `interaction_execute ZT_Phone_RemoteDrive target=<npc id>` (insert_front). Expected: control switches to Mitchell in the car + toast "ZeroTrace: you're driving their Used Z-Car..." + Crime_Hacking +25 on the NPC.
5. Drive (W/S), then exit the car (or use Remote Drive again from Mitchell's self menu) -> control should return to the NPC with toast "remote link closed".
6. If it fails: check `inzoi_lua.log`. Suspects: `entity.possess` from B1 (B2Authority scope; fallback `character.possess`), `send_to_sim` delivery to the B2 bound script `Zoi.ZeroTraceRemote`, `require("ZeroTraceHacks")` from a bound B2 script.
7. Then: empty-car branch (invisible stand-in Zoi; `SetInvisible` script command exists, `entity.set_visibility` is a UserCheat CLI), re-test Lock Down toggle-after-reload, Hijack Car on an owned car (Mitchell's car uses the generic `DrivableVehicle` menu set which has ZT_Car_Hijack), update CurseForge description (14 hacks), HANDOFF, memory. Then the user's next ideas from `H:\Documents\Obsidian Notes\Game Modding\Mod ideas.md`.

## Empty-car branch: feasibility (checked 2026-12-01 evening)
- No CLI, script command or Lua export spawns a Zoi or seats one in a car by code. Only interactions aimed at the car can do it.
- `interaction_execute EnterVehicle_Driver` with target = a **household-owned spawned car** (Mitchell's 21564) works: Yui started `WalkToVehicle` (she then got pulled back to her police shift).
- City cars (parked and traffic, `vehicle_dt_id` ending `_Pawn`, price 0) reject every interaction: `EnterVehicle_Driver`, `Crime_StealVehicle_Drive`, `ZT_Car_Hijack` -> `NoneAvailableInteractionObject`. A household car also has a `_Pawn` twin entity at the same spot (21665 for 21564).
- So an empty-car Remote Drive could only work on household-owned cars that happen to be spawned, and the stand-in would have to be an existing NPC hidden with `SetInvisible`/`entity.set_visibility` (UserCheat). Low payoff; waiting on the user's call.

## Remote Drive (2026-12-01, verified)
- User's design: if a car has a real Zoi driving it, take control of that driver and switch back after; if the car is empty, use an invisible stand-in Zoi (not built yet).
- Findings: `entity.possess` works on any NPC (cross-household; HUD shows their household while possessed) and back. Possessing a Zoi who is driving drops you straight into the car's driving view. Traffic cars have NO real driver (fake "simulation" drivers; `entity_get_vehicle_info` has no `driver_id`). Only household-owned cars that a Zoi is in report `driver_id`. Around the player only ~9 vehicles are loaded and usually none has a real driver, so in normal play targets are rare; the empty-car branch will matter more.
- Manual driving option `VehicleManualDrivingActive` = 1 already (settings_get). The game's auto-drive panel ("Traveling by Vehicle", Cancel/Skip) appears when possessing a Zoi on a scheduled drive; Cancel clears the destination.
- Pieces:
  - Row `ZT_Phone_RemoteDrive` (InteractionBag, created from vanilla Self_SmartPhone_Check, adults 480, no rewards/conditions/finish scripts), String Table key `mod_InteractionBag_DisplayInfo_ZT_Phone_RemoteDrive_DisplayTextId` = "Remote Drive (Hack)", OSS SelfCharacter Normal Append, Crime_Hacking behavior +25.
  - `B2/Main.lua`: HACKS.ZT_Phone_RemoteDrive sends `zt_remote` (content = hacker id) to B1. `EXIT_VEHICLE` set (ExitVehicle, ExitVehicle_Player, ExitFromAutoDriveVehicle, ExitVehicleByDisaster): any Zoi finishing one -> `zt_exit_vehicle` to B1.
  - `B1/Zoi/ZeroTraceToast.lua` (B1 Zoi * binding): on `zt_remote` -> if already linked and user is the driver: disconnect; else `entity.scan_vehicles radius=100 ref=pawn`, `entity.get_vehicle_info` each, first `driver_id` != hacker -> `entity.possess` (fallback `character.possess`), store link {hackerId, driverId}, `send_to_sim(hacker, "zt_remote_ok", "hacker|driver|carName")`. On `zt_exit_vehicle` for the linked driver -> possess hacker back + toast.
  - `B2/Zoi/ZeroTraceRemote.lua` (new B2 Zoi * binding): on `zt_remote_ok` -> `ZeroTrace.objectHack(hacker, "ZT_Phone_RemoteDrive", driver, text)` (crime + trace toast).
- Vehicle scan/info CLI is B1-only (`B1Standalone`); B2 gets "is B1-only ... Cannot call from sim thread Lua". FB2Vehicle objects can't be fetched by id from B2 (`FindGameObject` returns nil for vehicles).
- B1 -> B2 messaging: `inzoi.message.send_to_sim(entity, type, content)` (doc: `Content/Data/CLI/lua-api-core.txt`).
- Owned car: Modtest now owns a "Used Z-Car" (Sedan_Used, 5,000) bought via phone Dream Car app; saved. Mitchell's jail state was fixed and saved (removed buff `Crime_Sentence_Day1`, ran `Self_GetOut_Prison`). Money 18,508.
- A game crash (EXCEPTION_ACCESS_VIOLATION, SimulationThread) happened right after unmounting the probe mod, which still had a stale B2 binding (`B2.ZeroTraceTest`) and an old copy of ZeroTraceHacks.lua. Cleaned: probe manifest bindings now empty, those two files removed. The crash put its report on the clipboard: computer-use `type` pastes via clipboard, so check pasted text.
- ModKit String Table editor: Ctrl+A in the table selects all rows (dangerous with Delete). Use triple-click on the Key field (≈407,591) then Ctrl+A inside it.

## Hijack Car: VERIFIED (2026-12-01 evening)
- Yui 18940 (moved to a throwaway household "ZTTest" 23723, not saved) hijacked a neighbour's parked STARIA (20012, price 20,000) near Dowon Villa / police station: hack anim, walk, drove off as driver; toast "ZeroTrace: car hijacked. Trace 40/100"; Crime_Hacking +30 and vanilla Crime_Stealing +30 (from Crime_StealVehicle_Drive) + "Life of Crime" milestone.
- Hidden on your own household's cars (`Condition_Not_IsOwnedVehicle`), same as vanilla.
- Targets: real parked household cars (have a price, `vehicle_dt_id` without `_Pawn`, e.g. NEXO 20613, STARIA 20012, INSTER 20155 around Dowon). Owned cars called with Self_SpawnVehicle despawn within seconds when the owner isn't using them.
- B1 toasts reached Yui in a non-Mitchell household while she was possessed: B1 bound scripts receive messages for the **active (played) household**, not only Mitchell's.
- Modtest trial: loading Modtest triggers Mitchell's pending "Cybercrime Case Trial" (choice cards; ends guilty + fine). It's vanilla follow-up to the hacking arrest.

## Hijack Car: old notes
- Street-parked cars in the city are ambient traffic with no click menu at all (no vanilla options either; clicks walk you there). `interaction_list_available` rejects vehicles. Interactive cars are household-owned cars parked on lots. Mitchell's home (Dowon Villa) has only bikes/motorbikes. Needs a household-owned car: buy one, or find an NPC home with a parked car, then click it.

## Gotchas
- Don't call C++ methods with many defaulted reference params (e.g. currency `AddCurrency*`) from Lua; prefer data scripts.
- `modkit_create_row` with `source` = a row your own plugin added fails; `set_data` on a missing row reports success but writes nothing useful. Copy from a vanilla row.
- Project names with spaces fail and leave a blocking dialog.
- `modkit_set_data` with `Field[N]` past the end of a list crashes the ModKit: send the whole array instead.
- The documented Talk workspace type is missing from this ModKit build.
- Packaged Lua is encrypted: never edit installed files; change in ModKit, save, package.
- `luamod_remount` can run Main.lua twice; a fresh game launch runs once.
- Self options need `target_entity_id` = the Zoi itself with `interaction.execute`; it drops queued actions while paused.
- `FindCharacter` needs `local id = inzoi.FB1EntityId(); id.Value = n`.
- Lua checker forbids globals; keep state on module tables.
- Restart game: stop `inZOI*` processes, start `steam://rungameid/2456740`, wait for port 11212, `game_load`.
- ModKit can be closed: read API from `...\Data\Tools\mcp\modkit\cli_catalog.json` and `...\Content\Data\Lua\BlueLuaKit\cpp_export.json`.
- JsonPatch files are UTF-16 LE `*_patch.autosave.json` (grep them with Python, plain grep misses InteractionBag_patch).
- ModKit window is `UnrealEditor.exe` for computer-use access; Content Browser context-menu search is slow to filter, wait a second.
- Leftover test mod `H:\Documents\inZOI\Mods\InGame\ZeroTraceTest_2OAAHZ` (probe mod; mount/unmount with the game MCP, output in `%LOCALAPPDATA%\BlueClient\Saved\inzoi_lua.log`). Mounting it reloads all Lua: ZeroTrace's handlers run twice until a restart and module state (e.g. `lockedDoors`) resets.
- Computer use: grant the game as `inzoi-win64-shipping.exe` and the ModKit as its full exe path `C:\Games\inZOIModKit\Engine\Binaries\Win64\UnrealEditor.exe`. Bring the game forward with Win32 ShowWindow/SetForegroundWindow (AppActivate fails on it).
- `movement_teleport` X/Y/Z are not the same units as `entity_get_vehicle_info` locations; use site ids or `movement_go_home`.
- Teleporting a jailed Zoi counts as a prison break.
