--[[
	accountBankButton.lua
		HoT: opens Hour of Twilight's account bank. HoT's own button sits on BankFrame, which Bagnon hides.
--]]

local Bagnon = LibStub('AceAddon-3.0'):GetAddon('Bagnon')
local AccountBankButton = Bagnon.Classy:New('Button')
Bagnon.AccountBankButton = AccountBankButton

local SIZE = 20
local NORMAL_TEXTURE_SIZE = 64 * (SIZE/36)

function AccountBankButton:New(parent)
	local b = self:Bind(CreateFrame('Button', nil, parent))
	b:SetWidth(SIZE)
	b:SetHeight(SIZE)
	b:RegisterForClicks('anyUp')

	local nt = b:CreateTexture()
	nt:SetTexture([[Interface\Buttons\UI-Quickslot2]])
	nt:SetWidth(NORMAL_TEXTURE_SIZE)
	nt:SetHeight(NORMAL_TEXTURE_SIZE)
	nt:SetPoint('CENTER', 0, -1)
	b:SetNormalTexture(nt)

	local pt = b:CreateTexture()
	pt:SetTexture([[Interface\Buttons\UI-Quickslot-Depress]])
	pt:SetAllPoints(b)
	b:SetPushedTexture(pt)

	local ht = b:CreateTexture()
	ht:SetTexture([[Interface\Buttons\ButtonHilight-Square]])
	ht:SetAllPoints(b)
	b:SetHighlightTexture(ht)

	local icon = b:CreateTexture()
	icon:SetAllPoints(b)
	icon:SetTexture(ACCOUNT_BANK_DEFAULT_ICON or [[Interface\Icons\INV_Misc_Bag_10_Blue]])

	b:SetScript('OnClick', b.OnClick)
	b:SetScript('OnEnter', b.OnEnter)
	b:SetScript('OnLeave', b.OnLeave)
	return b
end

function AccountBankButton:OnClick()
	if type(OpenAccountBank) == 'function' then
		AccountBankFrame.fromBankFrame = true -- else HoT hides BankFrame, which closes the bank
		OpenAccountBank()
	end
end

function AccountBankButton:OnEnter()
	if self:GetRight() > (GetScreenWidth() / 2) then
		GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
	else
		GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
	end
	GameTooltip:SetText(ACCOUNT_BANK_TITLE or 'Account Bank')
	if ACCOUNT_BANK_ONLY_UNBOUND then
		GameTooltip:AddLine(ACCOUNT_BANK_ONLY_UNBOUND, 1, 1, 1, 1)
	end
	GameTooltip:Show()
end

function AccountBankButton:OnLeave()
	if GameTooltip:IsOwned(self) then
		GameTooltip:Hide()
	end
end

-- shown on the bank frame while the player is at a banker and the server has the account bank enabled
function AccountBankButton:IsAvailable()
	return type(OpenAccountBank) == 'function' and AccountBankFrame and IsFeatureEnabled
		and IsFeatureEnabled(HOT_FEATURE_ACCOUNT_BANK or 4) and Bagnon.PlayerInfo:AtBank()
end

-- the account bank takes the bank window's place, as it does for HoT's own bank window
if AccountBankFrame then
	AccountBankFrame:HookScript('OnShow', function()
		if Bagnon:IsFrameEnabled('bank') then
			Bagnon.FrameSettings:Get('bank'):Hide(true) -- forced: the bank may have been opened more than once
		end
	end)
end
