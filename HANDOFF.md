# ZeroTrace handoff (written 2026-12-01)

## Goal
- Contest: KRAFTON "Script Mod Starter Sprint" (Lua). Deadline 2026-12-13 23:59 UTC; aim to publish on CurseForge by ~Dec 9 (moderation takes days). Uploads paused until the Dec 2 ModKit update. Rules: https://mod-docs.playinzoi.com/docs/modkit-docs/contest/official-rules
- Entry: **Zero Trace**, Watch Dogs-style hacking. Later it folds into a secret-agent mod (missions, double life, Hitman/007-style traps and gear, original assets only). After the contest: model a car in Blender (not installed yet). Sims-style favorites later.
- Full vision: phone/device hacking of devices, doors, cars (maybe remote-drive via a hidden Zoi), businesses, crime records, phones/relationships, framing.

## Setup
- ModKit: C:\Games\inZOIModKit (must be open). MCP: http://localhost:11213/mcp (registered as `inzoi-modkit` in user scope).
- Game: D:\SteamLibrary\steamapps\common\inZOI. Game MCP: http://127.0.0.1:11212/mcp (not registered in Claude Code; reached via tools\game.ps1). Mods: H:\Documents\inZOI\Mods.
- Test save: slot "Modtest", folder/file **20261202-094022** since 2026-12-02 (the old 20261201-070005 replays a trial). Household 20520, player Mitchell Bennett 20522. Throwaway: saving over it is fine without asking (`game_goto_lobby save=true` saves to the same folder).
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

## Tier 2: HackerManye phone app (2026-12-02)

Source: `app/hackermanye/` (index.html, style.css, app.js, icon.png; icon drawn by `tools/make_icon.py`).
Packaged as a UIMod workspace in the ZeroTrace project (see below for status).

### How it hooks into the phone
- The official `mobileapp` trigger replaced the earlier plan (Zoigram/Dreami-style B1 Lua icon
  injection, see TIER2-phone-findings.md). No Lua touches the phone UI.
- UI-mod trigger `{"id":"hackermanye","type":"mobileapp","title":"HackerManye","icon":"icon.png","action":"show"}`
  (game build 27076420+). The icon is a native B1Button in the phone grid, so phone-paging mods
  (Smartphone Extended, Nexus 1756) treat it like any other app. Tapping shows the view and fires
  `inzoi.trigger.onActivated`.
- The app measures the phone with `ui.find {window:'Smartphone', name:'ScrollBox_AppList'}` and
  `BW_Button_OpenWeatherEdit`, draws itself over the phone screen and calls `inzoi.view.setContentRect`.
  It polls `phone.list_apps` and hides itself when `phone_open` goes false.
- Verified with and without Smartphone Extended 1.1.1 (icon in grid, overlay aligned, radar, close).
  With 17 icons the grid is still one page, so Extended had nothing to page.

### Data paths
- Lua -> app: only B2 `inzoi.message.send_to_client(id, type, content)` reaches the UI, as
  `lua_message.<type>`. Content MUST be JSON: its fields are merged into the event object.
  Plain-text content is dropped. B1 send_to_client never reaches the UI.
  Messages: `zt_state` (Rank.toJson + trace), `zt_alert` `{"text"}` (sent by notifyTo), `zt_minigame`
  `{"bag","length","seconds","label"}`.
- App -> Lua: JS `uimod.cfg_save` writes `bridge/cmd` (queue `seq|cmd|arg|zoiId`, 6 entries);
  `B1/ZeroTraceApp.lua` polls it from B1 Main on_tick and forwards `zt_app` to B2
  (`B2/Zoi/ZeroTraceRemote.lua` handles state / accept / abandon / mg).
- The JS supplies the Zoi id: `entity.get_possessed` is sim-thread only and fails in B1 Lua.
- Radar reads `entity.scan_objects/characters/vehicles` straight from JS (radius 10 + 4 x rank).

### Mini-game
- B2 Main `onFinished` calls `ZeroTrace.startMinigame` after a big hack succeeds (trace < 100).
  It used to start in `onStarted`, but opening the phone during a phone hack cancels the hack, so the
  breach is offered once the hack is done and its result applies at once.
- `interaction.started` also fires for CLI-queued hacks the game then refuses (`Self_CantAction`):
  another reason not to hang anything on it. CLI-queued phone hacks were refused for Ri-won all
  session; start them from her own menu (Smartphone > Skim Funds) instead.
- A mobileapp view can't show itself (`inzoi.view.show()` does nothing) and gets NO Lua messages while
  hidden. So B2 keeps the game pending (`ZeroTrace.minigames[id].payload`), toasts "ICE on the X. Breach
  it in the HackerManye phone app within 60 s", and `resendMinigame` sends it again on every `state`
  request from the open app. Not opened within 60 s (os.time) = dropped, no bonus/penalty. Skip sends
  `mg skip:<bag>`. Closing the app mid-game counts as a loss.
  Level = clamp(1 + floor(weight/15) + (rank<=3) - (rank>=8), 1, 4); code length 2+level; time
  2.5 + 1.5 x length + 0.25 x rank s. Win scrubs ceil(weight/2) trace; loss adds that much and +1 heat.
  Skip = no bonus/penalty. Result applies as soon as it arrives.
- **Package with the game closed.** A package run while the game was open "succeeded" but left out
  `lua/B1/Zoi/` and `lua/B2/Zoi/`: bindings still registered, but no toasts and the app stuck on
  "Connecting to the Dark Net". After packaging, check both `Zoi/` scripts are in the installed `lua/`.

### Gotchas
- Cohtml ignores var() inside shorthand (`background:`, `border:`): colours are written out.
- Keep the scaffold `window.js` (hover forwarding + click synthesis). Clicks need a hover first.
- Hide with `inzoi.view.command('hide')`; `inzoi.view.hide()` leaves a mobileapp view on screen.
- Taps on the app's header row never reach it (the phone's own top-row widgets, e.g. the weather
  button, win the hit test), so the close button lives in the tab bar.
- The overlay covers the phone's own X; the phone button (bottom bar) closes the phone, and the app
  follows via its phone_open poll.
- `interaction.execute` fails with NotSimulatedEntity for Zois the B2 side isn't simulating (Connor).
  Modtest now has Ri-won Baek (19225) in Mitchell's household as the phone-capable test Zoi (saved).
- The packaged mod's `ui/` files are encrypted too (IZUI header): test UI changes in a spike mod.
- Only one B1 Zoi:* binding per Zoi ticks (ours); never depend on a second one.
- Mitchell (20522) in Modtest is phone-restricted ("Imprisoned" from the prisoner outfit, not a
  crime status): test the phone as Ri-won (19225).
- No BlueClient.log in shipping: Lua print goes to `%LOCALAPPDATA%\BlueClient\Saved\inzoi_lua.log`.

## >>> RESUME HERE (2026-12-02 evening): Bubbly / fame / idol spike <<<
Plan and data findings: `PLAN-next-round.md`, section "Research results". Tier 1 + Tier 2 are done (below).
- **ModKit updated by the user (build 17532, Dec 2 15:52).** It now has the 0.12.0 APIs: `cpp_export.json` contains `FB2Script_SNS` (Execute_AddEventFeed / AddNPCFeed / AddMyFeed / SendSNSDM), `FB2Script_Fame` (Execute_ApplyFameEvent, AddFameLevel, MakeFan, RemoveFan), `FB2Script_Idol`, `FB2RumorManager`. CLI gained `phone.list_apps/open/invoke/get_actions`. Same signature as AddCurrency: `(FB2ScriptContext, FB1Execute)`, so `runExecute` in `B2/ZeroTraceHacks.lua` can call them unchanged.
- Spike goal: from B2 Lua, (1) `runExecute("FB2Script_SNS","AddEventFeed", target, target, "SnsFeed_Scandal_PastCrime")` shows a Bubbly post about the target; (2) `runExecute("FB2Script_Fame","ApplyFameEvent", target, target, "Fame_Low_Reputation_Negative_Low", 1)` lowers reputation (read back with a fame/reputation CLI or the Zoi info panel).
- Spike status: see "Spike log" just below (updated as it goes).

### Spike log
- Probe = `H:\Documents\inZOI\Mods\InGame\ZeroTraceTest_2OAAHZ\lua\B2\Main.lua` (on_begin runs the test once; `luamod.mount` it, read `ZTDBG` in `%LOCALAPPDATA%\BlueClient\Saved\inzoi_lua.log`). The validator needs `---@type FB2Character|nil` on `FindCharacter` results before `:GetComponent`.
- Fame read: `zoi:GetComponent(inzoi.EB2ComponentType.Fame)` → `.FamePoint`, `.ReputationPoint`. Feed count: `inzoi.getB2Manager("FB2SNSManager"):GetFeedList()`.
- **PASS (Modtest, Ri-won 19225):** `runExecute("FB2Script_SNS","AddEventFeed", id, "SnsFeed_Scandal_PastCrime")` → feed count 61 → 62. `runExecute("FB2Script_Fame","ApplyFameEvent", id, "Fame_Middle_Reputation_Negative_High", 1)` → fame 0 → 6, reputation 0 → -8. Both return without error.
- **PASS, visible in game:** Bubbly Public Feed shows "POP Weekly: Past controversy surrounding Ri-won Baek resurfaces..." with #PastControversy #FactCheck and Ri-won's own photo (the feed fills in the subject's name and portrait). Screenshot: `docs/spike-bubbly-post.jpg`. The game had also posted "Zoi News: Mitchell Bennett reported for hacking..." on its own (vanilla `SnsFeed_City_Crime_Cyber` from our earlier hack tests).
- Open: a `Mod_Apply_Error` popup showed after loading Modtest (dismissed with `ui.dismiss`). Zero Trace loaded fine (log: `[ZeroTrace] B1 ready`, both bindings). Suspect another installed mod (PhonePages / Smartphone Extended) after the update; check which mod in the mod manager next session.
- `phone.list_apps` lists only the 16 vanilla apps; our HackerManye mobileapp icon isn't in that list (expected? check), and apps are `InputBlocked` while any popup is open.
- Probe unmounted. Probe file left with the spike code (harmless while unmounted).

- **PASS, custom post (runtime data.patch):** appended `SNSHashTag` row `ZT_Exposed` and `SNSEventFeed` row `ZT_Smear_Scam` (copied fields of `SnsFeed_Common_Offense_Fame0`: speaker `SNSFeed_Id_Update_1` = "Anonymous", photo `SNSPhoto_Offense` = the subject's portrait on a street, replies `SnsFeed_Common_Offense_Fame0`) with `data.patch` (PascalCase keys, `TextId` given as `{"en": "..."}`). Probe `AddEventFeed ZT_Smear_Scam` → shows "Anonymous: [LEAKED] Chat logs show Ri-won Baek scammed..." with tags "Exposed" + "#CrimeSuspicion". Screenshot `docs/spike-custom-smear-post.jpg`.
  - Text placeholder for the subject is `{CharacterName}`. Hashtag display text must include the `#` itself ("#Exposed").
  - Runtime `data.patch` rows vanish on restart; the permanent version goes into the ModKit project (next step).
- ModKit 17532 lists SNSEventFeed, SNSHashTag, SNSFeedSpeaker, SNSPhoto, SNSReply, FameEvent, Rumor tables, and `modkit_set_data` now takes `text` for *TextId fields (auto String Table key, no manual String Table editor).

- **DONE in the ModKit project (on disk, not packaged yet):** `SNSHashTag` rows `ZT_Exposed` "#Exposed", `ZT_Leaked` "#Leaked", `ZT_Legend` "#Legend" (from NPCFactCheck). `SNSEventFeed` rows `ZT_Smear_Scam` (Anonymous, scam leak; #Leaked #CrimeSuspicion), `ZT_Smear_Cheating` (Anonymous, DMs dump; #Exposed #Adultery), `ZT_Smear_PastCrime` (POP Weekly, police records; #Leaked #PastControversy), `ZT_Boost_Fan` (fan post; #Legend #FameRise). Files: `Content/JsonPatch/SNSEventFeed_patch.autosave.json`, `SNSHashTag_patch.autosave.json` (all Appends), String Tables `Content/String/mod_ST_SNSEventFeed_B5204066.uasset`, `mod_ST_SNSHashTag_B5204066.uasset`. Text was set with `modkit_set_data ... text=` (field path `FeedData.BodyTextList[0].TextId` works).
  - `modkit_save` returned "Save failed" (the ModKit's My Mod Projects panel showed no open project), but the patches and String Tables were already written to disk. Packaging will confirm.

- **ModKit 17532 gotcha (FIXED):** the new ModKit loads `Meta/<FriendlyName>.mod`; FriendlyName "HackerManye: Zero Trace" has a colon (illegal filename), so every project call failed ("Invalid plugin" / "Mod project not found"; log `%LOCALAPPDATA%\inZOIModKit\Saved\Logs\inZOIModKit.log`: "Failed to load mod project file"). Fix: uplugin FriendlyName → **"HackerManye - Zero Trace"** and copied `Meta/ZeroTrace.mod` → `Meta/HackerManye - Zero Trace.mod` (old file kept; backups `%TEMP%\zt_backup_rename_meta`). The editor caches the name: restart it. Restarted with `UnrealEditor.exe inZOIModKit\inZOIModKit.uproject -Installed` from `C:\Games\inZOIModKit` (no Epic login args; fine for editing/packaging, CurseForge upload may need an Epic launch). `modkit_get_row` on our added rows says "not found" unless the project is open in a tab; check the patch files instead.
- **Smear / Boost hacks: PACKAGED, INSTALLED, PASS in game (2026-12-02 night, Modtest, Ri-won 19225 → Connor Reyes 19135):**
  - Both show in the target's social menu (`interaction.list_available`: "Smear on Bubbly", "Boost on Bubbly", enabled).
  - Rank gate PASS: Smear at rank 1 → toast "locked: needs rank 2 (Lurker)".
  - Boost PASS: toast "bot campaign live. Bubbly loves Connor Reyes right now (rep 0 -> 16). Trace 15/100. +15 XP"; Bubbly shows Anonymous "Can we talk about how Connor Reyes is quietly the coolest person..." #Legend #RisingFame with Connor's photo (`docs/boost-on-bubbly.jpg`).
  - Smear PASS (after dev XP to rank 2): toast "leak posted on Bubbly. Connor Reyes's name is trending for all the wrong reasons (rep 16 -> 0). Trace 37/100. +25 XP"; Bubbly shows Anonymous "Someone just dumped Connor Reyes's DMs online..." #Exposed #Affair (`docs/smear-on-bubbly.jpg`).
  - Note: reputation stopped at 0 (16 → 0), while the spike on a 0-rep Zoi went to -8. Possibly a floor/clamp per fame level; fine for gameplay.
  - Dev XP now: the probe B2 Main sends `inzoi.message.send(19225, "zt_dev_xp", "19225|100")` on mount (mount, then unmount). Ri-won is rank 2 (not saved).
  - Test gotcha: queued talk hacks get dropped when the hacker has low needs or autonomy; what worked: `needs.set_full`, `needs.freeze_all enable=true`, `autonomy.set_enable enable=false`, `interaction.clear_queue cancel_current=true`, then `interaction.execute ... insert_front=true` with a target within ~5 m. Also the game re-pauses itself when the window loses focus: click play in the game window. (Autonomy and needs restored afterwards.)
- (Build notes for Smear / Boost:)
  - InteractionBag_Talk `ZT_Talk_Smear` "Smear on Bubbly" and `ZT_Talk_Boost` "Boost on Bubbly" (from Co_Youth_Both_Break_Low_LovePoint, set like ZT_Talk_Cheating: no rewards/tags/conditions, CoopId Co_Store_01, cooldowns 0). Text in `mod_ST_InteractionBag_B5204066`.
  - Hand-written Appends: TalkSelection Conflict += Smear, Boost; Crime_Hacking behaviors Smear 25, Boost 15 (script `scratchpad/add_appends.py` pattern; backups `%TEMP%\zt_backup_snshacks`; both "changed externally" dialogs answered Yes).
  - Lua: `ZeroTrace.smear` / `ZeroTrace.boost` in `B2/ZeroTraceHacks.lua` (random smear post of 3 + `Fame_Middle_Reputation_Negative_High`; boost post + `Fame_Middle_Reputation_Positive_High`; toast shows rep before -> after). WEIGHTS/TALK added, Smear needs rank 2. Main.lua HACKS entries (adults only). Contracts: "Smear %s on Bubbly" (rank 2). `modkit_validate_lua_script`: 0 errors.
  - To test: package (game closed), load Modtest, talk to an adult NPC → Conflict → "Smear on Bubbly"; check toast, Bubbly feed, trace +25.

### Next steps (in order)
1. ~~Custom post rows~~ DONE. ~~Smear / Boost talk hacks~~ DONE + PASS. Left: a HackerManye app button for them (optional), and add them to `curseforge/description.md`.
2. Change the "Watch Dogs style" wording in `Meta/mod_manifest.json` description (third-party name) before the CurseForge upload.
3. Idol checks: find an idol in the world (AdamEntertainment; the condition `IsIdol`/`IdolTeamTier`), test `SnsFeed_Scandal_*` + `Idol_CC_RepDown` fame event + `RemoveFan`, then Stage Sabotage (remove `Buff_Idol_StageReady_High/Mid` before `Idol_Stage_*_Finish`).

## Earlier RESUME HERE (2026-12-02, Dec 2 build regression test)
**Game build 27076420 (Dec 2 update): Zero Trace works unchanged. No fixes, no repackage needed.** Next: Tier 2 phone app (`TIER2-phone-findings.md`).

### Modtest save changed
- New folder **`20261202-094022`** (slot "Modtest"; `game_goto_lobby save=true` made a new folder). The old `20261201-070005` still exists but replays the Cybercrime trial at 16:00 day 1001; don't use it.
- The new save is past the trial (Mitchell was sentenced, freed by `buff.remove Trial_Sentence_TwoDay` + `Buff_Prisoner_Catch_Me` and `movement.go_home`; `crime.get_status` shows `custody_ongoing:false` after that). State: day 1003 20:30, Mitchell at home, rank 8 Netrunner (1930 XP), cred 4, trace 30, 22 hacks, 2 arrests. Bakery employee 19560 was fired by the test.

### Pass/fail on build 27076420 (Mitchell 20522, dev XP via probe)
| Item | Result |
|---|---|
| Bridge: `zt_state_req` → `zt_state` (B1 log `[ZeroTrace] state: {...}`) | PASS |
| Bridge: `zt_contract accept` / `abandon` (toast + fresh state, -3 cred) | PASS |
| Rank/cred save + reload (entity tags) | PASS (rank 8, 1930 XP, cred 4, hacks 22, arrests 2 all restored after a full restart) |
| Menu names (all 21 String Table keys via `l10n.get`) | PASS |
| Toast prefix `[ZERO TRACE]` + `[ZeroTrace] toast:` log | PASS |
| 1 Skim Funds | PASS (1,170 Mew at rank 10) |
| 2 Wipe My Record | PASS (trace → 30; off-site refusal; rank-1 firewall fail path) |
| 3 Plant Evidence | PASS (near the station) |
| 4 Plant Messages | PASS ("no friends to message" on a Zoi with no friends, works on Priya) |
| 5 Overload Device | PASS (home fridge broken) |
| 6 Bypass Lock | PASS (`ZT_Buff_MasterKey`) |
| 7 Lock Down | PASS (Nobody, then toggled back to All) |
| 8 Hack Register | PASS (AZ store POS 28373, 2,200 Mew) |
| 9 Hijack Car | NOT VERIFIED (needs a manual click on a parked household car) |
| 10 Remote Drive | PARTIAL (B1 vehicle scan runs: "no one is driving nearby"; no staged driver) |
| 11 Get Them Fired | PASS (bakery staff 19560) |
| 12 Pay Raise | PASS |
| 13 Pay Cut | PASS |
| 14 Ruin Their Visit | NOT VERIFIED (no household-biz customer found; bakery empty on day 1004) |
| 15 Check Contracts | PASS (offer with 2 steps, Blackmail step completed) |
| 16 Blackmail | PASS (940 / 880 Mew) |
| 17 Frame for Cheating | PASS (staged Romance 40 → -11, Friendship -30; "is single" path too) |
| 18 Tip Off Police | PASS (Sam Becker trace → 100) |
| 19 Hack School Grades | PASS for the "no students" path only (Mitchell lives alone) |
| 20 Seal Court Records | PASS ("1 charge(s) dropped") |
| 21 Tap Camera Feed | PASS (AZ store CCTV 28513, feed listed 3 Zois) |
| Heat, arrest penalty (BUSTED, rank -1, -20 cred) | PASS |

### Test gotchas learned (this session)
- Mitchell's daily leisure schedule (`schedule.list`: Mon pool 12-16, Tue park 14-18, Wed park 10-14, Thu fishing 12-16, Fri river 10-14, Sat BusinessSite8 12-16) runs `MoveToScheduleWithVehicle`, which wipes his queue. Either stand him at the schedule site (then he idles there) or work outside those hours. Queue a hack by `interaction.cancel` FIRST, then `interaction.execute insert_front` (execute-then-cancel loses the hack).
- `environment.set_time` jumps skip `time.hour_changed`, so trace/heat don't cool across a jump. Let time run (speed 3) to cool heat.
- Trial choice cards have no MCP buttons (`ui.click_popup_button` fails): click them with computer use or let them auto-select (30 s). The auto/our picks ended in a 2-day sentence.
- Crowd NPCs at night are `simulated:false`; summon/talk fails. Use `entity.scan_characters` + `entity.get_simulate_state`.
- The game MCP connection drops on every game restart; `tools/game.ps1 cli_call '{"command":...}'` keeps working.
- Probe `ZeroTraceTest_2OAAHZ` B1 Main now only sends one `zt_state_req` for 20522 on mount (dev-XP step removed).

## Tier 1 session notes (2026-12-02)
**Tier 1 is built, verified in game and packaged from the project (2026-12-02 03:32).**

### Final package (done)
- The 3 "JsonPatch changed externally" dialogs (Crime, TalkSelection, ObjectSelectionSet) were accepted and the 7 String Table rows added (Check Contracts, Tip Off Police, Hack School Grades, Seal Court Records, Blackmail, Frame for Cheating, Tap Camera Feed), via computer use. Grant name for request_access: the full path `C:\Games\inZOIModKit\Engine\Binaries\Win64\UnrealEditor.exe`; then `open_application "Unrealeditor"`.
- Installed export checked: StringTableExport 23 entries; Crime_patch 20 Appends, TalkSelection 11, ObjectSelectionSet 84.
- Gotcha: the reload dialogs can hide behind the ModKit Tutorial window and only show one at a time; any ModKit MCP call times out until all are answered.
- Staged script: `tools/add_tier1_patches.py` (idempotent; already applied to the project files).

### Tier 2 bridge (B1 ↔ B2 messages, handled in `B2/Zoi/ZeroTraceRemote.lua`)
- **Verified in game 2026-12-02 (old build 26264076):** `zt_contract accept` → job offer toast; `abandon` → "contract dropped (-3 cred)" toast. The `zt_state` reply could not be seen from the probe mod: a second mod's `Zoi:*` B1 binding never got any message, which suggests messages go to one binding per entity. So the reply is received in Zero Trace's own B1 code: `B1/Zoi/ZeroTraceToast.lua` handles `zt_state`, logs `[ZeroTrace] state: <json>` and stores it in **`B1/ZeroTraceState.lua`** (`State.json`, `State.entityId`, `State.onUpdate(json, id)` callback, `State.request(id)`, `State.contract(id, "accept"|"abandon")`). That B1 module is the API for the phone app. Packaged 03:43; the `zt_state` round trip still has to be re-run (blocked by the Steam update, see below).
- Probe gotcha: `luamod_remount` of the probe dropped Zero Trace's own B2 binding until a restart. Use `luamod_mount` once per game session.
- B1 → B2 `send_to_sim(zoi, "zt_state_req", "<hackerId>" or "")` → B2 replies `send_to_client(hackerId, "zt_state", json)`. JSON = `Rank.get` fields (`rank, max_rank, title, xp, xp_next, cred, heat, ghost_hours, hacks, contracts_done, arrests, pay_multiplier, gov_fail_chance, entity_id`, `contract` = `{pay, xp, cred, hours_left, steps:[{text, done}]}` or absent) plus `trace` (0-100).
- B1 → B2 `send_to_sim(zoi, "zt_contract", "accept" | "abandon" [ "|<hackerId>" ])` → toast with the result, then a fresh `zt_state`. `Contracts.accept` (offer a job, or show the running one) and `Contracts.abandon` (-3 cred) are shared with the phone "Check Contracts".
- B1 bound scripts only get `send_to_client` messages for the active household's Zois.

### Tier 1 features (all Lua in `workspace/lua`, validated)
- `B2/ZeroTraceRank.lua` (new): record per hacker Zoi: xp, rank 1-10 (thresholds 0/100/250/450/700/1000/1400/1900/2500/3200, titles Script Kiddie … Zero Trace), cred, heat, ghostHours, hacks, contractsDone, arrests, reported, lastFramed, contract. **Read API for Tier 2:** `Rank.get(id)` (plain table), `Rank.toJson(id)`, `Rank.summary(id)`. Pay multiplier 1 + 0.15·(rank-1); gov fail chance 5%·(10-rank).
- **Saving: `on_savegame`/`on_loadgame` are NEVER called in this game build** (tested with a Zoi binding and a B2 Main module, menu save and lobby save). So `Rank.persist` writes xp/cred/hacks/contractsDone/arrests as entity tags `ZT_<field>_<pos>_<digit>` + marker `ZT_Saved` (AddEntityTag via `FB2Script_Entity.Execute_AddEntityTag`, **F1 = lifetime in minutes, 0 = tag vanishes**; we use 5,000,000). `Rank.record` loads them lazily (`Condition_HasEntityTag`). Verified: menu save → reload kept 90 XP / 5 cred. Heat, camera cover and the active contract are memory-only. The on_savegame code in `B2/Zoi/ZeroTraceRemote.lua` is kept in case a later build enables it.
- `B2/ZeroTraceContracts.lua` (new): `Check Contracts` (phone) = offer / status / drop (second check within the same in-game hour, -3 cred). Steps from 11 templates (Zoi steps name real Zois from `site.get_visitors`, else the hacker's known Zois via `relationships.list`). Steps by rank: ≤3 → 1, ≤6 → 1-2, else 2-3. Pay (350+350·steps)·multiplier, XP 25+50·steps, cred 4·steps, 24 in-game hours.
- `B2/ZeroTraceHacks.lua`: payouts now from Lua via `FB2Script_Currency.Execute_AddCurrency` (FB2ScriptContext + FB1Execute, S1 Mew, F1 amount; negative works for charging). Skim/Register/Wipe lost their FinishScriptIds (data scripts `ZT_Skim_Payout`, `ZT_Register_Skim`, `ZT_WipeSelf_ClearTags` are unused now). `afterHack` = heat (cools 0.5/hour; above 2 → +25% trace per point, max +150%), camera cover (half trace), XP (= trace weight, only when trace stays <100), cred, contract progress, one toast.
- Government hacks (Wipe, Plant Evidence, Seal Court Records): allowed on, or within 25 m of, a police station / court / city hall lot (`FB2SiteManager:FindSiteBySiteId` + `site:ToRelativeLocation(zoi:GetLocation())` vs `site:GetSize()`; sites are rotated). B1 sends the map's gov site ids (`world.get_loaded_sites`) when a big hack starts (`zt_govsites`); Dowon ids are the fallback. Refused → talk trace refunded + toast. Fail → no effect, trace spike (the hack's crime committed again).
- Rank gates (refusal toast + talk trace refund): 2 Lock Down, Pay Raise/Cut, Frame for Cheating, School Grades; 3 Plant Evidence, Get Fired; 4 Blackmail; 5 Remote Drive, Tip Off; 6 Court.
- Arrest: `interaction.started` of `Self_Police_Arrest` / `Police_Arrest_After` on a Zoi with a record that was reported or is at trace 100 → rank -1 (XP to that rank's floor), -20 cred, job lost.
- New hacks: **Blackmail** (talk; target household pays 400·mult, friendship -30), **Frame for Cheating** (talk; partner = best Romance >10 or the spouse from `world.list_characters`; partner→target Romance -50, Friendship -30), **Tip Off Police** (phone; last Zoi framed → their hacking trace to 100 + `buff.add Buff_Witness_Call_Police`), **Hack School Grades** (phone; household Child/LowTeen/HighTeen +30 exam prep via `FB2Script_School.Execute_AddExamPreparation`), **Seal Court Records** (phone, gov; removes the police report/search tags = open charges, clears `PendingImprisonment`), **Tap Camera Feed** (CCTV01 and JailCCTV01; lists up to 5 nearby Zois and their current interaction, resolved to display names on B1 via `l10n.get InteractionBag_DisplayInfo_<bag>_DisplayTextId`; off-lot it asks B1 to `entity.scan_characters`; 3 h half trace).
- "I'm hacking into the mainframe..." (or 3 alternates) as a speech bubble over the hacker when a big hack starts (`entity.show_speech_bubble` from B1 works although it's UserCheat).
- Talk hacks that end as `interaction.canceled` with reason `TalkFinish` are treated as finished (crime committed by Lua).
- Every toast is also printed to `inzoi_lua.log` as `[ZeroTrace] toast: …` (full text; `ui_find` cuts text at ~60 chars).
- Test hook: a `zt_dev_xp` Lua message (`"<id>|<xp>"`) to the B2 Zoi binding grants XP (the probe mod's B1 Main sends it with `inzoi.message.send_to_sim`). Mounting/unmounting the probe does NOT reset ZeroTrace module state.

### New data rows (saved in the project, in the package)
InteractionBag: `ZT_Phone_Contracts`, `ZT_Phone_TipOff`, `ZT_Phone_Grades`, `ZT_Phone_Court` (from Self_SmartPhone_Check, set like ZT_Phone_RemoteDrive), `ZT_Cam_Feed` (from Object_Change_State_Broken_to_Normal, set like ZT_Device_Overload, no finish scripts). InteractionBag_Talk: `ZT_Talk_Blackmail`, `ZT_Talk_Cheating` (from Co_Youth_Both_Break_Low_LovePoint, set like ZT_Talk_Frame, CoopId Co_Store_01). Hand-written Appends: Crime_Hacking behaviors Blackmail 30, Cheating 25, TipOff 20, Grades 25, Court 40, Cam 15; TalkSelection Conflict += Blackmail, Cheating; SelfCharacter Normal += 4 phone bags; CCTV01 (Normal, CCTVOnOff) and JailCCTV01 (Normal) += ZT_Cam_Feed.

### Verified in game (Modtest, 2026-12-02)
Toast prefix `[ZERO TRACE]`; Skim pay scales (500 → 1,030 at rank 8, 1,170 at rank 10); XP + rank up; rank gate refusal; Wipe success + firewall fail (trace 30 → 90); gov refusal off-site; **gov "near" pass 10 m outside the station lot**; Plant Evidence near the station; Tip Off (target trace → 100 + police buff; that buff brought officers in the arrest test); arrest penalty (rank 8 → 7, 10 → 9) with the vanilla arrest card; heat (HEAT x1.12, x1.38); Blackmail (700 Mew moved, friendship -30); Frame for Cheating (spouse Romance → -50, Friendship -30); Seal Court Records ("1 charge(s) dropped"); Camera Feed at the AZ store (bubble + feed toast, job step); contracts offer/status/drop/re-roll, steps, **JOB COMPLETE** payout (+700 +75 XP +4 cred); save/load of rank via tags; mainframe bubble; new names in menus (from the hand-patched installed export; the final package now ships the same names from the project).
Not verified: Hack School Grades effect (only the "no students" path; the test family's lot wasn't loaded), Court clearing a pending sentence (never occurred; the Cybercrime trial ends with a fine), Remote Drive / Hijack Car / staff hacks / Plant Messages / Overload / Bypass not re-run this session (code unchanged). **The Dec 2 game update had not shipped yet (Steam buildid 26264076, LastUpdated Nov 9) — re-run the full 21-hack smoke test after it lands.**

### Test gotchas learned
- Modtest's Mitchell has a pending Cybercrime trial and a pool schedule: his talks and queued hacks get pulled by `MoveToScheduleWithVehicle`, and the trial starts ~16:20 day 1001. Teleporting him to `Gangnam_Business_PoliceStation` puts him in the jail area (JailUseOnly objects, talks canceled). Use another Zoi (Connor Reyes 19135, works at Beat Code) and `movement_teleport` with X/Y/Z (world cm) for precise spots; just outside the station lot: X=136635 Y=-86266 Z=160.
- Crowd NPCs at night or on the street despawn (`SpawnerMove`) and cancel talks (`CoopCanceled`, `TalkTimeout`). Daytime + `movement_summon` + clear queue works best; check `entity_get_simulate_state`.
- `movement_teleport destination=<site id>` and teleports often pause the game: call `environment_pause enable=false` after.
- Runtime `data_patch` Appends to `Crime[Id=Crime_Hacking].CriminalBehaviors` don't take effect (crime behaviors are indexed at load); OSS/TalkSelection runtime Appends do.
- The game reads the installed `non_ufs/StringTableExport/*.json` and `non_ufs/JsonPatch/*.json` directly (plain, no hash), so quick data tests can edit the installed copy (overwritten by the next package).
- `entity_scan_objects` with Limit 100 through the MCP can crash the MCP connection (message too large); use `tools/game.ps1` with a max length instead.

## Earlier resume notes (2026-12-01, ~22:15)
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

## CAZ clothing: Gear E jacket, Opus2 version (2026-12-03)
- Build headless: `"C:\Program Files\Blender Foundation\Blender 4.5\blender.exe" -b --python assets/caz/build_gear_e_edgerunner_opus2.py` (~70 s). Writes `ZT_GearE_ChromaticEdgerunner_Opus2.blend`, FBX `SK_ZT_GearE_EdgerunnerJacket_Opus2` / `SK_ZT_GearE_TechUndershirt_Opus2` / `SM_ZT_Acc_CyberHUDVisor_Opus2`, renders `renders/caz/ZT_GearE_Edgerunner_Opus2_*` (incl. `_vsRef` side-by-side with the reference photos).
- Reference photos live in `Modding Dev/refs/gear_e/` (outside the public repo).
- Planned as a standalone CurseForge download. The user wants an exact match of the reference jacket, with "EMERGENCY" on the collar and the Zero Trace `>_` logo on the back. Gemini/Neon's `_Opus` files are untouched.
- `caz_tailor_opus.py` v2 helpers: convexify_torso / convexify_limb (roomy fit), gather_folds_random (sleeve bunching), render_reference_compare, `color="true_color"` renders.
- Neckline cut raised to z 154 (NECK_CO): at 152.2 it sliced holes in the shoulder tops beside the collar.
- Rays cast from above at |x| < ~13 fall through the neck opening; put shoulder-top probes at |x| >= 13.
- Open: foil reads grey under the studio light; check in game. Not yet imported to ModKit.

### Opus2 v9/v10 (2026-12-03)
- Shell is now woven EMT fabric (`co.woven_fabric` + `co.soft_fabric_wrinkles`, 16 cm tile, sheen 0.35), not leather.
- Cloth folds: `co.torso_folds(..., weight_fn=pocket_calm)` with `random_torso_folds(width_scale=1.8, depth_scale=1.35)`; folds fade out under the patch pockets (folds there made pocket rays miss -> yellow spike shards). Pocket `surf()` now rejects off-azimuth hits.
- Collar lower (back 8.6 cm, fronts ~12 cm, slight funnel); brushed-grey silver facing (`M_ZTEdgeO2_SilverFacing`) frames the holo panel and rolls down both front edges (zip teeth removed).
- Clasps: gunmetal rectangular loops on a black tab sewn inside the facing, 3 per side (z 136/116.5/104.5); LED clips removed.
- v11/v12: white bands nearly flat (ribbon thick 0.16 / lift 0.10, rib normal 1.4 x 0.6). Collar inside = big holo panel (t 0.08-0.93) with a PUFFY silver facing (v13): padded roll along the BOTTOM of the inside, ~7 cm tall at the front narrowing to ~3 cm at the nape (~1.2 visible), thin strip up each front edge; pushed 0.7 cm off the body so it never clips (`puff()` in build_collar, `bvh_body` param). Collar close-up render: `renders/caz/ZT_GearE_Edgerunner_Opus2_Collar_QA.png`.

## 3D Asset Pipeline & ModKit Import Complete (2026-12-03)
- **Private 3D Asset Backup Repo:** `https://github.com/ClintOxx/ZeroTrace-Assets` (`main`, commit `b446ac5`). Contains all Blender `.blend`/`.py` builders, FBX exports, packed textures, thumbnails, and QA renders (`ZeroTrace/assets/` is gitignored from the public repo).
- **CAZ Tailor v3 (`assets/caz/caz_tailor_opus.py`) & `_Ultra` Outfit Set:** Upgraded all 5 CAZ outfits (Outfits A–D + Gear E) to `_Ultra` with ARM Red-channel AO + geometric Contact AO, subdivided cloth geometry (`subdivide_garment`), sharp sculpted torso/limb folds, and Gear E lower-back 4-ribbed hem strip clipping fix. Baseline / `_Opus` / `_Opus2` versions preserved untouched.
- **All 29 New Asset Workspaces Imported, Textured, Validated & Saved in `ZeroTrace_B5204066` (31 total workspaces incl. `ZeroTrace` Script + `HackerManyeApp` UIMod; 257 textures, 73 materials, 29 meshes):**
  - **Build / Props (4):**
    - `ZT_BattlestationChair_333466` (`Chair04`, Gaming_DeskChair — 10 slots)
    - `ZT_ExecChair_7dc8fb` (`Chair02`, DeskChair — 6 slots)
    - `ZT_ProWorkstationDesk_0eb21d` (`Table02`, Desk — 13 slots)
    - `ZT_HoloPhoneDuo_6140c2` (`Phone01`, HomeOffice_Electronic — 15 slots)
  - **CAZ Gear E `_Ultra` (3):** `ZT_GearE_EdgerunnerJacket_0c5818` (`Jacket`), `ZT_GearE_TechUndershirt_de97bd` (`Top`, Mesh+DeformedMesh), `ZT_Acc_CyberHUDVisor_97af2f` (`AttachedAccessory`, `Glasses`)
  - **CAZ Outfit A `_Ultra` (5):** `ZT_OutfitA_TrenchCoat_9fa73f` (`Jacket`), `ZT_OutfitA_MockNeck_9f993f` (`Top`), `ZT_OutfitA_Trousers_85c50c` (`Bottom`), `ZT_OutfitA_CombatBoots_7a0af4` (`Shoes`), `ZT_Acc_MicroShades_6184c3` (`AttachedAccessory`, `Glasses`)
  - **CAZ Outfit B `_Ultra` (5):** `ZT_OutfitB_StealthHoodie_e115c2` (`Jacket`), `ZT_OutfitB_CrewTee_bad576` (`Top`), `ZT_OutfitB_SlimJeans_99ad33` (`Bottom`), `ZT_OutfitB_CanvasSneakers_9fbf3f` (`Shoes`), `ZT_OutfitB_TechBackpack_7920f2` (`SkinnedAccessory`, `M_Necklace001`)
  - **CAZ Outfit C `_Ultra` (6):** `ZT_OutfitC_SilverWindbreaker_6176c3` (`Jacket`), `ZT_OutfitC_NeonMeshTop_b8af71` (`Top`), `ZT_OutfitC_CargoPants_d209a4` (`Bottom`), `ZT_OutfitC_FingerlessGloves_282050` (`SkinnedAccessory`, `M_Bracelet001_001`), `ZT_OutfitC_PlatformSneakers_424e84` (`Shoes`), `ZT_Acc_WrapVisor90s_15c22b` (`AttachedAccessory`, `Glasses`)
  - **CAZ Outfit D `_Ultra` (6):** `ZT_OutfitD_UtilityCoat_4f4e9e` (`Jacket`), `ZT_OutfitD_InnerTop_c1e384` (`Top`), `ZT_OutfitD_SlimCargos_895113` (`Bottom`), `ZT_OutfitD_RuggedBoots_1ea23d` (`Shoes`), `ZT_OutfitD_SkullGaiter_4ab495` (`SkinnedAccessory`, `M_Necklace001`), `ZT_Acc_BlackCap_75cceb` (`AttachedAccessory`, `Head`)
- **ModKit Import Gotchas Learned:**
  - Always create workspaces with `open=True` and call `modkit_save` before switching workspaces (`open=False` workspaces do not persist `set_data_batch` changes and crash `open_workspace` on BUILD items).
  - Texture Format Migration modal only triggers when opening a workspace if newly referenced textures haven't been migrated yet: bulk-import all textures + create/wire all materials first, click **OK** once on the migration dialog, and all subsequent workspace opens run hands-free with zero popups.
  - For `Top`, `Bottom`, and `SkinnedAccessory`, set **both** `Mesh` and `DeformedMesh` so layering a jacket doesn't revert to vanilla meshes. For `SkinnedAccessory`, clone simple single-mesh books (`M_Necklace001`, `M_Bracelet001_001`) rather than multi-part `M_Custom_*` books.
- **Upcoming Standalone Mod Requests (Queued Next):**
  1. **Industrial Modern Style Desk** (`IndustrialModernStyleDesk_3D140964`) — **BUILT, IMPORTED & PACKAGED (2026-12-03)** into `H:\Documents\inZOI\Mods\Local\IndustrialModernStyleDesk_3D140964` (`BUILD SUCCESSFUL`, 31.6 MB `.ucas`). Clean item-free architectural arch desk (`75.0 cm` height, straight laminated wood grain UVs, `UCX_` colliders) in 4 hardwood finishes: `IndDesk_NaturalOak_012202`, `IndDesk_DarkWalnut_ff47ff`, `IndDesk_SmokedEspresso_6bfed8`, `IndDesk_HoneyTeak_3fc67f`.
  2. **Cyberpunk Style Edgerunner Jacket** (`CyberpunkStyleEdgerunnerJacket_BC430D28`) — **BUILT, IMPORTED & PACKAGED (2026-12-03)** (`CPEdge_Jacket_be7d7d`). Jacket-only (`bCustomizable: true`, `NumColorChannels: 3`) with 3 independent colorable zones (Zone 1 Red = Shell & Outer Collar with unmasked crisp white `EMERGENCY`; Zone 2 Green = Dedicated Inner Holo Collar + Bolster + Back `>_` Emblem with `Enable Emissive(G)` + `Emissive Power`; Zone 3 Blue = Hip Straps; `Custom Color Intensity = 1.0` set in ModKit Material Instance editor).
- **Pipeline Playbook:** Full Blender 4.5 → inZOI ModKit setup, texture rules, colorable CAZ recipe, and all 9 ModKit MCP gotchas documented in `ZeroTrace/ASSET_PIPELINE_GUIDE.md`.
- **All 3 Mods Updated in ModKit After Live QA (2026-12-03 night — READY TO REPACKAGE once icons are finalized):**
  - **CRITICAL 100× Static FBX Scale Bug Fixed:** `export_build_fbx` in `assets/scripts/inzoi_blender_utils.py` now uses `apply_unit_scale=True, apply_scale_options="FBX_SCALE_ALL"` (previously `apply_unit_scale=False` exported all static meshes 100× oversized — `19,200 cm` wide!). Re-exported & re-imported all 5 BUILD items (`SM_IndustrialModern_Desk_1to1`, `SM_ZT_ProWorkstation_Desk_1to1`, `SM_ZT_ExecChair_AAA`, `SM_ZT_Battlestation_Chair_AAA`, `SM_ZT_HoloPhone_Duo_1to1`) and all 4 static `AttachedAccessory` items (`*_1to1`) using fresh filenames so UE5 recomputed exact 1:1 cm `ObjectBP.size` (`192 × 84 × 75 cm` for desks, `70.3 × 73.1 × 121.9 cm` for Exec Chair, `122.7 × 161.4 × 208.8 cm` for Battlestation, `25.7 × 6.8 × 26.1 cm` for HoloPhone).
  - **CAZ Region & Clipping Fixes:** Patched `BodyRegions`/`CoveringRegions` on `CPEdge_Jacket_be7d7d`, `ZT_GearE_EdgerunnerJacket_0c5818`, `ZT_OutfitB_StealthHoodie_e115c2`, `ZT_OutfitC_SilverWindbreaker_6176c3` (no more floating hands or missing knees). Rebuilt Edgerunner jacket with collar rim/bolster clearance, rounded front harness curve, `thickness_clamp=0.85`, yellow sleeve interiors (zero dark lining slits), and unmasked crisp white `EMERGENCY` mask (`T_CPEdge_CollarPad_M.png`). Fixed `ZT_Acc_BlackCap_75cceb` `Head` socket height (`head_center.z + 10.5 cm`) and seamless tapered brim.
  - **AAA Furniture Upgrades (`ZeroTrace_B5204066`):** Rebuilt `ZT_ExecChair_7dc8fb` from 4 luxury reference photos (concave hourglass backrest + French seams, tailored headrest, 3D prism-faceted glossy horizontal-grain walnut side wings with explicit planar UVs, petal armrests, clean mirror-chrome 5-star base via `T_ZTChair_CleanChrome`, pebbled cognac leather). Fixed `ZT_BattlestationChair_333466` cushion piping clipping (`1.088 > 1.075` equator, dark charcoal leather piping instead of green, `cuts=14`, deep stealth charcoal pebbled leather).
  - **Pending Next:** (1) Replace dark catalog icons with bright ModKit viewport screenshots (user's call), (2) close inZOI (`inZOI*`) and repackage all 3 mods (`IndustrialModernStyleDesk_3D140964`, `CyberpunkStyleEdgerunnerJacket_BC430D28`, `ZeroTrace_B5204066`), (3) sync `ZeroTrace/mod/` (`pwsh ZeroTrace/tools/sync-mod.ps1`), commit locally, and push updated 3D sources to private `ZeroTrace-Assets`.

- **Battlestation Chair & CAZ Outfits A–D Fixes (2026-12-03 late, saved in ModKit & synced — repackage `ZeroTrace_B5204066` when ready):**
  - **Battlestation Chair (`SM_ZT_Battlestation_Chair_V2`):**
    - Fixed `T_ZTBattlestation_Screen_BC_ncl1_1` FBX texture clash by unlinking Blender `TEX_IMAGE` links during FBX export (`V2_IMPORT_HAD_NCL1_CLASH: False`).
    - Rebuilt `make_plush_eames_cushion` as a smooth superellipsoid and widened the carbon shell cradle + heelstop clearance (`TOTAL_CUSHION_OVERLAPS: 0`).
    - Replaced `Smart UV Project` (which shrank cushions to `1,824 cm/tile`) with real-world UVs on a single `UVMap` (`19.2 cm/tile` leather, `12.4 cm/tile` carbon, `40.7 cm/tile` steel, `[0..1]` OLED screen) and refined `T_ZTBattlestation_Leather_*` roughness/normals. Imported & wired all 10 slots in `ZT_BattlestationChair_333466`.
  - **CAZ Outfits A, B, C, D Jackets (`_Ultra`):**
    - Fixed missing shoulder-top holes beside collars/hood by raising `NECK_CO` (`152.0–152.2` → `156.4–156.8`) with neck-edge ease taper and BVH-snapped collar anchors (`shoulder_misses: 0` across all 4 jackets).
    - Fixed inner-elbow / underarm clipping in CAZ arm-down & elbow-flex poses via `co.inner_arm_weight` (trims rib-facing underarm puff & fold depth) + `co.elbow_crease_ease` (`+0.95 cm` front-inner elbow crease clearance) in `caz_tailor_opus.py`. Re-imported all 4 jacket FBXs into ModKit, re-assigned all material slots, saved, and synced.
    - Verified `ZT_OutfitC_NeonMeshTop_b8af71` is properly configured in **Tops → T-Shirts** (`GarmentTop`/`GarmentTopMesh`, `Mesh` + `DeformedMesh` set); Outerwear Windbreaker is jacket-only.

## >>> RESUME HERE (2026-12-08 evening): Animated Inner Collar, Jacket `EMERGENCY` Fix & Step 4 <<<

### Completed This Session (2026-12-08)
1. **HackerManye Phone App Overhaul (`ZeroTrace/app/hackermanye/` → ModKit `ui/HackerManye`, packaged & verified):**
   - Fixed Cohtml wheel scrolling (explicit `wheel` handler updating `scrollTop` + visible cyan scrollbars).
   - Added **Expand / Wide Mode (`↗` / `↙` in bottom bar)** toggling between compact phone rect and two-column wide view.
   - Added **First-Time New-User Onboarding Guide Popup (`?` in bottom bar)** persisted via `uimod.cfg_save` (`ui/guide_seen`).
   - Added unified **`HACKS` tab** (all hacks grouped by category, rank gates, live target counts, inline **Target Picker** when multiple targets are in range).
   - Upgraded **Radar** with a **20-second sticky cache** (`Signal fading`) so moving Zois/cars don't vanish mid-click, and rewrote all copy for clarity.
2. **Zero Trace Network Computer / Terminal Website UI (`ZeroTrace/app/terminal/` → ModKit `ui/ZeroTraceTerminal`, packaged & verified):**
   - Browser-style `https://zerotrace.onion/terminal` UI toggled with **`F9`**: Overview, 10-Rank Perk Tree, Dark Net Contracts, and Completed Mission History.
3. **Disguise, Device Distraction & Police Search/Evade (`workspace/lua/B2/ZeroTraceStealth.lua` + `workspace/lua/B2/Main.lua`, validated 0 errors, packaged & verified):**
   - Wearing Zero Trace / stealth gear grants 15%–35% Trace reduction & +15% police evade.
   - `ZT_Device_Overload` triggers a 120s distraction window (+20% police evade).
   - Arrests roll `20 + 6 × Rank`% + Disguise + Distraction (max 92%) evade check before busting; on success cancels arrest and removes `Buff_Witness_Call_Police`.
   - **Gotcha fixed:** Restored missing `Content/StringTableExport/*.json` files in ModKit; always edit Lua in `workspace/lua/` (ModKit overwrites `lua/` from `workspace/lua/` during packaging).
4. **Player Guide Created:** `ZeroTrace/PLAYER_GUIDE.md`.
5. **Packaged & Zipped (2026-12-08):**
   - `H:\Documents\inZOI\Mods\Local\ZeroTrace_B5204066` + `ZeroTrace_B5204066.zip` (`12/08 19:00`, 104.03 MB) — verified all 11 Lua scripts (`B1/Zoi/`, `B2/Zoi/`, `ZeroTraceStealth.lua`) and both UI apps (`HackerManye`, `ZeroTraceTerminal`).
   - `H:\Documents\inZOI\Mods\Local\CyberpunkStyleEdgerunnerJacket_BC430D28` + `.zip` (`12/08 18:45`, 23.71 MB).
   - Synced `ZeroTrace/mod/` via `sync-mod.ps1`.
6. **Windows Computer Use MCP Installed & Ready (active after Antigravity reload):**
   - Cloned & installed `sandraschi/windows-computer-use-mcp` (`v0.8.0`) in `H:\Documents\Modding Dev\Tools\windows-computer-use-mcp` via `uv sync` (`SMOKE TEST PASS`, display `3840x2160` @ 1.2× DPI).
   - Registered `"windows-computer-use"` in `C:\Users\thecl\.gemini\antigravity\mcp_config.json`.
   - Low-token companion skill at `C:\Users\thecl\.agents\skills\windows-computer-use\SKILL.md`.

### Completed This Session (2026-12-08 late evening)
7. **Animated Inner Collar (`M_CPEdge_CollarHolo_Anim`) Finished & Assigned:**
   - Fixed `windows-computer-use` MCP registration (`C:\Users\thecl\.gemini\config\mcp_config.json` -> direct `.venv\Scripts\python.exe` + `PYTHONPATH`) and patched `portmanteau_visual.py` (`format="jpg"` -> `"JPEG"` + `os.makedirs`).
   - Wired `M_CPEdge_CollarHolo_Anim` in ModKit Material Editor via `windows-computer-use`: `Panner (Speed Y = -0.35)` -> `Texture Sample (T_CPEdge_CollarHolo_D, Virtual Color)` -> `Multiply (B = 8.0)` -> `Emissive Color`, `Base Color = (0.007, 0.007, 0.007)`, `Roughness = 0.15`, compiled & saved (`21,880 B`).
   - Assigned `M_CPEdge_CollarHolo_Anim` to Slot 10 (`M_ZTEdgeU_CollarHolo`) on `CyberpunkStyleEdgerunnerJacket_BC430D28` (`CPEdge_Jacket_be7d7d`). (Kept `ZeroTrace_B5204066` self-contained with its own `MI_ZT_EdgeU_CollarHolo` to avoid cross-plugin references.)
8. **Jacket `EMERGENCY` Text & Crisp Woven Ripstop Fabric Fixed & Visually Verified (`assets/caz/build_gear_e_edgerunner_ultra.py`):**
   - Added thin 3D raised `EMERGENCY` stencil lettering (`EdgeU_CollarEmergencyText`, `lift=0.46 cm`, inward `solidify=0.16 cm`, UV `(0.125, 0.5)` on pure-white rib crest) assigned to `M_ZTEdgeU_WhiteRib` (Custom Color OFF -> always stays crisp pure white regardless of Main/Sub/Accent color).
   - Restored crisp aspect-ratio-matched woven EMT ripstop fabric on `YellowShell`, `CollarBack`, and `CollarPad` (mirrored to both `gear_e_edgerunner_ultra/` and `edgerunner_colorable/` with balanced weave alpha for UE5 Custom Color).
   - Visually verified in Blender renders (`ZT_GearE_Edgerunner_Ultra_BackCloseup_QA.png`, `ZT_GearE_Edgerunner_Ultra_QA.png`).
   - Imported updated 12 textures + `SK_ZT_GearE_EdgerunnerJacket_Ultra.fbx` into **both** `CyberpunkStyleEdgerunnerJacket_BC430D28` and `ZeroTrace_B5204066`, ran Texture Format Migration, repackaged both mods, and refreshed both `.zip` archives.

9. **42" Matrix Terminal Animated Green Code Shader & ZeroTrace Animated Collar Shader (`tools/make_anim_materials.py`, packaged & synced):**
   - Generated seamless 1024×1024 cascading neon-green hacker rain texture `ZeroTrace/assets/textures/build/T_ZT_MatrixRain_BC.png` and imported into `ZeroTrace_B5204066`.
   - Discovered ModKit's `Enter Console Command` supports `py "<script.py>"` for instant Unreal Python `MaterialEditingLibrary` authoring!
   - Created & compiled `M_ZT_MatrixScreen_Anim` (`T_ZT_MatrixRain_BC`, `Panner Y = -0.25`, `Emissive × 5.5`, `Roughness = 0.12`, `Base Color = 0`) → assigned to `ZT_BattlestationChair_333466` (`StaticMesh`, Slot 9) and `ZT_ProWorkstationDesk_0eb21d` (`StaticMesh`, Slot 3).
   - Created & compiled `M_ZT_EdgeU_CollarHolo_Anim` (`T_ZTEdgeU_CollarHolo_D`, `Panner Y = -0.35`, `Emissive × 8.0`, `Roughness = 0.15`, `Base Color = 0`) → assigned to `ZT_GearE_EdgerunnerJacket_0c5818` (`Mesh`, Slot 10) so ZeroTrace's jacket is 100% self-contained with the animated collar too.
   - Repackaged `ZeroTrace_B5204066`, refreshed `ZeroTrace_B5204066.zip`, and synced `ZeroTrace/mod/`.

### Completed This Session (2026-12-08 night)
10. **Step 4 Gameplay Upgrades (`workspace/lua/B2/ZeroTraceHacks.lua`, `B2/Zoi/ZeroTraceRemote.lua`, `B1/Zoi/ZeroTraceToast.lua`, `app/hackermanye/app.js`, validated 0 errors / 0 warnings):**
    - **Hack School Grades (Any Student):** Upgraded `ZeroTrace.grades(hackerId, targetId)` to target any specific nearby student (`Child`/`LowTeen`/`HighTeen`) picked in HackerManye (`AddExamPreparation +30` + `AddExamStudyBonus +15`), or auto-scan household -> lot visitors -> town roster (up to 3 students) when run on self. Radar now tags students with neon-green `stu` blips.
    - **Parked Car Phone-Trigger Fallback:** When `interaction.execute ZT_Car_Hijack` is rejected by the engine for a vehicle, HackerManye automatically falls back to `bridge/cmd` `hijack_car` -> B1 `hijackParkedCar` (attempts `EnterVehicle_Driver` if drivable; otherwise plays `Self_SmartPhone_Check` and runs an ECU/keyfob clone fallback for scaled Mew + `ZT_Car_Hijack` crime + contract step + ICE Breach mini-game).
    - **Idol Stage Sabotage & `RemoveFan` Tie-In:** Added `ZeroTrace.sabotageStage(hackerId, targetId)` (Rank 3, Trace 35, `ZT_Idol_Sabotage` in HackerManye `HACKS` + Radar quick-picker) — strips `Buff_Idol_StageReady_High/Mid/Low`, posts a Bubbly scandal (`SnsFeed_Scandal_*`), tanks reputation (`Fame_Middle_Reputation_Negative_High`), drains fans via `FB2Script_Fame:Execute_RemoveFan`, and triggers `STAGE SOUND BOARD` ICE Breach. Also upgraded `ZeroTrace.smear` to call `RemoveFan` on famous targets (`FamePoint > 0`).
    - **Disguise Trace Reduction Wired:** Wired `Stealth.disguiseBonus(hackerId)` (15%–35% Trace reduction when wearing ZeroTrace / stealth gear) directly into `ZeroTrace.afterHack`.
11. **Cyberpunk Ping Trace Lines & Hack Animations/VFX (`app/hackermanye/app.js`, `style.css`, `B1/Zoi/ZeroTraceToast.lua`, `B2/Main.lua`):**
    - Added **`PING NETWORK (TRACE LINES)`** button on the Radar tab: triggers an 8-second animated cyan/magenta sonar pulse wave (`hm-ping-wave`), color-coded animated SVG dashed trace lines (`hm-trace-svg` / `hm-trace-line`) from center to every detected node, direct click-to-hack Target Action Picker on Radar rows, and live 3D world telemetry speech bubble (`// PING SENT: N network node(s) traced.`) via `zt_ping_fx`.
    - Added phone-deck flick animation (`Self_SmartPhone_Check`) + speech bubble (`zt_hack_anim`) for app-triggered hacks (`grades`, `idol_sabotage`) and **Panic Wipe** alert bubble when wiping records at Trace >= 75.
12. **In-Game Visual & Runtime QA (`Modtest` `20261202-094022`):**
    - Verified `ZeroTrace_B5204066` loads cleanly (`[B1] [ZeroTrace] B1 ready`, `[B2] [ZeroTrace] B2 ready`, 0 Lua errors).
    - Visually verified **Edgerunner Jacket (`ZT_GearE_EdgerunnerJacket_0c5818`)** on Mitchell (`20522`, Everyday outfit): vibrant EMT yellow ripstop fabric, crisp white reflective stripes, glowing animated cyan inner collar, lime hip webbing, zero clipping or floating hands while walking.
    - Placed both `ZT_BattlestationChair_333466` and `ZT_ProWorkstationDesk_0eb21d` cleanly in Build Mode (`Dowon Villa`, 1:1 scale, valid pricing & placement).
    - **Important Multi-Mod Note Observed:** When other script mods (`VelvetZoi`, `AutoModConflictManager`) register `B1/B2 Zoi:*` bindings after `ZeroTrace`, the engine routes `Zoi:*` messages only to the last-registered binding. Keeping ZeroTrace enabled without conflicting `Zoi:*` mods (or loading ZeroTrace last) ensures `ZeroTraceToast` and `ZeroTraceRemote` receive all `send_to_sim`/`send_to_client` messages.

### >>> RESUME HERE (2026-12-09): Ready for CurseForge Creation & Publish <<<
- **Manifest & Docs Cleaned (2026-12-09):**
  - Removed `"Watch Dogs style"` wording from `Meta/mod_manifest.json` and updated `author` / `CreatedBy` to `BlueDreamMods` in both `Meta/mod_manifest.json` and `ZeroTrace_B5204066.uplugin`.
  - Updated `curseforge/description.md` with all 24 hacks, HackerManye phone app (Expand Mode, Guide, Unified Hacks, Sticky Radar + Cyberpunk Ping trace lines, ICE Breach), `F9` Zero Trace Network Terminal, Disguise & Police Evade, and all 29 original 3D assets.
  - Synced `ZeroTrace/mod/` and pushed to GitHub (`ClintOxx/HackerManye---Zero-trace-Inzoi-`).
- **CurseForge Status:** Authenticated as `BlueDreamMods` (`id: 146815626`). No ZeroTrace mod created on CurseForge yet (existing mods: `Mod Conflict Checker(MCC)`, `Industrial Modern Style Desks`, `Cyberpunk Style Edgerunner Jacket`).
- **Remaining to Publish on CurseForge (contest deadline 2026-12-13 23:59 UTC):**
  1. Confirm thumbnail image (`curseforge/thumbnail_512.png` or a custom 1:1 ≥400×400 image) and release changelog.
  2. Repackage `ZeroTrace_B5204066` once more so the updated `mod_manifest.json` and `.uplugin` are baked into the `.zip` (or use `modkit_cf_publish` after `modkit_cf_create_mod` + `modkit_cf_update_uplugin`).
  3. Create the CurseForge project (`modkit_cf_create_mod`), link the returned `mod_id` (`modkit_cf_update_uplugin`), and upload/publish!
