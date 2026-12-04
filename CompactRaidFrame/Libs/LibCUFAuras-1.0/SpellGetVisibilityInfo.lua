local lib, version = LibStub("LibCUFAuras-1.0");
if ( not lib ) then error("not found LibCUFAuras-1.0") end
if ( version > 1 ) then return end

local PLAYER_CLASS = select(2, UnitClass("player"));

-- HoT: classless. Any player can have the spells behind these auras, so the per-class checks
-- below are true for everyone on HoT (the player's UnitClass token may also be a stale stock class).
local IS_HOT = type(GetUnitSubclass) == "function";
local function IsPlayerClass(token)
    return IS_HOT or PLAYER_CLASS == token;
end

-- HoT: some of these WotLK spell ids do not exist on HoT, and GetSpellInfo returns nil for them. A nil table
-- key aborts this whole file (and with it the rest of the library), so missing spells get a key no real
-- spell name can match.
local function SpellKey(spellID)
    return GetSpellInfo(spellID) or ("HoT-missing-spell:" .. spellID);
end

local function SetRaidCombatInfo(hasCustom, alwaysShowMine, showForMySpec)
    return {
        hasCustom = hasCustom, -- whether the spell visibility should be customized, if false it means always display
        alwaysShowMine = alwaysShowMine,-- whether to show the spell if cast by the player/player's pet/vehicle (e.g. the Paladin Forbearance debuff)
        showForMySpec = showForMySpec, -- whether to show the spell for the current specialization of the player
    };
end

local CLASS_AURAS = {
    --== PRIEST ==--
    -- Weakened Soul
    [SpellKey(6788)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, IsPlayerClass "PRIEST", IsPlayerClass "PRIEST"),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, IsPlayerClass "PRIEST", IsPlayerClass "PRIEST"),
    },
    -- Divine Spirit
    [SpellKey(48073)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "PRIEST"),
    },
    -- Prayer of Spirit
    [SpellKey(48074)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "PRIEST"),
    },
    -- Shadow Protection
    [SpellKey(48169)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "PRIEST"),
    },
    -- Prayer of Shadow Protection
    [SpellKey(48170)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "PRIEST"),
    },
    -- Prayer of Fortitude
    [SpellKey(48162)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "PRIEST"),
    },
    -- Power Word: Fortitude
    [SpellKey(48161)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "PRIEST"),
    },

    --== DEATHKNIGHT ==--
    -- Winter Horn
    [SpellKey(57623)] = {
        ["RAID_INCOMBAT"]   = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "DEATHKNIGHT"),
    },
    -- Path of Frost
    [SpellKey(3714)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "DEATHKNIGHT"),
    },

    --== PALADIN ==--
    -- Blessing of Kings
    [SpellKey(20217)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, true, IsPlayerClass "PALADIN"),
    },
    -- Greater Blessing of Kings
    [SpellKey(25898)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, true, IsPlayerClass "PALADIN"),
    },
    -- Blessing of Wisdom
    [SpellKey(48936)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, true, IsPlayerClass "PALADIN"),
    },
    -- Greater Blessing of Wisdom
    [SpellKey(48938)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, true, IsPlayerClass "PALADIN"),
    },
    -- Blessing of Might
    [SpellKey(48932)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, true, IsPlayerClass "PALADIN"),
    },
    -- Greater Blessing of Might
    [SpellKey(48934)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "PALADIN"),
    },
    -- Blessing of Sanctuary
    [SpellKey(20911)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, true, IsPlayerClass "PALADIN"),
    },
    -- Greater Blessing of Sanctuary
    [SpellKey(25899)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, true, IsPlayerClass "PALADIN"),
    },

    --== DRUID ==--
    -- Mark of the Wild
    [SpellKey(48469)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, true, IsPlayerClass "DRUID"),
    },
    -- Gift of the Wild
    [SpellKey(48470)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "DRUID"),
    },
    -- Thorns
    [SpellKey(53307)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "DRUID"),
    },

    --== SHAMAN ==--
    -- Earth Shield
    [SpellKey(49284)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, true, IsPlayerClass "SHAMAN"),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, true, IsPlayerClass "SHAMAN"),
    },
    -- Windfury Totem
    [SpellKey(8515)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, IsPlayerClass "SHAMAN"),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "SHAMAN"),
    },
    -- Grounding Totem
    [SpellKey(8177)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, IsPlayerClass "SHAMAN"),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "SHAMAN"),
    },

    --== WARRIOR ==--
    -- Battle Shout
    [SpellKey(47436)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "WARRIOR"),
    },
    -- Commanding Shout
    [SpellKey(47440)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "WARRIOR"),
    },

    --== MAGE ==--
    -- Arcane Intellect
    [SpellKey(42995)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "MAGE"),
    },
    -- Dalaran Intellect
    [SpellKey(61024)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "MAGE"),
    },
    -- Dalaran Brilliance
    [SpellKey(61316)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "MAGE"),
    },
    -- Arcane Brilliance
    [SpellKey(43002)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "MAGE"),
    },
    -- Dampen Magic
    [SpellKey(43015)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "MAGE"),
    },
    -- Focus Magic
    [SpellKey(54646)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "MAGE"),
    },

    --== WARLOCK ==--
    -- Unending Breath
    [SpellKey(5697)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, IsPlayerClass "WARLOCK"),
    },

    --== ANY DEBUFF SPELLS ==--
    -- Chill of the Throne
    [SpellKey(69127)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, true),
    },
    -- Deserter
    [SpellKey(26013)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, true),
    },
    -- Strange Feeling
    [SpellKey(31694)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, false),
    },
    -- Quel'Delar's Compulsion
    [SpellKey(70013)] = {
        ["RAID_INCOMBAT"]    = SetRaidCombatInfo(true, false, false),
        ["RAID_OUTOFCOMBAT"] = SetRaidCombatInfo(true, false, false),
    },
};
lib.CLASS_AURAS = CLASS_AURAS;
