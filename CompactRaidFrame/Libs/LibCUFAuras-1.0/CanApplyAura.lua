local lib, version = LibStub("LibCUFAuras-1.0");
if ( not lib ) then error("not found LibCUFAuras-1.0") end
if ( version > 1 ) then return end

local companion        = "MOUNT";
local UnitClass        = UnitClass;
local GetSpellInfo     = GetSpellInfo;
local GetCompanionInfo = GetCompanionInfo;
local GetNumCompanions = GetNumCompanions;
local PLAYER_CLASS     = select(2, UnitClass("player"));

-- HoT: some of these WotLK spell ids do not exist on HoT, and GetSpellInfo returns nil for them. A nil table
-- key aborts this whole file (and with it the rest of the library), so missing spells get a key no real
-- spell name can match.
local function SpellKey(spellID)
    return GetSpellInfo(spellID) or ("HoT-missing-spell:" .. spellID);
end

local function SetAuraInfo(canApplyAura, appliesOnlyYourself)
    return {
        canApplyAura = canApplyAura,
        appliesOnlyYourself = appliesOnlyYourself
    };
end

local UNIT_CAN_APPLY_AURAS = {
    ["DEATHKNIGHT"] =
        {
            [SpellKey(48265)] = SetAuraInfo(true, true),  -- Unholy Presence
            [SpellKey(48263)] = SetAuraInfo(true, true),  -- Frost Presence
            [SpellKey(48266)] = SetAuraInfo(true, true),  -- Blood Presence
            [SpellKey(45529)] = SetAuraInfo(true, true),  -- Blood Tap
            [SpellKey(49016)] = SetAuraInfo(true, false), -- Hysteria
        },
    ["DRUID"] =
        {
            [SpellKey(29166)] = SetAuraInfo(true, false), -- Innervate
            [SpellKey(9634)]  = SetAuraInfo(true, true),  -- Dire Bear Form
            [SpellKey(768)]   = SetAuraInfo(true, true),  -- Cat Form
            [SpellKey(48451)] = SetAuraInfo(true, false), -- Lifebloom
            [SpellKey(48441)] = SetAuraInfo(true, false), -- Rejuvenation
            [SpellKey(48443)] = SetAuraInfo(true, false), -- Regrowth
            [SpellKey(53251)] = SetAuraInfo(true, false), -- Wild Growth
            [SpellKey(61336)] = SetAuraInfo(true, true),  -- Survival Instincts
            [SpellKey(50334)] = SetAuraInfo(true, true),  -- Berserk
            [SpellKey(5229)]  = SetAuraInfo(true, true),  -- Enrage
            [SpellKey(22812)] = SetAuraInfo(true, true),  -- Barkskin
            [SpellKey(53312)] = SetAuraInfo(true, true),  -- Nature's Grasp
            [SpellKey(22842)] = SetAuraInfo(true, true),  -- Frenzied Regeneration
            [SpellKey(2893)]  = SetAuraInfo(true, false), -- Abolish Poison
        },
    ["HUNTER"] =
        {
            [SpellKey(5384)]  = SetAuraInfo(true, true),  -- Feign Death
            [SpellKey(3045)]  = SetAuraInfo(true, true),  -- Rapid Fire
            [SpellKey(53480)] = SetAuraInfo(true, false), -- Roar of Sacrifice
            [SpellKey(53271)] = SetAuraInfo(true, false), -- Master's Call
        },
    ["MAGE"] =
        {
            [SpellKey(43039)] = SetAuraInfo(true, true),  -- Ice Barrier
            [SpellKey(45438)] = SetAuraInfo(true, true),  -- Ice Block
            [SpellKey(42995)] = SetAuraInfo(true, false), -- Arcane Intellect
            [SpellKey(61316)] = SetAuraInfo(true, false), -- Dalaran Brilliance
            [SpellKey(43002)] = SetAuraInfo(true, false), -- Arcane Brilliance
            [SpellKey(43015)] = SetAuraInfo(true, false), -- Dampen Magic
            [SpellKey(54646)] = SetAuraInfo(true, false), -- Focus Magic
            [SpellKey(61024)] = SetAuraInfo(true, false), -- Dalaran Intellect
            [SpellKey(43012)] = SetAuraInfo(true, true),  -- Frost Ward
            [SpellKey(43008)] = SetAuraInfo(true, true),  -- Ice Armor
            --[SpellKey(7301)]  = SetAuraInfo(true, true),  -- Frost Armor
            [SpellKey(12472)] = SetAuraInfo(true, true),  -- Icy Veins
            [SpellKey(43010)] = SetAuraInfo(true, true),  -- Fire Ward
            [SpellKey(43046)] = SetAuraInfo(true, true),  -- Molten Armor
            [SpellKey(43020)] = SetAuraInfo(true, true),  -- Mana Shield
            [SpellKey(43024)] = SetAuraInfo(true, true),  -- Mage Armor
            [SpellKey(66)]    = SetAuraInfo(true, true),  -- Invisibility
            [SpellKey(130)]   = SetAuraInfo(true, false), -- Slow Fall
            [SpellKey(11213)] = SetAuraInfo(true, true),  -- Arcane Concentration
            [SpellKey(12043)] = SetAuraInfo(true, true),  -- Presence of Mind
            [SpellKey(12042)] = SetAuraInfo(true, true),  -- Arcane Power
            [SpellKey(31579)] = SetAuraInfo(true, true),  -- Arcane Empowerment
        },
    ["PALADIN"] =
        {
            [SpellKey(53601)] = SetAuraInfo(true, false), -- Sacred Shield
            [SpellKey(53563)] = SetAuraInfo(true, false), -- Beacon of Light
            [SpellKey(6940)]  = SetAuraInfo(true, false), -- Hand of Sacrifice
            [SpellKey(64205)] = SetAuraInfo(true, true),  -- Divine Sacrifice
            [SpellKey(31821)] = SetAuraInfo(true, true),  -- Aura Mastery
            [SpellKey(642)]   = SetAuraInfo(true, true),  -- Divine Shield
            [SpellKey(1022)]  = SetAuraInfo(true, false), -- Hand of Protection
            [SpellKey(10278)] = SetAuraInfo(true, false), -- Hand of Protection
            [SpellKey(1044)]  = SetAuraInfo(true, false), -- Hand of Freedom
            [SpellKey(54428)] = SetAuraInfo(true, true),  -- Divine Plea
            [SpellKey(20217)] = SetAuraInfo(true, false), -- Blessing of Kings
            [SpellKey(25898)] = SetAuraInfo(true, false), -- Greater Blessing of Kings
            [SpellKey(48936)] = SetAuraInfo(true, false), -- Blessing of Wisdom
            [SpellKey(48938)] = SetAuraInfo(true, false), -- Greater Blessing of Wisdom
            [SpellKey(48932)] = SetAuraInfo(true, false), -- Blessing of Might
            [SpellKey(48934)] = SetAuraInfo(true, false), -- Greater Blessing of Might
            [SpellKey(25899)] = SetAuraInfo(true, false), -- Greater Blessing of Sanctuary
            [SpellKey(20911)] = SetAuraInfo(true, false), -- Blessing of Sanctuary
            [SpellKey(70940)] = SetAuraInfo(true, false), -- Divine Guardian
            [SpellKey(48952)] = SetAuraInfo(true, true),  -- Holy Shield
            [SpellKey(48942)] = SetAuraInfo(true, true),  -- Devotion Aura
            [SpellKey(54043)] = SetAuraInfo(true, true),  -- Retribution Aura
            [SpellKey(19746)] = SetAuraInfo(true, true),  -- Concentration Aura
            [SpellKey(48943)] = SetAuraInfo(true, true),  -- Shadow Resistance Aura
            [SpellKey(48945)] = SetAuraInfo(true, true),  -- Frost Resistance Aura
            [SpellKey(48947)] = SetAuraInfo(true, true),  -- Fire Resistance Aura
            [SpellKey(32223)] = SetAuraInfo(true, true),  -- Crusader Aura
            [SpellKey(31884)] = SetAuraInfo(true, true),  -- Avenging Wrath
            [SpellKey(54203)] = SetAuraInfo(true, false), -- Sheath of Light
            [SpellKey(20053)] = SetAuraInfo(true, true),  -- Vengeance
            [SpellKey(59578)] = SetAuraInfo(true, true),  -- The Art of War
        },
    ["PRIEST"] =
        {
            [SpellKey(48111)] = SetAuraInfo(true, false), -- Prayer of Mending
            [SpellKey(33206)] = SetAuraInfo(true, false), -- Pain Suppression
            [SpellKey(48068)] = SetAuraInfo(true, false), -- Renew
            [SpellKey(48162)] = SetAuraInfo(true, false), -- Prayer of Fortitude
            [SpellKey(48161)] = SetAuraInfo(true, false), -- Power Word: Fortitude
            [SpellKey(48066)] = SetAuraInfo(true, false), -- Power Word: Shield
            [SpellKey(48073)] = SetAuraInfo(true, false), -- Divine Spirit
            [SpellKey(48074)] = SetAuraInfo(true, false), -- Prayer of Spirit
            [SpellKey(48169)] = SetAuraInfo(true, false), -- Shadow Protection
            [SpellKey(48170)] = SetAuraInfo(true, false), -- Prayer of Shadow Protection
            [SpellKey(72418)] = SetAuraInfo(true, true),  -- Chilling Knowledge
            [SpellKey(47930)] = SetAuraInfo(true, false), -- Grace
            [SpellKey(10060)] = SetAuraInfo(true, true),  -- Power Infusion
            [SpellKey(586)]   = SetAuraInfo(true, true),  -- Fade
            [SpellKey(48168)] = SetAuraInfo(true, true),  -- Inner Fire
            [SpellKey(14751)] = SetAuraInfo(true, true),  -- Inner Focus
            [SpellKey(6346)]  = SetAuraInfo(true, true),  -- Fear Ward
            [SpellKey(64901)] = SetAuraInfo(true, false), -- Hymn of Hope
            [SpellKey(64904)] = SetAuraInfo(true, true),  -- Hymn of Hope
            [SpellKey(1706)]  = SetAuraInfo(true, false), -- Levitate
            [SpellKey(64843)] = SetAuraInfo(true, false), -- Divine Hymn
            [SpellKey(59891)] = SetAuraInfo(true, true),  -- Borrowed Time
            [SpellKey(552)]   = SetAuraInfo(true, false), -- Abolish Disease
            [SpellKey(15473)] = SetAuraInfo(true, true),  -- Shadowform
            [SpellKey(15286)] = SetAuraInfo(true, true),  -- Vampiric Embrace
            [SpellKey(49694)] = SetAuraInfo(true, true),  -- Improved Spirit Tap
            [SpellKey(47788)] = SetAuraInfo(true, false), -- Guardian Spirit
            [SpellKey(33151)] = SetAuraInfo(true, true),  -- Surge of Light
            [SpellKey(33151)] = SetAuraInfo(true, true),  -- Inspiration
            [SpellKey(7001)]  = SetAuraInfo(true, false), -- Lightwell Renew
            [SpellKey(27827)] = SetAuraInfo(true, true),  -- Spirit of Redemption
            [SpellKey(63734)] = SetAuraInfo(true, true),  -- Serendipity
            [SpellKey(65081)] = SetAuraInfo(true, false), -- Body and Soul
            [SpellKey(63944)] = SetAuraInfo(true, false), -- Renewed Hope
        },
    ["ROGUE"] =
        {
            [SpellKey(1784)]  = SetAuraInfo(true, true),  -- Stealth
            [SpellKey(31665)] = SetAuraInfo(true, true),  -- Master of Subtlety
            [SpellKey(26669)] = SetAuraInfo(true, true),  -- Evasion
            [SpellKey(11305)] = SetAuraInfo(true, true),  -- Sprint
            [SpellKey(26888)] = SetAuraInfo(true, true),  -- Vanish
            [SpellKey(36554)] = SetAuraInfo(true, true),  -- Shadowstep
            [SpellKey(48659)] = SetAuraInfo(true, true),  -- Feint
            [SpellKey(31224)] = SetAuraInfo(true, true),  -- Clock of Shadow
            [SpellKey(51713)] = SetAuraInfo(true, true),  -- Shadow dance
            [SpellKey(14177)] = SetAuraInfo(true, true),  -- Cold Blood
            [SpellKey(57934)] = SetAuraInfo(true, false), -- Tricks of the Trade
        },
    ["SHAMAN"] =
        {
            [SpellKey(49284)] = SetAuraInfo(true, false), -- Earth Shield
            [SpellKey(8515)]  = SetAuraInfo(true, false), -- Windfury Totem
            [SpellKey(8177)]  = SetAuraInfo(true, false), -- Grounding Totem
            [SpellKey(32182)] = SetAuraInfo(true, false), -- Heroism
            [SpellKey(2825)]  = SetAuraInfo(true, false), -- Bloodlust
            [SpellKey(61301)] = SetAuraInfo(true, false), -- Riptide
        },
    ["WARLOCK"] = {    },
    ["WARRIOR"] =
        {
            [SpellKey(2687)]  = SetAuraInfo(true, true),  -- Bloodrage
            [SpellKey(18499)] = SetAuraInfo(true, true),  -- Berserker Rage
            [SpellKey(12328)] = SetAuraInfo(true, true),  -- Sweeping Strikes
            [SpellKey(23920)] = SetAuraInfo(true, true),  -- Spell Reflection
            [SpellKey(871)]   = SetAuraInfo(true, true),  -- Shield Wall
            [SpellKey(2565)]  = SetAuraInfo(true, true),  -- Shield Block
            [SpellKey(55694)] = SetAuraInfo(true, true),  -- Enraged Regeneration
            [SpellKey(1719)]  = SetAuraInfo(true, true),  -- Recklessness
            [SpellKey(57522)] = SetAuraInfo(true, true),  -- Enrage
            [SpellKey(20230)] = SetAuraInfo(true, true),  -- Retaliation
            [SpellKey(46924)] = SetAuraInfo(true, true),  -- Bladestorm
            [SpellKey(47440)] = SetAuraInfo(true, false), -- Commanding Shout
            [SpellKey(47436)] = SetAuraInfo(true, false), -- Battle Shout
            [SpellKey(46913)] = SetAuraInfo(true, true),  -- Bloodsurge
            [SpellKey(12292)] = SetAuraInfo(true, true),  -- Death Wish
            [SpellKey(16492)] = SetAuraInfo(true, true),  -- Blood Craze
            [SpellKey(65156)] = SetAuraInfo(true, true),  -- Juggernaut
            [SpellKey(3411)]  = SetAuraInfo(true, false), -- Intervene
        },
		 ["TIMEWALKER"] = {    },
};

-- HoT: classless. Any player can have any of these spells, and the player's UnitClass token may be a stale
-- stock class, so on HoT the player's list is every class's list combined.
if ( type(GetUnitSubclass) == "function" ) then
    local all = {};
    for _, auras in pairs(UNIT_CAN_APPLY_AURAS) do
        for name, info in pairs(auras) do
            all[name] = info;
        end
    end
    UNIT_CAN_APPLY_AURAS["TIMEWALKER"] = all;
    if ( PLAYER_CLASS ) then
        UNIT_CAN_APPLY_AURAS[PLAYER_CLASS] = all;
    end
end
PLAYER_CLASS = PLAYER_CLASS and UNIT_CAN_APPLY_AURAS[PLAYER_CLASS] and PLAYER_CLASS or "TIMEWALKER"; -- HoT: never index a missing class
lib.UNIT_CAN_APPLY_AURAS = UNIT_CAN_APPLY_AURAS;

local function SetNewCompanion(spellID)
    UNIT_CAN_APPLY_AURAS[PLAYER_CLASS][SpellKey(spellID)] = { canApplyAura = true,  appliesOnlyYourself = true };
end

local function Companion_Inizialization()
    for index = 1, GetNumCompanions(companion) do
        local _, _, spellID = GetCompanionInfo(companion, index);
        SetNewCompanion(spellID);
    end
end

function lib.events:PLAYER_LOGIN()
    Companion_Inizialization();
end

function lib.events:COMPANION_UPDATE(_, arg1)
    if ( arg1 == companion ) then
        Companion_Inizialization();
    end
end

lib.events:RegisterEvent("COMPANION_UPDATE");
lib.events:RegisterEvent("PLAYER_LOGIN");
