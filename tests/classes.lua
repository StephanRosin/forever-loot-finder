-- The client can return item stats before its tooltip has a Classes line.
local ns, M, check, item, ids = ...
local Source, Filter, Items = ns.Source, ns.Filter, ns.Items
local oldDrops, oldByItem = Source.Drops, Source.ByItem
local oldWorn, oldCarried = M.state.worn, M.state.carried
local raid, craft, deathmist, dreadmist = 280882, 273942, 226912, 16701
local drops = {
    { item = raid, raid = true, instance = "Hyjal Summit" },
    { item = craft, craft = true, instance = "Tailoring" },
    { item = deathmist, quest = true },
    { item = dreadmist, raid = true, instance = "Test" },
}
local byID = {}
for _, drop in ipairs(drops) do byID[drop.item] = { drop } end
Source.Drops = function() return drops end
Source.ByItem = function(id) return byID[id] end
M.state.worn, M.state.carried = {}, {}
local function shoulders(name, damage, tip)
    return item(name, 4, 60, 60, "INVTYPE_SHOULDER", 4, 1,
        { ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = damage }, { tip = tip })
end
M.items[raid] = shoulders("Demonheart Spaulders", 50)
M.items[craft] = shoulders("Demonheart Spaulders", 40)
M.items[deathmist] = shoulders("Deathmist Mantle", 30)
M.items[dreadmist] = shoulders("Dreadmist Mantle", 20)
local function find(class, text)
    local opts = Filter.Options({ slot = "SHOULDER", class = class, roles = { CASTER = true },
        raids = true, crafting = true, quests = true, better = false, now = false, text = text })
    local list, _, chart = Filter.Run(opts, "UPGRADES")
    return ids(list), chart
end
local priest, chart = find("PRIEST")
check("priest: no Demonheart raid shoulders", priest[raid], nil)
check("priest: no crafted Demonheart shoulders", priest[craft], nil)
check("priest: no Deathmist T0.5 shoulders", priest[deathmist], nil)
check("priest: unrestricted Dreadmist T0 remains", priest[dreadmist] ~= nil, true)
check("priest: best shoulder bar uses wearable gear", chart.SHOULDER and chart.SHOULDER.item.id, dreadmist)
local lock = find("WARLOCK")
check("warlock: both Demonheart variants", lock[raid] ~= nil and lock[craft] ~= nil, true)
check("warlock: Deathmist remains", lock[deathmist] ~= nil, true)
local all = find("PRIEST", "demonheart")
check("name search still spans classes", all[raid] ~= nil and all[craft] ~= nil, true)
M.state.carried = { craft }
local bags = Filter.Options({ class = "PRIEST", bags = true }).worn(ns.Rules.SLOT.SHOULDER)
check("priest: Demonheart in bags cannot raise the comparison", #bags, 0)
Items.Reset()
M.items[craft].uncached = true
check("wrong class excluded even before loading", find("PRIEST")[craft], nil)

-- Other items still get their class list from the game.
local example = 990777
local function tooltip(line)
    Items.Reset()
    M.items[example] = shoulders("Test", 10, { line })
    return Items.Get(example)
end
local restricted = tooltip("Classes:  |cnCLASS_COLOR_WARLOCK:Warlock|r")
check("named colour: other classes excluded", Items.ForClass(restricted, "PRIEST"), false)
check("named colour: warlock allowed", Items.ForClass(restricted, "WARLOCK"), true)
local shared = tooltip("  Classes: |cffaaaaaaMage|r, |cnCLASS_COLOR_WARLOCK:Warlock|r")
check("mixed colours: mage allowed", Items.ForClass(shared, "MAGE"), true)
check("mixed colours: warlock allowed", Items.ForClass(shared, "WARLOCK"), true)
check("mixed colours: priest excluded", Items.ForClass(shared, "PRIEST"), false)
local get = C_TooltipInfo.GetItemByID
local late = tooltip("Classes: Warlock")
C_TooltipInfo.GetItemByID = function() return nil end
Items.ForClass(late, "PRIEST")
C_TooltipInfo.GetItemByID = get
check("missing tooltip is retried", Items.ForClass(late, "PRIEST"), false)
local partial = tooltip("Classes:\194\160Warlock")
C_TooltipInfo.GetItemByID = function() return { lines = { { leftText = "Test" } } } end
Items.ForClass(partial, "PRIEST")
C_TooltipInfo.GetItemByID = get
check("title-only tooltip is retried", Items.ForClass(partial, "PRIEST"), false)
check("complete class list is cached", partial.classesRead, true)

for id in pairs(byID) do M.items[id] = nil end
M.items[example] = nil
M.state.worn, M.state.carried = oldWorn, oldCarried
Source.Drops, Source.ByItem = oldDrops, oldByItem
Items.Reset()
