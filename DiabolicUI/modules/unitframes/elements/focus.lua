-- HoT: Focus. Every Hour of Twilight player has mana and Focus (power type 2, a HoT resource that
-- replaces rage and energy), and HoT's player frame shows health, mana and Focus. On the player's
-- power globe, mana fills the left half and Focus the right half. While the frame shows a vehicle
-- (or there is no Focus), the Focus half hides and mana gets the whole globe back.
local _, Engine = ...
local Handler = Engine:GetHandler("UnitFrame")

local floor, unpack = math.floor, unpack
local UnitAffectingCombat = UnitAffectingCombat
local UnitPower = UnitPower
local UnitPowerMax = UnitPowerMax

local FOCUS = 2 -- power type index

-- the addon's own Focus colours (as in power.lua)
local colors = {
	{ 250/255, 125/255, 62/255, 1, "bar" },
	{ 255/255, 127/255, 63/255, .9, "moon" },
	{ 218/255, 109/255, 54/255, .7, "smoke" },
	{ 139/255, 69/255, 34/255, 1, "shade" }
}

local split = function(self, on)
	local Focus, Power = self.Focus, self.Power
	if on then
		if not Focus:IsShown() then
			Focus:Show()
		end
		if Power and Power.SetCrop and Power:GetCrop() ~= "LEFT" then
			Power:SetCrop("LEFT")
		end
	else
		if Focus:IsShown() then
			Focus:Hide()
		end
		if Power and Power.SetCrop and Power:GetCrop() then
			Power:SetCrop(nil)
		end
	end
end

local Update = function(self, event, ...)
	local Focus = self.Focus
	if not Focus._colored then
		for i = 1, #colors do
			Focus:SetStatusBarColor(unpack(colors[i]))
		end
		Focus._colored = true
	end

	local focus, focusmax = 0, 0
	if self.unit == "player" then
		focus = UnitPower("player", FOCUS)
		focusmax = UnitPowerMax("player", FOCUS)
	end
	if focusmax <= 0 then
		split(self, false)
		return
	end
	split(self, true)

	Focus:SetMinMaxValues(0, focusmax)
	Focus:SetValue(focus)

	if Focus.Value then
		if UnitAffectingCombat("player") then
			Focus.Value:SetFormattedText("%d / %d", floor(focus), floor(focusmax))
			Focus.Value:Show()
		else
			Focus.Value:Hide()
		end
	end
end

-- Focus regenerates between server updates; like HoT's own Focus bar, the element is polled
-- (Focus.frequent) rather than waiting for UNIT_FOCUS.
local Enable = function(self)
	if self.Focus and not self.Focus.frequent then
		self:RegisterEvent("UNIT_FOCUS", Update)
		self:RegisterEvent("UNIT_MAXFOCUS", Update)
		self:RegisterEvent("PLAYER_ENTERING_WORLD", Update)
	end
end

local Disable = function(self)
	if self.Focus and not self.Focus.frequent then
		self:UnregisterEvent("UNIT_FOCUS", Update)
		self:UnregisterEvent("UNIT_MAXFOCUS", Update)
		self:UnregisterEvent("PLAYER_ENTERING_WORLD", Update)
	end
end

Handler:RegisterElement("Focus", Enable, Disable, Update)
