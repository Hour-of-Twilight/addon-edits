--[[
	savedFrameSettings.lua
		Defaults for the account bank frame: the inventory's, placed where HoT's window opens
--]]

local Bagnon = LibStub('AceAddon-3.0'):GetAddon('Bagnon')
local SavedFrameSettings = Bagnon.SavedFrameSettings

local getDefaultSettings = SavedFrameSettings.GetDefaultSettings
function SavedFrameSettings:GetDefaultSettings(frameID)
	if (frameID or self:GetFrameID()) ~= 'accountbank' then
		return getDefaultSettings(self, frameID)
	end

	local defaults = SavedFrameSettings.accountBankDefaults
	if not defaults then
		defaults = {}
		for k, v in pairs(self:GetDefaultInventorySettings()) do
			defaults[k] = v
		end
		defaults.point = 'TOPLEFT'
		defaults.x = 16
		defaults.y = -104
		defaults.frameBorderColor = {0.6, 0.4, 1, 1}
		SavedFrameSettings.accountBankDefaults = defaults
	end
	return defaults
end
