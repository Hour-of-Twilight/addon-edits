# Changelog

This file summarizes Sattva's documented 3.3.5 backport history and the changes in the HoT edition. HoT changes are compared with [Sattva-108/AdiBags](https://github.com/Sattva-108/AdiBags), source revision `d8b49ed` (2025-07-09).

## 1.0 HoT — 2026-12-20

- Added configurable armor grouping by armor type, primary attribute, or both; primary-stat grouping is the default. Existing armor grouping settings are migrated, and per-item-link stat results are cached.
- Added the HoT item-upgrade indicator, using the client's tracked equipment slots and matching its arrow art and placement. Refreshes on HoT item-level updates and clears when disabled.
- Used `TrueLevel` for character-level item color comparisons where HoT's `UnitLevel` reports item level.
- Added a bank-specific virtual-stack policy, separate from trading; existing profiles inherit their trading choice until a bank choice is saved. Disabled merging non-stackable items by default.
- Added an Account Bank button to the AdiBags bank window that toggles the panel and marks its launch as coming from the bank frame so opening it does not close the banker session.
- Made the New Items filter directly enableable in its options, clear glows when disabled, and avoid unnecessary resets and full filter redispatches when bags reopen.
- Limited automatic junk classification to poor-quality items, routed items labeled Junk into Miscellaneous, retained user include/exclude lists, and removed redundant default overrides.
- Enabled subclass sections by default for consumables, gems, glyphs, miscellaneous items, recipes, and trade goods; adjusted quest-filter ordering. Section widths now accommodate their header text.
- Removed money-frame loading and bank-bag purchase prices for the HoT client.
- Updated addon credits and metadata for this edition and removed Sattva-specific GitHub metadata from the TOC.

## Sattva 3.3.5 backport history

Summarized from Sattva's changelog and README:

- **2023-04-04 — Initial backport:** prepared AdiBags for the WoW 3.3.5 client. The backport README also records bag replacement controls, item-level display, less-jumpy categories, and a fix for items being repeatedly marked new.
- **2023-04-15 — Bag controls:** added a mouseover menu for configuration, manual filtering, and anchor actions; improved bag positioning and manual-filter layout.
- **2023-04-17 — Item levels:** added the item-level plugin.
- **2023-05-02 — Defaults and extensions:** disabled TidyBags auto-set by default and added support for external AdiBags plugins.
- **2023-05-09 — Anchor behavior:** added menu shortcuts for switching and locking layout modes, resetting positions, and swapping manual-mode clicks.
- **2023-05-31 — Skins:** added options for bag appearance, including fonts, size, borders, and background.
- **2023-06-03 — UI and compatibility:** improved bag layout and item categorization; added skin reset and font controls, item-level text styling, and an Immersion compatibility fix. The changelog also documented a workaround for ElvUI font-color conflicts.
- **2023-06-04 — Masque:** added experimental Masque support.
- **2025-07-09 — Upstream follow-up:** corrected the disabled state of newly added options in source revision `d8b49ed`.
