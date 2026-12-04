-- HoT: Hour of Twilight compatibility for VuhDo.
-- Hour of Twilight is classless: every player's class token is TIMEWALKER (class 12). A player's
-- "class" for display is their archetype (picked by their first talent point): Warden, Historian,
-- Weaver, Watcher, Ranger or Savage. Abilities are not tied to a class, so anything VuhDo keyed on
-- "the player's class" (buffs, dispels, resurrection, GCD spell) is built from the spellbook here.

-- HoT: VuhDo model ids for Timewalker and the six archetypes (30-36 were unused by VuhDo)
VUHDO_ID_HOT_TIMEWALKER = 30;
VUHDO_ID_HOT_WARDEN = 31;
VUHDO_ID_HOT_HISTORIAN = 32;
VUHDO_ID_HOT_WEAVER = 33;
VUHDO_ID_HOT_WATCHER = 34;
VUHDO_ID_HOT_RANGER = 35;
VUHDO_ID_HOT_SAVAGE = 36;

-- HoT: archetype id (ChrClasses) -> class token
VUHDO_HOT_ARCHETYPE_TOKENS = {
	[12] = "TIMEWALKER",
	[13] = "SUB_WARDEN",
	[14] = "SUB_HISTORIAN",
	[15] = "SUB_WEAVER",
	[16] = "SUB_WATCHER",
	[17] = "SUB_RANGER",
	[18] = "SUB_SAVAGE",
};

-- HoT: class token -> VuhDo model id, in display order
VUHDO_HOT_CLASS_ORDER = {
	{ "TIMEWALKER",    VUHDO_ID_HOT_TIMEWALKER, 12, "Timewalker" },
	{ "SUB_WARDEN",    VUHDO_ID_HOT_WARDEN,     13, "Warden" },
	{ "SUB_HISTORIAN", VUHDO_ID_HOT_HISTORIAN,  14, "Historian" },
	{ "SUB_WEAVER",    VUHDO_ID_HOT_WEAVER,     15, "Weaver" },
	{ "SUB_WATCHER",   VUHDO_ID_HOT_WATCHER,    16, "Watcher" },
	{ "SUB_RANGER",    VUHDO_ID_HOT_RANGER,     17, "Ranger" },
	{ "SUB_SAVAGE",    VUHDO_ID_HOT_SAVAGE,     18, "Savage" },
};

-- HoT: display name of an archetype id
function VUHDO_hotArchetypeName(anArchetypeId)
	if (type(GetTimewalkerSubclassStr) == "function") then
		local tName = GetTimewalkerSubclassStr(anArchetypeId);
		if (tName ~= nil and tName ~= "") then
			return tName;
		end
	end
	for _, tEntry in ipairs(VUHDO_HOT_CLASS_ORDER) do
		if (tEntry[3] == anArchetypeId) then
			return tEntry[4];
		end
	end
	return "Timewalker";
end

-- HoT: plural header texts for class model groups
VUHDO_HOT_HEADER_TEXTS = { };

-- HoT: register the HoT tokens in VuhDo's class tables
local tEntry;
for _, tEntry in ipairs(VUHDO_HOT_CLASS_ORDER) do
	VUHDO_CLASS_IDS[tEntry[1]] = tEntry[2];
	VUHDO_ID_CLASSES[tEntry[2]] = tEntry[1];
	tinsert(VUHDO_CLASS_NAMES_ORDERED, tEntry[1]);
	VUHDO_HOT_HEADER_TEXTS[tEntry[2]] = VUHDO_hotArchetypeName(tEntry[3]) .. "s";
end

-- HoT: class model groups offered in panels are Timewalker + the six archetypes, not WotLK classes
VUHDO_ID_TYPE_MEMBERS[VUHDO_ID_TYPE_CLASS] = {
	VUHDO_ID_HOT_TIMEWALKER,
	VUHDO_ID_HOT_WARDEN,
	VUHDO_ID_HOT_HISTORIAN,
	VUHDO_ID_HOT_WEAVER,
	VUHDO_ID_HOT_WATCHER,
	VUHDO_ID_HOT_RANGER,
	VUHDO_ID_HOT_SAVAGE,
};



-- HoT: true on the Hour of Twilight client
VUHDO_IS_HOT_CLIENT = type(GetUnitSubclass) == "function";

-- HoT: UnitClass replacement that returns the archetype for players.
-- On HoT, UnitClass still returns the character's base class token, but no player is ever a WotLK
-- class: until the archetype is known a player is shown as a Timewalker.
function VUHDO_unitClass(aUnit)
	local tName, tToken = UnitClass(aUnit);
	if (tToken ~= nil and VUHDO_IS_HOT_CLIENT and UnitIsPlayer(aUnit)) then
		local tId = GetUnitSubclass(aUnit);
		if (tId == nil or VUHDO_HOT_ARCHETYPE_TOKENS[tId] == nil) then
			tId = 12; -- Timewalker
		end
		tToken = VUHDO_HOT_ARCHETYPE_TOKENS[tId];
		tName = VUHDO_hotArchetypeName(tId);
	end
	return tName, tToken;
end



-- HoT: a player's archetype arrives from the server after the unit appears (UNIT_LEVEL fires), and
-- the player's own archetype changes with their first talent point or a reset. When a raid member's
-- archetype differs from what VuhDo shows, schedule a raid reload so colours and class groups update.
-- Talent changes can also grant spells, so the player's buff/dispel/res tables are rebuilt too.
local tHotUnit, tHotInfo, tHotToken;
local function VUHDO_hotCheckArchetype(aUnit)
	tHotInfo = (VUHDO_RAID or { })[aUnit];
	if (tHotInfo == nil or tHotInfo["isPet"] or not UnitIsPlayer(aUnit)) then
		return;
	end
	_, tHotToken = VUHDO_unitClass(aUnit);
	if (tHotToken ~= nil and tHotToken ~= tHotInfo["class"]) then
		VUHDO_normalRaidReload();
	end
end

local VUHDO_HOT_EVENT_FRAME = CreateFrame("Frame");
if (VUHDO_IS_HOT_CLIENT) then
	VUHDO_HOT_EVENT_FRAME:RegisterEvent("UNIT_LEVEL");
	VUHDO_HOT_EVENT_FRAME:RegisterEvent("HOT_TALENT_LEARN_RESPONSE");
	VUHDO_HOT_EVENT_FRAME:RegisterEvent("HOT_TALENT_UNLEARN_RESPONSE");
	VUHDO_HOT_EVENT_FRAME:RegisterEvent("HOT_TALENT_RESET");
	VUHDO_HOT_EVENT_FRAME:RegisterEvent("HOT_TALENT_LEARNT_UPDATE");
end
VUHDO_HOT_EVENT_FRAME:SetScript("OnEvent", function(_, anEvent, anArg1)
	if (not VUHDO_VARIABLES_LOADED) then
		return;
	end

	if ("UNIT_LEVEL" == anEvent) then
		if (anArg1 ~= nil) then
			VUHDO_hotCheckArchetype(anArg1);
		end
	else
		VUHDO_hotCheckArchetype("player");
		if (VUHDO_PLAYER_RAID_ID ~= nil) then
			VUHDO_hotCheckArchetype(VUHDO_PLAYER_RAID_ID);
		end
		if (not InCombatLockdown()) then
			VUHDO_hotRefreshClassTables();
			VUHDO_initBuffSettings();
			VUHDO_initFromSpellbook();
			VUHDO_initBuffs();
			VUHDO_initDebuffs();
			VUHDO_reloadBuffPanel();
		end
	end
end);



-- HoT: true for VuhDo class ids that belong to HoT archetypes
function VUHDO_isHotClassId(aClassId)
	return aClassId ~= nil and aClassId >= 30 and aClassId <= 36;
end



--
local function VUHDO_hotIsKnown(aSpellName)
	return aSpellName ~= nil and GetSpellInfo(aSpellName) ~= nil;
end



-- HoT: the stock class tokens VuhDo shipped data for. Any other player class (TIMEWALKER) gets
-- tables built from the spells the character actually knows.
local VUHDO_STOCK_CLASSES = {
	["WARRIOR"] = true, ["ROGUE"] = true, ["HUNTER"] = true, ["PALADIN"] = true, ["MAGE"] = true,
	["WARLOCK"] = true, ["SHAMAN"] = true, ["DRUID"] = true, ["PRIEST"] = true, ["DEATHKNIGHT"] = true,
};
local VUHDO_STOCK_CLASS_ORDER = {
	"PRIEST", "SHAMAN", "PALADIN", "DRUID", "MAGE", "WARLOCK", "DEATHKNIGHT", "WARRIOR", "HUNTER",
};

function VUHDO_isHotPlayerClass()
	return VUHDO_PLAYER_CLASS ~= nil and not VUHDO_STOCK_CLASSES[VUHDO_PLAYER_CLASS];
end



-- HoT: buff categories for a classless player = every stock category with at least one known spell.
-- Class-wide buffs (Greater Blessings) reach every player on HoT (all are class 12), so they are
-- treated like raid-wide buffs.
local function VUHDO_hotBuildClassBuffs()
	local tResult = { };
	local tNumber = 0;
	local tClass, tCategSpec, tCategBuffs, tVariants, tVariant, tKnown, tNewCateg, tNewVariants;
	local tSpecs;

	for _, tClass in ipairs(VUHDO_STOCK_CLASS_ORDER) do
		tSpecs = { };
		for tCategSpec, _ in pairs(VUHDO_CLASS_BUFFS[tClass] or { }) do
			tinsert(tSpecs, tCategSpec);
		end
		table.sort(tSpecs);

		for _, tCategSpec in ipairs(tSpecs) do
			tCategBuffs = VUHDO_CLASS_BUFFS[tClass][tCategSpec];
			tKnown = false;
			for _, tVariants in pairs(tCategBuffs) do
				for _, tVariant in pairs(tVariants) do
					if (VUHDO_hotIsKnown(tVariant[1])) then
						tKnown = true;
					end
				end
			end

			if (tKnown) then
				tNewCateg = { };
				for _, tVariants in ipairs(tCategBuffs) do
					tNewVariants = { };
					for _, tVariant in ipairs(tVariants) do
						-- HoT: skip spells this client doesn't have: their name (GetSpellInfo) is nil, and a nil
						-- name breaks VuhDo's buff tables ("VuhDoBuffWatch.lua:533: table index is nil")
						if (tVariant[1] == nil) then
							-- left out
						elseif (VUHDO_BUFF_TARGET_CLASS == tVariant[2]) then
							tinsert(tNewVariants, { tVariant[1], VUHDO_BUFF_TARGET_RAID, tVariant[3] });
						else
							tinsert(tNewVariants, tVariant);
						end
					end
					if (#tNewVariants > 0) then
						tinsert(tNewCateg, tNewVariants);
					end
				end
				tNumber = tNumber + 1;
				tResult[format("%02d", tNumber) .. strsub(tCategSpec, 3)] = tNewCateg;
			end
		end
	end

	return tResult;
end



-- HoT: dispels for a classless player = the first known dispel spell for each debuff type
local function VUHDO_hotBuildDebuffAbilities()
	local tResult = { };
	local tClass, tType, tSpell;
	for _, tClass in ipairs(VUHDO_STOCK_CLASS_ORDER) do
		for tType, tSpell in pairs(VUHDO_INIT_DEBUFF_ABILITIES[tClass] or { }) do
			if (tResult[tType] == nil and VUHDO_hotIsKnown(tSpell)) then
				tResult[tType] = tSpell;
			end
		end
	end
	return tResult;
end



-- HoT: resurrection for a classless player: { out of combat res, combat res }
local function VUHDO_hotBuildResurrectionSpells()
	local tMain, tCombat;
	local tSpell;
	for _, tSpell in ipairs({ VUHDO_SPELL_ID_RESURRECTION, VUHDO_SPELL_ID_REDEMPTION,
			VUHDO_SPELL_ID_ANCESTRAL_SPIRIT, VUHDO_SPELL_ID_REVIVE }) do
		if (tMain == nil and VUHDO_hotIsKnown(tSpell)) then
			tMain = tSpell;
		end
	end
	if (VUHDO_hotIsKnown(VUHDO_SPELL_ID_REBIRTH)) then
		tCombat = VUHDO_SPELL_ID_REBIRTH;
	end

	if (tMain ~= nil and tCombat ~= nil) then
		return { tMain, tCombat };
	elseif (tMain ~= nil or tCombat ~= nil) then
		return { tMain or tCombat };
	end
	return nil;
end



-- HoT: GCD reference spell for a classless player = first known stock GCD spell
local function VUHDO_hotFindGcdSpell()
	local tClass;
	for _, tClass in ipairs(VUHDO_STOCK_CLASS_ORDER) do
		if (VUHDO_hotIsKnown(VUHDO_GCD_SPELLS[tClass])) then
			return VUHDO_GCD_SPELLS[tClass];
		end
	end
	if (VUHDO_hotIsKnown(VUHDO_GCD_SPELLS["ROGUE"])) then
		return VUHDO_GCD_SPELLS["ROGUE"];
	end
	return nil;
end



-- HoT: (re)build the per-player-class tables for a classless player.
-- Called when variables load and whenever the spellbook changes.
function VUHDO_hotRefreshClassTables()
	if (not VUHDO_isHotPlayerClass()) then
		return;
	end

	VUHDO_CLASS_BUFFS[VUHDO_PLAYER_CLASS] = VUHDO_hotBuildClassBuffs();
	VUHDO_INIT_DEBUFF_ABILITIES[VUHDO_PLAYER_CLASS] = VUHDO_hotBuildDebuffAbilities();
	VUHDO_RESURRECTION_SPELLS[VUHDO_PLAYER_CLASS] = VUHDO_hotBuildResurrectionSpells();
	if (VUHDO_GCD_SPELLS ~= nil) then
		VUHDO_GCD_SPELLS[VUHDO_PLAYER_CLASS] = VUHDO_hotFindGcdSpell();
	end
end



-- HoT: druid cat/bear forms and shadowform can be on any player, and their stance index depends on
-- which forms the character knows. Returns e.g. "1/3" for the forms healing should not break, or nil.
function VUHDO_hotNoHealForms()
	local tNames = { };
	local tId, tName;
	for _, tId in ipairs({ 768, 5487, 9634, 15473 }) do -- Cat Form, Bear Form, Dire Bear Form, Shadowform
		tName = GetSpellInfo(tId);
		if (tName ~= nil) then
			tNames[tName] = true;
		end
	end

	local tForms = nil;
	local tCnt;
	for tCnt = 1, GetNumShapeshiftForms() or 0 do
		_, tName = GetShapeshiftFormInfo(tCnt);
		if (tName ~= nil and tNames[tName]) then
			if (tForms == nil) then
				tForms = "" .. tCnt;
			else
				tForms = tForms .. "/" .. tCnt;
			end
		end
	end

	return tForms;
end



-- HoT: an archetype's icon is the icon of its root talent ("Path of the ..."), the first talent node.
-- Returns nil for tokens that are not HoT archetypes (stock classes of NPCs keep the class-icon sheet).
local VUHDO_HOT_ARCHETYPE_ICONS = {
	TIMEWALKER    = "Interface\\Icons\\INV_Misc_PocketWatch_01",
	SUB_WARDEN    = "Interface\\Icons\\inv_pet_wardenowl",
	SUB_HISTORIAN = "Interface\\Icons\\inv_helm_robe_raidpriest_k_01",
	SUB_WEAVER    = "Interface\\Icons\\inv_helm_cloth_challengemage_d_01",
	SUB_WATCHER   = "Interface\\Icons\\inv_leather_raidrogue_q_01helm",
	SUB_RANGER    = "Interface\\Icons\\inv_helmet_166",
	SUB_SAVAGE    = "Interface\\Icons\\inv_helm_plate_pvpwarrior_d_01",
};
function VUHDO_hotArchetypeIcon(aClassToken)
	if (aClassToken == nil or VUHDO_HOT_ARCHETYPE_ICONS[aClassToken] == nil) then
		return nil;
	end
	if (type(GetTimewalkerSubclassIcon) == "function") then
		for _, tEntry in ipairs(VUHDO_HOT_CLASS_ORDER) do
			if (tEntry[1] == aClassToken) then
				local tIcon = GetTimewalkerSubclassIcon(tEntry[3]);
				if (tIcon ~= nil) then
					return tIcon;
				end
			end
		end
	end
	return VUHDO_HOT_ARCHETYPE_ICONS[aClassToken];
end
