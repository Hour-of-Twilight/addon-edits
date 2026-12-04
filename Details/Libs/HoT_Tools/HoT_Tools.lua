-- HoT: version 2 (hot-addon-mcp 0.4.1 review). Archetypes now come from GetUnitSubclass (the aura check is
-- kept as a fallback), Savage is included, and colours come from HoT's RAID_CLASS_COLORS through Details' own
-- class colour table, so Timewalker is HoT's orange and the class colour options change the bars.
local HoT_Tools, old_minor = LibStub:NewLibrary("HoT_Tools", "2")

if not HoT_Tools then return end

HoT_Tools.PLAYER_SUBCLASS_CACHE = HoT_Tools.PLAYER_SUBCLASS_CACHE or {}

-- Details' call sites use these short tokens; HoT's own tokens (RAID_CLASS_COLORS, CLASS_SORT_ORDER) are the values.
HoT_Tools.HOT_TOKEN = {
    TIMEWALKER = "TIMEWALKER",
    WARDEN     = "SUB_WARDEN",
    HISTORIAN  = "SUB_HISTORIAN",
    WEAVER     = "SUB_WEAVER",
    WATCHER    = "SUB_WATCHER",
    RANGER     = "SUB_RANGER",
    SAVAGE     = "SUB_SAVAGE",
}

-- archetype id (GetUnitSubclass) -> short token
local ARCHETYPE_BY_ID = {
    [12] = "TIMEWALKER", [13] = "WARDEN", [14] = "HISTORIAN", [15] = "WEAVER",
    [16] = "WATCHER",    [17] = "RANGER", [18] = "SAVAGE",
}

-- HoT token -> archetype id (for GetTimewalkerSubclassIcon)
HoT_Tools.ARCHETYPE_IDS = {
    TIMEWALKER = 12, SUB_WARDEN = 13, SUB_HISTORIAN = 14, SUB_WEAVER = 15,
    SUB_WATCHER = 16, SUB_RANGER = 17, SUB_SAVAGE = 18,
}

-- HoT tokens in HoT's order, for class lists (Details' class colour options)
HoT_Tools.HOT_TOKENS = {
    "TIMEWALKER", "SUB_WARDEN", "SUB_HISTORIAN", "SUB_WEAVER", "SUB_WATCHER", "SUB_RANGER", "SUB_SAVAGE",
}

-- HoT's default colours, used only if RAID_CLASS_COLORS lacks an entry
local DEFAULT_COLORS = {
    TIMEWALKER    = {1.00, 0.49, 0.04},
    SUB_WARDEN    = {0.78, 0.61, 0.43},
    SUB_HISTORIAN = {1.00, 1.00, 1.00},
    SUB_WEAVER    = {0.41, 0.80, 0.94},
    SUB_WATCHER   = {1.00, 0.96, 0.41},
    SUB_RANGER    = {0.67, 0.83, 0.45},
    SUB_SAVAGE    = {0.77, 0.12, 0.23},
}

-- archetype aura names (legacy detection, used only when GetUnitSubclass can't answer)
HoT_Tools.SUBCLASS_NAMES = {
    ['Warden'] = "WARDEN",
    ['Historian'] = "HISTORIAN",
    ['Weaver'] = "WEAVER",
    ['Watcher'] = "WATCHER",
    ['Ranger'] = "RANGER",
    ['Savage'] = "SAVAGE",
}

function HoT_Tools:GetDefaultColor(hotToken)
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[hotToken]
    if c then return c.r, c.g, c.b end
    local d = DEFAULT_COLORS[hotToken] or DEFAULT_COLORS.TIMEWALKER
    return d[1], d[2], d[3]
end

-- Details' class colour table (profile "class_colors", edited by its class colour options) gets an entry for
-- every HoT token, so the options can list and change them. Profiles saved before this have none.
local ensured
function HoT_Tools:EnsureDetailsColors()
    local colors = _G._detalhes and _G._detalhes.class_colors
    if colors and colors ~= ensured then
        for hotToken in pairs(DEFAULT_COLORS) do
            if type(colors[hotToken]) ~= "table" then
                local r, g, b = self:GetDefaultColor(hotToken)
                colors[hotToken] = {r, g, b}
            end
        end
        ensured = colors
    end
    return colors
end

-- CLASS_COLORS[shortToken] -> {r, g, b, r = , g = , b = }, read live from Details' colour table.
-- The returned tables are reused (no garbage per bar refresh).
local resolved = {}
HoT_Tools.CLASS_COLORS = setmetatable({}, {__index = function(_, token)
    local hotToken = HoT_Tools.HOT_TOKEN[token]
    if not hotToken then return nil end
    local t = resolved[token]
    if not t then t = {}; resolved[token] = t end
    local colors = HoT_Tools:EnsureDetailsColors()
    local c = colors and colors[hotToken]
    local r, g, b
    if c then r, g, b = c[1], c[2], c[3] else r, g, b = HoT_Tools:GetDefaultColor(hotToken) end
    t[1], t[2], t[3], t.r, t.g, t.b = r, g, b, r, g, b
    return t
end})

-- A player's archetype as a short token (TIMEWALKER, WARDEN, ...). Name kept for the existing call sites.
-- 1. GetUnitSubclass when the name is a unit we can see (you, your group). nil until the server answers.
-- 2. The last archetype seen for that name (players who left the group stay coloured in old segments).
-- 3. The archetype aura (older detection).
-- 4. Timewalker.
local cache = HoT_Tools.PLAYER_SUBCLASS_CACHE
function HoT_Tools:check_subclass_by_aura(player_name)
    local pname = player_name or UnitName("player")
    if not pname then return "TIMEWALKER" end

    if GetUnitSubclass then
        local unit = (pname == UnitName("player")) and "player" or pname
        if UnitExists(unit) and UnitIsPlayer(unit) then
            local token = ARCHETYPE_BY_ID[GetUnitSubclass(unit) or 0]
            if token then
                cache[pname] = token
                return token
            end
        end
    end

    if cache[pname] then
        return cache[pname]
    end

    for k, v in pairs(HoT_Tools.SUBCLASS_NAMES) do
        if UnitAura(pname, k) then
            return v
        end
    end
    return "TIMEWALKER"
end
