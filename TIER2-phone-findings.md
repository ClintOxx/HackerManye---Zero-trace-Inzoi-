# Tier 2: how phone-app mods put an app in the native phone (2026-12-01)

> **Superseded (2026-12-02):** game build 27076420 added an official UI-mod trigger,
> `{"type":"mobileapp","title":...,"icon":"icon.png","action":"show"}`, which puts the app's icon in the
> native phone grid and shows the HTML view when it is tapped. HackerManye uses that trigger. The
> Zoigram/Dreami-style Lua icon injection described below is no longer used or needed. Current
> design, data paths and gotchas: HANDOFF.md, section "Tier 2: HackerManye phone app".


Studied (read only, not run): Zoigram v1.2 (Nexus 1474), `H:\Downloads\Mods\Zoigram 1474 1.2 2026-09-25T13-53Z yPcsQzf1e\InzoiSocial_YV6DPJ`. Its Lua is plain text (bundled into `lua/B1/PhoneIntegration.lua`, ~745 KB). Smartphone Extended's Lua is encrypted. Learn the technique only; write our own code.

## Key finding: it is NOT a UI Mod
- The in-phone app is **B1 Lua building native UMG widgets**, not HTML. No `ui_injection` trigger is used. Zoigram's `ui/` apps are an always-on network bridge (passthrough) and an HTML phone proof that isn't the default.
- That's why it works with Smartphone Extended: the icon goes into the native app grid, which Smartphone Extended pages. Overlay icons (ZashApp) show on every page, so avoid them.

## Hook points (game build 322888; check again on the current build)
- Binding: B1 `Zoi` `*` script with `on_begin`, `on_tick(self, owner, dt)`, `on_end`, `on_lua_message`. Bound B1 `on_tick` does tick there (our earlier "bound on_tick didn't show a toast" was likely something else).
- Find the phone: `UE.UWidgetBlueprintLibrary.GetAllWidgetsOfClass(ctx, arr, INZOI.UB1SmartphoneWidget.StaticClass(), false)` → the visible one with a valid `.WBP_Mobile`. Poll every ~2 s until found, then ~0.25 s while registered.
- Widget path: `phone.WBP_Mobile.WBP_Mobile_AppIcon_Message` → parent (icon column) → parent (dock) → parent = `B1VerticalBox_App` (the home menu) → parent = `B1CanvasPanel_181`. App grid = child `B1WrapBox_App_Middle` of the menu. Close button = descendant `WBP_Common_CloseButton`. Assert each name and bail out cleanly if the layout changed.
- Add the icon: `apps:AddChildToWrapBox(iconRoot)` (a SizeBox ~64x89: button with a 56 px image plus a 13 pt label).
- App screen: `canvas:AddChildToCanvas(screen)`, copying the menu slot's anchors/offsets, ZOrder 20. On open: collapse the menu and close button, show the screen. On close: restore the saved visibilities.
- Widgets: `UE.NewObject(UE.UTextBlock/UButton/USizeBox/UBorder/UVerticalBox/UHorizontalBox/UOverlay/UImage .StaticClass(), outer, uniqueName)`. Button clicks: `button.OnClicked:Add(outer, fn)`. Rounded panels: brush `DrawAs=4` with `OutlineSettings.CornerRadii`.
- Images: embed PNG bytes in Lua and call `UE.UKismetRenderingLibrary.ImportBufferAsTexture2D(outer, bytes)`. No asset cook needed.
- Hot-reload safety: prefix every widget name (e.g. `ZeroTrace_IconRoot_`), and on register remove leftovers with that prefix from the grid and canvas.
- Close when `phone:IsVisible()` goes false; re-find if the phone widget is replaced.
- Mod folder at runtime: `UE.UPluginBlueprintLibrary.GetPluginBaseDir('<ModId>')`.

## Dreami v0.9.5.3 (Nexus 1534): a hybrid
`H:\Downloads\Mods\Dreami Mod 1534 v0.9.5.3 ...\DayDream_763BB5E0`. All Lua **and** UI files are encrypted (`IZUI` header; the UI manifest says `"encoded": true`), so only the layout can be learned:
- B1 Lua bound to Zoi `*`: `Zoi.DreamiIcon` (35 KB, almost certainly the native-grid icon, same idea as Zoigram), plus mood/words/photos helpers. B2 `Main.lua` holds the game logic.
- The app screen is an **HTML UI Mod** (`ui/phone`, ~65 JS modules, custom font): `always_on` + `overlay`, plus `game_event` triggers (skill.level_changed, relationship.level_changed, zoi.married, zoi.divorced, ...) to react to the game.
- Also ships a cooked pak (objects) and JsonPatches, all in one mod folder. So Lua + UI Mod + data in one package is normal.
- Packaging encrypts UI files as well, so our HTML would be protected the same way.

## Two working patterns
| | Zoigram: all native UMG | Dreami: Lua icon + HTML app |
|---|---|---|
| Icon in the phone grid | yes (Lua) | yes (Lua) |
| App screen | UMG widgets built in Lua | HTML/CSS/JS overlay |
| Look | native, limited styling | anything CSS can do (neon, glitch, animation, mini-game) |
| Lua ↔ screen data | direct (same Lua) | needs a bridge (game events / `uimod.cfg_*` / CLI); unknown how Dreami does it |
| Risk | lower | the bridge, and placing the overlay exactly over the phone screen |

**Recommendation:** go hybrid like Dreami. Use the Zoigram technique for the icon. When the icon is tapped, B1 Lua hides the native menu and signals the HTML app, which draws the HackerManye screen over the phone's screen rect. That's the only way to get the synthwave look and a real mini-game. First Tier 2 spike: prove the Lua → UI signal and a positioned overlay. If it fails, fall back to all-UMG.

## What this means for our plan
- Build the HackerManye app as B1 Lua UMG in `ZeroTrace_B5204066` (new B1 Zoi-bound script, or extend `B1/Zoi/ZeroTraceToast.lua`). No UIMod workspace is needed, so it's the same Lua mod and clearly counts for the contest.
- Data bridge: B1 app ↔ B2 game state through the existing `send_to_sim` / `send_to_client` messages (already used for toasts and Remote Drive).
- Styled alerts, radar list, contracts tab and mini-game are all UMG widgets drawn inside the phone screen.
- Test with Smartphone Extended installed (`H:\Downloads\Mods\InZOI Smartphone Extended V1.1.1 ...\PhonePages_8WTSDW` → copy to `Documents\inZOI\Mods\InGame`), plus at least one other phone app, to check icons coexist.
