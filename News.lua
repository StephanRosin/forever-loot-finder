local ADDON, ns = ...
local L = ns.L

-- The announcement of a new theme: once per account, the standard popup, a
-- moment after the loading screen and out of combat. A fresh install is told
-- nothing; only a player who had this addon before sees it.
local News = {}
ns.News = News

News.VERSION = "classic2"   -- a fixed key, not the addon's version: a new announcement brings a new one
local SHOW_DELAY = 3        -- seconds: UIParent showing after the loading screen closes open windows
local DIALOG = "FOREVERLOOTFINDER_NEWS"

-- "Try it": the theme as the options' theme menu sets it (Themes.Switch, which
-- repaints). While the hub sets this addon's theme, its options instead, as
-- the options here offer then: the hub gives no way to set its theme.
-- Clicked in combat: switched once it is over.
local tryAfterCombat = false
function News.Try()
    local Lib = LibForeverThemes
    if Lib.Follows(ADDON) then return Lib.Hub().OpenOptions() end
    if InCombatLockdown() then tryAfterCombat = true; return end
    local ok, why = ns.Themes.Switch("CLASSIC2")
    if not ok and why then ns.Print(L["THEME_REFUSED_" .. why]) end
end

StaticPopupDialogs[DIALOG] = {
    text = "",
    button1 = "", button2 = CLOSE or OKAY or "OK",
    OnAccept = function() News.Try() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

function News.Due()
    return ns.DB().newsSeen ~= News.VERSION
end

local pending, waiting = false, false

local function show()
    if InCombatLockdown() then waiting = true; return end
    pending = false
    if not News.Due() then return end
    local dialog = StaticPopupDialogs[DIALOG]
    dialog.text = ("%s\n\n%s"):format(L.ADDON_NAME, L.NEWS_TEXT)
    dialog.button1 = L.NEWS_TRY
    -- Recorded only if it really showed, or it could never be seen.
    if StaticPopup_Show(DIALOG) then ns.DB().newsSeen = News.VERSION end
end

-- Settings saved before this login: an update. None: a fresh install, nothing to tell.
-- (Locale.lua may have made the table empty already; nothing stores into it before this.)
ns.On("ADDON_LOADED", function(_, name)
    if name ~= ADDON then return end
    if next(ns.DB()) == nil then ns.DB().newsSeen = News.VERSION end
end)

ns.On("LOADING_SCREEN_DISABLED", function()
    if pending or not News.Due() then return end
    pending = true
    C_Timer.After(SHOW_DELAY, show)
end)

ns.On("PLAYER_REGEN_ENABLED", function()
    if waiting then waiting = false; show() end
    if tryAfterCombat then tryAfterCombat = false; News.Try() end
end)
