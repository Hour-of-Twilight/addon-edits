# Changelog

## Unreleased

- Added a Catalyst filter in Settings with 20 named entries. Matching equipment in the default and ElvUI bags is marked with animated gold autocast sparks. The filter is saved per character and works independently of the bag upgrade arrows.
- Redesigned Settings with separate Display and Bags cards. The Catalyst selector moves below its checkbox in narrow windows.
- Matched the How It Works guide to Settings with dark backgrounds and gold borders. The guide keeps its scrollable layout and illustrated bag-arrow examples.

- Fixed inflated Stat Rolls and Overall Roll on improved items. The addon now subtracts each stat's upgrade bonus shown in the tooltip before comparing it with the original roll range, even when the improved value falls within that range. The gold bag arrow uses the corrected Overall Roll.
- Verified in-game on Jawbone, Lament of the Lasting Night with `Improved: 10%`. Overall Roll changed from 72% to 53%. Build Score stayed at 325.5.

## 1.0 — December 9, 2026

This release updates the HoT Stat Weights addon previously distributed through the Hour of Twilight launcher. The addon manifest now declares version **1.0** for interface 30300.

### Build profiles and saved settings

- Keep up to five named builds per character. On the first login after updating, the addon migrates the character's existing stat priorities, armor priority and preferred armor type into **Default**. The previously selected build is restored on subsequent logins.
- Use the **Build Profiles** card at the top of Build Score to switch profiles. Changing profiles refreshes the sliders, equipment comparisons and green bag arrows. The controls stack in narrow windows.
- **New profile** creates and selects a clean build. Main and secondary stat priorities and armor priority start at zero. Preferred armor starts at **Any**. **Rename** changes the active profile's name. Empty or duplicate names are rejected.
- **Delete profile** asks for confirmation by name. At least one profile must remain. **Reset weights** also asks for confirmation and clears the active profile's main, secondary and armor priorities while preserving its preferred armor type.
- Export and Import use the active profile. Existing HOTSW1 build codes are supported. Discovered secondary stats, minimap visibility and position, compact mode and bag-arrow visibility are shared across the character's profiles.

### Bag indicators and tooltips

- A green arrow in the **top-right** of a bag slot means the item has a higher Build Score than the equipment it would replace. It uses the tooltip's equipment comparison, including ring, trinket and weapon slots.
- A gold arrow in the **top-left** marks an orange Overall Roll. The threshold is the displayed, rounded average of **90% or higher** across stats with variable ranges. Fixed stats are excluded. Both arrows can appear on one item.
- The gold arrow uses a dedicated texture with a dark backing for contrast on light item art. Indicators are integrated with the stock bags and the launcher's ElvUI bag frame. Bag, equipment and item-data events refresh visible indicators.
- Enable **Compact mode** to show just Overall Roll and Build Score when available. It hides individual stat rows. **Hide bag arrows** switches off both addon indicators independently of compact mode. Both options are off by default.

### Options and in-game help

- **Options → AddOns → HoT Stat Weights** opens the version and credits page, with three child pages: **How It Works**, **Build Score** and **Settings**. The home page credits Phil and OpenAI Codex and can display the version and credits when the client cannot read addon metadata.
- Build Score contains the profile selector, stat and armor priorities, and build sharing. The minimap button opens Build Score directly. The old `/hotsw` command has been removed.
- Settings brings together minimap-button visibility, compact tooltips and bag-arrow visibility. These choices are saved per character.
- How It Works is a scrollable English guide with wrapping text, highlighted terms and illustrated examples of each arrow and both together. It explains stat ranges, separate priority pools, secondary-stat discovery, equipment comparisons and profile sharing.
- The guide includes the full Build Score formula and a worked example: 36 main-stat points + 10 secondary-stat points + 10 armor points = 56. A matching armor type raises that to 61.6. Compared with 56 equipped points, the tooltip shows a 10% upgrade.
