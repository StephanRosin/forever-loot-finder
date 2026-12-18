local _, ns = ...
local Rules, L = ns.Rules, ns.L
local Enchants = {}
ns.Enchants = Enchants

-- Forever phase 1. Keys are application spells, not the recipe or the
-- enchant ID in an item link. Values match WoWSims' db.json and Wowhead.
local weapon = {
    { spell = 22749, stats = { SPELLDMG = 30, HEAL = 30 } },
    { spell = 22750, stats = { HEAL = 55, SPELLDMG = 19 } },
    { spell = 23804, stats = { INT = 22 } },
    { spell = 23803, stats = { SPI = 22 } },
    { spell = 23799, stats = { STR = 15 } },
    { spell = 23800, stats = { AGI = 15 } },
    -- Crusader: 100 strength for 15s, 1 PPM per weapon. Approximate
    -- sustained uptime allowing for refreshes, not a rotation simulation.
    { spell = 20034, stats = { STR = 100 * (1 - math.exp(-15 / 60)) }, proc = true },
}
local twoHand = {
    { spell = 1219580, stats = { SPELLDMG = 65, HEAL = 65 } },
    { spell = 1248636, stats = { HEAL = 100, SPELLDMG = 34 } },
    { spell = 1248668, stats = { STR = 25 } },
    { spell = 27837, stats = { AGI = 25 } },
}
-- Dust to Dust (96422) offers the two single-stat frill enchants and
-- both new shield enchants. Wisdom is sold for Merchant's Favor.
local frill = {
    { spell = 1219577, stats = { INT = 9 } },
    { spell = 1219578, stats = { SPI = 12 } },
    { spell = 1219579, stats = { INT = 6, SPI = 5 } },
}
local shield = {
    { spell = 1219581, stats = { STA = 12 } },
    { spell = 1220623, stats = { CRIT = Rules.RATING_PER_PCT.CRIT } },
    { spell = 20016, stats = { SPI = 9 } },
    { spell = 13689, stats = { BLOCK = 2 * Rules.RATING_PER_PCT.BLOCK } },
    { spell = 13464, stats = { ARMOR = 30 } },
}
local scope = {
    { spell = 1307050, stats = { RCRIT = 2 * Rules.RATING_PER_PCT.CRIT } },
}
local byLocation = {
    INVTYPE_WEAPON = weapon, INVTYPE_WEAPONMAINHAND = weapon, INVTYPE_WEAPONOFFHAND = weapon,
    INVTYPE_2HWEAPON = twoHand, INVTYPE_HOLDABLE = frill, INVTYPE_SHIELD = shield,
}
local function choices(item)
    local loc, sub = item.equipLoc, item.subClassID
    if (loc == "INVTYPE_RANGED" or loc == "INVTYPE_RANGEDRIGHT") and (sub == 2 or sub == 3 or sub == 18) then
        return scope
    end
    return byLocation[loc]
end

-- Read a clean copy of an owned link. Keep suffixes, gems and every
-- other field, as well as the real hyperlink used by the game tooltip.
function Enchants.BaseLink(item, link)
    if choices(item) and ns.Settings.Get("weaponEnchants") then
        return (link:gsub("(item:%d+):%d+", "%1:0", 1))
    end
    return link
end

-- These bonuses are additive and none grants hit. Score just the bonus
-- with the active spec's weights; the combined item goes through Rules.Points.
local function best(item, stats, role, class)
    local options = choices(item)
    if not options then return end
    local weights = Rules.Profile(class, role).weights
    local pick, score = nil, 0
    local function consider(e)
        if e.proc and (class == "DRUID" or role ~= "MELEE" and role ~= "TANK") then return end
        local value = 0
        for key, amount in pairs(e.stats) do value = value + (weights[key] or 0) * amount end
        if value > score then pick, score = e, value end
    end
    for _, e in ipairs(options) do consider(e) end
    if options == twoHand then
        for _, e in ipairs(weapon) do consider(e) end
    end
    -- Striking, Impact and Sniper Scope add damage per swing, not DPS.
    if options == weapon or options == twoHand or options == scope then
        local off = item.equipLoc == "INVTYPE_WEAPONOFFHAND" or stats.ODPS
        local key = options == scope and "RDPS" or off and "ODPS" or "DPS"
        local speed = (weights[key] or 0) > 0 and ns.Items.WeaponSpeed(item)
        if speed then
            local damage = options == scope and 7 or options == twoHand and 9 or 5
            local spell = options == scope and 12460 or options == twoHand and 20030 or 20031
            consider({ spell = spell, stats = { [key] = damage / speed } })
        end
    end
    return pick
end

-- Never write assumed stats into the item cache. A staff competes with
-- two independently enchanted items, including a possible second weapon.
function Enchants.Project(item, role, class, base)
    if not role or not item or item.enchants or not item.loaded then return item end
    if not (item.hands or choices(item)) or not ns.Settings.Get("weaponEnchants") then return item end
    local stats, enchants = base or item.stats, {}
    for i, hand in ipairs(item.hands or { item }) do
        local e = best(hand, base or hand.stats, role, class)
        if e then
            stats = Rules.AddStats(stats, e.stats)
            enchants[i] = e
        end
    end
    if not next(enchants) then return item end
    return setmetatable({ stats = stats, enchants = enchants }, { __index = item })
end

local function describe(e)
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(e.spell)
    if name then name = name:match(".* %- (.+)") or name end
    local parts = {}
    for _, key in ipairs(Rules.WEIGHT_KEYS) do
        local value = e.stats[key]
        if value and not (key == "HEAL" and value == e.stats.SPELLDMG) then
            parts[#parts + 1] = ("+%s %s"):format((("%.1f"):format(value):gsub("%.0$", "")), L["STAT_" .. key])
        end
    end
    local info = table.concat(parts, ", ")
    if e.proc then info = "≈ " .. info end
    return name and name .. " (" .. info .. ")" or info
end

function Enchants.Tooltip(tooltip, entry, against)
    local function line(e, label)
        if e then tooltip:AddLine(label:format(describe(e)), 0.55, 0.85, 1, true) end
    end
    if entry and entry.enchants then line(entry.enchants[1], L.ENCHANT_NEW) end
    if not (against and against.enchants) then return end
    if against.hands then
        line(against.enchants[1], L.SLOT_MAINHAND .. " · %s")
        line(against.enchants[2], L.SLOT_OFFHAND .. " · %s")
    else
        line(against.enchants[1], L.ENCHANT_OLD)
    end
end
