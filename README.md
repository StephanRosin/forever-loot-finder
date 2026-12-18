# Forever Loot Finder

A gear finder for WoW: Forever. Pick a class, one of its specs and an equipment slot, and the list shows every
dungeon and raid drop, world drop, dungeon quest reward (blue and better) and crafted item that suits them, sorted by
points for the spec (trinkets' Use effects counted at 75%; the weights can be changed per class and spec
under Options → Advanced), with where to get it. "Better than worn" compares each item with what you wear in that slot: **Upgrade**
(more for the role, no less of its main stat) or **Alternative** (about as good, or a judgement call such as less
healing but more spirit). A search button on every slot of the character window opens the list for that slot.

Clicking a row opens a panel beside the list: the zone's map with the dungeon's entrance marked and the boss as a
3D model, or the quest and its giver, or the profession, skill and reagents under an animated
scene of the profession, with the reagents' auction house prices (Auctionator's, or the addon's own Scan button
on the auction house). Hovering a row shows what it gives or
takes against the worn item, stat by stat. Styled like the other Forever addons, registered with Forever Themes.
English and German.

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
