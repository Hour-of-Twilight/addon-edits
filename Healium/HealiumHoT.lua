-- HoT: Hour of Twilight compatibility helpers for Healium.
-- Hour of Twilight is classless. A player's "class" is their archetype (picked by their
-- first talent point); before that, or while the server has not answered yet, they are a Timewalker.
-- The UnitClass token of a player is NOT used: it can be a stale stock class such as "WARRIOR".

local HOT_ARCHETYPE_TOKENS = {
    [12] = "TIMEWALKER", [13] = "SUB_WARDEN", [14] = "SUB_HISTORIAN", [15] = "SUB_WEAVER",
    [16] = "SUB_WATCHER", [17] = "SUB_RANGER", [18] = "SUB_SAVAGE",
}
local IS_HOT = type(GetUnitSubclass) == "function"  -- detect HoT by its API, never by a class token

function Healium_HoT_UnitClass(unit)
    local name, token = UnitClass(unit)
    if IS_HOT and token and UnitIsPlayer(unit) then
        local id = GetUnitSubclass(unit)
        token = HOT_ARCHETYPE_TOKENS[id or 12] or "TIMEWALKER"
        name = GetTimewalkerSubclassStr and GetTimewalkerSubclassStr(id) or "Timewalker"
    end
    return name, token
end

-- HoT: an archetype's icon is the icon of its root talent ("Path of the ..."), the first talent node.
local HOT_ARCHETYPE_ROOT_SPELL = {
    SUB_WARDEN = 95000, SUB_HISTORIAN = 95001, SUB_WEAVER = 95002,
    SUB_SAVAGE = 95003, SUB_RANGER = 95004, SUB_WATCHER = 95005,
}
local HOT_ARCHETYPE_ICON_FALLBACK = {
    TIMEWALKER    = "Interface\\Icons\\INV_Misc_PocketWatch_01",
    SUB_WARDEN    = "Interface\\Icons\\inv_pet_wardenowl",
    SUB_HISTORIAN = "Interface\\Icons\\inv_helm_robe_raidpriest_k_01",
    SUB_WEAVER    = "Interface\\Icons\\inv_helm_cloth_challengemage_d_01",
    SUB_SAVAGE    = "Interface\\Icons\\inv_helm_plate_pvpwarrior_d_01",
    SUB_RANGER    = "Interface\\Icons\\inv_helmet_166",
    SUB_WATCHER   = "Interface\\Icons\\inv_leather_raidrogue_q_01helm",
}

-- Returns nil for tokens that are not HoT archetypes (e.g. stock classes when not on HoT).
function Healium_HoT_ArchetypeIcon(token)
    if not HOT_ARCHETYPE_ICON_FALLBACK[token] then return nil end
    local spell = HOT_ARCHETYPE_ROOT_SPELL[token]
    local icon = spell and select(3, GetSpellInfo(spell))
    return icon or HOT_ARCHETYPE_ICON_FALLBACK[token]
end

-- HoT: class colour with a safe fallback for unknown tokens
function Healium_HoT_ClassColor(unit)
    local _, token = Healium_HoT_UnitClass(unit)
    return (token and RAID_CLASS_COLORS[token]) or RAID_CLASS_COLORS.TIMEWALKER or RAID_CLASS_COLORS.WARRIOR
end
