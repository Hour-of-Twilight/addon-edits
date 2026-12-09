local _, Engine = ...
local Module = Engine:GetModule("ActionBars")
local ControllerWidget = Module:SetWidget("Controller: Stance")
local L = Engine:GetLocale()

-- Lua API
local tconcat, tinsert = table.concat, table.insert

-- WoW API
local GetNumShapeshiftForms = GetNumShapeshiftForms

-- HoT: Hour of Twilight is classless, so any character can have stances, auras and totems.
-- The stance/aura bar is always shown as a row above the action bars (it was hidden behind a
-- button), moving up with the number of bars; the totem bar sits above it (modules/blizzard/totembar.lua),
-- as in HoT's own UI. The old stance button became a Diablo-style talent button: it shows only
-- while the player has unspent talent points, and opens the talent window.

ControllerWidget.OnEnable = function(self)
	local control_config = Module.config.structure.controllers.stance

	local UICenter = Engine:GetFrame()
	local Main = Module:GetWidget("Controller: Main"):GetFrame()
	local Side = Module:GetWidget("Controller: Side"):GetFrame()

	local point = control_config.position.point
	local anchor = control_config.position.anchor
	local anchor_point = control_config.position.anchor_point
	local xoffset = control_config.position.xoffset
	local yoffset = control_config.position.yoffset

	if anchor == "UICenter" then
		anchor = UICenter
	elseif anchor == "Main" then
		anchor = Main
	elseif anchor == "Side" then
		anchor = Side
	end

	-- holder for the stance bar; sized to the bar, so whatever sits above it follows
	self.Controller = CreateFrame("Frame", nil, UICenter, "SecureHandlerAttributeTemplate")
	self.Controller:SetFrameStrata("MEDIUM")
	self.Controller:SetFrameLevel(20) -- above the action bar artwork
	self.Controller:SetPoint(point, anchor, anchor_point, xoffset, yoffset)
	self.Controller:SetSize(.0001, .0001)

	self:CreateTalentButton()

	self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnEvent")
	self:RegisterEvent("UPDATE_BONUS_ACTIONBAR", "OnEvent")
	self:RegisterEvent("UPDATE_VEHICLE_ACTIONBAR", "OnEvent")
	self:RegisterEvent("ACTIONBAR_PAGE_CHANGED", "OnEvent")
	self:RegisterEvent("UPDATE_SHAPESHIFT_FORM", "OnEvent")
	self:RegisterEvent("UPDATE_SHAPESHIFT_FORMS", "OnEvent")
	self:RegisterEvent("UPDATE_SHAPESHIFT_USABLE", "OnEvent")
	self:RegisterEvent("UPDATE_POSSESS_BAR", "OnEvent")
end

ControllerWidget.OnEvent = function(self, event, ...)
	if event == "PLAYER_ENTERING_WORLD" then
		self:UpdateBarArtwork() -- this is where we style the stancebuttons
		self:UnregisterEvent("PLAYER_ENTERING_WORLD", "OnEvent") -- should only need it once
	end
	self:UpdateStanceBar()
	self:UpdateTalentButton()
end

-- Size the holder to the bar (a sliver while there are no forms) and hide it in vehicles.
-- Protected frames can't change during combat; Wrap runs it after combat when needed.
ControllerWidget.UpdateStanceBar = Engine:Wrap(function(self)
	local Controller = self.Controller
	local bar_config = Module.config.structure.bars.stance
	Controller:SetSize(unpack(bar_config.bar_size[GetNumShapeshiftForms() or 0] or bar_config.bar_size[0]))

	if not self.driver_set then
		UnregisterStateDriver(Controller, "visibility")
		RegisterStateDriver(Controller, "visibility", "[bonusbar:5]hide; [vehicleui]hide; show")
		self.driver_set = true
	end
end)

-- Callback to update the actual stance bar's button artwork.
-- The bar and buttons are created later, so it can't be done on controller init.
ControllerWidget.UpdateBarArtwork = function(self)
	local Bar = Module:GetWidget("Bar: Stance"):GetFrame()
	if Bar then
		Bar:UpdateStyle()
	end
end

-- The frame the stance bar is parented to.
ControllerWidget.GetFrame = function(self)
	return self.Controller
end


-- Talent button
--------------------------------------------------------------------
local unspentPoints = function()
	if type(GetCachedTalentFreePoints) ~= "function" then
		return 0
	end
	return tonumber(GetCachedTalentFreePoints()) or 0
end

local talentsUnlocked = function()
	return type(HasUnlockedTalentsAndOtherMenuOptions) ~= "function" or HasUnlockedTalentsAndOtherMenuOptions()
end

ControllerWidget.CreateTalentButton = function(self)
	local button_config = Module.config.visuals.stance.button

	-- not a secure button: it only opens a window, so it can show and hide in combat
	local TalentButton = CreateFrame("Button", nil, Engine:GetFrame())
	TalentButton:Hide()
	TalentButton:SetSize(unpack(button_config.size))
	TalentButton:SetFrameStrata("MEDIUM")
	TalentButton:SetFrameLevel(50)

	TalentButton.Normal = TalentButton:CreateTexture(nil, "BORDER")
	TalentButton.Normal:SetPoint(unpack(button_config.texture_position))
	TalentButton.Normal:SetSize(unpack(button_config.texture_size))
	TalentButton.Normal:SetTexture(button_config.textures.normal)

	TalentButton.Pushed = TalentButton:CreateTexture(nil, "BORDER")
	TalentButton.Pushed:Hide()
	TalentButton.Pushed:SetPoint(unpack(button_config.texture_position))
	TalentButton.Pushed:SetSize(unpack(button_config.texture_size))
	TalentButton.Pushed:SetTexture(button_config.textures.pushed)

	TalentButton:SetScript("OnMouseDown", function(self)
		self.Pushed:Show()
		self.Normal:Hide()
	end)
	TalentButton:SetScript("OnMouseUp", function(self)
		self.Normal:Show()
		self.Pushed:Hide()
	end)
	TalentButton:SetScript("OnEnter", function(self)
		GameTooltip_SetDefaultAnchor(GameTooltip, self)
		GameTooltip:AddLine(TALENTS or "Talents")
		local points = unspentPoints()
		GameTooltip:AddLine((UNSPENT_TALENT_POINTS or "Unspent Talents: %s"):format(points), 1, 1, 1)
		GameTooltip:AddLine("<Left-click> to spend your talent points.", 0, .7, 0)
		GameTooltip:Show()
	end)
	TalentButton:SetScript("OnLeave", function(self) GameTooltip:Hide() end)
	TalentButton:SetScript("OnClick", function(self)
		if ToggleTalentFrame then
			ToggleTalentFrame() -- HoT's version respects the intro quest lock
		end
	end)
	TalentButton:RegisterForClicks("LeftButtonUp")

	local events = CreateFrame("Frame")
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "HOT_TALENT_POINTS", "HOT_TALENT_SMALL_CACHE",
			"HOT_TALENT_LEARN_RESPONSE", "HOT_TALENT_UNLEARN_RESPONSE", "HOT_TALENT_RESET",
			"HOT_TALENT_LEARNT_UPDATE", "HOT_TALENT_LEVEL", "ACHIEVEMENT_EARNED",
			"UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE" }) do
		events:RegisterEvent(event)
	end
	events:SetScript("OnEvent", function(_, event, ...)
		if event == "HOT_TALENT_LEVEL" and CustomRequestTalentPoints then
			CustomRequestTalentPoints() -- a new talent level brings a point; ask for the count
		end
		self:UpdateTalentButton()
	end)

	self.TalentButton = TalentButton
end

ControllerWidget.UpdateTalentButton = function(self)
	local TalentButton = self.TalentButton
	if not TalentButton then
		return
	end

	-- above the totem bar when it shows, else above the stance bar
	local holder = MultiCastActionBarFrame and MultiCastActionBarFrame:IsShown() and MultiCastActionBarFrame:GetParent()
	TalentButton:ClearAllPoints()
	TalentButton:SetPoint("BOTTOM", holder or self.Controller, "TOP", 0, 6)

	if unspentPoints() > 0 and talentsUnlocked() and not UnitHasVehicleUI("player") then
		TalentButton:Show()
	else
		TalentButton:Hide()
	end
end
