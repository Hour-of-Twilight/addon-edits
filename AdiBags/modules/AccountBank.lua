-- HoT: expose the Account Bank from AdiBags because the client button is on hidden BankFrame.
local addonName, addon = ...
local mod = addon:NewModule('AccountBank', 'AceEvent-3.0')
mod.uiName = 'Account Bank'
mod.uiDesc = 'Show the Account Bank button on the bank window.'

local button
local function Update()
	if not button then return end
	if mod:IsEnabled() and type(OpenAccountBank) == 'function' and IsFeatureEnabled
		and IsFeatureEnabled(HOT_FEATURE_ACCOUNT_BANK or 4) then
		button:Show()
	else
		button:Hide()
	end
end

-- HoT: let repeated clicks close the Account Bank panel.
local function ToggleAccountBank()
	if AccountBankFrame:IsShown() then
		if UIPanelWindows.AccountBankFrame then
			HideUIPanel(AccountBankFrame)
		else
			AccountBankFrame:Hide()
		end
	elseif type(OpenAccountBank) == 'function' then
		AccountBankFrame.fromBankFrame = true
		OpenAccountBank()
	end
end

function mod:OnEnable()
	self:RegisterMessage('AdiBags_BagOpened')
	self:RegisterEvent('HOT_FEATURE_UPDATE', Update)
	Update()
end

function mod:OnDisable()
	Update()
end

function mod:AdiBags_BagOpened(_, name, bag)
	if name ~= 'Bank' then return end
	if not button then
		local frame = bag:GetFrame()
		button = CreateFrame('Button', nil, frame, 'UIPanelButtonTemplate')
		button:SetSize(120, 20)
		button:SetText(ACCOUNT_BANK_BUTTON or 'Account Bank')
		button:SetScript('OnClick', ToggleAccountBank)
		-- HoT: place it immediately left of Tidy Bags in the header.
		frame:AddHeaderWidget(button, -1, 120)
		-- HoT: keep it above the frame-level-100 anchored-mode drag overlay.
		button:SetFrameLevel(101)
	end
	Update()
end
