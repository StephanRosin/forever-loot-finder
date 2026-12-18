local ADDON, ns = ...
local L, Settings = ns.L, ns.Settings
local S = Settings.Get

--[[---------------------------------------------------------------------------
Window.lua -- the finder: the class and its roles, the filters as chips, the
slots as the paper doll's icons, a name search, then the list (Filter.lua).
A click on a row opens where it drops; shift-click links it in the chat,
ctrl-click tries it on (HandleModifiedItemClick). Opened from the minimap
button (free search) or from a slot of the character window
(Window.OpenSlot: that slot, "better than worn" on).

Drawn in the theme's colours and fonts (ThemeArt.lua); everything restyles
when the theme or its colour changes.
-----------------------------------------------------------------------------]]
local Layouts = ns.Layouts
local Window = {}
ns.Window = Window

local Rules, Filter, Items = ns.Rules, ns.Filter, ns.Items
local Lib = LibForeverThemes

-- Wide enough for the widest theme and language (Console, Frost in German: 744 measured).
local WIDTH, HEIGHT, TITLE_H, PAD = 780, 640, 32, 12
local CHIP_H, CHIP_GAP, SLOT_SIZE = 22, 6, 32
local LABEL_W = 62   -- the row names (Class:, Sources:, Filters:) left of the chips
local NARROW_H = 62
local ROW_H, ROW_GAP, DETAIL_LINE, ICON = 44, 4, 16, 34
-- Right edges of the row's columns (item level, points, verdict, main value), from the row's
-- right; the headers above use the same. Rows end SCROLL_W short of the list (the scroll thumb).
local COL = { ilvl = 12, points = 62, verdict = 118, value = 210 }
local SCROLL_W = 4
local FOOTER_H = 26
local WHITE = "Interface\\Buttons\\WHITE8X8"
local SEARCH_ICON = "Interface\\Common\\UI-Searchbox-Icon"
local QUALITY = { [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 },
    { 1, 0.5, 0 } }
local UP_COLOR, ALT_COLOR = { 0.3, 0.9, 0.4 }, { 1, 0.82, 0.2 }

local frame
local loading, loadWhy -- the loot tables: being read, or why they could not be
local state = { slot = nil, invSlot = nil, text = "", class = nil, offset = 0, open = nil }
local entries, unknown = {}, 0
local function tiers() return state.tab == "tiers" end
local function searching() return not tiers() and state.text ~= "" end
local function sortChoice() return tiers() and (state.tierSort or "POINTS") or S("sort") end
local function chooseSort(key)
    if tiers() then state.tierSort = key else Settings.Set("sort", key) end
    Window.Update()
end
local texts = {}   -- every font string: { fs, size, kind } (restyled with the theme)

-- ---------------------------------------------------------------------------
-- Look
-- ---------------------------------------------------------------------------
local function colour(kind)
    if kind == "accent" then return ns.Themes.Accent() end
    if kind == "heading" then return ns.Themes.TitleColor() end
    local c = ns.Themes.TextColor()
    local art = ns.Themes.Art()
    if kind == "muted" then return art and art.muted or { c[1], c[2], c[3], 0.62 } end
    return c
end

local function paintText(fs, kind, c)
    c = c or colour(kind)
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
end

-- The client can refuse a theme font on its first use (Bungee) and take it a
-- moment later, or take it and leave the text blank (seen in game: the note's
-- header and first row empty through several theme switches). As in the Data
-- Bar: tried again per text until GetFont reports it, then drawn once more
-- through another font. Chips and columns were measured in Friz Quadrata
-- meanwhile: everything is styled and measured once more then (once a frame).
local FONT_RETRIES, FONT_RETRY = 40, 0.25
local REDRAW_DELAYS = { 0.5, 2 }

local restyleQueued = false
local function fontArrived()
    if restyleQueued then return end
    restyleQueued = true
    C_Timer.After(0, function()
        restyleQueued = false
        Window.Restyle()
    end)
end

local function hasFont(fs, path)
    local got = fs:GetFont()
    if type(got) ~= "string" then return false end
    local function plain(p) return (p:lower():gsub("/", "\\")) end
    return plain(got) == plain(path)
end

local function setFont(fs, path, size, outline, retries)
    local wanted = path .. "|" .. size .. "|" .. outline
    fs.fontWanted = wanted
    if fs:SetFont(path, size, outline) and hasFont(fs, path) then
        if fs.fontDrawn ~= wanted then   -- once per text and font
            fs.fontDrawn = wanted
            for _, delay in ipairs(REDRAW_DELAYS) do
                C_Timer.After(delay, function()
                    if fs.fontWanted ~= wanted then return end
                    fs:SetFont(ns.Media.DEFAULT_FONT, size, outline)
                    fs:SetFont(path, size, outline)
                    local text = fs:GetText()
                    if text then fs:SetText(""); fs:SetText(text) end
                    fontArrived()
                end)
            end
        end
        if retries then fontArrived() end
        return
    end
    fs:SetFont(ns.Media.DEFAULT_FONT, size, outline)
    retries = retries or FONT_RETRIES
    if retries <= 0 then return end
    C_Timer.After(FONT_RETRY, function()
        -- Restyled since: that call has its own tries.
        if fs.fontWanted == wanted then setFont(fs, path, size, outline, retries - 1) end
    end)
end

local function styleText(t)
    local name, add = ns.Themes.BodyFont()
    if t.kind == "title" or t.kind == "heading" then name, add = ns.Themes.TitleFont(), 0 end
    setFont(t.fs, ns.Media.FontPath(name), t.size + (add or 0), ns.Themes.Outline())
    t.fs:SetShadowOffset(ns.Themes.Outline() == "" and 1 or 0, ns.Themes.Outline() == "" and -1 or 0)
    if t.paint ~= false then paintText(t.fs, t.kind) end
end

-- kind: text, muted, accent, title, heading (a window's title: gold under Classic); paint false: the caller colours it.
local function Text(parent, size, kind, paint)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    local t = { fs = fs, size = size, kind = kind or "text", paint = paint }
    texts[#texts + 1] = t
    styleText(t)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function fill(parent, layer, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
    t:SetTexture(WHITE)
    return t
end

-- Four edges of a box, coloured by paintEdges.
local function edges(parent)
    local e = {}
    for i = 1, 4 do e[i] = fill(parent, "BORDER") end
    e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(1)
    e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(1)
    e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(1)
    e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(1)
    return e
end

local function paintEdges(e, c, a)
    for _, t in ipairs(e) do t:SetVertexColor(c[1], c[2], c[3], a or c[4] or 1) end
end

-- The look for Panel.lua (its texts restyle with the window's).
Window.UI = { Text = Text, colour = colour, paintText = paintText, fill = fill, edges = edges, paintEdges = paintEdges }

-- ---------------------------------------------------------------------------
-- Chips: a toggle with a tick, as in the mockup
-- ---------------------------------------------------------------------------
local chips = {}

-- A menu chip (the class) opens a list: never "on", an arrow instead. A segment (a spec) is one
-- of several: the others read as choosable, not as switched off.
local function paintChip(chip)
    local on = chip.get() and not chip.menu
    local a = colour("accent")
    chip.fill:SetVertexColor(a[1], a[2], a[3], on and 0.2 or 0)
    paintEdges(chip.edges, on and a or colour("muted"), (on or chip.menu or chip.segment) and 0.9 or 0.45)
    if not chip.menu then paintText(chip.text, (on or chip.segment) and "text" or "muted") end
    chip.tick:SetShown(on and not chip.dot)
    if chip.arrow then local m = colour("muted"); chip.arrow:SetVertexColor(m[1], m[2], m[3], 1) end
    if chip.segment then chip:SetFrameLevel(chip:GetParent():GetFrameLevel() + (on and 2 or 1)) end   -- its edge on top
end

local function Chip(parent, label, get, set, opts)
    local chip = CreateFrame("Button", nil, parent)
    chip:SetHeight(CHIP_H)
    chip.fill = fill(chip, "BACKGROUND")
    chip.fill:SetAllPoints()
    chip.edges = edges(chip)
    chip.tick = chip:CreateTexture(nil, "ARTWORK")
    chip.tick:SetSize(16, 16)
    chip.tick:SetPoint("LEFT", chip, "LEFT", 3, 0)
    chip.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    chip.text = Text(chip, 12, "text", false)
    chip.text:SetPoint("LEFT", chip, "LEFT", (opts and (opts.dot or opts.segment or opts.menu)) and 8 or 20, 0)
    chip.label, chip.get, chip.set = label, get, set
    chip.dot = opts and (opts.dot or opts.segment or opts.menu)
    chip.segment, chip.menu = opts and opts.segment, opts and opts.menu
    if chip.menu or (opts and opts.pick) then
        chip.arrow = chip:CreateTexture(nil, "ARTWORK")
        chip.arrow:SetAtlas("friendslist-categorybutton-arrow-down")
        chip.arrow:SetSize(10, 10)
        chip.arrow:SetPoint("RIGHT", chip, "RIGHT", -6, 0)
    end
    function chip:Relabel()
        self.text:SetText(type(self.label) == "function" and self.label() or self.label)
        self.text:SetWidth(0)
        self:SetWidth(math.max(48, math.floor((self.text:GetStringWidth() or 40) + (self.dot and 18 or 30)
            + (self.arrow and 14 or 0))))
    end
    chip:Relabel()
    chip:SetScript("OnClick", function(self)
        if self.set then self.set(not self.get()) end
        Window.Update()
    end)
    chips[#chips + 1] = chip
    return chip
end

Window.UI.Chip, Window.UI.paintChip = Chip, paintChip

-- Lays chips out from x along a row.
local function flow(list, parent, x, y, gap)
    for _, chip in ipairs(list) do
        if chip:IsShown() then
            chip:ClearAllPoints()
            chip:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
            x = x + chip:GetWidth() + (gap or CHIP_GAP)
        end
    end
    return x
end

-- The rows under the title: y of row i (1 class, 2 sources, 3 filters).
local function rowY(i) return -(TITLE_H + 10 + (i - 1) * (CHIP_H + 8)) end

-- ---------------------------------------------------------------------------
-- The class menu
-- ---------------------------------------------------------------------------
local function currentClass()
    if not tiers() and state.class then return state.class end
    local _, class = UnitClass("player")
    return class
end

local function ownClass() return currentClass() == select(2, UnitClass("player")) end

local function className(class)
    local names = LOCALIZED_CLASS_NAMES_MALE
    return (names and names[class]) or L["CLASS_" .. class]
end

local function classColor(class)
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return c and { c.r, c.g, c.b } or colour("text")
end

-- The role of the chosen spec (another class: its first spec until another is chosen in this session).
local function roles()
    return Settings.Roles(currentClass())
end

local function filterRow()
    local own = currentClass() == select(2, UnitClass("player"))
    frame.betterChip:SetShown(own)
    frame.altChip:SetShown(own and S("filterBetter"))
    -- Cloth wearers have one armour type: "best armour only" would change nothing.
    frame.armorChip:SetShown(Rules.HasArmorChoice(currentClass()))
    frame.hitChip:SetShown(roles().TANK == true)
    flow(frame.filterChips, frame.body, PAD + LABEL_W, rowY(3))
end

-- The pick menu of the Dungeons / Raids chip (right-click): its instances, several at once;
-- none picked: all of them. Columns of PICK_ROWS; built anew on each opening (the list loads late).
local PICK_ROWS, PICK_W, PICK_H = 16, 190, 20

local function picked(key) return S(key) or {} end

local function setPick(key, name, on)
    local set = {}
    for k in pairs(picked(key)) do set[k] = true end
    set[name] = on or nil
    Settings.Set(key, next(set) and set or nil)
end

local function pickButton(menu, i)
    local b = menu.buttons[i]
    if b then return b end
    b = CreateFrame("Button", nil, menu)
    b:SetSize(PICK_W - 8, PICK_H)
    b.tick = b:CreateTexture(nil, "ARTWORK")
    b.tick:SetSize(16, 16)
    b.tick:SetPoint("LEFT", b, "LEFT", 2, 0)
    b.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    b.text = Text(b, 12, "text", false)
    b.text:SetPoint("LEFT", b, "LEFT", 20, 0)
    b.text:SetPoint("RIGHT", b, "RIGHT", -4, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b.hover = fill(b, "HIGHLIGHT")
    b.hover:SetAllPoints()
    b.hover:SetVertexColor(1, 1, 1, 0.08)
    menu.buttons[i] = b
    return b
end

local function buildPickMenu()
    local menu = CreateFrame("Frame", nil, frame)
    menu:SetFrameStrata("DIALOG")
    menu.back = fill(menu, "BACKGROUND")
    menu.back:SetAllPoints()
    menu.back:SetVertexColor(0.05, 0.05, 0.06, 0.97)
    menu.edges = edges(menu)
    menu.buttons = {}
    menu:Hide()
    return menu
end

-- Fills and opens the menu under chip for key (pickDungeons / pickRaids); the first row: all.
local function openPicks(chip, key, raid, enable)
    frame.layoutMenu:Hide()
    local menu = frame.pickMenu
    if menu:IsShown() and menu.key == key then menu:Hide() return end
    menu.key = key
    local names = ns.Source.Instances(raid)
    local rows = { { label = L.PICK_ALL, all = true } }
    for _, name in ipairs(names) do rows[#rows + 1] = { label = name, name = name } end
    local function paint()
        local set = picked(key)
        for i, r in ipairs(rows) do
            local b = menu.buttons[i]
            local on = r.all and next(set) == nil or set[r.name] == true
            b.tick:SetShown(on)
            paintText(b.text, on and "text" or "muted")
        end
    end
    for i, r in ipairs(rows) do
        local b = pickButton(menu, i)
        local col, row = math.floor((i - 1) / PICK_ROWS), (i - 1) % PICK_ROWS
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", menu, "TOPLEFT", 4 + col * PICK_W, -4 - row * PICK_H)
        b.text:SetText(r.label)
        b:SetScript("OnClick", function()
            if r.all then Settings.Set(key, nil) else setPick(key, r.name, not picked(key)[r.name]) end
            if not S(enable) then Settings.Set(enable, true) end   -- a pick wants its kind shown
            paint()
            chip:Relabel()
            Window.Relayout()
        end)
        b:Show()
    end
    for i = #rows + 1, #menu.buttons do menu.buttons[i]:Hide() end
    local cols = math.ceil(#rows / PICK_ROWS)
    menu:SetSize(cols * PICK_W, math.min(#rows, PICK_ROWS) * PICK_H + 8)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", chip, "BOTTOMLEFT", 0, -2)
    paintEdges(menu.edges, colour("accent"), 0.8)
    paint()
    menu:Show()
end

-- A spec chip picks its spec; the picked one stays (one at a time).
-- Tanks wear their heaviest armour: choosing a tank spec turns the filter on
-- (it can be turned off again).
local function tankArmor(class)
    if Rules.HasArmorChoice(class) and not S("filterBestArmor") then Settings.Set("filterBestArmor", true) end
end

local function setSpec(spec, on)
    if not on then return end
    local class = currentClass()
    if spec.role == "TANK" then tankArmor(class) end
    local _, own = UnitClass("player")
    if class == own then Settings.SetSpec(spec.id) else Rules.Choose(class, spec.id) end
end

-- The class's i-th spec (the chips are made once and relabelled per class).
local function specAt(i) return (Rules.SPECS[currentClass()] or {})[i] end
local MAX_SPECS = 4

local function buildClassMenu()
    local menu = CreateFrame("Frame", nil, frame)
    menu:SetFrameStrata("DIALOG")
    menu:SetSize(150, #Rules.CLASSES * 20 + 8)
    menu.back = fill(menu, "BACKGROUND")
    menu.back:SetAllPoints()
    menu.back:SetVertexColor(0.05, 0.05, 0.06, 0.97)
    menu.edges = edges(menu)
    for i, class in ipairs(Rules.CLASSES) do
        local b = CreateFrame("Button", nil, menu)
        b:SetSize(142, 20)
        b:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, -4 - (i - 1) * 20)
        b.text = Text(b, 12, "text", false)
        b.text:SetPoint("LEFT", b, "LEFT", 6, 0)
        b.text:SetText(className(class))
        paintText(b.text, nil, classColor(class))
        b.hover = fill(b, "HIGHLIGHT")
        b.hover:SetAllPoints()
        b.hover:SetVertexColor(1, 1, 1, 0.08)
        b:SetScript("OnClick", function()
            state.class = class
            if roles().TANK then tankArmor(class) end
            menu:Hide()
            Window.Relayout()
        end)
    end
    menu:Hide()
    return menu
end

-- ---------------------------------------------------------------------------
-- Slots
-- ---------------------------------------------------------------------------
local function pauseFilters(paused)
    for _, group in ipairs({ frame.sourceChips, frame.filterChips, frame.slots }) do
        for _, b in ipairs(group) do
            b:SetAlpha(paused and 0.4 or 1)
            b:SetEnabled(not paused)
            if b.picker then b.picker:SetEnabled(not paused) end
        end
    end
    if paused then frame.pickMenu:Hide() end
end

local function paintSlots()
    local a = colour("accent")
    local own = ownClass()
    for _, b in ipairs(frame.slots) do
        local on = not searching() and state.slot == b.slot.key
        local dim = not searching() and state.slot ~= nil and not on
        -- The worn item's icon reads at a glance; the paper doll's grey outline only for an empty slot.
        local worn = own and GetInventoryItemTexture and GetInventoryItemTexture("player", b.slot.inv[1])
        b.icon:SetTexture(worn or Rules.SlotArt(b.slot))
        b.icon:SetBlendMode(worn and "BLEND" or "ADD")   -- the outline art is dark grey; added it reads
        b.icon:SetDesaturated(dim)
        b.icon:SetAlpha(dim and 0.6 or 1)
        paintEdges(b.edges, on and a or colour("muted"), on and 1 or 0.6)
        b.glow:SetVertexColor(a[1], a[2], a[3], 0.6)
        b.glow:SetShown(on)
        b.mark:SetVertexColor(a[1], a[2], a[3], 1)
        b.mark:SetShown(on and not frame.inlineSource)
    end
    local slot = state.slot and Rules.SLOT[state.slot]
    frame.slotName:SetText(searching() and L.GLOBAL_SEARCH or slot and L["SLOT_" .. slot.key] or L.SLOT_ALL)
end

local function buildSlots()
    frame.slots = {}
    for i, slot in ipairs(Rules.SLOTS) do
        local b = CreateFrame("Button", nil, frame.lootControls)
        b:SetSize(SLOT_SIZE, SLOT_SIZE)
        -- Selected: an accent halo behind, the icon inset in it, a bar under it.
        b.glow = fill(b, "BACKGROUND")
        b.glow:SetPoint("TOPLEFT", -3, 3); b.glow:SetPoint("BOTTOMRIGHT", 3, -3)
        b.back = fill(b, "BACKGROUND", 1)   -- the halo stays a ring; added outline art needs a dark ground
        b.back:SetPoint("TOPLEFT", 1, -1); b.back:SetPoint("BOTTOMRIGHT", -1, 1)
        b.back:SetVertexColor(0, 0, 0, 1)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        b.edges = edges(b)
        b.mark = fill(b, "OVERLAY")
        b.mark:SetHeight(3)
        b.mark:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -3); b.mark:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", 0, -3)
        b.slot = slot
        b:SetScript("OnClick", function()
            state.slot = state.slot ~= slot.key and slot.key or nil
            state.invSlot = nil
            Window.Relayout()
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(L["SLOT_" .. slot.key])
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        frame.slots[i] = b
    end
end

-- ---------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------
local function statText(entry)
    if entry.unclear then
        if not entry.item.loaded then return Items.NoData(entry.item) and L.NO_DATA or L.LOADING end
        local e = entry.item.effects and entry.item.effects[1]
        return e and L["EFFECT_" .. e.kind] or L.NO_STATS
    end
    local r = entry.roles[1]
    local p = r and Rules.Profile(currentClass(), r.role)
    if p and p.main and r.main and r.main > 0 then return L["VALUE_" .. p.main]:format(r.main) end
    -- No own stat: the two that weigh most (no role, a global search hit: the biggest).
    local best = {}
    for k, v in pairs(entry.item.stats) do
        local w = (p and (p.weights[k] or 0) or 1) * v
        if w > 0 then best[#best + 1] = { k = k, v = v, w = w } end
    end
    table.sort(best, function(a, b) return a.w > b.w end)
    local parts = {}
    for i = 1, math.min(2, #best) do parts[i] = ("%s %d"):format(L["STAT_" .. best[i].k], best[i].v) end
    return table.concat(parts, " · ")
end

function Window.RateLabel(rate, chest)
    return (chest and "~" or "") .. tostring(rate)
end

local function dropText(d)
    if d.quest then return ("%s · %s"):format(L.QUEST_NAME:format(d.quest), d.instance) end
    if d.craft then return L.CRAFT_NAME:format(d.instance, d.skill or 0) end
    if d.world then return L.WORLD_DROP end
    if d.vendor then return ("%s · %s"):format(d.vendor, d.instance) end
    if d.rep then return d.standing and ("%s · %s"):format(d.standing, d.instance) or d.instance end
    local where = ("%s · %s"):format(d.boss, d.instance)
    if d.rate then where = where .. (" · %s %%"):format(Window.RateLabel(d.rate, d.chest)) end
    return where
end

Window.DropText = dropText

local function openRow(id)
    state.open = id
    Window.Draw(true)
end

local function newRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.back = fill(row, "BACKGROUND")
    row.back:SetAllPoints()
    row.hover = fill(row, "HIGHLIGHT")
    row.hover:SetAllPoints()
    row.hover:SetVertexColor(1, 1, 1, 0.05)
    row.edge = fill(row, "BORDER")
    row.edge:SetPoint("TOPLEFT"); row.edge:SetPoint("BOTTOMLEFT"); row.edge:SetWidth(3)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON, ICON)
    row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", 8, -5)
    row.frame = CreateFrame("Frame", nil, row)
    row.frame:SetAllPoints(row.icon)
    row.iconEdges = edges(row.frame)
    row.name = Text(row, 13, "text", false)
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", ICON + 18, -7)
    row.where = Text(row, 11, "text")
    row.where:SetAlpha(0.85)
    row.where:SetPoint("TOPLEFT", row, "TOPLEFT", ICON + 18, -25)
    row.ilvl = Text(row, 18, "title")
    row.ilvl:SetJustifyH("RIGHT")
    row.points = Text(row, 15, "text", false)
    row.points:SetJustifyH("RIGHT")
    row.verdict = Text(row, 11, "text", false)
    row.verdict:SetJustifyH("RIGHT")
    row.value = Text(row, 12, "text", false)
    row.value:SetJustifyH("RIGHT")
    -- Marks (bonus armor, hit) right under the value, which moves up for them.
    row.badges = Text(row, 11, "text", false)
    row.badges:SetJustifyH("RIGHT")
    row.details = {}
    for i = 1, 11 do
        row.details[i] = Text(row, 11, "text")
    end
    row:SetScript("OnClick", function(self, button)
        local e = self.entry
        if not e then return end
        if button == "RightButton" then
            ns.ShoppingUI.LootMenu(self, e.item.id)
            return
        end
        local link = e.item.link
        if link and IsModifiedClick and (IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP"))
            and HandleModifiedItemClick then
            HandleModifiedItemClick(link)
            return
        end
        local id = e.item.id
        openRow(state.open ~= id and id or nil)
    end)
    row:SetScript("OnEnter", function(self)
        local e = self.entry
        if not e then return end
        if not state.open then Layouts.Preview(frame, e) end
        GameTooltip:SetOwner(self, frame.layout == "PRISM" and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(e.item.link or ("item:" .. e.item.id))
        -- What it gives or takes against the worn one, stat by stat.
        if e.slot and e.item.loaded and not searching() and ownClass() then
            local worn = e.against
            if e.chartDelta then worn = e.chartAgainst
            elseif e.delta == nil or tiers() then
                worn = Filter.Against(e.slot, not tiers() and state.slot and state.invSlot or nil, next(roles()), currentClass(), e.item)
            end
            GameTooltip:AddLine(" ")
            if not worn then
                GameTooltip:AddLine(L.COMPARE_EMPTY, 1, 0.82, 0)
            else
                local name = ns.Tiers.DisplayName(worn.id, worn.name) or "?"
                local origin = worn.bag and L.COMPARE_BAG or L.COMPARE_WORN
                GameTooltip:AddLine(L.COMPARE_WITH:format(origin:format(name)), 1, 0.82, 0)
                local diff = Filter.Diff(e.item, worn)
                for _, d in ipairs(diff) do
                    local up = d.delta > 0
                    GameTooltip:AddLine(("%+d %s"):format(d.delta, L["STAT_" .. d.key]), up and 0.3 or 1, up and 0.9 or 0.35,
                        up and 0.4 or 0.3)
                end
                if #diff == 0 then GameTooltip:AddLine(L.COMPARE_SAME, 0.7, 0.7, 0.7) end
            end
        end
        -- Where the points come from.
        if e.points and e.item.stats then
            local parts = {}
            -- The stats it was weighed with (off-hand DPS, set bonus).
            for _, p in ipairs(Rules.PointParts(e.pointsRole, e.stats or e.item.stats, currentClass(), e.pointsRoom)) do
                parts[#parts + 1] = ("%s %s"):format(L["STAT_" .. p[1]] or p[1], (("%.1f"):format(p[2]):gsub("%.0$", "")))
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L.POINTS_TIP:format(L[Rules.SpecLabelKey(currentClass(), Rules.Spec(currentClass(), e.pointsRole))] or e.pointsRole,
                (("%.1f"):format(e.points):gsub("%.0$", ""))), 1, 0.82, 0)
            GameTooltip:AddLine(table.concat(parts, " + "), 0.85, 0.85, 0.85, true)
            if Rules.HasCustom(currentClass(), e.pointsRole) then GameTooltip:AddLine(L.POINTS_CUSTOM, 0.6, 0.6, 0.6) end
            local dyn = Rules.Dynamic(currentClass(), e.pointsRole)
            if dyn then
                local weights = Rules.Profile(currentClass(), e.pointsRole).weights
                GameTooltip:AddLine(L.POINTS_DYNAMIC:format(dyn.missing,
                    dyn.hitPerPct * (weights.HIT or 0), dyn.critPerPct * (weights.CRIT or 0)),
                    0.6, 0.6, 0.6, true)
            end
            if e.item.onUse then
                GameTooltip:AddLine(L.USE_COUNTED:format(Rules.USE_SHARE * 100), 0.6, 0.6, 0.6, true)
            end
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

local function deltaText(delta)
    local label = ("%+.1f"):format(delta)
    if ns.Locale.Current() == "deDE" then label = label:gsub("%.", ",") end
    return label
end

local function paintShoppingButton(row)
    local listed = ns.Shopping.Has(row.entry.item.id)
    row.shop.label = listed and L.SHOP_MARK or L.SHOP_ADD_THIS
    row.shop:Relabel()
    row.shop:SetEnabled(not listed)
    paintChip(row.shop)
    paintText(row.shop.text, listed and "muted" or "accent")
    if frame.paper then row.shop.fill:SetVertexColor(.06, .15, .16, 1) end
end

ns.Shopping.OnChange(function()
    if not frame or not frame.list or not frame:IsShown() then return end
    Layouts.RefreshShopping(frame)
    for _, row in ipairs(frame.list.rows) do
        if row.entry and row.shop and row.shop:IsShown() then paintShoppingButton(row) end
    end
end)

local function showShoppingButton(row)
    if not row.shop then
        row.shop = Chip(row, "", function() return false end, nil, { dot = true })
        row.shop:SetScript("OnClick", function()
            local id = row.entry.item.id
            if not ns.Shopping.Has(id) then ns.Shopping.Add(id) end
        end)
    end
    row.shop:SetPoint("TOPRIGHT", row, "TOPRIGHT", -12, -row.baseHeight)
    row.shop:Show()
    paintShoppingButton(row)
end

local function details(entry)
    local lines = {}
    if entry.tier then lines[1] = entry.tier .. " · " .. entry.setName end
    if #entry.drops == 0 then lines[#lines + 1] = L.TIERS_UNKNOWN end
    for i, d in ipairs(entry.drops) do
        if i > 4 then
            lines[#lines + 1] = L.MORE_DROPS:format(#entry.drops - 4)
            break
        end
        local line = (d.quest or d.craft) and dropText(d) or ("%s  %s"):format(d.raid and L.RAID or L.DUNGEON, dropText(d))
        lines[#lines + 1] = line .. (d.choice and ("  (" .. L.QUEST_CHOICE .. ")") or "")
        if d.chest then lines[#lines + 1] = L.RAID_CHEST:format(d.chest) end
    end
    local item = entry.item
    for i, e in ipairs(item.effects or {}) do
        if i > 2 then break end
        local text = L["EFFECT_" .. e.kind] .. ": " .. e.text
        lines[#lines + 1] = #text > 90 and (text:sub(1, 88) .. " …") or text
    end
    if item.loaded and item.reqLevel and item.reqLevel > 1 then lines[#lines + 1] = L.REQ_LEVEL:format(item.reqLevel) end
    lines[#lines + 1] = L.CLICK_HINT
    return lines
end

-- Another class is compared with nothing: the worn gear is the player's.
local function wornShown()
    return not tiers() and not searching() and ownClass() and S("filterBetter") and state.slot ~= nil
end

-- In the three-column view the stat, marks and verdict share a third line.
local function arrangeRow(row, height)
    if row.baseHeight == height then return end
    row.baseHeight = height
    local narrow = height == NARROW_H
    local inset = COL.value + 100
    row.name:SetPoint("TOPRIGHT", row, "TOPRIGHT", narrow and -108 or -inset, -7)
    row.where:SetPoint("TOPRIGHT", row, "TOPRIGHT", narrow and -12 or -inset, -25)
    row.verdict:SetPoint("RIGHT", row, "TOPRIGHT", narrow and -12 or -COL.verdict, narrow and -49 or -ROW_H / 2)
    row.value:ClearAllPoints()
    row.badges:ClearAllPoints()
    row.value:SetJustifyH(narrow and "LEFT" or "RIGHT")
    if narrow then
        row.value:SetPoint("LEFT", row, "TOPLEFT", ICON + 18, -49)
    else
        row.badges:SetPoint("TOPRIGHT", row.value, "BOTTOMRIGHT", 0, -1)
    end
    for _, fs in ipairs({row.ilvl, row.points}) do
        fs:SetPoint("RIGHT", row, "TOPRIGHT", fs == row.ilvl and -COL.ilvl or -COL.points, narrow and -13 or -ROW_H / 2)
    end
end

local function fillRow(row, entry, lines)
    row.entry = entry
    local item = entry.item
    local q = QUALITY[item.quality or 1] or QUALITY[1]
    row.icon:SetTexture(item.icon)
    paintEdges(row.iconEdges, q, 1)
    row.name:SetText(ns.Tiers.DisplayName(item.id, item.name) or (Items.NoData(item) and L.ITEM_ID:format(item.id)) or L.LOADING)
    paintText(row.name, nil, item.loaded and q or colour("muted"))
    local d = entry.drops[1]
    local extra = #entry.drops - 1
    local more = extra > 0 and ("  (+%d)"):format(extra) or ""
    if entry.tier then
        local origin = L.TIERS_UNKNOWN
        if d then
            if d.quest then origin = L.QUEST_NAME:format(d.quest)
            elseif d.boss then origin = d.boss .. " · " .. d.instance
            else origin = dropText(d) end
        end
        row.where:SetText(("%s · %s · %s"):format(entry.tier, L["SLOT_" .. entry.slot.key], origin))
    else
        row.where:SetText(dropText(d) .. more .. (d.forever and ("  " .. L.NEW_MARK) or ""))
    end
    -- Bears live on armour: an item's bonus armour stands out.
    local bonus = item.bonusArmor and currentClass() == "DRUID" and entry.roles[1] and entry.roles[1].role == "TANK"
    local marks = {}
    if bonus then marks[#marks + 1] = L.BONUS_ARMOR:format(item.bonusArmor) end
    if entry.hit then marks[#marks + 1] = L.HIT_MARK:format(entry.hit) end
    row.badges:SetText(table.concat(marks, " · "))
    if frame.narrow then
        local inset = entry.verdict and 104 or 12
        row.badges:SetPoint("RIGHT", row, "TOPRIGHT", -inset, -49)
        local right = inset + (#marks > 0 and row.badges:GetStringWidth() + 6 or 0)
        row.value:SetPoint("RIGHT", row, "TOPRIGHT", -right, -49)
    else
        row.value:SetPoint("RIGHT", row, "TOPRIGHT", -COL.value, -ROW_H / 2 + (#marks > 0 and 7 or 0))
    end
    paintText(row.badges, nil, UP_COLOR)
    row.value:SetText(statText(entry))
    paintText(row.value, entry.unclear and "muted" or "text")
    if entry.verdict then
        local up = entry.verdict == "UPGRADE"
        row.verdict:SetText(up and L.UPGRADE or L.ALTERNATIVE)
        paintText(row.verdict, nil, up and UP_COLOR or ALT_COLOR)
    else
        row.verdict:SetText(entry.equipped and L.TIERS_EQUIPPED or entry.delta and L.TIERS_WEAKER or "")
        paintText(row.verdict, "muted")
    end
    row.ilvl:SetText(item.ilvl and tostring(item.ilvl) or "–")
    -- Against the worn one its difference, else the points themselves.
    if (entry.tier or wornShown()) and entry.delta then
        local d = math.floor(entry.delta + 0.5)
        row.points:SetText((entry.tier or frame.chartTitle:IsShown()) and deltaText(entry.delta) or ("%+d"):format(d))
        paintText(row.points, nil, entry.delta > 0 and UP_COLOR or colour("muted"))
    else
        row.points:SetText(entry.points and tostring(math.floor(entry.points + 0.5)) or "")
        paintText(row.points, "text")
    end
    local card = ns.ThemeArt.CardColour()
    row.back:SetVertexColor(card[1], card[2], card[3], card[4])
    local a = colour("accent")
    row.edge:SetVertexColor(a[1], a[2], a[3], lines and 1 or 0)
    if lines and (entry.tier or ns.Tiers.IsCraft(item.id) or ns.Tiers.CraftFor(item.id)) then
        showShoppingButton(row)
    elseif row.shop then
        row.shop:Hide()
    end
    for i, fs in ipairs(row.details) do
        local line = lines and lines[i]
        if line then
            local y = -row.baseHeight - (i - 1) * DETAIL_LINE
            fs:SetPoint("TOPLEFT", row, "TOPLEFT", ICON + 18, y)
            local inset = i <= 2 and row.shop and row.shop:IsShown() and row.shop:GetWidth() + CHIP_GAP or 0
            fs:SetPoint("TOPRIGHT", row, "TOPRIGHT", -12 - inset, y)
            fs:SetText(line)
        end
        fs:SetShown(line ~= nil)
    end
end

-- ---------------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------------
local function closeButton(bar, onClick)
    local b = CreateFrame("Button", nil, bar)
    b:SetSize(TITLE_H, TITLE_H)
    b:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
    b.text = Text(b, 16, "muted")
    b.text:SetPoint("CENTER")
    b.text:SetText("×")
    b:SetScript("OnClick", onClick or function() frame:Hide() end)
    b:SetScript("OnEnter", function() paintText(b.text, "accent") end)
    b:SetScript("OnLeave", function() paintText(b.text, "muted") end)
    return b
end
Window.UI.closeButton = closeButton

local function buildList()
    local list = CreateFrame("Frame", nil, frame.body)
    list:SetPoint("BOTTOMRIGHT", frame.body, "BOTTOMRIGHT", -PAD, FOOTER_H)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        state.offset = math.max(0, math.min(#entries - 1, state.offset - delta * 2))
        Window.Draw()
    end)
    if list.SetClipsChildren then list:SetClipsChildren(true) end
    list.rows = {}
    list.empty = Text(list, 13, "muted")
    list.empty:SetPoint("TOP", list, "TOP", 0, -30)
    list.empty:SetWordWrap(true)
    list.empty:SetWidth(WIDTH - 4 * PAD)
    list.empty:SetJustifyH("CENTER")
    list.showAll = Chip(list, "", function() return false end, function()
        state.tierUpgrades = false
    end, { dot = true })
    list.showAll:SetPoint("TOP", list.empty, "BOTTOM", 0, -12)
    list.showAll:Hide()
    -- While the loot tables load: a ring with a turning spark, in the accent colour.
    list.spinner = CreateFrame("Frame", nil, list)
    list.spinner:SetSize(36, 36)
    list.spinner:SetPoint("TOP", list.empty, "BOTTOM", 0, -12)
    list.spinner.ring = list.spinner:CreateTexture(nil, "BACKGROUND")
    list.spinner.ring:SetAllPoints()
    list.spinner.ring:SetTexture("Interface\\COMMON\\StreamCircle")
    list.spinner.spark = list.spinner:CreateTexture(nil, "OVERLAY")
    list.spinner.spark:SetAllPoints()
    list.spinner.spark:SetTexture("Interface\\COMMON\\StreamSpark")
    if list.spinner.spark.CreateAnimationGroup then
        local turn = list.spinner.spark:CreateAnimationGroup()
        turn:SetLooping("REPEAT")
        local r = turn:CreateAnimation("Rotation")
        r:SetDegrees(-360)
        r:SetDuration(1)
        list.spinner:SetScript("OnShow", function() turn:Play() end)
        list.spinner:SetScript("OnHide", function() turn:Stop() end)
    end
    list.spinner:Hide()
    list.thumb = fill(list, "OVERLAY")
    list.thumb:SetWidth(2)
    frame.list = list
end

local function buildWorn()
    local w = CreateFrame("Frame", nil, frame.body)
    w:SetHeight(ROW_H)
    w.back = fill(w, "BACKGROUND")
    w.back:SetAllPoints()
    w.edges = edges(w)
    w.icon = w:CreateTexture(nil, "ARTWORK")
    w.icon:SetSize(ICON, ICON)
    w.icon:SetPoint("LEFT", w, "LEFT", 8, 0)
    w.label = Text(w, 11, "muted")
    w.label:SetPoint("TOPLEFT", w, "TOPLEFT", ICON + 18, -7)
    w.name = Text(w, 13, "text", false)
    w.name:SetPoint("TOPLEFT", w, "TOPLEFT", ICON + 18, -22)
    w.name:SetPoint("TOPRIGHT", w, "TOPRIGHT", -108, -22)
    w.ilvl = Text(w, 18, "title")
    w.ilvl:SetPoint("RIGHT", w, "TOPRIGHT", -COL.ilvl, -ROW_H / 2)
    w.ilvl:SetJustifyH("RIGHT")
    w.points = Text(w, 15, "text")
    w.points:SetPoint("RIGHT", w, "TOPRIGHT", -COL.points, -ROW_H / 2)
    w.points:SetJustifyH("RIGHT")
    w:EnableMouse(true)
    w:SetScript("OnEnter", function(self)
        if not self.link then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(self.link)
        GameTooltip:Show()
    end)
    w:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.worn = w
end

-- The settings gear: the theme's own embossed one untinted (dimmed until hovered), else Blizzard's.
local GEAR = "Interface\\Buttons\\UI-OptionsButton"
local function paintGear(hover)
    local own = Lib.Icon(ns.Themes.Current(), "Gear")
    local v = (own and not hover) and 0.85 or 1
    frame.gear.icon:SetTexture(own or GEAR)
    frame.gear.icon:SetVertexColor(v, v, v)
end

-- The same results list and spec picker serve both views. The ordinary
-- slot, search and source controls keep their state while hidden.
local function buildTiers(body)
    local group = CreateFrame("Frame", nil, body)
    group:SetAllPoints()
    group.class = Text(group, 12, "accent")
    group.class:SetPoint("LEFT", frame.body, "TOPLEFT", PAD, rowY(1) - CHIP_H / 2)
    group.picks, group.summaries = {}, {}
    for i = 0, #ns.Tiers.labels do
        local key = i > 0 and i or nil
        group.picks[i + 1] = Chip(group, function() return ns.Tiers.labels[i] or L.TIERS_ALL end,
            function() return state.tier == key end, function() state.tier = key end, { segment = true })
    end
    group.upgrades = Chip(group, function() return L.TIERS_UPGRADES end,
        function() return state.tierUpgrades end, function(on) state.tierUpgrades = on end)
    local width = (WIDTH - 2 * PAD) / 3
    for i = 1, #ns.Tiers.labels do
        local title, info = Text(group, 13, "title"), Text(group, 11, "muted")
        title:SetPoint("TOPLEFT", frame.body, "TOPLEFT", PAD + (i - 1) * width, rowY(3) - 8)
        title:SetWidth(width - 4)
        info:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -5)
        group.summaries[i] = { title = title, info = info }
    end
    return group
end

local function paintTiers(totals)
    for i, labels in ipairs(frame.tiers.summaries) do
        local t = totals and totals[i]
        local raid = i == 3 and (" (" .. L.RAID .. ")") or ""
        labels.title:SetText(t and (ns.Tiers.labels[i] .. " · " .. t.name .. raid) or "")
        local delta = t and t.delta
        local value = delta and deltaText(delta) or "–"
        if delta and delta > 0 then value = "|cff55dd77" .. value .. "|r" end
        labels.info:SetText(t and (L.TIERS_FULL:format(value, t.equipped, t.size)) or "")
    end
    frame.slotName:SetText(L.TIERS_PIECES)
end

local function build()
    frame = CreateFrame("Frame", "ForeverLootFinderWindow", UIParent)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    local bar = CreateFrame("Frame", nil, frame)
    bar:SetHeight(TITLE_H)
    bar:SetPoint("TOPLEFT"); bar:SetPoint("TOPRIGHT")
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() frame:StartMoving() end)
    bar:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        frame.moved = true
        ns.Panel.Reposition()
    end)
    frame.bar = bar
    frame.themeWatermark = true   -- the lists leave room below (Classic 2.0's filigree)
    ns.ThemeArt.BuildWindow(frame, bar)
    frame.title = Text(bar, 17, "heading")
    frame.title:SetText(L.ADDON_NAME)
    bar.close = closeButton(bar)
    frame.gear = CreateFrame("Button", nil, bar)
    frame.gear:SetSize(TITLE_H, TITLE_H)
    frame.gear:SetPoint("RIGHT", bar.close, "LEFT", 0, 0)
    frame.gear.icon = frame.gear:CreateTexture(nil, "ARTWORK")
    frame.gear.icon:SetSize(14, 14)
    frame.gear.icon:SetPoint("CENTER")
    frame.gear:SetScript("OnClick", function() ns.Options.Toggle() end)
    frame.gear:SetScript("OnEnter", function() paintGear(true) end)
    frame.gear:SetScript("OnLeave", function() paintGear(false) end)

    -- Loot and tier sets share the list. Shopping has its own panel.
    local body = CreateFrame("Frame", nil, frame)
    body:SetWidth(WIDTH)
    frame.body = body
    frame.baseWidth, frame.baseHeight = WIDTH, HEIGHT
    local controls = CreateFrame("Frame", nil, body)
    controls:SetAllPoints()
    frame.lootControls, frame.tiers = controls, buildTiers(body)
    frame.tabs = {
        tiers = Chip(bar, function() return L.TAB_TIERS end, tiers, function() Window.ShowTab("tiers") end, { dot = true }),
        shop = Chip(bar, function() return ns.ShoppingUI.TabLabel() end, function() return state.tab == "shop" end,
            function() Window.ShowTab("shop") end, { dot = true }),
        loot = Chip(bar, function() return L.TAB_LOOT end, function() return state.tab ~= "shop" and not tiers() end, function() Window.ShowTab("loot") end,
            { dot = true }),
    }
    frame.tabs.shop:SetPoint("RIGHT", frame.gear, "LEFT", -8, 0)
    frame.tabs.loot:SetPoint("RIGHT", frame.tabs.tiers, "LEFT", -CHIP_GAP, 0)
    frame.tabs.tiers:SetPoint("RIGHT", frame.tabs.shop, "LEFT", -CHIP_GAP, 0)
    frame.shop = ns.ShoppingUI.BuildPanel(frame)

    -- Row 1: class, specs, search.
    frame.rowNames = {}
    for i = 1, 3 do
        frame.rowNames[i] = Text(controls, 11, "muted")
        frame.rowNames[i]:SetPoint("LEFT", frame.body, "TOPLEFT", PAD, rowY(i) - CHIP_H / 2)
    end
    frame.classChip = Chip(controls, function() return className(currentClass()) end, function() return true end, nil,
        { menu = true })
    frame.classChip:SetScript("OnClick", function()
        frame.layoutMenu:Hide()
        frame.classMenu:SetShown(not frame.classMenu:IsShown())
    end)
    frame.classMenu = buildClassMenu()
    frame.classMenu:SetPoint("TOPLEFT", frame.classChip, "BOTTOMLEFT", 0, -2)
    frame.specChips = {}
    for i = 1, MAX_SPECS do
        frame.specChips[i] = Chip(body,
            function() local s = specAt(i); return s and L[Rules.SpecLabelKey(currentClass(), s)] or "" end,
            function() local s = specAt(i); return s ~= nil and Rules.SpecOf(currentClass()).id == s.id end,
            function(v) local s = specAt(i); if s then setSpec(s, v) end end, { segment = true })
    end
    local box = CreateFrame("EditBox", "ForeverLootFinderSearch", controls)
    box:SetSize(170, CHIP_H)
    box:SetPoint("TOPRIGHT", frame.body, "TOPRIGHT", -PAD, -(TITLE_H + 10))
    box:SetAutoFocus(false)
    box:SetTextInsets(22, CHIP_H, 0, 0)
    box.back = fill(box, "BACKGROUND")
    box.back:SetAllPoints()
    box.back:SetVertexColor(0, 0, 0, 0.45)
    box.edges = edges(box)
    box.icon = box:CreateTexture(nil, "OVERLAY")
    box.icon:SetTexture(SEARCH_ICON)
    box.icon:SetSize(13, 13)
    box.icon:SetPoint("LEFT", box, "LEFT", 6, 0)
    box.hint = Text(box, 12, "muted")
    box.hint:SetPoint("LEFT", box, "LEFT", 22, 0)
    box.hint:SetText(L.SEARCH)
    texts[#texts + 1] = { fs = box, size = 12, kind = "text" }
    styleText(texts[#texts])
    box.clear = closeButton(box, function()
        box:SetText("")
        box:ClearFocus()
    end)
    box.clear:SetSize(CHIP_H, CHIP_H)
    box.clear:Hide()
    box:SetScript("OnTextChanged", function(self)
        state.text = self:GetText() or ""
        self.hint:SetShown(state.text == "")
        self.clear:SetShown(state.text ~= "")
        Window.Update()
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    frame.search = box

    -- Row 1 on: where items come from. Row 2: the filters (and the search).
    local function setting(key) return function() return S(key) end, function(v) Settings.Set(key, v) end end
    local function chipsOf(list)
        local out = {}
        for _, f in ipairs(list) do
            local get, set = setting(f[1])
            out[#out + 1] = Chip(controls, function() return L[f[2]] end, get, set,
                { pick = f[1] == "filterDungeons" or f[1] == "filterRaids" })
        end
        return out
    end
    frame.sourceChips = chipsOf({ { "filterDungeons", "FILTER_DUNGEONS" }, { "filterRaids", "FILTER_RAIDS" },
        { "filterQuests", "FILTER_QUESTS" }, { "filterCrafting", "FILTER_CRAFTING" }, { "filterWorld", "FILTER_WORLD" },
        { "filterVendors", "FILTER_VENDORS" } })
    -- Dungeons and Raids: right-click picks instances (the count on the chip, the names in its tooltip).
    frame.pickMenu = buildPickMenu()
    for i, p in ipairs({ { "pickDungeons", false, "filterDungeons", "FILTER_DUNGEONS" },
            { "pickRaids", true, "filterRaids", "FILTER_RAIDS" } }) do
        local chip, key, raid, enable, label = frame.sourceChips[i], p[1], p[2], p[3], p[4]
        chip.label = function()
            local n = 0
            for _ in pairs(picked(key)) do n = n + 1 end
            return n > 0 and L.PICK_COUNT:format(L[label], n) or L[label]
        end
        chip.picker = CreateFrame("Button", nil, chip)
        chip.picker:SetSize(CHIP_H, CHIP_H)
        chip.picker:SetPoint("RIGHT")
        chip.picker:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        chip.picker:SetScript("OnClick", function() openPicks(chip, key, raid, enable) end)
        chip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        chip:SetScript("OnClick", function(self, button)
            if button == "RightButton" then return openPicks(self, key, raid, enable) end
            Settings.Set(enable, not S(enable))
            Window.Update()
        end)
        chip:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(L[label])
            local names = {}
            for name in pairs(picked(key)) do names[#names + 1] = name end
            table.sort(names)
            for _, name in ipairs(names) do GameTooltip:AddLine(name, 1, 1, 1) end
            GameTooltip:AddLine(L.PICK_HINT, 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        chip:SetScript("OnLeave", function() GameTooltip:Hide() end)
        chip:Relabel()
    end
    -- Inside a dungeon or raid: its name on the chip.
    local get, set = setting("filterHere")
    frame.hereChip = Chip(controls, function() return L.FILTER_HERE:format(ns.Source.PlaceName(ns.Source.Here())) end, get, set)
    frame.sourceChips[#frame.sourceChips + 1] = frame.hereChip
    frame.filterChips = chipsOf({ { "filterNow", "FILTER_NOW" }, { "filterBestArmor", "FILTER_BEST_ARMOR" },
        { "filterBetter", "FILTER_BETTER" }, { "filterAlternatives", "FILTER_ALTERNATIVES" },
        { "filterTankHit", "FILTER_TANK_HIT" } })
    frame.hitChip = frame.filterChips[#frame.filterChips]
    frame.altChip = frame.filterChips[4]
    frame.armorChip, frame.betterChip = frame.filterChips[2], frame.filterChips[3]
    frame.betterChip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.FILTER_BETTER_TIP)
        GameTooltip:Show()
    end)
    frame.betterChip:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Row 3: the slots, their name under them.
    buildSlots()
    frame.slotName = Text(body, 12, "accent")

    -- Row 4: count and sort.
    frame.count = Text(body, 14, "title")
    frame.count:SetPoint("TOPLEFT", frame.slotName, "BOTTOMLEFT", 0, -6)
    frame.sort = CreateFrame("Button", nil, body)
    frame.sort:SetSize(420, 18)
    frame.sort:SetPoint("LEFT", frame.count, "RIGHT", 14, 0)
    frame.sort.text = Text(frame.sort, 12, "accent")
    frame.sort.text:SetPoint("LEFT")
    frame.sort:SetScript("OnClick", function()
        local i = 1
        for k, v in ipairs(Filter.SORTS) do if v == sortChoice() then i = k end end
        chooseSort(Filter.SORTS[i % #Filter.SORTS + 1])
    end)
    -- Column headers right over the columns; points and item level sort (best first) on a click.
    frame.heads = {}
    for _, h in ipairs({ { "value", "COL_VALUE" }, { "verdict", "COL_VERDICT" }, { "points", "COL_POINTS", "POINTS" },
        { "ilvl", "COL_ILVL", "ILVL" } }) do
        local b = CreateFrame("Button", nil, body)
        b:SetSize(h[1] == "ilvl" and 45 or 80, 16)
        b.text = Text(b, 11, "muted", false)
        b.text:SetPoint("RIGHT")
        b.text:SetJustifyH("RIGHT")
        b.inset = PAD + SCROLL_W + COL[h[1]]
        b.key, b.label, b.sort = h[1], h[2], h[3]
        if b.sort then
            b:SetScript("OnClick", function(self)
                chooseSort(self.sort)
            end)
        end
        frame.heads[h[1]] = b
    end

    buildWorn()
    buildList()
    frame.footer = Text(body, 11, "muted")
    frame.footer:SetPoint("BOTTOMLEFT", frame.body, "BOTTOMLEFT", PAD, 8)
    frame.footer:SetPoint("BOTTOMRIGHT", frame.body, "BOTTOMRIGHT", -PAD, 8)

    Layouts.Build(frame, state, openRow, deltaText)
    frame:SetScript("OnHide", function() frame.layoutMenu:Hide() frame.classMenu:Hide() frame.pickMenu:Hide() end)
    frame:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "ForeverLootFinderWindow") end
    Window.Restyle()
end

-- ---------------------------------------------------------------------------
-- Updating
-- ---------------------------------------------------------------------------
local TOP_LIST = TITLE_H + 10 + 3 * (CHIP_H + 8) + SLOT_SIZE + 50

-- Places what comes and goes: the spec chips of the class, the worn row.
function Window.Relayout()
    if not frame then return end
    local class = currentClass()
    Layouts.Arrange(frame, TOP_LIST, SLOT_SIZE, PAD, TITLE_H)
    frame.lootControls:SetShown(not tiers())
    frame.tiers:SetShown(tiers())
    frame.classChip:Relabel()
    paintText(frame.classChip.text, nil, classColor(class))
    for i, chip in ipairs(frame.specChips) do
        chip:SetShown(specAt(i) ~= nil)
        chip:Relabel()
    end
    frame.rowNames[1]:SetText(frame.inlineSource and L.ROW_SEARCH or L.ROW_CLASS)
    frame.search:SetWidth(frame.inlineSource and WIDTH - 2 * PAD - LABEL_W or 170)
    if frame.inlineSource then
        Layouts.PortraitControls(frame)
    else
        local x = flow({ frame.classChip }, frame.body, PAD + LABEL_W, rowY(1)) + 6
        if tiers() then
            local group = frame.tiers
            group.class:SetText(className(class))
            x = PAD + math.max(LABEL_W, group.class:GetStringWidth() + 12)
            local right = flow(group.picks, frame.body, PAD, rowY(2), -1)
            flow({ group.upgrades }, frame.body, right + 12, rowY(2))
        end
        flow(frame.specChips, frame.body, x, rowY(1), -1)
    end
    frame.hereChip:SetShown(ns.Source.Here() ~= nil)
    frame.hereChip:Relabel()
    local right = flow(frame.sourceChips, frame.body, PAD + LABEL_W, rowY(2)) - CHIP_GAP
    if right > WIDTH - PAD then   -- a long dungeon name: cut it at the window's edge
        local w = frame.hereChip:GetWidth() - (right - (WIDTH - PAD))
        frame.hereChip:SetWidth(w)
        frame.hereChip.text:SetWidth(w - 26)
    end
    filterRow()
    Window.Update()
end

-- The options as a string: what the list shows (not the functions it calls).
local function signature(o)
    local parts = {}
    for k, v in pairs(o) do
        if type(v) == "table" then
            for r, on in pairs(v) do parts[#parts + 1] = k .. "." .. tostring(r) .. "=" .. tostring(on) end
        elseif type(v) ~= "function" then
            parts[#parts + 1] = k .. "=" .. tostring(v)
        end
    end
    table.sort(parts)
    return table.concat(parts, ";")
end


local function paintWorn()
    local w = frame.worn
    local slot = state.slot and Rules.SLOT[state.slot]
    w:SetShown(wornShown())
    if not wornShown() then return end
    w:ClearAllPoints()
    w:SetPoint("TOPLEFT", frame.body, "TOPLEFT", PAD, -frame.listTop)
    local list = Filter.WornIn(slot, state.invSlot)
    local item = list[1]
    w.label:SetText(L.WORN)
    w.link = item and item.link or nil
    w.icon:SetTexture(item and item.icon or Rules.SlotArt(slot))
    local name = item and (ns.Tiers.DisplayName(item.id, item.name) or "…") or L.EMPTY_SLOT
    if list[2] and list[2].name then name = name .. "  ·  " .. list[2].name end
    w.name:SetText(name)
    local q = item and item.quality and QUALITY[item.quality]
    paintText(w.name, q and nil or "muted", q)
    w.ilvl:SetText(item and item.ilvl and tostring(item.ilvl) or "")
    -- Its points for the best of the picked roles: what the list's differences start from.
    local best
    if item and item.stats then
        for role in pairs(roles()) do
            local fits, pts = Rules.ForRole(role, item.stats, currentClass())
            if fits and (not best or pts > best) then best = pts end
        end
    end
    w.points:SetText(best and tostring(math.floor(best + 0.5)) or "")
    w.back:SetVertexColor(0, 0, 0, 0.25)
    paintEdges(w.edges, colour("muted"), 0.35)
end

-- The list's rows from the offset on, as many as fit.
-- Only one row expands. Work back from the last row that must be
-- visible to find the earliest first row that still fits.
local function firstVisible(last, height, index, extra, rowHeight)
    local space = height + ROW_GAP
    for i = last, 1, -1 do
        space = space - rowHeight - ROW_GAP - (i == index and extra or 0)
        if space < 0 then return math.min(last, i + 1) end
    end
    return 1
end

local function arrangeList(top, narrow)
    frame.narrow = narrow
    local inset = narrow and ns.Panel.space or 0
    local list = frame.list
    list:ClearAllPoints()
    list:SetPoint("TOPLEFT", frame.body, "TOPLEFT", PAD, -top)
    list:SetPoint("BOTTOMRIGHT", frame.body, "BOTTOMRIGHT", -PAD - inset, FOOTER_H)
    frame.worn:SetPoint("TOPRIGHT", frame.body, "TOPRIGHT", -PAD - SCROLL_W - inset, -frame.listTop)
    for _, h in pairs(frame.heads) do
        h:SetShown(not narrow or h.sort ~= nil)
        h:SetPoint("TOPRIGHT", frame.body, "TOPRIGHT", -h.inset - inset, 18 - frame.listTop)
    end
    frame.sort:SetWidth(narrow and 194 or 420)
    local sort = (tiers() or searching()) and sortChoice() or Filter.SortFor(sortChoice(), state.slot)
    local label = L.SORT_BY:format(L["SORT_" .. sort])
    frame.sort.text:SetText(label .. (not narrow and sort ~= sortChoice() and ("  " .. L.SORT_POINTS_SLOT) or ""))
    if frame.inlineSource and frame.sort.text:GetStringWidth() > 365 then frame.sort.text:SetText(label) end
    return narrow and NARROW_H or ROW_H
end

function Window.Draw(reveal)
    if not frame then return end
    local list = frame.list
    local top = frame.listTop + (wornShown() and (ROW_H + 8) or 0)
    local height = frame:GetHeight() - top - FOOTER_H
    local opened, index, lines
    if state.open then
        for i, base in ipairs(entries) do
            if base.item.id == state.open then
                opened, index = base, i
                lines = details(opened)
                break
            end
        end
        if not opened then state.open = nil end
    end
    local rowHeight = arrangeList(top, frame.inlineSource and opened ~= nil and #opened.drops > 0)
    local extra = lines and (#lines * DETAIL_LINE + 6) or 0
    local limit = firstVisible(#entries, height, index, extra, rowHeight) - 1
    if reveal and index then
        local first = firstVisible(index, height, index, extra, rowHeight)
        state.offset = math.min(index - 1, math.max(first - 1, state.offset))
    end
    state.offset = math.max(0, math.min(limit, state.offset))
    local y, n = 0, 0
    for i = state.offset + 1, #entries do
        if y >= height or frame.narrow and y + rowHeight > height then break end
        n = n + 1
        local row = list.rows[n] or newRow(list)
        list.rows[n] = row
        local e = entries[i]
        arrangeRow(row, rowHeight)
        fillRow(row, e, i == index and lines or nil)
        Layouts.StyleRow(frame, row, i == index, i)
        local h = rowHeight + (i == index and extra or 0)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -y)
        row:SetPoint("TOPRIGHT", list, "TOPRIGHT", -SCROLL_W, -y)
        row:SetHeight(h)
        row:Show()
        y = y + h + ROW_GAP
    end
    for i = n + 1, #list.rows do list.rows[i]:Hide(); list.rows[i].entry = nil end
    Layouts.Preview(frame, opened or entries[state.offset + 1])
    ns.Panel.Show(frame, opened and #opened.drops > 0 and opened or nil, function() openRow(nil) end)
    local a = colour("accent")
    list.thumb:SetVertexColor(a[1], a[2], a[3], 0.8)
    list.thumb:SetShown(limit > 0)
    if limit > 0 then
        local total = #entries * (rowHeight + ROW_GAP) - ROW_GAP + extra
        local size = math.max(16, height * height / total)
        list.thumb:SetHeight(size)
        list.thumb:ClearAllPoints()
        list.thumb:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, -(height - size) * state.offset / limit)
    end
end

-- Runs the filter anew and draws.
local lastUpdate
function Window.Update()
    if not frame or not frame:IsShown() then return end
    local started = ns.perf and debugprofilestop()
    for _, chip in ipairs(chips) do paintChip(chip) end
    frame.classChip.fill:SetVertexColor(0, 0, 0, 0)
    paintText(frame.classChip.text, nil, classColor(currentClass()))
    frame.tabs.shop:Relabel()
    if state.tab == "shop" then
        ns.ShoppingUI.Refresh()
        return
    end
    if not tiers() then
        filterRow()
        pauseFilters(searching())
        paintSlots()
    end
    paintWorn()
    local best
    -- The loot tables load over several frames: the window is there at once.
    if not ns.Source.Ready() and not loading and not loadWhy then
        loading = true
        ns.Source.LoadAsync(function(ok, why)
            loading, loadWhy = false, not ok and why or nil
            Window.Update()
        end)
    end
    local a = colour("accent")
    frame.list.spinner.ring:SetVertexColor(a[1], a[2], a[3], 0.5)
    frame.list.spinner.spark:SetVertexColor(a[1], a[2], a[3], 1)
    frame.list.spinner:SetShown(loading)
    frame.list.showAll:Hide()
    if ns.Source.Ready() then
        local o, totals, available
        if tiers() then
            o = { spec = Rules.SpecOf(currentClass()).id, tier = state.tier, upgrades = state.tierUpgrades, sort = sortChoice() }
        else
            o = Filter.Options({ class = currentClass(), roles = roles(), text = state.text,
                slot = not searching() and state.slot or nil, invSlot = not searching() and state.invSlot or nil,
                better = not searching() and ownClass() and S("filterBetter") })
        end
        local runStart = ns.perf and debugprofilestop()
        if tiers() then
            entries, unknown, totals, available = ns.Tiers.List(o.tier, o.upgrades, o.sort)
            paintTiers(totals)
        else
            local chart = frame.chartTitle:IsShown()
            local mode = ownClass() and not searching() and "UPGRADES" or "POINTS"
            entries, unknown, best = Filter.Run(o, chart and mode)
        end
        if ns.perf then ns.perf.run = debugprofilestop() - runStart end
        -- Other filters, another list: back to its top (items arriving keep the place).
        local sig = signature(o)
        if sig ~= state.sig then
            state.sig, state.offset, state.open = sig, 0, nil
        end
        local empty = L.NOTHING
        if #entries == 0 and tiers() and state.tierUpgrades then
            local t = totals[state.tier]
            empty = unknown > 0 and L.TIERS_PENDING or t and t.equipped == t.size
                and L.TIERS_DONE:format(ns.Tiers.labels[state.tier]) or L.TIERS_NONE
            frame.list.showAll.label = L.TIERS_SHOW:format(available)
            frame.list.showAll:Relabel()
            frame.list.showAll:Show()
        end
        frame.list.empty:SetText(#entries == 0 and empty or "")
    else
        entries, unknown = {}, 0
        if tiers() then paintTiers() end
        frame.list.empty:SetText(loading and L.LOADING_TABLES or L["SOURCE_" .. (loadWhy or "NONE")])
    end
    Layouts.Refresh(frame, best, ownClass() and not searching(), currentClass())
    frame.count:SetText(L.HITS:format(#entries))
    local sort = (tiers() or searching()) and sortChoice() or Filter.SortFor(sortChoice(), state.slot)
    for _, b in pairs(frame.heads) do
        local label = L[b.label]
        if b.key == "points" and (tiers() or wornShown()) then label = L.COL_DELTA end
        b.text:SetText(label)
        if b.sort == sort then paintText(b.text, "accent") else paintText(b.text, "muted") end
    end
    local foot = ns.Source.Name() and L.SOURCE:format(ns.Source.Name()) or ""
    if tiers() then foot = L.TIERS_FOOT end
    if unknown > 0 then foot = foot .. "   ·   " .. L.UNKNOWN_ITEMS:format(unknown) end
    frame.footer:SetText(foot)
    Window.Draw()
    -- /flf perf: what each rebuild costs and how often it comes.
    if started and ns.perf.run then
        local now, p = GetTime(), Filter.perf or {}
        print(("|cff33ff99FLF perf|r update %.0f ms (filter %.0f, sort %.0f) · %d drops → %d rows, %d unknown · %s"):format(
            debugprofilestop() - started, ns.perf.run, p.sort or 0, p.items or 0, #entries, unknown,
            lastUpdate and ("%.1f s since the last"):format(now - lastUpdate) or "first"))
        lastUpdate, ns.perf.run = now, nil
    end
end

-- Fonts, colours and art from the theme.
function Window.Restyle()
    -- The sticky note, the add dialog and the dungeon window follow the theme with the window never opened.
    for _, t in ipairs(texts) do styleText(t) end
    ns.ShoppingUI.Restyle()
    ns.DungeonUI.Restyle()
    if not frame then return end
    ns.ThemeArt.StyleWindow(frame, frame.bar)
    paintGear()
    frame.title:ClearAllPoints()
    frame.title:SetPoint("LEFT", frame.bar, "LEFT", ns.ThemeArt.TextStart(TITLE_H) or PAD, 0)
    paintEdges(frame.search.edges, colour("muted"), 0.45)
    paintEdges(frame.classMenu.edges, colour("accent"), 0.8)
    for _, chip in ipairs(chips) do chip:Relabel() end
    frame.search.hint:SetText(L.SEARCH)
    for i, key in ipairs({ "ROW_CLASS", "ROW_SOURCES", "ROW_FILTERS" }) do frame.rowNames[i]:SetText(L[key]) end
    ns.Panel.Restyle()
    Window.Relayout()
end

-- Switching views closes popovers belonging to the previous view.
function Window.ShowTab(tab)
    state.tab, state.open = tab, nil
    ns.Panel.Show(frame, nil)
    frame.layoutMenu:Hide()
    frame.classMenu:Hide()
    frame.pickMenu:Hide()
    frame.body:SetShown(tab ~= "shop")
    frame.shop:SetShown(tab == "shop")
    Window.Relayout()
end

function Window.Open()
    if not frame then build() end
    frame:Show()
    Window.Restyle()
end

function Window.Toggle()
    if frame and frame:IsShown() then frame:Hide() else Window.Open() end
end

function Window.IsShown() return frame ~= nil and frame:IsShown() end

-- From the character window: that slot (and inventory slot), what is worn
-- compared.
function Window.OpenSlot(slotKey, invSlot)
    -- The own class and no search text: the list is about the slot's worn item.
    state.slot, state.invSlot, state.offset, state.open, state.class = slotKey, invSlot, 0, nil, nil
    if frame then
        if state.tab and state.tab ~= "loot" then Window.ShowTab("loot") end
        frame.search:SetText("")
    end
    if not S("filterBetter") then Settings.Set("filterBetter", true) end
    Window.Open()
end

-- Opens the i-th row's drops (the tests, the renderer's scenarios).
function Window.OpenEntry(i)
    local e = entries[i or 1]
    openRow(e and e.item.id or nil)
end

-- The tests.
function Window.Entries() return entries end
function Window.State() return state end
function Window.Frame() return frame end

Settings.OnChange(function(key)
    if key == "layout" then
        Window.Restyle()
        if state.open and Window.IsShown() then Window.Draw(true) end
        return
    end
    if key == nil or key == "theme" or key == "themeColors" then
        fontRetries = 0 -- a new theme's fonts get their own tries
        return Window.Restyle()
    end
    if not frame then return end
    if key == "roles" or key:find("^filter") or key == "sort" then Window.Relayout()
    elseif (key == "weights" or key == "dynamic") and Window.IsShown() then Window.Update() end
end)

Items.OnLoaded(function() if Window.IsShown() then Window.Update() end end)

-- Worn gear changes: the comparison too.
local events = CreateFrame("Frame")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:RegisterEvent("UI_SCALE_CHANGED")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("PLAYER_REGEN_ENABLED") -- the loot tables load once combat is over
events:RegisterEvent("TRACKED_RECIPE_UPDATE") -- the panel's "Track recipe"
events:RegisterEvent("PLAYER_ENTERING_WORLD")   -- into or out of a dungeon: the "only here" chip
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" or event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
        if Window.IsShown() then Window.Relayout() end
        return
    end
    if event == "PLAYER_REGEN_ENABLED" and loadWhy == "COMBAT" then loadWhy = nil end
    if Window.IsShown() then Window.Update() end
end)

-- A language switch relabels the chips, the search hint and the panel.
ns.Locale.OnChange(function() Window.Restyle() end)
