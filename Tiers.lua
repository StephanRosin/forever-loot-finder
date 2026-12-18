local ADDON, ns = ...
local Rules, Items, Source = ns.Rules, ns.Items, ns.Source
local Tiers = {}
ns.Tiers = Tiers

-- WoWSims Forever 50a41dd, checked against DungeonJournal (December 2026).
-- The live rewards share a T0.5 set id across roles. T1 has separate sets
-- and leaves wrists and waist equipped. Each row follows the slot order below.
local slots = { "HEAD", "SHOULDER", "CHEST", "WRIST", "HANDS", "WAIST", "LEGS", "FEET" }
local raidSlots = { "HEAD", "SHOULDER", "CHEST", "HANDS", "LEGS", "FEET" }
local catalog = {
    MAGE = {
        base = { id = 181, name = "Magister's Regalia", 16686, 16689, 16688, 16683, 16684, 16685, 16687, 16682 },
        ALL = {
            { id = 1671, name = "Sorcerer's Regalia", 226935, 226936, 226932, 226929, 226930, 226934, 226933, 226931 },
            { id = 2098, name = "Manaflare Regalia", 280455, 280454, 280450, 280451, 280453, 280452 },
        },
    },
    PRIEST = {
        base = { id = 182, name = "Vestments of the Devout", 16693, 16695, 16690, 16697, 16692, 16696, 16694, 16691 },
        HEAL = {
            { id = 1675, name = "Vestments of the Virtuous", 226947, 226951, 226945, 226949, 226950, 226948, 226946, 226952 },
            { id = 2104, name = "Vestments of Conviction", 280918, 280917, 280912, 280913, 280915, 280914 },
        },
        CASTER = {
            { id = 1675, name = "Vestments of the Virtuous", 226957, 226955, 226960, 226953, 226958, 226954, 226956, 226959 },
            { id = 2105, name = "Raiments of Conviction", 280924, 280923, 280919, 280920, 280922, 280921 },
        },
    },
    WARLOCK = {
        base = { id = 183, name = "Dreadmist Raiment", 16698, 16701, 16700, 16703, 16705, 16702, 16699, 16704 },
        ALL = {
            { id = 1681, name = "Deathmist Raiment", 226909, 226912, 226906, 226907, 226911, 226905, 226910, 226908 },
            { id = 2100, name = "Demonheart Raiment", 280887, 280882, 280883, 280888, 280886, 280889 },
        },
    },
    ROGUE = {
        base = { id = 184, name = "Shadowcraft Armor", 16707, 16708, 16721, 16710, 16712, 16713, 16709, 16711 },
        ALL = {
            { id = 1676, name = "Darkmantle Armor", 226829, 226826, 226825, 226830, 226828, 226832, 226827, 226831 },
            { id = 2099, name = "Grimstitch Armor", 280877, 280876, 280879, 280875, 280872, 280878 },
        },
    },
    DRUID = {
        base = { id = 185, name = "Wildheart Raiment", 16720, 16718, 16706, 16714, 16717, 16716, 16719, 16715 },
        CASTER = {
            { id = 1667, name = "Feralheart Raiment", 226773, 226778, 226776, 226775, 226777, 226772, 226779, 226774 },
            { id = 2114, name = "Grovekeeper Eclipse", 280998, 280999, 281000, 281003, 281001, 281002 },
        },
        HEAL = {
            { id = 1667, name = "Feralheart Raiment", 226786, 226785, 226783, 226782, 226784, 226780, 226787, 226781 },
            { id = 2112, name = "Grovekeeper Raiment", 280977, 280976, 280974, 280965, 280971, 280967 },
        },
        MELEE = {
            { id = 1667, name = "Feralheart Raiment", 226792, 226790, 226795, 226788, 226793, 226789, 226791, 226794 },
            { id = 2115, name = "Grovekeeper Ferocity", 280992, 280993, 280994, 280997, 280995, 280996 },
        },
        TANK = {
            { id = 1667, name = "Feralheart Raiment", 226801, 226798, 226804, 226796, 226802, 226797, 226799, 226803 },
            { id = 2113, name = "Grovekeeper Rage", 280986, 280987, 280988, 280991, 280989, 280990 },
        },
    },
    HUNTER = {
        base = { id = 186, name = "Beaststalker Armor", 16677, 16679, 16674, 16681, 16676, 16680, 16678, 16675 },
        ALL = {
            { id = 1669, name = "Beastmaster Armor", 226887, 226884, 226886, 226885, 226883, 226888, 226882, 226881 },
            { id = 2101, name = "Wildstalker Armor", 280898, 280897, 280896, 280893, 280895, 280894 },
        },
    },
    SHAMAN = {
        base = { id = 187, name = "The Elements", 16667, 16669, 16666, 16671, 16672, 16673, 16668, 16670 },
        CASTER = {
            { id = 1679, name = "The Five Thunders", 227002, 227003, 227004, 227001, 227006, 227008, 227005, 227007 },
            { id = 2111, name = "The Spiritcaller's Storm", 280963, 280962, 280961, 280958, 280960, 280959 },
        },
        HEAL = {
            { id = 1679, name = "The Five Thunders", 227013, 227011, 227016, 227009, 227014, 227010, 227012, 227015 },
            { id = 2109, name = "The Spiritcaller", 280951, 280944, 280950, 280949, 280947, 280945 },
        },
        MELEE = {
            { id = 1679, name = "The Five Thunders", 227021, 227019, 227024, 227017, 227022, 227018, 227020, 227023 },
            { id = 2110, name = "The Spiritcaller's Rage", 280957, 280956, 280955, 280952, 280954, 280953 },
        },
    },
    PALADIN = {
        base = { id = 188, name = "Lightforge Armor", 16727, 16729, 16726, 16722, 16724, 16723, 16728, 16725 },
        MELEE = {
            { id = 1673, name = "Soulforge Armor", 226976, 226969, 226973, 226970, 226975, 226971, 226972, 226974 },
            { id = 2106, name = "Justice Battlegear", 280930, 280929, 280928, 280925, 280927, 280926 },
        },
        HEAL = {
            { id = 1673, name = "Soulforge Armor", 226981, 226979, 226984, 226977, 226982, 226978, 226980, 226983 },
            { id = 2107, name = "Justice Armor", 280936, 280935, 280934, 280931, 280933, 280932 },
        },
        TANK = {
            { id = 1673, name = "Soulforge Armor", 226989, 226987, 226992, 226985, 226990, 226986, 226988, 226991 },
            { id = 2108, name = "Justice Battleplate", 280937, 280942, 280941, 280938, 280940, 280939 },
        },
    },
    WARRIOR = {
        base = { id = 189, name = "Battlegear of Valor", 16731, 16733, 16730, 16735, 16737, 16736, 16732, 16734 },
        MELEE = {
            { id = 1778, name = "Battlegear of Heroism", 226860, 226858, 226862, 226863, 226861, 226864, 226859, 226857 },
            { id = 2102, name = "Battlegear of Glory", 280904, 280903, 280902, 280899, 280901, 280900 },
        },
        TANK = {
            { id = 1778, name = "Battlegear of Heroism", 226869, 226867, 226872, 226865, 226870, 226866, 226868, 226871 },
            { id = 2103, name = "Battleplate of Glory", 280910, 280909, 280908, 280905, 280907, 280906 },
        },
    },
}

Tiers.labels = { "T0", "T0.5", "T1" }
-- Artisan's Tier shares the set and slot, but has its own stats and recipes.
-- WoWSims Forever set ids, in shoulder, glove, leg, boot order.
local artisan = {
    [2098] = { 273906, 273905, 273904, 273907 }, -- Manaflare Regalia
    [2099] = { 273930, 273929, 273928, 273931 }, -- Grimstitch Armor
    [2100] = { 273942, 273941, 273940, 273943 }, -- Demonheart Raiment
    [2101] = { 273902, 273901, 273900, 273903 }, -- Wildstalker Armor
    [2102] = { 273946, 273945, 273944, 273947 }, -- Battlegear of Glory
    [2103] = { 273950, 273949, 273948, 273951 }, -- Battleplate of Glory
    [2104] = { 273926, 273925, 273924, 273927 }, -- Vestments of Conviction
    [2105] = { 273922, 273921, 273920, 273923 }, -- Raiments of Conviction
    [2106] = { 273910, 273909, 273908, 273911 }, -- Justice Battlegear
    [2107] = { 273914, 273913, 273912, 273915 }, -- Justice Armor
    [2108] = { 273918, 273917, 273916, 273919 }, -- Justice Battleplate
    [2109] = { 273938, 273937, 273936, 273939 }, -- The Spiritcaller
    [2110] = { 273934, 273933, 273932, 273935 }, -- The Spiritcaller's Rage
    [2111] = { 276540, 276539, 276538, 276541 }, -- The Spiritcaller's Storm
    [2112] = { 273894, 273893, 273892, 273895 }, -- Grovekeeper Raiment
    [2113] = { 273898, 273897, 273896, 273899 }, -- Grovekeeper Rage
    [2114] = { 273886, 273885, 273884, 273887 }, -- Grovekeeper Eclipse
    [2115] = { 273890, 273889, 273888, 273891 }, -- Grovekeeper Ferocity
}
local craftSlots = { 2, 4, 5, 6 }
local setOf, craftFor, raidFor = {}, {}, {}
local function index(set)
    for _, id in ipairs(set) do setOf[id] = set.id end
    for i, craftID in ipairs(artisan[set.id] or {}) do
        local raidID = set[craftSlots[i]]
        setOf[craftID], craftFor[raidID], raidFor[craftID] = set.id, craftID, raidID
    end
end
for _, sets in pairs(catalog) do
    index(sets.base)
    for key, variants in pairs(sets) do
        if key ~= "base" then index(variants[1]); index(variants[2]) end
    end
end

-- ItemSet.db2 lists representative ids, missing the role-specific T0.5 pieces.
function Tiers.SetOf(id) return setOf[id] end

function Tiers.Sets(class, role)
    local sets = catalog[class]
    local variant = sets[role] or sets.ALL
    return { sets.base, variant[1], variant[2] }
end

local function count(counts, item, delta)
    local set = item and Source.SetOf(item.id)
    if set then counts[set] = (counts[set] or 0) + delta end
end

-- Score one replacement or a whole set against the same equipped gear.
-- Only changed bonus thresholds matter. The outgoing hit (including lost
-- bonuses) frees room under the cap once for the entire swap.
local function compare(gear, changes, result)
    local before, after, diff = {}, {}, {}
    for _, e in ipairs(changes) do
        local worn = gear.worn[e.slot.inv[1]]
        if e.unclear then return end
        if not e.equipped then
            before = Rules.AddStats(before, worn and worn.stats)
            after = Rules.AddStats(after, e.item.stats)
            count(diff, worn, -1)
            count(diff, e.item, 1)
        end
    end
    for set, change in pairs(diff) do
        local n = gear.counts[set] or 0
        for _, bonus in ipairs(Source.SetBonuses(set) or {}) do
            local had, has = n >= bonus[1], n + change >= bonus[1]
            if had and not has then before = Rules.AddStats(before, bonus[2]) end
            if has and not had then after = Rules.AddStats(after, bonus[2]) end
        end
    end
    local room = Rules.HitRoom(gear.role, gear.class, { { stats = before } })
    local old, oldMain = Rules.Points(gear.role, before, gear.class, room)
    local points, main = Rules.Points(gear.role, after, gear.class, room)
    if result then
        result.points, result.stats, result.pointsRoom = points, after, room
        result.roles[1] = { role = gear.role, main = main }
        result.verdict = ns.Filter.Verdict(points, main, old, oldMain or 0)
    end
    return points - old
end

local function sources(id)
    local drops = {}
    for _, d in ipairs(Source.ByItem(id)) do
        if not d.faction or d.faction == "Both" or d.faction == UnitFactionGroup("player") then
            drops[#drops + 1] = d
        end
    end
    return drops
end

-- Add the other way to obtain the piece to the very same row. Its own item
-- link and score still belong to the crafted version.
local function attachCraft(entry, craft)
    for _, d in ipairs(craft.drops) do
        if d.craft then
            entry.craftSource, entry.crafted = d, craft
            entry.drops[#entry.drops + 1] = d
            return true
        end
    end
end

function Tiers.IsCraft(id) return raidFor[id] ~= nil end

-- In the ordinary finder only combine versions that passed its filters.
-- With raids disabled, the craft keeps its own row, level and points.
function Tiers.Group(list)
    local raids, out = {}, {}
    for _, e in ipairs(list) do
        if craftFor[e.item.id] then raids[e.item.id] = e end
    end
    if not next(raids) then return list end
    for _, e in ipairs(list) do
        local raid = raids[raidFor[e.item.id]]
        if not raid or not attachCraft(raid, e) then out[#out + 1] = e end
    end
    return out
end

local function piece(gear, set, tier, i, id)
    local slot = Rules.SLOT[(tier == 3 and raidSlots or slots)[i]]
    local worn = gear.worn[slot.inv[1]]
    local equipped = worn and worn.id == id
    local item = equipped and worn or Items.Get(id)
    Items.Request(item)
    local e = { item = item or { id = id, failed = true }, slot = slot, roles = {}, tier = Tiers.labels[tier],
        setName = set.name, drops = sources(id), equipped = equipped, pointsRole = gear.role }
    if not item or not item.loaded or not Rules.HasStats(item.stats, item.onUse) then
        if item and item.loaded and not item.otherStats then Items.Retry(item) end
        e.unclear = true
    elseif worn and not worn.loaded then
        e.unclear = true
    elseif equipped then
        local _, main = Rules.Points(gear.role, item.stats, gear.class)
        e.roles[1] = { role = gear.role, main = main }
        e.delta = 0
    else
        e.delta = compare(gear, { e }, e)
    end
    return e
end

function Tiers.List(selected, upgrades, sort)
    Rules.ReadChar()
    local _, class = UnitClass("player")
    local gear = { class = class, role = Rules.SpecOf(class).role, worn = {}, counts = {} }
    for inv = 1, 19 do
        gear.worn[inv] = Items.Worn(inv)
        count(gear.counts, gear.worn[inv], 1)
    end
    local list, totals, unknown = {}, {}, 0
    for tier, set in ipairs(Tiers.Sets(class, gear.role)) do
        local pieces, equipped = {}, 0
        for i, id in ipairs(set) do
            local e = piece(gear, set, tier, i, id)
            local craftID = craftFor[id]
            if craftID and #Source.ByItem(craftID) > 0 then
                attachCraft(e, piece(gear, set, tier, i, craftID))
            end
            pieces[i] = e
            local worn = gear.worn[e.slot.inv[1]]
            if e.equipped or (worn and worn.id == craftID) then equipped = equipped + 1 end
            if not selected or tier == selected then
                if e.unclear then unknown = unknown + 1 end
                if not upgrades or e.verdict == "UPGRADE" then list[#list + 1] = e end
            end
        end
        totals[tier] = { name = set.name, equipped = equipped, size = #set, delta = compare(gear, pieces) }
    end
    table.sort(list, ns.Filter.Compare(sort or "POINTS"))
    return list, unknown, totals
end
