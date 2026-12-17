# Hour of Twilight Compatible Addons

A collection of World of Warcraft addons patched to work with the **Hour of Twilight** private server. Hour of Twilight has custom class and spell changes that can break standard addon behavior — this repo tracks the fixes applied to make these addons compatible.

## Addons

### Bagnon Suite

- **Bagnon** — Unified bag/inventory viewer
- **Bagnon_Config** — Configuration UI for Bagnon
- **Bagnon_Forever** — Caches inventory data for offline viewing
- **Bagnon_GuildBank** — Extends Bagnon to the guild bank
- **Bagnon_Tooltips** — Adds cross-character item count tooltips

### Details Suite

- **Details** — Damage/healing meter
- **Details_3DModelsPaths** — 3D model path data for Details
- **Details_ChartViewer** — Chart display plugin
- **Details_DataStorage** — Persistent data storage for Details
- **Details_DeathGraphs** — Death log and graph display
- **Details_EncounterDetails** — Per-encounter breakdown
- **Details_SunderCount** — Sunder Armor application tracker
- **Details_TimeLine** — Timeline display plugin
- **Details_TinyThreat** — Compact threat display

### DragonUI Suite

- **DragonUI** - Retail-style interface with an editor mode
- **DragonUI_Options** - DragonUI configuration panel

### DiabolicUI

- **DiabolicUI** — Diablo III-style interface: health and split mana/Focus globes, action bars, unit frames,
  minimap, chat and tooltips (by Lars Norberg, MIT)

### ElvUI Suite

- **ElvUI** — Comprehensive UI replacement framework
- **ElvUI_AddOnSkins** — Skins other addons to match ElvUI
- **ElvUI_CustomTags** — Additional unit frame text tags
- **ElvUI_CustomTweaks** — Extra ElvUI configuration options
- **ElvUI_Enhanced** — Feature enhancements for ElvUI
- **ElvUI_OptionsUI** — ElvUI configuration panel
- **ElvUI_ToxiUI** — ToxiUI profile/layout for ElvUI

### X-Perl UnitFrames Suite

- **XPerl** — X-Perl unit frames core, shared by all the frames below
- **XPerl_Player** / **XPerl_PlayerPet** / **XPerl_PlayerBuffs** — Player, player pet and player buff frames
- **XPerl_Target** / **XPerl_TargetTarget** — Target, focus and target's target frames
- **XPerl_Party** / **XPerl_PartyPet** — Party and party pet frames
- **XPerl_RaidFrames** / **XPerl_RaidPets** — Raid and raid pet frames
- **XPerl_RaidAdmin** / **XPerl_RaidHelper** / **XPerl_RaidMonitor** — Raid tools (roster check, tank targets, raid health monitor)
- **XPerl_ArcaneBar** / **XPerl_CustomHighlight** — Cast bars and custom highlighting
- **XPerl_Options** / **XPerl_Tutorial** — Options panel (`/xperl`) and tutorial

### WeakAuras Suite

- **WeakAuras** — Custom on-screen alerts for buffs, cooldowns, procs and more
- **WeakAurasOptions** — WeakAuras configuration panel
- **WeakAurasArchive** — Stores old versions of auras for WeakAuras' update feature
- **WeakAurasModelPaths** — 3D model path data for the WeakAuras model picker

On Hour of Twilight, the **Load** tab includes **Talent Loadout**. Enable it and choose a saved
loadout, or click the checkbox again to select multiple loadouts. Selections use the character's
loadout IDs, so renaming a loadout preserves the condition; check the selection when importing
an aura from another character.

### Other

- **Bejeweled** — Bejeweled minigame
- **Clique** — Click-casting on unit frames, bound from the spellbook
- **CompactRaidFrame** — Compact raid unit frames
- **CraftingQoL** — Gear Forge Extended and Gem Recycler in one: a self-filling scrapper that scraps 36 at once, favourite items, your last catalysts put back after each craft, gems recycled one key press at a time, and a bigger Jewelcrafting window with gem research (`/grc`)
- **Grid** — Compact party/raid frame grid (ships its own Ace2 libraries)
- **Healium** — Party/raid frames with click-to-heal spell buttons
- **HoT_StatWeights** — Roll quality of each stat in item tooltips, and a Build Score from your stat priorities (`/hotsw`)
- **HoT_UIBridge** — Custom bridge addon for Hour of Twilight server-specific APIs
- **Peggle** — Peggle minigame
- **pw_unitframes** — Alternative unit frame addon
- **TBag** — All-in-one bag and bank window with automatic sorting
- **VuhDo** / **VuhDoOptions** — Click-heal raid frames and their options panel

## Installation

1. Clone or download this repository or automate this through our launcher.
2. Copy the addon folders you want into your WoW `Interface/AddOns/` directory:
   ```
   World of Warcraft/Interface/AddOns/
   ```
3. Launch Hour of Twilight and enable the addons in the character select screen.
