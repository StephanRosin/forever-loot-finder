local ADDON, ns = ...

--[[---------------------------------------------------------------------------
Items.lua -- what the client knows of an item by id. The equip location,
class and icon come at once (GetItemInfoInstant); name, link, quality,
level, required level and stats only once the item is in the client's
cache: until then it is asked for (RequestLoadItemDataByID) and
Items.OnLoaded's listeners hear when it arrives. Forever's new items the
server has not handed out to anyone yet never arrive: they stay "unknown".
-----------------------------------------------------------------------------]]
local Items = {}
ns.Items = Items

local cache, asked, listeners = {}, {}, {}

local function instant(id)
    local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not fn then return nil end
    local _, _, _, equipLoc, icon, classID, subClassID = fn(id)
    return equipLoc, icon, classID, subClassID
end

local function full(id)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not fn then return nil end
    local name, link, quality, ilvl, reqLevel = fn(id)
    return name, link, quality, ilvl, reqLevel
end

-- GetItemStats' stats, plus the "Equip:" effects it leaves out (percents: EquipStats.lua).
local function stats(link, id)
    local fn = (C_Item and C_Item.GetItemStats) or GetItemStats
    local s, other, armor = ns.Rules.Stats(fn and link and fn(link) or nil)
    return ns.Rules.AddEquipStats(s, ns.Rules.DataStats(ns.EQUIP_STATS and ns.EQUIP_STATS[id])), other, armor
end

-- A "Classes: Mage, Warlock" line -> { MAGE = true, WARLOCK = true }, nil without one.
-- Names may come coloured (|cff...Priest|r); a name that is no class is left out,
-- and a line naming none leaves the item to everyone rather than to no one.
local classPrefix, classTokens
local function classesOf(text)
    if not classPrefix then
        classPrefix = (ITEM_CLASSES_ALLOWED or "Classes: %s"):gsub("%%%d?%$?s.*$", ""):gsub("%s+$", "")
        classTokens = {}
        for _, token in ipairs(ns.Rules.CLASSES) do classTokens[token:lower()] = token end
        for _, names in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
            for token, name in pairs(names) do classTokens[name:lower()] = token end
        end
    end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_]+:", "")
        :gsub("|r", ""):gsub("\194\160", " "):gsub("^%s+", "")
    if text:sub(1, #classPrefix) ~= classPrefix then return nil end
    local set, any = {}, false
    for name in text:sub(#classPrefix + 1):gmatch("[^,]+") do
        local token = classTokens[name:gsub("^%s+", ""):gsub("%s+$", ""):lower()]
        if token then set[token], any = true, true end
    end
    return any and set or nil
end

-- A "Requires Tailoring (300)" line -> "Tailoring", 300; nil without one. The pattern comes from the
-- client's own string, so it reads every language; the line is red when not met, the colour is cut off.
local skillPattern
local function skillOf(text)
    if not skillPattern then
        local fmt = ITEM_MIN_SKILL or "Requires %s (%d)"
        -- %s / %d (also "%1$s") to \1 / \2 first, then the rest escaped: a NUL would end a Lua 5.1 pattern.
        skillPattern = "^" .. fmt:gsub("%%%d?%$?s", "\1"):gsub("%%%d?%$?d", "\2")
            :gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("\1", "(.-)"):gsub("\2", "(%%d+)") .. "$"
    end
    local name, rank = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match(skillPattern)
    if not name then return nil end
    return name, tonumber(rank)
end

-- Read class and profession requirements together with weapon speed. Only
-- items without plain stats need the effect text for scoring.
local TRIGGERS = { { "USE", "ITEM_SPELL_TRIGGER_ONUSE", "Use:" }, { "EQUIP", "ITEM_SPELL_TRIGGER_ONEQUIP", "Equip:" },
    { "PROC", "ITEM_SPELL_TRIGGER_ONPROC", "Chance on hit:" } }
local function readTooltip(item)
    if item.classesRead then return end
    local get = C_TooltipInfo and C_TooltipInfo.GetItemByID
    local ok, data = false, nil
    if get then ok, data = pcall(get, item.id) end
    local lines = ok and data and data.lines
    if not lines or not lines[1] then return end
    local classes, skill, speed
    local list = item.stats and not ns.Rules.HasStats(item.stats, item.onUse) and {} or nil
    for _, line in ipairs(lines) do
        -- The weapon damage line has the localized swing time on the right.
        local right = line.rightText
        if type(right) == "string" and not speed then
            local seconds = right:match("(%d+[.,]%d+)")
            local value = seconds and tonumber((seconds:gsub(",", ".")))
            if value and value > 0 then speed = value end
        end
        local text = line.leftText
        if type(text) == "string" then
            classes = classes or classesOf(text)
            if not skill then
                local name, rank = skillOf(text)
                if name then skill = { name = name, rank = rank } end
            end
            if list then
                for _, t in ipairs(TRIGGERS) do
                    local prefix = _G[t[2]] or t[3]
                    if text:sub(1, #prefix) == prefix then
                        list[#list + 1] = { kind = t[1], text = (text:sub(#prefix + 1):gsub("^%s+", "")) }
                        break
                    end
                end
            end
        end
    end
    if list then item.effects = list end
    item.classes, item.skill, item.speed = classes, skill, speed
    -- A title alone can arrive before the requirements. Retry on the next
    -- filter pass without scheduling more requests or list rebuilds.
    item.classesRead = lines[2] ~= nil or classes ~= nil
end

-- How long an asked-for item may take before it counts as "no data".
Items.WAIT = 10

local notify
local function request(id)
    if asked[id] then return end
    asked[id] = GetTime()
    if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    C_Timer.After(Items.WAIT, function()
        local item = cache[id]
        if item and not item.loaded then notify() end   -- its row turns from loading to no data
    end)
end

-- What the client knows at once (equip location, class, icon), nil when it
-- does not know the id at all. Cheap: the filter asks it of thousands.
function Items.Instant(id)
    local item = cache[id]
    if item then return item end
    local equipLoc, icon, classID, subClassID = instant(id)
    if not equipLoc then return nil end
    item = { id = id, equipLoc = equipLoc, icon = icon, classID = classID, subClassID = subClassID }
    cache[id] = item
    return item
end

-- Name, level and stats when the client has them (`loaded`). Not asked for
-- here (Items.Request): only what passes the cheap filters is. The tooltip's
-- effect lines are read only for items without plain stats.
function Items.Full(item)
    if not item or item.loaded then return item end
    local name, link, quality, ilvl, reqLevel = full(item.id)
    if name then
        item.name, item.link, item.quality, item.ilvl, item.reqLevel = name, link, quality, ilvl, reqLevel or 0
        item.stats, item.otherStats, item.bonusArmor = stats(link, item.id)
        ns.Rules.HandDps(item.stats, item.equipLoc)
        item.onUse = ns.Rules.AddUse(item.id, item.stats)
        item.effects = {}
        if not ns.Rules.HasStats(item.stats, item.onUse) then readTooltip(item) end
        item.loaded = true
    end
    return item
end

function Items.Get(id) return Items.Full(Items.Instant(id)) end

function Items.WeaponSpeed(item)
    local base = cache[item.id] or item
    readTooltip(base)
    return base.speed
end

function Items.ForClass(item, class)
    local required = ns.Tiers.RequiredClass(item.id)
    if required and required ~= class then return false end
    if not item.loaded then return true end
    readTooltip(item)
    return item.classes == nil or item.classes[class] == true
end

-- The character's professions by name -> rank (the names the tooltips use).
function Items.Skills()
    local ranks = {}
    if not (C_SkillInfo and C_SkillInfo.GetNumSkillLines) then return ranks end
    for i = 1, C_SkillInfo.GetNumSkillLines() do
        local info = C_SkillInfo.GetSkillLineInfo(i)
        if info and info.name and not info.isHeader then ranks[info.name] = info.rank or 0 end
    end
    return ranks
end

-- Whether the character may wear it as to professions ("Requires Tailoring (300)", Truefaith Vestments).
-- Read with the classes (Items.ForClass first).
function Items.SkillMet(item, ranks)
    local need = item.skill
    return need == nil or (ranks[need.name] or 0) >= need.rank
end

function Items.Request(item)
    if item and not item.loaded then request(item.id) end
end

-- Asked for, and the server has nothing (said so, or no answer in Items.WAIT seconds).
function Items.NoData(item)
    if item.loaded then return false end
    local at = asked[item.id]
    return item.failed == true or (at ~= nil and GetTime() - at >= Items.WAIT)
end

-- An owned item from its link (worn or in the bags), with the stats its
-- link carries (enchants); nil for an id the client does not know.
local function owned(link, invSlot)
    local id = link and tonumber(link:match("item:(%d+)"))
    if not id then return nil end
    local item = Items.Get(id)
    Items.Request(item)
    -- The worn link may carry an enchant: its stats as worn.
    if item and item.loaded then
        -- A one-hander worn in the off hand (17) counts its DPS as an off hand's.
        local clean = ns.Enchants.BaseLink(item, link)
        local worn = setmetatable({ link = link, stats = ns.Rules.HandDps((stats(clean, item.id)), item.equipLoc, invSlot == 17) },
            { __index = item })
        ns.Rules.AddUse(id, worn.stats)
        return worn
    end
    return item
end

-- What is worn in an inventory slot, nil when empty.
function Items.Worn(invSlot)
    return owned(GetInventoryItemLink and GetInventoryItemLink("player", invSlot), invSlot)
end

-- What can be worn of the bags' contents (backpack and bags), as Items.Worn gives it
-- (a one-hander's DPS as a main hand's: Filter.Options weighs it for the off hand).
function Items.InBags()
    local C, list = C_Container, {}
    if not (C and C.GetContainerNumSlots and C.GetContainerItemLink) then return list end
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, C.GetContainerNumSlots(bag) or 0 do
            local item = owned(C.GetContainerItemLink(bag, slot))
            if item and item.equipLoc and item.equipLoc ~= "" then list[#list + 1] = item end
        end
    end
    return list
end

-- A loaded item without stats read again (Forever's new crafts get them later), at most every
-- Items.RETRY seconds: each read makes the client answer, and each answer rebuilt the list.
Items.RETRY = 30
function Items.Retry(item)
    if (item.retryAt or 0) > GetTime() then return false end
    item.retryAt = GetTime() + Items.RETRY
    item.loaded, item.classesRead = nil, nil
    return true
end

function Items.OnLoaded(fn) listeners[#listeners + 1] = fn end

-- Forgets what was not loaded yet (the tests).
function Items.Reset() cache, asked = {}, {} end

-- Many items arrive in a burst: one notice for all of them, a moment later.
local pending = false
function notify()
    if pending then return end
    pending = true
    C_Timer.After(0.2, function()
        pending = false
        for _, fn in ipairs(listeners) do fn() end
    end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
-- Only answers to what we asked matter: other addons and the bags ask too.
events:SetScript("OnEvent", function(_, _, id, ok)
    local item = id and cache[id]
    if not item or not asked[id] then return end
    -- Only news rebuild the list: an item the client still cannot read answers again on
    -- every read, and every rebuild reads it (a loop of rebuilds in game).
    if ok == false then
        if not item.failed then item.failed = true; notify() end
    elseif not item.loaded then
        if Items.Full(item).loaded then notify() end
    elseif not ns.Rules.HasStats(item.stats, item.onUse) and Items.Retry(item) then
        notify()
    end
end)
