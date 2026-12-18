local ns, M, item, check = ...
local Rules, Filter, Source, Settings = ns.Rules, ns.Filter, ns.Source, ns.Settings
local oldSpec, oldWorn, oldCarried = ns.CharDB().spec, M.state.worn, M.state.carried
local oldDrops, oldByItem = Source.Drops, Source.ByItem
local staff, dagger, tome, carried = 228166, 279513, 19309, 990991
local SP, INT = "ITEM_MOD_SPELL_POWER_SHORT", "ITEM_MOD_INTELLECT_SHORT"
M.items[staff] = item("Key to the Kingdom", 4, 70, 60, "INVTYPE_2HWEAPON", 2, 10,
    { [SP] = 98, [INT] = 23, ITEM_MOD_CRIT_RATING_SHORT = 14, ITEM_MOD_STAMINA_SHORT = 22, ITEM_MOD_SPIRIT_SHORT = 18 })
M.items[dagger] = item("Dream's Divide", 4, 70, 60, "INVTYPE_WEAPONMAINHAND", 2, 15,
    { [SP] = 90, [INT] = 7, ITEM_MOD_HIT_RATING_SHORT = 10 })
M.items[tome] = item("Tome of Shadow Force", 4, 65, 60, "INVTYPE_HOLDABLE", 4, 0,
    { ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT = 31, ITEM_MOD_STAMINA_SHORT = 7 })
M.items[carried] = item("Other staff", 4, 70, 60, "INVTYPE_2HWEAPON", 2, 10, { [SP] = 105 })
local drops = { { item = staff, raid = true, instance = "Raid", boss = "Test" } }
Source.Drops = function() return drops end
Source.ByItem = function() return drops end
ns.CharDB().spec = "SHADOW"
M.state.worn, M.state.carried = { [16] = dagger, [17] = tome }, nil
local function compare(better)
    local list, _, chart = Filter.Run(Filter.Options({ slot = "MAINHAND", raids = true, better = better }), "UPGRADES")
    return list[1], chart.MAINHAND
end
local function close(label, value, want)
    check(label, value and ("%.2f"):format(value), ("%.2f"):format(want))
end
local e, bar = compare(true)
check("shadow staff is an upgrade", e and e.verdict, "UPGRADE")
close("staff with spellblasting", e.points, 182.84)
close("dagger and tome, both enchanted", Rules.Points("CASTER", e.against.stats, "PRIEST"), 167.16)
close("gain after both enchants", e.delta, 15.68)
close("same gain on bar", bar.score, 15.68)
check("staff enchant", e.enchants[1].spell, 1219580)
check("dagger enchant", e.against.enchants[1].spell, 22749)
check("tome enchant", e.against.enchants[2].spell, 1219577)
check("item cache unchanged", ns.Items.Get(staff).stats.SPELLDMG, 98)
check("tome cache unchanged", ns.Items.Get(tome).stats.INT, nil)
local diff, new, old = Filter.Preview(e, e.against, "PRIEST")
check("preview includes shadow", old.stats.SPELLDMG, 151)
check("preview includes staff enchant", new.stats.SPELLDMG, 163)
check("preview focuses on crit", diff[1].key, "CRIT")
check("preview focuses on hit and spell damage", diff[2].delta * diff[3].delta, -120)
GameTooltip:SetOwner(UIParent)
ns.Enchants.Tooltip(GameTooltip, e, e.against)
check("tooltip gives all three assumptions", GameTooltip:NumLines(), 3)
check("off-hand visible", GameTooltip._lines[3]:find("+9", 1, true) ~= nil, true)
local plain = compare(false)
close("unfiltered chart", plain.chartDelta, 15.68)
check("chart reference enchanted", plain.chartAgainst.stats.INT, 16)
GetCombatRatingBonus = function(cr) return cr == 8 and 18 or 0 end
close("one percent over cap", compare(true).delta, 27.68)
GetCombatRatingBonus = function(cr) return cr == 8 and 17 or 0 end
close("exactly capped before removing dagger", compare(true).delta, 15.68)
GetCombatRatingBonus = nil

-- Emulate a client that includes actual enchants in the stats of owned links.
local read = C_Item.GetItemStats
C_Item.GetItemStats = function(link)
    local raw = read(link)
    if link:find(":2504:", 1, true) then return { [SP] = raw[SP] + 30, [INT] = 7, ITEM_MOD_HIT_RATING_SHORT = 10 } end
    if link:find(":7659:", 1, true) then return { ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT = 31, [INT] = 9 } end
    if link:find(":7662:", 1, true) then return { [SP] = raw[SP] + 65 } end
    return raw
end
M.state.worn = { [16] = dagger .. ":2504:0:0:0:0:-7", [17] = tome .. ":7659:0" }
close("no double counting on either hand", compare(true).delta, 15.68)
local original = ns.Items.Worn(16).link
check("link preserved", original:find(":2504:", 1, true) ~= nil, true)
check("suffix preserved", ns.Enchants.BaseLink(ns.Items.Get(dagger), original), "|Hitem:279513:0:0:0:0:0:-7|h[x]|h")
check("nonweapon untouched", ns.Enchants.BaseLink({ equipLoc = "INVTYPE_HEAD" }, original), original)
M.state.carried = { carried .. ":7662:0" }
local bag = compare(true)
check("bag reference", bag.against.bag, true)
close("no double counting in bags", bag.delta, 12.84)
M.state.carried = nil
Settings.Set("weaponEnchants", false)
check("disabled preserves actual enchant", ns.Items.Worn(16).stats.SPELLDMG, 120)
check("disabled preserves actual frill", ns.Items.Worn(17).stats.INT, 9)
check("disabled leaves new staff unenchanted", compare(false).stats.SPELLDMG, 98)
check("disabled hides upgrade", compare(true), nil)
C_Item.GetItemStats = read
Settings.Set("weaponEnchants", true)

local function projected(loc, class, role, sub, stats, speed)
    return ns.Enchants.Project({ loaded = true, equipLoc = loc, subClassID = sub, stats = stats or {},
        speed = speed, classesRead = true }, role, class)
end
local function spell(...)
    local p = projected(...)
    return p.enchants and p.enchants[1].spell
end
check("weapon in off hand", spell("INVTYPE_WEAPONOFFHAND", "ROGUE", "MELEE"), 23800)
check("strength proc, not a frill enchant", spell("INVTYPE_WEAPON", "WARRIOR", "MELEE", 7, { ODPS = 30 }), 20034)
check("tank shield", spell("INVTYPE_SHIELD", "WARRIOR", "TANK"), 1219581)
check("caster shield", spell("INVTYPE_SHIELD", "SHAMAN", "CASTER"), 1220623)
check("caster wand", spell("INVTYPE_RANGEDRIGHT", "PRIEST", "CASTER", 19), nil)
check("hunter scope", spell("INVTYPE_RANGEDRIGHT", "HUNTER", "RANGED", 18), 1307050)
check("healer main", spell("INVTYPE_WEAPON", "PRIEST", "HEAL"), 22750)
check("healer staff", spell("INVTYPE_2HWEAPON", "PRIEST", "HEAL"), 1248636)
check("shadow frill", spell("INVTYPE_HOLDABLE", "PRIEST", "CASTER"), 1219577)
Rules.SetWeight("PRIEST", "SHADOW", "SPI", 0.17)
check("mixed weights prefer Wisdom", spell("INVTYPE_HOLDABLE", "PRIEST", "CASTER"), 1219579)
Rules.SetWeight("PRIEST", "SHADOW", "SPI", 1)
check("spirit wins when weighted", spell("INVTYPE_HOLDABLE", "PRIEST", "CASTER"), 1219578)
Rules.SetWeight("PRIEST", "SHADOW", "SPI", nil)
Rules.SetWeight("ROGUE", "ASSA", "ODPS", 10)
local getTooltip = C_TooltipInfo.GetItemByID
C_TooltipInfo.GetItemByID = function() return { lines = { { rightText = "Tempo 1,25" } } } end
local parsed = ns.Enchants.Project({ loaded = true, id = 990995, equipLoc = "INVTYPE_WEAPONOFFHAND",
    stats = { ODPS = 40 } }, "MELEE", "ROGUE")
check("German swing speed", parsed.stats.ODPS, 44)
C_TooltipInfo.GetItemByID = getTooltip
local fast = projected("INVTYPE_WEAPON", "ROGUE", "MELEE", 15, { ODPS = 40 }, 1.25)
check("flat damage uses offhand swing time", fast.stats.ODPS, 44)
Rules.SetWeight("ROGUE", "ASSA", "ODPS", nil)
for class, specs in pairs(Rules.SPECS) do
    for _, spec in ipairs(specs) do
        M.state.class, ns.CharDB().spec = class, spec.id
        local p = projected("INVTYPE_WEAPON", class, spec.role)
        check(class .. " " .. spec.id .. " chooses one positive enchant", p.enchants and #p.enchants == 1
            and Rules.Points(spec.role, p.stats, class) > 0, true)
    end
end
Source.Drops, Source.ByItem = oldDrops, oldByItem
M.state.class, ns.CharDB().spec, M.state.worn, M.state.carried = "PRIEST", oldSpec, oldWorn, oldCarried
Rules.ReadChar()
