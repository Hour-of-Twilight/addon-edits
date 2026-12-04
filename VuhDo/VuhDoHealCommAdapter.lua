

VuhDoHealComms = { };


-- BURST CACHE ---------------------------------------------------
local floor = floor;
local select = select;
local pairs = pairs;

local VUHDO_CONFIG;
local VUHDO_RAID_GUID_NAMES;

local VUHDO_updateHealthBarsFor;

local GetTime = GetTime;
local strsub = strsub;
local sIsCasted, sIsChannelled, sIsHots, sIsBombed;
local sIsOthers, sIsOwn;
local sCastedSecs, sChannelledSecs, sHotsSecs, sBombedSecs;
function VUHDO_healCommAdapterInitBurst()
	VUHDO_CONFIG = VUHDO_GLOBAL["VUHDO_CONFIG"];
	VUHDO_RAID_GUID_NAMES = VUHDO_GLOBAL["VUHDO_RAID_GUID_NAMES"];
	VUHDO_updateHealthBarsFor = VUHDO_GLOBAL["VUHDO_updateHealthBarsFor"];
	sIsCasted = VUHDO_CONFIG["SHOW_INC_CASTED"];
	sIsChannelled = VUHDO_CONFIG["SHOW_INC_CHANNELLED"];
	sIsHots = VUHDO_CONFIG["SHOW_INC_HOTS"];
	sIsBombed = VUHDO_CONFIG["SHOW_INC_BOMBED"];
	sIsOthers = VUHDO_CONFIG["SHOW_INCOMING"];
	sIsOwn = VUHDO_CONFIG["SHOW_OWN_INCOMING"];
  sCastedSecs = VUHDO_CONFIG["INC_CASTED_SECS"]
  sChannelledSecs = VUHDO_CONFIG["INC_CHANNELLED_SECS"];
  sHotsSecs = VUHDO_CONFIG["INC_HOTS_SECS"]
  sBombedSecs = VUHDO_CONFIG["INC_BOMBED_SECS"]
end


----------------------------------------------------


local VUHDO_INC_HEAL = { };
local VUHDO_INC_END = { };


--
local tInfo;
function VUHDO_getIncHealOnUnit(aName)
	return VUHDO_INC_HEAL[aName] or 0;
end



--
local function VUHDO_setIncHeal(aTargetName, anAmount, anEndTime)
	VUHDO_INC_HEAL[aTargetName] = anAmount;
	if (anEndTime ~= nil and (VUHDO_INC_END[aTargetName] == nil or VUHDO_INC_END[aTargetName] < anEndTime)) then
		VUHDO_INC_END[aTargetName] = anEndTime + 1;
	end
	VUHDO_updateHealthBarsFor(VUHDO_RAID_NAMES[aTargetName], 9); -- VUHDO_UPDATE_INC
end



--
local tName, tTime, tNow;
function VUHDO_clearObsoleteInc()
	tNow = GetTime();
	-- Clear obsolete ending times
	for tName, tTime in pairs(VUHDO_INC_END) do
		if (tTime < tNow) then
			VUHDO_setIncHeal(tName, 0, nil);
			VUHDO_INC_END[tName] = nil;
		end
	end
end



local sHealComm = LibStub("LibHealComm-4.0");
local VUHDO_DIRECT_HEALS = sHealComm.DIRECT_HEALS;
local VUHDO_CHANNEL_HEALS = sHealComm.CHANNEL_HEALS;
local VUHDO_HOT_HEALS = sHealComm.HOT_HEALS;
local VUHDO_BOMB_HEALS = sHealComm.BOMB_HEALS;

--
local tArgNum, tTargetGUID;
local tAmount;
local tCasterName;
local tTargetName;
local tAmount;
local tNow;
local tCnt;
function VuhDoHealComms:HealComm_HealStarted(_, aCasterGUID, _, aHealType, anEndTime, ...)
	tCasterName = VUHDO_RAID_GUID_NAMES[aCasterGUID];
	tNow = GetTime();

	if (tCasterName ~= nil and
				(sIsOthers and VUHDO_PLAYER_NAME ~= tCasterName)
		 or (sIsOwn and VUHDO_PLAYER_NAME == tCasterName)) then

		tArgNum = select("#", ...);

		for tCnt = 1, tArgNum do
			tTargetGUID = select(tCnt, ...);
			tTargetName = VUHDO_RAID_GUID_NAMES[tTargetGUID];
			if (tTargetName ~= nil) then
				tAmount = 0;

				if (sIsCasted) then
					tAmount = tAmount + (sHealComm:GetHealAmount(tTargetGUID, VUHDO_DIRECT_HEALS, tNow + sCastedSecs, nil) or 0);
				end

				if (sIsChannelled) then
					tAmount = tAmount + (sHealComm:GetHealAmount(tTargetGUID, VUHDO_CHANNEL_HEALS, tNow + sChannelledSecs, nil) or 0);
				end

				if (sIsHots) then
					tAmount = tAmount + (sHealComm:GetHealAmount(tTargetGUID, VUHDO_HOT_HEALS, tNow + sHotsSecs, nil) or 0);
				end

				if (sIsBombed) then
					tAmount = tAmount + (sHealComm:GetHealAmount(tTargetGUID, VUHDO_BOMB_HEALS, tNow + sBombedSecs, nil) or 0);
				end

				tAmount = floor(tAmount * sHealComm:GetHealModifier(tTargetGUID));
				VUHDO_setIncHeal(tTargetName, tAmount, anEndTime);
			end
		end
	end
end



-- HoT: the server provides incoming heals for every caster (UnitGetIncomingHeals /
-- UNIT_HEAL_PREDICTION). LibHealComm only sees other players running the library, so use the
-- native data when the client has it.
VUHDO_HOT_NATIVE_INC_HEALS = type(UnitGetIncomingHeals) == "function";

local tHotInfo, tHotTotal, tHotOwn, tHotAmount;
function VUHDO_hotUpdateIncHeal(aUnit)
	tHotInfo = (VUHDO_RAID or { })[aUnit];
	if (tHotInfo == nil or tHotInfo["name"] == nil) then
		return;
	end

	tHotTotal = UnitGetIncomingHeals(aUnit) or 0;
	tHotOwn = UnitGetIncomingHeals(aUnit, "player") or 0;
	tHotAmount = 0;
	if (sIsOthers) then
		tHotAmount = tHotAmount + (tHotTotal - tHotOwn);
	end
	if (sIsOwn) then
		tHotAmount = tHotAmount + tHotOwn;
	end
	if (tHotAmount < 0) then
		tHotAmount = 0;
	end

	if ((VUHDO_INC_HEAL[tHotInfo["name"]] or 0) ~= tHotAmount) then
		VUHDO_setIncHeal(tHotInfo["name"], tHotAmount, nil);
	end
end

local VUHDO_HOT_INC_FRAME = CreateFrame("Frame");
VUHDO_HOT_INC_FRAME:SetScript("OnEvent", function(_, _, aUnit)
	if (VUHDO_VARIABLES_LOADED and aUnit ~= nil) then
		VUHDO_hotUpdateIncHeal(aUnit);
	end
end);

function VUHDO_hotSetNativeIncHealsEnabled(anIsEnabled)
	if (anIsEnabled) then
		VUHDO_HOT_INC_FRAME:RegisterEvent("UNIT_HEAL_PREDICTION");
	else
		VUHDO_HOT_INC_FRAME:UnregisterEvent("UNIT_HEAL_PREDICTION");
	end
end



--
function VuhDoHealComms:HealComm_HealStopped(_, aCasterGUID, _, aHealType, anIsInterrupted, ...)
	VuhDoHealComms:HealComm_HealStarted(nil, aCasterGUID, aSpellID, aHealType, nil, ...);
end
