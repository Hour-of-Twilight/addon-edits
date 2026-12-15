--[[
	tab.lua
		An account bank tab button: an owned tab, or the next tab to buy. Right click renames an owned tab.
--]]

local Bagnon = LibStub('AceAddon-3.0'):GetAddon('Bagnon')
local AccountBank = Bagnon.AccountBank
local Tab = Bagnon.Classy:New('CheckButton')
Bagnon.AccountTab = Tab

local SIZE = 32
local NORMAL_TEXTURE_SIZE = 64 * (SIZE/36)

function Tab:New(id, parent)
	local tab = self:Bind(CreateFrame('CheckButton', 'BagnonAccountTab' .. id, parent))
	tab:SetWidth(SIZE)
	tab:SetHeight(SIZE)
	tab:SetID(id)

	local icon = tab:CreateTexture(tab:GetName() .. 'IconTexture', 'BORDER')
	icon:SetAllPoints(tab)
	tab.icon = icon

	local nt = tab:CreateTexture(tab:GetName() .. 'NormalTexture')
	nt:SetTexture([[Interface\Buttons\UI-Quickslot2]])
	nt:SetWidth(NORMAL_TEXTURE_SIZE)
	nt:SetHeight(NORMAL_TEXTURE_SIZE)
	nt:SetPoint('CENTER', 0, -1)
	tab:SetNormalTexture(nt)

	local pt = tab:CreateTexture()
	pt:SetTexture([[Interface\Buttons\UI-Quickslot-Depress]])
	pt:SetAllPoints(tab)
	tab:SetPushedTexture(pt)

	local ht = tab:CreateTexture()
	ht:SetTexture([[Interface\Buttons\ButtonHilight-Square]])
	ht:SetAllPoints(tab)
	tab:SetHighlightTexture(ht)

	local ct = tab:CreateTexture()
	ct:SetTexture([[Interface\Buttons\CheckButtonHilight]])
	ct:SetAllPoints(tab)
	ct:SetBlendMode('ADD')
	tab:SetCheckedTexture(ct)

	tab:RegisterForClicks('anyUp')
	tab:SetScript('OnClick', tab.OnClick)
	tab:SetScript('OnEnter', tab.OnEnter)
	tab:SetScript('OnLeave', tab.OnLeave)

	return tab
end

function Tab:OnClick(button)
	AccountBank:ClickTab(self:GetID(), button)
	self:Update() -- CheckButtons toggle themselves on click
end

function Tab:OnEnter()
	if self:GetRight() > (GetScreenWidth() / 2) then
		GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
	else
		GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
	end
	GameTooltip:SetText(self.tooltip, nil, nil, nil, nil, 1)
	if self.tooltipHint then
		GameTooltip:AddLine(self.tooltipHint, 0.5, 0.5, 0.5, 1)
	end
	GameTooltip:Show()
end

function Tab:OnLeave()
	if GameTooltip:IsOwned(self) then
		GameTooltip:Hide()
	end
end

-- returns false when this tab is neither owned nor the next one to buy
function Tab:Update()
	local id = self:GetID()
	local numTabs, maxTabs = AccountBank:GetInfo()

	if id <= numTabs then
		local name, icon = GetAccountBankTabInfo(id)
		if not name or name == '' then
			name = format(ACCOUNT_BANK_TAB_NUMBER or 'Tab %d', id)
		end
		self.icon:SetTexture(icon or ACCOUNT_BANK_DEFAULT_ICON)
		self.tooltip = name
		self.tooltipHint = ACCOUNT_BANK_HINT
	elseif id == numTabs + 1 and id <= maxTabs then
		self.icon:SetTexture(ACCOUNT_BANK_NEW_TAB_ICON or [[Interface\GuildBankFrame\UI-GuildBankFrame-NewTab]])
		self.tooltip = ACCOUNT_BANK_BUY_TAB or 'Purchase New Tab'
		self.tooltipHint = nil
	else
		return false
	end

	self:SetChecked(id == AccountBank:GetCurrentTab())
	if GameTooltip:IsOwned(self) then
		self:OnEnter()
	end
	return true
end
