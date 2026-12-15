--[[
	currencyFrame.lua
		The account bank currencies (section unlocks, tab purchases), where Bagnon shows money
--]]

local Bagnon = LibStub('AceAddon-3.0'):GetAddon('Bagnon')
local AccountBank = Bagnon.AccountBank
local CurrencyFrame = Bagnon.Classy:New('Frame')
Bagnon.AccountCurrencyFrame = CurrencyFrame

local function Currency_OnEnter(self)
	AccountBankCurrency_OnEnter(self, self.kind) -- HoT: item tooltip of the currency
end

local function CreateCurrency(parent, kind)
	local b = CreateFrame('Button', nil, parent)
	b.kind = kind
	b:SetHeight(16)
	b.icon = b:CreateTexture(nil, 'ARTWORK')
	b.icon:SetWidth(14)
	b.icon:SetHeight(14)
	b.icon:SetPoint('LEFT')
	b.count = b:CreateFontString(nil, 'ARTWORK', 'NumberFontNormalRight')
	b.count:SetPoint('LEFT', b.icon, 'RIGHT', 3, 0)
	b:SetScript('OnEnter', Currency_OnEnter)
	b:SetScript('OnLeave', GameTooltip_Hide)
	return b
end

function CurrencyFrame:New(frameID, parent)
	local f = self:Bind(CreateFrame('Frame', nil, parent))
	f:Hide() -- OnShow draws it when Bagnon places it
	f.frameID = frameID
	f:SetHeight(16)
	f.tab = CreateCurrency(f, 'tab')
	f.tab:SetPoint('RIGHT', f, 'RIGHT', -8, 0)
	f.section = CreateCurrency(f, 'section')
	f.section:SetPoint('RIGHT', f.tab, 'LEFT', -10, 0)

	f:SetScript('OnShow', f.OnShow)
	f:SetScript('OnHide', f.OnHide)
	return f
end

function CurrencyFrame:OnShow()
	self:UnregisterAllMessages()
	self:RegisterMessage('ACCOUNT_BANK_UPDATE', 'Update')
	self:Update()
end

function CurrencyFrame:OnHide()
	self:UnregisterAllMessages()
end

local function SetCurrency(b, icon, owned)
	b.icon:SetTexture(icon)
	b.count:SetText(owned)
	b:SetWidth(14 + 3 + b.count:GetStringWidth())
end

function CurrencyFrame:Update()
	local _, sectionIcon, sectionOwned = AccountBank:GetSectionCurrency()
	local _, tabIcon, tabOwned = AccountBank:GetTabCurrency()
	SetCurrency(self.section, sectionIcon, sectionOwned)
	SetCurrency(self.tab, tabIcon, tabOwned)
	self:SetWidth(self.section:GetWidth() + self.tab:GetWidth() + 10 + 8)
end
