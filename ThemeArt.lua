local ADDON, ns = ...

--[[---------------------------------------------------------------------------
ThemeArt.lua -- a window under a theme (the Data Bar's gold window): the
theme's backdrop with the theme's background colour over it, the rim on
every side, the title bar's colour and Pitwall's wedge in it, a framed
theme's frame around the rim and its banner as the title bar. Under Classic
the family's window (Forever Group Finder's, Combat Meter's FOREVER style):
dark body with rounded corners, the gold ring and soft shadow (Border.lua),
a gold shine up the title bar and a gold line under it.
-----------------------------------------------------------------------------]]
local ThemeArt = {}
ns.ThemeArt = ThemeArt

local Lib = LibForeverThemes

function ThemeArt.BuildWindow(frame, titleBar)
    frame.themeBack = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    frame.themeBack:SetAllPoints(frame)
    frame.bodyFill = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
    frame.bodyFill:SetAllPoints(frame)
    frame.rims = {}
    for i = 1, 4 do frame.rims[i] = frame:CreateTexture(nil, "BORDER", nil, 1) end
    frame.frameStrips = {}
    for i = 1, 4 do frame.frameStrips[i] = frame:CreateTexture(nil, "BORDER", nil, 2) end
    titleBar.fill = titleBar:CreateTexture(nil, "BACKGROUND")
    titleBar.fill:SetAllPoints(titleBar)
    titleBar.ends = {}
    for i = 1, 2 do titleBar.ends[i] = titleBar:CreateTexture(nil, "BACKGROUND") end
    titleBar.wedge = titleBar:CreateTexture(nil, "OVERLAY", nil, 6)
    titleBar.line = titleBar:CreateTexture(nil, "ARTWORK")
    titleBar.line:SetHeight(1)
    titleBar.line:SetPoint("BOTTOMLEFT")
    titleBar.line:SetPoint("BOTTOMRIGHT")
    frame.clip = {}
    -- Classic 2.0's big corners over the frame band (the top two on the title
    -- bar, which covers the window's own art) and its faint filigree under all text.
    frame.bigCorners = {}
    for i = 1, 4 do frame.bigCorners[i] = (i <= 2 and titleBar or frame):CreateTexture(nil, "OVERLAY", nil, 7) end
    frame.watermark = frame:CreateTexture(nil, "BORDER", nil, 0)
    -- Refit on every size change (folding, resizing, the add dialog's suggestions);
    -- a child of its own, as the note sets its window's OnSizeChanged itself.
    local watch = CreateFrame("Frame", nil, frame)
    watch:SetAllPoints(frame)
    watch:SetScript("OnSizeChanged", function() ThemeArt.FitExtras(frame) end)
end

-- Classic's window (Forever Group Finder's defaults).
local CLASSIC = {
    bg = { 0.047, 0.047, 0.055, 1 }, radius = 10, shadowSize = 9, shadowAlpha = 0.65,
    shine = { 1, 0.79, 0.19, 0.10 }, line = { 0.78, 0.59, 0.13, 0.45 },
}

local function paintBack(back, art)
    if not art.back then
        back:Hide()
        return
    end
    back:SetTexture(Lib.Texture(ns.Themes.Back(art)), "REPEAT", "REPEAT")
    if back.SetHorizTile then
        back:SetHorizTile(true)
        back:SetVertTile(true)
    end
    local tint = ns.Themes.Tint(art) or { 1, 1, 1, 1 }
    back:SetVertexColor(tint[1], tint[2], tint[3], tint[4])
    back:Show()
end

local function paintRims(rims, frame, c, size)
    local sides = { { "TOPLEFT", "TOPRIGHT", "SetHeight" }, { "BOTTOMLEFT", "BOTTOMRIGHT", "SetHeight" },
        { "TOPLEFT", "BOTTOMLEFT", "SetWidth" }, { "TOPRIGHT", "BOTTOMRIGHT", "SetWidth" } }
    for i, side in ipairs(sides) do
        local t = rims[i]
        t:ClearAllPoints()
        t:SetPoint(side[1], frame, side[1], 0, 0)
        t:SetPoint(side[2], frame, side[2], 0, 0)
        t[side[3]](t, size)
        t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    end
end

local function paintWedge(wedge, frame, art, height)
    if art.wedge then
        wedge:ClearAllPoints()
        wedge:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
        wedge:SetSize(height, height)
        wedge:SetTexture(Lib.Texture(art.wedge))
        wedge:SetTexCoord(0, Lib.WEDGE_PART, 0, 1)
        local c = ns.Themes.WedgeColor(art)
        wedge:SetVertexColor(c[1], c[2], c[3], c[4])
    end
    wedge:SetShown(art.wedge ~= nil)
end

-- The frame's four strips around the window's outside, the top and bottom
-- ones across the corners; its material repeats at its own size.
local function paintFrame(strips, frame, art)
    for _, s in ipairs(strips) do s:SetShown(art.frame ~= nil) end
    if not art.frame then return end
    local o = art.frameSize
    local spots = {
        { "TOPLEFT", -o, o, "TOPRIGHT", o, 0 },
        { "BOTTOMLEFT", -o, 0, "BOTTOMRIGHT", o, -o },
        { "TOPLEFT", -o, 0, "BOTTOMLEFT", 0, 0 },
        { "TOPRIGHT", 0, 0, "BOTTOMRIGHT", o, 0 },
    }
    for i, s in ipairs(strips) do
        local p = spots[i]
        s:ClearAllPoints()
        s:SetPoint("TOPLEFT", frame, p[1], p[2], p[3])
        s:SetPoint("BOTTOMRIGHT", frame, p[4], p[5], p[6])
        s:SetTexture(Lib.Texture(art.frame), "REPEAT", "REPEAT")
        s:SetHorizTile(true)
        s:SetVertTile(true)
        s:SetVertexColor(1, 1, 1, 1)
    end
end

-- A banner end's width per height of the bar (the file is half as wide as high).
local BANNER_END = 0.5
-- A repeating banner (Goblin's warning stripes) is only a strip this high
-- along the top: text on the stripes would not read.
local STRIPE_H = 5

-- The title bar as the theme's banner: stretched between its two ends (the
-- right one mirrored), or the stripes along the top. True when drawn.
local function paintBanner(bar, art)
    local fill, ends = bar.fill, bar.ends
    local h = bar:GetHeight()
    local withEnds = art.banner ~= nil and art.bannerEnd ~= nil
    for i, e in ipairs(ends) do
        e:SetShown(withEnds)
        if withEnds then
            local point = i == 1 and "TOPLEFT" or "TOPRIGHT"
            e:ClearAllPoints()
            e:SetPoint(point, bar, point, 0, 0)
            e:SetSize(math.floor(h * BANNER_END + 0.5), h)
            e:SetTexture(Lib.Texture(art.bannerEnd))
            if i == 1 then e:SetTexCoord(0, 1, 0, 1) else e:SetTexCoord(1, 0, 0, 1) end
        end
    end
    local tile = art.bannerTile == true
    fill:SetHorizTile(tile)
    fill:SetVertTile(tile)
    if not art.banner then return false end
    local inset = withEnds and math.floor(h * BANNER_END + 0.5) or 0
    fill:ClearAllPoints()
    fill:SetPoint("TOPLEFT", bar, "TOPLEFT", inset, 0)
    fill:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -inset, 0)
    fill:SetHeight(tile and STRIPE_H or h)
    fill:SetTexture(Lib.Texture(art.banner), tile and "REPEAT" or nil, tile and "REPEAT" or nil)
    fill:SetTexCoord(0, 1, 0, 1)
    fill:SetVertexColor(1, 1, 1, 1)
    fill:Show()
    return true
end

-- Where a title starts in a bar height high: past the theme's wedge or the
-- banner's end, nil without either.
function ThemeArt.TextStart(height)
    local art = ns.Themes.Art()
    if art and art.banner and art.bannerEnd then return math.floor(height * BANNER_END + 0.5) end
    if not (art and art.wedge) then return nil end
    return Lib.WedgeReach(height, height / 2) + Lib.TITLE_GAP
end

-- Big corners and filigree only on a window at least this high: not on one
-- folded to its title bar; the add dialog (about 85 px) keeps them while typing.
local BIG_H = 60
local WATERMARK_MAX, WATERMARK_LIFT = 180, 24

-- Classic 2.0's big corners (arms as wide as the frame band, at the band's
-- outer corners) and, on a window that asks (frame.themeWatermark), the
-- filigree low in the middle. Hidden under every other theme.
function ThemeArt.FitExtras(frame)
    local art = ns.Themes.Art() or {}
    local big = frame:GetHeight() >= BIG_H
    local large = big and art.ornamentLarge or nil
    local o = art.frameSize or 0
    for i, t in ipairs(frame.bigCorners) do
        t:SetShown(large ~= nil)
        if large then
            local point, m = ns.Corners.POINTS[i], ns.Corners.COORDS[i]
            t:ClearAllPoints()
            t:SetPoint(point, frame, point, (i == 1 or i == 3) and -o or o, i <= 2 and o or -o)
            local size = math.floor(o / art.ornamentLargeArm + 0.5)
            t:SetSize(size, size)
            t:SetTexture(Lib.Texture(large))
            t:SetTexCoord(m[1], m[2], m[3], m[4])
        end
    end
    local mark = big and frame.themeWatermark and art.watermark or nil
    frame.watermark:SetShown(mark ~= nil)
    if mark then
        local size = math.min(frame:GetWidth() * 0.7, WATERMARK_MAX)
        frame.watermark:ClearAllPoints()
        frame.watermark:SetPoint("BOTTOM", frame, "BOTTOM", 0, WATERMARK_LIFT)
        frame.watermark:SetSize(size, size)
        frame.watermark:SetTexture(Lib.Texture(mark))
        frame.watermark:SetAlpha(art.watermarkAlpha or 1)
    end
end

-- The scroll at a heading line's right end (Classic 2.0): texture and width
-- per height, or nil.
function ThemeArt.HeadingEnd()
    local art = ns.Themes.Art()
    if not (art and art.headingEnd) then return nil end
    return Lib.Texture(art.headingEnd), art.headingEndAspect
end

function ThemeArt.WindowRim()
    local art = ns.Themes.Art()
    return art and art.rimSize or 1
end

-- Cards (rows, chips): the options' panel under Classic; dark on Swiss and
-- Pitwall's black; a light shade elsewhere.
local CARD_SOLID, CARD_SHADE = { 0, 0, 0, 0.85 }, { 0, 0, 0, 0.3 }
function ThemeArt.CardColour()
    local art = ns.Themes.Art()
    if not art then return ns.Style.COLORS.panel end
    return art.strip and CARD_SOLID or CARD_SHADE
end

function ThemeArt.StyleWindow(frame, titleBar)
    local art = ns.Themes.Art()
    local classic = art == nil
    ThemeArt.FitExtras(frame)
    -- Classic's ring and shadow; a theme has its own rim (nothing drawn: style NONE, no shadow).
    ns.Border.Draw(frame, frame, { style = classic and "GOLD" or "NONE", size = 1, color = { 0, 0, 0, 1 },
        radius = classic and CLASSIC.radius or 0, shadow = classic, shadowSize = CLASSIC.shadowSize,
        shadowAlpha = CLASSIC.shadowAlpha })
    ns.Corners.Fit(frame.clip, frame, classic and ns.Corners.Clamp(CLASSIC.radius, frame:GetSize()) or 0,
        { frame.bodyFill, titleBar.fill })
    titleBar.line:SetShown(classic)
    if classic then
        frame.themeBack:Hide()
        frame.bodyFill:SetColorTexture(unpack(CLASSIC.bg))
        for _, r in ipairs(frame.rims) do r:Hide() end
        paintFrame(frame.frameStrips, frame, {})
        paintBanner(titleBar, {})
        titleBar.fill:ClearAllPoints()
        titleBar.fill:SetAllPoints(titleBar)
        local s = CLASSIC.shine
        titleBar.fill:SetColorTexture(1, 1, 1, 1)
        titleBar.fill:SetGradient("VERTICAL", CreateColor(s[1], s[2], s[3], 0), CreateColor(s[1], s[2], s[3], s[4]))
        titleBar.fill:Show()
        titleBar.line:SetColorTexture(unpack(CLASSIC.line))
        titleBar.wedge:Hide()
        return
    end
    for _, r in ipairs(frame.rims) do r:Show() end
    -- A colour texture after the gradient: no gradient left over.
    if titleBar.fill.SetGradient then
        titleBar.fill:SetGradient("VERTICAL", CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1))
    end
    paintBack(frame.themeBack, art)
    local bg = art.bg
    frame.bodyFill:SetColorTexture(bg[1], bg[2], bg[3], art.alpha / 100)
    paintRims(frame.rims, frame, ns.Themes.Rim(art) or { 0, 0, 0, 1 }, ThemeArt.WindowRim())
    paintFrame(frame.frameStrips, frame, art)
    if paintBanner(titleBar, art) then
        titleBar.wedge:Hide()
        return
    end
    titleBar.fill:ClearAllPoints()
    titleBar.fill:SetAllPoints(titleBar)
    if art.strip then titleBar.fill:SetColorTexture(unpack(art.strip)) end
    titleBar.fill:SetShown(art.strip ~= nil)
    paintWedge(titleBar.wedge, titleBar, art, titleBar:GetHeight())
end
