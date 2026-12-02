# JugoUI

A modern, minimal UI for World of Warcraft: unit frames, raid frames, nameplates, cast bars,
action bars, chat, minimap, tooltips, bags and a set of PvP and PvE helpers, all in one flat, matte
dark style with a single accent colour and one settings window.

Current version: **1.9.1 "Tracker"** – see [CHANGELOG.md](CHANGELOG.md) (German) for the
history.

## Supported clients

| Client | Interface | TOC |
|---|---|---|
| Retail – Midnight 12.1.5 | 120105 (PTR 120107) | `JugoUI.toc` |
| Mists of Pandaria Classic 5.5 | 50504 | `JugoUI_Mists.toc` |
| Cataclysm Classic 4.4 | 40402 | `JugoUI_Cata.toc` |
| Wrath Classic 3.4 / Titan Reforged | 30405 / 38002 | `JugoUI_Wrath.toc` |
| Burning Crusade Classic (Anniversary) 2.5 | 20506 | `JugoUI_TBC.toc` |
| Classic Era 1.15 | 11509 | `JugoUI_Vanilla.toc` |
| WoW Forever 1.60 | 16001 | `JugoUI_Forever.toc` |

Retail is the main target. The classic clients load a reduced module set (no arena modules on
Classic Era and Forever, the PvE module only on Retail and Mists) and use compatibility shims for
missing APIs.

## What it does

**Combat UI**
- **Unit frames** – player, target, focus, pet, target-of-target and boss frames with portrait
  (2D / 3D / class icon), class resources, auras that can be moved separately, own cast bars,
  heal prediction, threat and a "big debuffs" display for important crowd control.
- **Raid frames** – optional party/raid frames with role/leader/ready-check/marker icons, dispel
  highlighting, range fade and sorting. Blizzard's own frames stay the default and come back
  untouched when the module is switched off.
- **Nameplates** – restyled plates with stacking, target emphasis, execute glow, threat colours,
  own DoTs, crowd-control icon, a cast bar that shows whether the cast can be kicked, quest
  markers, arena numbers and a healer cross.
- **Cast bars** – player, target and focus, latency zone, channel ticks, empower stages and an
  interrupt flash.
- **Action bars** – Blizzard's bars restyled, or fully custom bars (paging, forms, keybinds, proc
  glow, range colouring) built on LibActionButton.
- **Buffs, debuffs and private auras** – a movable buff/debuff display, plus anchors for Blizzard's
  hidden encounter ("private") auras.
- **Combat feedback** – incoming damage and healing floating over the player frame.

**Interface**
- **Chat** – styled frame, search/copy window, clickable links, class colours, own timestamps.
- **Minimap**, **tooltips** (extra lines for health, target, item level, spec, M+ score),
  **bags** (skinned stock bags with item level and junk marker), **XP / reputation bar**,
  **data bar** (gold, durability, FPS, latency, bags, friends, guild, time, coordinates),
  **objective tracker** skin, **cooldown numbers**, **cursor ring**, **combat fade** and a
  cinematic **AFK screen**.
- **Visibility rules** - for each element (player / target / focus frame, raid frames, buffs, chat,
  minimap, data bar, objective tracker) choose when it is shown: always, in combat, out of combat, with a
  target, in a group, in instances, not while mounted. Only the transparency changes, so it is safe in combat.
- **Profile per specialization**, **style presets** (Slate, Graphite, Glass, Midnight, Contrast) and
  `/jugo restore`, which puts back every game setting (CVar) JugoUI changed.
- **Cooldown Manager skin** (optional, off by default, Retail) - the cell look of the action bars on Blizzard's
  Cooldown Manager icons and bars; everything it changes is put back when you switch it off.
- **Skins / theme** – one accent colour (presets for class, faction, expansions) repaints the
  settings window and every module.
- **Quality of life** – auto repair (guild funds optional), sell junk, fast loot, quests, invites,
  summons, duels, cinematics, camera distance, easy delete.

**PvP**
- **Arena enemy frames** (spec, class-coloured health, trinket / racial / dispel cooldowns, cast
  bar, target-of-target, Blizzard's own diminishing-returns tray) with a test mode.
- **Trinket, immunity and kick-lockout** icons on the target and focus frame; **party trinkets**.
- **Arena alerts** – healer in CC, stealth, feign death, precognition, queue countdown and pop sound.
- **Smart tab** (Tab picks players only in arena and battlegrounds), low-health warning,
  **buff reminder**, loss-of-control alert.
- Offensive enemy-cooldown tracking is closed by Blizzard on Retail 12.0.7+ and stays inactive there.

**PvE**
- **Mythic+ dashboard** (timer, enemy forces, bosses, deaths, affixes), **pull timer**
  (`/pull 8`), **raid tools** (ready check, role poll, convert to raid, world markers), battle-rez
  and Bloodlust status, combat/encounter timer, **Great Vault** preview.

## Installation

JugoUI is distributed on **[Wago Addons](https://addons.wago.io/addons/jugoui)** (use the Wago app to install and
update it) and as a zip on the **[GitHub releases page](https://github.com/JugoBetrugoTV/JugoUI/releases)**.

Manual install:

1. Download the zip and extract it to `World of Warcraft/_retail_/Interface/AddOns/` (or the folder of
   your classic client).
2. The folder must be named `JugoUI`.
3. Start the game or type `/reload`.

Releases are built by GitHub Actions: pushing a tag like `v1.9.1` runs the tests, packages the addon
(`.pkgmeta`) and uploads it to GitHub and Wago. `python Tools/build_zip.py` builds the same zip by hand.

## Settings

Open the settings with `/jugo`, a click on the minimap button, the JugoUI entry in the Addon Compartment (Retail; right click = unlock / lock all), or *ESC → Options → AddOns →
JugoUI* (also a JugoUI button below the game menu).

- Every setting can be found with the **search box** – it looks through the names and
  descriptions of all options and jumps to the one you pick.
- **Unlock All** shows every movable element; drag it, then **Lock All**. Positions are saved.
- Modules are switched on and off with the cards on the *General* page or the checkbox at the top
  of their page – this takes effect at once for almost every module.
- **Role profiles** (Tank / Healer / DPS) save and restore a complete layout.
- **Profiles → Export / Import** copies the settings as text. The import reads data only; it never
  runs code.
- The interface language follows the game client (German client → German, everything else →
  English) or can be set under *General → Language*.

### Chat commands

| Command | |
|---|---|
| `/jugo` | open the settings |
| `/jugo status` | list the modules and their state |
| `/jugo enable` / `disable` / `toggle <module>` | switch a module |
| `/jugo reset` | reset to defaults |
| `/jugo taint on` / `off` | write Blizzard's taint log (`Logs/taint.log`) to find what tainted a Blizzard frame |
| `/jugo restore` | put back every game setting (CVar) JugoUI changed |
| `/jugo restrict on` / `off` | force Midnight's secret-value restrictions for testing (Retail), then `/reload` |
| `/jugo version`, `/jugo debug` | client / version info, debug mode |
| `/pull <seconds>` (`/jugopull`) | pull countdown, `/pull 0` cancels |
| `/jugovault`, `/jugomplus` | Great Vault preview, Mythic+ dashboard preview |
| `/jugoarena test` / `lock` / `reset` | arena frame test mode, lock, reset position |
| `/jugobuffs`, `/jugocastbar` | `unlock` / `lock` / `reset` the buff and cast bar positions |

## Settings are kept

Settings live in the SavedVariable `JugoUIDB`, one profile per character. Profiles from earlier
versions are picked up unchanged; schema changes go through numbered migrations. A character
without a saved profile starts from the recommended profile in `Core/DefaultProfile.lua`.

## How it is built

- **Core-managed modules.** Every module is created with `Core:CreateModule(name, true)`; the Core
  starts and stops it, so switching it off removes its events, timers and frames' effects again.
  Anything a module changes in Blizzard's UI (hidden frames, CVars, bar art) is restored on disable.
- **Combat-safe.** Protected frames and CVars are only touched out of combat; a change requested in
  combat is applied right after it (`Util.AfterCombat`).
- **Midnight-ready.** Enemy health, casts and aura details are "secret values" in restricted
  content: they are passed straight to the status bars, cooldown frames and filters that accept
  them and never compared or computed.
- **Events per unit.** Frames listen to the units they show, not to every unit in the game.
- **Crisp lines.** `JugoUI.Px(n)` converts to real screen pixels, so 1px borders stay 1px at any UI
  scale. Shared frame colours live in `JugoUI.Surface`.
- **Tests.** `python Tools/tests/run_all.py` runs every suite (Lua with a stubbed WoW API via `lupa`),
  a type fuzz over all module settings, and the two scanners below. `Tools/global_scan.py` reads the
  bytecode and reports leaked globals, unknown API names and method-name typos.
- **API lint.** `python Tools/api_lint.py` flags globals removed in 12.1.5, arithmetic on unit
  values (secret in restricted content) and aura queries that bypass `JugoUI.SafeAuras`.
- **One text system.** User-visible text goes through `JugoUI.T`; a language is one table in
  `Locales/` (`JugoUI.Locale.Register`).

```
Core/            bootstrap, database, utilities, design tokens, skin art
Core/Config/     the settings window (layout engine, panels, search, import/export)
Locales/         translations
Modules/         one folder per module
Libs/            embedded libraries
```

## Look

"Flat Dark Minimal": matte surfaces in three brightness steps, 1px hairline borders, no glow,
gradient or drop shadow, and the theme colour as the only accent. The font is Arial Narrow
(CJK clients keep Blizzard's font). Colours, fonts and surfaces are defined once in
`Core/Design.lua` / `Core/Utilities.lua`; modules read them from there. Everything icon-like or
frame-like is a "cell" (`Util.AddCell`): a matte body, a 1px ring that carries the state (debuff
type, class colour, quality ...) and the content one pixel inside - the action-bar look, used by
action buttons, buffs, debuffs, aura icons and unit frames alike.

## Libraries

Ace3 (AceAddon, AceEvent, AceDB, AceConsole, AceHook, …), LibActionButton-1.0,
LibSharedMedia-3.0, LibCustomGlow-1.0, LibDBIcon-1.0, LibDataBroker-1.1, LibRangeCheck-3.0,
CallbackHandler-1.0, LibStub.

## License

MIT, see [LICENSE](LICENSE).

## Author

**JugoBetrugoTV**
