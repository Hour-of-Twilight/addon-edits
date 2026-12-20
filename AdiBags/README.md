# AdiBags HoT

AdiBags HoT is a 3.3.5 backport and Hour of Twilight-maintained edition of AdiBags. It arranges bag and bank items into searchable sections using filters.

**Version:** 1.0 HoT

**Game interface:** 30300

## Features

- Filters for equipment, item sets, junk, quest items, item categories, ammunition, soul shards, manual sections, and free space.
- Item search and sorting, bag tidy and replacement controls, an equipped-bag panel, and character-token display.
- Manual and anchored layouts, plus an LDB data source for free bag space.
- Item-level display, armor grouping by type and primary attribute, and HoT-compatible item-upgrade indicators.
- An Account Bank button in the AdiBags bank window that opens or closes the panel, plus independent virtual-stack settings for trading and the bank.

The character-money frame and bank-slot purchase prices are intentionally omitted for the HoT client.

## Configuration and tips

- Use `/adibags` or `/ab`, the Blizzard addon panel, or right-click the LDB launcher to open configuration.
- Use the manual filter to create sections, then drag items onto section headers to reassign them.
- To highlight new items without moving them into a dedicated section, move the New Items filter later in the filter order.
- Some upstream companion filters, such as Outfitter or PeriodicTable integrations, are separate addons. Check that a companion module supports this 3.3.5 client before installing it.

## Localization and limitations

Some category names depend on LibBabble-Inventory-3.0 translations. If categories are incorrect in your locale, check the library's translation coverage.

AdiBags is designed around the current character's unified bags and personal bank; it is not an alt-inventory viewer and does not support guild-bank sorting. It does not scan item tooltips to infer binding, known recipes, or character restrictions, since tooltip data can be asynchronous and scanning adds cost to bag updates. Configuration provides focused filters and manual sections rather than a full custom filter/section editor.

## Troubleshooting and feedback

Item and set tracking depends on game events and item data becoming available. If tracking behaves unexpectedly, include the exact steps to reproduce it, the item or set involved, and any relevant errors when reporting the issue.

Report bugs and compatibility problems in the [Bengele2/addon-edits issue tracker](https://github.com/Bengele2/addon-edits/issues). See [CHANGELOG.md](CHANGELOG.md) for the Sattva backport history and HoT release changes.

## Credits and sources

- **Original AdiBags addon:** Adirelle and the [AdiAddons/AdiBags](https://github.com/AdiAddons/AdiBags) contributors.
- **WoW 3.3.5 backport and its historical features:** Sattva, in [Sattva-108/AdiBags](https://github.com/Sattva-108/AdiBags).
- **Hour of Twilight edition and HoT-specific maintenance:** bengel2, in [Bengele2/addon-edits](https://github.com/Bengele2/addon-edits).
- **Design inspiration:** Nargiddley's Baggins.
- **Bundled libraries and localization:** Their respective authors and license notices are retained in `libs/` and the localization sources; please refer to those files for their individual credits.

The HoT edition builds on Sattva's backport; the changelog distinguishes that inherited history from changes made for Hour of Twilight.
