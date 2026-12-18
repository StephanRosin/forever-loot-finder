local ADDON, ns = ...
local L = ns.L

--[[---------------------------------------------------------------------------
Panel.lua -- beside the finder, for the opened row: the zone's map with the
dungeon's entrance marked, and the boss as a 3D model under it (for a quest
reward: the quest and who gives it). Map and entrance come from
DungeonJournal (Source.Place); the map is drawn from the world map's tiles
(C_Map.GetMapArtLayerTextures), the model by the boss's display id
(Source.Display) or else by its npc id. Raids the journal does not know get
no map.
-----------------------------------------------------------------------------]]
local Panel = {}
ns.Panel = Panel

local WIDTH, TITLE_H, PAD = 330, 32, 12
Panel.space = WIDTH + 4
local MAP_W = WIDTH - 2 * PAD
local MODEL_H = 230
local MARKER = "Interface\\Minimap\\Dungeon"
-- Rendered profession loops (art/*.py): 40 frames of 512x384 on two sheets
-- of 4x5, played at 15 fps. Keyed by AtlasLoot's crafting table name prefix.
local ART = { "Blacksmithing", "Tailoring", "Leatherworking", "Enchanting", "Engineering" }
local ART_DIR = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Professions\\"
local ART_FPS, ART_FRAMES, ART_PER = 15, 40, 20

local panel

local function build(parent)
    local UI = ns.Window.UI
    panel = CreateFrame("Frame", nil, parent)
    panel:SetWidth(WIDTH)
    panel:SetFrameLevel(parent:GetFrameLevel() + 8)
    panel.dockBack = UI.fill(panel, "BACKGROUND", -8)
    panel.dockBack:SetAllPoints(parent.side)
    panel.dockBack:SetVertexColor(.05, .05, .065, 1)
    panel:EnableMouse(true)
    local bar = CreateFrame("Frame", nil, panel)
    bar:SetHeight(TITLE_H)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT")
    panel.bar = bar
    ns.ThemeArt.BuildWindow(panel, bar)
    panel.title = UI.Text(bar, 15, "heading")
    panel.title:SetPoint("RIGHT", bar, "RIGHT", -TITLE_H, 0)
    bar.close = UI.closeButton(bar, function() if panel.onClose then panel.onClose() end end)

    panel.location = UI.Text(panel, 11, "muted")
    panel.location:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -(TITLE_H + 8))
    panel.location:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD, -(TITLE_H + 8))
    panel.location:SetWordWrap(true)

    local map = CreateFrame("Frame", nil, panel)
    map:SetSize(MAP_W, MAP_W * 2 / 3)
    map:SetPoint("TOPLEFT", panel.location, "BOTTOMLEFT", 0, -6)
    if map.SetClipsChildren then map:SetClipsChildren(true) end
    map.back = UI.fill(map, "BACKGROUND")
    map.back:SetAllPoints()
    map.back:SetVertexColor(0, 0, 0, 0.5)
    map.edges = UI.edges(map)
    map.tiles = {}
    map.marker = map:CreateTexture(nil, "OVERLAY", nil, 2)
    map.marker:SetTexture(MARKER)
    map.marker:SetSize(26, 26)
    map.ring = map:CreateTexture(nil, "OVERLAY", nil, 1)
    map.ring:SetTexture("Interface\\Buttons\\WHITE8X8")
    map.ring:SetSize(34, 34)
    if map.ring.SetMask then map.ring:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask") end
    panel.map = map

    local art = CreateFrame("Frame", nil, panel)
    art:SetSize(MAP_W, MODEL_H)
    -- A craft's recipe source, under its skill.
    panel.recipe = UI.Text(panel, 11, "text")
    panel.recipe:SetPoint("TOPLEFT", panel.location, "BOTTOMLEFT", 0, -6)
    panel.recipe:SetPoint("TOPRIGHT", panel.location, "BOTTOMRIGHT", 0, -6)
    panel.recipe:SetWordWrap(true)
    art:SetPoint("TOP", panel.recipe, "BOTTOM", 0, -8)
    -- Both sheets stay loaded side by side and only their alpha flips:
    -- SetTexture to the other file each loop showed a black frame while it loaded.
    art.sheets = {}
    for i = 1, 2 do
        art.sheets[i] = art:CreateTexture(nil, "ARTWORK")
        art.sheets[i]:SetAllPoints()
    end
    art.edges = UI.edges(art)
    art:SetScript("OnUpdate", function(self, elapsed)
        self.t = (self.t or 0) + elapsed
        local f = math.floor(self.t * ART_FPS) % ART_FRAMES
        if f == self.frame then return end
        self.frame = f
        local sheet, k = math.floor(f / ART_PER) + 1, f % ART_PER
        local u, v = (k % 4) * 0.25, math.floor(k / 4) * 0.1875
        for i, tex in ipairs(self.sheets) do
            tex:SetAlpha(i == sheet and 1 or 0)
            if i == sheet then tex:SetTexCoord(u, u + 0.25, v, v + 0.1875) end
        end
    end)
    art:Hide()
    panel.art = art

    panel.entrance = UI.Text(panel, 11, "text")
    panel.entrance:SetPoint("TOPLEFT", map, "BOTTOMLEFT", 0, -6)
    panel.entrance:SetPoint("TOPRIGHT", map, "BOTTOMRIGHT", 0, -6)
    panel.entrance:SetWordWrap(true)

    panel.who = UI.Text(panel, 14, "title")
    panel.who:SetPoint("TOPLEFT", panel.entrance, "BOTTOMLEFT", 0, -12)
    panel.who:SetPoint("TOPRIGHT", panel.entrance, "BOTTOMRIGHT", 0, -12)
    panel.whoDetail = UI.Text(panel, 11, "muted")
    panel.whoDetail:SetPoint("TOPLEFT", panel.who, "BOTTOMLEFT", 0, -3)
    panel.whoDetail:SetPoint("TOPRIGHT", panel.who, "BOTTOMRIGHT", 0, -3)
    panel.whoDetail:SetWordWrap(true)

    -- "Track recipe": Blizzard's recipe tracking, shown by its objective tracker
    -- and by Forever Quest Log (the crafted item as heading, reagents as objectives).
    panel.track = UI.Chip(panel, function() return L.TRACK_RECIPE end,
        function() return Panel.IsTracked(panel.spellID) end,
        function(on) C_TradeSkillUI.SetRecipeTracked(panel.spellID, on, false) end)
    panel.track:Hide()

    -- A craft's reagents: a table (count and name, price each, line total), the sum, hints.
    local mats = CreateFrame("Frame", nil, panel)
    mats.rows = {}
    mats.headName, mats.headEach, mats.headSum = UI.Text(mats, 10, "muted"), UI.Text(mats, 10, "muted"), UI.Text(mats, 10, "muted")
    mats.rule = UI.fill(mats, "ARTWORK")
    mats.rule:SetHeight(1)
    mats.totalLabel, mats.total = UI.Text(mats, 13, "title"), UI.Text(mats, 13, "title")
    mats.age = UI.Text(mats, 11, "muted")
    mats.hints = {}
    for i = 1, 2 do
        mats.hints[i] = UI.Text(mats, 11, "accent")
        mats.hints[i]:SetWordWrap(true)
    end
    mats.add = UI.Chip(mats, function() return mats.action or "" end, function() return false end, nil, { dot = true })
    mats.add:SetScript("OnClick", function()
        if mats.drop then ns.Shopping.AddMissing(mats.drop) end
    end)
    mats:Hide()
    panel.mats = mats

    panel.model = CreateFrame("PlayerModel", nil, panel)
    panel.model:SetPoint("TOPLEFT", panel.whoDetail, "BOTTOMLEFT", 0, -6)
    panel.model:SetPoint("TOPRIGHT", panel.whoDetail, "BOTTOMRIGHT", 0, -6)
    panel.model:SetHeight(MODEL_H)
    -- Drag to turn the boss around.
    panel.model:EnableMouse(true)
    panel.model:SetScript("OnMouseDown", function(self) self.turning = GetCursorPosition() end)
    panel.model:SetScript("OnMouseUp", function(self) self.turning = nil end)
    panel.model:SetScript("OnUpdate", function(self)
        if not self.turning then return end
        local x = GetCursorPosition()
        self.facing = (self.facing or 0) + (x - self.turning) * 0.02
        self.turning = x
        self:SetFacing(self.facing)
    end)
    Panel.Restyle()
end

-- The world map's tiles of mapID; false when the client has none.
local function drawMap(mapID)
    local map = panel.map
    local ok, layers = pcall(C_Map.GetMapArtLayers, mapID)
    local ok2, textures = pcall(C_Map.GetMapArtLayerTextures, mapID, 1)
    local layer = ok and type(layers) == "table" and layers[1]
    if not (layer and ok2 and type(textures) == "table" and #textures > 0) then return false end
    local scale = MAP_W / layer.layerWidth
    local cols = math.ceil(layer.layerWidth / layer.tileWidth)
    local tw, th = layer.tileWidth * scale, layer.tileHeight * scale
    for i, file in ipairs(textures) do
        local t = map.tiles[i] or map:CreateTexture(nil, "ARTWORK")
        map.tiles[i] = t
        t:SetTexture(file)
        t:SetSize(tw, th)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", map, "TOPLEFT", ((i - 1) % cols) * tw, -math.floor((i - 1) / cols) * th)
        t:Show()
    end
    for i = #textures + 1, #map.tiles do map.tiles[i]:Hide() end
    map:SetHeight(layer.layerHeight * scale)
    return true
end

local function showMap(place)
    local map = panel.map
    local e = place and place.entrance
    local drawn = e and e.mapID and C_Map and drawMap(e.mapID)
    if not drawn then
        for _, t in ipairs(map.tiles) do t:Hide() end
        map:SetHeight(MAP_W * 2 / 3)
    end
    map.marker:SetShown(drawn == true)
    map.ring:SetShown(drawn == true)
    map:SetShown(drawn == true)
    if drawn then
        local x, y = e.x * MAP_W, -e.y * map:GetHeight()
        map.marker:ClearAllPoints()
        map.marker:SetPoint("CENTER", map, "TOPLEFT", x, y)
        map.ring:ClearAllPoints()
        map.ring:SetPoint("CENTER", map, "TOPLEFT", x, y)
    end
    panel.entrance:ClearAllPoints()
    local above = drawn and map or panel.location
    panel.entrance:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -6)
    panel.entrance:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, -6)
    panel.entrance:SetText(e and (e.detail or e.label) or "")
end

-- The drop to show: the first the journal can place, else the first.
local function pick(entry)
    for _, d in ipairs(entry.drops) do
        local place = ns.Source.Place(d)
        if place and place.entrance then return d, place end
    end
    return entry.drops[1], ns.Source.Place(entry.drops[1])
end

-- Where the recipe comes from: "Recipe: vendor Qia (Winterspring) · ...", the trainer when the craft
-- has no recipe item (AtlasLoot's recipe table, ours for Forever's new ones), nil when nothing is known.
-- A recipe the player has learned: a green check instead.
function Panel.RecipeText(spellID, made)
    if not spellID then return nil end
    if C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(spellID) then
        return "|TInterface\\Buttons\\UI-CheckBox-Check:16:16:0:-1|t |cff33dd33" .. L.RECIPE_KNOWN .. "|r"
    end
    local data = AtlasLoot and AtlasLoot.Data and AtlasLoot.Data.Recipe
    if not data then return nil end
    local recipe = data.GetRecipeForSpell(spellID) or ns.RECIPE_FOR_ITEM[made]
    if not recipe then return L.RECIPE:format(L.RECIPE_TRAINER) end
    local parts = {}
    -- Vendors carry their faction (1 Alliance, 2 Horde, 3 both): only the player's, at most two named.
    local mine = UnitFactionGroup("player") == "Horde" and 2 or 1
    local vendors = 0
    for _, s in ipairs(ns.RECIPE_SOURCES[recipe] or {}) do
        local kind, name, zone, faction = s[1], s[2], s[3], s[4]
        zone = zone > 0 and C_Map.GetAreaInfo and C_Map.GetAreaInfo(zone) or nil
        if zone == "" then zone = nil end
        local skip = kind == "VENDOR" and faction and faction ~= 3 and faction ~= mine
        if kind == "VENDOR" and not skip then
            vendors = vendors + 1
            skip = vendors > 2
        end
        local text
        if kind == "QUEST" then
            text = L.RECIPE_QUEST:format(name)
        elseif name ~= "" then
            text = (kind == "VENDOR" and L.RECIPE_VENDOR or L.RECIPE_DROP):format(name)
            if zone then text = text .. " (" .. zone .. ")" end
        elseif kind == "VENDOR" then
            text = zone and L.RECIPE_VENDORS_IN:format(zone) or L.RECIPE_VENDORS
        else
            text = zone and L.RECIPE_DROP_IN:format(zone) or L.RECIPE_WORLD
        end
        if not skip then parts[#parts + 1] = text end
    end
    if vendors > 2 then parts[#parts + 1] = L.RECIPE_MORE:format(vendors - 2) end
    if #parts == 0 then return nil end
    return L.RECIPE:format(table.concat(parts, " · "))
end

-- Keep the source readable after a drag or on a narrow display. If neither
-- edge has room, cover only the illustration until the detail is closed.
function Panel.Reposition()
    if not panel or not panel.parent then return end
    local parent = panel.parent
    local right, left = parent:GetRight(), parent:GetLeft()
    local room = UIParent:GetWidth() / parent:GetScale()
    local outside = not right or room - right >= Panel.space
    local dock = not parent.narrow and parent.side:IsShown()
        and (parent.insetSource or not outside and (not left or left < Panel.space))
    panel:ClearAllPoints()
    panel.dockBack:SetShown(dock)
    local margin = dock and (parent.side:GetWidth() - WIDTH) / 2 or 0
    panel:SetHitRectInsets(-margin, -margin, 0, 0)
    panel.model:SetHeight(parent.narrow and 177 or MODEL_H)
    if parent.narrow then
        -- Leave the filters, the slot controls and the comparison in place.
        panel:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -8, -132)
        panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -8, 26)
    elseif dock then
        panel:SetPoint("TOP", parent.side, "TOP", 0, 0)
        panel:SetPoint("BOTTOM", parent.side, "BOTTOM", 0, 0)
    elseif not outside and left and left >= Panel.space then
        panel:SetPoint("TOPRIGHT", parent, "TOPLEFT", -4, 0)
        panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMLEFT", -4, 0)
    else
        panel:SetPoint("TOPLEFT", parent, "TOPRIGHT", 4, 0)
        panel:SetPoint("BOTTOMLEFT", parent, "BOTTOMRIGHT", 4, 0)
    end
end

-- Shows the panel beside parent for entry (nil hides it); onClose: its ×.
function Panel.Show(parent, entry, onClose)
    if not entry then
        if panel then panel:Hide() end
        return
    end
    if not panel then build(parent) end
    panel.onClose, panel.entry, panel.parent = onClose, entry, parent
    Panel.Reposition()
    local drop, place = pick(entry)
    panel.title:SetText(place and place.name or drop.world and L.WORLD_DROP or drop.instance)
    panel.location:SetText(place and place.location or drop.world and L.WORLD_WHERE or drop.rep and L.REP_WHERE or drop.quest and not drop.raid and L.QUEST or (drop.raid and L.RAID or L.DUNGEON))
    showMap(place)
    local model = panel.model
    panel.who:ClearAllPoints()
    local craft = drop.craft and drop
    local rows, missing, pending
    if craft then rows, missing, pending = ns.Shopping.Materials(craft) end
    -- Leave enough height for the material rows, prices and two lines of hints.
    local artName = drop.craft and #rows <= 4 and Panel.ArtFor(drop.prof)
    local art = panel.art
    local height = parent.narrow and 150 or MODEL_H
    local width = MAP_W * height / MODEL_H
    art:SetSize(width, height)
    if artName and artName ~= art.name then
        for i, tex in ipairs(art.sheets) do tex:SetTexture(ART_DIR .. artName .. "_" .. i .. ".png") end
    end
    art.name, art.frame, art.t = artName, nil, 0
    art:SetShown(not not artName)
    local above = artName and art or drop.craft and panel.recipe or (drop.world or drop.rep) and panel.location or panel.entrance
    local margin = artName and (MAP_W - width) / 2 or 0
    panel.who:SetPoint("TOPLEFT", above, "BOTTOMLEFT", -margin, -12)
    panel.who:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", margin, -12)
    panel.track:ClearAllPoints()
    panel.track:SetPoint("RIGHT", panel.who, "RIGHT", 0, 0)
    local recipe = craft and Panel.RecipeText(craft.spellID, craft.item)
    if craft and ns.Tiers.IsCraft(craft.item) and entry.slot then
        local key = entry.slot.key
        local unlock = key == "LEGS" and L.TIERS_LEGS or L.TIERS_SPECIALTY:format(L["SLOT_" .. key])
        recipe = recipe and (recipe .. "\n" .. unlock) or unlock
    end
    panel.recipe:SetText(recipe or "")
    panel.recipe:SetShown(recipe ~= nil)
    panel.mats:ClearAllPoints()
    panel.mats:SetPoint("TOPLEFT", panel.who, "BOTTOMLEFT", 0, -12)
    panel.mats:SetPoint("TOPRIGHT", panel.who, "BOTTOMRIGHT", 0, -12)
    panel.mats:SetShown(craft and true or false)
    panel.mats.drop = craft
    if craft then Panel.ShowMats(rows, missing, pending) end
    panel.spellID = craft and craft.spellID
    panel.track:SetShown(Panel.CanTrack(panel.spellID))
    ns.Window.UI.paintChip(panel.track)
    if drop.craft then
        panel.title:SetText(drop.instance)
        panel.location:SetText(L.CRAFT_SKILL:format(drop.skill or 0))
        panel.entrance:SetText("")
        panel.who:SetText(L.REAGENTS)
        panel.whoDetail:SetText("")
        model:Hide()
    elseif drop.world then
        -- No one to kill for it: what it costs in the auction house (every item of the last scan is kept).
        panel.entrance:SetText("")
        local price, at = ns.Prices.Get(drop.item)
        panel.who:SetText(price and L.AH_PRICE:format(ns.Prices.Money(price)) or L.AH_NONE)
        panel.whoDetail:SetText(price and at and L.MATS_AGE:format(ns.Prices.Age(at)) or "")
        model:Hide()
    elseif drop.rep then
        -- A faction's or battleground's goods: the standing or kind AtlasLoot lists them under.
        panel.entrance:SetText("")
        panel.who:SetText(drop.standing or "")
        panel.whoDetail:SetText("")
        model:Hide()
    elseif drop.vendor then
        panel.who:SetText(L.VENDOR_NAME:format(drop.vendor))
        local info = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(drop.currency)
        panel.whoDetail:SetText(L.VENDOR_COST:format(drop.cost, info and info.name or ""))
        model:Hide()
    elseif drop.quest then
        panel.who:SetText(L.QUEST_NAME:format(drop.quest))
        panel.whoDetail:SetText(drop.giver and L.QUEST_GIVER:format(drop.giver) or "")
        model:Hide()
    else
        panel.who:SetText(drop.boss)
        local rate = drop.rate and L.DROP_RATE:format(ns.Window.RateLabel(drop.rate, drop.chest)) or ""
        panel.whoDetail:SetText(drop.chest and (L.RAID_CHEST:format(drop.chest) .. "\n" .. rate) or rate)
        local display = ns.Source.Display(drop.npcID)
        model:Show()
        if model.ClearModel then model:ClearModel() end
        if display then
            model:SetDisplayInfo(display)
        elseif drop.npcID then
            model:SetCreature(drop.npcID)
        else
            model:Hide()
        end
        model.facing = 0
        model:SetFacing(0)
    end
    panel:Show()
end

-- Tracking needs the client's recipe tracker and the craft's recipe spell.
function Panel.CanTrack(spellID)
    return spellID ~= nil and C_TradeSkillUI ~= nil and C_TradeSkillUI.SetRecipeTracked ~= nil
        and C_TradeSkillUI.IsRecipeTracked ~= nil
end

function Panel.IsTracked(spellID)
    return Panel.CanTrack(spellID) and C_TradeSkillUI.IsRecipeTracked(spellID, false) or false
end

-- The art for an AtlasLoot crafting table ("TailoringBC" -> "Tailoring"), or nil.
function Panel.ArtFor(key)
    for _, name in ipairs(ART) do
        if type(key) == "string" and key:sub(1, #name) == name then return name end
    end
end

function Panel.Restyle()
    if not panel then return end
    local UI = ns.Window.UI
    ns.ThemeArt.StyleWindow(panel, panel.bar)
    panel.title:ClearAllPoints()
    panel.title:SetPoint("LEFT", panel.bar, "LEFT", ns.ThemeArt.TextStart(TITLE_H) or PAD, 0)
    panel.title:SetPoint("RIGHT", panel.bar, "RIGHT", -TITLE_H, 0)
    UI.paintEdges(panel.map.edges, UI.colour("muted"), 0.45)
    UI.paintEdges(panel.art.edges, UI.colour("muted"), 0.45)
    local c = UI.colour("muted")
    panel.mats.rule:SetVertexColor(c[1], c[2], c[3], 0.5)
    local a = UI.colour("accent")
    panel.map.ring:SetVertexColor(a[1], a[2], a[3], 0.55)
end

local MATS_ROW, MATS_EACH, MATS_SUM = 30, 76, 0   -- row height; right edges of the price columns

local function matsRow(mats, i)
    local UI = ns.Window.UI
    local row = mats.rows[i]
    if row then return row end
    row = { name = UI.Text(mats, 11, "text"), each = UI.Text(mats, 11, "muted"), sum = UI.Text(mats, 11, "text") }
    row.stock = UI.Text(mats, 10, "muted")
    local y = -(16 + (i - 1) * MATS_ROW)
    row.stock:SetPoint("TOPLEFT", mats, "TOPLEFT", 0, y - 13)
    row.stock:SetPoint("TOPRIGHT", mats, "TOPRIGHT", -MATS_EACH, y - 13)
    row.name:SetPoint("TOPLEFT", mats, "TOPLEFT", 0, y)
    row.name:SetPoint("TOPRIGHT", mats, "TOPRIGHT", -(MATS_EACH + 56), y)
    row.each:SetPoint("TOPRIGHT", mats, "TOPRIGHT", -MATS_EACH, y)
    row.sum:SetPoint("TOPRIGHT", mats, "TOPRIGHT", -MATS_SUM, y)
    row.each:SetJustifyH("RIGHT")
    row.sum:SetJustifyH("RIGHT")
    -- The whole row is the item: its tooltip, shift-click links it (or searches it in the open auction house).
    local hit = CreateFrame("Button", nil, mats)
    hit:SetPoint("TOPLEFT", mats, "TOPLEFT", 0, y + 2)
    hit:SetPoint("TOPRIGHT", mats, "TOPRIGHT", 0, y + 2)
    hit:SetHeight(MATS_ROW)
    hit:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:" .. self.id)
        GameTooltip:Show()
    end)
    hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hit:SetScript("OnClick", function(self)
        local link = C_Item and C_Item.GetItemInfo and select(2, C_Item.GetItemInfo(self.id))
        if link and IsModifiedClick and IsModifiedClick("CHATLINK") and HandleModifiedItemClick then
            HandleModifiedItemClick(link)
        end
    end)
    row.hit = hit
    mats.rows[i] = row
    return row
end

-- The reagents table of a craft, its sum and what to do about missing or old prices.
function Panel.ShowMats(rows, missing, pending)
    local mats, P = panel.mats, ns.Prices
    mats.headName:SetPoint("TOPLEFT", mats, "TOPLEFT", 0, 0)
    mats.headEach:SetPoint("TOPRIGHT", mats, "TOPRIGHT", -MATS_EACH, 0)
    mats.headSum:SetPoint("TOPRIGHT", mats, "TOPRIGHT", -MATS_SUM, 0)
    mats.headEach:SetText(L.MATS_EACH)
    mats.headSum:SetText(L.MATS_LINE)
    mats.headName:SetText(L.MATS_HAVE)
    for i, mat in ipairs(rows) do
        local id = mat.id
        local row = matsRow(mats, i)
        local name = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)
        if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        local n, price = mat.need, P.Get(id)
        row.name:SetText(("%d× %s"):format(n, name or ("#" .. id)))
        row.hit.id = id
        row.each:SetText(price and P.Money(price) or "–")
        row.sum:SetText(mat.left == 0 and "–" or price and P.Money(price * mat.left) or "–")
        local status = mat.left == 0 and L.MATS_OK or mat.left == 1 and L.MATS_ONE or L.MATS_LEFT:format(mat.left)
        row.stock:SetText(("%d / %d  ·  %s"):format(mat.have, n, status))
        for _, fs in pairs(row) do fs:Show() end
    end
    for i = #rows + 1, #mats.rows do
        for _, fs in pairs(mats.rows[i]) do fs:Hide() end
    end
    local y = -(16 + #rows * MATS_ROW + 2)
    mats.rule:SetPoint("TOPLEFT", mats, "TOPLEFT", 0, y)
    mats.rule:SetPoint("TOPRIGHT", mats, "TOPRIGHT", 0, y)
    local ids, amounts = {}, {}
    for i, mat in ipairs(missing) do ids[i], amounts[i] = mat.id, mat.left end
    local sum, all, at = P.Total(ids, amounts)
    mats.totalLabel:SetPoint("TOPLEFT", mats, "TOPLEFT", 0, y - 6)
    mats.total:SetPoint("TOPRIGHT", mats, "TOPRIGHT", -MATS_SUM, y - 6)
    local ready = #missing == 0 and #rows > 0
    mats.totalLabel:SetText(ready and L.MATS_READY or L.MATS_COST)
    mats.total:SetText(ready and "" or sum > 0 and P.Money(sum) or "–")
    mats.action = pending and L.MATS_ADD or L.MATS_LISTED
    mats.add:Relabel()
    mats.add:SetPoint("TOPLEFT", mats, "TOPLEFT", 0, y - 42)
    mats.add:SetShown(#missing > 0)
    mats.add:SetEnabled(pending)
    ns.Window.UI.paintChip(mats.add)
    ns.Window.UI.paintText(mats.add.text, pending and "accent" or "muted")
    mats.add:SetAlpha(pending and 1 or 0.7)
    mats.age:SetPoint("TOPRIGHT", mats.total, "BOTTOMRIGHT", 0, -3)
    mats.age:SetText(at and L.MATS_AGE:format(P.Age(at)) or "")
    local hints = {}
    if sum == 0 and #missing > 0 then hints[#hints + 1] = L.MATS_NONE
    elseif not all then hints[#hints + 1] = L.MATS_SOME end
    if at and time() - at >= 2 * 86400 then hints[#hints + 1] = L.MATS_OLD end
    local above = mats.add
    for i, fs in ipairs(mats.hints) do
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -8)
        fs:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, -8)
        fs:SetText(hints[i] or "")
        above = fs
    end
    mats:SetHeight(-y + 72)
end

ns.Shopping.OnChange(function()
    if panel and panel:IsShown() and panel.mats.drop then
        Panel.ShowMats(ns.Shopping.Materials(panel.mats.drop))
    end
end)

-- Shown again with what it shows (new prices).
function Panel.Refresh()
    if panel and panel:IsShown() and panel.entry then Panel.Show(panel.parent, panel.entry, panel.onClose) end
end

function Panel.IsShown() return panel ~= nil and panel:IsShown() end
function Panel.Frame() return panel end
