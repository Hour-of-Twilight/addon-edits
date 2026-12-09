local _, Engine = ...
local Handler = Engine:GetHandler("UnitFrame")

-- WoW API
local GetComboPoints = GetComboPoints
local UnitExists = UnitExists
local UnitHasVehicleUI = UnitHasVehicleUI

local MAX_COMBO_POINTS = MAX_COMBO_POINTS or 5

-- HoT: every player can have combo points, and they belong to the player, not the target.
-- HoT's "Combo Point Frame" setting (cvar comboPointAnchor) shows them at the player frame
-- (default) or the target frame. The player frame and the target frame each have a display;
-- only the one the setting picks is shown. The Rogue Anticipation code (MoP) was removed.
local Update = function(self, event, ...)
	local unit = self.unit
	if unit == "pet" then 
		return 
	end
	local ComboPoints = self.ComboPoints

	local vehicle = UnitHasVehicleUI("player")
	local onPlayer = (unit == "player" or unit == "vehicle")
	local shown
	if onPlayer then
		shown = Engine:GetHandler("HoT").ComboAnchor() == "player"
	else
		shown = Engine:GetHandler("HoT").ComboAnchor() == "target" and UnitExists("target")
	end

	local cp = shown and GetComboPoints(vehicle and "vehicle" or "player") or 0
	for i = 1, MAX_COMBO_POINTS do
		if i <= cp then
			ComboPoints[i]:Show()
		else
			ComboPoints[i]:Hide()
		end
	end
	
	if ComboPoints.PostUpdate then
		return ComboPoints:PostUpdate()
	end
end

local Enable = function(self, unit)
	local ComboPoints = self.ComboPoints
	if ComboPoints then
		self:RegisterEvent("PLAYER_ENTERING_WORLD", Update)
		self:RegisterEvent("PLAYER_TARGET_CHANGED", Update)
		self:RegisterEvent("UNIT_COMBO_POINTS", Update)
		self:RegisterEvent("HOT_COMBO_POINT_ANCHOR", Update) -- HoT: the player changed the setting
	end
end

local Disable = function(self, unit)
	local ComboPoints = self.ComboPoints
	if ComboPoints then
		self:UnregisterEvent("PLAYER_ENTERING_WORLD", Update)
		self:UnregisterEvent("PLAYER_TARGET_CHANGED", Update)
		self:UnregisterEvent("UNIT_COMBO_POINTS", Update)
		self:UnregisterEvent("HOT_COMBO_POINT_ANCHOR", Update)
	end
end

Handler:RegisterElement("ComboPoints", Enable, Disable, Update)
