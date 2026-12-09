# HackerManye: Zero Trace — Player Guide & Feature Reference

Welcome to **HackerManye: Zero Trace**, a cyberpunk hacking overhaul for **inZOI** featuring a custom smartphone app, a Dark Net terminal website, 23+ hacks, 10 hacker ranks, procedural contracts, an ICE Breach mini-game, stealth disguises, device distractions, police search/evade, custom furniture, and 5 hacker outfits.

---

## 1. Quick Start — How to Play

1. **Open the HackerManye Phone App:**
   - Open your Zoi's smartphone and tap the **HackerManye** icon in the app grid.
   - On first launch, the **Zero Trace Field Guide** pops up automatically (reopen anytime with the **`?`** button in the bottom bar).
   - Tap **`↗`** in the bottom bar to toggle **Expanded Wide Mode** for a larger, two-column layout. Use your mouse wheel to scroll any tab.
2. **Open the Zero Trace Network Terminal (Computer / Battlestation):**
   - Press **`F9`** anytime to open the **`zerotrace.onion`** browser terminal (Overview, 10-Rank Perk Tree, Dark Net Contracts, and Completed Mission History).
3. **Run Your First Hack:**
   - **From the Phone App:** Go to the **HACKS** tab. Hacks that work anywhere show **READY**; hacks that require a nearby device, door, camera, register, car, or adult Zoi light up in **green** with the count of targets in range. Tap a hack to run it (if multiple targets are nearby, a **Target Picker** lets you choose).
   - **Directly in the World:** Click on devices (TVs, PCs, fridges, appliances), doors/gates, CCTV cameras, shop POS registers, parked household cars, or talk to adult Zois under **Conflict** / **Business**.
4. **Beat the ICE Breach Mini-Game:**
   - Major hacks trigger an **ICE Breach** alert. Open the HackerManye app within **60 seconds** and click the hex pairs in order before the timer runs out.
   - **Win:** Scrubs **50% of the Trace** from that hack.
   - **Fail / Timeout / Close Early:** Adds extra Trace and Heat.
   - **Skip:** No bonus, no penalty.

---

## 2. Core Systems

### Hacker Ranks & Progression (Ranks 1–10)
Every clean hack and completed contract awards **XP** and **Street Cred** (saved automatically with your Zoi).

| Rank | Title | XP Needed | What Unlocks / Scales |
|---:|---|---:|---|
| 1 | Script Kiddie | 0 | Core hacks (Skim Funds, Overload Device, Bypass Lock, Tap Camera, Hack Register, Hijack Car, Plant Messages, Boost on Bubbly, Wipe Record) |
| 2 | Lurker | 100 | **Lock Down Door**, **Smear on Bubbly**, **Frame for Cheating**, **Pay Raise / Pay Cut**, **Hack School Grades** (+15% payout, 18m Radar) |
| 3 | Packet Sniffer | 250 | **Plant Evidence** (Gov), **Get Them Fired** (+30% payout, 22m Radar) |
| 4 | Phreaker | 450 | **Blackmail**, 2-step Dark Net Contracts (+45% payout, 26m Radar) |
| 5 | Grey Hat | 700 | **Remote Drive**, **Tip Off Police** (+60% payout, 30m Radar) |
| 6 | Black Hat | 1,000 | **Seal Court Records** (Gov) (+75% payout, 34m Radar) |
| 7 | Ghost | 1,400 | 3-step High-Value Contracts (+90% payout, 38m Radar) |
| 8 | Netrunner | 1,900 | **-1 ICE Breach difficulty tier** (+105% payout, 42m Radar) |
| 9 | Zero-Day | 2,500 | +120% payout, 46m Radar, high police evade |
| 10 | Zero Trace | 3,200 | **0% Gov firewall fail chance**, +135% payout, 50m Radar, max evade mastery |

### Trace, Heat & Government Lots
- **Trace (0–100):** Every hack adds Trace (cools by **3 per in-game hour**). Hitting **100** files a police report and brings officers to arrest you.
- **Network Heat (0–6):** Hacking rapidly builds Heat (cools 0.5/hr). Above Heat 2, Trace gain is multiplied.
- **Government Range Lock:** **Wipe My Record**, **Plant Evidence**, and **Seal Court Records** require standing inside or within **25 meters** of a Police Station, Courthouse, or City Hall. Until Rank 10, government firewalls have a chance to block your hack (`5% × (10 - Rank)`).

### Disguise, Device Distraction & Police Search/Evade
- **Stealth Disguises:** Wearing Zero Trace / stealth gear (Hoodie, Trench Coat, Edgerunner Jacket, Gaiter, Visor, Micro Shades, Cap) reduces Trace gain by **15%–35%** and adds **+15% Police Evade chance**.
- **Device Distraction:** Running **Overload Device** creates a **120-second distraction window** that draws nearby attention and adds **+20% Police Evade chance**.
- **Police Search & Evade:** When police try to arrest you, the mod rolls an evade check (`20% + 6% × Rank` + Disguise + Distraction, up to **92%**).
  - **Evaded:** Arrest is canceled, police witness buff is cleared, and you slip away!
  - **Caught:** Rank drops by 1, Street Cred drops by 20, and your active contract is lost.

### Dark Net Contracts & Sticky Radar
- **Contracts (`JOBS` tab or `F9` Terminal):** Procedural 1–3 step missions targeting real Zois, businesses, and objects nearby. Complete all steps within 24 in-game hours for bonus **Mew + XP + Street Cred**.
- **Sticky Radar (`RADAR` tab):** Scans devices, doors, cameras, registers, cars, and Zois within `10 + 4 × Rank` meters. Moving targets stay cached for **20 seconds** (`Signal fading`) so they don't vanish mid-click.

---

## 3. Complete Hack Reference

| Category | Hack | Min Rank | Trace | Effect |
|---|---|---:|---:|---|
| **Phone / Remote** | Skim Funds | 1 | 25 | Siphon Mew into household funds (scales with Rank) |
| | Hack School Grades | 2 | 25 | +30 exam prep for students in your household |
| | Tip Off Police | 5 | 20 | Maxes trace & calls police on the last Zoi you framed |
| | Remote Drive | 5 | 25 | Take control of a nearby driven car (100m). Press `C` → Exit Vehicle to disconnect |
| **Government (25m)** | Wipe My Record | 1 | 30 | Resets crime scores & clears wanted tags |
| | Seal Court Records | 6 | 40 | Drops open police charges & pending sentences |
| **Devices & Doors** | Overload Device | 1 | 10 | Breaks TV/PC/appliance & creates a 120s distraction (+20% evade) |
| | Bypass Lock | 1 | 15 | Grants a 3-hour Master Key buff to open locked doors |
| | Lock Down Door | 2 | 20 | Locks a door to Nobody for 6 hours (use again to unlock) |
| | Tap Camera Feed | 1 | 15 | Spies on nearby Zois & cuts Trace gain in half for 3 hours |
| | Hack Register | 1 | 40 | Drains 1,000+ Mew from a shop POS register |
| **Vehicles** | Hijack Parked Car | 1 | 30 | Unlocks and steals a parked household-owned car |
| **Social (Adult Zois)** | Plant Messages | 1 | 20 | Spoofs texts from their phone to hurt friendships |
| | Boost on Bubbly | 1 | 15 | Bot fan campaign on Bubbly (+reputation) |
| | Smear on Bubbly | 2 | 25 | Leaks fake scandals on Bubbly (-reputation) |
| | Frame for Cheating | 2 | 25 | Sends fake affair evidence to their partner (-50 Romance) |
| | Plant Evidence (Gov) | 3 | 35 | Plants hacking logs on target Zoi near a government lot |
| | Blackmail | 4 | 30 | Extorts Mew from their household (-30 Friendship) |
| **Business (Staff/Cust)** | Ruin Their Visit | 1 | 15 | Scrambles a customer's order & tanks satisfaction |
| | Pay Raise / Pay Cut | 2 | 20 | Edits an on-duty employee's salary level |
| | Get Them Fired | 3 | 35 | Sends an anonymous tip that gets the employee fired |

---

## 4. Custom Assets Included
- **Build Furniture & Props (4):** Battlestation Hacking Chair, Executive Hacker Chair, Pro Workstation Desk, HoloPhone Duo.
- **CAZ Hacker Outfits (5 Full Sets + Accessories):**
  - **Gear E:** Chromatic Edgerunner Jacket, Tech Undershirt, Cyber HUD Visor
  - **Outfit A (Matrix-inspired):** Trench Coat, Mock Neck, Trousers, Combat Boots, Micro Shades
  - **Outfit B (Stealth Hoodie):** Stealth Hoodie, Crew Tee, Slim Jeans, Canvas Sneakers, Tech Backpack
  - **Outfit C (90s Cyber):** Silver Windbreaker, Neon Mesh Top, Cargo Pants, Fingerless Gloves, Platform Sneakers, Wrap Visor
  - **Outfit D (Vigilante):** Utility Coat, Inner Top, Slim Cargos, Rugged Boots, Skull Gaiter, Black Cap
