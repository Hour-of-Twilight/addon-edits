--[[
	tabFrame.lua
		The row of account bank tabs, where Bagnon shows the bag buttons
--]]

local Bagnon = LibStub('AceAddon-3.0'):GetAddon('Bagnon')
local TabFrame = Bagnon.Classy:New('Frame')
Bagnon.AccountTabFrame = TabFrame

local SPACING = 4

function TabFrame:New(frameID, parent)
	local f = self:Bind(CreateFrame('Frame', nil, parent))
	f:Hide()
	f.frameID = frameID
	f.tabs = {}
	for id = 1, ACCOUNT_BANK_TAB_BUTTONS or 6 do
		f.tabs[id] = Bagnon.AccountTab:New(id, f)
	end

	f:SetScript('OnShow', f.OnShow)
	f:SetScript('OnHide', f.OnHide)
	return f
end

function TabFrame:OnShow()
	self:UnregisterAllMessages()
	self:RegisterMessage('ACCOUNT_BANK_UPDATE', 'Update')
	self:Update()
end

function TabFrame:OnHide()
	self:UnregisterAllMessages()
end

function TabFrame:Update()
	local prev
	local shown = 0
	for _, tab in ipairs(self.tabs) do
		if tab:Update() then
			tab:ClearAllPoints()
			if prev then
				tab:SetPoint('LEFT', prev, 'RIGHT', SPACING, 0)
			else
				tab:SetPoint('LEFT', self, 'LEFT', 0, 0)
			end
			tab:Show()
			prev = tab
			shown = shown + 1
		else
			tab:Hide()
		end
	end

	local size = self.tabs[1]:GetWidth()
	local width = math.max(shown, 1) * (size + SPACING) - SPACING
	if math.abs(self:GetWidth() - width) > 0.5 or math.abs(self:GetHeight() - size) > 0.5 then
		self:SetWidth(width)
		self:SetHeight(size)
		self:SendMessage('BAG_FRAME_UPDATE_LAYOUT', self.frameID)
	end
end
