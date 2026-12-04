local addon = select(2,...);
local framecolors = addon.config.global.framecolors;
local texture = addon.config.media.statusbar;


classIdToName = {
    [0]  = "WARLOCK",
    [1]  = "WARRIOR",
    [2]  = "PALADIN",
    [3]  = "HUNTER",
    [4]  = "ROGUE",
    [5]  = "PRIEST",
    [6]  = "DEATHKNIGHT",
    [7]  = "SHAMAN",
    [8]  = "MAGE",
    [9]  = "WARLOCK",
    [10] = "DRUID",
    [11] = "DRUID",
    -- HoT: classless. Players are a Timewalker or one of six archetypes; use HoT's own tokens (they are in
    -- RAID_CLASS_COLORS with HoT's colours) instead of mapping them onto WotLK classes.
    [12] = "TIMEWALKER",
    [13] = "SUB_WARDEN",
    [14] = "SUB_HISTORIAN",
    [15] = "SUB_WEAVER",
    [16] = "SUB_WATCHER",
    [17] = "SUB_RANGER",
    [18] = "SUB_SAVAGE",
}

function GetClassNameFromId(classId)
    return classIdToName[classId] or "Unknown"
end

-- HoT: a player's "class" is their archetype (GetUnitSubclass, nil until the server answers: Timewalker until
-- then). Their UnitClass token is not used: it can be a stale stock class. NPCs keep their stock class.
function HoT_SubClassFromUnit(unit)
	if unit and UnitIsPlayer(unit) and GetUnitSubclass then
		return classIdToName[GetUnitSubclass(unit) or 12] or "TIMEWALKER"
	end
	return select(2, UnitClass(unit or ""))
end

-- HoT: archetype id for a token, for the archetype icons (GetTimewalkerSubclassIcon)
local HOT_ARCHETYPE_IDS = {
	TIMEWALKER = 12, SUB_WARDEN = 13, SUB_HISTORIAN = 14, SUB_WEAVER = 15,
	SUB_WATCHER = 16, SUB_RANGER = 17, SUB_SAVAGE = 18,
}

-- HoT: the icon of a player's archetype (its root talent), or nil for non-players / non-HoT clients
function HoT_ArchetypeIconFromUnit(unit)
	if unit and UnitIsPlayer(unit) and GetTimewalkerSubclassIcon then
		return GetTimewalkerSubclassIcon(HOT_ARCHETYPE_IDS[HoT_SubClassFromUnit(unit)] or 12)
	end
end

--[[
/**
 * element: colour
 * contains class colors
 * https://github.com/s0h2x/
 *  (c) 2022, s0h2x
 *
 * This file is provided as is (no warranties).
 */
]]

-- /* lua lib */
local unpack = unpack
local select = select
local pairs = pairs
local next = next

-- /* WoW APIs */
local UnitIsConnected = UnitIsConnected
local UnitClass = UnitClass
local UnitIsPlayer = UnitIsPlayer
local UnitReaction = UnitReaction
local UnitIsTapped = UnitIsTapped
local UnitIsTappedByAllThreatList = UnitIsTappedByAllThreatList
local UnitPlayerControlled = UnitPlayerControlled
local UnitIsTappedByPlayer = UnitIsTappedByPlayer
local FACTION_BAR_COLORS = FACTION_BAR_COLORS
local RAID_CLASS_COLORS = RAID_CLASS_COLORS
local CUSTOM_CLASS_COLORS = CUSTOM_CLASS_COLORS
local hooksecurefunc = hooksecurefunc

-- /* get textures */
local nextframes = {
	PlayerFrameTexture,TargetFrameTextureFrameTexture,TargetFrameToTTextureFrameTexture,
	FocusFrameTextureFrameTexture,FocusFrameToTTextureFrameTexture,
	PetFrameTexture,
    Boss1TargetFrameTextureFrameTexture,Boss2TargetFrameTextureFrameTexture,
    Boss3TargetFrameTextureFrameTexture,Boss4TargetFrameTextureFrameTexture,
    Boss5TargetFrameTextureFrameTexture,
}

local nextcastbars = {
	CastingBarFrame,FocusFrameSpellBar,TargetFrameSpellBar,PetCastingBarFrame,
	ArenaEnemyFrame1CastingBar,ArenaEnemyFrame2CastingBar,ArenaEnemyFrame3CastingBar,
	ArenaEnemyFrame4CastingBar,ArenaEnemyFrame5CastingBar,PartyCastingBar1,
	PartyCastingBar2,PartyCastingBar3,PartyCastingBar4
}

local colors = setmetatable({},{__index = function(self, key)
	local tbl = RAID_CLASS_COLORS[key] or RAID_CLASS_COLORS.TIMEWALKER or {r = 1, g = 1, b = 1}; -- HoT: never index a missing class
	tbl = {tbl.r*1.28, tbl.g*1.28, tbl.b*1.28}
	self[key] = tbl
	return tbl
end})
 
-- /* set statusbar color for other bars */
local setbarcolor = PlayerFrameHealthBar.SetStatusBarColor
local function otherbarscolour_hook(self)
    local class = HoT_SubClassFromUnit(self.unit)
    if class and UnitIsPlayer(self.unit) then
        setbarcolor(self, unpack(colors[class]))
	end
end

-- /* set statusbar color for UnitIsPlayer */
local function set_statuscolour(healthbar, unit)
	if UnitIsPlayer(unit) and unit == healthbar.unit and UnitClass(unit) then
		if (not UnitIsConnected(unit)) then
			healthbar:SetStatusBarColor(.6, .6, .6, .5)
			return
		end
		-- local _, class = UnitClass(unit)
		local class = HoT_SubClassFromUnit(unit)
		local color = CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[class] or RAID_CLASS_COLORS[class];
		if class and color then -- HoT: guard unknown tokens
			healthbar:SetStatusBarColor(color.r*1.18, color.g*1.18, color.b*1.18)
		end
	elseif UnitExists(unit) and not UnitIsPlayer(unit) and unit == healthbar.unit then
		local reaction = FACTION_BAR_COLORS[UnitReaction(unit,'player')]
		if reaction then
			healthbar:SetStatusBarColor(reaction.r*1.42, reaction.g*1.42, reaction.b*1.42)
		else
			healthbar:SetStatusBarColor(0, .6, .1)
		end
		if (not UnitPlayerControlled(unit) and UnitIsTapped(unit) and not UnitIsTappedByPlayer(unit) and not UnitIsTappedByAllThreatList(unit)) then
			healthbar:SetStatusBarColor(.5, .5, .5) -- gray if npc is tapped by other player
		end
	end
end

local function setuphook(self)
	hooksecurefunc(self,'SetStatusBarColor',otherbarscolour_hook)
	self:SetStatusBarTexture(texture)
end

for _,frame in pairs(nextcastbars) do setuphook(frame) end
for _,frame in next, nextframes do frame:SetVertexColor(unpack(framecolors)) end

-- /* setup statusbar texture */
hooksecurefunc(getmetatable(PlayerFrameHealthBar).__index, 'Show', function(sb)
	if sb:GetParent().healthbar then
		if (not sb.style) then
			sb:SetStatusBarTexture(texture)
			sb:GetStatusBarTexture():SetHorizTile(true)
			sb.style = true
		end
	end
end)
-- HoT: archetypes are cleared on entering the world and arrive a moment later with UNIT_LEVEL (the player's
-- also changes with their first talent point or a reset). Bars coloured in between stay Timewalker orange
-- until their health changes, so recolour the bars showing that unit when it arrives.
do
	local healthbars = {
		'PlayerFrameHealthBar', 'TargetFrameHealthBar', 'FocusFrameHealthBar',
		'TargetFrameToTHealthBar', 'FocusFrameToTHealthBar',
		'PartyMemberFrame1HealthBar', 'PartyMemberFrame2HealthBar',
		'PartyMemberFrame3HealthBar', 'PartyMemberFrame4HealthBar',
	}
	local function recolour(unit)
		for _, name in ipairs(healthbars) do
			local bar = _G[name]
			if bar and bar.unit and UnitExists(bar.unit) and (not unit or UnitIsUnit(bar.unit, unit)) then
				set_statuscolour(bar, bar.unit)
			end
		end
	end
	local ev = CreateFrame('Frame')
	ev:RegisterEvent('UNIT_LEVEL')
	for _, e in ipairs({'HOT_TALENT_LEARN_RESPONSE', 'HOT_TALENT_RESET', 'HOT_TALENT_LEARNT_UPDATE'}) do
		pcall(ev.RegisterEvent, ev, e)
	end
	ev:SetScript('OnEvent', function(_, event, unit)
		if event == 'UNIT_LEVEL' then
			if unit and UnitIsPlayer(unit) then recolour(unit) end
		else
			recolour('player')
		end
	end)
end

hooksecurefunc('UnitFrameHealthBar_Update',set_statuscolour)
hooksecurefunc('HealthBar_OnValueChanged',function(self) set_statuscolour(self,self.unit) end)
hooksecurefunc('CastingBarFrame_OnLoad',setuphook)