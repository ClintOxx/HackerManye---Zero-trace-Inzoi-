# HackerManye - Zero Trace

**Hack the city from your phone and terminal. Build a name on the Dark Net. Just don't leave a trace.**

Turn your Zoi into an underground netrunner: skim funds, wipe police records, frame rivals, blackmail targets, smear or boost reputations on Bubbly, sabotage idol stages, lock down doors, tap CCTV feeds, hijack parked cars, and remotely take over other drivers. Every hack raises your **Trace**. Hit 100 and the police come for you — unless your disguise, distraction, and rank help you evade arrest. Clean work earns **XP** and **Street Cred**, climbing **10 Hacker Ranks** to unlock stronger exploits, bigger payouts, and multi-step Dark Net Contracts.

Includes the **HackerManye** native smartphone app, the **`F9` Zero Trace Network Terminal**, and **29 original cyberpunk-inspired 3D outfits, accessories, and animated Matrix-screen hacker furniture items**.

---

## Quick Start

1. Install and enable **HackerManye - Zero Trace** in your inZOI mod manager (with Lua script mods enabled), then load any save.
2. Open your Zoi's smartphone and tap the **HackerManye** app icon on the home screen (a built-in **Field Guide** opens on first launch; reopen anytime via **`?`**).
3. Press **`F9`** anytime to open the **Zero Trace Network Terminal** (`https://zerotrace.onion/terminal`) for your full 10-Rank Perk Tree, Contracts, and Mission History.
4. Launch hacks directly from the **HACKS** or **RADAR** tabs in HackerManye — or click directly on your Zoi, nearby devices, doors, CCTV cameras, shop registers, parked cars, and adult Zois (*Conflict* / *Business* menus).
5. Watch the `[ZERO TRACE]` toast after each hack for your **Trace /100**, XP, and contract progress.

---

## 📱 The HackerManye Phone App

A neon synthwave hacker terminal that lives directly **in your phone's native app grid** (compatible with phone-paging mods like *inZOI Smartphone Extended*):

- **STATUS:** Hacker Rank (1–10), XP progress bar, Street Cred, Trace /100, Network Heat pips, payout multiplier, government firewall odds, and Camera Cover timer.
- **HACKS:** Unified catalog of all hacks grouped by category, showing Rank gates, Trace cost, live target counts in range, and an inline **Target Picker** when multiple targets are nearby.
- **JOBS:** Accept or abandon procedural 1–3 step Dark Net Contracts with live step checkboxes and payout bonuses.
- **RADAR & CYBERPUNK PING:** Live sticky sweep (20-second fading signal cache so moving Zois and cars stay clickable) with color-coded blips and ICE levels. Hit **`⚡ PING NETWORK`** to fire a sonar pulse with animated glowing **trace lines** from your Zoi to every node in range and click any target row to hack it immediately. Range grows **+4 m per Rank**.
- **LOG:** Timestamped alert history, color-coded (cyan info, amber warning, red danger).
- **ICE Breach Mini-Game:** Major hacks trigger an **ICE Breach** alert. Open HackerManye within 60 s and tap the hex code sequence in order before the timer runs out. Win to scrub **50% of that hack's Trace**; lose (or close mid-breach) for extra Trace and Heat; skip for no change.
- **Expand / Wide Mode (`↗` / `↙`):** Toggle between the compact phone overlay and a spacious two-column dashboard anytime.

---

## 💻 Zero Trace Network Terminal (`F9`)

Press **`F9`** in-game to toggle the browser-style Dark Net terminal (`https://zerotrace.onion/terminal`):
- **Overview:** Full hacker dossier, Trace status, and live telemetry.
- **10-Rank Perk Tree:** Inspect every unlock from Rank 1 (*Script Kiddie*) to Rank 10 (*Zero Trace*).
- **Contracts & Mission History:** Review active Dark Net jobs and completed operations.

---

## 🏆 Hacker Rank, Stealth & Police Evade

- **Rank 1–10** (*Script Kiddie* → *Zero Trace*): Clean hacks and Dark Net Contracts earn XP and Street Cred. Every rank adds **+15% payout bonus**, **+4 m Radar range**, and lowers government firewall failure risk (45% at Rank 1 → **0% at Rank 10**).
- **Disguise Bonus:** Wearing Zero Trace stealth/hacker outfits and accessories reduces Trace gain by **15%–35%** and adds **+15% police evade chance**.
- **Device Distraction:** Overloading a nearby appliance creates a **120-second distraction window** (+20% police evade chance).
- **Police Search & Evade:** When police move in to arrest you, Zero Trace rolls an evade check (`20 + 6 × Rank`% + Disguise + Distraction, capped at 92%) before busting. On success, you slip away and clear `Buff_Witness_Call_Police`.
- **Busted?** Getting arrested costs **1 Hacker Rank**, **20 Street Cred**, and cancels any active contract.

| Rank | Unlocks |
|---|---|
| **1** | Skim Funds, Wipe My Record, Plant Messages, Boost on Bubbly, Overload Device, Bypass Lock, Hack Register, Hijack Parked Car, Ruin Their Visit, Tap Camera Feed |
| **2** | Lock Down Door, Pay Raise / Pay Cut, Smear on Bubbly, Frame for Cheating, Hack School Grades |
| **3** | Sabotage Idol Stage, Plant Evidence, Get Them Fired |
| **4** | Blackmail |
| **5** | Remote Drive, Tip Off Police |
| **6** | Seal Court Records |

---

## ⚡ All 24 Hacks

### 📱 Phone & Remote
| Hack | What It Does | Trace |
|---|---|---|
| **Check Contracts** | Accept, inspect, or drop procedural 1–3 step Dark Net Contracts | 0 |
| **Skim Funds** | Siphon +500 Mew into your household (scales with Rank) | 25 |
| **Hack School Grades** | Patch school servers for +30 exam prep & +15 study bonus — target any nearby student in HackerManye, or auto-boost household/town students | 25 |
| **Tip Off Police** | Send an anonymous tip on the last Zoi you framed — maxes their Trace and alerts police | 20 |
| **Remote Drive** | Take over a car another Zoi is driving within 100 m (drive with **WASD**, press **C → Exit Vehicle** to disconnect) | 25 |
| **Wipe My Record** 🏛️ | Clears your crime scores and active police search tags (Panic Wipe alert at Trace ≥ 75) | 30 |
| **Seal Court Records** 🏛️ | Drops open police charges and pending court sentences | 40 |

### 💬 Social, Bubbly & Idol Sabotage (Adults)
| Hack | What It Does | Trace |
|---|---|---|
| **Plant Messages** | Spoof texts to damage a Zoi's closest friendship | 20 |
| **Boost on Bubbly** | Run a bot fan campaign on Bubbly to raise a Zoi's public reputation | 15 |
| **Smear on Bubbly** | Leak scandals on Bubbly to tank reputation (and strip fans from famous targets) | 25 |
| **Frame for Cheating** | Send fake affair texts to their romantic partner or spouse | 25 |
| **Sabotage Idol Stage** | Wipe stage-ready prep buffs, leak a Bubbly scandal, tank reputation, and drain fans (`RemoveFan`) | 35 |
| **Plant Evidence** 🏛️ | Plant hacking logs on a Zoi so they get booked for hacking too | 35 |
| **Blackmail** | Extort Mew directly from their household (scales with Rank); tanks friendship | 30 |

### 🏙️ World Objects & Vehicles
| Hack | Works On | What It Does | Trace |
|---|---|---|---|
| **Overload Device** | TVs, PCs, laptops, fridges, stoves, washers… | Breaks the device and distracts nearby Zois/police for 120 s | 10 |
| **Bypass Lock** | Doors, gates | Grants digital Master Key access for 3 hours | 15 |
| **Lock Down Door** | Doors, gates | Locks everyone out for 6 hours (use again to unlock) | 20 |
| **Tap Camera Feed** | Security cameras (CCTV) | Reports nearby Zois' activities and halves Trace gain for 3 hours | 15 |
| **Hack Register** | Shop POS registers | Drains +1,000+ Mew from the till (scales with Rank) | 40 |
| **Hijack Parked Car** | Parked cars | Bypass immobilizer and drive off — includes automatic HackerManye phone fallback (ECU/keyfob clone for scaled Mew) | 30 |

### 🏪 Household Businesses (Staff & Customers)
| Hack | What It Does | Trace |
|---|---|---|
| **Get Them Fired** | Anonymous tip to the manager; removes the employee | 35 |
| **Pay Raise / Pay Cut** | Adjusts an employee's salary level up or down | 20 |
| **Ruin Their Visit** | Scrambles a customer's order and tanks satisfaction | 15 |

🏛️ = Government hack (must be within **25 m** of a Police Station, Courthouse, or City Hall).

---

## 🧥 29 Original 3D Assets Included

- **Build Mode / Hacker Gear (4):**
  - **Battlestation Chair** (with live **animated cascading green Matrix code** 42" curved OLED screen)
  - **Pro Workstation Desk** (with live **animated Matrix code** monitor array)
  - **Executive Chair** (sculpted walnut & cognac leather)
  - **HoloPhone Duo** (desk prop)
- **Create a Zoi — 5 Full Hacker Outfits & Accessories (25):**
  - **Gear E Edgerunner Set** (with **animated glowing cyan holo inner collar**, crisp 3D `EMERGENCY` lettering, woven ripstop fabric, Tech Undershirt, Cyber HUD Visor)
  - **Outfit A (Phantom):** Trench Coat, Mock Neck, Trousers, Combat Boots, Micro Shades
  - **Outfit B (Ghost):** Stealth Hoodie, Crew Tee, Slim Jeans, Canvas Sneakers, Tech Backpack
  - **Outfit C (Acid):** Silver Windbreaker, Neon Mesh Top, Cargo Pants, Fingerless Gloves, Platform Sneakers, 90s Wrap Visor
  - **Outfit D (Operator):** Utility Coat, Inner Top, Slim Cargos, Rugged Boots, Skull Gaiter, Matte Black Cap

---

## Compatibility & Good to Know

- **Player-Only:** Only the Zoi you control can hack; NPCs never run hacks autonomously.
- **Append-Only Data Patches:** Menus, Bubbly posts, and crime behaviors are added via Append patches (no vanilla overrides), designed to sit cleanly alongside crime/police mods.
- **Multi-Mod Script Note:** Because inZOI routes `Zoi:*` Lua bindings to the last-loaded mod registering `Zoi:*`, if you use other script mods that also bind `Zoi:*`, load **HackerManye - Zero Trace** last so its phone app bridge and toasts receive all events.
- **Persistence:** Rank, XP, Street Cred, and career counters are saved with your game via hidden entity tags (`ZT_*`). Active contracts and Heat reset on reload.
- **Requires:** inZOI with Lua script mods enabled.
