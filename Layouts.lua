local ADDON, ns = ...
local L, Settings, Filter = ns.L, ns.Settings, ns.Filter
local Layouts = {}
ns.Layouts = Layouts

-- The same list, tabs and input controls in every layout. Only the extra
-- column, chart and shortcuts belong to the layouts themselves.
local SIDE, HEIGHT, CHART = 370, 724, 68
local ART = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Layouts\\"
local ORDER = { "COMPACT", "SHADOW", "ATLAS", "PRISM" }
local styles = {
    SHADOW = true,
    ATLAS = { art = "Atlas", height = 260, accent = { 1, .82, .51 },
        base = { .065, .18, .19 }, card = { .09, .235, .24 }, active = { .14, .32, .32 } },
    PRISM = { art = "Prism", height = 170, accent = { .4, .96, .84 },
        base = { .043, .075, .098 }, card = { .071, .12, .145 }, active = { .06, .21, .215 } },
}
local white, dim, green, red = { .95, .95, .99 }, { .75, .77, .82 }, { .43, .96, .71 }, { 1, .56, .48 }
local sources = {
    { "filterDungeons", "FILTER_DUNGEONS", 69, 70 },
    { "filterRaids", "FILTER_RAIDS", 206, 48 },
    { "filterQuests", "FILTER_QUESTS", 183, 133 },
    { "filterCrafting", "FILTER_CRAFTING", 259, 199 },
    { "filterWorld", "FILTER_WORLD", 315, 94 },
    { "filterVendors", "FILTER_VENDORS", 103, 185 },
}

-- Each portrait occupies the upper 256 x 384 pixels of a 256 x 512 texture.
-- Preserve the face proportions when longer spec names need a second row.
local function showPortrait(f, class)
    local spec = ns.Rules.SpecOf(class)
    local art = f.side.art
    local file = ART .. "Portraits\\" .. class .. "_" .. spec.id .. ".png"
    if f.side.portrait ~= file then
        f.side.portrait = file
        art:SetTexture(file)
    end
    local aspect = art:GetWidth() / art:GetHeight()
    local dx = math.max(0, (1 - 1.5 * aspect) / 2)
    local dy = math.max(0, (.75 - .5 / aspect) / 2)
    art:SetTexCoord(dx, 1 - dx, dy, .75 - dy)
    f.side.spec:SetText(L[ns.Rules.SpecLabelKey(class, spec)])
    f.side.spec:SetTextColor(unpack(f.style.accent))
end

local function shadowStyle()
    local accent = ns.Themes.Accent()
    local bg = ns.ThemeArt.CardColour()
    local active = {}
    for i = 1, 3 do active[i] = .76 * bg[i] + .24 * accent[i] end
    return { height = 410, accent = accent, base = bg, card = bg, active = active }
end

local function place(region, parent, x, y)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
end

local function tint(tex, rgb, alpha)
    tex:SetVertexColor(rgb[1], rgb[2], rgb[3], alpha or 1)
end

local function label(parent, size, x, y, width, align)
    local fs = ns.Window.UI.Text(parent, size, "text", false)
    fs:SetWidth(width)
    fs:SetJustifyH(align or "LEFT")
    place(fs, parent, x, y)
    fs:SetTextColor(unpack(white))
    return fs
end

local function button(parent, width, height, click)
    local ui = ns.Window.UI
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, height)
    b.fill = ui.fill(b, "BACKGROUND")
    b.fill:SetAllPoints()
    b.edges = ui.edges(b)
    b.text = ui.Text(b, 12, "text", false)
    b.text:SetPoint("CENTER")
    b.text:SetWidth(width - 6)
    b.text:SetJustifyH("CENTER")
    local hover = ui.fill(b, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetVertexColor(1, 1, 1, .14)
    b:SetScript("OnClick", click)
    return b
end

local function paint(b, text, color, on)
    b.text:SetText(text)
    b.text:SetShadowOffset(0, 0)
    local ink = on and { .07, .09, .13 } or color
    b.text:SetTextColor(unpack(ink))
    tint(b.fill, on and color or { .06, .09, .115 }, on and 1 or .96)
    ns.Window.UI.paintEdges(b.edges, color, on and 1 or .6)
end

local function buildMenu(f)
    local menu = CreateFrame("Frame", nil, f)
    f.layoutMenu = menu
    menu:SetFrameStrata("DIALOG")
    menu:SetSize(158, 120)
    menu:EnableMouse(true)
    menu:Hide()
    menu.items = {}
    local back = ns.Window.UI.fill(menu)
    back:SetAllPoints()
    back:SetVertexColor(.04, .05, .06, 1)
    for i, key in ipairs(ORDER) do
        local b = button(menu, 150, 26, function()
            menu:Hide()
            Settings.Set("layout", key)
        end)
        place(b, menu, 4, 4 + (i - 1) * 29)
        menu.items[key] = b
    end
    local toggle = ns.Window.UI.Chip(f.bar, function()
        return L.LAYOUT .. " · " .. L["LAYOUT_" .. f.layout]
    end, function() return false end, nil, { menu = true })
    toggle:SetPoint("LEFT", f.title, "RIGHT", 16, 0)
    toggle:SetScript("OnClick", function()
        f.classMenu:Hide()
        f.pickMenu:Hide()
        menu:SetShown(not menu:IsShown())
    end)
    menu:SetPoint("TOPLEFT", toggle, "BOTTOMLEFT", 0, -3)
    f.layoutToggle = toggle
    f.instances = button(f.lootControls, 164, 22, function() ns.DungeonUI.Toggle() end)
    f.allSlots = button(f.lootControls, 105, 20, function()
        f.view.slot, f.view.invSlot = nil, nil
        ns.Window.Relayout()
    end)
    f.allSlots:SetPoint("LEFT", f.slotName, "RIGHT", 12, 0)
end

-- A pin is a shortcut for the existing source chips. Preserve instance
-- selections and commit the change in one update, not six filter passes.
local function isolate(index)
    local active = true
    for i, src in ipairs(sources) do
        if Settings.Get(src[1]) ~= (index == i) then active = false end
    end
    local db = ns.AccountDB()
    for i, src in ipairs(sources) do
        db[src[1]] = Settings.Stored(src[1], not index or active or i == index)
    end
    db.filterHere = nil
    Settings.Changed("filterSources")
end

local function buildAtlas(f)
    local map = CreateFrame("Frame", nil, f.side)
    f.side.map = map
    map:SetAllPoints(f.side.art)
    map.pins = {}
    for i, src in ipairs(sources) do
        local pin = button(map, 90, 23, function() isolate(i) end)
        pin:SetPoint("CENTER", map, "TOPLEFT", src[3], -src[4] - 10)
        pin:SetHitRectInsets(0, 0, -29, 0)
        local marker = pin:CreateTexture(nil, "ARTWORK")
        marker:SetTexture(ART .. "Pins.png")
        marker:SetSize(34, 34)
        marker:SetPoint("BOTTOM", pin, "TOP", 0, -2)
        local x, y = (i - 1) % 4 / 4, math.floor((i - 1) / 4) / 2
        marker:SetTexCoord(x, x + .25, y, y + .5)
        pin:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(L[src[2]])
            GameTooltip:AddLine(L.LAYOUT_MAP, .9, .9, .9, true)
            GameTooltip:Show()
        end)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
        map.pins[i] = pin
    end
    map.all = button(map, 110, 23, function() isolate(nil) end)
    place(map.all, map, 10, 8)
end

local function buildChart(f)
    f.chartTitle = label(f.lootControls, 11, 12, 130, 700)
    for _, b in ipairs(f.slots) do
        b.caption = label(b, 10, -32, 36, 96, "CENTER")
        local bar = CreateFrame("Button", nil, f.lootControls)
        b.chart = bar
        bar.bg = ns.Window.UI.fill(bar)
        bar.fill = ns.Window.UI.fill(bar, "ARTWORK")
        bar.value = label(bar, 11, 0, 8, 46, "CENTER")
        bar:SetScript("OnClick", b:GetScript("OnClick"))
        bar:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L["SLOT_" .. b.slot.key])
            local item = self.best and self.best.item
            if item then
                GameTooltip:AddLine(ns.Tiers.DisplayName(item.id, item.name) or L.LOADING, 1, 1, 1)
                local verdict = self.best.verdict
                if verdict then
                    GameTooltip:AddLine((verdict == "ALT" and L.ALTERNATIVE or L.UPGRADE)
                        .. "  " .. f.deltaText(self.best.score), unpack(f.style.accent))
                end
            end
            GameTooltip:Show()
        end)
        bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
end

local function buildInspector(f, openRow)
    local side = f.side
    side.icon = side:CreateTexture(nil, "OVERLAY")
    side.icon:SetTexCoord(.06, .94, .06, .94)
    side.name = label(side, 16, 0, 0, SIDE - 28, "CENTER")
    side.subtitle = label(side, 12, 0, 0, SIDE - 28, "CENTER")
    side.origin = label(side, 12, 0, 0, SIDE - 28, "CENTER")
    side.origin:SetWordWrap(true)
    side.origin:SetHeight(36)
    side.against = label(side, 12, 0, 0, SIDE - 28)
    side.old = label(side, 10, 0, 0, 66, "RIGHT")
    side.new = label(side, 10, 0, 0, 66, "RIGHT")
    side.score = label(side, 15, 0, 0, 112, "RIGHT")
    side.more = label(side, 11, 0, 0, SIDE - 28)
    side.stats = {}
    for i = 1, 9 do
        local line = CreateFrame("Frame", nil, side)
        line:SetSize(SIDE - 28, 26)
        line.key = label(line, 12, 0, 4, 125)
        line.old = label(line, 12, 121, 4, 42, "RIGHT")
        line.new = label(line, 12, 238, 4, 50, "RIGHT")
        line.diff = label(line, 12, 289, 4, 50, "RIGHT")
        line.oldBar = ns.Window.UI.fill(line)
        line.newBar = ns.Window.UI.fill(line)
        place(line.oldBar, line, 173, 6)
        place(line.newBar, line, 173, 13)
        line.oldBar:SetHeight(3)
        line.newBar:SetHeight(3)
        side.stats[i] = line
    end
    side.detail = button(side, 126, 29, function()
        if side.entry then
            local id = side.entry.item.id
            if f.view.open == id then id = nil end
            openRow(id)
        end
    end)
    side.detail:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 12, 12)
    side.shop = button(side, SIDE - 156, 29, function()
        if not side.entry then return end
        local id = side.entry.item.id
        if ns.Shopping.Has(id) then ns.Shopping.Remove(id) else ns.Shopping.Add(id) end
    end)
    side.shop:SetPoint("BOTTOMRIGHT", side, "BOTTOMRIGHT", -12, 12)
end

function Layouts.Build(f, state, openRow, deltaText)
    f.view, f.deltaText, f.layout = state, deltaText, "COMPACT"
    buildMenu(f)
    f.tint = ns.Window.UI.fill(f.body)
    f.tint:SetPoint("TOPLEFT", f.body, "TOPLEFT", 4, -32)
    f.tint:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", -4, 4)
    local side = CreateFrame("Frame", nil, f)
    f.side = side
    side:SetSize(SIDE, HEIGHT - 40)
    side.base = ns.Window.UI.fill(side)
    side.base:SetAllPoints()
    side.art = side:CreateTexture(nil, "ARTWORK")
    side.art:SetPoint("TOPLEFT")
    side.art:SetWidth(SIDE)
    side.shade = ns.Window.UI.fill(side, "ARTWORK", 1)
    side.shade:SetPoint("BOTTOMLEFT", side.art, "BOTTOMLEFT")
    side.shade:SetPoint("BOTTOMRIGHT", side.art, "BOTTOMRIGHT")
    side.shade:SetHeight(52)
    side.shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, .86), CreateColor(0, 0, 0, 0))
    side.spec = label(side, 14, 91, 304, 188, "CENTER")
    side.rim = CreateFrame("Frame", nil, side)
    side.rim:SetAllPoints(side.art)
    side.rim.edges = ns.Window.UI.edges(side.rim)
    buildInspector(f, openRow)
    buildAtlas(f)
    buildChart(f)
end

local METER, COLUMN = 39, 42

local function arrangeBar(b, horizontal, right)
    local bar = b.chart
    bar:ClearAllPoints()
    bar.bg:ClearAllPoints()
    bar.fill:ClearAllPoints()
    if horizontal then
        bar:SetSize(METER, 32)
        if right then bar:SetPoint("RIGHT", b, "LEFT", -5, 0)
        else bar:SetPoint("LEFT", b, "RIGHT", 5, 0) end
        bar.bg:SetSize(METER, 6)
        bar.bg:SetPoint("BOTTOM", bar, "BOTTOM", 0, 4)
        bar.fill:SetHeight(6)
        bar.fill:SetPoint("LEFT", bar.bg, "LEFT")
        place(bar.value, bar, -4, 2)
        bar.value:SetWidth(METER + 8)
    else
        bar:SetSize(46, CHART - 1)
        bar:SetPoint("BOTTOM", b, "TOP", 0, 2)
        bar.bg:SetSize(22, COLUMN)
        bar.bg:SetPoint("BOTTOM")
        bar.fill:SetPoint("BOTTOM")
        bar.fill:SetWidth(22)
        place(bar.value, bar, 0, 8)
        bar.value:SetWidth(46)
    end
end

-- Keep the class and spec buttons above the portrait. Split long names
-- across two rows between buttons, keeping the bottom of the slot grid fixed.
function Layouts.PortraitControls(f)
    local group = { f.classChip }
    local width = f.classChip:GetWidth() + 6
    for _, chip in ipairs(f.specChips) do
        if chip:IsShown() then
            group[#group + 1] = chip
            width = width + chip:GetWidth() - 1
        end
    end
    local function row(first, last, y)
        local span = 0
        for i = first, last do span = span + group[i]:GetWidth() + (i == 1 and 6 or -1) end
        local x = math.floor((SIDE - span) / 2)
        for i = first, last do
            place(group[i], f.side, x, y)
            x = x + group[i]:GetWidth() + (i == 1 and 6 or -1)
        end
    end
    local wrap = width > SIDE - 16
    if wrap then
        local split = math.ceil(#group / 2)
        row(1, split, 6)
        row(split + 1, #group, 31)
    else
        row(1, #group, 6)
    end
    local top = wrap and 61 or 36
    place(f.side.art, f.side, 90, top)
    f.side.art:SetSize(190, 336 - top)
    place(f.side.spec, f.side, 91, 311)
    for i, b in ipairs(f.slots) do
        if i > 12 then
            place(b, f.side, 21 + (i - 13) * 124, 348)
        else
            place(b, f.side, i >= 7 and 329 or 9, top + (i - 1) % 6 * (wrap and 47 or 52))
        end
    end
end

local function arrangeSlots(f, top, size, pad, shadow, prism)
    local gap = (f.baseWidth - pad * 2 - size) / (#f.slots - 1)
    f.chartTitle:SetShown(prism or shadow)
    if shadow then
        place(f.chartTitle, f.side, 0, 402)
        f.chartTitle:SetWidth(SIDE)
        f.chartTitle:SetJustifyH("CENTER")
    else
        place(f.chartTitle, f.lootControls, 12, 130)
        f.chartTitle:SetWidth(700)
        f.chartTitle:SetJustifyH("LEFT")
    end
    for i, b in ipairs(f.slots) do
        b.chart:SetShown(prism or shadow)
        b.caption:SetShown(shadow)
        if shadow then
            local right = i >= 7 and i <= 12
            place(b.caption, b, i > 12 and -20 or right and -54 or -6, 36)
            b.caption:SetWidth(i > 12 and 120 or 92)
            b.caption:SetText(L["SLOT_" .. b.slot.key])
            arrangeBar(b, true, right)
        else
            place(b, f.body, pad + (i - 1) * gap, top)
            if prism then arrangeBar(b, false) end
        end
    end
end

function Layouts.Arrange(f, top, size, pad, barHeight)
    local layout = Settings.Get("layout")
    f.layout = styles[layout] and layout or "COMPACT"
    f.style = layout == "SHADOW" and shadowStyle() or styles[f.layout]
    local style = f.style
    local wide = style ~= nil
    local loot = f.view.tab ~= "tiers" and f.view.tab ~= "shop"
    local shadow = loot and layout == "SHADOW"
    local prism = loot and layout == "PRISM"
    local accent = style and style.accent or ns.Window.UI.colour("accent")
    -- Outlined theme fonts need a dark ground. With Classic's unoutlined
    -- font the atlas can use the light parchment of its map.
    f.inlineSource = shadow
    f.paper = layout == "ATLAS" and ns.Themes.Outline() == ""
    f.layoutToggle:Relabel()
    f.layoutToggle.text:SetTextColor(unpack(accent))
    for key, b in pairs(f.layoutMenu.items) do paint(b, L["LAYOUT_" .. key], accent, key == f.layout) end
    f.instances:SetShown(wide and loot)
    f.instances:ClearAllPoints()
    f.search:ClearAllPoints()
    if shadow then
        f.instances:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", -pad, -barHeight - 10)
        f.search:SetPoint("RIGHT", f.instances, "LEFT", -6, 0)
    else
        f.instances:SetPoint("RIGHT", f.body, "TOPRIGHT", -pad, 37 - top - (prism and CHART + 12 or 0))
        f.search:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", -pad, -barHeight - 10)
    end
    f.allSlots:Hide()
    paint(f.instances, L.DUNGEON_TITLE_OUT, accent)
    local width, height = f.baseWidth + (wide and SIDE or 0), wide and HEIGHT or f.baseHeight
    f:SetSize(width, height)
    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    if screenWidth > 16 and screenHeight > 16 then
        f:SetScale(math.min(1, (screenWidth - 16) / width, (screenHeight - 16) / height))
    end
    if not f.moved then
        -- Only the compact layout can open an external source on the right.
        local space = ns.Panel.space
        local offset = not wide and screenWidth >= width + space + 16 and -space / 2 or 0
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "CENTER", offset, 0)
    end
    local right = layout == "PRISM"
    place(f.body, f, wide and not right and SIDE or 0, 0)
    f.body:SetHeight(height)
    f.side:SetShown(wide and f.view.tab ~= "shop")
    f.tint:SetShown(wide and layout ~= "SHADOW")
    f.side.map:SetShown(loot and layout == "ATLAS")
    if wide then
        place(f.side, f, right and f.baseWidth - 4 or 4, barHeight + 3)
        tint(f.side.base, style.card, layout == "SHADOW" and .62 or 1)
        tint(f.tint, style.base, .95)
        local art = f.side.art
        f.side.spec:SetShown(layout == "SHADOW")
        f.side.shade:SetShown(layout == "SHADOW")
        f.side.rim:SetShown(layout == "SHADOW")
        if layout == "SHADOW" then
            if not shadow then
                place(art, f.side, 90, 29)
                art:SetSize(190, 300)
                place(f.side.spec, f.side, 91, 304)
            end
            ns.Window.UI.paintEdges(f.side.rim.edges, accent, .6)
        else
            f.side.portrait = nil
            place(art, f.side, 0, 0)
            art:SetSize(SIDE, style.height)
            art:SetTexCoord(0, 1, 0, 1)
            art:SetTexture(ART .. style.art .. ".png")
        end
    end
    -- Keep the header and the list together: Shadow has no slot strip,
    -- Prism adds a chart above it. The original always has its usual height.
    f.listTop = top + (shadow and -36 or prism and CHART + 12 or 0)
    arrangeSlots(f, f.listTop - size - 50, size, pad, shadow, prism)
    place(f.slotName, f.body, pad, f.listTop - 44)
end

local function updateMap(f)
    local map = f.side.map
    local all, enabled = true, f.view.text == ""
    local count = 0
    for _, src in ipairs(sources) do if Settings.Get(src[1]) then count = count + 1 end end
    for i, pin in ipairs(map.pins) do
        local selected = Settings.Get(sources[i][1])
        if not selected then all = false end
        paint(pin, L[sources[i][2]], selected and styles.ATLAS.accent or dim, selected and count < #sources)
        pin:SetAlpha(selected and 1 or .75)
        pin:SetEnabled(enabled)
    end
    paint(map.all, L.LAYOUT_ALL, styles.ATLAS.accent, all)
    map.all:SetEnabled(enabled)
    map:SetAlpha(enabled and 1 or .45)
end

local function updateChart(f, best, compare)
    local peak = 0
    local alternatives = false
    for _, hit in pairs(best) do
        peak = math.max(peak, hit.score)
        if hit.verdict == "ALT" then alternatives = true end
    end
    local accent = f.style.accent
    local horizontal = f.layout == "SHADOW"
    f.chartTitle:SetText(alternatives and L.LAYOUT_GAIN or compare and L.LAYOUT_PEAK or L.LAYOUT_POINTS)
    f.chartTitle:SetTextColor(unpack(dim))
    for _, b in ipairs(f.slots) do
        local bar = b.chart
        bar:SetEnabled(f.view.text == "")
        local hit = best[b.slot.key]
        tint(bar.bg, accent, hit and .21 or .09)
        if horizontal then b.caption:SetTextColor(unpack(b.glow:IsShown() and accent or white)) end
        bar.best = hit
        bar.fill:SetShown(hit ~= nil)
        if hit then
            if horizontal then bar.fill:SetWidth(math.max(2, METER * hit.score / peak))
            else bar.fill:SetHeight(math.max(2, COLUMN * hit.score / peak)) end
            tint(bar.fill, accent)
            local value = compare and f.deltaText(hit.score) or ("%d"):format(hit.score + .5)
            bar.value:SetText(hit.verdict == "ALT" and value .. "*" or value)
            bar.value:SetTextColor(unpack(accent))
        else
            bar.value:SetText("–")
            bar.value:SetTextColor(unpack(dim))
        end
    end
end

function Layouts.Refresh(f, best, compare, class)
    if f.layout == "SHADOW" then showPortrait(f, class) end
    f.compare = compare
    f.allSlots:SetShown(f.style ~= nil and f.view.tab ~= "tiers" and f.view.text == "" and f.view.slot ~= nil)
    if f.allSlots:IsShown() then paint(f.allSlots, L.SLOT_ALL, f.style.accent) end
    if f.view.tab == "tiers" then return end
    if f.layout == "ATLAS" then updateMap(f) end
    if f.chartTitle:IsShown() then updateChart(f, best or {}, compare) end
end

local ink, positive = { .18, .12, .07 }, { .03, .32, .21 }
local rarity = { [2] = { .09, .31, .11 }, [3] = { .05, .25, .49 }, [4] = { .39, .13, .49 }, [5] = { .56, .21, .02 } }
local paper, stripe, highlight = { .95, .89, .76 }, { .91, .84, .69 }, { .99, .82, .52 }

local function write(fs, color)
    fs:SetShadowOffset(0, 0)
    fs:SetTextColor(unpack(color))
end

local function paperRow(row, selected, index)
    tint(row.back, selected and highlight or index % 2 == 0 and stripe or paper)
    if selected then tint(row.edge, positive) end
    write(row.name, rarity[row.entry.item.quality] or ink)
    write(row.where, ink)
    write(row.value, ink)
    write(row.badges, positive)
    write(row.ilvl, ink)
    write(row.points, row.entry.delta and row.entry.delta > 0 and positive or ink)
    write(row.verdict, row.entry.verdict == "UPGRADE" and positive or ink)
end

function Layouts.StyleRow(f, row, selected, index)
    if f.paper then return paperRow(row, selected, index) end
    local style = f.style
    if not style then return end
    -- The standard blue and purple can disappear on a coloured background.
    if row.entry.item.loaded then
        local q = row.entry.item.quality
        if q == 3 then row.name:SetTextColor(.39, .74, 1)
        elseif q == 4 then row.name:SetTextColor(.85, .57, 1) end
    end
    if selected then tint(row.back, style.active)
    elseif f.layout ~= "SHADOW" then tint(row.back, index % 2 == 0 and style.base or style.card) end
    if selected then tint(row.edge, style.accent) end
end

function Layouts.RefreshShopping(f)
    local side, style = f.side, f.style
    if not style or not side.entry then return end
    local on = ns.Shopping.Has(side.entry.item.id)
    paint(side.shop, on and L.SHOP_REMOVE or L.SHOP_ADD_THIS, style.accent)
end

local function comparison(f, entry)
    if not f.compare or not entry.slot then return nil end
    if entry.chartDelta then return entry.chartAgainst end
    if entry.delta and not entry.tier then return entry.against end
    local _, class = UnitClass("player")
    local inv = not entry.tier and f.view.slot and f.view.invSlot or nil
    return Filter.Against(entry.slot, inv, Settings.Role(class), class, entry.item)
end

local function showStat(line, d, item, worn, compare)
    local a = worn and worn.stats and worn.stats[d.key] or 0
    local b = item.stats and item.stats[d.key] or 0
    local scale = 60 / math.max(1, math.abs(a), math.abs(b))
    local color = d.delta > 0 and green or red
    line.old:SetShown(compare)
    line.oldBar:SetShown(compare)
    line.diff:SetShown(compare)
    line.key:SetText(L["STAT_" .. d.key])
    line.old:SetText(("%g"):format(a))
    line.new:SetText(("%g"):format(b))
    line.diff:SetText(("%+g"):format(d.delta))
    line.diff:SetTextColor(unpack(color))
    line.oldBar:SetWidth(math.max(1, math.abs(a) * scale))
    line.newBar:SetWidth(math.max(1, math.abs(b) * scale))
    tint(line.oldBar, dim, a == 0 and 0 or .7)
    tint(line.newBar, color, b == 0 and 0 or 1)
end

local function renderStats(f, entry, nameY)
    local side = f.side
    local worn = comparison(f, entry)
    local diff = entry.item.loaded and (not worn or worn.loaded) and Filter.Diff(entry.item, worn) or {}
    local ref = ""
    if worn then
        local title = ns.Tiers.DisplayName(worn.id, worn.name) or L.LOADING
        ref = (worn.bag and L.COMPARE_BAG or L.COMPARE_WORN):format(title)
    elseif f.compare and entry.slot then ref = L.EMPTY_SLOT end
    local start = nameY + 116
    side.old:SetShown(f.compare and entry.slot ~= nil and #diff > 0)
    side.new:SetShown(side.old:IsShown())
    side.old:SetText(L.LAYOUT_OLD)
    side.new:SetText(L.LAYOUT_NEW)
    place(side.old, side, 111, start - 16)
    place(side.new, side, 236, start - 16)
    place(side.against, side, 14, start - 35)
    side.against:SetText(ref)
    side.against:SetTextColor(unpack(dim))
    local n = math.min(#side.stats, math.floor((side:GetHeight() - 62 - start) / 25))
    for i, line in ipairs(side.stats) do
        local d = diff[i]
        line:SetShown(d ~= nil and i <= n)
        if d and i <= n then
            place(line, side, 14, start + (i - 1) * 25)
            showStat(line, d, entry.item, worn, f.compare and entry.slot ~= nil)
        end
    end
    place(side.more, side, 14, start + n * 25)
    side.more:SetText(#diff > n and L.LAYOUT_MORE or "")
    side.more:SetTextColor(unpack(dim))
end

function Layouts.Preview(f, entry)
    local side, style = f.side, f.style
    if not style or not side:IsShown() then return end
    side.entry = entry
    for _, w in ipairs({ side.name, side.subtitle, side.origin, side.against, side.score, side.icon,
            side.detail, side.shop, side.more, side.old, side.new }) do w:SetShown(entry ~= nil) end
    if not entry then
        for _, line in ipairs(side.stats) do line:Hide() end
        return
    end
    local item, d = entry.item, entry.drops[1]
    local y = style.height + 14
    local prism = f.layout == "PRISM"
    local size = prism and 66 or 42
    side.icon:SetSize(size, size)
    place(side.icon, side, prism and (SIDE - size) / 2 or 14, prism and (style.height - size) / 2 or y)
    side.icon:SetTexture(item.icon)
    local x = prism and 14 or 69
    place(side.name, side, x, y)
    side.name:SetWidth(SIDE - x - 12)
    side.name:SetJustifyH(prism and "CENTER" or "LEFT")
    local missing = ns.Items.NoData(item)
    side.name:SetText(ns.Tiers.DisplayName(item.id, item.name) or (missing and L.ITEM_ID:format(item.id)) or L.LOADING)
    side.name:SetTextColor(unpack(style.accent))
    place(side.subtitle, side, x, y + 24)
    side.subtitle:SetWidth(SIDE - x - 126)
    side.subtitle:SetJustifyH("LEFT")
    local slot = entry.slot and L["SLOT_" .. entry.slot.key] or ""
    side.subtitle:SetText((entry.tier and entry.tier .. " · " or "") .. slot .. "   " .. L.COL_ILVL .. " " .. (item.ilvl or "–"))
    place(side.score, side, SIDE - 126, y + 21)
    local delta = entry.delta or entry.chartDelta
    local score = delta and f.deltaText(delta) or entry.points and ("%d"):format(entry.points + .5) .. " " .. L.COL_POINTS
    side.score:SetText(score or (missing and L.NO_DATA) or "")
    side.score:SetTextColor(unpack(delta and delta > 0 and green or white))
    place(side.origin, side, 14, y + 46)
    side.origin:SetText(d and ns.Window.DropText(d) or L.TIERS_UNKNOWN)
    renderStats(f, entry, y)
    local expanded = f.view.open == item.id
    paint(side.detail, expanded and L.LAYOUT_COLLAPSE or L.LAYOUT_DETAILS, style.accent, true)
    Layouts.RefreshShopping(f)
end
