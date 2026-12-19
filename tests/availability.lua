-- AtlasLoot's Classic release phase often differs from Forever's.
return function(ns, M, check, item, ids, run)
    local S = ns.Source
    local phases = { GetForItemID = function(_, id) return id == 19050 and 3 or 5 end }
    local function kept(drops)
        local seen = {}
        for _, d in ipairs(S.Released(drops, { [3456] = true }, phases)) do seen[d.item] = d end
        return seen
    end
    local crafts = kept({
        { item = 19059, craft = true }, { item = 20539, craft = true },
        { item = 22383, craft = true }, { item = 22652, craft = true }, { item = 19684, craft = true },
    })
    check("live: Argent Shoulders", crafts[19059] ~= nil, true)
    check("live: Runed Stygian Belt", crafts[20539] ~= nil, true)
    check("live: Sageblade", crafts[22383] ~= nil, true)
    check("raid materials: Glacial Vest", crafts[22652], nil)
    check("raid materials: Bloodvine Boots", crafts[19684], nil)
    local quests = kept({
        { item = 20006, questID = 8257, journal = "Sunken Temple" },
        { item = 19288, questID = 7907, zoneQuest = true, area = 0 },
        { item = 21190, questID = 8573, zoneQuest = true, area = 1377 },
        { item = 19050, questID = 7907, zoneQuest = true, area = 3456 },
        { item = 20539, questID = 7907, raidQuest = true, raid = true },
    })
    check("live: Sunken Temple class quest", quests[20006] ~= nil, true)
    check("live: Darkmoon Beast Deck", quests[19288] ~= nil, true)
    check("unknown: war effort quest", quests[21190], nil)
    check("closed raid zone wins over live source", quests[19050], nil)
    check("raid turn-in cannot use ordinary quest exception", quests[20539], nil)
    local function vendor(id)
        return { name = "Localized", items = { { [1] = { { 1, id } } } } }
    end
    local rep = kept(S.ReadRep({ WarsongGulch = vendor(21565), ArathiBasin = vendor(20220),
        AlteracValley = vendor(21563), BroodOfNozdormu = vendor(21210), CenarionCircle = vendor(21190) }))
    check("live: Warsong Gulch", rep[21565] ~= nil, true)
    check("live: Arathi Basin", rep[20220] ~= nil, true)
    check("live: Alterac Valley", rep[21563] ~= nil, true)
    check("unknown: AQ reputation ring", rep[21210], nil)
    check("unknown: Cenarion badges", rep[21190], nil)
    local stock = S.ReadVendor()
    check("live: Pix Xizzix stock", #S.Released(stock, {}, phases), #stock)
    check("no blanket exception for vendors", kept({ { item = 19050, vendor = "Unknown" } })[19050], nil)
    local savedWorld = S.WORLD_DROPS
    S.WORLD_DROPS = { 13015 }
    local world = kept(S.ReadWorld({ items = { { [1] = { { 1, 20698 }, { 2, 13015 } } } } }))
    S.WORLD_DROPS = savedWorld
    check("live: Serathil", world[13015] ~= nil, true)
    check("unknown: Classic-only world epic", world[20698], nil)
    check("craft exception cannot unlock a different source", kept({ { item = 19050, rep = true } })[19050], nil)

    -- Exercise the normal index and both ways of finding the mantle.
    local oldPhase, oldRaids = AtlasLoot.Data.ContentPhase, S.CLASSIC_RAIDS_LIVE
    local recipes, boss = M.crafting.Tailoring.items[1][1], M.atlas.MoltenCore.items[1][2]
    AtlasLoot.Data.ContentPhase = { GetForItemID = function(_, id) if id == 19050 then return 3 end end }
    S.CLASSIC_RAIDS_LIVE = false
    recipes[#recipes + 1], boss[#boss + 1] = { 4, 23663 }, { 30, 19050 }
    M.professions[23663] = { 19050, 8, 290, 305, 334, { 14342, 7076, 12803, 14227 }, { 5, 5, 5, 2 } }
    M.items[19050] = item("Mantle of the Timbermaw", 3, 61, 56, "INVTYPE_SHOULDER", 4, 1,
        { ITEM_MOD_INTELLECT_SHORT = 13, ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 17, ITEM_MOD_CRIT_RATING_SHORT = 14 })
    S.Reset()
    S.Load()
    local found = S.ByItem(19050)
    check("mantle: only one source", #found, 1)
    check("mantle: recipe retained", found[1] and found[1].spellID, 23663)
    check("mantle: materials retained", found[1] and table.concat(found[1].counts, ","), "5,5,5,2")
    local o = { class = "PRIEST", roles = { CASTER = true }, slot = "SHOULDER", crafting = true, better = false }
    local mantle = ids(run(o))[19050]
    check("mantle: scored for Shadow", mantle and mantle.points > 0, true)
    o.better = true
    local upgrade = ids(run(o))[19050]
    check("mantle: Shadow upgrade over empty slot", upgrade and upgrade.verdict, "UPGRADE")
    o.crafting = false
    check("mantle: respects crafting toggle", ids(run(o))[19050], nil)
    o.text = "timbermaw"
    check("mantle: global search", ids(run(o))[19050] ~= nil, true)
    table.remove(recipes)
    table.remove(boss)
    M.professions[23663], M.items[19050] = nil, nil
    S.CLASSIC_RAIDS_LIVE, AtlasLoot.Data.ContentPhase = oldRaids, oldPhase
    S.Reset()
    S.Load()
end
