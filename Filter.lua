local ADDON, ns = ...

--[[---------------------------------------------------------------------------
Filter.lua -- the list: every item the source knows, kept when the class can
wear it (now: at the player's level and with the armour learned), it goes
into the chosen slot, it drops where the player looks (dungeons, raids) and
it fits one of the chosen roles (Rules.ForRole).

With "better than worn" each item is compared with what is worn in that
slot (the weaker of two rings or trinkets, or the one slot the character
window asked for), per chosen role by the role's points:
  UPGRADE   more points (5 % and more) and no less of the role's own stat
  ALT       about as many (from 90 %), or more points but less of the own
            stat (less healing, more spirit: the player's call), or an
            item whose effects are no stats (a trinket's "Use:"), or one
            the client has not loaded yet
  (dropped) clearly fewer points
-----------------------------------------------------------------------------]]
local Filter = {}
ns.Filter = Filter

local Rules, Items = ns.Rules, ns.Items

-- POINTS: the role's points, best first (only with a slot picked: across slots a
-- chest always outscores a ring, so the window sorts by item level then).
Filter.SORTS = { "POINTS", "ILVL", "QUALITY", "NAME" }
function Filter.SortFor(sort, slot)
    if sort == "POINTS" and not slot then return "ILVL" end
    return sort
end
local UPGRADE_SHARE, ALT_SHARE, UPGRADE_MIN = 1.05, 0.9, 0.5

-- The points the worn item has for a role (fitting or not: a worn item is
-- compared as it is), and its own stat.
local function wornFor(role, worn, class)
    if not worn or not worn.loaded then return 0, 0 end
    if not Rules.HasStats(worn.stats, worn.onUse) then return 0, 0, true end
    -- Fitting the role or not (an excluded stat): weighed as it is.
    local points, main = Rules.Points(role, worn.stats, class)
    return points, main or 0
end

-- The weakest of the worn items with stats for a role; true third when all
-- worn are effects only (an on-use trinket: nothing is surely better).
-- With the bags (list.need = the slot's places): the need-th best of all
-- owned, what would be worn there after the best were put on.
local function weakest(role, wornList, class)
    local need = wornList.need
    -- An empty ring or trinket slot: anything fills it.
    if (wornList.empty and not need) or (need and #wornList < need) then return 0, 0, false, nil end
    local scored, unclear = {}, false
    for _, worn in ipairs(wornList) do
        local projected = ns.Enchants.Project(worn, role, class)
        local p, m, effectOnly = wornFor(role, projected, class)
        if effectOnly then unclear = true else scored[#scored + 1] = { p = p, m = m, item = projected } end
    end
    table.sort(scored, function(a, b) return a.p > b.p end)
    local pick = scored[need or #scored] or scored[#scored]
    if not pick then return 0, 0, unclear, wornList[1] end
    return pick.p, pick.m, false, pick.item
end

-- The worn item an item of `slot` is compared with for `role` (the weaker of
-- two rings or trinkets, or the one invSlot), nil when the slot is empty.
-- A two-hander replaces both hands: the worn main and off hand count as one
-- (their stats summed). Without an off hand the main hand stands alone.
local function bothHands(mainList, offList)
    local a, b = mainList[1], offList[1]
    if not (a and b) then return mainList end
    if not (a.loaded and b.loaded) then return { a } end
    local stats = {}
    for _, w in ipairs({ a, b }) do
        for k, v in pairs(w.stats or {}) do stats[k] = (stats[k] or 0) + v end
    end
    return { { id = a.id, loaded = true, hands = { a, b }, quality = a.quality, name = (a.name or "?") .. " + " .. (b.name or "?"), stats = stats } }
end
Filter.BothHands = bothHands

local function twoHanded(item, slot)
    return slot and slot.key == "MAINHAND" and item and item.equipLoc == "INVTYPE_2HWEAPON"
end

-- The worn ones alone of a list that may hold the bags' items too.
local function wornOnly(list)
    local out = { empty = list.empty }
    for _, w in ipairs(list) do if not w.bag then out[#out + 1] = w end end
    return out
end

-- What an item of `slot` is measured against: the worn (both hands for a two-hander) and,
-- with the bags, what is carried for that slot. A two-hander in the bags is no main hand on
-- its own, nor a one-hander a two-hander.
local function owned(o, item, slot)
    local list = o.worn(slot)
    local two = twoHanded(item, slot)
    local worn = wornOnly(list)
    if two then worn = bothHands(worn, wornOnly(o.worn(Rules.SLOT.OFFHAND))) end
    if not list.need then return worn end
    local out = { need = list.need }
    for _, w in ipairs(worn) do out[#out + 1] = w end
    for _, w in ipairs(list) do
        if w.bag and (slot.key ~= "MAINHAND" or (w.equipLoc == "INVTYPE_2HWEAPON") == (two or false)) then
            out[#out + 1] = w
        end
    end
    return out
end

function Filter.Against(slot, invSlot, role, class, item)
    local list = Filter.WornIn(slot, invSlot)
    if twoHanded(item, slot) then list = bothHands(list, Filter.WornIn(Rules.SLOT.OFFHAND)) end
    local _, _, _, worn = weakest(role, list, class or select(2, UnitClass("player")))
    return worn
end

-- Stat by stat what item gives over worn: { { key, delta } } in a fixed order.
local ORDER = { "STR", "AGI", "STA", "INT", "SPI", "HEAL", "SPELLDMG", "MP5", "SHIT", "SCRIT", "AP", "RAP", "FAP",
    "HIT", "RHIT", "CRIT", "RCRIT", "DEF", "DODGE", "PARRY", "BLOCK", "BLOCKVAL", "ARMOR", "DPS", "ODPS", "RDPS",
    "FIREDMG", "FROSTDMG", "SHADOWDMG", "NATUREDMG", "ARCANEDMG", "HOLYDMG" }
function Filter.Diff(item, worn)
    local a, b, list = item.stats or {}, worn and worn.stats or {}, {}
    for _, k in ipairs(ORDER) do
        local d = (a[k] or 0) - (b[k] or 0)
        if math.abs(d) >= 0.5 then list[#list + 1] = { key = k, delta = d } end
    end
    return list
end

-- Only three bars fit in the preview. For weapons, show the largest
-- contributions to the change, combining school damage as the spec does.
-- The tooltip still gives every stat separately.
function Filter.Preview(entry, worn, class)
    if not entry.enchants then return Filter.Diff(entry.item, worn), entry.item, worn end
    local role, room = entry.pointsRole, entry.pointsRoom
    local impact = {}
    local function values(stats, sign)
        for _, part in ipairs(Rules.PointParts(role, stats, class, room)) do
            impact[part[1]] = (impact[part[1]] or 0) + sign * part[2]
        end
        if Rules.Profile(class, role).main ~= "SPELLDMG" then return { stats = stats } end
        local _, main = Rules.Points(role, stats, class, room)
        local copy = { SPELLDMG = main }
        for k, v in pairs(stats) do
            if k ~= "SPELLDMG" and not Rules.SCHOOL_OF[k] then copy[k] = v end
        end
        return { stats = copy }
    end
    local new = values(entry.stats, 1)
    local old = worn and values(worn.stats, -1)
    local diff = Filter.Diff(new, old)
    table.sort(diff, function(a, b)
        local x, y = math.abs(impact[a.key] or 0), math.abs(impact[b.key] or 0)
        if x == y then return a.key < b.key end
        return x > y
    end)
    return diff, new, old
end

function Filter.Verdict(points, main, wornPoints, wornMain)
    if points > wornPoints * UPGRADE_SHARE + UPGRADE_MIN and (main == nil or main >= wornMain) then
        return "UPGRADE"
    end
    if points >= wornPoints * ALT_SHARE or points > wornPoints then return "ALT" end
    return nil
end

local RANK = { UPGRADE = 2, ALT = 1 }

-- The set pieces the character has: worn ({ [set] = { [item] = invSlot } }) and owned, worn or
-- carried ({ [set] = { [item] = true } }).
function Filter.OwnedSets()
    local worn, owned = {}, {}
    local function add(item, inv)
        local set = item and ns.Source.SetOf(item.id)
        if not set then return end
        owned[set] = owned[set] or {}
        owned[set][item.id] = true
        if inv then worn[set] = worn[set] or {}; worn[set][item.id] = inv end
    end
    for inv = 1, 19 do add(Items.Worn(inv), inv) end
    for _, item in ipairs(Items.InBags()) do add(item) end
    return { worn = worn, owned = owned }
end

-- The bonuses reached at exactly `pieces` (the step one more piece makes), as stats.
local function bonusAt(set, pieces)
    local sum
    for _, b in ipairs(ns.Source.SetBonuses(set) or {}) do
        if b[1] == pieces then sum = Rules.AddStats(sum or {}, b[2]) end
    end
    return sum
end

-- What an item's set bonus adds when it goes into slot: the step it makes with the pieces the
-- character has (worn or carried: the rest of the set is put on too), not counting what the slot
-- holds now (it comes off). shortcut: of two rings or trinkets both count as coming off.
local function setGain(sets, item, slot)
    local set = sets and slot and ns.Source.SetOf(item.id)
    if not set then return nil end
    local inSlot, have = {}, 0
    for _, inv in ipairs(slot.inv) do inSlot[inv] = true end
    for id in pairs(sets.owned[set] or {}) do
        local inv = sets.worn[set] and sets.worn[set][id]
        if id ~= item.id and not (inv and inSlot[inv]) then have = have + 1 end
    end
    return bonusAt(set, have + 1)
end

-- What a worn piece's set bonus is worth: the step lost when it comes off.
local function setLoss(sets, worn)
    local set = sets and worn and ns.Source.SetOf(worn.id)
    if not (set and sets.worn[set]) then return nil end
    local n = 0
    for _ in pairs(sets.worn[set]) do n = n + 1 end
    return bonusAt(set, n)
end
Filter.SetLoss = setLoss

local function evaluate(item, o, slot, chart)
    local stats = item.stats or {}
    -- A one-hander looked at for the off hand: its DPS as an off hand's.
    if slot == Rules.SLOT.OFFHAND then stats = Rules.AsOffHand(stats, item.equipLoc) end
    local bonus = item.loaded and setGain(o.sets, item, slot)
    stats = Rules.AddStats(stats, bonus)
    local entry = { item = item, roles = {}, slot = slot, stats = stats, setBonus = bonus }
    if not item.loaded then
        entry.unclear = true
    elseif not Rules.HasStats(stats, item.onUse) then
        entry.unclear = true
        -- Only stats no role weighs (resistances), and no effect: out.
        if item.otherStats and #(item.effects or {}) == 0 then return nil end
        local serves = Rules.EffectRoles(item.effects, GetLocale(), o.class)
        if serves then
            local any = false
            for _, role in ipairs(Rules.ROLES) do any = any or (o.roles[role] and serves[role]) or false end
            if not any then return nil end
        end
    else
        local wornHere = slot and o.worn and wornOnly(o.worn(slot))
        if wornHere and twoHanded(item, slot) then wornHere = bothHands(wornHere, wornOnly(o.worn(Rules.SLOT.OFFHAND))) end
        for _, role in ipairs(Rules.ROLES) do
            -- Warriors and paladins tank with a shield: no two-handers (bears may).
            local twoHandTank = role == "TANK" and item.equipLoc == "INVTYPE_2HWEAPON" and o.class ~= "DRUID"
            if o.roles[role] and not twoHandTank then
                local room = Rules.HitRoom(role, o.class, wornHere)
                local fits, points, main = Rules.ForRole(role, stats, o.class, room)
                -- Tanks need hit too: on request hit items count (points > 0: nothing excluded).
                local hit = role == "TANK" and o.tankHit and (stats.HIT or 0) > 0
                if hit then fits, entry.hit = fits or points > 0, stats.HIT end
                -- An enchant may improve a weapon, never make it fit another role.
                if fits then
                    local projected = ns.Enchants.Project(item, role, o.class, stats)
                    if projected.enchants then points, main = Rules.Points(role, projected.stats, o.class, room) end
                    entry.roles[#entry.roles + 1] = { role = role, points = points, main = main, room = room }
                    if not entry.points or points > entry.points then
                        entry.points, entry.pointsRole, entry.pointsRoom = points, role, room
                        entry.stats, entry.enchants = projected.enchants and projected.stats or stats, projected.enchants
                    end
                end
            end
        end
        if #entry.roles == 0 then return nil end
    end
    if not o.better and not chart then return entry end
    -- The chart can show the best upgrade without hiding weaker gear or changing
    -- the sort order. Keep its comparison separate from the list's verdict.
    local unfiltered = not o.better and entry or nil
    if o.hasItem(slot, item.id) then return unfiltered end
    if entry.unclear then
        entry.verdict = "ALT"
    else
        local wornList = owned(o, item, slot)
        -- A one-hander or off hand beside a worn two-hander: half a pair, at best an alternative.
        local halfPair = (slot.key == "MAINHAND" or slot.key == "OFFHAND") and item.equipLoc ~= "INVTYPE_2HWEAPON"
            and (wornOnly(o.worn(Rules.SLOT.MAINHAND))[1] or {}).equipLoc == "INVTYPE_2HWEAPON"
        for _, r in ipairs(entry.roles) do
            local wp, wm, wornUnclear, against = weakest(r.role, wornList, o.class)
            r.verdict = Filter.Verdict(r.points, r.main, wp, wm)
            if (wornUnclear or halfPair) and r.verdict then r.verdict = "ALT" end
            r.delta = r.points - wp
            if r.verdict and (not entry.verdict or RANK[r.verdict] > RANK[entry.verdict]) then
                entry.verdict, entry.delta, entry.against = r.verdict, r.delta, against
            end
        end
    end
    if unfiltered then
        if entry.delta and entry.delta > 0 then
            entry.chartDelta, entry.chartVerdict = entry.delta, entry.verdict
        end
        entry.chartAgainst = entry.against
        entry.verdict, entry.delta, entry.against = nil, nil, nil
        return entry
    end
    if not entry.verdict then return nil end
    if entry.verdict == "ALT" and not o.alternatives then return nil end
    return entry
end

function Filter.Compare(sort)
    return function(a, b)
        local ia, ib = a.item, b.item
        local la, lb = ia.ilvl or -1, ib.ilvl or -1
        local qa, qb = ia.quality or -1, ib.quality or -1
        local na, nb = ia.name or "", ib.name or ""
        -- What the column shows: the difference to the worn one (two-handers against both hands), else the points.
        local pa, pb = a.delta or a.points or -math.huge, b.delta or b.points or -math.huge
        if sort == "POINTS" then
            if pa ~= pb then return pa > pb end
            if la ~= lb then return la > lb end
        elseif sort == "NAME" then
            if na ~= nb then return na < nb end
        elseif sort == "QUALITY" then
            if qa ~= qb then return qa > qb end
            if la ~= lb then return la > lb end
        else
            if la ~= lb then return la > lb end
            if qa ~= qb then return qa > qb end
        end
        if na ~= nb then return na < nb end
        return ia.id < ib.id
    end
end

-- Compare each candidate with the same inventory snapshot. Even when
-- comparing a specific ring, neither of the two worn rings is a new item.
local function ownedLookup(o)
    local ids = {}
    return function(slot, id)
        if not ids[slot] then
            local set = {}
            for _, w in ipairs(Filter.WornIn(slot)) do set[w.id] = true end
            if o.bags then
                for _, w in ipairs(o.worn(slot)) do set[w.id] = true end
            end
            ids[slot] = set
        end
        return ids[slot][id]
    end
end

-- Collect winners before restricting the visible list to the chosen slot.
-- A one-hander can also compete for the off hand, with its own DPS weight.
local function chartCandidate(best, entry, compare)
    if not entry or not entry.slot then return end
    local score = entry.points
    local verdict
    if compare then
        score = entry.chartDelta or entry.delta
        verdict = entry.chartVerdict or entry.verdict
    end
    if not score or score <= 0 then return end
    local key = entry.slot.key
    local old = best[key]
    if old and score < old.score then return end
    if old and score == old.score then
        if old.verdict ~= verdict then
            if verdict ~= "UPGRADE" then return end
        elseif entry.item.id >= old.item.id then return end
    end
    best[key] = { item = entry.item, score = score, verdict = verdict }
end

-- o: class, level, roles (set), slot (key or nil), now, bestArmor, dungeons,
-- raids, better, alternatives, text, sort, worn(slot) -> list of worn items.
-- Returns the entries ({ item, drops, roles, verdict, delta, unclear }),
-- the number of unknown items and, when requested, the best item per slot
-- by upgrade delta ("UPGRADES") or absolute score ("POINTS").
function Filter.Run(o, chart)
    Rules.ReadChar()
    -- The worn items once per slot and run: every item asks them (hit room), thousands without a filter.
    local wornOf, worn = {}, o.worn
    -- Set bonuses only for the character's own items (bags: the options' own worn).
    local sets = worn and o.bags and Filter.OwnedSets() or nil
    if worn then
        o = setmetatable({ sets = sets, worn = function(slot)
            local w = wornOf[slot]
            if not w then
                w = worn(slot)
                -- A worn set piece is worth its bonus too: the step lost when it comes off.
                for i, item in ipairs(w) do
                    local loss = not item.bag and item.loaded and setLoss(sets, item)
                    if loss then w[i] = setmetatable({ stats = Rules.AddStats(item.stats, loss) }, { __index = item }) end
                end
                wornOf[slot] = w
            end
            return w
        end }, { __index = o })
    end
    if chart or o.better then o = setmetatable({ hasItem = ownedLookup(o) }, { __index = o }) end
    local list, seen, unknown = {}, {}, 0
    local text = o.text and o.text ~= "" and o.text:lower() or nil
    -- A search is global: every source, slot, class and role; only the name counts.
    local global = text ~= nil
    local best = chart and {} or nil
    local compare = chart == "UPGRADES" and not global
    local plain = global and setmetatable({ better = false }, { __index = o }) or o
    local wearLevel = o.now and o.level or nil
    local wanted = o.slot and Rules.SLOT[o.slot]
    -- "Now": quests only from their level and not handed in. Crafts stay without the profession (bought, still
    -- worn); an item whose tooltip asks for a profession to be worn needs it.
    local ranks = o.now and Items.Skills() or nil
    local function canQuest(d)
        return (d.requires or 0) <= o.level
            and not (d.questID and C_QuestLog.IsQuestFlaggedCompleted(d.questID))
    end
    local function sideOk(d) return not d.faction or d.faction == "Both" or d.faction == o.faction end
    local function questFor(d)
        return sideOk(d) and (not d.classOnly or tostring(d.classOnly):upper() == o.class)
            and not (o.now and not canQuest(d))
    end
    for _, drop in ipairs(ns.Source.Drops()) do
        local id = drop.item
        if not seen[id] then
            seen[id] = true
            local drops = {}
            for _, d in ipairs(ns.Source.ByItem(id)) do
                local wanted
                if global then
                    wanted = true
                elseif o.here then
                    wanted = ns.Source.IsHere(d, o.here) and not (d.raidQuest and not questFor(d))
                elseif d.world then
                    wanted = o.world
                elseif d.vendor then
                    wanted = o.vendors
                elseif d.craft then
                    wanted = o.crafting
                elseif d.quest and not d.raidQuest then   -- a raid's token quest counts as the raid
                    wanted = o.quests and questFor(d)
                elseif d.rep then
                    wanted = o.vendors and sideOk(d)
                else
                    local pick = d.raid and o.pickRaids or not d.raid and o.pickDungeons
                    wanted = ((d.raid and o.raids) or (not d.raid and o.dungeons))
                        and not (pick and next(pick) and not pick[d.instance])
                        and not (d.raidQuest and not questFor(d))
                end
                if wanted then drops[#drops + 1] = d end
            end
            local item = #drops > 0 and Items.Instant(id) or nil
            if #drops > 0 and not item then unknown = unknown + 1 end
            -- The cheap checks first (equip location, class, armour type), the full item only then.
            local slot = item and (not global and not chart and wanted or Rules.SlotOf(item.equipLoc, o.class)) or nil
            local visible = global or not wanted or item and Rules.InSlot(wanted, item.equipLoc, o.class)
            local keep = item ~= nil and global or slot ~= nil and Rules.InSlot(slot, item.equipLoc, o.class)
                and Rules.CanWear(o.class, item.classID, item.subClassID, item.equipLoc, wearLevel)
                and not (o.bestArmor and not Rules.IsBestArmor(o.class, item.classID, item.subClassID,
                    item.equipLoc, wearLevel))
            if keep then Items.Full(item) end
            -- Wowhead's quests also bring rewards of a quality not known when read: blue and better only.
            if keep and item.loaded and (item.quality or 0) < 3 then
                for i = #drops, 1, -1 do if drops[i].zoneQuest then table.remove(drops, i) end end
                keep = #drops > 0
            end
            keep = keep and not (not global and item.loaded and not Items.ForClass(item, o.class))
                and not (not global and o.now and item.loaded and item.reqLevel > o.level)
                and not (not global and o.now and item.loaded and not Items.SkillMet(item, ranks))
                and not (text and not (item.name and item.name:lower():find(text, 1, true)))
            if keep then Items.Request(item) end
            -- Loaded, but neither stats nor an effect: the client does not know
            -- the item yet (Forever's new crafts); it waits like an unknown one.
            if keep and item.loaded and not Rules.HasStats(item.stats, item.onUse) and not item.otherStats
                and #(item.effects or {}) == 0 then
                keep = false
                if visible then unknown = unknown + 1 end
                ns.Items.Retry(item) -- the stats may come later: read again, now and then
            end
            local entry = keep and (evaluate(item, plain, slot, compare) or global and { item = item, roles = {}, slot = slot })
            if best and keep then
                chartCandidate(best, entry, compare)
                if not global and item.equipLoc == "INVTYPE_WEAPON" and Rules.DUAL_WIELD[o.class] then
                    local off = evaluate(item, plain, Rules.SLOT.OFFHAND, compare)
                    chartCandidate(best, off, compare)
                    if wanted == Rules.SLOT.OFFHAND then entry = off end
                end
            end
            if entry and visible then
                entry.drops = drops
                list[#list + 1] = entry
            end
        end
    end
    local sortStart = debugprofilestop and debugprofilestop() or 0
    table.sort(list, Filter.Compare(global and o.sort or Filter.SortFor(o.sort, o.slot)))
    Filter.perf = { sort = (debugprofilestop and debugprofilestop() or 0) - sortStart, items = #ns.Source.Drops() }
    return list, unknown, best
end

-- The worn items of a slot (both rings, both trinkets), or of one
-- inventory slot.
function Filter.WornIn(slot, invSlot)
    local list = {}
    for _, inv in ipairs(invSlot and { invSlot } or slot.inv) do
        local worn = Items.Worn(inv)
        if worn then list[#list + 1] = worn else list.empty = true end
    end
    return list
end

-- The options for the player: own class and level, the stored filters and
-- roles; `over` replaces fields.
function Filter.Options(over)
    local S = ns.Settings.Get
    local _, class = UnitClass("player")
    local o = {
        class = class, level = UnitLevel("player") or 60, roles = ns.Settings.Roles(class),
        now = S("filterNow"), bestArmor = S("filterBestArmor"), dungeons = S("filterDungeons"),
        raids = S("filterRaids"), quests = S("filterQuests"), crafting = S("filterCrafting"), world = S("filterWorld"), vendors = S("filterVendors"), faction = UnitFactionGroup("player"), better = S("filterBetter"), alternatives = S("filterAlternatives"), tankHit = S("filterTankHit"),
        sort = S("sort"), text = "",
        bags = true,   -- "better": against what is worn and what is carried in the bags
        -- Only the bosses of the dungeon or raid the player is in.
        here = S("filterHere") and ns.Source.Here() or nil,
        pickDungeons = S("pickDungeons"), pickRaids = S("pickRaids"),
    }
    for k, v in pairs(over or {}) do o[k] = v end
    -- A character-window shortcut singles out one ring or trinket. Other
    -- slots in its chart must still use their own inventory locations.
    local function inventory(slot)
        if slot.key == o.slot then return o.invSlot end
    end
    if not o.worn and o.bags then
        -- With the bags: what is carried for the slot joins the worn (Filter.Run keeps it per slot).
        local carried
        o.worn = function(slot)
            local invSlot = inventory(slot)
            local list = Filter.WornIn(slot, invSlot)
            list.need = invSlot and 1 or #slot.inv
            carried = carried or Items.InBags()
            for _, item in ipairs(carried) do
                if item.loaded and Rules.InSlot(slot, item.equipLoc, o.class)
                    and Rules.CanWear(o.class, item.classID, item.subClassID, item.equipLoc, o.level)
                    and (item.reqLevel or 0) <= o.level and Items.ForClass(item, o.class) then
                    -- A one-hander carried for the off hand weighs its DPS as an off hand's.
                    local stats = slot.key == "OFFHAND" and Rules.AsOffHand(item.stats, item.equipLoc) or item.stats
                    list[#list + 1] = setmetatable({ bag = true, stats = stats }, { __index = item })
                end
            end
            return list
        end
    end
    o.worn = o.worn or function(slot) return Filter.WornIn(slot, inventory(slot)) end
    return o
end

-- How many upgrades and alternatives a slot has (the character window's
-- tooltip).
function Filter.Count(slotKey, invSlot)
    local list = Filter.Run(Filter.Options({ slot = slotKey, invSlot = invSlot, better = true, alternatives = true }))
    local up, alt = 0, 0
    for _, e in ipairs(list) do
        if e.verdict == "UPGRADE" then up = up + 1 else alt = alt + 1 end
    end
    return up, alt
end
