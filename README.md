# Forever Loot Finder

A gear finder for WoW: Forever. Pick a class, one of its specs and an equipment slot, and the list shows every
dungeon and raid drop, world drop, dungeon quest reward (blue and better) and crafted item that suits them, sorted by
points for the spec (trinkets' Use effects counted at 75%; the weights can be changed per class and spec
under Options → Advanced), with where to get it.

Choose one loot filter for your character. **All** shows every matching item. **Upgrades only**
compares against equipped gear and wearable items in your bags, keeping improvements that preserve
your main stat. **With alternatives** also includes close calls such as more points at the cost of
some spell damage. A search button on every slot of the character window opens the comparison for that slot.

Click a row to open its details on the right. Rows stay the same height while you browse.
Scroll the panel to see additional sources and item effects. Depending on the source, it shows
the zone's map with the dungeon's entrance marked and the boss as a
3D model, or the quest and its giver, or the profession, skill and reagents under an animated
scene of the profession, with the reagents' auction house prices (Auctionator's, or the addon's own Scan button
on the auction house). Hovering a row shows what it gives or
takes against the comparison item, stat by stat. The tooltip identifies items from your bags.
Typing a name searches all items, pauses the slot and filters and shows absolute points. Clear the
search to restore the previous comparison. Use the arrow on Dungeons or Raids to choose instances. Styled like the other Forever addons, registered with Forever Themes.
English and German.

## Layouts

Open the **Layout** menu next to the window title to switch views. Your choice is saved for the account.
All views share the search, filters, sorting, item details, tier sets and shopping list.

- **Original** keeps the compact window and is the default.
- **Shadow** places the class and spec selectors above the portrait and 15 equipment slots around it.
  Each of the 31 specs has its own portrait.
  Click a slot or its bar to filter the list. Opening an item keeps the
  bars and comparison visible and puts its source inside the window. Colours follow your theme.
- **Loot Atlas** lets you isolate a source on the map. Click the same marker again for all source types.
  The source buttons still support combinations and instance selections.
- **Prism** displays the same upgrade bars above the slots. Click a bar to focus on that slot.

Shadow and Prism show the highest positive point gain per slot. An asterisk marks an alternative,
such as an item that loses spell damage but gains enough hit to score higher. **Upgrades only**
excludes alternatives. Selecting a slot or opening an item keeps every bar visible. During a global
search or when viewing another class, the bars show absolute scores. Both layouts keep a fixed width.
In the three wider layouts, hover to preview an item and click to keep its details open. In Prism,
the details take the place of the preview. **Dungeon upgrades** near the loot filters opens a separate
window for dungeon and raid upgrades.

## Tier sets

The **Tier sets** tab compares T0, T0.5 and T1 for your character's selected spec. Each total shows the change
in points for equipping the full set, keeping any pieces you already wear and leaving other slots alone.
T1 has six pieces, so your wrists and belt stay equipped. Each row shows one independent swap against worn gear.
Items in bags and the regular loot filters have no effect here. Pick a tier or use **Upgrades only** to narrow the list.

Raid gear appears under its normal name. For T1 shoulders, hands, legs and feet the matching
**(crafted)** item has its own row in both Loot and Tier sets. Each variant is scored, filtered and
sorted independently. The full set comparison uses just the six raid pieces. Wearing either version
counts toward the set. Open a row for the boss or recipe and add that exact item to the shopping list.
The shopping list search groups both versions under one name and offers a choice of source.

The crafting panel shows the recipe, requirements and materials. Prices and totals cover only missing
quantities. **Add missing materials to shopping list** sets a target for one craft, including what is
already in the bags. Repeating the action preserves larger goals and does not add quantities together.

Both comparisons include known stat bonuses gained or lost and use the same hit limits as the finder when
dynamic weights are on. Special effects without a stat value are outside the score. A missing total means the
client has not supplied the stats for every piece. The class and role variants in `Tiers.lua` use the Forever
item and set IDs from WoWSims and DungeonJournal.

## Data

The addon reads loot tables while playing and supplements them with the snapshots below.

- **AtlasLoot Classic Forever** (required): boss drops from `AtlasLootClassic_DungeonsAndRaids` and crafted items
  from `AtlasLootClassic_Crafting`, world epics from `AtlasLootClassic_Collections` (all load on demand, not in
  combat), drop chances from its drop rate data.
- [Del'lynar's Effects](https://www.wowhead.com/forever/object=665113/dellynars-effects) in the 10-player Barrow Deeps
  raid replaces conflicting AtlasLoot entries for ten items. Rates marked ~ are estimates from December 2026.
- **Wowhead Forever** (snapshot in `Source.lua`): blue and purple world drops from level 30; trinkets' Use effects
  as stats in `Rules.lua` (`Rules.ON_USE`), both read by hand from its tooltips; where recipes come from
  (`Recipes.lua`: drop, quest, vendors with faction, and the recipe item of Forever's new crafts).
- **DungeonJournal** (required): its dungeons' quests and their reward items, the dungeon entrances on the world
  map, the bosses' model ids.

The stat weights in `Rules.lua` use [WoWSims Forever](https://github.com/wowsims/forever/tree/50a41dde69561c2b34c49141a60b592b0ccd10bb) (MIT).
Most specs use its presets. Mage and warlock weights come from DPS simulations and protection paladin weights
from threat simulations. Holy paladins, restoration druids and restoration shamans use the addon's healing profiles.
Priest healers and tanks can switch between sources.

For your own DPS specs, the hit cap accounts for the gear you replace, including any set bonus you lose.
The spec's weights for a point of hit below the cap and a point of crit stay the same throughout the rotation.
Options → General → Advanced lets you turn the cap off or set custom weights.
The filter checks effect text for items without plain stats and waits for the client to load missing item data.

## Development

    tests/run                    # Lua 5.1, as in the game
    ./install "<WoW>/_forever_/Interface/AddOns"
    tools/package                # dist/ForeverLootFinder-<version>.zip
    blender -b --factory-startup -P art/<profession>.py -- <dir>   # 40 frames, 512x384 (Cycles)
    python3 art/pack.py <dir> <profession> Media/Professions       # two 2048 sheets
    tools/release release "<changelog>"    # bump ## Version first; needs ## X-Curse-Project-ID in the TOC
