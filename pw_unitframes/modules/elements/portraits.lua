local addon = select(2,...);
local config = addon.config;
local own, src, tot = config.global, config.media, config.targettarget;



-- /* lua lib */
local unpack = unpack
local select = select

-- /* WoW APIs */
local UnitClass = UnitClass
local UnitIsPlayer = UnitIsPlayer
local hooksecurefunc = hooksecurefunc
local CLASS_ICON_TCOORDS = CLASS_ICON_TCOORDS

local squareicn = [[Interface\Glues\CharacterCreate\UI-CharacterCreate-Classes]]

--[[
/**
 * element: portraits
 * contains unit class portrait textures
 * https://github.com/s0h2x/
 *  (c) 2022, s0h2x
 *
 * This file is provided as is (no warranties).
 */
]]

hooksecurefunc('UnitFramePortrait_Update',function(self)
	if self.portrait and own.classportraits then
		local hotIcon = UnitIsPlayer(self.unit) and HoT_ArchetypeIconFromUnit(self.unit)
		if hotIcon then
			-- HoT: archetype icon (CLASS_ICON_TCOORDS points every HoT token at the warrior icon)
			if (tot.squarestyle and self.unit == 'targettarget' and self.unit == 'focus-target') then
				self.portrait:SetTexture(hotIcon)
				self.portrait:SetTexCoord(.08,.92,.08,.92)
			else
				SetPortraitToTexture(self.portrait, hotIcon)
				self.portrait:SetTexCoord(0, 1, 0, 1)
			end
		elseif UnitIsPlayer(self.unit) then
			local class = CLASS_ICON_TCOORDS[HoT_SubClassFromUnit(self.unit)]
			if class then
				-- checking targetoftargets and set square icons if config is squarestyle:
				if (tot.squarestyle and self.unit == 'targettarget' and self.unit == 'focus-target') then
					self.portrait:SetTexture(squareicn)
				else
					if own.prettyportraits then self.portrait:SetTexture(src.portraits)
					else self.portrait:SetTexture('Interface\\TargetingFrame\\UI-Classes-Circles') end
				end
				self.portrait:SetTexCoord(unpack(class))
			end
		else
			if (tot.squarestyle and self.unit == 'targettarget' and self.unit == 'focus-target') then
				self.portrait:SetTexCoord(.08,.92,.08,.92)
			else
				self.portrait:SetTexCoord(0, 1, 0, 1)
			end
		end
	end
end);

-- HoT: the archetype arrives after the unit appears (UNIT_LEVEL), and the player's changes with their first
-- talent point or a reset; redraw the portraits that show that unit.
do
	local portraitFrames = {
		'PlayerFrame', 'TargetFrame', 'FocusFrame', 'TargetFrameToT', 'FocusFrameToT',
		'PartyMemberFrame1', 'PartyMemberFrame2', 'PartyMemberFrame3', 'PartyMemberFrame4',
	}
	local function refresh(unit, force)
		if not own.classportraits and not force then return end
		for _, name in ipairs(portraitFrames) do
			local frame = _G[name]
			if frame and frame.portrait and frame.unit and (not unit or UnitIsUnit(frame.unit, unit)) then
				if force then frame.portrait:SetTexCoord(0, 1, 0, 1) end -- undo the class icon crop
				UnitFramePortrait_Update(frame)
			end
		end
	end
	-- HoT: used by the options panel (modules/options.lua) when the portrait setting changes
	addon.RefreshPortraits = function() refresh(nil, true) end
	local ev = CreateFrame('Frame')
	ev:RegisterEvent('UNIT_LEVEL')
	for _, e in ipairs({'HOT_TALENT_LEARN_RESPONSE', 'HOT_TALENT_RESET', 'HOT_TALENT_LEARNT_UPDATE'}) do
		pcall(ev.RegisterEvent, ev, e)
	end
	ev:SetScript('OnEvent', function(_, event, unit)
		if event == 'UNIT_LEVEL' then
			if unit and UnitIsPlayer(unit) then refresh(unit) end
		else
			refresh('player')
		end
	end)
end