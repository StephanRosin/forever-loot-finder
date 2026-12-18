local ADDON, ns = ...

--[[---------------------------------------------------------------------------
Rules.lua -- facts of the game the filter needs and the client does not
answer: which class wears which armour and weapons (and from which level),
the roles of each class with their stat weights, and the slots.

Roles: an item fits a role when it has one stat the role wants and none it
excludes; its points for the role are its stats times the weights. Healing
and spell damage are separate stats in Forever (GetItemStats): a spell
damage item carries as much healing (it counts for healers too), a healing
item more healing than damage (it does not count for casters).
-----------------------------------------------------------------------------]]
local Rules = {}
ns.Rules = Rules

Rules.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
Rules.ROLES = { "HEAL", "CASTER", "TANK", "MELEE", "RANGED" }
-- What the window offers per class: its specs, each with a role (what it
-- wants, excludes, its main stat). A spec without a name of its own (id =
-- its role) is shown as the role.
Rules.SPECS = {
    WARRIOR = { { id = "ARMS", role = "MELEE" }, { id = "FURY", role = "MELEE" }, { id = "PROT", role = "TANK" } },
    PALADIN = { { id = "HOLY", role = "HEAL" }, { id = "PROT", role = "TANK" }, { id = "HOLYSHOCK", role = "MELEE" },
        { id = "UNSEALED", role = "MELEE" } },
    HUNTER = { { id = "TURRET", role = "RANGED" }, { id = "WEAVE", role = "RANGED" }, { id = "MELEE", role = "MELEE" } },
    ROGUE = { { id = "ASSA", role = "MELEE" }, { id = "COMBAT", role = "MELEE" }, { id = "SUB", role = "MELEE" } },
    PRIEST = { { id = "DISC", role = "HEAL" }, { id = "HOLY", role = "HEAL" }, { id = "SHADOW", role = "CASTER" } },
    SHAMAN = { { id = "ELE", role = "CASTER" }, { id = "ENH", role = "MELEE" }, { id = "RESTO", role = "HEAL" } },
    MAGE = { { id = "ARCANE", role = "CASTER" }, { id = "FIRE", role = "CASTER" }, { id = "FROST", role = "CASTER" },
        { id = "FFB", role = "CASTER" } },
    WARLOCK = { { id = "AFF", role = "CASTER" }, { id = "DEMO", role = "CASTER" }, { id = "DESTRO", role = "CASTER" },
        { id = "SMRUIN", role = "CASTER" } },
    DRUID = { { id = "BALANCE", role = "CASTER" }, { id = "CAT", role = "MELEE" }, { id = "BEAR", role = "TANK" },
        { id = "RESTO", role = "HEAL" } },
}

-- The roles of each class, in the order of its specs.
Rules.CLASS_ROLES = {}
for class, specs in pairs(Rules.SPECS) do
    local list, seen = {}, {}
    for _, spec in ipairs(specs) do
        if not seen[spec.role] then seen[spec.role], list[#list + 1] = true, spec.role end
    end
    Rules.CLASS_ROLES[class] = list
end

-- A spec's weights per point, from wowsims (github.com/wowsims/forever, MIT, 50a41dde, 2026-12-18):
-- the EP of its presets (ui/specs/*/presets.ts, druid/feral_ep.ts, druid/feralbear/ep.ts)
-- or, where it has none, simulated with its own sim on its test setups (mage, warlock: DPS EP;
-- protection paladin: threat EP; 60000 iterations). Put on our scale (healing, spell damage,
-- stamina or agility 1; melee attack power 0.5) and our stats: haste, expertise, armour
-- penetration and spell piercing have none. Generic attack power counts for hunters as ranged
-- too (wowsims' Pawn export). The priest healers' are set by hand there.
-- They replace the role's weights. Without: holy paladins, restoration shamans and druids.
Rules.SPEC_WEIGHTS = {
    ["WARRIOR:ARMS"] = { STR = 1.1, AGI = 0.88, AP = 0.5, DPS = 8.36, HIT = 2.52, CRIT = 1.16 },
    ["WARRIOR:FURY"] = { STR = 1.1, AGI = 0.85, AP = 0.5, DPS = 6.29, ODPS = 1.33, HIT = 0.84, CRIT = 1.13 },
    ["WARRIOR:PROT"] = { STA = 1, STR = 0.54, AGI = 0.51, AP = 0.23, DPS = 1.21, HIT = 0.05, CRIT = 0.38, DEF = 0.41, DODGE = 0.1, PARRY = 0.13, BLOCKVAL = 0.69, ARMOR = 0.07 },
    ["PALADIN:PROT"] = { SPELLDMG = 1, MP5 = 0.1, INT = 0.05, STA = 0.1, STR = 0.49, AGI = 0.3, AP = 0.21, HIT = 1.99, CRIT = 0.71, DEF = 0.19, DODGE = 0.21, PARRY = 0.09, BLOCK = 0.71 },
    ["PALADIN:HOLYSHOCK"] = { SPELLDMG = 1.235, MP5 = 0.01, INT = 0.89, STR = 1.2, AGI = 0.95, AP = 0.5, DPS = 7.01, HIT = 3.62, CRIT = 1.5 },
    ["PALADIN:UNSEALED"] = { SPELLDMG = 0.975, MP5 = 0.01, INT = 0.74, STR = 1.2, AGI = 0.95, AP = 0.5, DPS = 7.07, HIT = 3.88, CRIT = 1.37 },
    ["HUNTER:TURRET"] = { MP5 = 0.66, INT = 0.81, SPI = 0.21, AGI = 1, AP = 0.34, RAP = 0.34, RDPS = 3.29, HIT = 1.32, RHIT = 1.32, CRIT = 0.87, RCRIT = 0.87 },
    ["HUNTER:WEAVE"] = { MP5 = 0.1, INT = 0.44, SPI = 0.03, STR = 0.22, AGI = 1, AP = 0.39, RAP = 0.19, DPS = 2.93, RDPS = 1.63, HIT = 1.43, RHIT = 1.43, CRIT = 0.83, RCRIT = 0.83 },
    ["HUNTER:MELEE"] = { MP5 = 0.32, INT = 1.01, STR = 0.56, AGI = 1.47, AP = 0.71, RAP = 0.21, DPS = 6.62, ODPS = 1.59, RDPS = 0.34, HIT = 3.41, CRIT = 1.66 },
    ["ROGUE:ASSA"] = { STA = 0.01, STR = 0.55, AGI = 1.03, AP = 0.5, DPS = 4.22, ODPS = 2.08, HIT = 1.4, CRIT = 1.01 },
    ["ROGUE:COMBAT"] = { STA = 0.01, STR = 0.55, AGI = 0.98, AP = 0.5, DPS = 5.19, ODPS = 1.48, HIT = 1.19, CRIT = 0.84 },
    ["ROGUE:SUB"] = { STA = 0.01, STR = 0.55, AGI = 0.96, AP = 0.5, DPS = 5.24, ODPS = 1.14, HIT = 1.06, CRIT = 0.81 },
    ["PRIEST:DISC"] = { HEAL = 1, MP5 = 0.3, INT = 0.2, SPI = 0.12, CRIT = 0.59, SCRIT = 0.59 },
    ["PRIEST:HOLY"] = { HEAL = 1, MP5 = 0.6, INT = 0.32, SPI = 0.28, CRIT = 0.27, SCRIT = 0.27 },
    ["PRIEST:SHADOW"] = { SPELLDMG = 1, MP5 = 0.01, INT = 0.26, HIT = 1.2, SHIT = 1.2, CRIT = 0.99, SCRIT = 0.99 },
    ["SHAMAN:ELE"] = { SPELLDMG = 1, MP5 = 0.04, INT = 0.19, SPI = 0.02, HIT = 1.18, SHIT = 1.18, CRIT = 0.61, SCRIT = 0.61 },
    ["SHAMAN:ENH"] = { SPELLDMG = 0.69, INT = 1.1, SPI = 0.14, STR = 1.1, AGI = 0.77, AP = 0.5, DPS = 7.22, HIT = 3.85, CRIT = 1.46 },
    ["DRUID:BALANCE"] = { SPELLDMG = 1, MP5 = 0.08, INT = 0.23, SPI = 0.02, HIT = 1.15, SHIT = 1.15, CRIT = 0.72, SCRIT = 0.72 },
    ["DRUID:CAT"] = { MP5 = 0.15, INT = 0.1, SPI = 0.04, STR = 1.22, AGI = 1.38, AP = 0.5, FAP = 0.5, DPS = 4.43, HIT = 1.17, CRIT = 1.08 },
    ["DRUID:BEAR"] = { STA = 1, STR = 0.41, AGI = 0.4, AP = 0.19, FAP = 0.19, DPS = 2.63, HIT = 0.66, CRIT = 0.31, DEF = 1.68, DODGE = 0.2, ARMOR = 0.18 },
    ["MAGE:ARCANE"] = { SPELLDMG = 1, MP5 = 0.35, INT = 0.98, SPI = 0.28, HIT = 1.46, SHIT = 1.46, CRIT = 0.69, SCRIT = 0.69 },
    ["MAGE:FIRE"] = { SPELLDMG = 1, MP5 = 0.22, INT = 0.42, SPI = 0.1, HIT = 1.58, SHIT = 1.58, CRIT = 0.75, SCRIT = 0.75 },
    ["MAGE:FROST"] = { SPELLDMG = 1, MP5 = 0.84, INT = 0.55, SPI = 0.3, HIT = 1.46, SHIT = 1.46, CRIT = 0.59, SCRIT = 0.59 },
    ["MAGE:FFB"] = { SPELLDMG = 1, MP5 = 0.11, INT = 0.13, SPI = 0.01, HIT = 1.38, SHIT = 1.38, CRIT = 0.78, SCRIT = 0.78 },
    ["WARLOCK:AFF"] = { SPELLDMG = 1, MP5 = 0.11, INT = 0.26, HIT = 0.65, SHIT = 0.65, CRIT = 0.77, SCRIT = 0.77 },
    ["WARLOCK:DEMO"] = { SPELLDMG = 1, MP5 = 0.35, INT = 0.35, SPI = 0.09, HIT = 1.35, SHIT = 1.35, CRIT = 0.75, SCRIT = 0.75 },
    ["WARLOCK:DESTRO"] = { SPELLDMG = 1, MP5 = 0.31, INT = 0.34, SPI = 0.12, HIT = 1.12, SHIT = 1.12, CRIT = 0.72, SCRIT = 0.72 },
    ["WARLOCK:SMRUIN"] = { SPELLDMG = 1, MP5 = 0.3, INT = 0.34, SPI = 0.13, HIT = 1, SHIT = 1, CRIT = 0.8, SCRIT = 0.8 },
}

-- Specs that may be weighed the Loot Finder's own way instead (ForeverLootFinderDB.weightSource
-- ["CLASS:SPEC"] = "CLASSIC"): the priest healers' wowsims set by hand, tanks' for threat.
Rules.CLASSIC = { ["PRIEST:DISC"] = true, ["PRIEST:HOLY"] = true, ["WARRIOR:PROT"] = true, ["PALADIN:PROT"] = true,
    ["DRUID:BEAR"] = true }

-- The spec chosen for another class in the window (this session); the
-- player's own class: the character's (ForeverLootFinderChar.spec).
local chosen = {}

local function ownClass() return select(2, UnitClass("player")) end

-- The chosen spec of a class, else the first of the role stored before
-- specs (ForeverLootFinderChar.role), else its first.
function Rules.SpecOf(class)
    local specs = Rules.SPECS[class] or {}
    local char = class == ownClass() and ns.CharDB and ns.CharDB() or {}
    local id = char.spec or chosen[class]
    for _, spec in ipairs(specs) do if spec.id == id then return spec end end
    for _, spec in ipairs(specs) do if spec.role == char.role then return spec end end
    return specs[1]
end

-- The spec weighing a role: the chosen one when it has that role, else the class's first of it.
function Rules.Spec(class, role)
    local spec = Rules.SpecOf(class)
    if spec and spec.role == role then return spec end
    for _, s in ipairs(Rules.SPECS[class] or {}) do if s.role == role then return s end end
    return { id = role, role = role }
end

-- Another class's spec, for this session (the player's own: Settings.SetSpec).
function Rules.Choose(class, id) chosen[class] = id end

-- The locale key of a spec's name: its own, or its role's.
function Rules.SpecLabelKey(class, spec)
    if spec.id == spec.role then return Rules.RoleLabelKey(class, spec.role) end
    return "SPEC_" .. class .. "_" .. spec.id
end

-- The label of a role for a class: plain "DPS" when the class deals damage
-- one way only, "Melee DPS" / "Caster DPS" for shamans and druids.
local DAMAGE = { MELEE = "ROLE_MELEE_DPS", CASTER = "ROLE_CASTER_DPS", RANGED = "ROLE_DPS" }
function Rules.RoleLabelKey(class, role)
    if not DAMAGE[role] then return "ROLE_" .. role end
    local n = 0
    for _, r in ipairs(Rules.CLASS_ROLES[class] or {}) do if DAMAGE[r] then n = n + 1 end end
    return n > 1 and DAMAGE[role] or "ROLE_DPS"
end

-- GetItemStats' keys (without _SHORT) -> the short names below.
Rules.STAT_KEYS = {
    ITEM_MOD_STRENGTH = "STR", ITEM_MOD_AGILITY = "AGI", ITEM_MOD_STAMINA = "STA",
    ITEM_MOD_INTELLECT = "INT", ITEM_MOD_SPIRIT = "SPI",
    ITEM_MOD_SPELL_HEALING_DONE = "HEAL", ITEM_MOD_SPELL_DAMAGE_DONE = "SPELLDMG", ITEM_MOD_SPELL_POWER = "SPELLDMG",
    ITEM_MOD_MANA_REGENERATION = "MP5", ITEM_MOD_POWER_REGEN0 = "MP5",
    ITEM_MOD_ATTACK_POWER = "AP", ITEM_MOD_MELEE_ATTACK_POWER = "AP", ITEM_MOD_RANGED_ATTACK_POWER = "RAP",
    ITEM_MOD_FERAL_ATTACK_POWER = "FAP",
    ITEM_MOD_HIT_RATING = "HIT", ITEM_MOD_HIT_MELEE_RATING = "HIT", ITEM_MOD_HIT_RANGED_RATING = "RHIT",
    ITEM_MOD_HIT_SPELL_RATING = "SHIT",
    ITEM_MOD_CRIT_RATING = "CRIT", ITEM_MOD_CRIT_MELEE_RATING = "CRIT", ITEM_MOD_CRIT_RANGED_RATING = "RCRIT",
    ITEM_MOD_CRIT_SPELL_RATING = "SCRIT",
    ITEM_MOD_DEFENSE_SKILL_RATING = "DEF", ITEM_MOD_DODGE_RATING = "DODGE", ITEM_MOD_PARRY_RATING = "PARRY",
    ITEM_MOD_BLOCK_RATING = "BLOCK", ITEM_MOD_BLOCK_VALUE = "BLOCKVAL",
    ITEM_MOD_EXTRA_ARMOR = "ARMOR", RESISTANCE0_NAME = "ARMOR",
    ITEM_MOD_DAMAGE_PER_SECOND = "DPS",   -- off-hand and ranged weapons: ODPS, RDPS (Rules.HandDps)
    ITEM_MOD_FIRE_DAMAGE_DONE = "FIREDMG", ITEM_MOD_FROST_DAMAGE_DONE = "FROSTDMG",
    ITEM_MOD_SHADOW_DAMAGE_DONE = "SHADOWDMG", ITEM_MOD_NATURE_DAMAGE_DONE = "NATUREDMG",
    ITEM_MOD_ARCANE_DAMAGE_DONE = "ARCANEDMG", ITEM_MOD_HOLY_DAMAGE_DONE = "HOLYDMG",
}

-- Stats every caster and healer has no use for (hit and crit are generic in
-- Forever: casters use them too).
local PHYSICAL = { "STR", "AGI", "AP", "RAP", "FAP", "RHIT", "RCRIT", "MHIT", "MCRIT", "EXTRA", "DEF", "DODGE", "PARRY", "BLOCK", "BLOCKVAL" }
local MAGICAL = { "HEAL", "SPELLDMG", "MP5", "SHIT", "SCRIT" }

local function set(list, more)
    local s = {}
    for _, k in ipairs(list) do s[k] = true end
    for _, k in ipairs(more or {}) do s[k] = true end
    return s
end

-- Per role: weights per point as GetItemStats gives them (ratings: about 10
-- hit, 14 crit or 12 dodge per percent), the stats it wants (one is enough)
-- and excludes. main: the role's own stat, which an upgrade must not lose
-- (else it is an alternative: less healing but more spirit is the player's call).
Rules.PROFILES = {
    HEAL = {
        weights = { HEAL = 1, MP5 = 2.5, INT = 0.5, SPI = 0.4, CRIT = 0.5, SCRIT = 0.5, STA = 0.1 },
        want = set({ "HEAL", "MP5", "INT", "SPI" }), exclude = set(PHYSICAL), main = "HEAL",
    },
    CASTER = {
        weights = { SPELLDMG = 1, HIT = 1.2, SHIT = 1.2, CRIT = 0.7, SCRIT = 0.7, INT = 0.4, STA = 0.2, SPI = 0.1, MP5 = 0 },
        want = set({ "SPELLDMG", "HIT", "SHIT", "CRIT", "SCRIT", "INT" }), exclude = set(PHYSICAL), main = "SPELLDMG",
        healingItemsOut = true,
    },
    TANK = {
        weights = { STA = 1, ARMOR = 0.06, DEF = 1, DODGE = 1, PARRY = 0.6, BLOCK = 0.5, BLOCKVAL = 0.3, STR = 0.3,
            AGI = 0.6, HIT = 0.4, AP = 0.1, DPS = 1 },
        want = set({ "DEF", "DODGE", "PARRY", "BLOCK", "BLOCKVAL", "STA" }), exclude = set(MAGICAL),
    },
    MELEE = {
        weights = { STR = 1, AGI = 1, AP = 0.5, HIT = 1.2, CRIT = 1, STA = 0.2, DPS = 3, ODPS = 1 },
        -- Tank stats make it a tank's item, not a damage dealer's; a weapon stays one for its
        -- damage (Dal'Rend's Tribal Guardian: defense, off-hand DPS, the set's attack power).
        want = set({ "AP", "STR", "AGI", "HIT", "CRIT", "DPS", "ODPS" }),
        exclude = set(MAGICAL, { "DEF", "DODGE", "PARRY", "BLOCK", "BLOCKVAL" }),
        weaponKeeps = set({ "DEF", "DODGE", "PARRY" }),
    },
    RANGED = {
        weights = { AGI = 1, RAP = 0.5, AP = 0.5, HIT = 1.2, RHIT = 1.2, CRIT = 1, RCRIT = 1, INT = 0.2, MP5 = 0.5,
            STA = 0.2, RDPS = 3 },
        want = set({ "RAP", "AP", "AGI", "HIT", "RHIT", "CRIT", "RCRIT", "RDPS" }),
        exclude = set({ "HEAL", "SPELLDMG", "SHIT", "SCRIT", "DEF", "PARRY", "BLOCK", "BLOCKVAL" }),
    },
}

-- Per class: weights replace the role's (only where no spec has its own
-- SPEC_WEIGHTS, or for Rules.CLASSIC), want/exclude entries switch on
-- (true) or off (false). Bears cannot parry or block; paladin and shaman
-- damage and tank sets carry spell power.
-- Healing spirit in Forever: Meditation (priest) and Reflection (druid) keep 50% of the
-- regeneration while casting; a point of spirit then gives about 0.31 (priest, spirit/4
-- per tick) or 0.25 x 1.15 Living Spirit (druid, spirit/5) mana per 5 sec, at MP5's 2.5;
-- the priest's Spiritual Guidance adds 25% of spirit as healing.
-- Intellect is only a bigger pool and a little crit for them (no Illumination), half the base 0.5.
local HYBRID = { SPELLDMG = false, HEAL = false, MP5 = false, SHIT = false, SCRIT = false }
Rules.CLASS_PROFILES = {
    PRIEST = { HEAL = { weights = { SPI = 1.0, INT = 0.25 } } },
    DRUID = {
        HEAL = { weights = { SPI = 0.7, INT = 0.25 } },
        TANK = { want = { AGI = true, FAP = true, PARRY = false, BLOCK = false, BLOCKVAL = false } },
        MELEE = { want = { FAP = true }, exclude = { MP5 = false } },
    },
    PALADIN = {
        TANK = { weights = { SPELLDMG = 0.3, INT = 0.2, MP5 = 0.5 }, exclude = HYBRID, healingItemsOut = true },
        MELEE = { exclude = HYBRID, healingItemsOut = true },
        -- Illumination refunds a crit heal's mana: 1% crit is worth about 20 healing, Divine Intellect
        -- and ~30 int per 1% crit make intellect nearly a healing point (classic guides: int, crit before mp5).
        HEAL = { weights = { SPI = 0.1, INT = 0.9, CRIT = 1.2, SCRIT = 1.2 }, want = { SPI = false } },
    },
    SHAMAN = {
        MELEE = { exclude = HYBRID, healingItemsOut = true },
        HEAL = { weights = { SPI = 0.1 }, want = { SPI = false } },
    },
    ROGUE = { MELEE = { noMana = true } },
    WARRIOR = { MELEE = { noMana = true }, TANK = { noMana = true } },
    -- Melee hunters still cast from mana (wowsims weighs their intellect and mp5).
    HUNTER = { MELEE = { exclude = { MP5 = false } } },
}

-- Per spec: stats wanted beyond its role's (weaving hunters swing a strength two-hander).
Rules.SPEC_WANT = { ["HUNTER:WEAVE"] = { STR = true, DPS = true } }

local profiles, defaults = {}, {}

-- The player's own weights (options, "Advanced"): ForeverLootFinderDB.weights["CLASS:SPEC"] = { stat = weight },
-- only those that differ from the default.
local function custom(class, spec)
    local db = ns.DB and ns.DB().weights
    return db and db[tostring(class) .. ":" .. spec] or nil
end

-- The profile a role is weighed by for a class: that of its spec (Rules.Spec).
function Rules.Profile(class, role, plain)
    return Rules.SpecProfile(class, Rules.Spec(class, role).id, plain)
end

local function specEntry(class, id)
    for _, s in ipairs(Rules.SPECS[class] or {}) do if s.id == id then return s end end
    return { id = id, role = id }
end

-- A spec's profile: its role's rules with the class's overrides, the spec's
-- weights (else the role's with the class's), and the player's own weights;
-- plain: without them (the defaults the options show).
function Rules.SpecProfile(class, id, plain)
    local role = specEntry(class, id).role
    local key = tostring(class) .. ":" .. id
    local own = not plain and custom(class, id)
    if own then
        if profiles[key] then return profiles[key] end
        local d = Rules.SpecProfile(class, id, true)
        local p = setmetatable({ weights = {} }, { __index = d })
        for k, v in pairs(d.weights) do p.weights[k] = v end
        for k, v in pairs(own) do p.weights[k] = v end
        profiles[key] = p
        return p
    end
    if defaults[key] then return defaults[key] end
    local b = Rules.PROFILES[role]
    local o = Rules.CLASS_PROFILES[class] and Rules.CLASS_PROFILES[class][role] or {}
    local p = { weights = {}, want = {}, exclude = {}, main = b.main, schools = Rules.SpecSchools(class, id),
        healingItemsOut = b.healingItemsOut or o.healingItemsOut, noMana = o.noMana, weaponKeeps = b.weaponKeeps }
    for _, f in ipairs({ "weights", "want", "exclude" }) do
        for k, v in pairs(b[f]) do p[f][k] = v end
        for k, v in pairs(o[f] or {}) do p[f][k] = v or nil end
    end
    for k in pairs(Rules.SPEC_WANT[key] or {}) do p.want[k] = true end
    local sw = not Rules.IsClassic(class, id) and Rules.SPEC_WEIGHTS[key]
    if sw then
        -- What the role weighs and the spec does not stays at 0, there to be weighed (options).
        for k in pairs(p.weights) do p.weights[k] = 0 end
        for k, v in pairs(sw) do p.weights[k] = v end
    end
    defaults[key] = p
    return p
end

-- Sets one of the player's weights for a spec (the default again: dropped); no stat: all of it back.
function Rules.SetWeight(class, id, stat, weight)
    local db = ns.DB()
    db.weights = db.weights or {}
    local key = tostring(class) .. ":" .. id
    if stat then
        local t = db.weights[key] or {}
        local default = Rules.SpecProfile(class, id, true).weights[stat] or 0
        if weight and math.abs(weight - default) < 1e-6 then weight = nil end
        t[stat] = weight
        db.weights[key] = next(t) and t or nil
    else
        db.weights[key] = nil
    end
    if not next(db.weights) then db.weights = nil end
    profiles = {}
end

-- Whether a spec is weighed the Loot Finder's own way (Rules.CLASSIC) instead of wowsims'.
function Rules.IsClassic(class, id)
    local key = tostring(class) .. ":" .. id
    local db = ns.DB and ns.DB().weightSource
    return Rules.CLASSIC[key] and db and db[key] == "CLASSIC" or false
end

function Rules.SetSource(class, id, classic)
    local db = ns.DB()
    db.weightSource = db.weightSource or {}
    db.weightSource[tostring(class) .. ":" .. id] = classic and "CLASSIC" or nil
    if not next(db.weightSource) then db.weightSource = nil end
    profiles, defaults = {}, {}
end

-- Whether the player weighs the spec of this class and role differently.
function Rules.HasCustom(class, role) return custom(class, Rules.Spec(class, role).id) ~= nil end

-- All of the player's weights back to the defaults.
function Rules.ResetWeights()
    ns.DB().weights = nil
    profiles = {}
end

-- Talents that add hit to one school's spells (spell modifiers: GetSpellHitModifier leaves them out;
-- Suppression and Precision add to all spells and are in it). Values from wowsims Forever's trait curves.
-- GetSpellBonusDamage's school index: 2 holy, 6 shadow.
-- shortcut: a known talent counts at its last rank (the client tells known, not the rank); read the rank when asked.
Rules.SCHOOL_HIT_TALENTS = {
    { spell = 15260, school = 6, pct = 5 },      -- Shadow Focus
    { spell = 1309957, school = 2, pct = 18 },   -- Holy Precision
}
function Rules.SchoolHitTalent(school)
    local known = IsPlayerSpell or IsSpellKnown
    local hit = 0
    for _, t in ipairs(Rules.SCHOOL_HIT_TALENTS) do
        if school == t.school and known then
            local ok, has = pcall(known, t.spell)
            if ok and has then hit = hit + t.pct end
        end
    end
    return hit
end

-- Rating per percent at level 60 (wowsims, sim/core/base_stats_auto_gen.go).
Rules.RATING_PER_PCT = { HIT = 10, CRIT = 14, DODGE = 12, PARRY = 15, BLOCK = 5 }

-- Rotation weights stay fixed. Only the room for more hit depends on the character.
-- Combat rating indices and the raid boss caps in percent.
local caps = {
    CASTER = { hit = { HIT = true, SHIT = true }, cap = 17, crHit = 8, crCrit = 11 },
    MELEE = { hit = { HIT = true }, cap = 8, crHit = 6, crCrit = 9 },
    RANGED = { hit = { HIT = true, RHIT = true }, cap = 8, crHit = 7, crCrit = 10 },
}

-- Rating between the melee cap and each subsequent cap, at that interval's weight
-- (wowsims ui/specs/*/spec.ts, attack power = 0.5).
local dualWield = {
    ROGUE = { { cap = 27, weight = 1.53 } },
    ["WARRIOR:FURY"] = { { cap = 27, weight = 0.285 } },
    ["SHAMAN:ENH"] = { { cap = 20, weight = 1.12 }, { cap = 27, weight = 0.865 } },
}

local hidden
local function read(f, ...)
    if not f then return end
    local value = f(...)
    if issecretvalue and issecretvalue(value) then
        hidden = true
        return
    end
    return value
end

local function perPct(cr, bonus, fallback)
    local rating = read(GetCombatRating, cr) or 0
    return rating > 0 and bonus > 0 and rating / bonus or fallback
end

-- Read once per search. Keep the last complete snapshot when combat hides a value.
function Rules.ReadChar()
    if not (ns.Settings and ns.Settings.Get("dynamic") and GetCombatRatingBonus) then
        Rules.char = nil
        return
    end
    hidden = false
    local _, class = UnitClass("player")
    local char = { class = class }
    local modifiers = { CASTER = GetSpellHitModifier, MELEE = GetHitModifier, RANGED = GetRangedHitModifier }
    for _, role in ipairs(Rules.CLASS_ROLES[class] or {}) do
        local d = caps[role]
        if d then
            local spec = Rules.Spec(class, role).id
            local bonus = read(GetCombatRatingBonus, d.crHit) or 0
            local hit = bonus + (read(modifiers[role]) or 0)
            if class == "PRIEST" and spec == "SHADOW" then hit = hit + Rules.SchoolHitTalent(6) end
            local perHit = perPct(d.crHit, bonus, Rules.RATING_PER_PCT.HIT)
            local critBonus = read(GetCombatRatingBonus, d.crCrit) or 0
            local tiers = role == "MELEE" and read(OffhandHasWeapon) and (dualWield[class] or dualWield[class .. ":" .. spec])
            char[role] = {
                hit = d.hit, missing = math.max(0, d.cap - hit), over = (hit - d.cap) * perHit,
                hitPerPct = perHit, critPerPct = perPct(d.crCrit, critBonus, Rules.RATING_PER_PCT.CRIT),
                tiers = tiers, cap = d.cap,
            }
        end
    end
    if not hidden then Rules.char = char end
end

function Rules.Dynamic(class, role)
    local c = Rules.char
    if c and c.class == class then return c[role] end
end

-- The weighable stats in the options' order.
Rules.WEIGHT_KEYS = { "HEAL", "SPELLDMG", "MP5", "INT", "SPI", "STA", "STR", "AGI", "AP", "RAP", "FAP", "DPS", "ODPS", "RDPS",
    "HIT", "SHIT", "RHIT", "CRIT", "SCRIT", "RCRIT", "DEF", "DODGE", "PARRY", "BLOCK", "BLOCKVAL", "ARMOR" }

-- Armour (item class 4) subclasses and weapons (item class 2).
Rules.ARMOR, Rules.WEAPON = 4, 2
local CLOTH, LEATHER, MAIL, PLATE, SHIELD, LIBRAM, IDOL, TOTEM = 1, 2, 3, 4, 6, 7, 8, 9
Rules.ARMOR_TYPES = { CLOTH, LEATHER, MAIL, PLATE }

-- The best armour by class: { before 40, from 40 }.
Rules.BEST_ARMOR = {
    WARRIOR = { MAIL, PLATE }, PALADIN = { MAIL, PLATE },
    HUNTER = { LEATHER, MAIL }, SHAMAN = { LEATHER, MAIL },
    ROGUE = { LEATHER, LEATHER }, DRUID = { LEATHER, LEATHER },
    PRIEST = { CLOTH, CLOTH }, MAGE = { CLOTH, CLOTH }, WARLOCK = { CLOTH, CLOTH },
}
Rules.ARMOR_LEVEL = 40

Rules.EXTRA_ARMOR = {
    [SHIELD] = { WARRIOR = true, PALADIN = true, SHAMAN = true },
    [LIBRAM] = { PALADIN = true }, [IDOL] = { DRUID = true }, [TOTEM] = { SHAMAN = true },
}

-- Weapon subclasses a class can learn (Enum.ItemWeaponSubclass).
local W = { AXE1 = 0, AXE2 = 1, BOW = 2, GUN = 3, MACE1 = 4, MACE2 = 5, POLE = 6, SWORD1 = 7, SWORD2 = 8,
    STAFF = 10, FIST = 13, MISC = 14, DAGGER = 15, THROWN = 16, XBOW = 18, WAND = 19, FISHING = 20 }
local function weapons(...)
    local s = { [W.MISC] = true, [W.FISHING] = true }
    for _, k in ipairs({ ... }) do s[W[k]] = true end
    return s
end
Rules.WEAPONS = {
    WARRIOR = weapons("AXE1", "AXE2", "BOW", "GUN", "MACE1", "MACE2", "POLE", "SWORD1", "SWORD2", "STAFF", "FIST",
        "DAGGER", "THROWN", "XBOW"),
    PALADIN = weapons("AXE1", "AXE2", "MACE1", "MACE2", "POLE", "SWORD1", "SWORD2"),
    HUNTER = weapons("AXE1", "AXE2", "BOW", "GUN", "POLE", "SWORD1", "SWORD2", "STAFF", "FIST", "DAGGER", "THROWN",
        "XBOW"),
    ROGUE = weapons("BOW", "GUN", "MACE1", "SWORD1", "FIST", "DAGGER", "THROWN", "XBOW"),
    PRIEST = weapons("MACE1", "STAFF", "DAGGER", "WAND"),
    SHAMAN = weapons("AXE1", "AXE2", "MACE1", "MACE2", "STAFF", "FIST", "DAGGER"),
    MAGE = weapons("SWORD1", "STAFF", "DAGGER", "WAND"),
    WARLOCK = weapons("SWORD1", "STAFF", "DAGGER", "WAND"),
    DRUID = weapons("MACE1", "MACE2", "POLE", "STAFF", "FIST", "DAGGER"),   -- polearms: Forever
}
-- Classes that hold a weapon in the off hand.
Rules.DUAL_WIELD = { WARRIOR = true, ROGUE = true, HUNTER = true }

-- The slots: the inventory slots (the character window's), the item
-- equip locations that go there and the paper doll's empty-slot art.
Rules.SLOTS = {
    { key = "HEAD", inv = { 1 }, locs = { "INVTYPE_HEAD" }, art = "Head", frames = { "CharacterHeadSlot" } },
    { key = "NECK", inv = { 2 }, locs = { "INVTYPE_NECK" }, art = "Neck", frames = { "CharacterNeckSlot" } },
    { key = "SHOULDER", inv = { 3 }, locs = { "INVTYPE_SHOULDER" }, art = "Shoulder",
        frames = { "CharacterShoulderSlot" } },
    { key = "BACK", inv = { 15 }, locs = { "INVTYPE_CLOAK" }, art = "Chest", frames = { "CharacterBackSlot" } },
    { key = "CHEST", inv = { 5 }, locs = { "INVTYPE_CHEST", "INVTYPE_ROBE" }, art = "Chest",
        frames = { "CharacterChestSlot" } },
    { key = "WRIST", inv = { 9 }, locs = { "INVTYPE_WRIST" }, art = "Wrists", frames = { "CharacterWristSlot" } },
    { key = "HANDS", inv = { 10 }, locs = { "INVTYPE_HAND" }, art = "Hands", frames = { "CharacterHandsSlot" } },
    { key = "WAIST", inv = { 6 }, locs = { "INVTYPE_WAIST" }, art = "Waist", frames = { "CharacterWaistSlot" } },
    { key = "LEGS", inv = { 7 }, locs = { "INVTYPE_LEGS" }, art = "Legs", frames = { "CharacterLegsSlot" } },
    { key = "FEET", inv = { 8 }, locs = { "INVTYPE_FEET" }, art = "Feet", frames = { "CharacterFeetSlot" } },
    { key = "FINGER", inv = { 11, 12 }, locs = { "INVTYPE_FINGER" }, art = "Finger",
        frames = { "CharacterFinger0Slot", "CharacterFinger1Slot" } },
    { key = "TRINKET", inv = { 13, 14 }, locs = { "INVTYPE_TRINKET" }, art = "Trinket",
        frames = { "CharacterTrinket0Slot", "CharacterTrinket1Slot" } },
    { key = "MAINHAND", inv = { 16 }, locs = { "INVTYPE_WEAPON", "INVTYPE_WEAPONMAINHAND", "INVTYPE_2HWEAPON" },
        art = "MainHand", frames = { "CharacterMainHandSlot" } },
    { key = "OFFHAND", inv = { 17 }, locs = { "INVTYPE_SHIELD", "INVTYPE_HOLDABLE", "INVTYPE_WEAPONOFFHAND" },
        art = "SecondaryHand", frames = { "CharacterSecondaryHandSlot" } },
    { key = "RANGED", inv = { 18 }, locs = { "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN", "INVTYPE_RELIC" },
        art = "Ranged", frames = { "CharacterRangedSlot" } },
}
Rules.SLOT = {}
for _, slot in ipairs(Rules.SLOTS) do
    Rules.SLOT[slot.key] = slot
    slot.loc = {}
    for _, loc in ipairs(slot.locs) do slot.loc[loc] = true end
end

function Rules.SlotArt(slot)
    return "Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. slot.art
end

-- Whether an item of this equip location goes into the slot for the class
-- (a one-hander goes into the off hand only for those who dual wield).
function Rules.InSlot(slot, equipLoc, class)
    if slot.loc[equipLoc] then return true end
    return slot.key == "OFFHAND" and equipLoc == "INVTYPE_WEAPON" and Rules.DUAL_WIELD[class] == true
end

function Rules.SlotOf(equipLoc, class)
    for _, slot in ipairs(Rules.SLOTS) do
        if Rules.InSlot(slot, equipLoc, class) then return slot end
    end
end

function Rules.BestArmor(class, level)
    local best = Rules.BEST_ARMOR[class]
    if not best then return nil end
    return (level or 60) >= Rules.ARMOR_LEVEL and best[2] or best[1]
end

-- Whether the class can wear it: at `level` (nil: at the top level) for the
-- armour; weapons by what the class can learn.
function Rules.CanWear(class, classID, subClassID, equipLoc, level)
    if classID == Rules.ARMOR then
        if equipLoc == "INVTYPE_CLOAK" or subClassID == 0 then return true end
        local extra = Rules.EXTRA_ARMOR[subClassID]
        if extra then return extra[class] == true end
        local best = Rules.BestArmor(class, level)
        return best ~= nil and subClassID <= best
    elseif classID == Rules.WEAPON then
        local ok = Rules.WEAPONS[class]
        return ok ~= nil and ok[subClassID] == true
    end
    return false
end

-- Whether it is the class's best armour: only body armour counts (cloaks,
-- jewellery, shields and off-hands are no armour type).
-- Whether the class wears more than cloth (else "best armour" picks nothing out).
function Rules.HasArmorChoice(class)
    local best = Rules.BestArmor(class)
    return best ~= nil and best ~= CLOTH
end

function Rules.IsBestArmor(class, classID, subClassID, equipLoc, level)
    if classID ~= Rules.ARMOR or equipLoc == "INVTYPE_CLOAK" then return true end
    local isBody = false
    for _, t in ipairs(Rules.ARMOR_TYPES) do if t == subClassID then isBody = true end end
    if not isBody then return true end
    return subClassID == Rules.BestArmor(class, level)
end

-- An item's stats under the short names; nil stats give an empty table.
-- Second: whether it has stats no role weighs (resistances, health per 5).
function Rules.Stats(raw)
    local stats, other = {}, false
    for key, value in pairs(raw or {}) do
        local short = Rules.STAT_KEYS[(key:gsub("_SHORT$", ""))]
        if short and type(value) == "number" then
            stats[short] = (stats[short] or 0) + value
        elseif type(value) == "number" and value ~= 0 then
            other = true
        end
    end
    -- "Spell power" alone raises healing as well.
    local sp = raw and (raw.ITEM_MOD_SPELL_POWER_SHORT or raw.ITEM_MOD_SPELL_POWER)
    if type(sp) == "number" and not (raw.ITEM_MOD_SPELL_HEALING_DONE_SHORT or raw.ITEM_MOD_SPELL_HEALING_DONE) then
        stats.HEAL = (stats.HEAL or 0) + sp
    end
    -- Armour beyond the item's base ("+93 Armor"): shown for bear tanks.
    local bonus = raw and (raw.ITEM_MOD_EXTRA_ARMOR_SHORT or raw.ITEM_MOD_EXTRA_ARMOR)
    return stats, other, type(bonus) == "number" and bonus > 0 and bonus or nil
end

-- A weapon's DPS by hand (wowsims weighs them apart): a ranged weapon's is RDPS, an off-hand
-- weapon's (or a one-hander's in the off hand) ODPS, the rest DPS. Changes stats in place.
local RANGED_LOCS = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true }
function Rules.HandDps(stats, equipLoc, offHand)
    if not (stats and stats.DPS) then return stats end
    local key = RANGED_LOCS[equipLoc] and "RDPS"
        or (equipLoc == "INVTYPE_WEAPONOFFHAND" or offHand and equipLoc == "INVTYPE_WEAPON") and "ODPS"
    if key then stats[key], stats.DPS = stats.DPS, nil end
    return stats
end

-- The same stats with a one-hander's DPS as an off hand's (a copy; nil-safe).
function Rules.AsOffHand(stats, equipLoc)
    if not (stats and stats.DPS and equipLoc == "INVTYPE_WEAPON") then return stats end
    local copy = {}
    for k, v in pairs(stats) do copy[k] = v end
    return Rules.HandDps(copy, equipLoc, true)
end

Rules.SCHOOL_OF = { FIREDMG = "FIRE", FROSTDMG = "FROST", SHADOWDMG = "SHADOW", NATUREDMG = "NATURE",
    ARCANEDMG = "ARCANE", HOLYDMG = "HOLY" }

-- The schools a spec deals its spell damage in, with the share of it each carries (balance:
-- Starfire and Moonfire arcane, Wrath and Insect Swarm nature). Healers have none: holy damage
-- heals nothing.
Rules.SPEC_SCHOOLS = {
    ["MAGE:ARCANE"] = { ARCANE = 1 }, ["MAGE:FIRE"] = { FIRE = 1 }, ["MAGE:FROST"] = { FROST = 1 },
    ["MAGE:FFB"] = { FIRE = 1, FROST = 1 },
    ["WARLOCK:AFF"] = { SHADOW = 1 }, ["WARLOCK:DEMO"] = { SHADOW = 1 }, ["WARLOCK:DESTRO"] = { SHADOW = 1, FIRE = 1 },
    ["WARLOCK:SMRUIN"] = { SHADOW = 1 },
    ["PRIEST:SHADOW"] = { SHADOW = 1 },
    ["DRUID:BALANCE"] = { ARCANE = 0.62, NATURE = 0.38 },
    ["SHAMAN:ELE"] = { NATURE = 0.69, FIRE = 0.31 }, ["SHAMAN:ENH"] = { NATURE = 0.5, FIRE = 0.5 },
    ["PALADIN:PROT"] = { HOLY = 1 }, ["PALADIN:HOLYSHOCK"] = { HOLY = 2.06 / 2.47 }, ["PALADIN:UNSEALED"] = { HOLY = 1.59 / 1.95 },
}
function Rules.SpecSchools(class, id) return Rules.SPEC_SCHOOLS[tostring(class) .. ":" .. id] end

-- One school's spell damage counts as spell damage (by its share) for a spec of that school.
local function schoolDamage(p, stats)
    local own, best = p.schools or {}, 0
    for k, v in pairs(stats) do
        local share = own[Rules.SCHOOL_OF[k] or ""]
        if share then best = math.max(best, v * share) end
    end
    return best
end

-- A matching pair of physical and spell auras (e.g. Conviction's 2-piece)
-- grants one generic bonus. A physical-only aura still excludes casters.
local hitAndCrit = { "HIT", "CRIT" }
local function physicalHits(p, stats)
    if not (stats.MCRIT or stats.MHIT) then return stats end
    local out = {}
    for k, v in pairs(stats) do out[k] = v end
    for _, key in ipairs(hitAndCrit) do
        local melee, spell = "M" .. key, "S" .. key
        if out[melee] then
            local paired = out[melee] == out[spell]
            if paired or not p.exclude[melee] then
                out[key] = (out[key] or 0) + out[melee]
                out[melee] = nil
                if paired then out[spell] = nil end
            end
        end
    end
    return out
end

-- Room is signed: below zero the slot starts above the first cap. For a worn
-- item, subtract its own rating from today's total to find the same starting point.
local function hitPoints(d, hit, room, weight)
    if weight == 0 then return 0 end
    room = room or hit - d.over
    local counted = math.min(hit, math.max(0, room))
    local points = counted * weight
    if d.tiers then
        for _, tier in ipairs(d.tiers) do
            local limit = room + (tier.cap - d.cap) * d.hitPerPct
            local through = math.min(hit, math.max(0, limit))
            points = points + (through - counted) * tier.weight
            counted = through
        end
    end
    return points
end

local function parts(role, stats, class, room)
    local p, d = Rules.Profile(class, role), Rules.Dynamic(class, role)
    stats = physicalHits(p, stats)
    local list, hit, weightedHit = {}, 0, 0
    local school = schoolDamage(p, stats)
    if school > 0 and (p.weights.SPELLDMG or 0) > 0 then list[#list + 1] = { "SPELLDMG", school * p.weights.SPELLDMG } end
    for k, v in pairs(stats) do
        local w = p.weights[k] or 0
        if d and d.hit[k] then hit, weightedHit = hit + v, weightedHit + v * w
        elseif w ~= 0 and v ~= 0 then list[#list + 1] = { k, v * w } end
    end
    -- Extra attacks (Hand of Justice: 3% of swings bring one more) as much as that many percent of hit.
    -- shortcut: an extra attack counts like any swing (it is a main-hand one) and the cap does not touch it.
    if (stats.EXTRA or 0) > 0 and not p.exclude.EXTRA then
        local perPct = (p.weights.HIT or 0) * (d and d.hitPerPct or Rules.RATING_PER_PCT.HIT)
        if perPct > 0 then list[#list + 1] = { "EXTRA", stats.EXTRA * perPct } end
    end
    if hit > 0 then
        -- Share the cap proportionally if the player gave the two ratings different weights.
        local points = hitPoints(d, hit, room, weightedHit / hit)
        local key = stats.HIT and "HIT" or stats.SHIT and "SHIT" or "RHIT"
        if points > 0 then list[#list + 1] = { key, points } end
    end
    return list
end

-- The hit rating an item in a slot can still use for a role: what the worn one (the least of
-- several) gives back, plus what is missing to the cap; nil without dynamic weights.
function Rules.HitRoom(role, class, wornList)
    local d = Rules.Dynamic(class, role)
    if not d then return nil end
    local worn
    for _, w in ipairs(wornList or {}) do
        local h = 0
        local ws = w.stats and physicalHits(Rules.Profile(class, role), w.stats) or {}
        for k in pairs(d.hit) do h = h + (ws[k] or 0) end
        worn = math.min(worn or h, h)   -- shortcut: the ring or trinket least in hit, not the one replaced
    end
    local room = (wornList and wornList.empty and 0 or worn or 0) - d.over
    return d.tiers and room or math.max(0, room)
end

-- An item's points and main stat for a role, fitting or not.
function Rules.Points(role, stats, class, room)
    local p = Rules.Profile(class, role)
    local points = 0
    for _, part in ipairs(parts(role, stats, class, room)) do points = points + part[2] end
    local main = p.main and (stats[p.main] or 0) or nil
    if main and p.main == "SPELLDMG" then main = main + schoolDamage(p, stats) end
    return points, main
end

-- The same, biggest first (the tooltip's sum).
function Rules.PointParts(role, stats, class, room)
    local list = parts(role, stats, class, room)
    table.sort(list, function(x, y) return x[2] > y[2] end)
    return list
end

-- How an item serves a role of a class: fits (a wanted stat, no excluded
-- one), its points and its main stat. A healing item (more healing than
-- damage) is out for casters; a school's damage is out for all but its casters
-- (two schools, one of them its own: Robe of Winter Night's frost and shadow serve a shadow priest).
function Rules.ForRole(role, stats, class, room)
    local p = Rules.Profile(class, role)
    stats = physicalHits(p, stats)
    -- Its schools serve a spec only while it weighs spell damage (a cat druid's do not).
    local own = (p.weights.SPELLDMG or 0) > 0 and p.schools or {}
    local fits, school, foreign = false, (p.weights.SPELLDMG or 0) > 0 and schoolDamage(p, stats) or 0, false
    for k, v in pairs(stats) do
        local s = Rules.SCHOOL_OF[k]
        if s then
            if own[s] then fits = true else foreign = true end
        else
            local weaponKept = p.weaponKeeps and p.weaponKeeps[k] and ((stats.DPS or 0) > 0 or (stats.ODPS or 0) > 0)
            if p.exclude[k] and not weaponKept then return false, 0, 0 end
            if p.want[k] and v > 0 then fits = true end   -- a stat taken away (Mindtap's intellect) is no reason
        end
    end
    if foreign and school == 0 then return false, 0, 0 end
    if p.healingItemsOut and (stats.HEAL or 0) > (stats.SPELLDMG or 0) + school then return false, 0, 0 end
    -- No mana: more intellect and spirit than strength and agility is someone else's item.
    if p.noMana and (stats.INT or 0) + (stats.SPI or 0) > (stats.STR or 0) + (stats.AGI or 0) + (stats.AP or 0) / 2 then
        return false, 0, 0
    end
    local points, main = Rules.Points(role, stats, class, room)
    return fits, points, main
end

-- Effects ("Use:", "Equip:", "Chance on hit:") are text, not stats: words
-- in them tell which roles they serve. Lower case, found as plain text.
Rules.EFFECT_WORDS = {
    enUS = {
        HEAL = { "healing", "heals", "heal ", "mana" },
        CASTER = { "spell", "magical", "mana" },
        TANK = { "armor", "dodge", "parry", "block", "defense", "threat" },
        MELEE = { "attack power", "melee", "weapon", "strength", "agility", "rage", "energy" },
        RANGED = { "attack power", "ranged", "agility" },
        damage = "damage",
    },
    deDE = {
        HEAL = { "heil", "mana" },
        CASTER = { "zauber", "magisch", "mana" },
        TANK = { "rüstung", "ausweichen", "parier", "block", "verteidigung", "bedrohung" },
        MELEE = { "angriffskraft", "nahkampf", "waffe", "stärke", "beweglichkeit", "wut", "energie" },
        RANGED = { "angriffskraft", "distanz", "fernkampf", "beweglichkeit" },
        damage = "schaden",
    },
}
-- Spell schools, and which classes cast them: "damage done by Fire spells"
-- serves casters of those classes only.
Rules.SCHOOL_WORDS = {
    enUS = { FIRE = "fire", FROST = "frost", SHADOW = "shadow", NATURE = "nature", ARCANE = "arcane", HOLY = "holy" },
    deDE = { FIRE = "feuer", FROST = "frost", SHADOW = "schatten", NATURE = "natur", ARCANE = "arkan", HOLY = "heilig" },
}
Rules.CLASS_SCHOOLS = {
    MAGE = { FIRE = true, FROST = true, ARCANE = true }, WARLOCK = { FIRE = true, SHADOW = true },
    PRIEST = { SHADOW = true, HOLY = true }, DRUID = { NATURE = true, ARCANE = true },
    SHAMAN = { NATURE = true }, PALADIN = { HOLY = true },
}

-- A chance on hit comes from weapon blows.
Rules.PROC_ROLES = { TANK = true, MELEE = true, RANGED = true }

-- Trinkets' "Use:" effects as stats, read by hand from Wowhead's Forever tooltips:
-- [id] = { seconds it lasts, cooldown in seconds, stats while it lasts }. Mana
-- given at once is MANA (spread over the cooldown as mp5). A bonus that wears
-- off with each cast or hit counts with its average. Effects no stat can stand
-- for (stuns, pets, teleports, absorbs, direct heals) are left out. Percent
-- effects ("crit chance by 5%") as rating (pct). Generic attack power is AP alone:
-- hunters' AP weight holds its ranged part already.
local function pct(stat, percent) return percent * Rules.RATING_PER_PCT[stat] end
Rules.ON_USE = {
    [18820] = { 15, 90, { HEAL = 175, SPELLDMG = 175 } },          -- Talisman of Ephemeral Power
    [20636] = { 15, 90, { HEAL = 350 } },                          -- Hibernation Crystal
    [23046] = { 20, 120, { HEAL = 130, SPELLDMG = 130 } },         -- The Restrained Essence of Sapphiron
    [21473] = { 30, 180, { SPELLDMG = 50 } },                      -- Eye of Moam
    [274615] = { 30, 360, { HEAL = 19, SPELLDMG = 19 } },          -- Heart of the Primeval
    [249469] = { 15, 300, { FROSTDMG = 29, SHADOWDMG = 29 } },     -- Frozen Heart of the Mountain
    [19950] = { 20, 120, { HEAL = 204, SPELLDMG = 102 } },         -- Zandalarian Hero Charm (falls per cast)
    [23047] = { 30, 120, { HEAL = 190 } },                         -- Eye of the Dead (450 on 5 of ~12 heals)
    [22678] = { 10, 60, { HEAL = 150, SPELLDMG = 80 } },           -- Talisman of Ascendance (stacks up)
    [11819] = { 0, 900, { MANA = 630 } },                          -- Second Wind
    [18371] = { 120, 420, { MANA = 1250, INT = -60 } },            -- Mindtap Talisman (-60 int for 2 min)
    [20512] = { 0, 300, { MANA = 340 } },                          -- Sanctified Orb
    [23027] = { 0, 180, { MANA = 500 } },                          -- Warmth of Forgiveness
    [20503] = { 0, 600, { MANA = 396 } },                          -- Enamored Water Spirit
    [11832] = { 0, 360, { MANA = 600 } },                          -- Burst of Knowledge (-150 on ~4 casts)
    [272439] = { 15, 360, { SPI = 72 } },                          -- Serenity Field
    [270226] = { 15, 300, { STR = 16, AGI = 16, STA = 16, INT = 16, SPI = 16 } }, -- Golden Banana
    [280071] = { 30, 300, { AGI = 33 } },                          -- Flamebreak Talisman
    [249470] = { 15, 300, { AP = 55 } },                 -- Molten Heart of the Mountain
    [21180] = { 20, 120, { AP = 280 } },                -- Earthstrike
    [23041] = { 20, 120, { AP = 260 } },                -- Slayer's Crest
    [23570] = { 20, 120, { AP = 357 } },                -- Jom Gabbar (65 more every 2 sec)
    [13965] = { 20, 300, { CRIT = pct("CRIT", 5) } },               -- Blackhand's Breadth
    [272438] = { 8, 360, { CRIT = pct("CRIT", 5) } },               -- Weakness Analyzer (spells and attacks; until a crit)
    [13968] = { 20, 300, { SHIT = pct("HIT", 7) } },                -- Eye of the Beast
    [19952] = { 15, 180, { SCRIT = pct("CRIT", 10) } },             -- Gri'lek's Charm of Valor
    [13966] = { 15, 300, { STA = 62 } },                           -- Mark of Tyranny (620 health)
    [15873] = { 126, 600, { STA = 40, STR = -10, AGI = -10 } },    -- Ragged John's Neverending Cup
    [11811] = { 20, 360, { ARMOR = 520 } },                        -- Smoking Heart of the Mountain
    [19345] = { 20, 300, { ARMOR = 500 } },                        -- Aegis of Preservation
    [19948] = { 20, 120, { ARMOR = 1000, DEF = 15 } },             -- Zandalarian Hero Badge (falls per hit)
    [23040] = { 20, 120, { BLOCKVAL = 235 } },                     -- Glyph of Deflection
    [18370] = { 6, 360, { DODGE = pct("DODGE", 20) } },             -- Vigilance Charm (until 3 dodges)
    [274386] = { 20, 300, { DODGE = pct("DODGE", 3) } },            -- Toy Soldier
    [280060] = { 15, 300, { DODGE = pct("DODGE", 5) } },            -- Lucky Shovelnose Tuft
    [272440] = { 15, 360, { BLOCK = pct("BLOCK", 8) } },            -- Defender's Grip Stabilizer
}
-- Not used every time it is ready: the share counted.
Rules.USE_SHARE = 0.75

-- Adds an item's "Use:" effect to its stats (averaged over the cooldown); true when it had one.
function Rules.AddUse(id, stats)
    local use = Rules.ON_USE[id]
    if not (use and stats) then return false end
    local dur, cd, bonus = use[1], use[2], use[3]
    for k, v in pairs(bonus) do
        if k == "MANA" then
            stats.MP5 = (stats.MP5 or 0) + v / cd * 5 * Rules.USE_SHARE
        else
            stats[k] = (stats[k] or 0) + v * dur / cd * Rules.USE_SHARE
        end
    end
    return true
end

-- The roles an item's effects serve ({ HEAL = true, ... }), or nil when no
-- word matched: a plain effect ("deals 300 nature damage") may serve anyone.
-- A school the class does not cast leaves an empty set: it serves none.
function Rules.EffectRoles(effects, locale, class)
    local words = Rules.EFFECT_WORDS[locale] or Rules.EFFECT_WORDS.enUS
    local roles, any = {}, false
    for _, e in ipairs(effects or {}) do
        if e.kind == "PROC" then
            for role in pairs(Rules.PROC_ROLES) do roles[role] = true end
            any = true
        else
            local text = e.text:lower()
            local found = {}
            for role, list in pairs(words) do
                for _, w in ipairs(type(list) == "table" and list or {}) do
                    if text:find(w, 1, true) then found[role] = true end
                end
            end
            -- "Healing done by spells" serves healers, not casters (as healing items).
            if found.HEAL and found.CASTER and not (text:find(words.damage, 1, true) or text:find("mana", 1, true)) then
                found.CASTER = nil
            end
            if found.CASTER and class then
                local mine = Rules.CLASS_SCHOOLS[class] or {}
                for school, w in pairs(Rules.SCHOOL_WORDS[locale] or Rules.SCHOOL_WORDS.enUS) do
                    if text:find(w, 1, true) and not mine[school] then found.CASTER, any = nil, true end
                end
            end
            for role in pairs(found) do roles[role], any = true, true end
        end
    end
    return any and roles or nil
end

-- Stats from the client's spell data (ItemSets.lua, EquipStats.lua): a key ending in % is a
-- percent, made rating like Use: effects (MCRIT% -> MCRIT). nil -> nil.
function Rules.DataStats(raw)
    if not raw then return nil end
    local stats = {}
    for k, v in pairs(raw) do
        local key = k:match("^(.-)%%$")
        if key then v = pct(key:gsub("^[MS](.*IT)$", "%1"), v) end
        stats[key or k] = (stats[key or k] or 0) + v
    end
    return stats
end

-- An item's "Equip:" stats added to what GetItemStats gives, never over it: a stat it has
-- already is the same effect (Forever's ratings); it leaves out percent effects (Blackhand's
-- Breadth's 1% crit). In place; returns stats.
function Rules.AddEquipStats(stats, equip)
    for k, v in pairs(equip or {}) do
        if stats[k] == nil then stats[k] = v end
    end
    return stats
end

-- A copy of stats with more added (nil more: stats itself).
function Rules.AddStats(stats, more)
    if not more or next(more) == nil then return stats end
    local sum = {}
    for k, v in pairs(stats or {}) do sum[k] = v end
    for k, v in pairs(more) do sum[k] = (sum[k] or 0) + v end
    return sum
end

-- Whether the item has any stat a role could weigh (else: unclear, its
-- effects are not stats, as a trinket's "Use:"). Armour alone is every armour
-- piece's base, no stat, unless a "Use:" gives it (onUse: Smoking Heart of the Mountain).
function Rules.HasStats(stats, onUse)
    for k in pairs(stats) do
        if k ~= "ARMOR" or onUse then return true end
    end
    return false
end
