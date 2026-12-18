-- Tests for Forever Loot Finder. Run with tests/run (Lua 5.1, as in WoW).
local M = dofile("wowmock.lua")
local ROOT = ADDONDIR
local ADDON = "ForeverLootFinder"

local pass, fail = 0, 0
local function check(label, got, want)
    if got == want then
        pass = pass + 1
    else
        fail = fail + 1
        print(("  FAIL %-55s -> %s   (want: %s)"):format(label, tostring(got), tostring(want)))
    end
end
local function section(name) print(name) end

-- Items ----------------------------------------------------------------------
local function item(name, quality, ilvl, req, loc, classID, sub, stats, extra)
    local t = { name = name, quality = quality, ilvl = ilvl, reqLevel = req, equipLoc = loc, classID = classID,
        subClassID = sub, stats = stats }
    for k, v in pairs(extra or {}) do t[k] = v end
    return t
end
local HEAL, DMG = "ITEM_MOD_SPELL_HEALING_DONE_SHORT", "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT"
M.items = {
    [101] = item("Eye of Divinity", 4, 66, 60, "INVTYPE_TRINKET", 4, 0, { [HEAL] = 35, [DMG] = 12 }),
    [102] = item("Spell Ring", 3, 60, 55, "INVTYPE_FINGER", 4, 0, { [HEAL] = 20, [DMG] = 20, ITEM_MOD_INTELLECT_SHORT = 5 }),
    [103] = item("Plate Helm of Might", 4, 66, 60, "INVTYPE_HEAD", 4, 4,
        { ITEM_MOD_STRENGTH_SHORT = 20, ITEM_MOD_STAMINA_SHORT = 15, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 10 }),
    [104] = item("Robe of Healing", 4, 63, 58, "INVTYPE_ROBE", 4, 1,
        { [HEAL] = 33, [DMG] = 11, ITEM_MOD_INTELLECT_SHORT = 15, ITEM_MOD_SPIRIT_SHORT = 10, RESISTANCE0_NAME = 70 }),
    [105] = item("Agile Cloak", 3, 60, 55, "INVTYPE_CLOAK", 4, 1, { ITEM_MOD_AGILITY_SHORT = 10, ITEM_MOD_ATTACK_POWER_SHORT = 20 }),
    [106] = item("Mystic Trinket", 3, 61, 50, "INVTYPE_TRINKET", 4, 0, {}, { tip = { "Use: Restores 500 health." } }),
    [208] = item("Bracers of Aim", 4, 61, 55, "INVTYPE_WRIST", 4, 4, { ITEM_MOD_HIT_RATING_SHORT = 10 }),
    [107 + 100] = item("Blank Spaulders", 4, 61, 60, "INVTYPE_SHOULDER", 4, 1, {}),
    [107] = item("Shadow Staff", 4, 65, 60, "INVTYPE_2HWEAPON", 2, 10, { [DMG] = 40, [HEAL] = 40, ITEM_MOD_INTELLECT_SHORT = 20 }),
    [108] = item("Leather Spirit Gloves", 3, 58, 50, "INVTYPE_HAND", 4, 2, { ITEM_MOD_SPIRIT_SHORT = 15 }),
    [109] = item("Robe of Tomorrow", 4, 70, 70, "INVTYPE_ROBE", 4, 1, { [HEAL] = 50 }),
    [110] = item("Robe of Spirit", 3, 60, 55, "INVTYPE_CHEST", 4, 1,
        { [HEAL] = 25, ITEM_MOD_SPIRIT_SHORT = 40, ITEM_MOD_INTELLECT_SHORT = 15 }),
    [111] = item("Hidden Trinket", 3, 62, 55, "INVTYPE_TRINKET", 4, 0, {}, { uncached = true }),
    [113] = item("Better Robe", 4, 64, 60, "INVTYPE_ROBE", 4, 1,
        { [HEAL] = 40, ITEM_MOD_INTELLECT_SHORT = 15, ITEM_MOD_SPIRIT_SHORT = 10 }),
    [114] = item("Weak Trinket", 2, 40, 35, "INVTYPE_TRINKET", 4, 0, { [HEAL] = 5 }),
    [120] = item("Heart of Fire", 3, 61, 55, "INVTYPE_TRINKET", 4, 0, {},
        { tip = { "Chance on hit: Hurls a fiery ball that causes 286 to 376 Fire damage." } }),
    [121] = item("Emblem of Spells", 4, 63, 60, "INVTYPE_TRINKET", 4, 0, {},
        { tip = { "Use: Increases damage and healing done by magical spells and effects by up to 100 for 15 sec." } }),
    [122] = item("Fury Badge", 3, 60, 55, "INVTYPE_TRINKET", 4, 0, {},
        { tip = { "Use: Increases attack power by 260 for 20 sec." } }),
    [123] = item("Lightning Bolts", 3, 60, 55, "INVTYPE_TRINKET", 4, 0, {},
        { tip = { "Use: Blasts the enemy with lightning for 300 Nature damage." } }),
    [124] = item("Shadow Charm", 3, 60, 55, "INVTYPE_TRINKET", 4, 0, {},
        { tip = { "Use: Increases damage done by Shadow spells by up to 80 for 20 sec." } }),
    [125] = item("Prayer Beads", 3, 52, 50, "INVTYPE_TRINKET", 4, 0, {},
        { tip = { "Use: Increases healing done by spells by up to 190 for 20 sec." } }),
    [126] = item("Band of Shadows", 3, 62, 57, "INVTYPE_FINGER", 4, 0, { RESISTANCE5_NAME = 15, ITEM_MOD_HEALTH_REGEN_SHORT = 17 }),
    [127] = item("Flame Band", 3, 61, 56, "INVTYPE_FINGER", 4, 0, {},
        { tip = { "Equip: Increases damage done by Fire spells and effects by up to 24." } }),
}
-- 112: a new Forever item the client does not know.
M.atlas.TheDeadmines = { name = "The Deadmines|TInterface\\ltn4:18|t", ContentType = 1, items = {
    { name = "Cookie", npcID = 1, [1] = { { 1, 101 }, { 2, 102 }, { 3, "INV_Box_01" }, { 4, 105 } } },
} }
M.atlas.MoltenCore = { MapID = 2717, InstanceID = 409, ContentType = 2, items = {
    { name = "Garr", npcID = 2, [2] = { { 1, 103 }, { 2, 104 }, { 3, 107 }, { 4, 106 }, { 5, 110 }, { 6, 111 },
        { 7, 112 }, { 8, 108 }, { 9, 109 }, { 10, 113 }, { 11, 101 }, { 12, 120 }, { 13, 121 }, { 14, 122 }, { 15, 123 }, { 16, 124 },
        { 17, 125 }, { 18, 126 }, { 19, 127 }, { 20, 207 }, { 21, 128 }, { 22, 129 } } },
    { name = "Twins", npcID = { 3, 4 }, [2] = { { 1, 110 }, { 2, 208 } } },
    { name = "Horde Only Quest Rewards", ExtraList = true, [2] = { { 1, 102 } } },
    { name = "Tier 1 Sets", ExtraList = true, IgnoreAsSource = true, [2] = { { 1, 201 } } },
} }

M.items[128] = item("Robe of the Archmage", 4, 62, 57, "INVTYPE_ROBE", 4, 1, { [HEAL] = 30, [DMG] = 30, ITEM_MOD_INTELLECT_SHORT = 20 },
    { tip = { "Classes: Mage" } })
M.items[129] = item("Coloured Vestments", 4, 62, 57, "INVTYPE_ROBE", 4, 1, { [HEAL] = 30, ITEM_MOD_INTELLECT_SHORT = 20 },
    { tip = { "Classes: |cffffffffPriest|r" } })
-- A world epic (AtlasLoot Collections).
M.items[160] = item("Wandering Charm", 4, 63, 58, "INVTYPE_TRINKET", 4, 0, { [HEAL] = 30 })
M.world = { items = { { name = "Trinkets", [1] = { { 1, 160 } } } } }
M.items[170] = item("Vendor Ring", 3, 65, 52, "INVTYPE_FINGER", 4, 0, { [HEAL] = 14, ITEM_MOD_INTELLECT_SHORT = 8 })
M.items[150] = item("Tailored Robe", 3, 58, 52, "INVTYPE_ROBE", 4, 1, { [HEAL] = 20, ITEM_MOD_INTELLECT_SHORT = 12 })
-- 151: worn only with the profession (Truefaith Vestments: "Requires Tailoring (300)", red when not met).
M.items[151] = item("Tailor's Own Robe", 4, 60, 55, "INVTYPE_ROBE", 4, 1, { [HEAL] = 25, ITEM_MOD_INTELLECT_SHORT = 14 },
    { tip = { "|cffff2020Requires Tailoring (300)|r" } })
M.items[14047] = item("Runecloth", 1, 50, 0, "", 7, 0, {})
-- DungeonJournal: quest rewards, entrances, boss models.
M.items[130] = item("Quest Robe", 3, 58, 52, "INVTYPE_ROBE", 4, 1, { [HEAL] = 18, ITEM_MOD_INTELLECT_SHORT = 10 })
M.items[131] = item("Green Thing", 2, 50, 45, "INVTYPE_ROBE", 4, 1, { [HEAL] = 9 })
M.items[132] = item("Horde Ring", 3, 58, 52, "INVTYPE_FINGER", 4, 0, { [HEAL] = 12 })
ForeverDungeonJournal_NS = {
    DB = { ["The Deadmines"] = { location = "Westfall", bosses = { { name = "Cookie", npcID = 1 } },
        entrance = { mapID = 1436, x = 0.42, y = 0.71, label = "The Deadmines Entrance", detail = "In Moonbrook" },
        quests = {
            { name = "Red Silk Bandanas", id = 214, requires = 17, pickup = "Scout Riell", faction = "Alliance", rewardChoice = true,
                rewardItems = { { 130, "Quest Robe", 3 }, { 131, "Green Thing", 2 } } },
            { name = "Horde Only", faction = "Horde", rewardItems = { { 132, "Horde Ring", 3 } } },
        } },
        -- Wings of one instance (Dire Maul 429), told apart by the journal.
        ["Dire Maul: East"] = { bosses = { { name = "Alzzin the Wildshaper", npcID = 11492 } } },
        ["Dire Maul: West"] = { bosses = { { name = "Prince Tortheldrin", npcID = 11486 } } },
        ["Lower Blackrock Spire"] = { bosses = { { name = "Overlord Wyrmthalak", npcID = 9568 } } },
    },
    STATIC_DISPLAY_IDS = { [1] = 555 },
}

-- Load the addon ---------------------------------------------------------------
local function tocFiles()
    local files = {}
    for line in io.lines(ROOT .. "/" .. ADDON .. ".toc") do
        line = line:gsub("\r", "")
        if line ~= "" and not line:match("^#") then files[#files + 1] = (line:gsub("\\", "/")) end
    end
    return files
end
local ns = {}
for _, f in ipairs(tocFiles()) do
    local chunk, err = loadfile(ROOT .. "/" .. f)
    if not chunk then error(f .. ": " .. tostring(err)) end
    local ok, e = pcall(chunk, ADDON, ns)
    if not ok then error(f .. ": " .. tostring(e)) end
end
ns.QUEST_REWARDS = {}   -- the real Wowhead snapshot stays out of the fixtures
M.Fire("ADDON_LOADED", ADDON)
-- The hub (Forever Themes) is there: the first login wears its theme.
local hubColor = LibForeverThemes.COLORS.PITWALL[2].id
ForeverThemesHub = { Theme = function() return "PITWALL" end, Color = function() return hubColor end,
    Follows = function() return false end }
M.Fire("PLAYER_LOGIN")
local adopted = ns.Themes.Current() .. "/" .. tostring(ns.Themes.Color())
ns.Themes.Switch("CLASSIC")
M.Fire("PLAYER_LOGIN")
local again = ns.Themes.Current()
ForeverThemesHub = nil
M.RunTimers()

local Rules, Filter, Source, Settings = ns.Rules, ns.Filter, ns.Source, ns.Settings

local function ids(list)
    local set = {}
    for _, e in ipairs(list) do set[e.item.id] = e end
    return set
end
local function run(over)
    return Filter.Run(Filter.Options(over))
end

section("Themes")
check("first login wears the hub's theme", adopted, "PITWALL/" .. hubColor)
check("only once", again, "CLASSIC")

section("News")
-- The suite's first load had no saved settings: a fresh install, told nothing.
check("fresh install: not due", ns.News.Due(), false)
M.Fire("LOADING_SCREEN_DISABLED")
M.RunTimers()
check("fresh install: no popup", #M.popups, 0)
local savedDB, realShow = ForeverLootFinderDB, StaticPopup_Show
StaticPopup_Show = function(which) realShow(which); return {} end
-- An update: settings saved before the login.
ForeverLootFinderDB = { themeAdopted = true }
M.Fire("ADDON_LOADED", ADDON)
check("update: due", ns.News.Due(), true)
M.state.combat = true
M.Fire("LOADING_SCREEN_DISABLED")
M.RunTimers()
check("in combat: not yet", #M.popups, 0)
M.state.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
local news = M.popups[1]
check("after combat: shown", news and news.which, "FOREVERLOOTFINDER_NEWS")
check("text with the addon's name", news and news.text:sub(1, 21), "Forever Loot Finder\n\n")
check("button: Try it", StaticPopupDialogs.FOREVERLOOTFINDER_NEWS.button1, "Try it")
check("seen", ns.News.Due(), false)
M.Fire("LOADING_SCREEN_DISABLED")
M.RunTimers()
check("only once", #M.popups, 1)
check("closing changes nothing", ns.Themes.Current(), "CLASSIC")
M.state.combat = true
StaticPopupDialogs.FOREVERLOOTFINDER_NEWS.OnAccept()
check("Try it in combat: not yet", ns.Themes.Current(), "CLASSIC")
M.state.combat = false
M.Fire("PLAYER_REGEN_ENABLED")
check("Try it: Classic 2.0 after combat", ns.Themes.Current(), "CLASSIC2")
-- Following the hub: its options, the theme here untouched.
ns.Themes.Switch("CLASSIC")
local hubOpened = false
ForeverThemesHub = { Follows = function() return true end, OpenOptions = function() hubOpened = true end }
StaticPopupDialogs.FOREVERLOOTFINDER_NEWS.OnAccept()
check("following the hub: its options", hubOpened, true)
check("following the hub: theme untouched", ns.Themes.Current(), "CLASSIC")
ForeverThemesHub = nil
check("reset keeps it seen", (function() ns.Settings.Reset(); return ns.News.Due() end)(), false)
ForeverLootFinderDB, StaticPopup_Show = savedDB, realShow
M.popups = {}

section("Source")
local listed = {}
for _, id in ipairs(Source.WORLD_DROPS) do listed[id] = true end
check("Wowhead world drops: Uther's Strength listed", listed[11302], true)
Source.WORLD_DROPS = {}   -- the fixtures only
check("Undermine vendor: Adaptive Combat Assistant 125", Source.VENDOR.items[272437], 125)
Source.VENDOR.items = { [170] = 75 }
-- The fixtures' raid is a Classic one: released for the tests (Forever has none yet).
Source.CLASSIC_RAIDS_LIVE = true
check("loads AtlasLoot's module", Source.Load(), true)
check("module loaded on demand", M.addons.AtlasLootClassic_DungeonsAndRaids, true)
check("headers skipped (with quest rewards, two crafts and a vendor item)", #Source.Drops(), 33)
local twins
for _, d in ipairs(Source.ByItem(110)) do if d.boss == "Twins" then twins = d end end
check("several npc ids: the first", twins and twins.npcID, 3)
local questList = false
for _, d in ipairs(Source.Drops()) do
    if d.boss == "Horde Only Quest Rewards" or d.boss == "Tier 1 Sets" then questList = true end
end
check("quest lists and sets are no drops", questList, false)
check("instance name without the mark", Source.ByItem(102)[1].instance, "The Deadmines")
check("Forever mark kept", Source.ByItem(102)[1].forever, true)
check("name from the map", Source.ByItem(103)[1].instance, "Area2717")
check("raid by content type", Source.ByItem(103)[1].raid, true)
check("dungeon", Source.ByItem(102)[1].raid, false)
Source.CLASSIC_RAIDS_LIVE = false
Source.Reset()
Source.Load()
check("unreleased Classic raid: its loot out", #Source.ByItem(103), 0)
check("unreleased Classic raid: dungeons stay", #Source.ByItem(102) > 0, true)
Source.CLASSIC_RAIDS_LIVE = true
Source.Reset()
Source.Load()
check("an item at two places", #Source.ByItem(101), 2)
check("drop rate", Source.ByItem(101)[1].rate or Source.ByItem(101)[2].rate, 12.5)
check("name", Source.Name(), "AtlasLoot Classic Forever + DungeonJournal")
check("quest reward read", Source.ByItem(130)[1].quest, "Red Silk Bandanas")
check("green quest reward left out", #Source.ByItem(131), 0)
check("place by the boss's npc id", Source.Place(Source.ByItem(102)[1]).name, "The Deadmines")
check("entrance", Source.Place(Source.ByItem(102)[1]).entrance.mapID, 1436)
check("no place for a raid", Source.Place(Source.ByItem(103)[1]), nil)
check("boss display", Source.Display(1), 555)
-- Forever's Tier 0.5: the chain page lists the last quest, its steps reward too, boxes hold the pieces.
local t05 = Source.ReadJournal({
    DB = { ["Tier 0.5"] = { questChainPage = true, quests = {
        { id = 84199, name = "Saving the Best for Last", faction = "Alliance", classOnly = "PRIEST", rewardChoice = true,
            rewardItems = { { 227393, "Dawn Helm and Chestpiece Set", 3 } } } } } },
    QUEST_PREREQ_CHAINS = { [84199] = { { id = 84151, name = "An Earnest Proposition" }, { id = 8921, name = "No Reward" } } },
    PREREQ_REWARD_ITEMS_FALLBACK = { [84151] = { items = { { 226949, "Virtuous Bracers", 3 } }, choice = true } },
})
check("tier 0.5: last quest and its step", #t05, 2)
check("tier 0.5: step's name, class and choice", ("%s %s %s"):format(t05[2].quest, t05[2].classOnly, tostring(t05[2].choice)),
    "An Earnest Proposition PRIEST true")
local unboxed = Source.Unbox(t05, { [227393] = { 226947, 226945 } })
check("tier 0.5: the box gives way to its pieces", ("%d %d %d %s"):format(#unboxed, unboxed[1].item, unboxed[2].item,
    unboxed[1].quest), "3 226947 226945 Saving the Best for Last")
check("tier 0.5: without contents unchanged", #Source.Unbox(t05, nil), 2)
-- Wowhead's quest rewards: not the journal's quests, zone from the area id, side as faction.
local wq = ns.QUEST_REWARDS
ns.QUEST_REWARDS = { { 214, "Red Silk Bandanas", 40, 1, 17, { 130 }, {} }, { 89015, "Deadliest Catch", 16, 2, 50, { 260212 }, { 132 } },
    { 7, "Odd", 0, 3, 1, {}, { 133 } } }
local wr = Source.ReadQuests({ [214] = true })
check("quest rewards: journal's left out, choice and fixed", #wr, 3)
check("quest rewards: zone, faction, level, choice", ("%s %s %d %s"):format(wr[1].instance, wr[1].faction, wr[1].requires,
    tostring(wr[1].choice)), "Area16 Horde 50 true")
check("quest rewards: no zone, both sides", ("%s %s %s"):format(wr[3].instance, tostring(wr[3].faction), tostring(wr[2].choice)),
    "Quest nil false")
-- A quest in a raid's zone (a token handed in): listed with the raid.
local tq = Source.ReadQuests({}, { [2717] = true })
check("quest rewards: none in a raid without raid zones", tq[1].raid, false)
ns.QUEST_REWARDS = { { 9, "Token Turn-in", 2717, 3, 60, {}, { 130 } } }
tq = Source.ReadQuests({}, { [2717] = true })
check("quest rewards: token quest in a raid's zone is the raid's", tostring(tq[1].raid) .. " " .. tostring(tq[1].raidQuest), "true true")
-- Read with an unknown quality: dropped once the client says it is below blue.
M.items[133] = item("Plain Shirt", 1, 10, 5, "INVTYPE_CHEST", 4, 1, { ITEM_MOD_STAMINA_SHORT = 1 })
ns.QUEST_REWARDS = { { 7, "Odd", 0, 3, 1, {}, { 133 } } }
Source.Reset()
Source.Load()
local plain = false
for _, e in ipairs(ns.Filter.Run(ns.Filter.Options({ text = "plain" }))) do if e.item.id == 133 then plain = true end end
check("quest rewards: a white one left out once loaded", plain, false)
ns.QUEST_REWARDS = { { 9, "Token Turn-in", 2717, 3, 60, {}, { 130 } } }
Source.Reset()
Source.Load()
local tok
for _, d in ipairs(Source.ByItem(130)) do if d.questID == 9 then tok = d end end
check("quest rewards: raid zones from AtlasLoot's MapIDs", tok and tok.raid, true)
-- A raid's token quest of the other side is none (faction checked like any quest's).
local function hasRaidQuest(side, here)
    ns.QUEST_REWARDS = { { 9, "Token Turn-in", 2717, side, 60, {}, { 130 } } }
    Source.Reset()
    Source.Load()
    for _, e in ipairs(ns.Filter.Run(ns.Filter.Options({ raids = true, dungeons = false, quests = false, crafting = false,
        world = false, vendors = false, better = false, here = here }))) do
        for _, d in ipairs(e.drops) do if d.questID == 9 then return true end end
    end
    return false
end
check("raid token quest: own side listed", hasRaidQuest(1), true)
check("raid token quest: the other side's not", hasRaidQuest(2), false)
check("raid token quest here: own side", hasRaidQuest(1, { name = "Area2717", id = 0 }), true)
check("raid token quest here: the other side's not", hasRaidQuest(2, { name = "Area2717", id = 0 }), false)
ns.QUEST_REWARDS = wq
Source.Reset()
Source.Load()
-- AtlasLoot without npc id (Forever's new bosses): the journal's boss of that name or alias.
local noId = { { item = 1, boss = "Toof" }, { item = 2, boss = "Boss Kof" }, { item = 3, boss = "Nobody" } }
Source.FillNpcIDs(noId, { DB = { X = { bosses = { { name = "Toof", npcID = 264773, aliases = { "Boss Kof" } } } } } })
check("npc id from the journal by name, alias, none", ("%s %s %s"):format(noId[1].npcID, noId[2].npcID, tostring(noId[3].npcID)),
    "264773 264773 nil")

-- Unreleased: Classic's raids and their token quests, items of a later content phase.
local phases = { GetForItemID = function(_, id) return ({ [21329] = 5, [19325] = 2.5, [22403] = 5 })[id] end }
local rel = Source.Released({ { item = 1, unreleased = true }, { item = 2, zoneQuest = true, area = 3456 },
    { item = 3, zoneQuest = true, area = 1637 }, { item = 21329 }, { item = 19325 }, { item = 280998 },
    { item = 22403, boss = "Cannon Master Willey", raid = false } }, { [3456] = true }, phases)
local relIds = {}
for _, d in ipairs(rel) do relIds[#relIds + 1] = d.item end
check("released: no Classic raid, its quests nor later phases but dungeon loot", table.concat(relIds, " "), "3 19325 280998 22403")
-- Raid tokens (Forever's Tier 1): AtlasLoot's "Token for..." lists class icons, pieces and gaps.
local tokens = {
    GetTokenType = function(id) return ({ [279031] = 6, [5000] = 3 })[id] end,
    GetTokenData = function(id) return ({ [279031] = { "druid.tga", 280998, 280992, 0, "hunter.tga", 280898 },
        [5000] = { 6001 } })[id] end,
}
local tokenDrops = { { item = 279031, boss = "Onyxia", raid = true, rate = 20 }, { item = 5000, boss = "X" } }
local tc = Source.TokenContents(tokenDrops, tokens)
check("tokens: pieces without icons and gaps", tc[279031] and table.concat(tc[279031], " "), "280998 280992 280898")
check("tokens: other kinds stay", tc[5000], nil)
local pieces = Source.Unbox(tokenDrops, tc)
check("tokens: the pieces drop from the token's boss", ("%d %d %s %s"):format(#pieces, pieces[1].item, pieces[1].boss,
    pieces[1].rate), "4 280998 Onyxia 20")
check("tokens: without AtlasLoot's tokens nothing", Source.TokenContents(tokenDrops, nil), nil)
-- Reputation and PvP: Alliance and Horde lists side by side, set tables of set ids.
local repModule = {
    GetDifficultyByName = function(_, name) return ({ alliance = 2, horde = 3 })[name] end,
    GetItemTableType = function(_, t) return ({ { "Item" }, { "Set" } })[t] end,
    Watchers = { name = "The Watchers", items = { { name = "Friendly", [1] = { { 1, 275968 } } },
        { name = "Unobtainable", [1] = { { 1, 9999 } } } } },
    AV = { name = "Alterac Valley", items = { { name = "Exalted", [2] = { { 1, "f730rep8" }, { 2, 19325 } },
        [3] = { { 2, 19325 } } } } },
    Sets = { name = "Class Sets", TableType = 2, items = { { name = "Druid", [2] = { { 1, 381 } } } } },
}
local al = AtlasLoot.Data.ItemSet
AtlasLoot.Data.ItemSet = { GetSetItems = function(id) return id == 381 and { 272709, 272705 } or nil end }
local rep = Source.ReadRep(repModule)
AtlasLoot.Data.ItemSet = al
local byRep = {}
for _, d in ipairs(rep) do byRep[#byRep + 1] = ("%d %s %s %s"):format(d.item, d.instance, d.standing, tostring(d.faction)) end
table.sort(byRep)
check("rep: goods by standing and side, sets as pieces, no unobtainable", table.concat(byRep, "; "),
    "19325 Alterac Valley Exalted Alliance; 19325 Alterac Valley Exalted Horde; 272705 Class Sets Druid Alliance; "
    .. "272709 Class Sets Druid Alliance; 275968 The Watchers Friendly nil")
check("rep: no place on the map", Source.Place(rep[1]), nil)
-- Gathering tables list herbs, not recipe spells.
local gather = Source.ReadCrafting({ GetItemTableType = repModule.GetItemTableType,
    Herbalism = { name = "Herbalism", TableType = 1, items = { { [1] = { { 1, 7001 } } } } } }, AtlasLoot.Data.Profession)
check("crafting: gathering tables are no recipes", #gather, 0)
-- Onyxia's head: handed in in a city, Onyxia's reward.
local wq2 = ns.QUEST_REWARDS
ns.QUEST_REWARDS = { { 7491, "For All To See", 1637, 2, 60, { 18406 }, {} } }
local head = Source.ReadQuests({}, {})[1]
check("head quest: the raid's", ("%s %s %s"):format(head.instance, tostring(head.raid), tostring(head.raidQuest)),
    "Onyxia's Lair true true")
ns.QUEST_REWARDS = wq2
-- Here: AtlasLoot's name without the apostrophe, a raid's token quest, the journal's page of the boss.
check("here: name without punctuation", Source.IsHere({ boss = "Onyxia", instance = "Onyxias Lair" },
    { name = "Onyxia's Lair", id = 249 }), true)
check("here: a raid's token quest", Source.IsHere({ raidQuest = true, instance = "Onyxia's Lair" },
    { name = "Onyxia's Lair", id = 249 }), true)
check("here: a quest elsewhere is not", Source.IsHere({ quest = "Q", instance = "Onyxia's Lair" },
    { name = "Onyxia's Lair", id = 249 }), false)
local dm = Source.ByItem(102)[1]
check("here: by the journal's page of the boss", Source.IsHere({ boss = dm.boss, instance = "Old Name", npcID = dm.npcID },
    { name = "New Name", id = 1, journal = "The Deadmines" }), true)
check("here: another place's boss is not", Source.IsHere({ boss = "Onyxia", instance = "Mount Hyjal", npcID = 1 },
    { name = "Hyjal Summit", id = 3000 }), false)

section("Priest, healer and caster")
local list, unknown = run({})
local got = ids(list)
check("healing trinket", got[101] ~= nil, true)
check("spell ring", got[102] ~= nil, true)
check("healing robe", got[104] ~= nil, true)
check("staff", got[107] ~= nil, true)
check("trinket without stats: unclear", got[106] and got[106].unclear, true)
check("not loaded: unclear", got[111] and got[111].unclear, true)
local hidden = got[111].item
check("asked for: still loading", ns.Items.NoData(hidden), false)
M.state.time = M.state.time + ns.Items.WAIT
check("no answer in time: no data", ns.Items.NoData(hidden), true)
M.state.time = M.state.time - ns.Items.WAIT
hidden.failed = true
check("the server says none: no data", ns.Items.NoData(hidden), true)
hidden.failed = nil
check("plate: not wearable", got[103], nil)
check("attack power cloak: excluded", got[105], nil)
check("leather: not wearable", got[108], nil)
check("level 70: not now", got[109], nil)
check("unknown to the client counted (and one without any data)", unknown, 2)
check("no stats, no effect: not listed", got[207], nil)
check("drops of both places", #got[101].drops, 2)
check("sorted by item level", list[1].item.ilvl, 66)
check("points sort without a slot: item level", ns.Filter.SortFor("POINTS", nil), "ILVL")
local bySlot = run({ slot = "TRINKET" })
local ordered = true
for i = 2, #bySlot do
    if (bySlot[i].points or -1) > (bySlot[i - 1].points or -1) then ordered = false end
end
check("points sort in a slot: best first", ordered and #bySlot > 1, true)
check("only the kept unloaded one asked for", table.concat(M.requested, ","), "111")
Settings.Set("filterNow", false)
check("not 'now': level 70 shown", ids(run({}))[109] ~= nil, true)
Settings.Set("filterNow", true)

section("Quests")
got = ids(run({}))
check("quest reward listed", got[130] and got[130].drops[1].quest, "Red Silk Bandanas")
check("other faction's quest out", got[132], nil)
Settings.Set("filterQuests", false)
check("quests off", ids(run({}))[130], nil)
Settings.Set("filterQuests", true)
Settings.Set("filterDungeons", false)
check("dungeons off: quests stay", ids(run({}))[130] ~= nil, true)
Settings.Set("filterDungeons", true)
local level = M.state.level
M.state.level = 16
check("now: quest above the level out", ids(run({ level = 16 }))[130], nil)
Settings.Set("filterNow", false)
check("not now: quest above the level shown", ids(run({ level = 16 }))[130] ~= nil, true)
Settings.Set("filterNow", true)
M.state.level = level
M.questsDone[214] = true
check("now: handed-in quest out", ids(run({}))[130], nil)
M.questsDone[214] = nil

section("Crafting")
check("crafted item read", Source.ByItem(150)[1].craft, true)
check("world drop read", Source.ByItem(160)[1].world, true)
check("world drop listed", ids(run({ class = "PRIEST", roles = { HEAL = true } }))[160] ~= nil, true)
Settings.Set("filterWorld", false)
check("world drops off", ids(run({ class = "PRIEST", roles = { HEAL = true } }))[160], nil)
Settings.Set("filterWorld", true)
check("profession and skill", Source.ByItem(150)[1].instance .. " " .. Source.ByItem(150)[1].skill, "Tailoring 250")
check("a spell without data left out", #Source.Drops() > 0, true)
check("crafted listed", ids(run({}))[150] ~= nil, true)
M.skills.Tailoring = nil
check("now: crafts kept without the profession (bought, still worn)", ids(run({}))[150] ~= nil, true)
check("now: worn only with the profession, not learned: out", ids(run({}))[151], nil)
M.skills.Tailoring = 299
check("now: worn only with the profession, skill too low: out", ids(run({}))[151], nil)
Settings.Set("filterNow", false)
check("not now: worn only with the profession shown", ids(run({}))[151] ~= nil, true)
Settings.Set("filterNow", true)
M.skills.Tailoring = 300
check("now: worn only with the profession, skill met: in", ids(run({}))[151] ~= nil, true)
Settings.Set("filterCrafting", false)
check("crafting off", ids(run({}))[150], nil)
Settings.Set("filterCrafting", true)

section("Vendor")
local vendor = Source.ByItem(170)[1]
check("vendor read", vendor and vendor.vendor .. " " .. vendor.cost, "Pix Xizzix 75")
check("vendor listed", ids(run({}))[170] ~= nil, true)
check("vendor on the map", Source.Place(vendor).entrance.mapID, 1434)
Settings.Set("filterVendors", false)
check("vendors off", ids(run({}))[170], nil)
Settings.Set("filterVendors", true)

section("Healing and spell damage")
got = ids(run({ roles = { CASTER = true } }))
check("caster: healing trinket out", got[101], nil)
check("caster: healing robe out", got[104], nil)
check("caster: spell damage ring", got[102] ~= nil, true)
got = ids(run({ roles = { HEAL = true } }))
check("healer: spell damage ring counts", got[102] ~= nil, true)
check("healer: spell damage staff counts", got[107] ~= nil, true)
check("healer: the role's value", got[102].roles[1].main, 20)

section("Effects")
check("effect lines read", M.items[120] and ns.Items.Get(120).effects[1].kind, "PROC")
check("effect text without the trigger", ns.Items.Get(121).effects[1].text:sub(1, 9), "Increases")
got = ids(run({ slot = "TRINKET" }))
check("priest: weapon proc out", got[120], nil)
check("priest: attack power use out", got[122], nil)
check("priest: spell use in", got[121] ~= nil, true)
check("priest: plain damage use in", got[123] ~= nil, true)
got = ids(run({ slot = "TRINKET", roles = { HEAL = true } }))
check("healer: shadow spells in? caster only", got[124], nil)
check("healer: healing use in", got[125] ~= nil, true)
got = ids(run({ slot = "TRINKET", roles = { CASTER = true } }))
check("caster: healing use out", got[125], nil)
check("caster: shadow spells in", got[124] ~= nil, true)
got = ids(run({ slot = "TRINKET", class = "WARRIOR", roles = { MELEE = true } }))
check("melee: proc in", got[120] ~= nil, true)
check("melee: attack power in", got[122] ~= nil, true)
check("melee: spell use out", got[121], nil)
got = ids(run({ slot = "FINGER" }))
check("only resistances: out", got[126], nil)
check("priest: fire spell ring out", got[127], nil)
check("mage: fire spell ring in", ids(run({ slot = "FINGER", class = "MAGE", roles = { CASTER = true } }))[127] ~= nil, true)
check("German words", ns.Rules.EffectRoles({ { kind = "USE", text = "Erhöht die Angriffskraft um 260." } }, "deDE").MELEE, true)
check("no word: anyone", ns.Rules.EffectRoles({ { kind = "USE", text = "Deals 300 Nature damage." } }, "enUS"), nil)

section("Warrior")
got = ids(run({ class = "WARRIOR", roles = { TANK = true, MELEE = true } }))
check("plate helm", got[103] ~= nil, true)
check("agility cloak for melee", got[105] ~= nil, true)
check("healing trinket out", got[101], nil)
check("staff of spell damage out", got[107], nil)
got = ids(run({ class = "WARRIOR", roles = { TANK = true }, level = 39 }))
check("plate before 40: not now", got[103], nil)

section("Filters")
got = ids(run({ slot = "TRINKET" }))
check("trinket slot: trinkets", got[101] ~= nil and got[106] ~= nil, true)
check("trinket slot: no robe", got[104], nil)
Settings.Set("filterDungeons", false)
got = ids(run({}))
check("dungeons off: dungeon only item gone", got[102], nil)
check("dungeons off: raid drop stays", #got[101].drops, 1)
Settings.Set("filterDungeons", true)
Settings.Set("filterRaids", false)
check("raids off", ids(run({}))[104], nil)
Settings.Set("filterRaids", true)
got = ids(run({ text = "spirit" }))
check("search is global: other armour too", got[108] ~= nil and got[110] ~= nil, true)
ns.Window.Open()
ns.Window.State().text = "plate"
check("global hit without a role draws", pcall(ns.Window.Update), true)
local F = ns.Window.Frame()
F.heads.ilvl:GetScript("OnClick")(F.heads.ilvl)
check("header click: item level", Settings.Get("sort"), "ILVL")
F.heads.points:GetScript("OnClick")(F.heads.points)
check("header click: points again", Settings.Get("sort"), "POINTS")
check("value and verdict headers do not sort", F.heads.value:GetScript("OnClick"), nil)
check("global hit listed", #ns.Window.Entries() > 0 and #ns.Window.Entries()[1].roles, 0)
ns.Window.State().text = ""
ns.Window.Update()
ns.Window.State().offset = 3
ns.Window.Update()
check("items arriving keep the scroll place", ns.Window.State().offset, 3)
Settings.Set("filterRaids", false)
check("another filter: list back to the top", ns.Window.State().offset, 0)
Settings.Set("filterRaids", true)
check("coloured class name: for a priest", ids(run({ class = "PRIEST", roles = { HEAL = true } }))[129] ~= nil, true)
check("coloured class name: not for a druid", ids(run({ class = "DRUID", roles = { HEAL = true } }))[129], nil)
check("healing spirit: a disc priest's (wowsims)", ns.Rules.Points("HEAL", { SPI = 10 }, "PRIEST"), 1.2)
check("healing spirit: druid (Reflection, Living Spirit)", ns.Rules.Points("HEAL", { SPI = 10 }, "DRUID"), 7)
check("class-only robe: not for a priest", ids(run({ class = "PRIEST", roles = { HEAL = true } }))[128], nil)
check("class-only robe: for a mage", ids(run({ class = "MAGE", roles = { CASTER = true } }))[128] ~= nil, true)
check("class-only robe: found by a search", ids(run({ class = "PRIEST", text = "archmage" }))[128] ~= nil, true)
check("search ignores slot and sources", ids(run({ slot = "TRINKET", dungeons = false, text = "robe" }))[104] ~= nil, true)
Settings.Set("filterBestArmor", true)
check("best armour: cloth robe stays", ids(run({}))[104] ~= nil, true)
check("best armour: warrior mail no", ids(run({ class = "WARRIOR", roles = { TANK = true } }))[103] ~= nil, true)
Settings.Set("filterBestArmor", false)

section("Better than worn")
-- Holy: spirit weighs enough (wowsims 0.28) that more of it can make up for less healing.
Settings.SetSpec("HOLY")
M.state.worn = { [5] = 104, [13] = 106, [14] = 114 }
got = ids(run({ slot = "CHEST", better = true }))
check("more healing: upgrade", got[113] and got[113].verdict, "UPGRADE")
check("upgrade delta", got[113] and math.floor(got[113].delta + 0.5), 7)
check("less healing, more spirit: alternative", got[110] and got[110].verdict, "ALT")
Settings.SetSpec("DISC")
check("the worn one itself: not listed", got[104], nil)
got = ids(run({ slot = "CHEST", better = true, alternatives = false }))
check("without alternatives", got[110], nil)
got = ids(run({ slot = "TRINKET", better = true }))
check("against the worn trinket with stats", got[101] and got[101].delta, 30)
got = ids(run({ slot = "TRINKET", better = true, invSlot = 14 }))
check("against slot 14", got[101] and got[101].verdict, "UPGRADE")
check("the other slot's trinket: not listed", got[106], nil)
M.state.worn = { [5] = 104, [13] = 106, [14] = 114 }
check("worn unclear trinket not listed", ids(run({ slot = "TRINKET", better = true }))[106], nil)
check("empty slot: all upgrades", ids(run({ slot = "FINGER", better = true }))[102].verdict, "UPGRADE")
M.state.worn = { [13] = 125, [14] = 125 }
got = ids(run({ slot = "TRINKET", better = true, roles = { HEAL = true } }))
check("worn on-use only: stat trinket at most alternative", got[101] and got[101].verdict, "ALT")
M.state.worn = { [13] = 125, [14] = 114 }
got = ids(run({ slot = "TRINKET", better = true, roles = { HEAL = true } }))
check("one worn with stats: compared with that", got[101] and got[101].verdict, "UPGRADE")
M.state.worn = { [5] = 104, [13] = 106, [14] = 114 }
local up, alt = Filter.Count("CHEST", 5)
check("count for the character window", up .. "/" .. alt, "1/1")
check("verdict: equal points alternative", Filter.Verdict(10, nil, 10, 0), "ALT")
check("verdict: clearly fewer dropped", Filter.Verdict(5, nil, 10, 0), nil)
check("verdict: more but less main", Filter.Verdict(20, 5, 10, 8), "ALT")

section("Owned: worn and in the bags")
Settings.SetSpec("HOLY")
M.state.worn = { [5] = 104, [13] = 106, [14] = 114 }
M.state.carried = { 113 }
got = ids(run({ slot = "CHEST", better = true, bags = true }))
check("carried: not listed itself", got[113], nil)
check("carried better than worn: the worn's upgrade is none", got[110], nil)
check("without the bags: still an upgrade", ids(run({ slot = "CHEST", better = true, bags = false }))[113].verdict, "UPGRADE")
check("the main list counts the bags too", ids(run({ slot = "CHEST", better = true }))[113], nil)
M.state.carried = { 104 }
M.state.worn = { [13] = 106, [14] = 114 }
got = ids(run({ slot = "CHEST", better = true, bags = true }))
check("bag comparison points to the actual item", got[113].against.bag and got[113].against.id, 104)
check("empty chest, robe in the bags: compared with it", got[113] and math.floor(got[113].delta + 0.5), 7)
M.state.carried = { 101 }
M.state.worn = {}
got = ids(run({ slot = "FINGER", better = true, bags = true }))
check("one ring carried, two places: still all upgrades", got[102] and got[102].verdict, "UPGRADE")
-- Set bonuses: Dal'Rend's text as AtlasLoot gives it; a piece gains the step it makes with the
-- pieces worn or carried, a worn piece is worth the step lost when it comes off.
-- "Equip:" effects from the client's spell data (EquipStats.lua): percents as rating, never over a
-- stat GetItemStats gives; melee crit (Blackhand's Breadth) is no caster's crit.
check("data: melee crit percent as rating", Rules.DataStats({ ["MCRIT%"] = 1 }).MCRIT, 14)
check("data: spell crit percent", Rules.DataStats({ ["SCRIT%"] = 1 }).SCRIT, 14)
check("data: dodge percent", Rules.DataStats({ ["DODGE%"] = 1 }).DODGE, 12)
check("data: Hand of Justice's extra attacks (3%, one)", ns.EQUIP_STATS[11815].EXTRA, 3)
check("extra attacks: worth that much hit for a rogue", Rules.Points("MELEE", { EXTRA = 3 }, "ROGUE"), 3 * 10 * Rules.Profile("ROGUE", "MELEE").weights.HIT)
check("extra attacks: none for a caster", (Rules.ForRole("CASTER", { EXTRA = 3, SPELLDMG = 5 }, "MAGE")), false)
check("data: Blackhand's Breadth from the client's tables", ns.EQUIP_STATS[13965]["MCRIT%"], 1)
check("equip: a stat GetItemStats gives stays", Rules.AddEquipStats({ SPELLDMG = 18 }, { SPELLDMG = 18, HEAL = 18 }).SPELLDMG, 18)
local equipBefore = ns.EQUIP_STATS
ns.EQUIP_STATS = { [215] = { ["MCRIT%"] = 1 } }
M.items[215] = item("Breadth of the Warchief", 3, 63, 58, "INVTYPE_TRINKET", 4, 0, {})
check("equip: an item with only a percent effect has it", ns.Items.Get(215).stats.MCRIT, 14)
check("equip: melee crit is a rogue's crit", select(2, Rules.ForRole("MELEE", { MCRIT = 14 }, "ROGUE")) > 0, true)
check("equip: melee crit fits a rogue", (Rules.ForRole("MELEE", { MCRIT = 14 }, "ROGUE")), true)
check("equip: melee crit is no caster's", (Rules.ForRole("CASTER", { MCRIT = 14, SPELLDMG = 10 }, "MAGE")), false)
local wornBefore = M.state.worn
M.state.worn = { [13] = 215 }
check("equip: worn, the effect counts too", ns.Items.Worn(13).stats.MCRIT, 14)
M.state.worn = wornBefore
ns.EQUIP_STATS = equipBefore

-- Set bonuses: a piece gains the step it makes with the pieces worn or carried, a worn piece is
-- worth the step lost when it comes off.
check("item sets: Dal'Rend's Arms from the client's tables", ns.Source.SetOf(12939), 41)
check("item sets: Dal'Rend's bonus", ns.Source.SetBonuses(41)[1][2].AP, 50)
local itemSets = ns.ITEM_SETS
ns.ITEM_SETS = { [41] = { { 102, 101 }, { { 2, { HEAL = 20 } } } } }
check("set bonuses read", ns.Source.SetBonuses(41)[1][2].HEAL, 20)
M.state.worn, M.state.carried = { [13] = 101 }, nil
local ring = ids(run({ slot = "FINGER", better = true, alternatives = true }))[102]
check("set bonus: the ring completes the worn trinket's set", ring and ring.setBonus and ring.setBonus.HEAL, 20)
M.state.worn, M.state.carried = {}, { 101 }
ring = ids(run({ slot = "FINGER", better = true, alternatives = true }))[102]
check("set bonus: also with the partner carried", ring and ring.setBonus and ring.setBonus.HEAL, 20)
M.state.carried = nil
ring = ids(run({ slot = "FINGER", better = true, alternatives = true }))[102]
check("set bonus: none alone", ring and ring.setBonus, nil)
M.state.worn = { [11] = 102, [13] = 101 }
check("set bonus: a worn piece loses the step", Filter.SetLoss(Filter.OwnedSets(), { id = 101 }).HEAL, 20)
M.state.worn = { [13] = 101 }
check("set bonus: a lone worn piece loses none", Filter.SetLoss(Filter.OwnedSets(), { id = 101 }), nil)
M.state.worn = {}
ns.ITEM_SETS = itemSets
-- A one-hander carried for the off hand weighs its DPS as an off hand's.
M.items[214] = item("Spare Dagger", 3, 60, 55, "INVTYPE_WEAPON", 2, 15, { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 40 })
M.state.carried, M.state.class = { 214 }, "ROGUE"
local spare
for _, w in ipairs(Filter.Options({}).worn(Rules.SLOT.OFFHAND)) do if w.bag then spare = w end end
check("carried one-hander: off hand DPS against off hands", spare and ("%s %s"):format(tostring(spare.stats.DPS), spare.stats.ODPS), "nil 40")
M.state.class = "PRIEST"
M.state.carried = nil
Settings.SetSpec("DISC")

section("Upgrades this dungeon")
M.state.worn = { [5] = 104, [13] = 106, [14] = 114 }
local DU = ns.DungeonUpgrades
check("outside: nothing, no instance", select(2, DU.List(false)), nil)
M.state.instance = { name = "The Deadmines", kind = "party", id = 36 }
local list, here = DU.List(true)
check("inside: the instance", here and here.id, 36)
check("inside: something listed", #list > 0, true)
local allHere, sorted = true, true
for i, e in ipairs(list) do
    allHere = allHere and #e.drops > 0 and e.drops[1].boss ~= nil
    if i > 1 and list[i - 1].verdict == "ALT" and e.verdict == "UPGRADE" then sorted = false end
end
check("only drops of here, with their boss", allHere, true)
check("upgrades before alternatives", sorted, true)
local none = true
for _, e in ipairs(DU.List(false)) do none = none and e.verdict == "UPGRADE" end
check("without alternatives: upgrades only", none, true)
-- A boss dead in DungeonJournal's current run: its loot greyed, after the living ones'.
check("no run log: nothing greyed", DU.Killed(), nil)
local victim = list[1].drops[1].boss
ForeverDungeonJournal_NS.RunLog = { Current = function() return { kills = { { b = victim:upper() }, { n = 999999 } } } end }
list = DU.List(true)
local greyed, order = 0, true
for i, e in ipairs(list) do
    if e.killed then greyed = greyed + 1 end
    local alive = false
    for _, d in ipairs(e.drops) do alive = alive or not d.killed end
    if e.killed == alive then order = false end
    if i > 1 and list[i - 1].verdict == e.verdict and list[i - 1].killed and not e.killed then order = false end
end
check("dead boss: its loot greyed", greyed > 0, true)
local livingFirst = true
for _, e in ipairs(list) do
    for i = 2, #e.drops do if e.drops[i - 1].killed and not e.drops[i].killed then livingFirst = false end end
end
check("the living bosses named first", livingFirst, true)
check("greyed only when every boss of it is dead, and after the living", order, true)
ForeverDungeonJournal_NS.RunLog = { Current = function() return { closed = true, kills = { { b = victim } } } end }
check("closed run: nothing greyed", (function() for _, e in ipairs(DU.List(true)) do if e.killed then return false end end return true end)(), true)
ForeverDungeonJournal_NS.RunLog = { Current = function() error("changed") end }
check("a changed run log greys nothing, breaks nothing", pcall(DU.List, true), true)
ForeverDungeonJournal_NS.RunLog = nil
M.state.instance = nil

section("Del'lynar's Effects")
do
    M.atlas.BarrowDeepsRaid = { name = "Barrow Deeps", ContentType = 2, items = {
        { name = "Del'lynar Songwood", [1] = { { 1, 278937 } } },
        { name = "Sonya Darkhallow", [1] = { { 1, 278943 }, { 2, 990001 } } },
        { name = "Unconfirmed", [1] = { { 1, 278937 }, { 2, 278971 } } },
    } }
    M.items[278971] = item("Gloves of Distant Self", 4, 70, 60, "INVTYPE_HAND", 4, 1,
        { [DMG] = 25, ITEM_MOD_CRIT_RATING_SHORT = 21, ITEM_MOD_INTELLECT_SHORT = 16 })
    Source.Reset()
    Source.Load()
    M.state.instance = { name = "The Barrow Deeps", kind = "raid" }
    local rates = { [278937] = 16, [278945] = 16, [278943] = 15, [278975] = 11, [278941] = 11,
        [278940] = 8, [278665] = 8, [279499] = 5, [278671] = 5, [278971] = 3 }
    for id, rate in pairs(rates) do
        local drops = Source.ByItem(id)
        local d = drops[1]
        check("chest: one correct source for " .. id, #drops == 1 and d.boss == "Del'lynar Songwood"
            and d.npcID == 259911 and d.raid and d.rate == rate and d.chest == "Del'lynar's Effects"
            and Source.IsHere(d, Source.Here()), true)
    end
    check("other loot stays with Sonya", Source.ByItem(990001)[1].boss, "Sonya Darkhallow")
    Settings.SetSpec("SHADOW")
    local o = { slot = "HANDS", better = false, raids = true, pickRaids = { ["Barrow Deeps"] = true } }
    check("chest: raid picked", ids(run(o))[278971] ~= nil, true)
    o.raids = false
    check("chest: raids off", ids(run(o))[278971], nil)
    ForeverDungeonJournal_NS.RunLog = { Current = function() return { kills = { { n = 259911 } } } end }
    local gloves = ids(DU.List(true))[278971]
    check("chest: kill by npc", gloves and gloves.killed, true)
    check("chest: raid tooltip", gloves and gloves.drops[1].chest, "Del'lynar's Effects")
    Settings.SetSpec("DISC")
    ForeverDungeonJournal_NS.RunLog, M.state.instance = nil, nil
    M.atlas.BarrowDeepsRaid, M.items[278971] = nil, nil
    Source.Reset()
    Source.Load()
end

section("One role at a time")
-- Specs: the role stored before them picks the first spec of it; a chosen spec replaces it.
do
    local char = ns.CharDB()
    char.spec, char.role = nil, "CASTER"
    check("spec: old role kept (shadow)", Rules.SpecOf("PRIEST").id, "SHADOW")
    Settings.SetSpec("HOLY")
    check("spec: chosen", Rules.SpecOf("PRIEST").id, "HOLY")
    check("spec: the old role goes", char.role, nil)
    check("spec: its role", next(Settings.Roles("PRIEST")), "HEAL")
    check("spec: holy's weights", Rules.Profile("PRIEST", "HEAL").weights.SPI, 0.28)
    check("spec: another role weighed by its first spec", Rules.Spec("PRIEST", "CASTER").id, "SHADOW")
    Rules.Choose("WARRIOR", "PROT")
    check("spec: another class's, this session", next(Settings.Roles("WARRIOR")), "TANK")
    check("spec: wowsims replace the role's weights", Rules.Profile("WARRIOR", "TANK").weights.DODGE, 0.1)
    check("spec: not simulated keeps the role's (holy paladin)", Rules.Profile("PALADIN", "HEAL").weights.INT, 0.9)
    check("spec: melee hunters", Rules.CLASS_ROLES.HUNTER[2], "MELEE")
    check("spec: melee hunters keep mp5", Rules.ForRole("MELEE", { AGI = 10, MP5 = 4 }, "HUNTER"), true)
    check("spec: melee hunters are shown as the role", Rules.SpecLabelKey("HUNTER", Rules.SPECS.HUNTER[3]), "ROLE_MELEE_DPS")
    -- Every spec weight belongs to a spec and a weighable stat, and sits on its role's scale.
    local known, isKey = {}, {}
    for class, specs in pairs(Rules.SPECS) do for _, sp in ipairs(specs) do known[class .. ":" .. sp.id] = sp.role end end
    for _, k in ipairs(Rules.WEIGHT_KEYS) do isKey[k] = true end
    local ANCHOR = { HEAL = { "HEAL", 1 }, CASTER = { "SPELLDMG", 1 }, MELEE = { "AP", 0.5 }, RANGED = { "AGI", 1 }, TANK = { "STA", 1 } }
    local OWN_ANCHOR = { ["HUNTER:MELEE"] = { "AP", 0.71 }, ["PALADIN:PROT"] = { "SPELLDMG", 1 } }   -- AP with RAP; threat
    local bad = {}
    for key, w in pairs(Rules.SPEC_WEIGHTS) do
        local role = known[key]
        if not role then bad[#bad + 1] = key .. " no spec" else
            local a = OWN_ANCHOR[key] or ANCHOR[role]
            if w[a[1]] ~= a[2] then bad[#bad + 1] = key .. " scale" end
        end
        for stat in pairs(w) do if not isKey[stat] then bad[#bad + 1] = key .. " " .. stat end end
    end
    check("spec weights: all on a spec, its scale and our stats", table.concat(bad, ", "), "")
    -- Priest healers and tanks: wowsims' or the Loot Finder's own.
    check("source: wowsims by default", Rules.SpecProfile("PRIEST", "DISC").weights.SPI, 0.12)
    Rules.SetSource("PRIEST", "DISC", true)
    check("source: classic (Meditation)", Rules.SpecProfile("PRIEST", "DISC").weights.SPI, 1.0)
    check("source: stored per spec", ns.DB().weightSource["PRIEST:DISC"], "CLASSIC")
    Rules.SetSource("PRIEST", "DISC", false)
    check("source: back", ns.DB().weightSource, nil)
    Rules.SetSource("MAGE", "ARCANE", true)
    check("source: only where offered", Rules.IsClassic("MAGE", "ARCANE"), false)
    Rules.SetSource("MAGE", "ARCANE", false)
    -- Not weighed by the spec: 0, there to be weighed.
    check("spec: role's stats kept at 0 (stamina)", Rules.Profile("PRIEST", "HEAL").weights.STA, 0)
    -- Hunters: generic attack power counts as ranged.
    check("hunter: attack power counts", math.floor(Rules.Points("RANGED", { AP = 10 }, "HUNTER") * 100 + 0.5), 340)
    -- Weapon DPS by hand.
    check("hand dps: a bow's is ranged", Rules.HandDps({ DPS = 20 }, "INVTYPE_RANGED").RDPS, 20)
    check("hand dps: an off-hand weapon's", Rules.HandDps({ DPS = 20 }, "INVTYPE_WEAPONOFFHAND").ODPS, 20)
    check("hand dps: a one-hander's stays", Rules.HandDps({ DPS = 20 }, "INVTYPE_WEAPON").DPS, 20)
    check("hand dps: in the off hand", Rules.AsOffHand({ DPS = 20 }, "INVTYPE_WEAPON").ODPS, 20)
    Rules.Choose("WARRIOR", "ARMS")
    check("arms: a bow's dps is worth nothing", Rules.Points("MELEE", { RDPS = 2 }, "WARRIOR"), 0)
    Settings.SetSpec("DISC")
end
check("priest's first role", next(Settings.Roles("PRIEST")), "HEAL")
M.items[140] = item("Shawl", 3, 60, 55, "INVTYPE_SHOULDER", 4, 1, { [HEAL] = 22, [DMG] = 7, ITEM_MOD_INTELLECT_SHORT = 10 })
M.items[141] = item("Mantle", 3, 62, 57, "INVTYPE_SHOULDER", 4, 1, { [HEAL] = 15, [DMG] = 15, ITEM_MOD_INTELLECT_SHORT = 12 })
M.atlas.MoltenCore.items[1][2][#M.atlas.MoltenCore.items[1][2] + 1] = { 30, 141 }
Source.Reset()
Source.Load()
M.state.worn = { [3] = 140 }
got = ids(run({ slot = "SHOULDER", better = true }))
check("healer: less healing is no upgrade", got[141] == nil or got[141].verdict ~= "UPGRADE", true)
Settings.SetSpec("SHADOW")
check("role switched", next(Settings.Roles("PRIEST")), "CASTER")
got = ids(run({ slot = "SHOULDER", better = true }))
check("caster: more spell damage is", got[141] and got[141].verdict, "UPGRADE")
Settings.SetSpec("DISC")
local diff = Filter.Diff(M.items[141] and ns.Items.Get(141), ns.Items.Get(140))
local parts = {}
for _, d in ipairs(diff) do parts[#parts + 1] = ("%s%+d"):format(d.key, d.delta) end
check("diff stat by stat", table.concat(parts, " "), "INT+2 HEAL-7 SPELLDMG+8")
check("compared with the worn one", Filter.Against(Rules.SLOT.SHOULDER, nil, "HEAL").id, 140)
M.state.worn = { [13] = 114, [14] = 125 }
check("trinkets: with the one with stats", Filter.Against(Rules.SLOT.TRINKET, nil, "HEAL").id, 114)
check("empty slot: nothing", Filter.Against(Rules.SLOT.HEAD, nil, "HEAL"), nil)
M.state.worn = { [13] = 114 }
check("one trinket, the other slot empty: compared with nothing", Filter.Against(Rules.SLOT.TRINKET, nil, "HEAL"), nil)
M.state.worn = { [5] = 104, [13] = 106, [14] = 114 }

section("Rules")
check("cloak is no armour type", Rules.IsBestArmor("WARRIOR", 4, 1, "INVTYPE_CLOAK", 60), true)
check("warrior plate at 40", Rules.CanWear("WARRIOR", 4, 4, "INVTYPE_HEAD", 40), true)
check("warrior plate at 39", Rules.CanWear("WARRIOR", 4, 4, "INVTYPE_HEAD", 39), false)
check("priest wand", Rules.CanWear("PRIEST", 2, 19, "INVTYPE_RANGEDRIGHT"), true)
check("priest sword", Rules.CanWear("PRIEST", 2, 7, "INVTYPE_WEAPON"), false)
check("shield: paladin", Rules.CanWear("PALADIN", 4, 6, "INVTYPE_SHIELD"), true)
check("shield: rogue", Rules.CanWear("ROGUE", 4, 6, "INVTYPE_SHIELD"), false)
check("one-hander off hand: rogue", Rules.InSlot(Rules.SLOT.OFFHAND, "INVTYPE_WEAPON", "ROGUE"), true)
check("one-hander off hand: priest", Rules.InSlot(Rules.SLOT.OFFHAND, "INVTYPE_WEAPON", "PRIEST"), false)
check("every class has roles", #Rules.CLASSES, 9)

section("Character window")
local buttons = ns.CharButtons.Buttons()
check("a button per slot", #buttons, 17)
Settings.Set("charButtonSize", 20)
Settings.Set("charButtonPoint", "TOPLEFT")
Settings.Set("charButtonX", 3)
Settings.Set("charButtonY", -4)
local b = buttons[1]
check("size", b:GetWidth(), 20)
local p, rel, relPoint, x, y = b:GetPoint("CENTER")
check("anchored at the chosen point", relPoint, "TOPLEFT")
check("offset", x .. "/" .. y, "3/-4")
check("size kept in range", (function() Settings.Set("charButtonSize", 99); return b:GetWidth() end)(), 32)
Settings.Set("charButtons", false)
check("switched off", b:IsShown(), false)
Settings.Set("charButtons", true)
b:GetScript("OnEnter")(b)
check("tooltip counts", GameTooltip._lines[1] ~= nil, true)

section("Window")
ns.Window.Open()
check("opens", ns.Window.IsShown(), true)
check("entries", #ns.Window.Entries() > 0, true)
Settings.Set("filterBetter", false)
buttons[5]:GetScript("OnClick")(buttons[5])
check("from a slot: better on", Settings.Get("filterBetter"), true)
local wornRow = ns.Window.Frame().worn
wornRow:GetScript("OnEnter")(wornRow)
check("worn row: its tooltip", wornRow.link ~= nil and GameTooltip:IsShown(), true)
local row1 = ns.Window.Frame().list.rows[1]
row1:GetScript("OnEnter")(row1)
local seen = table.concat(GameTooltip._lines or {}, "|")
check("row tooltip: compared with the worn", seen:find("Compared with Robe of Healing", 1, true) ~= nil, true)
check("from a slot: that slot", ns.Window.State().slot, "CHEST")
check("from a slot: its entries", ns.Window.Entries()[1].item.equipLoc:find("CHEST", 1, true) ~= nil
    or ns.Window.Entries()[1].item.equipLoc == "INVTYPE_ROBE", true)
do
    local win = ns.Window.Frame()
    local function search(text)
        win.search:SetText(text)
        win.search:GetScript("OnTextChanged")(win.search)
    end
    search("plate")
    check("global search pauses source filters", win.sourceChips[1]:IsEnabled(), false)
    check("global search pauses slot selection", win.slots[1]:IsEnabled(), false)
    check("global search hides the worn row", win.worn:IsShown(), false)
    check("global search labels absolute scores", win.heads.points.text:GetText(), ns.L.COL_POINTS)
    check("global search explains its scope", win.slotName:GetText(), ns.L.GLOBAL_SEARCH)
    check("global search has no comparison", ns.Window.Entries()[1].delta, nil)
    win.search.clear:GetScript("OnClick")(win.search.clear)
    check("clear button empties the search", win.search:GetText(), "")
    search("")
    check("clearing restores the slot", win.worn:IsShown() and ns.Window.State().slot, "CHEST")
    check("clearing restores filters", win.sourceChips[1]:IsEnabled(), true)
    check("clearing restores comparison", win.heads.points.text:GetText(), ns.L.COL_DELTA)
end
local function openItem(id)
    for i, e in ipairs(ns.Window.Entries()) do if e.item.id == id then ns.Window.OpenEntry(i) return true end end
end
local state0 = ns.Window.State()
state0.slot, state0.invSlot = nil, nil
Settings.Set("filterBetter", false)
ns.Window.Update()
check("panel closed at first", ns.Panel.IsShown(), false)
check("priest: no best armour chip", ns.Window.Frame().armorChip:IsShown(), false)
ns.Window.State().class = "WARRIOR"
ns.Window.Relayout()
check("warrior: best armour chip", ns.Window.Frame().armorChip:IsShown(), true)
ns.Window.State().class = nil
ns.Window.Relayout()

section("Finder layouts")
do
    local W, f = ns.Window, ns.Window.Frame()
    local function click(b) b:GetScript("OnClick")(b, "LeftButton") end
    local function selectLayout(key)
        click(f.layoutToggle)
        check("layout picker opens", f.layoutMenu:IsShown(), true)
        click(f.layoutMenu.items[key])
        check("layout picker closes", f.layoutMenu:IsShown(), false)
        check("layout applied", f.layout, key)
        check("layout saved", Settings.Get("layout"), key)
    end
    local function snapshot()
        local keys = {}
        for _, e in ipairs(W.Entries()) do
            keys[#keys + 1] = ("%s:%s:%s:%s"):format(e.item.id, tostring(e.points), tostring(e.delta), tostring(e.verdict))
        end
        return table.concat(keys, ",")
    end
    local baseline = snapshot()
    local width, originalTop = f:GetWidth(), f.listTop
    local oldFilters = {}
    for k in pairs(Settings.DEFAULTS) do
        if k:find("^filter") then oldFilters[k] = Settings.Get(k) end
    end
    for _, key in ipairs({ "SHADOW", "ATLAS", "PRISM" }) do
        selectLayout(key)
        check("unfiltered IDs, order and scores unchanged", snapshot(), baseline)
        check("layout keeps list width", f.body:GetWidth(), width)
        check("layout has an inspector", f.side:IsShown(), true)
        check("growth covers header height", f:GetHeight() - f.listTop >= f.baseHeight - originalTop, true)
        check("map in atlas", f.side.map:IsShown(), key == "ATLAS")
        check("caption on character", f.slots[1].caption:IsShown(), key == "SHADOW")
        check("chart in prism and shadow", f.chartTitle:IsShown(), key == "PRISM" or key == "SHADOW")
        local parent = key == "SHADOW" and f.side or f.body
        check("class picker over the portrait in Shadow", select(2, f.classChip:GetPoint("TOPLEFT")), parent)
        check("specs follow class picker", select(2, f.specChips[1]:GetPoint("TOPLEFT")), parent)
        if key == "SHADOW" then
            local entry = { item = { id = 111, failed = true }, drops = {}, slot = Rules.SLOT.TRINKET }
            ns.Layouts.Preview(f, entry)
            check("unknown item has a name fallback", f.side.name:GetText(), ns.L.ITEM_ID:format(111))
            check("preview ends loading", f.side.score:GetText(), ns.L.NO_DATA)
            check("unknown item has no invented losses", f.side.stats[1]:IsShown(), false)
        end
        local row = f.list.rows[2]
        row:GetScript("OnEnter")(row)
        check("hover previews second item", f.side.entry, row.entry)
        row:GetScript("OnLeave")(row)
    end
    local best = {}
    local upgrades = Filter.Run(Filter.Options({ better = true, alternatives = true }))
    for _, e in ipairs(upgrades) do
        if e.delta and e.delta > 0 then best[e.slot.key] = math.max(best[e.slot.key] or 0, e.delta) end
    end
    check("example has upgrades", next(best) ~= nil, true)
    for _, b in ipairs(f.slots) do
        check("bar agrees with actual filter " .. b.slot.key, b.chart.best and b.chart.best.score, best[b.slot.key])
    end
    for _, key in ipairs({ "SHADOW", "PRISM" }) do
        selectLayout(key)
        local fullWidth = f:GetWidth()
        local _, _, _, right = f.list:GetPoint("BOTTOMRIGHT")
        click(f.slots[1].chart)
        check("chart selects slot", W.State().slot, "HEAD")
        check("chart remains visible", f.chartTitle:IsShown(), true)
        for _, b in ipairs(f.slots) do
            check("other slots keep their scores " .. b.slot.key, b.chart.best and b.chart.best.score, best[b.slot.key])
        end
        click(f.allSlots)
        check("all slots again", W.State().slot, nil)
        local rowHeight = f.list.rows[1]:GetHeight()
        W.OpenEntry(1)
        local panel = ns.Panel.Frame()
        check("row height stays constant", f.list.rows[1]:GetHeight(), rowHeight)
        check("item name in details", panel.itemName:GetText(), f.list.rows[1].name:GetText())
        check("no detail expansion", f.list.rows[1].details, nil)
        check("mode control in filter area", f.modes[2]:GetParent(), f.lootControls)
        check("dungeon shortcut in loot area", f.instances:GetParent(), f.lootControls)
        check("detail stays within same window", f:GetWidth(), fullWidth)
        check("detail stays inside frame", select(2, panel:GetPoint(key == "SHADOW" and "TOPRIGHT" or "TOP")),
            key == "SHADOW" and f or f.side)
        check("bars stay visible with details", f.chartTitle:IsShown(), true)
        check("source leaves slots visible", panel.dockBack:IsShown(), key == "PRISM")
        check("only shadow reflows list", select(4, f.list:GetPoint("BOTTOMRIGHT")) < right, key == "SHADOW")
        check("active preview collapses", f.side.detail.text:GetText(), ns.L.LAYOUT_COLLAPSE)
        if key == "SHADOW" then click(f.side.detail) else panel.onClose() end
        check("list regains its full width", select(4, f.list:GetPoint("BOTTOMRIGHT")), right)
        check("list after closing details", snapshot(), baseline)
    end
    click(f.modes[2])
    check("upgrade shortcut enables comparison", Settings.Get("filterBetter"), true)
    check("upgrade shortcut excludes alternatives", Settings.Get("filterAlternatives"), false)
    click(f.modes[2])
    check("selected mode stays active", f.modes[2].get(), true)
    click(f.modes[3])
    check("alternatives keep comparison active", Settings.Get("filterBetter"), true)
    check("alternatives included", Settings.Get("filterAlternatives"), true)
    check("upgrades only deselected", f.modes[2].get(), false)
    click(f.modes[1])
    check("all restores filter", snapshot(), baseline)
    local function search(text)
        f.search:SetText(text)
        f.search:GetScript("OnTextChanged")(f.search)
    end
    search("plate")
    check("chart distinguishes absolute scores", f.chartTitle:GetText(), ns.L.LAYOUT_POINTS)
    check("no false comparison during search", f.side.old:IsShown(), false)
    selectLayout("ATLAS")
    check("preserves search", W.State().text, "plate")
    check("search pauses map", f.side.map.pins[2]:IsEnabled(), false)
    search("")
    click(f.side.map.pins[4])
    check("craft pin selects crafting", Settings.Get("filterCrafting"), true)
    check("craft pin excludes raids", Settings.Get("filterRaids"), false)
    check("craft pin excludes dungeons", Settings.Get("filterDungeons"), false)
    click(f.side.map.pins[4])
    check("second click restores all source types", Settings.Get("filterRaids"), true)
    for k, v in pairs(oldFilters) do Settings.Set(k, v) end
    local id = f.side.entry.item.id
    local listed = ns.Shopping.Has(id)
    click(f.side.shop)
    check("inspector toggles item", ns.Shopping.Has(id), not listed)
    selectLayout("SHADOW")
    check("same list across layouts", ns.Shopping.Has(id), not listed)
    click(f.side.shop)
    check("inspector restores item", ns.Shopping.Has(id), listed)
    local theme = ns.Themes.Current()
    local color = ns.Themes.Color("TECH")
    ns.Themes.Switch("TECH")
    ns.Themes.SetColor("GREEN")
    for i = 1, 3 do
        check("portrait caption uses live theme", f.side.spec._textColor[i], ns.Themes.Accent()[i])
        check("bars use live theme", f.slots[1].chart.bg._vertex[i], ns.Themes.Accent()[i])
    end
    ns.Themes.SetColor(color)
    ns.Themes.Switch(theme)
    local art = {}
    local oldSpec = ns.CharDB().spec
    for class, specs in pairs(Rules.SPECS) do
        local original = Rules.SpecOf(class)
        for _, spec in ipairs(specs) do
            if class == M.state.class then ns.CharDB().spec = spec.id else Rules.Choose(class, spec.id) end
            ns.Layouts.Refresh(f, {}, false, class)
            local file = f.side.art._texture
            local path = "Media/Layouts/Portraits/" .. class .. "_" .. spec.id .. ".png"
            check("unique portrait " .. class .. spec.id, file == ("Interface\\AddOns\\ForeverLootFinder\\" .. path:gsub("/", "\\")) and not art[file], true)
            local image = assert(io.open(ROOT .. "/" .. path, "rb"))
            check("PNG portrait", image:read(8), "\137PNG\r\n\26\n")
            image:close()
            art[file] = true
            check("portrait label " .. class .. spec.id, f.side.spec:GetText(), ns.L[Rules.SpecLabelKey(class, spec)])
        end
        if class ~= M.state.class then Rules.Choose(class, original.id) end
    end
    ns.CharDB().spec = oldSpec
    W.Update()
    click(f.tabs.shop)
    selectLayout("PRISM")
    check("shopping tab remains open", f.shop:IsShown() and not f.side:IsShown(), true)
    click(f.tabs.loot)
    selectLayout("COMPACT")
    check("original width", f:GetWidth(), width)
    check("original list top", f.listTop, originalTop)
    check("original has no side column", f.side:IsShown(), false)
    check("unchanged after round trip", snapshot(), baseline)
end

openItem(102)
local P = ns.Panel.Frame()
check("panel opens with a row", ns.Panel.IsShown(), true)
check("panel: the dungeon", P.title:GetText(), "The Deadmines")
check("panel: the map's tiles", P.map.tiles[12] and P.map.tiles[12]:IsShown(), true)
check("panel: entrance marked", P.map.marker:IsShown(), true)
local _, _, _, mx, my = P.map.marker:GetPoint("CENTER")
check("panel: marker where the entrance is", math.floor(mx + 0.5) .. "/" .. math.floor(my + 0.5),
    math.floor(0.42 * 306 + 0.5) .. "/" .. math.floor(-0.71 * 668 * 306 / 1002 + 0.5))
check("panel: the boss", P.who:GetText(), "Cookie")
check("panel: model shown", P.model:IsShown(), true)
openItem(104)
check("panel: skip the empty map for a raid", P.map:IsShown(), false)
openItem(130)
check("panel: quest", P.who:GetText(), "Quest: Red Silk Bandanas")
check("panel: no model for a quest", P.model:IsShown(), false)
check("panel: no art for a quest", P.art:IsShown(), false)
openItem(150)
check("panel: craft title", P.title:GetText(), "Tailoring")
check("panel: no map for a craft", P.map:IsShown(), false)
check("panel: profession art shown", P.art:IsShown(), true)
P.art:GetScript("OnUpdate")(P.art, 1.5)   -- frame 22: second sheet, k 2
check("panel: both sheets loaded", P.art.sheets[2]._texture:match("Tailoring_2%.png$") ~= nil, true)
check("panel: art plays into sheet 2", P.art.sheets[2]:GetAlpha() == 1 and P.art.sheets[1]:GetAlpha() == 0, true)
check("art for a TBC table", ns.Panel.ArtFor("LeatherworkingBC"), "Leatherworking")
check("art for engineering", ns.Panel.ArtFor("EngineeringBC"), "Engineering")
check("no art for cooking", ns.Panel.ArtFor("Cooking"), nil)
local mats = P.mats
check("panel: reagents table", mats.rows[1].name:GetText() .. " / " .. mats.rows[2].name:GetText(), "6× Runecloth / 1× #14341")
M.linked = nil
IsModifiedClick = function(what) return what == "CHATLINK" end
mats.rows[1].hit:GetScript("OnClick")(mats.rows[1].hit)
IsModifiedClick = function() return false end
check("panel: shift-click links a reagent", M.linked ~= nil and M.linked:find("14047") ~= nil, true)
-- "Track recipe": Blizzard's recipe tracking, which Forever Quest Log shows too.
check("panel: no tracking without the API", P.track:IsShown(), false)
local tracked = {}
C_TradeSkillUI = { SetRecipeTracked = function(id, on) tracked[id] = on or nil end,
    IsRecipeTracked = function(id) return tracked[id] == true end }
ns.Panel.Refresh()
check("panel: track chip shown", P.track:IsShown(), true)
check("panel: chip off at first", P.track.tick:IsShown(), false)
P.track:GetScript("OnClick")(P.track)
check("panel: recipe spell tracked", tracked[P.spellID] and P.spellID ~= nil, true)
check("panel: chip ticked", P.track.tick:IsShown(), true)
P.track:GetScript("OnClick")(P.track)
check("panel: untracked again", tracked[P.spellID], nil)
-- Reagents from the client (they follow hotfixes); AtlasLoot's when it gives none or half a list.
local slot = function(id, n, kind) return { reagentType = kind or 1, required = true, quantityRequired = n, reagents = { { itemID = id } } } end
local schematic = { reagentSlotSchematics = { slot(14047, 4), slot(14341, 1), slot(99, 1, 0) } }
C_TradeSkillUI.GetRecipeSchematic = function() return schematic end
ns.Panel.Refresh()
check("panel: client's reagents", mats.rows[1].name:GetText() .. " / " .. mats.rows[2].name:GetText() .. " / " .. tostring(mats.rows[3] ~= nil and mats.rows[3].name:IsShown()), "4× Runecloth / 1× #14341 / false")
schematic.reagentSlotSchematics[2].reagents = {}
ns.Panel.Refresh()
check("panel: half a list: AtlasLoot's", mats.rows[1].name:GetText(), "6× Runecloth")
C_TradeSkillUI = nil
check("panel: no prices yet: hint", mats:IsShown() and mats.hints[1]:GetText(), ns.L.MATS_NONE)
-- The auction house: two Runecloth auctions (stacks of 20 at 2g, of 10 at 1g 50s).
local Prices = ns.Prices
GetRealmName = function() return "Testrealm" end
local auctions = { { 20, 20000, 14047 }, { 10, 15000, 14047 }, { 1, 0, 14341 } }
C_AuctionHouse = {
    ReplicateItems = function() M.replicated = (M.replicated or 0) + 1 end,
    GetNumReplicateItems = function() return #auctions end,
    GetReplicateItemInfo = function(i)
        local a = auctions[i + 1]
        return "x", 1, a[1], 1, true, 1, nil, 0, 0, a[2], 0, nil, nil, nil, nil, 0, a[3], true
    end,
}
AuctionHouseFrame = CreateFrame("Frame")
M.Fire("ADDON_LOADED", "Blizzard_AuctionHouseUI")
local scan
for _, f in ipairs(M.frames) do if f._parent == AuctionHouseFrame then scan = f end end
check("scan button on the auction house", scan ~= nil and scan:IsEnabled() ~= false, true)
scan:GetScript("OnClick")(scan)
check("scan fetches every auction", M.replicated, 1)
scan:GetScript("OnEvent")(scan, "REPLICATE_ITEM_LIST_UPDATE")
check("cheapest per unit", Prices.Get(14047), 1000)
check("no buyout: no price", Prices.Get(14341), nil)
check("then 20 minutes to wait", Prices.Wait() > 19 * 60 and scan:IsEnabled() == false, true)
M.RunTimers()   -- the 60 s timeout of that scan: already answered, nothing to do
check("answered scan keeps its cooldown", Prices.Wait() > 19 * 60, true)
local saved = ForeverLootFinderDB.prices["Testrealm-Alliance"]
saved.asked = 0
auctions = {}
scan:GetScript("OnClick")(scan)
scan:GetScript("OnEvent")(scan, "REPLICATE_ITEM_LIST_UPDATE")
check("an empty answer keeps the prices", Prices.Get(14047), 1000)
saved.asked = 0
scan:GetScript("OnClick")(scan)
M.RunTimers()   -- no answer within 60 s
check("no answer: button free again", Prices.Wait(), 0)
scan:GetScript("OnClick")(scan)
scan:GetScript("OnHide")(scan)
check("AH closed while scanning: button free again", Prices.Wait(), 0)
M.timers = {}
saved.asked = time()
check("money: no copper", Prices.Money(123456), "12|cffffd700g|r 34|cffc7c7cfs|r")
check("money: copper only under a silver", Prices.Money(56), "56|cffeda55fc|r")
ns.Panel.Refresh()
check("panel: price each and line total", mats.rows[1].each:GetText() .. " / " .. mats.rows[1].sum:GetText(),
    Prices.Money(1000) .. " / " .. Prices.Money(6000))
check("panel: no price: dash", mats.rows[2].each:GetText(), "–")
check("panel: sum of those with a price", mats.total:GetText(), Prices.Money(6000))
check("fresh prices, one missing: only that hint", mats.hints[1]:GetText(), ns.L.MATS_SOME)
do
    local shop = ns.Shopping
    M.state.bags = { [14047] = 4, [14341] = 1 }
    M.Fire("BAG_UPDATE_DELAYED")
    check("material cost is for two missing cloth", mats.total:GetText(), Prices.Money(2000))
    check("stock covers the unpriced thread", mats.hints[1]:GetText(), "")
    check("enough thread needs no purchase", mats.rows[2].sum:GetText(), "–")
    mats.add:GetScript("OnClick")(mats.add)
    check("only missing materials go on the list", shop.Has(14047) and not shop.Has(14341), true)
    check("goal includes the four already in bags", shop.Entries()[1].goal, 6)
    check("added materials disable the action", mats.add:IsEnabled(), false)
    shop.AddMissing(mats.drop)
    check("no duplicate recipe on repeat", #shop.Entries(), 1)
    shop.SetGoal(14047, 10)
    M.state.bags[14341] = 0
    M.Fire("BAG_UPDATE_DELAYED")
    check("missing thread enables the button again", mats.add:IsEnabled(), true)
    shop.AddMissing(mats.drop)
    check("larger existing goal survives", shop.Entries()[1].goal, 10)
    check("also add missing thread", shop.Has(14341), true)
    shop.Remove(14047)
    shop.Remove(14341)
    M.state.bags[14047], M.state.bags[14341] = 6, 2
    M.Fire("BAG_UPDATE_DELAYED")
    check("all available hides the button", mats.add:IsShown(), false)
    check("no scan needed for owned materials", mats.totalLabel:GetText(), ns.L.MATS_READY)
    local rows = shop.Materials({ reagents = { 14047, 14047 }, counts = { 4, 5 } })
    check("combine repeat slots before subtracting bags", #rows == 1 and rows[1].left, 3)
    M.state.bags = nil
end
ForeverLootFinderDB.prices["Testrealm-Alliance"].at = time() - 3 * 86400
ns.Panel.Refresh()
check("prices older than 2 days: second hint", mats.hints[2]:GetText(), ns.L.MATS_OLD)
-- A world drop: its auction price (the scan keeps every item), else a word that there is none.
ns.Panel.Show(ns.Window.Frame(), { item = { id = 160 }, drops = { { item = 160, instance = "", world = true } } })
check("world drop: no auction price", P.who:GetText(), ns.L.AH_NONE)
ForeverLootFinderDB.prices["Testrealm-Alliance"].items[160] = 45000
ns.Panel.Show(ns.Window.Frame(), { item = { id = 160 }, drops = { { item = 160, instance = "", world = true } } })
check("world drop: auction price and its age", P.who:GetText() .. " | " .. P.whoDetail:GetText(),
    ns.L.AH_PRICE:format(Prices.Money(45000)) .. " | " .. ns.L.MATS_AGE:format(Prices.Age(ForeverLootFinderDB.prices["Testrealm-Alliance"].at)))
openItem(102)   -- back to a row of the window (its × closes through the window)
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return id == 14341 and 500 or nil end } } }
check("Auctionator's price first", Prices.Get(14341), 500)
Auctionator.API.v1.GetAuctionAgeByItemID = function() return 3 end
check("Auctionator's age in days", select(2, Prices.Get(14341)) <= time() - 3 * 86400, true)
Auctionator = { API = { v1 = { GetAuctionPriceByItemLink = function(_, link) return link == "item:14341" and 700 or nil end } } }
check("Auctionator by link", Prices.Get(14341), 700)
Auctionator = nil
P.bar.close:GetScript("OnClick")(P.bar.close)
check("panel: closed by its ×", ns.Panel.IsShown(), false)
check("themes switch", ns.Themes.Switch("PITWALL"), true)
check("still shown under Pitwall", ns.Window.IsShown(), true)
check("registered for the hub", _G.ForeverThemes ~= nil, true)
-- HD: each theme on its base's part, every colour its own backdrop, untinted.
check("HD offered after the others", table.concat(LibForeverThemes.SpecIds(ns.Themes.SPECS), " ", 13, 19),
    "WOOD_HD TECH_HD PARCHMENT_HD RUNESTONE_HD GLASS_HD COMIC_HD FROST_HD")
check("glass HD: lighter fill to show the glass", ns.Themes.SPECS.GLASS_HD.art.alpha .. "/"
    .. ns.Themes.SPECS.GLASS.art.alpha, "60/90")
check("wood HD switches", ns.Themes.Switch("WOOD_HD"), true)
check("wood HD: its own backdrop", ns.Themes.Back(ns.Themes.Art()), "WoodHDEbony")
check("wood HD: untinted", table.concat(ns.Themes.Tint(ns.Themes.Art()), ",", 1, 3), "1,1,1")
check("still shown under Wood HD", ns.Window.IsShown(), true)
-- The framed theme (LibForeverThemes 10): a frame outside the rim, a strip along the top.
check("framed: offered after the others", table.concat(LibForeverThemes.MenuIds(
    LibForeverThemes.SpecIds(ns.Themes.SPECS)), " ", 13), "GOBLIN CLASSIC2")
for _, f in ipairs({ "Fonts/Bungee-Regular.ttf", "Fonts/Rubik-Medium.ttf",
    "Themes/GoblinSoot.tga", "Themes/GoblinCopper.tga", "Themes/GoblinHazard.tga" }) do
    local fh = io.open(ROOT .. "/Libs/LibForeverThemes/Media/" .. f, "rb")
    check("framed: shipped " .. f, fh ~= nil, true)
    if fh then fh:close() end
end
local function file(tex) return tex._texture and tex._texture:match("[^\\]+$") end
local win = ns.Window.Frame()
local bar = win.bar
check("goblin switches", ns.Themes.Switch("GOBLIN"), true)
check("goblin: copper frame", win.frameStrips[1]:IsShown() and file(win.frameStrips[1]), "GoblinCopper")
local top = win.frameStrips[1]._points.TOPLEFT
check("goblin: frame outside the rim", top[3] < 0 and top[4] > 0, true)
check("goblin: hazard only a 5 px strip, repeating", file(bar.fill) .. " " .. bar.fill:GetHeight() .. " "
    .. tostring(bar.fill:GetHorizTile()), "GoblinHazard 5 true")
check("goblin: no banner ends", bar.ends[1]:IsShown(), false)
check("goblin: title as the theme's text", win.title._textColor[1], 0.96)
-- Bungee refused on first use: Friz meanwhile, then styled (and measured) once more.
local bungee = ns.Media.FontPath("Bungee")
local setFont, refusedOnce = win.title.SetFont, false
win.title.SetFont = function(self, path, ...)
    if path == bungee and not refusedOnce then refusedOnce = true; return false end
    return setFont(self, path, ...)
end
ns.Themes.Switch("CLASSIC"); M.RunTimers()
ns.Themes.Switch("GOBLIN")
check("goblin font refused: Friz meanwhile", (win.title:GetFont()), ns.Media.FontPath("Friz Quadrata"))
M.RunTimers()
check("goblin font refused: taken a moment later", (win.title:GetFont()), bungee)
-- SetFont says yes but the text did not take it (GetFont): tried again until it did, then drawn anew.
local ignored, texts = 0, {}
win.title.SetFont = function(self, path, ...)
    if path == bungee and ignored < 3 then ignored = ignored + 1; return true end
    return setFont(self, path, ...)
end
local setText = win.title.SetText
win.title.SetText = function(self, t) texts[#texts + 1] = t; return setText(self, t) end
ns.Themes.Switch("CLASSIC"); M.RunTimers()
ns.Themes.Switch("GOBLIN")
for _ = 1, 6 do M.RunTimers() end
check("goblin font not taken: retried until it is", (win.title:GetFont()), bungee)
check("goblin font not taken: text drawn anew", table.concat(texts, "|"):find("^.*||") ~= nil, true)
win.title.SetText = setText
win.title.SetFont = setFont
-- Classic 2.0 (LibForeverThemes 14): hammered gold frame, the slate title band
-- stretched to the bar's full height, gold headings over light text, Friz throughout.
for _, f in ipairs({ "Classic2Back", "Classic2Frame", "Classic2Banner" }) do
    local fh = io.open(ROOT .. "/Libs/LibForeverThemes/Media/Themes/" .. f .. ".tga", "rb")
    check("classic 2.0: shipped " .. f, fh ~= nil, true)
    if fh then fh:close() end
end
check("classic 2.0 switches", ns.Themes.Switch("CLASSIC2"), true)
M.RunTimers()
check("classic 2.0: gold frame", win.frameStrips[1]:IsShown() and file(win.frameStrips[1]), "Classic2Frame")
check("classic 2.0: backdrop untinted", file(win.themeBack) .. " "
    .. table.concat(ns.Themes.Tint(ns.Themes.Art()), ",", 1, 3), "Classic2Back 1,1,1")
check("classic 2.0: 1 px rim in the library's colour", win.rims[1]:IsShown() and ns.ThemeArt.WindowRim(), 1)
check("classic 2.0: title band stretched, full height", file(bar.fill) .. " " .. bar.fill:GetHeight() .. " "
    .. tostring(bar.fill:GetHorizTile()), "Classic2Banner " .. bar:GetHeight() .. " false")
check("classic 2.0: no banner ends", bar.ends[1]:IsShown(), false)
check("classic 2.0: title gold", table.concat(win.title._textColor, ",", 1, 3), "1,0.82,0")
check("classic 2.0: muted text its own grey, opaque", table.concat(win.footer._textColor, ","), "0.82,0.8,0.76,1")
check("classic 2.0: fonts", (win.title:GetFont()) .. " " .. ns.Themes.BodyFont(),
    ns.Media.FontPath("Friz Quadrata") .. " Friz Quadrata")
check("classic 2.0: names", ns.Locales.enUS.THEME_CLASSIC2 .. "/" .. ns.Locales.deDE.THEME_CLASSIC2 .. "/"
    .. ns.Locales.enUS.THEME_COLOR_CLASSIC2_GOLD .. "/" .. ns.Locales.deDE.THEME_COLOR_CLASSIC2_GOLD,
    "Classic 2.0/Klassisch 2.0/Gold/Gold")
-- LibForeverThemes 15: the options windows' ornaments.
check("classic 2.0: title in the game's gold", table.concat(ns.Themes.Accent(), ",", 1, 3), "1,0.82,0")
local corner = win.bigCorners[1]
check("classic 2.0: the big corners", corner:IsShown() and file(corner), "Classic2CornerLarge")
check("classic 2.0: arms as wide as the frame band", corner:GetWidth(), 22)
check("classic 2.0: at the band's outer corner", table.concat(corner._points.TOPLEFT, ",", 3), "-6,6")
check("classic 2.0: the right ones mirrored", table.concat(win.bigCorners[4]._texCoord, ","), "1,0,1,0")
check("classic 2.0: filigree low in the window", win.watermark:IsShown() and file(win.watermark) .. " "
    .. win.watermark:GetWidth() .. " " .. win.watermark:GetAlpha(), "Classic2Watermark 180 0.35")
check("classic 2.0: heading end", ns.ThemeArt.HeadingEnd():match("[^\\]+$"), "Classic2HeadingEnd")
local gear = win.gear
local function gearLook() return file(gear.icon) .. " " .. table.concat(gear.icon._vertex, ",", 1, 3) end
check("classic 2.0: the embossed gear, untinted and dimmed", gearLook(), "Classic2IconGear 0.85,0.85,0.85")
gear:GetScript("OnEnter")(gear)
check("classic 2.0: the gear bright under the mouse", gearLook(), "Classic2IconGear 1,1,1")
gear:GetScript("OnLeave")(gear)
local fullH = win:GetHeight()
win:SetHeight(32)   -- folded to its title bar
ns.ThemeArt.FitExtras(win)
check("classic 2.0: no corners, no filigree on a bar", win.bigCorners[1]:IsShown() or win.watermark:IsShown(), false)
win:SetHeight(fullH)
ns.ThemeArt.FitExtras(win)
ns.Themes.Switch("PITWALL")
check("pitwall after them: no corners, filigree, heading end", win.bigCorners[1]:IsShown()
    or win.watermark:IsShown() or ns.ThemeArt.HeadingEnd() ~= nil, false)
check("pitwall after them: no frame, no ends", win.frameStrips[1]:IsShown() or bar.ends[1]:IsShown(), false)
check("pitwall after them: the strip a colour again", bar.fill:GetHorizTile() == false and bar.fill._texColor ~= nil, true)
check("pitwall after them: coins as they were", Prices.Money(10000), "1|cffffd700g|r")
check("pitwall after them: Blizzard's gear in white", gearLook(), "UI-OptionsButton 1,1,1")
gear:GetScript("OnEnter")(gear)
check("pitwall after them: the gear unchanged under the mouse", gearLook(), "UI-OptionsButton 1,1,1")
ns.Themes.Switch("CLASSIC")
check("classic after them: no frame", win.frameStrips[1]:IsShown(), false)
-- A theme the library dropped (Azeroth, LibForeverThemes 13) still saved: drawn as Classic.
ns.DB().theme = "AZEROTH"
ns.Window.Restyle()
check("removed theme saved: classic", ns.Themes.Current() .. " " .. tostring(win.frameStrips[1]:IsShown()), "CLASSIC false")
check("removed theme saved: another theme switches", ns.Themes.Switch("GOBLIN"), true)
ns.Themes.Switch("CLASSIC")
ns.Options.Open()
check("options open", ns.Options.IsShown(), true)
ns.Options.ShowPage("character")
check("character page", ns.Options.Current(), "character")
ns.Options.ShowPage("weights")
check("weights page hidden without Advanced", ns.Options.Current(), "general")
Settings.Set("advanced", true)
ns.Options.ShowPage("weights")
check("weights page with Advanced", ns.Options.Current(), "weights")
local page = _G.ForeverLootFinderPageweights
local sliders = 0
for _, row in ipairs(page.rows) do if row.slider then sliders = sliders + 1 end end
check("weights page: the role's stats, those the spec leaves at 0 too (disc priest: 7)", sliders, 7)
Settings.Set("advanced", false)
-- HD themes are colours of their base: not in the theme menu.
ns.Themes.Switch("TECH")
ns.Options.ShowPage("general")
_G.ForeverLootFinderPagegeneral.relayout()
local function optionRow(label)
    for _, row in ipairs(_G.ForeverLootFinderPagegeneral.rows) do
        if row.opts and row.opts.label == ns.L[label] then return row end
    end
end
local themeOpt, colourOpt = optionRow("OPT_THEME_CHOICE").opts, optionRow("OPT_THEME_COLOR").opts
local themeValues = {}
for _, item in ipairs(themeOpt.items()) do themeValues[#themeValues + 1] = item.value end
check("theme menu: no HD", table.concat(themeValues, " "):find("_HD") == nil, true)
local colours = colourOpt.items()
check("colour menu: tech's own, then HD", #colours .. " " .. colours[1].text .. " / " .. colours[#colours].text,
    #LibForeverThemes.Colors("TECH") + #LibForeverThemes.Colors("TECH_HD") .. " " .. ns.L.THEME_COLOR_TECH_CYAN
    .. " / HD " .. ns.L["THEME_COLOR_TECH_HD_" .. LibForeverThemes.Colors("TECH_HD")[#LibForeverThemes.Colors("TECH_HD")]])
colourOpt.set("TECH_HD:CARBON")
check("HD colour: switches to the HD theme", ns.Themes.Current() .. " " .. ns.Themes.Color(), "TECH_HD CARBON")
check("HD colour: menus show base and HD entry", themeOpt.get() .. " " .. colourOpt.get(), "TECH TECH_HD:CARBON")
themeOpt.set("TECH")
check("theme menu: its base chosen again keeps HD", ns.Themes.Current(), "TECH_HD")
colourOpt.set("TECH:GREEN")
check("plain colour: back to the base", ns.Themes.Current() .. " " .. ns.Themes.Color(), "TECH GREEN")
ns.Themes.SetColor("CYAN", "TECH")
ns.Themes.Switch("CLASSIC")

section("Languages")
local en, de = ns.Locales.enUS, ns.Locales.deDE
for class, specs in pairs(Rules.SPECS) do
    for _, spec in ipairs(specs) do
        local key = Rules.SpecLabelKey(class, spec)
        check("spec name " .. key, en[key] ~= nil and de[key] ~= nil, true)
    end
end
local missing = {}
for k in pairs(en) do if de[k] == nil then missing[#missing + 1] = k end end
table.sort(missing)
check("German has every key", table.concat(missing, ","), "")
local sharp = 0
for _, v in pairs(de) do if type(v) == "string" and v:find("ß", 1, true) then sharp = sharp + 1 end end
check("no sharp s", sharp, 0)
for _, slot in ipairs(Rules.SLOTS) do check("slot name " .. slot.key, en["SLOT_" .. slot.key] ~= nil, true) end
for _, role in ipairs(Rules.ROLES) do check("role " .. role, de["ROLE_" .. role] ~= nil, true) end
for _, id in ipairs(LibForeverThemes.SpecIds(ns.Themes.SPECS)) do
    if id ~= "CLASSIC" then
        check("theme name " .. id, en["THEME_" .. id] ~= nil, true)
        for _, c in ipairs(LibForeverThemes.COLORS[id] or {}) do
            check("colour name " .. id .. " " .. c.id, en["THEME_COLOR_" .. id .. "_" .. c.id] ~= nil, true)
        end
    end
end

section("No accidental globals")
local allowed = { ForeverLootFinderDB = true, ForeverLootFinderChar = true, SLASH_FOREVERLOOTFINDER1 = true,
    SLASH_FOREVERLOOTFINDER2 = true, ForeverLootFinder_OnAddonCompartmentClick = true,
    ForeverLootFinder_OnAddonCompartmentEnter = true, ForeverLootFinder_OnAddonCompartmentLeave = true,
    LibForeverThemes = true, ForeverThemes = true, ForeverThemesHub = true, ForeverDungeonJournal_NS = true, ForeverLootFinderWindow = true, ForeverLootFinderSearch = true,
    ["Forever Loot Finder Minimap"] = true, ForeverLootFinderOptions = true, ForeverLootFinderOptionsScroll = true,
    ForeverLootFinderInterfacePanel = true, ForeverLootFinderInterfaceOpen = true }
local stray = {}
for k in pairs(_G) do
    if type(k) == "string" and k:find("LootFinder", 1, true) and not allowed[k]
        and not k:find("^ForeverLootFinderPage") and not k:find("^ForeverLootFinderNav") then
        stray[#stray + 1] = k
    end
end
check("no stray globals", table.concat(stray, ","), "")

-- Opening before the tables are read: at once, with a spinner, the list after.
Source.Reset()
M.timers = {}
ns.Window.Open()
ns.Window.Update()
local lf = ns.Window.Frame()
check("loading: spinner at once", lf.list.spinner:IsShown(), true)
check("loading: no list yet", #ns.Window.Entries(), 0)
for _ = 1, 50 do if Source.Ready() then break end M.RunTimers() end
M.RunTimers()
check("loading: tables read over frames", Source.Ready(), true)
check("loading: spinner gone", lf.list.spinner:IsShown(), false)
check("loading: the list", #ns.Window.Entries() > 0, true)

-- Roles per class (the probe cases of the rule review).
local boots = Rules.Stats({ ITEM_MOD_STAMINA_SHORT = 21, ITEM_MOD_SPIRIT_SHORT = 18, ITEM_MOD_FROST_DAMAGE_DONE_SHORT = 20,
    RESISTANCE0_NAME = 69 })
Rules.Choose("MAGE", "FROST")   -- schools are a spec's: a frost mage's frost
check("frost boots: mage caster", (Rules.ForRole("CASTER", boots, "MAGE")), true)
check("frost boots: not a bear's", (Rules.ForRole("TANK", boots, "DRUID")), false)
check("frost boots: not a priest's heal", (Rules.ForRole("HEAL", boots, "PRIEST")), false)
local _, frostPts, frostMain = Rules.ForRole("CASTER", boots, "MAGE")
-- Two schools, one the class's own (Robe of Winter Night: frost and shadow 40).
local winter = { INT = 12, FROSTDMG = 40, SHADOWDMG = 40, ARMOR = 81 }
check("frost and shadow: a shadow priest's", (Rules.ForRole("CASTER", winter, "PRIEST")), true)
check("frost and shadow: counts the shadow", select(2, Rules.ForRole("CASTER", winter, "PRIEST")) > select(2, Rules.ForRole("CASTER", { INT = 12, ARMOR = 81 }, "PRIEST")), true)
check("frost only: still not a priest's", (Rules.ForRole("CASTER", { INT = 12, FROSTDMG = 40 }, "PRIEST")), false)
check("school damage as spell damage", frostMain, 20)
Rules.Choose("MAGE", "FIRE")
check("frost boots: not a fire mage's", (Rules.ForRole("CASTER", boots, "MAGE")), false)
Rules.Choose("DRUID", "BALANCE")
check("balance: arcane by its share", select(3, Rules.ForRole("CASTER", { ARCANEDMG = 100 }, "DRUID")), 62)
check("balance: nature by its share", select(3, Rules.ForRole("CASTER", { NATUREDMG = 100 }, "DRUID")), 38)
Rules.Choose("SHAMAN", "ELE")
check("elemental: fire by its share", select(3, Rules.ForRole("CASTER", { FIREDMG = 100 }, "SHAMAN")), 31)
check("elemental: nature by its share", select(3, Rules.ForRole("CASTER", { NATUREDMG = 100 }, "SHAMAN")), 69)
Rules.Choose("PALADIN", "UNSEALED")
check("holy damage: a ret paladin's", (Rules.ForRole("MELEE", { STR = 10, HOLYDMG = 20 }, "PALADIN")), true)
check("holy damage: Unsealed Wrath share", math.floor(Rules.Points("MELEE", { HOLYDMG = 20 }, "PALADIN") * 10 + 0.5), 159)
check("spell hit: a ret paladin's too", (Rules.ForRole("MELEE", { STR = 10, SHIT = 10 }, "PALADIN")), true)
Rules.Choose("DRUID", "CAT")
check("arcane damage: not a cat's", (Rules.ForRole("MELEE", { AGI = 10, ARCANEDMG = 20 }, "DRUID")), false)
Rules.Choose("MAGE", "ARCANE"); Rules.Choose("DRUID", "BALANCE"); Rules.Choose("PALADIN", "HOLY")
-- Weapons, wants and trinkets of the review (issue #1).
check("tribal guardian: an off-hand weapon with defense is a rogue's", (Rules.ForRole("MELEE", { ODPS = 41.4, DEF = 7, ARMOR = 100 }, "ROGUE")), true)
check("defense armour: still no rogue's", (Rules.ForRole("MELEE", { AGI = 10, DEF = 7 }, "ROGUE")), false)
check("polearm: druids learn it in Forever", Rules.CanWear("DRUID", Rules.WEAPON, 6, "INVTYPE_2HWEAPON"), true)
Rules.Choose("HUNTER", "WEAVE")
check("weave: a strength two-hander", (Rules.ForRole("RANGED", { STR = 20, DPS = 40 }, "HUNTER")), true)
Rules.Choose("HUNTER", "TURRET")
check("turret: not", (Rules.ForRole("RANGED", { STR = 20, DPS = 40 }, "HUNTER")), false)
check("bear: feral attack power wanted", Rules.SpecProfile("DRUID", "BEAR").want.FAP, true)
check("bear: classic weights to choose", Rules.CLASSIC["DRUID:BEAR"], true)
local use = {}
Rules.AddUse(13965, use)
check("on use: 5% crit as rating", use.CRIT, 70 * 20 / 300 * Rules.USE_SHARE)
use = {}
Rules.AddUse(272438, use)
check("on use: Weakness Analyzer's crit once", use.SCRIT, nil)
use = {}
Rules.AddUse(21180, use)
check("on use: generic attack power is AP alone", use.RAP, nil)
use = {}
Rules.AddUse(11811, use)
check("on use: armour alone is no stat", Rules.HasStats(use), false)
check("on use: armour from a Use: is", Rules.HasStats(use, true), true)
local bear = Rules.Stats({ ITEM_MOD_STAMINA_SHORT = 15, ITEM_MOD_AGILITY_SHORT = 10, RESISTANCE0_NAME = 200 })
local cat = Rules.Stats({ ITEM_MOD_STRENGTH_SHORT = 15, ITEM_MOD_AGILITY_SHORT = 15, RESISTANCE0_NAME = 100 })
check("bear tank: armour counts", select(2, Rules.ForRole("TANK", bear, "DRUID")) > select(2, Rules.ForRole("TANK", cat, "DRUID")), true)
local warder = Rules.Stats({ ITEM_MOD_STAMINA_SHORT = 20, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 10, ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 12 })
check("spell power tank set: paladin", (Rules.ForRole("TANK", warder, "PALADIN")), true)
check("spell power tank set: not a warrior's", (Rules.ForRole("TANK", warder, "WARRIOR")), false)
local hitCaster = Rules.Stats({ ITEM_MOD_INTELLECT_SHORT = 10, ITEM_MOD_HIT_RATING_SHORT = 10 })
check("hit for casters", (Rules.ForRole("CASTER", hitCaster, "MAGE")), true)
check("spell power heals", Rules.Stats({ ITEM_MOD_SPELL_POWER_SHORT = 20 }).HEAL, 20)
check("bonus armour read", select(3, Rules.Stats({ ITEM_MOD_EXTRA_ARMOR_SHORT = 93, RESISTANCE0_NAME = 200 })), 93)
check("no bonus armour", select(3, Rules.Stats({ RESISTANCE0_NAME = 200 })), nil)
local hitOff = ids(run({ class = "WARRIOR", roles = { TANK = true }, slot = Rules.SLOT.WRIST, better = false, now = false }))
local hitOn = ids(run({ class = "WARRIOR", roles = { TANK = true }, slot = Rules.SLOT.WRIST, better = false, now = false,
    tankHit = true }))
check("tank: hit items hidden by default", hitOff[208], nil)
check("tank: hit items on request, marked", hitOn[208] and hitOn[208].hit, 10)
M.items[209] = item("Tank Maul", 4, 61, 55, "INVTYPE_2HWEAPON", 2, 5, { ITEM_MOD_STAMINA_SHORT = 20, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 10 })
M.atlas.MoltenCore.items[#M.atlas.MoltenCore.items + 1] = { name = "Axe Boss", npcID = 9, [2] = { { 1, 209 } } }
Source.Reset()
Source.Load()
local function tank2h(class)
    return ids(run({ class = class, roles = { TANK = true }, slot = Rules.SLOT.MAINHAND, better = false, now = false }))[209]
end
check("two-hander: not for a warrior tank", tank2h("WARRIOR"), nil)
check("two-hander: for a bear", tank2h("DRUID") ~= nil, true)
-- Caster weapons: a staff against mace + orb, a mace beside a worn staff.
M.items[210] = item("Healing Mace", 3, 60, 55, "INVTYPE_WEAPON", 2, 4, { [HEAL] = 30 })
M.items[211] = item("Healing Orb", 3, 60, 55, "INVTYPE_HOLDABLE", 4, 0, { [HEAL] = 20 })
M.items[212] = item("Healing Staff", 4, 62, 55, "INVTYPE_2HWEAPON", 2, 10, { [HEAL] = 45 })
M.items[213] = item("Worn Staff", 3, 55, 50, "INVTYPE_2HWEAPON", 2, 10, { [HEAL] = 20 })
M.atlas.MoltenCore.items[#M.atlas.MoltenCore.items + 1] = { name = "Staff Boss", npcID = 10, [2] = { { 1, 212 }, { 2, 210 } } }
Source.Reset()
Source.Load()
local function weapons()
    return ids(run({ class = "PRIEST", roles = { HEAL = true }, slot = "MAINHAND", better = true, now = false }))
end
M.state.worn = { [16] = 210, [17] = 211 }
check("staff vs mace + orb: both hands summed", Filter.Against(Rules.SLOT.MAINHAND, nil, "HEAL", "PRIEST", M.items[212]).stats.HEAL, 50)
check("staff (45) vs mace + orb (50): no upgrade, an alternative", weapons()[212] and weapons()[212].verdict, "ALT")
-- The same without a slot (the dungeon window: every slot of an instance) and with the bags.
local function dungeonWeapons()
    return ids(run({ class = "PRIEST", roles = { HEAL = true }, better = true, now = false, bags = true,
        here = { name = "Molten Core", id = 409 } }))
end
check("dungeon list: staff vs mace + orb summed", dungeonWeapons()[212] and math.floor(dungeonWeapons()[212].delta + 0.5),
    math.floor(Rules.Points("HEAL", { HEAL = 45 }, "PRIEST") - Rules.Points("HEAL", { HEAL = 50 }, "PRIEST") + 0.5))
-- A one-hander beside a held off hand, the staff carried: one-handers are measured against one-handers.
M.state.worn, M.state.carried = { [17] = 211 }, { 213 }
check("dungeon list: a carried staff is no main hand for a one-hander", dungeonWeapons()[210] and dungeonWeapons()[210].verdict,
    "UPGRADE")
M.state.carried = nil
M.state.worn = { [16] = 210, [17] = 211 }
M.state.worn = { [16] = 213 }
check("staff over a worn staff: upgrade", weapons()[212] and weapons()[212].verdict, "UPGRADE")
check("mace beside a worn staff: only an alternative", weapons()[210] and weapons()[210].verdict, "ALT")
-- A weak staff worn: several upgrades to sort (the shadow staff's intellect weighs little now, wowsims).
M.state.worn = { [16] = 213 }
local w = run({ class = "PRIEST", roles = { HEAL = true }, slot = "MAINHAND", better = true, now = false, sort = "POINTS" })
local sorted = true
for i = 2, #w do if (w[i].delta or -1e9) > (w[i - 1].delta or -1e9) then sorted = false end end
check("points sort in a slot: by the difference shown", sorted and #w > 1, true)
M.state.worn = {}
check("dodge item: not for a druid's melee DPS", (Rules.ForRole("MELEE", Rules.Stats({ ITEM_MOD_AGILITY_SHORT = 10,
    ITEM_MOD_DODGE_RATING_SHORT = 12 }), "DRUID")), false)
check("defense item: not for a warrior's DPS", ids(run({ class = "WARRIOR", roles = { MELEE = true }, slot = Rules.SLOT.MAINHAND,
    better = false, now = false }))[209] ~= nil, false)
local eph = {}
check("on use: known trinket", Rules.AddUse(18820, eph), true)
check("on use: 175 for 15 of 90 sec at 75 %", eph.HEAL, 175 * 15 / 90 * 0.75)
local orb = { MP5 = 2 }
Rules.AddUse(20512, orb)
check("on use: mana spread as mp5", math.floor(orb.MP5 * 100 + 0.5) / 100, 2 + 4.25)
check("on use: unknown trinket", Rules.AddUse(1, {}), false)
AtlasLoot.Data.Recipe = { GetRecipeForSpell = function(spell)
    return ({ [1] = 14468, [2] = 253974, [3] = 999999 })[spell] end }
check("recipe: none, from the trainer", ns.Panel.RecipeText(4), "Recipe: from the trainer")
check("recipe: drop and vendor with zones", ns.Panel.RecipeText(1),
    "Recipe: drops from Ice Thistle Yeti (Area618) · vendor Qia (Area618)")
-- Own data: the shipped list may name these vendors once read.
local realSources = ns.RECIPE_SOURCES[253974]
ns.RECIPE_SOURCES[253974] = { { "QUEST", "I Need a Tailor", 0 }, { "VENDOR", "", 405 } }
check("recipe: quest and vendors of a zone", ns.Panel.RecipeText(2), 'Recipe: quest "I Need a Tailor" · vendors in Area405')
ns.RECIPE_SOURCES[253974] = realSources
check("recipe: item of unknown origin", ns.Panel.RecipeText(3), nil)
check("recipe: Forever's new one by the made item", ns.Panel.RecipeText(5, 254095), "Recipe: world drop")
ns.RECIPE_SOURCES[999998] = { { "VENDOR", "Hordling", 17, 2 }, { "VENDOR", "Ally", 44, 1 }, { "VENDOR", "Goblin", 405, 3 } }
AtlasLoot.Data.Recipe.GetRecipeForSpell = function(spell) return ({ [1] = 14468, [2] = 253974, [3] = 999999, [6] = 999998 })[spell] end
check("recipe: only the own faction's vendors", ns.Panel.RecipeText(6), "Recipe: vendor Ally (Area44) · vendor Goblin (Area405)")
ns.RECIPE_SOURCES[999998][4] = { "VENDOR", "Ally2", 1, 1 }
check("recipe: more than two vendors counted", ns.Panel.RecipeText(6), "Recipe: vendor Ally (Area44) · vendor Goblin (Area405) · +1 more vendors")
C_SpellBook = { IsSpellKnown = function(spell) return spell == 1 end }
check("recipe: learned, a green check", ns.Panel.RecipeText(1):find("You know this recipe", 1, true) ~= nil, true)
C_SpellBook = nil
AtlasLoot.Data.Recipe = nil
check("recipe: without AtlasLoot's table", ns.Panel.RecipeText(1), nil)
local tap = {}
Rules.AddUse(18371, tap)
check("Mindtap: not for damage casters (mana only, less intellect)", (Rules.ForRole("CASTER", tap, "PRIEST")), false)
check("Mindtap: for healers", (Rules.ForRole("HEAL", tap, "PRIEST")), true)
check("arcane mage: mp5 as simulated", Rules.Points("CASTER", { MP5 = 10 }, "MAGE"), 3.5)
check("elemental: mp5 as wowsims weighs it", Rules.Points("CASTER", { MP5 = 10 }, "SHAMAN"), 0.4)
-- Own weights (options, Advanced).
check("weights: default (disc, wowsims)", Rules.Points("HEAL", { SPI = 10 }, "PRIEST"), 1.2)
Rules.SetWeight("PRIEST", "DISC", "SPI", 0.5)
check("weights: own weight counts", Rules.Points("HEAL", { SPI = 10 }, "PRIEST"), 5)
check("weights: marked as own", Rules.HasCustom("PRIEST", "HEAL"), true)
check("weights: stored per spec", ns.DB().weights["PRIEST:DISC"].SPI, 0.5)
check("weights: defaults still known", Rules.SpecProfile("PRIEST", "DISC", true).weights.SPI, 0.12)
check("weights: other specs untouched", Rules.SpecProfile("PRIEST", "HOLY").weights.SPI, 0.28)
check("weights: other roles untouched", Rules.HasCustom("PRIEST", "CASTER"), false)
check("weights: rules unchanged (want, main)", Rules.Profile("PRIEST", "HEAL").main, "HEAL")
Rules.SetWeight("PRIEST", "DISC", "SPI", 0.12)
check("weights: the default again is not stored", ns.DB().weights, nil)
Rules.SetWeight("PRIEST", "DISC", "SPI", 2); Rules.SetWeight("DRUID", "RESTO", "INT", 1)
Rules.SetWeight("PRIEST", "DISC")
check("weights: spec back to defaults", Rules.HasCustom("PRIEST", "HEAL") or Rules.Points("HEAL", { SPI = 10 }, "PRIEST"), 1.2)
check("weights: other class kept", Rules.HasCustom("DRUID", "HEAL"), true)
Rules.ResetWeights()
check("weights: all back", Rules.HasCustom("DRUID", "HEAL"), false)
-- Weights saved per role before specs are no spec's: ignored.
ns.DB().weights = { ["PRIEST:HEAL"] = { SPI = 9 } }
check("weights: old role keys ignored", Rules.Points("HEAL", { SPI = 10 }, "PRIEST"), 1.2)
Rules.ResetWeights()
Rules.SetWeight("MAGE", "ARCANE", "HIT", 3)
Settings.Reset()
check("weights: reset of all settings clears them", Rules.Points("CASTER", { HIT = 1 }, "MAGE"), 1.46)
M.items[18820] = item("Talisman of Ephemeral Power", 4, 66, 0, "INVTYPE_TRINKET", 4, 0, {})
local tal = ns.Items.Get(18820)
check("only a Use effect: now with points", tal.onUse and ns.Rules.HasStats(tal.stats), true)
check("label: warrior DPS", Rules.RoleLabelKey("WARRIOR", "MELEE"), "ROLE_DPS")
check("label: priest DPS", Rules.RoleLabelKey("PRIEST", "CASTER"), "ROLE_DPS")
check("label: druid melee DPS", Rules.RoleLabelKey("DRUID", "MELEE"), "ROLE_MELEE_DPS")
check("label: shaman caster DPS", Rules.RoleLabelKey("SHAMAN", "CASTER"), "ROLE_CASTER_DPS")
check("label: tank", Rules.RoleLabelKey("DRUID", "TANK"), "ROLE_TANK")
for _, k in ipairs({ "ROLE_DPS", "ROLE_MELEE_DPS", "ROLE_CASTER_DPS", "STAT_FROSTDMG" }) do
    check("deDE " .. k, de[k] ~= nil, true)
end

-- School hit talents: Shadow Focus adds its 5% to shadow spells only.
IsPlayerSpell = function(id) return id == 15260 end
check("school hit talent: shadow", Rules.SchoolHitTalent(6), 5)
check("school hit talent: not frost", Rules.SchoolHitTalent(5), 0)
IsPlayerSpell = nil
check("school hit talent: none known", Rules.SchoolHitTalent(6), 0)

section("Spec weights and hit caps")
do
    local function near(a, b) return math.abs(a - b) < 0.0001 end
    local hitBonus, crHit = 5.8, 8
    GetCombatRating = function(cr) return cr == crHit and hitBonus * 10 or 0 end
    GetCombatRatingBonus = function(cr) return cr == crHit and hitBonus or 0 end
    IsPlayerSpell = function(id) return id == 15260 end
    local oldSpec, oldWorn, oldCarried = ns.CharDB().spec, M.state.worn, M.state.carried
    M.state.class, ns.CharDB().spec = "PRIEST", "SHADOW"
    local oldDrops, oldByItem = Source.Drops, Source.ByItem
    local shawl, crown, mantle = 279484, 280924, 280923
    M.items[shawl] = item("Shawl of the Seventh Vision", 4, 65, 60, "INVTYPE_HEAD", 4, 1,
        { ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT = 37, ITEM_MOD_HIT_RATING_SHORT = 10, ITEM_MOD_SPIRIT_SHORT = 15 })
    M.items[crown] = item("Crown of Conviction", 4, 70, 60, "INVTYPE_HEAD", 4, 1,
        { [DMG] = 28, ITEM_MOD_HIT_RATING_SHORT = 13, ITEM_MOD_INTELLECT_SHORT = 18 })
    M.items[mantle] = item("Mantle of Conviction", 4, 70, 60, "INVTYPE_SHOULDER", 4, 1, { [DMG] = 10 })
    local drops = { { item = crown, raid = true }, { item = shawl, raid = true } }
    Source.Drops = function() return drops end
    Source.ByItem = function(id) return { id == crown and drops[1] or drops[2] } end
    local function helmets()
        return run({ slot = "HEAD", sort = "POINTS", raids = true, better = false, roles = { CASTER = true } })
    end
    M.state.worn, M.state.carried = {}, nil
    local heads = helmets()
    check("shadow: both helmets listed", #heads, 2)
    check("shadow: Shawl ahead despite lower item level", heads[1].item.id, shawl)
    check("shadow: 37 shadow damage and 1% hit", near(heads[1].points, 49), true)
    check("shadow: Crown with intellect and 1.3% hit", near(heads[2].points, 48.28), true)
    check("shadow: 5.8% gear plus Shadow Focus without spell text", near(Rules.char.CASTER.missing, 6.2), true)
    check("shadow: 1% spell crit", near(Rules.Points("CASTER", { SCRIT = 14 }, "PRIEST"), 13.86), true)
    check("shadow: paired crit auras count once", near(Rules.Points("CASTER", { MCRIT = 14, SCRIT = 14 }, "PRIEST"), 13.86), true)
    M.state.worn = { [3] = mantle }
    heads = helmets()
    check("shadow: Crown wins with two pieces", heads[1].item.id, crown)
    check("shadow: paired set auras give exactly one percent", near(heads[1].points, 60.28), true)
    hitBonus = 11
    heads = helmets()
    check("shadow: only 1% left, Shawl wins even with set", heads[1].item.id, shawl)
    check("shadow: item and set use one cap", near(heads[2].points, 44.68), true)
    local tierCrown = ids(ns.Tiers.List(3))[crown]
    check("tiers: single item and bonus share the cap", near(tierCrown.delta, 44.68), true)
    hitBonus = 12
    heads = helmets()
    check("shadow: at cap only damage and intellect count", near(heads[2].points, 32.68), true)
    hitBonus = 13
    heads = helmets()
    check("shadow: no negative points above cap", near(heads[1].points, 37), true)
    hitBonus = 12
    M.state.worn[1] = crown
    heads = helmets()
    check("shadow: replacing the Crown frees item and set hit", near(heads[1].points, 60.28), true)

    -- A crafted candidate has no kit. The equipped Felcloth Gloves already have +5 spell power.
    M.items[14146] = item("Gloves of Spell Mastery", 4, 62, 57, "INVTYPE_HAND", 4, 1,
        { [DMG] = 9, ITEM_MOD_CRIT_RATING_SHORT = 28, ITEM_MOD_INTELLECT_SHORT = 10 },
        { tip = { "Classes: Priest, Mage, Warlock" } })
    M.items[18407] = item("Felcloth Gloves", 3, 62, 57, "INVTYPE_HAND", 4, 1,
        { [DMG] = 5, ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT = 33 })
    M.state.worn = { [10] = 18407 }
    drops = { { item = 14146, craft = true, instance = "Tailoring" } }
    Source.ByItem = function() return drops end
    local gloves = ids(run({ slot = "HANDS", better = true, alternatives = true, bestArmor = true,
        now = true, crafting = true, roles = { CASTER = true } }))[14146]
    check("shadow: Spell Mastery listed against Felcloth", gloves and gloves.verdict, "ALT")
    check("shadow: 9 spell damage, 10 intellect, 2% crit", gloves and near(gloves.points, 39.32), true)
    check("shadow: ahead even without its own kit", gloves and near(gloves.delta, 1.32), true)
    -- Both slots have a positive point delta but less raw damage than the worn piece.
    M.items[99031] = item("Worn shoulders", 3, 60, 55, "INVTYPE_SHOULDER", 4, 1, { [DMG] = 20 })
    M.items[99032] = item("Hit shoulders", 4, 65, 60, "INVTYPE_SHOULDER", 4, 1,
        { [DMG] = 18, ITEM_MOD_CRIT_RATING_SHORT = 12 })
    M.state.worn[3] = 99031
    drops[2] = { item = 99032, raid = true, instance = "Raid" }
    Source.ByItem = function(id) return { id == 99032 and drops[2] or drops[1] } end
    local function gains(better, alternatives)
        local opts = Filter.Options({ slot = "HANDS", better = better, alternatives = alternatives,
            crafting = true, raids = true, roles = { CASTER = true } })
        local rows, _, chart = Filter.Run(opts, "UPGRADES")
        check("hand filter keeps shoulders out of the list", ids(rows)[99032], nil)
        return chart
    end
    for _, chart in ipairs({gains(true, true), gains(false, false)}) do
        check("gloves show the point gain", chart.HANDS and near(chart.HANDS.score, 1.32), true)
        check("gloves remain an alternative", chart.HANDS and chart.HANDS.verdict, "ALT")
        check("shoulders also gain points", chart.SHOULDER and chart.SHOULDER.score > 0, true)
        check("shoulder alternative with gloves selected", chart.SHOULDER and chart.SHOULDER.verdict, "ALT")
    end
    check("upgrades only hides both alternatives", next(gains(true, false)), nil)
    M.items[99031], M.items[99032] = nil, nil
    Source.Drops, Source.ByItem = oldDrops, oldByItem
    M.state.worn, M.state.carried = oldWorn, oldCarried
    IsPlayerSpell = nil

    -- Every damage spec keeps its rotation's weights, even without a spell or weapon tooltip.
    for class, specs in pairs(Rules.SPECS) do
        for _, sp in ipairs(specs) do
            M.state.class, ns.CharDB().spec = class, sp.id
            local role, key = sp.role, class .. ":" .. sp.id
            crHit, hitBonus = role == "CASTER" and 8 or role == "RANGED" and 7 or 6, 0
            Rules.ReadChar()
            if role == "HEAL" or role == "TANK" then
                check(key .. " fixed", Rules.Dynamic(class, role), nil)
            else
                local w = Rules.SPEC_WEIGHTS[key]
                local room = Rules.HitRoom(role, class, {})
                check(key .. " raid cap", room, role == "CASTER" and 170 or 80)
                check(key .. " hit and crit", near(Rules.Points(role, { HIT = 10, CRIT = 14 }, class, room),
                    10 * w.HIT + 14 * w.CRIT), true)
                if role == "CASTER" then
                    check(key .. " spell ratings", near(Rules.Points(role, { SHIT = 10, SCRIT = 14 }, class, room),
                        10 * w.HIT + 14 * w.CRIT), true)
                end
            end
        end
    end

    M.state.class, ns.CharDB().spec, crHit, hitBonus = "MAGE", "ARCANE", 8, 11
    Rules.ReadChar()
    check("mage: room from worn and missing", Rules.HitRoom("CASTER", "MAGE", { { stats = { SHIT = 30 } } }), 90)
    check("another class has no cap", Rules.HitRoom("CASTER", "WARLOCK", {}), nil)
    Rules.SetWeight("MAGE", "ARCANE", "HIT", 2)
    Rules.SetWeight("MAGE", "ARCANE", "SHIT", 1)
    check("own weights share the cap", Rules.Points("CASTER", { HIT = 10, SHIT = 10 }, "MAGE", 10), 15)
    Rules.SetWeight("MAGE", "ARCANE", "SPELLDMG", 0)
    check("own weight of zero leaves hit capped", Rules.Points("CASTER", { HIT = 20 }, "MAGE", 10), 20)
    Rules.ResetWeights()
    hitBonus = 17
    Rules.ReadChar()
    check("mage: no extra hit at cap", Rules.Points("CASTER", { HIT = 20 }, "MAGE", Rules.HitRoom("CASTER", "MAGE", {})), 0)
    check("mage: worn hit still counts at cap", near(Rules.Points("CASTER", { HIT = 20 }, "MAGE"), 29.2), true)
    local kept = Rules.char
    issecretvalue = function(v) return v == 170 end
    Rules.ReadChar()
    check("secret rating keeps the last snapshot", Rules.char, kept)
    issecretvalue = nil
    ns.Settings.Set("dynamic", false)
    Rules.ReadChar()
    check("dynamic off: no cap", Rules.HitRoom("CASTER", "MAGE", {}), nil)
    ns.Settings.Set("dynamic", nil)

    M.state.class, ns.CharDB().spec, crHit, hitBonus = "ROGUE", "COMBAT", 6, 8
    local function extraHit(amount)
        Rules.ReadChar()
        local room = Rules.HitRoom("MELEE", M.state.class, {})
        return (Rules.Points("MELEE", { HIT = amount }, M.state.class, room))
    end
    OffhandHasWeapon = function() return true end
    check("dual wield: hit past 8%", near(extraHit(20), 20 * 1.53), true)
    Rules.SetWeight("ROGUE", "COMBAT", "HIT", 0)
    check("dual wield: disabled hit stays off", extraHit(20), 0)
    Rules.ResetWeights()
    hitBonus = 26
    check("dual wield: hit stops at 27%", near(extraHit(20), 10 * 1.53), true)
    M.state.class, ns.CharDB().spec, hitBonus = "SHAMAN", "ENH", 19
    check("enhancement: split at 20%", near(extraHit(20), 10 * 1.12 + 10 * 0.865), true)
    OffhandHasWeapon = function() return false end
    check("one weapon: excess hit is lost", extraHit(20), 0)
    OffhandHasWeapon, GetCombatRating, GetCombatRatingBonus = nil, nil, nil
    ns.CharDB().spec, M.state.class = oldSpec, "PRIEST"
    Rules.ReadChar()
end

-- An item without stats is read again at most every Items.RETRY seconds (each read made the
-- client answer and each answer rebuilt the list: a loop in game).
do
    local it = { id = 1, loaded = true }
    check("retry: the first time", ns.Items.Retry(it), true)
    it.loaded = true
    check("retry: not again at once", ns.Items.Retry(it), false)
    check("retry: stays loaded meanwhile", it.loaded, true)
end

-- Only the dungeon or raid the player is in.
do
    local Source = ns.Source
    check("here: nothing outside", Source.Here(), nil)
    M.state.instance = { name = "The Deadmines", kind = "party", id = 36 }
    local here = run({ here = Source.Here() })
    local only = true
    for _, e in ipairs(here) do
        for _, d in ipairs(e.drops) do if d.instance ~= "The Deadmines" then only = false end end
    end
    check("here: only its bosses' loot", only and #here > 0, true)
    check("here: other raids left out", ids(here)[103], nil)
    check("here: the setting fills the option", Filter.Options({}).here == nil, true)
    ns.Settings.Set("filterHere", true)
    check("here: on inside", Filter.Options({}).here.name, "The Deadmines")
    M.state.instance = nil
    check("here: ignored outside", Filter.Options({}).here, nil)
    ns.Settings.Set("filterHere", false)
    check("here: a wing counts for its instance", Source.IsHere({ boss = true, instance = "Dire Maul East" },
        { name = "Dire Maul", id = 429 }), true)
    -- Picked instances (right-click on Dungeons / Raids): only those of that kind; none picked: all.
    local function has(list, name) for _, n in ipairs(list) do if n == name then return true end end return false end
    check("instances: dungeons", has(Source.Instances(false), "The Deadmines") and not has(Source.Instances(false), "Area2717"), true)
    check("instances: raids", has(Source.Instances(true), "Area2717"), true)   -- the mock's raid has no name of its own
    local function picks(over)
        local o = { better = false, now = false }
        for k, v in pairs(over) do o[k] = v end
        local set = ids(run(o))
        return (set[102] and "D" or "") .. (set[104] and "R" or "")   -- 102 only in the Deadmines, 104 only in the raid
    end
    check("picks: none, all", picks({}), "DR")
    check("picks: another dungeon hides this one, raids stay", picks({ pickDungeons = { ["Nowhere"] = true } }), "R")
    check("picks: this dungeon", picks({ pickDungeons = { ["The Deadmines"] = true } }), "DR")
    check("picks: another raid", picks({ pickRaids = { ["Nowhere"] = true } }), "D")
    check("picks: an empty set is all", picks({ pickRaids = {} }), "DR")
    check("here: not a longer name", Source.IsHere({ boss = true, instance = "Dire Maulers" },
        { name = "Dire Maul", id = 429 }), false)
    -- In a known wing: only its bosses' loot; a boss the journal does not know stays.
    local east = { name = "Dire Maul", id = 429, wing = "Dire Maul: East" }
    check("wing: its own boss", Source.IsHere({ boss = "Alzzin", instance = "Dire Maul East", npcID = 11492 }, east), true)
    check("wing: not the other wing's boss",
        Source.IsHere({ boss = "Tortheldrin", instance = "Dire Maul West", npcID = 11486 }, east), false)
    check("wing: a boss the journal does not know stays",
        Source.IsHere({ boss = "Trash", instance = "Dire Maul West", npcID = 77 }, east), true)
    check("wing unknown: every wing", Source.IsHere({ boss = "Tortheldrin", instance = "Dire Maul West", npcID = 11486 },
        { name = "Dire Maul", id = 429 }), true)
    local FDJ = ForeverDungeonJournal_NS
    M.state.instance = { name = "Dire Maul", kind = "party", id = 429 }
    check("no run, no detection: no wing", Source.Here().wing, nil)
    FDJ.CurrentDungeon = function() return "Dire Maul: West" end
    check("the journal's detection", Source.Here().wing, "Dire Maul: West")
    FDJ.RunLog = { Current = function() return { map = 429, dungeon = "Dire Maul: East" } end }
    check("the run log's wing first (learnt from kills)", Source.Here().wing, "Dire Maul: East")
    FDJ.RunLog = { Current = function() return { map = 36, dungeon = "Dire Maul: East" } end }
    check("another instance's run: not used", Source.Here().wing, "Dire Maul: West")
    FDJ.CurrentDungeon = function() return "Lower Blackrock Spire" end
    M.state.instance = { name = "Blackrock Spire", kind = "party", id = 229 }
    check("Spire: the shared entrance proves no wing", Source.Here().wing, nil)
    FDJ.CurrentDungeon = function() error("changed") end
    M.state.instance = { name = "Dire Maul", kind = "party", id = 429 }
    check("a changed journal: no wing, no error", Source.Here().wing, nil)
    M.state.instance = { name = "The Deadmines", kind = "party", id = 36 }
    FDJ.CurrentDungeon = function() return "The Deadmines" end
    check("no wings there: none asked", Source.Here().wing, nil)
    FDJ.CurrentDungeon, FDJ.RunLog, M.state.instance = nil, nil, nil
    check("title: instance and wing", Source.PlaceName(east), "Dire Maul – " .. ns.L.WINGS["Dire Maul: East"])
    check("title: no wing known", Source.PlaceName({ name = "Dire Maul", id = 429 }), "Dire Maul")
    check("every wing has a label", (function()
        for key in pairs(FDJ.DB) do if key:find(": ") and not ns.L.WINGS[key] then return key end end
        return true end)(), true)
end

-- The shopping list: per character, counted from the bags, origin from the loot tables.
do
    local Shop = ns.Shopping
    for _, e in ipairs(Shop.Entries()) do Shop.Remove(e.itemID) end
    Shop.Add(102)
    Shop.Add(102, 3)
    check("shopping: one entry per item", #Shop.Entries(), 1)
    check("shopping: adding again sets the amount", Shop.Entries()[1].goal, 3)
    Shop.SetGoal(102, 0)
    check("shopping: at least one", Shop.Entries()[1].goal, 1)
    Shop.SetGoal(102, 3)
    check("shopping: origin is the dungeon", Shop.Origin(102), "The Deadmines")
    check("shopping: world drop", Shop.Origin(160), ns.L.WORLD_DROP)
    check("shopping: crafted", Shop.Origin(150), ns.L.FILTER_CRAFTING)
    M.state.bags = { [102] = 2 }
    local line = Shop.Line(Shop.Entries()[1])
    check("shopping: counted from the bags", line.have .. "/" .. line.goal .. " " .. tostring(line.done), "2/3 false")
    M.state.bags = { [102] = 3 }
    check("shopping: enough ticks it", Shop.Line(Shop.Entries()[1]).done, true)
    M.state.bags = nil
    check("shopping: outside nothing drops here", Shop.DropsHere(102), false)
    M.state.instance = { name = "The Deadmines", kind = "party", id = 36 }
    check("shopping: drops in this dungeon (by name)", Shop.DropsHere(102), true)
    check("shopping: not from another raid", Shop.DropsHere(103), false)
    M.state.instance = { name = "Geschmolzener Kern", kind = "raid", id = 409 }
    check("shopping: drops in this raid (by id, any language)", Shop.DropsHere(103), true)
    M.state.instance = nil
    check("shopping: search needs three letters", #Shop.Search("ri"), 0)
    local names = {}
    for _, r in ipairs(Shop.Search("RING")) do names[#names + 1] = r.name end
    check("shopping: search ignores case", table.concat(names, ","):find("Spell Ring", 1, true) ~= nil, true)
    -- The client forgets a name again: the kept one still finds it.
    local nameByID = C_Item.GetItemNameByID
    C_Item.GetItemNameByID = function(id) if id ~= 102 then return nameByID(id) end end
    check("shopping: kept name survives the client forgetting", #Shop.Search("spell ring"), 1)
    local calls = 0
    C_Item.GetItemNameByID = function(id) calls = calls + 1 return nameByID(id) end
    Shop.Search("ring")
    check("shopping: searching never asks the client", calls, 0)
    C_Item.GetItemNameByID = nameByID
    -- Recipes and patterns are not searched.
    local ring = ns.Items.Get(102)
    local class = ring.classID
    ring.classID = 9
    check("shopping: no patterns", #Shop.Search("spell ring"), 0)
    ring.classID = class
    -- A boss's tooltip names what it drops from the list.
    check("boss: npc id from the GUID", Shop.NpcID("Creature-0-1-36-2-1-000ABC"), 1)
    check("boss: players are no boss", Shop.NpcID("Player-1-0ABC"), nil)
    check("boss: obfuscated realm and server", Shop.NpcID("Creature-0-A3F1-36-9C0E-1-000ABC"), 1)
    issecretvalue = function() return true end
    check("boss: a secret GUID is skipped", Shop.NpcID("Creature-0-1-36-2-1-000ABC"), nil)
    issecretvalue = nil
    check("boss: its item, still missing", #Shop.ForBoss(1), 1)
    check("boss: another boss has none", #Shop.ForBoss(2), 0)
    GameTooltip._lines = nil
    ns.ShoppingUI.BossTooltip(GameTooltip, { guid = "Creature-0-1-36-2-1-000ABC" })
    check("boss: tooltip shows 0/3", (GameTooltip._lines or {})[2] and GameTooltip._lines[2]:match("|(%d+/%d+)$"), "0/3")
    M.state.bags = { [102] = 3 }
    check("boss: enough in the bags, not shown", #Shop.ForBoss(1), 0)
    M.state.bags = nil
    -- Sorting: custom (moved by hand), by origin, by slot.
    Shop.Add(103)
    Shop.Add(101)
    local function order()
        local ids = {}
        for _, e in ipairs(Shop.Sorted()) do ids[#ids + 1] = e.itemID end
        return table.concat(ids, ",")
    end
    check("sort: custom keeps the order added", order(), "102,103,101")
    Shop.Move(101, 1)
    check("sort: moved by hand", order(), "101,102,103")
    Shop.SetSort("origin")
    check("sort: by origin (\"Area2717\" before \"The Deadmines\")", order():sub(1, 3), "103")
    Shop.SetSort("slot")
    local first = ns.Rules.SLOTS[1].locs[1]
    check("sort: by slot follows the slot bar", (function()
        local last = 0
        for _, e in ipairs(Shop.Sorted()) do
            local loc = ns.Items.Instant(e.itemID).equipLoc
            local at = #ns.Rules.SLOTS + 1
            for i, slot in ipairs(ns.Rules.SLOTS) do for _, l in ipairs(slot.locs) do if l == loc then at = math.min(at, i) end end end
            if at < last then return false end
            last = at
        end
        return first ~= nil
    end)(), true)
    Shop.SetSort("custom")
    check("sort: custom order kept meanwhile", order(), "101,102,103")
    Shop.Remove(101)
    Shop.Remove(103)
    Shop.Remove(102)
    check("shopping: removed", #Shop.Entries(), 0)
end

-- The shopping list on screen: the tab, the add dialog, the sticky note.
do
    local Shop, SUI = ns.Shopping, ns.ShoppingUI
    ns.Window.Open()
    local win = ns.Window.Frame()
    ns.Window.ShowTab("shop")
    check("tab: loot hidden", win.body:IsShown(), false)
    check("tab: shopping shown", win.shop:IsShown(), true)
    Shop.Add(102, 2)
    local row = win.shop.rows[1]
    check("tab: a row per item", row and row:IsShown(), true)
    check("tab: name with origin", row.name:GetText():find("Spell Ring", 1, true) ~= nil and row.name:GetText():find("(The Deadmines)", 1, true) ~= nil, true)
    check("tab: count", row.count:GetText(), "0/2")
    check("tab label counts", win.tabs.shop.text:GetText(), ns.L.TAB_SHOP_COUNT:format(0, 1))
    SUI.OpenAdd()
    -- The names arrive a few at a time; each answer is kept.
    for _ = 1, 50 do
        local asked = M.requested
        M.requested = {}
        for _, id in ipairs(asked) do M.Fire("GET_ITEM_INFO_RECEIVED", id, true) end
        if #M.timers == 0 then break end
        M.RunTimers()
    end
    local dlg = _G.ForeverLootFinderShoppingAdd
    dlg.search:SetText("ring")
    dlg.search:GetScript("OnTextChanged")(dlg.search, true)
    check("dialog: suggestions from 3 letters", dlg.buttons[1]:IsShown(), true)
    dlg.search:GetScript("OnEnterPressed")(dlg.search)
    check("dialog: Enter takes the first", #Shop.Entries(), 2)
    check("dialog: found items once", Shop.Entries()[2].goal, 1)
    SUI.OpenAdd()
    dlg.search:SetText("ring")
    dlg.search:GetScript("OnTextChanged")(dlg.search, true)
    check("dialog: listed ones marked", dlg.buttons[1].text:GetText():find(ns.L.SHOP_LISTED, 1, true) ~= nil, true)
    dlg.search:GetScript("OnEnterPressed")(dlg.search)
    check("dialog: never twice", #Shop.Entries(), 2)
    check("dialog: closed", dlg:IsShown(), false)
    SUI.ShowNote(true)
    local note = _G.ForeverLootFinderShoppingNote
    check("note: shown", note:IsShown(), true)
    check("note: saved per character", Shop.Note().shown, true)
    M.state.instance = { name = "The Deadmines", kind = "party", id = 36 }
    SUI.Refresh()
    check("note: framed where it drops", note.rows[1].edges[1]._vertex[4] > 0, true)
    M.state.instance = nil
    SUI.Refresh()
    check("note: no frame outside", note.rows[1].edges[1]._vertex[4], 0)
    local openH = note:GetHeight()
    note.fold:GetScript("OnClick")(note.fold)
    check("note: minimised to its title", note.list:IsShown() == false and note:GetHeight() < openH, true)
    note.fold:GetScript("OnClick")(note.fold)
    check("note: expanded at its height", note.list:IsShown() and note:GetHeight() == openH, true)
    SUI.ShowNote(false)
    check("note: hidden", note:IsShown(), false)
    for _, e in ipairs(Shop.Entries()) do Shop.Remove(e.itemID) end
    ns.Window.ShowTab("loot")
    check("tab: loot again", win.body:IsShown(), true)
end

-- The dungeon window (DungeonUI.lua) --------------------------------------------
section("Dungeon window")
do
    local DUI, LL = ns.DungeonUI, ns.L
    local DM = { name = "The Deadmines", kind = "party", id = 36 }
    local MC = { name = "Molten Core", kind = "raid", id = 409 }
    local function click(b, button) b:GetScript("OnClick")(b, button or "LeftButton") end
    local function settle()
        for _ = 1, 200 do
            if #M.timers == 0 then break end
            M.RunTimers()
        end
    end
    local function enter(instance)
        M.state.instance = instance
        M.Fire("PLAYER_ENTERING_WORLD")
        settle()
    end
    M.state.worn, M.state.carried, M.state.class = {}, nil, "PRIEST"
    Settings.SetSpec("DISC")
    enter(nil)
    check("outside: not opened", DUI.IsShown(), false)
    enter(DM)
    local win = DUI.Frame()
    check("entering: opens by itself", DUI.IsShown(), true)
    check("title names the instance", win.title:GetText(), LL.DUNGEON_TITLE:format("The Deadmines"))
    local row = win.list.rows[1]
    check("a row per upgrade", row and row:IsShown(), true)
    check("row: the item's icon", row.icon._texture ~= nil, true)
    check("row: slot and boss", row.where:GetText():find(LL["SLOT_" .. row.entry.slot.key] .. " · Cookie", 1, true) ~= nil, true)
    check("row: points over the owned", row.delta:GetText(), ("%+d"):format(math.floor(row.entry.delta + 0.5)))
    check("upgrades only: no caption", win.list.caption:IsShown(), false)
    check("count in the footer", win.count:GetText():find("%d") ~= nil, true)
    check("as high as its list: nothing to scroll", win.list.thumb:IsShown(), false)
    ns.DB().dungeonWindow.h = 140   -- sized smaller than the list
    DUI.Refresh()
    check("smaller than its list: scrolls", win.list.thumb:IsShown(), true)
    ns.DB().dungeonWindow.h = nil
    check("hover: the tooltip builds", pcall(row:GetScript("OnEnter"), row), true)
    local modified = IsModifiedClick
    IsModifiedClick = function() return true end
    M.linked = nil
    click(row)
    IsModifiedClick = modified
    check("shift-click links the item", M.linked, row.entry.item.link)
    click(row)
    check("click: the finder on its slot", ns.Window.IsShown() and ns.Window.State().slot, row.entry.slot.key)
    ns.Window.State().slot = nil
    Settings.Set("filterBetter", false)

    -- The spec, in the window.
    click(win.specs[2])
    check("spec chip sets the spec", Rules.SpecOf("PRIEST").id, Rules.SPECS.PRIEST[2].id)
    M.state.class = "WARRIOR"
    DUI.Restyle()
    for i, spec in ipairs(Rules.SPECS.WARRIOR) do
        if spec.role == "TANK" then click(win.specs[i]) end
    end
    check("tank spec: best armour on, as in the finder", Settings.Get("filterBestArmor"), true)
    Settings.Set("filterBestArmor", false)
    M.state.class = "PRIEST"
    Settings.SetSpec("DISC")
    DUI.Restyle()

    -- The alternatives under their caption (Molten Core drops trinkets with an effect only: unclear).
    M.state.worn = { [5] = 104, [13] = 106, [14] = 114 }
    enter(MC)
    check("another instance: its title", win.title:GetText(), LL.DUNGEON_TITLE:format("Molten Core"))
    check("alternatives off: none listed", win.list.caption:IsShown(), false)
    click(win.alt)
    local hasAlt = false
    for _, e in ipairs(ns.DungeonUpgrades.List(true)) do hasAlt = hasAlt or e.verdict == "ALT" end
    check("the switch is the setting", Settings.Get("dungeonAlternatives") and hasAlt, true)
    win.list:GetScript("OnMouseWheel")(win.list, -100)   -- they come last: to the list's end
    check("alternatives under their caption", win.list.caption:IsShown(), true)
    check("caption line: no scroll under Classic", win.list.caption.ruleEnd:IsShown(), false)
    ns.Themes.Switch("CLASSIC2")
    check("caption line: Classic 2.0's scroll at its end", win.list.caption.ruleEnd:IsShown()
        and file(win.list.caption.ruleEnd) .. " " .. win.list.caption.ruleEnd:GetWidth(), "Classic2HeadingEnd 33")
    check("classic 2.0: the dungeon window's big corners", win.bigCorners[1]:IsShown(), true)
    check("classic 2.0: no filigree on the dungeon window", win.watermark:IsShown(), false)
    DUI.Fold()
    check("classic 2.0: folded, no big corners", win.bigCorners[1]:IsShown(), false)
    DUI.Fold()
    check("classic 2.0: open, big corners again", win.bigCorners[1]:IsShown(), true)
    ns.Themes.Switch("CLASSIC")
    check("caption line: the scroll gone again", win.list.caption.ruleEnd:IsShown(), false)
    local last
    for _, r in ipairs(win.list.rows) do if r:IsShown() then last = r end end
    check("scrolled to the end: the last row is an alternative", last.entry.verdict, "ALT")
    click(win.alt)
    M.state.worn = {}

    -- Closed by hand: away until another instance.
    click(win.close)
    check("closed by hand", DUI.IsShown(), false)
    enter(nil)
    enter(MC)
    check("the same instance again: stays closed", DUI.IsShown(), false)
    enter(DM)
    check("another instance: opens again", DUI.IsShown(), true)
    enter(nil)
    check("leaving: hidden", DUI.IsShown(), false)
    Settings.Set("dungeonUpgrades", false)
    enter(DM)
    check("setting off: does not open", DUI.IsShown(), false)
    SlashCmdList.FOREVERLOOTFINDER("dungeon")
    check("/flf dungeon opens it", DUI.IsShown(), true)
    SlashCmdList.FOREVERLOOTFINDER("dungeon")
    check("/flf dungeon closes it", DUI.IsShown(), false)
    Settings.Set("dungeonUpgrades", true)

    -- Nothing to list, and outside.
    enter(nil)
    enter({ name = "Nowhere Keep", kind = "party", id = 999 })
    local text = win.list.message:GetText()
    check("nothing drops: says so for the spec", text:find(LL.DUNGEON_EMPTY:format(LL.SPEC_PRIEST_DISC), 1, true) ~= nil, true)
    check("nothing drops: points at the alternatives", text:find(LL.DUNGEON_EMPTY_HINT, 1, true) ~= nil, true)
    check("nothing drops: no rows", win.list.rows[1]:IsShown(), false)
    enter(nil)
    DUI.Show()
    check("outside, opened by hand: says so", win.list.message:GetText(), LL.DUNGEON_OUTSIDE)
    DUI.Close()

    -- The loot tables: not in combat, then by themselves (the finder would read them at once).
    ns.Window.Frame():Hide()
    Source.Reset()
    M.timers = {}
    M.state.combat = true
    enter(DM)
    check("in combat: says the tables wait", win.list.message:GetText(), LL.SOURCE_COMBAT)
    check("in combat: nothing loaded", Source.Ready(), false)
    M.state.combat = false
    M.Fire("PLAYER_REGEN_ENABLED")
    check("after combat: loading", win.list.message:GetText(), LL.LOADING_TABLES)
    settle()
    check("loaded: the rows", Source.Ready() and win.list.rows[1]:IsShown(), true)

    -- Minimised: the title bar alone, with the count; kept for the next dungeon.
    local openH = win:GetHeight()
    click(win.fold)
    check("minimised: the title bar alone", win:GetHeight() < openH and not win.list:IsShown()
        and not win.alt:IsShown() and not win.specs[1]:IsShown(), true)
    check("minimised: the title counts the upgrades", win.title:GetText():find("%(%d+%)$") ~= nil, true)
    enter(nil)
    enter(DM)
    check("minimised: stays so in the next dungeon", DUI.IsShown() and not win.list:IsShown(), true)
    click(win.fold)
    check("expanded: the list again", win.list:IsShown() and win.specs[1]:IsShown() and win:GetHeight() == openH, true)
    enter(nil)
    ns.DB().dungeonWindow = nil
end

section("Tier sets")
local function testTierSets()
    local T, W = ns.Tiers, ns.Window
    local oldSpec, oldClass, oldWorn, oldCarried = ns.CharDB().spec, M.state.class, M.state.worn, M.state.carried
    local seen, count, specs = {}, 0, 0
    for class, choices in pairs(Rules.SPECS) do
        for _, spec in ipairs(choices) do
            specs = specs + 1
            local sets = T.Sets(class, spec.role)
            local ok = #sets[1] == 8 and #sets[2] == 8 and #sets[3] == 6
            for _, set in ipairs(sets) do
                for _, id in ipairs(set) do
                    ok = ok and Source.SetOf(id) == set.id
                    if not seen[id] then count, seen[id] = count + 1, true end
                end
            end
            check("sets: all slots mapped for " .. class .. "/" .. spec.id, ok, true)
        end
    end
    check("all specs covered", specs, 31)
    check("all distinct tier pieces", count, 324)
    check("T0.5: healer and caster share bonuses", Source.SetOf(226947), Source.SetOf(226957))
    check("T1: healer and caster have separate bonuses", Source.SetOf(280918) ~= Source.SetOf(280924), true)
    M.state.class, ns.CharDB().spec, M.state.worn, M.state.carried = "PRIEST", "SHADOW", {}, { 280924 }
    local locations = { "HEAD", "SHOULDER", "ROBE", "WRIST", "HAND", "WAIST", "LEGS", "FEET" }
    local saved = {}
    local sets = T.Sets("PRIEST", "CASTER")
    for tier, set in ipairs(sets) do
        for i, id in ipairs(set) do
            saved[id] = M.items[id] or false
            local pos = tier == 3 and ({ 1, 2, 3, 5, 7, 8 })[i] or i
            M.items[id] = item(set.name .. " " .. i, 4, 60 + tier, 60, "INVTYPE_" .. locations[pos], 4, 1,
                { [DMG] = tier * 10 + i })
        end
    end
    ns.Items.Reset()
    local list, missing, totals = T.List()
    check("sets: all slots independent of source filters", #list, 22)
    check("sets: loaded", missing, 0)
    check("sets: carried items do not replace equipped items", ids(list)[280924].delta, 31)
    check("sets: T0 full set includes three-piece bonus once", totals[1].delta, 116 + 18 + 0.08)
    check("sets: T0.5 includes six-piece bonus once", totals[2].delta, 196 + 23 + 0.08)
    check("sets: T1 adds its two-piece hit once", math.floor(totals[3].delta + 0.5), 201 + 12)
    check("sets: T1 hands", ids(list)[280920].slot.key, "HANDS")
    GetCombatRatingBonus = function(cr) return cr == 8 and 17 or 0 end
    local _, _, capped = T.List()
    check("sets: T1 bonus at the cap", capped[3].delta, 201)
    GetCombatRatingBonus = nil
    M.state.worn = { [1] = 280924, [3] = 280923, [5] = 16690, [9] = 16697, [6] = 16696 }
    list, missing, totals = T.List()
    check("sets: keep equipped rows", ids(list)[280924].delta, 0)
    check("sets: equipped count", totals[3].equipped, 2)
    check("sets: T1 replacement loses T0 bonus, keeps wrists and waist", totals[3].delta, 33 + 34 + 35 + 36 - 13 - 18)
    check("sets: ranking compares gains, not raw stats", list[1].item.id, 280921)
    check("sets: T0.5 head loses the old hit bonus", math.floor(ids(list)[226957].delta + 0.5), 21 - 31 - 12)
    check("sets: chest gain below upgrade margin", ids(list)[280919].verdict, "ALT")
    check("sets: only T1 upgrades", #T.List(3, true), 3)
    check("sets: only T0.5", #T.List(2), 8)
    M.items[226957].uncached = true
    ns.Items.Reset()
    list, missing, totals = T.List()
    check("sets: missing item counted", missing, 1)
    check("sets: no partial set total", totals[2].delta, nil)
    check("sets: no fake zero on missing item", list[#list].delta, nil)
    M.items[226957].uncached = nil
    ns.Items.Reset()

    local function click(b) b:GetScript("OnClick")(b, "LeftButton") end
    W.OpenSlot("HEAD", 1)
    local win = W.Frame()
    local sort = Settings.Get("sort")
    click(win.tabs.tiers)
    check("tier tab: ignores previous slot", #W.Entries(), 22)
    check("tier tab: shows changes without a worn row", not win.worn:IsShown() and win.heads.points.text:GetText(), ns.L.COL_DELTA)
    W.OpenEntry(1)
    check("tier tab: unknown source leaves the map closed", ns.Panel.Frame().map:IsShown(), false)
    check("unknown source still shows item details", ns.Panel.IsShown(), true)
    -- Raid and crafted gear have distinct stats but count for the same slot.
    local _, _, beforeCraft = T.List(3)
    local raidID, craftID = 280921, 273923
    local original = Source.ByItem
    local boss = { item = raidID, boss = "Tracker Stillwind", instance = "Mount Hyjal", raid = true }
    local craft = { item = craftID, craft = true, instance = "Tailoring", prof = "Tailoring", skill = 300, spellID = 1292960,
        reagents = { 274030, 14342, 14048, 14341 }, counts = { 3, 2, 16, 8 } }
    M.items[craftID] = item("Treads of Conviction", 4, 60, 60, "INVTYPE_FEET", 4, 1, { [DMG] = 13 })
    Source.ByItem = function(id)
        if id == raidID then return { boss } end
        if id == craftID then return { craft } end
        return original(id)
    end
    W.Update()
    local boots = W.Entries()[1]
    check("tiers: separate row for the craft", #W.Entries(), 23)
    check("tiers: raid first", boots.item.id, raidID)
    check("tiers: raid has only its boss", #boots.drops == 1 and boots.drops[1].boss, boss.boss)
    check("tiers: separate craft points", ids(W.Entries())[craftID].delta, 13)
    check("tiers: raid has no suffix", win.list.rows[1].name:GetText(), boots.item.name)
    local choices, _, totalsAfter, available = T.List(3, true)
    check("tiers: both can be upgrades", ids(choices)[raidID] and ids(choices)[craftID] ~= nil, true)
    check("tiers: show all counts variants", available, 7)
    check("tiers: full set still six slots", totalsAfter[3].size, 6)
    check("tiers: full set score unchanged", totalsAfter[3].delta, beforeCraft[3].delta)
    check("tiers: boss and raid in the row", win.list.rows[1].where:GetText():find("Tracker Stillwind · Mount Hyjal", 1, true) ~= nil, true)
    W.OpenEntry(1)
    local panel = ns.Panel.Frame()
    check("tiers: boss in panel", panel.who:GetText(), boss.boss)
    check("tiers: raid has no materials", panel.mats:IsShown(), false)
    local function openCraft()
        for i, e in ipairs(W.Entries()) do if e.item.id == craftID then W.OpenEntry(i) end end
        for _, row in ipairs(win.list.rows) do
            if row.entry and row.entry.item.id == craftID then return row end
        end
        error("crafted boots not visible")
    end
    local row = openCraft()
    do
        local right, left = win.GetRight, win.GetLeft
        win.GetRight = function() return UIParent:GetWidth() - 5 end
        win.GetLeft = function() return 5 end
        for _, layout in ipairs({ "SHADOW", "ATLAS", "PRISM" }) do
            click(win.layoutMenu.items[layout])
            check("tier tab kept", W.State().tab, "tiers")
            check("same recipe selected", W.State().open, craftID)
            check("craft in inspector", win.side.entry.item.id, craftID)
            check("materials survive layout", panel.mats.drop.item, craftID)
            check("Prism uses its right sidebar", panel.dockBack:IsShown(), layout == "PRISM")
            if layout == "PRISM" then
                check("source covers preview", select(2, panel:GetPoint("TOP")), win.side)
            else
                check("detail on right", select(2, panel:GetPoint("TOPRIGHT")), win)
            end
            W.OpenEntry(1)
            check("raid still opens boss", panel.who:GetText(), boss.boss)
            check("raid still hides materials", panel.mats:IsShown(), false)
            openCraft()
        end
        win.GetRight, win.GetLeft = right, left
        click(win.layoutMenu.items.COMPACT)
        check("wide display restores external panel", panel.dockBack:IsShown(), false)
        row = openCraft()
    end

    check("tiers: materials visible", panel.mats:IsShown(), true)
    check("tiers: crafted suffix", row.name:GetText(), "Treads of Conviction (crafted)")
    check("tiers: original name intact", row.entry.item.name, "Treads of Conviction")
    check("tiers: correct spell", panel.spellID, craft.spellID)
    check("tiers: three essence", panel.mats.rows[1].name:GetText():find("3× ", 1, true), 1)
    check("tiers: runecloth bolts", panel.mats.rows[3].hit.id, 14048)
    do
        local oldMenu, options = MenuUtil, {}
        MenuUtil = { CreateContextMenu = function(owner, draw)
            draw(owner, { CreateButton = function(_, text, action)
                options[#options + 1] = { text, action }
            end })
        end }
        local drops, raidName = Source.Drops, boots.item.name
        Source.Drops = function() return { craft, boss } end
        boots.item.name = "Treads of Conviction"
        local found = ns.Shopping.Search("Treads of Conviction")
        check("shopping search merges versions", #found, 1)
        check("shopping search keeps both targets", found[1].id == raidID and found[1].craftID, craftID)
        Source.Drops, boots.item.name = drops, raidName
        check("craft heading follows art", select(2, panel.who:GetPoint("TOPLEFT")), panel.art)
        check("craft recipe is above art", select(2, panel.recipe:GetPoint("TOPLEFT")), panel.location)
        check("craft controls item link", row.entry.item.id, craftID)
        check("craft controls points", row.points:GetText(), "+13.0")
        check("craft controls level", row.ilvl:GetText(), "60")
        check("craft controls panel", panel.title:GetText(), craft.instance)
        check("craft shows unlock", panel.recipe:GetText():find("Guardians of Hyjal", 1, true) ~= nil, true)
        W.Update()
        check("selected source survives redraw", row.entry.item.id, craftID)
        row:GetScript("OnClick")(row, "RightButton")
        check("context menu acts only on this row", #options, 1)
        options[1][2]()
        check("shopping targets the craft only", ns.Shopping.Has(craftID) and not ns.Shopping.Has(raidID), true)
        check("context menu updates the button", panel.shop:IsEnabled(), false)
        ns.Shopping.Remove(craftID)
        W.OpenEntry(1)
        check("back to raid restores boss", panel.who:GetText(), boss.boss)
        check("back to raid hides recipe", panel.recipe:IsShown(), false)
        craft.prof = nil
        openCraft()
        check("without art the heading follows the recipe", select(2, panel.who:GetPoint("TOPLEFT")), panel.recipe)
        W.OpenEntry(1)
        click(panel.shop)
        check("direct add targets the raid", ns.Shopping.Has(raidID) and not ns.Shopping.Has(craftID), true)
        ns.Shopping.Remove(raidID)
        MenuUtil = oldMenu
        W.OpenEntry(8)
        check("opening a visible item keeps the list still", W.State().offset, 0)
        W.OpenEntry(#W.Entries())
        check("an offscreen item is revealed", W.State().offset > 0, true)
        W.OpenEntry(1)
        check("first row can be revealed again", W.State().offset, 0)
    end
    do
        local drops, raidName = Source.Drops, boots.item.name
        Source.Drops = function() return { craft, boss } end
        boots.item.name = "Treads of Conviction"
        click(win.tabs.loot)
        W.State().text = "Treads of Conviction"
        W.Update()
        check("loot: search returns both versions", #W.Entries(), 2)
        for _, r in ipairs(win.list.rows) do
            if r.entry then
                local suffix = r.entry.item.id == craftID and " (crafted)" or ""
                check("loot: source-specific label", r.name:GetText(), "Treads of Conviction" .. suffix)
            end
        end
        W.State().text = ""
        Source.Drops, boots.item.name = drops, raidName
        click(win.tabs.tiers)
    end
    M.state.worn[8] = craftID
    local withCraft, _, wornTotals = T.List(3)
    check("tiers: equipped craft counts as a set piece", wornTotals[3].equipped, 3)
    check("tiers: raid upgrade over its craft", ids(withCraft)[raidID].delta, 36 - 13)
    check("tiers: equipped craft is marked", ids(withCraft)[craftID].equipped, true)
    local onlyUpgrades = ids(T.List(3, true))
    check("tiers: worn craft filtered independently", onlyUpgrades[craftID], nil)
    check("tiers: raid remains an upgrade", onlyUpgrades[raidID] ~= nil, true)
    do
        local drops = Source.Drops
        Source.Drops = function() return { craft, boss } end
        W.OpenSlot("FEET", 8)
        check("equipped craft is labelled in loot comparison", win.worn.name:GetText(), "Treads of Conviction (crafted)")
        check("equipped craft leaves only the raid upgrade", #W.Entries() == 1 and W.Entries()[1].item.id, raidID)
        Source.Drops = drops
        W.OpenSlot("HEAD", 1)
        click(win.tabs.tiers)
    end
    M.state.worn[8], Source.ByItem, M.items[craftID] = nil, original, nil
    W.Update()
    click(win.tiers.picks[4])
    check("tier tab: select T1", #W.Entries(), 6)
    win.list:GetScript("OnMouseWheel")(win.list, -1)
    check("cannot scroll a list that fits", W.State().offset, 0)
    check("no scrollbar for six visible rows", win.list.thumb:IsShown(), false)
    do
        local worn = M.state.worn
        M.state.worn = {}
        for _, e in ipairs(W.Entries()) do M.state.worn[e.slot.inv[1]] = e.item.id end
        click(win.tiers.upgrades)
        check("complete set message", win.list.empty:GetText(), ns.L.TIERS_DONE:format("T1"))
        check("complete set offers all pieces", win.list.showAll:IsShown(), true)
        click(win.list.showAll)
        check("one click brings back all six", #W.Entries(), 6)
        M.state.worn = worn
    end
    click(win.tiers.upgrades)
    check("tier tab: upgrades filter", #W.Entries(), 3)
    click(win.heads.ilvl)
    check("tier tab: separate sort", Settings.Get("sort"), sort)
    click(win.tiers.upgrades)
    Settings.SetSpec("HOLY")
    check("tier tab: holy switches to healer gear", ids(W.Entries())[280918] ~= nil, true)
    click(win.tabs.loot)
    check("tier tab: restores slot", W.State().slot, "HEAD")
    click(win.tabs.tiers)
    W.OpenSlot("HANDS", 10)
    check("tier tab: character window opens loot", W.State().tab, "loot")
    W.Frame():Hide()
    for id, original in pairs(saved) do M.items[id] = original or nil end
    ns.Items.Reset()
    ns.CharDB().spec, M.state.class, M.state.worn, M.state.carried = oldSpec, oldClass, oldWorn, oldCarried
end
testTierSets()

print(("%d passed, %d failed"):format(pass, fail))
os.exit(fail == 0 and 0 or 1)
