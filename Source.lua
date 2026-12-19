local ADDON, ns = ...

--[[---------------------------------------------------------------------------
Source.lua -- where items drop. The client has no loot tables (they are the
server's), so they are read at runtime from an addon that keeps them for
Forever: AtlasLoot Forever's dungeon and raid module
(AtlasLootClassic_DungeonsAndRaids, loaded on demand; loading it is
refused in combat). An adapter per source, so more can join later.

Quest rewards (blue and better) come from DungeonJournal (Forever Dungeon
Journal, its global ForeverDungeonJournal_NS): its dungeons' quests with
their reward items. It also knows each dungeon's entrance on the world map
and its bosses' models (Source.Place, Source.Display).

Source.Drops() lists { item, instance, boss, npcID, raid, forever, rate }
and, for quests, { item, instance, quest, questID, giver, choice, faction,
classOnly, journal }; Source.ByItem(id) the drops of one item.
-----------------------------------------------------------------------------]]
local Source = {}
ns.Source = Source

local drops, byItem, sourceName, journalByNpc, journalKeysByNpc
local MODULE, CORE = "AtlasLootClassic_DungeonsAndRaids", "AtlasLootClassic"
local CRAFT_MODULE = "AtlasLootClassic_Crafting"
local WORLD_MODULE, WORLD_TABLE = "AtlasLootClassic_Collections", "WorldEpics"
-- Reputation and PvP vendors' goods.
local REP_MODULES = { "AtlasLootClassic_Factions", "AtlasLootClassic_PvP" }
-- AtlasLoot's token types whose contents are the item: "Token for..." (and with its description).
local TOKEN_TYPES = { [6] = true, [8] = true }
local QUEST_QUALITY = 3

local function journal()
    local fdj = rawget(_G, "ForeverDungeonJournal_NS")
    return type(fdj) == "table" and type(fdj.DB) == "table" and fdj or nil
end

local function addonLoaded(name)
    local fn = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return fn and fn(name) and true or false
end

local function loadAddon(name)
    local fn = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if not fn then return false end
    local ok, loaded = pcall(fn, name)
    return ok and loaded and true or false
end

-- Inside Source.LoadAsync's coroutine: a pause every few hundred entries,
-- the rest goes on next frame. Outside one (Source.Load) it does nothing.
local CHUNK, done = 150, 0
local function breathe()
    if not coroutine.running() then return end
    done = done + 1
    if done >= CHUNK then
        done = 0
        coroutine.yield()
    end
end

-- "Name|T…|t" (AtlasLoot's Forever mark) -> "Name", true.
local function cleanName(name)
    if type(name) ~= "string" then return nil, false end
    local forever = name:find("|T", 1, true) ~= nil
    name = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    return (name:gsub("^%s+", ""):gsub("%s+$", "")), forever
end

local function instanceName(key, content)
    local name, forever = cleanName(content.name)
    if (not name or name == "") and content.MapID and C_Map and C_Map.GetAreaInfo then
        name = C_Map.GetAreaInfo(content.MapID)
    end
    return (name and name ~= "") and name or key, forever
end

-- AtlasLoot's content types by index: { name, colour }, the names in the
-- client's language. Raids are its "20 Raids", "40 Raids" (through its
-- locale table) and "Forever Raids", and the world bosses.
local function raidTypes()
    local AL = AtlasLoot and AtlasLoot.Locales
    local names = { ["Forever Raids"] = "FOREVER" }
    if AL then
        names[AL["20 Raids"]] = "CLASSIC"
        names[AL["40 Raids"]] = "CLASSIC"
    end
    return names
end

-- Classic raid availability is independent of the phase of individual items.
-- Use AtlasLoot's Classic phase only as a fallback for unconfirmed sources.
Source.CLASSIC_RAIDS_LIVE = false
Source.LIVE_PHASE = 2.5

-- Later Classic entries already available in Forever. Checked against WoWSims
-- Forever assets/database/db.json (d874a36, phase 1, December 2026) and the
-- Forever auction house. Keep raid-dependent recipes and turn-ins separate.
local LIVE_CRAFTS = {
    -- Timbermaw Hold and Argent Dawn
    [19043] = true, [19044] = true, [19047] = true, [19048] = true, [19049] = true, [19050] = true,
    [19051] = true, [19052] = true, [19056] = true, [19057] = true, [19058] = true, [19059] = true,
    -- Sandstalker, Spitfire, Runed Stygian and Darkrune
    [20476] = true, [20477] = true, [20478] = true, [20479] = true, [20480] = true, [20481] = true,
    [20537] = true, [20538] = true, [20539] = true, [20549] = true, [20550] = true, [20551] = true,
    -- Black Whelp Tunic, Stormshroud Gloves, Sageblade, Persuader and Titanic Leggings
    [20575] = true, [21278] = true, [22383] = true, [22384] = true, [22385] = true,
}

-- By quest ID so all choices and both the journal and zone lists agree.
local LIVE_QUESTS = {
    -- Stratholme, Scholomance (both factions), Dire Maul
    [5213] = true, [8258] = true, [97169] = true, [8259] = true, [8949] = true,
    -- Sunken Temple class quests
    [8232] = true, [8236] = true, [8253] = true, [8257] = true, [8413] = true,
    [8418] = true, [8422] = true, [8425] = true, [9053] = true,
    -- Armaments of War (Cenarion Hold)
    [8316] = true, [8376] = true, [8377] = true, [8378] = true, [8379] = true,
    [8380] = true, [8381] = true, [8382] = true,
    -- Darkmoon Faire and Stranglethorn Fishing Extravaganza
    [7907] = true, [7927] = true, [7928] = true, [7929] = true, [7940] = true, [7981] = true, [8193] = true,
}

-- AtlasLoot module keys are stable across client languages.
local LIVE_BATTLEGROUNDS = {
    AlteracValley = true, ArathiBasin = true, WarsongGulch = true, ForeverDarkspearIslands = true,
}

local function isRaid(module, content, key, names)
    if key == "WorldBosses" then return "WORLD" end
    local types = module.GetContentTypes and module:GetContentTypes()
    local t = types and content.ContentType and types[content.ContentType]
    return t ~= nil and names[t[1]] or nil
end

local function dropRate(npcID, itemID)
    local rates = AtlasLoot and AtlasLoot.Data and AtlasLoot.Data.Droprate
    if not (rates and npcID) then return nil end
    local ok, rate = pcall(rates.GetData, rates, npcID, itemID)
    return ok and rate or nil
end

-- The name of a table's type ("Item", "Set", "Profession"; the type numbers are per module), nil without.
local function tableKind(module, t)
    local get = t.TableType and module.GetItemTableType
    local ok, kind = false, nil
    if get then ok, kind = pcall(get, module, t.TableType) end
    return ok and type(kind) == "table" and kind[1] or nil
end

-- A table of set ids, not items: its table type is AtlasLoot's "Set".
local function isSet(module, boss) return tableKind(module, boss) == "Set" end

-- AtlasLoot's names for the sections that are no gear to get (localised).
local function sectionSkipped(name)
    local AL, ALIL = AtlasLoot and AtlasLoot.Locales, AtlasLoot and AtlasLoot.IngameLocales
    return name ~= nil and ((AL and name == AL["Unobtainable"]) or (ALIL and name == ALIL["Quest Item"]))
end

-- One boss's items: every difficulty's list ({ position, itemID } pairs;
-- strings are AtlasLoot's headers and icons).
local function bossItems(boss, add)
    for k, list in pairs(boss) do
        if type(k) == "number" and type(list) == "table" then
            for _, entry in ipairs(list) do
                local id = type(entry) == "table" and entry[2]
                if type(id) == "number" and id > 0 then add(id) end
            end
        end
    end
end

-- Blue and purple world drops from level 30 that Wowhead's Forever database knows
-- (source "drop", no creature or zone named); AtlasLoot lists only the epics.
-- shortcut: a snapshot (November 2026), refresh by hand when Forever adds world drops.
Source.WORLD_DROPS = {
    647, 754, 809, 810, 811, 812, 867, 868, 869, 870, 871, 873, 934, 936, 937, 940, 942, 943, 944, 1168, 1169,
    1203, 1204, 1263, 1265, 1315, 1443, 1447, 1607, 1713, 1714, 1715, 1716, 1718, 1720, 1721, 1722, 1726, 1979,
    1980, 1981, 1982, 2099, 2100, 2163, 2164, 2244, 2246, 2276, 2277, 2291, 2564, 2565, 2802, 2815, 2824, 2825,
    2915, 2951, 3075, 4090, 4091, 4696, 5266, 5267, 6622, 6660, 7734, 8006, 8190, 9381, 9384, 9385, 9386, 9393,
    9402, 9406, 9420, 9428, 9433, 9434, 9435, 10573, 10582, 10584, 10623, 10624, 10625, 10627, 10634, 11302,
    12103, 13000, 13001, 13002, 13003, 13004, 13006, 13007, 13008, 13009, 13013, 13014, 13015, 13017, 13018,
    13020, 13021, 13022, 13023, 13025, 13026, 13027, 13028, 13029, 13030, 13034, 13035, 13036, 13038, 13039,
    13040, 13042, 13043, 13044, 13045, 13046, 13047, 13051, 13052, 13053, 13054, 13055, 13056, 13058, 13059,
    13060, 13064, 13065, 13066, 13067, 13068, 13070, 13071, 13072, 13073, 13074, 13075, 13076, 13077, 13081,
    13082, 13083, 13084, 13085, 13088, 13089, 13091, 13093, 13095, 13096, 13100, 13101, 13102, 13103, 13105,
    13107, 13109, 13110, 13111, 13112, 13113, 13115, 13116, 13117, 13118, 13119, 13120, 13121, 13122, 13123,
    13124, 13125, 13126, 13128, 13129, 13130, 13132, 13133, 13134, 13135, 13138, 13139, 13144, 13145, 13146,
    13199, 13358, 14549, 14551, 14552, 14553, 16671, 16681, 16685, 16702, 16710, 16714, 16716, 16736, 17007,
    23197, 23199, 23203, 24222, 280026, 280027, 280028, 280029, 280031, 280032, 287028, 287029, 287030, 287032,
    287033, 287034, 287035, 287036, 287044, 287045, 287070,
}

-- Pix Xizzix in Booty Bay: gear for Tarnished Undermine Reals (currency 3469), item = price.
-- shortcut: a snapshot of Wowhead Forever's currency page (November 2026), refresh by hand when the vendor changes.
Source.VENDOR = {
    npc = "Pix Xizzix", place = "Booty Bay", currency = 3469,
    entrance = { mapID = 1434, x = 0.284, y = 0.758 },
    items = {
        [228175] = 15, [228176] = 15, [272393] = 100, [272394] = 100, [272395] = 100, [272396] = 100,
        [272397] = 100, [272398] = 100, [272399] = 100, [272401] = 100, [272402] = 100, [272403] = 100,
        [272404] = 100, [272405] = 100, [272406] = 75, [272407] = 75, [272408] = 75, [272409] = 75,
        [272410] = 100, [272411] = 75, [272413] = 75, [272414] = 75, [272415] = 75, [272427] = 50,
        [272428] = 50, [272429] = 50, [272430] = 50, [272431] = 50, [272432] = 50, [272433] = 50,
        [272434] = 50, [272435] = 50, [272436] = 50, [272437] = 125, [272438] = 125, [272439] = 125,
        [272440] = 125,
    },
}

function Source.ReadVendor()
    local v, list = Source.VENDOR, {}
    for id, cost in pairs(v.items) do
        list[#list + 1] = { item = id, instance = v.place, vendor = v.npc, cost = cost, currency = v.currency,
            raid = false, foreverSource = true }
    end
    return list
end

-- AtlasLoot's world epics (Collections) and the list above: drops of no one boss, anywhere.
function Source.ReadWorld(content)
    local list, seen = {}, {}
    for _, id in ipairs(Source.WORLD_DROPS) do
        seen[id] = true
        list[#list + 1] = { item = id, instance = "", world = true, raid = false, foreverSource = true }
    end
    for _, section in ipairs(type(content) == "table" and content.items or {}) do
        if type(section) == "table" then
            bossItems(section, function(id)
                if seen[id] then return end
                seen[id] = true
                list[#list + 1] = { item = id, instance = "", world = true, raid = false }
            end)
        end
    end
    return list
end

-- A reputation or PvP module (Factions, PvP): per faction or battleground its goods by standing
-- or kind ({ item, instance = faction, standing, rep = true, faction = side or nil }). Its
-- Alliance and Horde lists stand side by side; set tables hold set ids (AtlasLoot's ItemSet).
function Source.ReadRep(module)
    local list = {}
    local sides = {}
    for _, side in ipairs({ "Alliance", "Horde" }) do
        local ok, dif = pcall(module.GetDifficultyByName, module, side:lower())
        if ok and dif then sides[dif] = side end
    end
    local sets = AtlasLoot and AtlasLoot.Data and AtlasLoot.Data.ItemSet
    for key, content in pairs(module) do
        if type(content) == "table" and type(content.items) == "table" then
            local instance = instanceName(key, content)
            local setTable = isSet(module, content)
            for _, section in ipairs(content.items) do
                if type(section) == "table" and not section.IgnoreAsSource and not sectionSkipped(section.name) then
                    local standing = cleanName(section.name)
                    local asSets = setTable or isSet(module, section)
                    breathe()
                    for dif, entries in pairs(section) do
                        if type(dif) == "number" and type(entries) == "table" then
                            local seen = {}
                            local function add(id)
                                if seen[id] then return end
                                seen[id] = true
                                list[#list + 1] = { item = id, instance = instance, standing = standing, rep = true,
                                    faction = sides[dif], raid = false, foreverSource = LIVE_BATTLEGROUNDS[key] }
                            end
                            bossItems({ entries }, function(id)
                                if not asSets then return add(id) end
                                local ok, items = false, nil
                                if sets and sets.GetSetItems then ok, items = pcall(sets.GetSetItems, id) end
                                for _, piece in ipairs(ok and type(items) == "table" and items or {}) do
                                    if type(piece) == "number" then add(piece) end
                                end
                            end)
                        end
                    end
                end
            end
        end
    end
    return list
end

-- AtlasLoot's raid tokens (Forever's Tier 1: "Corrupted Helm of the Warden") as boxes:
-- { [token] = { piece, ... } } for the tokens in the list. Class icons and gaps (0) are no items.
function Source.TokenContents(list, tokens)
    if not (tokens and tokens.GetTokenData) then return nil end
    local contents = {}
    for _, d in ipairs(list) do
        local okType, kind = pcall(tokens.GetTokenType, d.item)
        if okType and TOKEN_TYPES[kind] and not contents[d.item] then
            local ok, data = pcall(tokens.GetTokenData, d.item)
            local pieces = {}
            for _, v in ipairs(ok and type(data) == "table" and data or {}) do
                if type(v) == "number" and v > 0 then pieces[#pieces + 1] = v end
            end
            if #pieces > 0 then contents[d.item] = pieces end
        end
    end
    return contents
end

-- Del'lynar's Effects (Wowhead Forever object 665113, December 2026).
-- Sample percentages, not guaranteed rates. AtlasLoot splits the chest across
-- Del'lynar, Sonya and unconfirmed loot. Replace only these ids in this raid.
local SONGWOOD_CHEST = {
    [278937] = 16, -- Flickerstep Treads
    [278945] = 16, -- The Uncertain Circle
    [278943] = 15, -- Bracers of Elsewhere
    [278975] = 11, -- Inverted Stopwatch
    [278941] = 11, -- Songwood Grasps
    [278940] = 8,  -- Circlet of Preserved Moments
    [278665] = 8,  -- Riftbite
    [279499] = 5,  -- Paradox Band
    [278671] = 5,  -- Parallax
    [278971] = 3,  -- Gloves of Distant Self
}

function Source.ReadAtlasLoot(module)
    local list, names = {}, raidTypes()
    -- The new dungeons' quest lists by AtlasLoot's word for them, in the client's language too.
    local AL = AtlasLoot and AtlasLoot.Locales
    local questWord = AL and AL["Quest Rewards"] or nil
    for key, content in pairs(module) do
        if type(content) == "table" and type(content.items) == "table" then
            local instance, forever = instanceName(key, content)
            local kind = isRaid(module, content, key, names)
            local raid = kind ~= nil
            local chest = key == "BarrowDeepsRaid" and SONGWOOD_CHEST
            if chest then
                for id, rate in pairs(chest) do
                    list[#list + 1] = { item = id, instance = instance, instanceID = content.InstanceID, area = content.MapID,
                        boss = "Del'lynar Songwood", npcID = 259911, raid = true, forever = forever,
                        chest = "Del'lynar's Effects", rate = rate }
                end
            end
            for _, boss in ipairs(content.items) do
                -- Set tables (set ids, not items) and the new dungeons' quest lists
                -- ("Horde Only Quest Rewards": DungeonJournal has those, with the faction) are no drops.
                local listOnly = type(boss) ~= "table" or boss.IgnoreAsSource or isSet(module, boss)
                    or (boss.ExtraList and type(boss.name) == "string" and (boss.name:find("Quest", 1, true) ~= nil
                        or (questWord ~= nil and boss.name:find(questWord, 1, true) ~= nil)))
                if not listOnly then
                    local bossName, newBoss = cleanName(boss.name)
                    -- Several creatures (Twin Emperors, Four Horsemen): the first stands for them.
                    local npcID = type(boss.npcID) == "table" and boss.npcID[1] or boss.npcID
                    local seen = {}
                    breathe()
                    bossItems(boss, function(id)
                        if seen[id] or (chest and chest[id]) then return end
                        seen[id] = true
                        list[#list + 1] = { item = id, instance = instance, instanceID = content.InstanceID, area = content.MapID,
                            boss = bossName or "?", npcID = npcID, raid = raid, forever = forever or newBoss,
                            unreleased = kind == "CLASSIC" and not Source.CLASSIC_RAIDS_LIVE or nil,
                            rate = dropRate(npcID, id) }
                    end)
                end
            end
        end
    end
    return list
end

-- AtlasLoot's crafting tables: per profession its recipes as spell ids;
-- prof (AtlasLoot.Data.Profession) gives { createdItem, profession, skill,
-- low, high, reagents, counts } per spell. Items made, not spells.
function Source.ReadCrafting(module, prof)
    local list = {}
    for key, content in pairs(module) do
        -- Gathering tables (Herbalism, Mining, Fishing) list items, not recipe spells: an herb's id
        -- read as a spell is another craft (Fadeleaf 3818 as a leatherworking recipe).
        local kind = type(content) == "table" and tableKind(module, content)
        if type(content) == "table" and type(content.items) == "table" and (not kind or kind == "Profession") then
            local profName = cleanName(content.name)
            profName = (profName and profName ~= "") and profName or key
            local seen = {}
            for _, section in ipairs(content.items) do
                if type(section) == "table" then
                    bossItems(section, function(spellID)
                        breathe()
                        local ok, data = pcall(prof.GetProfessionData, spellID)
                        local made = ok and type(data) == "table" and data[1]
                        if type(made) == "number" and not seen[made] then
                            seen[made] = true
                            list[#list + 1] = { item = made, instance = profName, craft = true, skill = data[3], prof = key, profID = data[2],
                                spellID = spellID, reagents = data[6], counts = data[7], raid = false }
                        end
                    end)
                end
            end
        end
    end
    return list
end

-- A craft's reagents and counts: the client's own (they follow Blizzard's
-- hotfixes, AtlasLoot's lists do not), else AtlasLoot's. The client's only
-- when every required material slot names an item: never half a list.
function Source.Reagents(drop)
    local api = C_TradeSkillUI
    local ok, schematic = false, nil
    if drop.spellID and api and api.GetRecipeSchematic then ok, schematic = pcall(api.GetRecipeSchematic, drop.spellID, false) end
    local reagents, counts = {}, {}
    for _, slot in ipairs(ok and type(schematic) == "table" and schematic.reagentSlotSchematics or {}) do
        if slot.reagentType == 1 and slot.required ~= false then   -- 1 = Enum.CraftingReagentType.Basic
            local first = slot.reagents and slot.reagents[1]
            if not (first and first.itemID) then reagents = {} break end
            counts[#reagents + 1] = slot.quantityRequired or 1
            reagents[#reagents + 1] = first.itemID
        end
    end
    if #reagents > 0 then return reagents, counts end
    return drop.reagents or {}, drop.counts or {}
end

-- The journal's quest rewards of at least QUEST_QUALITY.
function Source.ReadJournal(fdj)
    local list = {}
    for key, dungeon in pairs(fdj.DB) do
        if type(dungeon) == "table" then
            breathe()
            for _, q in ipairs(type(dungeon.quests) == "table" and dungeon.quests or {}) do
                -- A chain page (Tier 0.5) lists only the last quest: the steps before it reward too.
                local steps = { { q, q.rewardItems, q.rewardChoice } }
                local chain = dungeon.questChainPage and type(fdj.QUEST_PREREQ_CHAINS) == "table" and fdj.QUEST_PREREQ_CHAINS[q.id]
                local fallback = type(fdj.PREREQ_REWARD_ITEMS_FALLBACK) == "table" and fdj.PREREQ_REWARD_ITEMS_FALLBACK or {}
                for _, step in ipairs(type(chain) == "table" and chain or {}) do
                    local f = type(step) == "table" and fallback[step.id]
                    if type(f) == "table" then steps[#steps + 1] = { step, f.items, f.choice } end
                end
                for _, s in ipairs(steps) do
                    for _, r in ipairs(type(s[2]) == "table" and s[2] or {}) do
                        if type(r) == "table" and type(r[1]) == "number" and (r[3] or 0) >= QUEST_QUALITY then
                            list[#list + 1] = { item = r[1], instance = key, quest = s[1].name or "?", questID = s[1].id,
                                giver = q.pickup, choice = s[3] == true, faction = q.faction,
                                classOnly = q.classOnly, requires = q.requires, journal = key, raid = false }
                        end
                    end
                end
            end
        end
    end
    return list
end

-- The journal's dungeon of each boss by npc id, and every dungeon it is in (a set).
local function indexBosses(fdj)
    local index, all = {}, {}
    for key, dungeon in pairs(fdj and fdj.DB or {}) do
        for _, boss in ipairs(type(dungeon) == "table" and type(dungeon.bosses) == "table" and dungeon.bosses or {}) do
            if type(boss) == "table" and boss.npcID then
                index[boss.npcID] = key
                all[boss.npcID] = all[boss.npcID] or {}
                all[boss.npcID][key] = true
            end
        end
    end
    return index, all
end

-- The other quests' blue and purple rewards (QuestRewards.lua, Wowhead), not those the
-- journal has (known: quest ids). The zone is the place, in the client's language.
-- A quest of a raid's zone (raidAreas: AtlasLoot's MapIDs) is a raid's reward: a token
-- handed in (Naxxramas' tier pieces), listed with the raids.
local SIDES = { "Alliance", "Horde" }
-- Quests handed in in a city for a raid boss's head (Onyxia's: For All To See, Celebrating Good
-- Times): quest id -> the raid's instance name, they count as its rewards.
Source.HEAD_QUESTS = { [7491] = "Onyxia's Lair", [7496] = "Onyxia's Lair" }
function Source.ReadQuests(known, raidAreas)
    raidAreas = raidAreas or {}
    local list, zones = {}, {}
    for _, q in ipairs(ns.QUEST_REWARDS or {}) do
        local id, name, zone, side, req, choices, rewards = unpack(q)
        if not known[id] then
            if zones[zone] == nil then
                local area = zone > 0 and C_Map.GetAreaInfo and C_Map.GetAreaInfo(zone)
                zones[zone] = (area and area ~= "") and area or ns.L.QUEST
            end
            local head = Source.HEAD_QUESTS[id]
            for _, set in ipairs({ { choices, true }, { rewards, false } }) do
                for _, item in ipairs(set[1]) do
                    list[#list + 1] = { item = item, instance = head or zones[zone], quest = name, questID = id, choice = set[2],
                        faction = SIDES[side], requires = req, zoneQuest = true, area = zone, raid = head ~= nil or raidAreas[zone] == true,
                        raidQuest = head ~= nil or raidAreas[zone] }
                end
            end
        end
    end
    return list
end

-- AtlasLoot leaves out the npc id of Forever's new bosses (Bossman Toof): taken
-- from the journal's boss of that name (or alias), for the model and the tooltip.
function Source.FillNpcIDs(list, fdj)
    local byName = {}
    for _, dungeon in pairs(fdj and fdj.DB or {}) do
        for _, boss in ipairs(type(dungeon) == "table" and type(dungeon.bosses) == "table" and dungeon.bosses or {}) do
            if type(boss) == "table" and boss.npcID then
                if boss.name then byName[boss.name] = boss.npcID end
                for _, alias in ipairs(type(boss.aliases) == "table" and boss.aliases or {}) do byName[alias] = boss.npcID end
            end
        end
    end
    for _, d in ipairs(list) do
        if not d.npcID and d.boss then d.npcID = byName[d.boss] end
    end
end

-- Where a drop is, from the journal: { name, location, entrance = { mapID,
-- x, y, label, detail } }, nil when the journal does not know it (raids).
function Source.Place(drop)
    local fdj = journal()
    if drop and drop.vendor then
        local v, info = Source.VENDOR, C_Map.GetMapInfo(Source.VENDOR.entrance.mapID)
        local e = v.entrance
        return { name = v.place, location = info and info.name,
            entrance = { mapID = e.mapID, x = e.x, y = e.y, label = v.npc } }
    end
    if not (fdj and drop) or drop.world or drop.rep then return nil end
    local key = drop.journal or (journalByNpc and drop.npcID and journalByNpc[drop.npcID])
    if not key and fdj.DungeonFromInstanceName then
        local ok, found = pcall(fdj.DungeonFromInstanceName, drop.instance)
        key = ok and found or nil
    end
    local dungeon = key and fdj.DB[key]
    if type(dungeon) ~= "table" then return nil end
    return { name = key, location = dungeon.location, entrance = dungeon.entrance }
end

-- A boss's creature display id from the journal (nil: ask by npc id).
function Source.Display(npcID)
    local fdj = journal()
    local ids = fdj and fdj.STATIC_DISPLAY_IDS
    return npcID and type(ids) == "table" and ids[npcID] or nil
end

-- Forever's Tier 0.5 rewards a box per role; the journal knows what is in it
-- (contents = { [box] = { item, ... } }). Each piece takes the box's place.
function Source.Unbox(list, contents)
    if type(contents) ~= "table" then return list end
    local out = {}
    for _, d in ipairs(list) do
        local inside = type(contents[d.item]) == "table" and contents[d.item] or nil
        for _, id in ipairs(inside or {}) do
            local piece = {}
            for k, v in pairs(d) do piece[k] = v end
            piece.item = id
            out[#out + 1] = piece
        end
        if not inside then out[#out + 1] = d end
    end
    return out
end

-- A known source never unlocks other ways of obtaining the same item.
local function available(d, phases)
    if not d.raid and not d.raidQuest then
        -- Forever's dungeon loot, documented world drops, battlegrounds and Pix Xizzix.
        if (d.boss and not d.zoneQuest) or d.foreverSource then return true end
        if d.craft and LIVE_CRAFTS[d.item] then return true end
        if d.questID and LIVE_QUESTS[d.questID] then return true end
    end
    if not (phases and phases.GetForItemID) then return true end
    local ok, phase = pcall(phases.GetForItemID, phases, d.item)
    local classicPhase = ok and tonumber(phase)
    return not classicPhase or classicPhase <= Source.LIVE_PHASE
end

function Source.Released(list, unreleasedAreas, phases)
    local out = {}
    for _, d in ipairs(list) do
        local closed = d.unreleased or (d.zoneQuest and unreleasedAreas[d.area])
        if not closed and available(d, phases) then out[#out + 1] = d end
    end
    return out
end

-- Loads the source once (not in combat). Returns true when drops are there,
-- else nil and why: "NONE" (no source addon), "COMBAT".
function Source.Load()
    if drops then return true end
    local module, crafting, world, rep = nil, nil, nil, {}
    if addonLoaded(CORE) then
        local wanted = { MODULE, CRAFT_MODULE, WORLD_MODULE, unpack(REP_MODULES) }
        for _, name in ipairs(wanted) do
            if not addonLoaded(name) then
                if InCombatLockdown() then return nil, "COMBAT" end
                loadAddon(name)
            end
        end
        local db = AtlasLoot and AtlasLoot.ItemDB and AtlasLoot.ItemDB.Storage
        module = db and db[MODULE]
        local prof = AtlasLoot.Data and AtlasLoot.Data.Profession
        crafting = db and db[CRAFT_MODULE] and prof and Source.ReadCrafting(db[CRAFT_MODULE], prof)
        world = Source.ReadWorld(db and db[WORLD_MODULE] and db[WORLD_MODULE][WORLD_TABLE])
        for _, name in ipairs(REP_MODULES) do
            for _, d in ipairs(db and db[name] and Source.ReadRep(db[name]) or {}) do rep[#rep + 1] = d end
        end
    end
    local fdj = journal()
    if not (module or fdj) then return nil, "NONE" end
    -- Built aside and set at the end: while it reads, nothing sees half the drops.
    local list, index = module and Source.ReadAtlasLoot(module) or {}, {}
    local names = {}
    if module then names[#names + 1] = "AtlasLoot Classic Forever" end
    for _, d in ipairs(crafting or {}) do list[#list + 1] = d end
    for _, d in ipairs(world or {}) do list[#list + 1] = d end
    for _, d in ipairs(rep) do list[#list + 1] = d end
    for _, d in ipairs(Source.ReadVendor()) do list[#list + 1] = d end
    if fdj then
        for _, d in ipairs(Source.ReadJournal(fdj)) do list[#list + 1] = d end
        names[#names + 1] = "DungeonJournal"
    end
    Source.FillNpcIDs(list, fdj)
    local known, raidAreas, unreleasedAreas = {}, {}, {}
    for _, d in ipairs(list) do
        if d.questID then known[d.questID] = true end
        if d.raid and d.area then raidAreas[d.area] = true end
        if d.unreleased and d.area then unreleasedAreas[d.area] = true end
    end
    for _, d in ipairs(Source.ReadQuests(known, raidAreas)) do list[#list + 1] = d end
    list = Source.Unbox(list, fdj and fdj.BOX_CONTENTS)
    list = Source.Unbox(list, Source.TokenContents(list, AtlasLoot and AtlasLoot.Data and AtlasLoot.Data.Token))
    list = Source.Released(list, unreleasedAreas, AtlasLoot and AtlasLoot.Data and AtlasLoot.Data.ContentPhase)
    for _, d in ipairs(list) do
        index[d.item] = index[d.item] or {}
        table.insert(index[d.item], d)
    end
    if drops then return true end -- a direct Source.Load finished first
    drops, byItem, sourceName = list, index, table.concat(names, " + ")
    journalByNpc, journalKeysByNpc = indexBosses(fdj)
    return true
end

function Source.Ready() return drops ~= nil end

-- Source.Load spread over frames (the window opens at once and shows that it
-- loads); done(ok, why) when it is through. Loading AtlasLoot's modules
-- itself cannot be split.
local waiting
function Source.LoadAsync(done)
    if drops then return done(true) end
    if waiting then
        waiting[#waiting + 1] = done
        return
    end
    waiting = { done }
    local co = coroutine.create(Source.Load)
    local function step()
        local ok, a, b = coroutine.resume(co)
        if not ok then
            geterrorhandler()(a)
            a, b = nil, "NONE"
        end
        if coroutine.status(co) ~= "dead" then return C_Timer.After(0, step) end
        local list = waiting
        waiting = nil
        for _, fn in ipairs(list) do fn(a, b) end
    end
    C_Timer.After(0, step)
end

function Source.Drops() return drops or {} end

-- Instances whose wings the game does not tell apart (one id each): Scarlet Monastery,
-- Blackrock Spire, Stratholme, Dire Maul.
local WINGS = { [189] = true, [229] = true, [329] = true, [429] = true }

-- The wing the player is in, as the journal names it ("Dire Maul: East"), nil when it
-- does not know. Its run log first: it learns the wing from the creatures killed (any
-- language); then its own detection (instance, room or map name). Blackrock Spire's
-- two routes share an entrance: only the run log tells them apart.
local function wingHere(id)
    local fdj = journal()
    if not (fdj and WINGS[id]) then return nil end
    local key
    local ok, run = pcall(function() return fdj.RunLog and fdj.RunLog.Current and fdj.RunLog.Current() end)
    if ok and type(run) == "table" and not run.closed and tonumber(run.map) == id then key = run.dungeon end
    if not key and id ~= 229 and fdj.CurrentDungeon then
        local found
        ok, found = pcall(fdj.CurrentDungeon)
        key = ok and found or nil
    end
    return type(key) == "string" and type(fdj.DB[key]) == "table" and key or nil
end

-- The journal's page of the instance the player is in (its name as the game gives it: a raid's
-- page is its English name), nil when the journal has none.
local function journalHere(name)
    local fdj = journal()
    if not (fdj and type(name) == "string") then return nil end
    if type(fdj.DB[name]) == "table" then return name end
    local ok, key = false, nil
    if fdj.DungeonFromInstanceName then ok, key = pcall(fdj.DungeonFromInstanceName, name) end
    return ok and type(key) == "string" and key or nil
end

-- The dungeon or raid the player is in, { name, id, wing, journal }; nil outside.
function Source.Here()
    local name, kind, _, _, _, _, _, id = GetInstanceInfo()
    if kind ~= "party" and kind ~= "raid" then return nil end
    return { name = name, id = id, wing = wingHere(id), journal = journalHere(name) }
end

-- A name without case, a leading "The", spaces and punctuation: AtlasLoot's "Onyxias Lair" is the game's "Onyxia's Lair".
local function bare(name) return (name:lower():gsub("^the%s+", ""):gsub("[%s%p]", "")) end

-- The place's name for titles: the instance, and its wing where known ("Dire Maul – East").
function Source.PlaceName(here)
    if not here then return "" end
    local wing = here.wing and ns.L.WINGS and ns.L.WINGS[here.wing]
    return wing and (here.name .. " – " .. wing) or here.name
end

-- Whether a boss drop (or a raid's token quest) is from there: AtlasLoot's InstanceID, else the
-- name (both in the client's language; Forever's new instances have no InstanceID); a wing
-- ("Dire Maul East") counts for its instance ("Dire Maul"); else the journal's page of its boss
-- (AtlasLoot's "Mount Hyjal" is the game's "Hyjal Summit"). In a known wing only its bosses'
-- loot (the journal's dungeon of the boss); a boss the journal does not know stays.
function Source.IsHere(d, here)
    if not ((d.boss or d.raidQuest) and here) then return false end
    local name = d.instance
    local pages = here.journal and journalKeysByNpc and d.npcID and journalKeysByNpc[d.npcID]
    local inside = (d.instanceID and d.instanceID == here.id)
        or (name ~= nil and here.name ~= nil and (bare(name) == bare(here.name)
            or name:sub(1, #here.name + 1) == here.name .. " "))
        or (pages and pages[here.journal] == true)
    if not inside then return false end
    local keys = here.wing and journalKeysByNpc and d.npcID and journalKeysByNpc[d.npcID]
    return not keys or keys[here.wing] == true
end
-- The dungeons (raid false) or raids with boss loot, by name, sorted (the window's pick menu).
function Source.Instances(raid)
    local seen, out = {}, {}
    for _, d in ipairs(drops or {}) do
        local name = d.instance
        if d.boss and not d.quest and (d.raid or false) == raid and name and name ~= "" and not seen[name] then
            seen[name] = true
            out[#out + 1] = name
        end
    end
    table.sort(out)
    return out
end

function Source.ByItem(id) return byItem and byItem[id] or {} end

-- Item sets (ns.ITEM_SETS, from the client's tables: AtlasLoot's holds only Forever's PvP sets):
-- the set of an item, and its bonuses as { { pieces, stats } }.
local setOfItem, setsIndexed, bonusCache
function Source.SetOf(itemID)
    if setsIndexed ~= ns.ITEM_SETS then
        setOfItem, setsIndexed, bonusCache = {}, ns.ITEM_SETS, {}
        for set, data in pairs(ns.ITEM_SETS or {}) do
            for _, id in ipairs(data[1]) do setOfItem[id] = set end
        end
    end
    return setOfItem[itemID] or ns.Tiers.SetOf(itemID)
end
function Source.SetBonuses(setID)
    Source.SetOf(0)
    local data = ns.ITEM_SETS and ns.ITEM_SETS[setID]
    if not data then return nil end
    if not bonusCache[setID] then
        local list = {}
        for _, b in ipairs(data[2]) do list[#list + 1] = { b[1], ns.Rules.DataStats(b[2]) } end
        bonusCache[setID] = list
    end
    return bonusCache[setID]
end
function Source.Name() return sourceName end

-- Forgets the drops (the tests).
function Source.Reset() drops, byItem, sourceName, journalByNpc, journalKeysByNpc = nil, nil, nil, nil, nil end
