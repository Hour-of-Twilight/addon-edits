local _, Engine = ...
local Module = Engine:NewModule("TotemBar")

-- HoT: the totem bar sits above the stance/aura bar, as in HoT's own UI (its
-- MultiCastActionBarFrame_GetAnchor), and both follow the action bars as bars are added.
-- This runs on enable (it ran on init), when the action bar controllers exist: on init the
-- anchor was missing, so the totem bar stayed at a fixed spot whatever the number of bars.
-- HoT shows a totem slot whenever the player knows a totem spell for it (any character).
Module.OnEnable = function(self)
	if not MultiCastActionBarFrame then
		return
	end

	local config = self:GetStaticConfig("Blizzard").totembar

	local point, anchor, rpoint, x, y = unpack(config.position)
	local ActionBars = Engine:GetModule("ActionBars")
	if anchor == "Stance" then
		anchor = ActionBars:GetWidget("Controller: Stance"):GetFrame()
	elseif anchor == "Main" then
		anchor = ActionBars:GetWidget("Controller: Main"):GetFrame()
	end
	
	local TotemBarHolder = CreateFrame("Frame", nil, Engine:GetFrame())
	TotemBarHolder:SetFrameStrata("MEDIUM")
	TotemBarHolder:SetFrameLevel(20) -- above the action bar artwork
	TotemBarHolder:SetPoint(point, anchor or Engine:GetFrame(), rpoint, x, y)
	TotemBarHolder:SetWidth(MultiCastActionBarFrame:GetWidth())
	TotemBarHolder:SetHeight(MultiCastActionBarFrame:GetHeight())

	MultiCastActionBarFrame:SetParent(TotemBarHolder)
	MultiCastActionBarFrame:ClearAllPoints()
	MultiCastActionBarFrame:SetPoint("BOTTOMLEFT", TotemBarHolder, "BOTTOMLEFT", 0, 0)
	MultiCastActionBarFrame:SetScript("OnUpdate", nil)
	MultiCastActionBarFrame:SetScript("OnShow", nil)
	MultiCastActionBarFrame:SetScript("OnHide", nil)

	-- hopefully this doesn't taint?
	MultiCastActionBarFrame.SetParent = function() end
	MultiCastActionBarFrame.SetPoint = function() end
	-- HoT: HoT's UIParent_ManageFramePositions re-anchors the totem bar (ClearAllPoints, then SetPoint
	-- above the stance bar or the main bar). With only SetPoint blocked, that left it with no anchor,
	-- frozen where it was, so block ClearAllPoints too.
	MultiCastActionBarFrame.ClearAllPoints = function() end
	MultiCastRecallSpellButton.SetPoint = function() end

	-- HoT: Blizzard hides the totem bar at the end of its slide (OnUpdate, removed above), so it
	-- never hid; hide it when Blizzard asks (after combat, since the bar holds secure buttons)
	hooksecurefunc("HideMultiCastActionBar", function()
		if MultiCastActionBarFrame.mode ~= "hide" then
			return
		end
		if InCombatLockdown() then
			self:RegisterEvent("PLAYER_REGEN_ENABLED", "OnEvent")
		else
			MultiCastActionBarFrame:Hide()
		end
	end)

	-- HoT: the talent button sits on top of the stance and totem bars
	local updateTalentButton = function()
		ActionBars:GetWidget("Controller: Stance"):UpdateTalentButton()
	end
	MultiCastActionBarFrame:HookScript("OnShow", updateTalentButton)
	MultiCastActionBarFrame:HookScript("OnHide", updateTalentButton)

	-- HoT: centre the totems. The bar's frame is sized for every button (summon, four slots, recall),
	-- so size the holder to the buttons that are shown.
	hooksecurefunc("MultiCastActionBarFrame_Update", function() self:UpdateWidth() end)
	MultiCastActionBarFrame:HookScript("OnShow", function() self:UpdateWidth() end)
	self:UpdateWidth()
	
	self.holder = TotemBarHolder
end

local TOTEM_BUTTONS = { "MultiCastSummonSpellButton", "MultiCastSlotButton1", "MultiCastSlotButton2",
	"MultiCastSlotButton3", "MultiCastSlotButton4", "MultiCastRecallSpellButton" }

-- HoT: width of the totem buttons that are shown, from the bar's left edge
Module.UpdateWidth = function(self)
	local holder = self.holder
	if not holder then
		return
	end
	if InCombatLockdown() then
		self.needsWidth = true -- the holder has secure buttons in it
		self:RegisterEvent("PLAYER_REGEN_ENABLED", "OnEvent")
		return
	end
	local left, right = MultiCastActionBarFrame:GetLeft(), nil
	for _, name in ipairs(TOTEM_BUTTONS) do
		local button = _G[name]
		if button and button:IsShown() and button:GetRight() then
			right = math.max(right or 0, button:GetRight())
		end
	end
	if left and right and right > left then
		holder:SetWidth(right - left)
	end
end

Module.OnEvent = function(self, event, ...)
	if event == "PLAYER_REGEN_ENABLED" then
		self:UnregisterEvent("PLAYER_REGEN_ENABLED", "OnEvent")
		if MultiCastActionBarFrame.mode == "hide" then
			MultiCastActionBarFrame:Hide()
		end
		if self.needsWidth then
			self.needsWidth = nil
			self:UpdateWidth()
		end
	end
end
