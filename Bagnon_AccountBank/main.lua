--[[
	main.lua
		Hour of Twilight's account bank in a Bagnon window, the way Bagnon_GuildBank shows the guild bank.

		HoT's own window (AccountBankFrame) runs the account bank: depositing with a right-click in the bags and
		dropping a picked-up item into the bags only work while it is shown. So it stays shown, but off screen and
		no longer a UI panel, and this window drives it through HoT's functions (AccountBankTab_OnClick,
		AccountBankItemButton_OnClick, ...). Disable this addon to get HoT's window back.
--]]

local Bagnon = LibStub('AceAddon-3.0'):GetAddon('Bagnon')
local AccountBank = Bagnon:NewModule('AccountBank', 'AceEvent-3.0')
Bagnon.AccountBank = AccountBank

local FRAME_ID = 'accountbank'

function AccountBank:IsSupported()
	return AccountBankFrame and GetAccountBankInfo and AccountBankItemButton_OnClick and AccountBankTab_OnClick
		and AccountBank_GetCurrentTab and AccountBank_HasPending and true
end

function AccountBank:OnEnable()
	if not self:IsSupported() then return end

	self.frame = Bagnon.AccountFrame:New(FRAME_ID)

	-- not a UI panel: it would take the left of the screen and close with other windows
	UIPanelWindows['AccountBankFrame'] = nil
	AccountBankFrame:SetClampedToScreen(false)
	AccountBankFrame:HookScript('OnShow', function(f)
		f:ClearAllPoints()
		f:SetPoint('TOPRIGHT', UIParent, 'TOPLEFT', -4000, 0)
		f:SetAlpha(0)
		Bagnon.FrameSettings:Get(FRAME_ID):Show()
		AccountBank:Refresh()
	end)
	AccountBankFrame:HookScript('OnHide', function()
		AccountBank.pending = nil
		Bagnon.FrameSettings:Get(FRAME_ID):Hide(true)
	end)

	-- the tab rename window is anchored to HoT's window
	AccountBankPopupFrame:HookScript('OnShow', function(f)
		if AccountBank.frame:IsShown() then
			f:ClearAllPoints()
			f:SetPoint('TOPLEFT', AccountBank.frame, 'TOPRIGHT', 4, 0)
		end
	end)

	-- HoT redraws its window on every change; redraw this one with it
	hooksecurefunc('AccountBankFrame_Update', function() AccountBank:Refresh() end)
	hooksecurefunc('AccountBankFrame_UpdateSlots', function() AccountBank:RefreshSlots() end)
end

-- HoT: a local, not AccountBank:SendMessage. AceEvent-3.0 owns that name on this module, and a newer AceEvent
-- loaded by a later addon (WeakAuras, Details, ElvUI) re-embeds it over ours, sending these messages to AceEvent
-- instead of Bagnon: the slots then never redraw after the first draw and show empty.
local function SendMessage(msg, ...)
	Bagnon.Callbacks:SendMessage(msg, FRAME_ID, ...)
end

function AccountBank:Refresh()
	if self.frame and self.frame:IsVisible() then
		SendMessage('ACCOUNT_BANK_UPDATE')
	end
end

function AccountBank:RefreshSlots()
	if not AccountBank_HasPending() then
		self.pending = nil
	end
	if self.frame and self.frame:IsVisible() then
		SendMessage('ACCOUNT_BANK_SLOTS_UPDATE')
	end
end


--[[ Tabs and the picked-up item (HoT keeps both; these mirror them) ]]--

function AccountBank:GetInfo()
	local numTabs, maxTabs, numSections, slotsPerSection, sectionItem, sectionOwned, tabItem, tabOwned, tabCost = GetAccountBankInfo()
	return numTabs or 0, maxTabs or 0, numSections or ACCOUNT_BANK_COLUMNS or 7, slotsPerSection or ACCOUNT_BANK_SLOTS_PER_COLUMN or 14,
		sectionItem or 0, sectionOwned or 0, tabItem or 0, tabOwned or 0, tabCost or 0
end

function AccountBank:GetCurrentTab()
	return AccountBank_GetCurrentTab()
end

function AccountBank:IsBuyingTab()
	return self:GetCurrentTab() > (self:GetInfo())
end

-- left click selects a tab (or the buy tab), right click renames an owned one
function AccountBank:ClickTab(tab, button)
	AccountBankTab_OnClick(nil, button or 'LeftButton', tab)
end

-- run one of HoT's item button handlers for a slot of this window, and note which slot got picked up
function AccountBank:RunSlotAction(handler, slot, ...)
	local tab = self:GetCurrentTab()
	local had = AccountBank_HasPending()
	handler(slot, ...)
	if AccountBank_HasPending() then
		if not had then
			self.pending = {tab = tab, slot = slot:GetID()}
		end
	else
		self.pending = nil
	end
	self:RefreshSlots()
end

function AccountBank:IsPending(tab, slot)
	local p = self.pending
	return p and p.tab == tab and p.slot == slot
end


--[[ Currencies ]]--

local function itemName(itemId, default)
	return (itemId > 0 and GetItemInfo(itemId)) or default
end

local function itemIcon(itemId)
	return itemId > 0 and GetItemIcon(itemId) or [[Interface\Icons\INV_Misc_QuestionMark]]
end

-- name, icon, owned
function AccountBank:GetSectionCurrency()
	local _, _, _, _, item, owned = self:GetInfo()
	return itemName(item, ACCOUNT_BANK_SECTION_CURRENCY_DEFAULT or 'Chromatic Sphere'), itemIcon(item), owned
end

function AccountBank:GetTabCurrency()
	local _, _, _, _, _, _, item, owned = self:GetInfo()
	return itemName(item, ACCOUNT_BANK_TAB_CURRENCY_DEFAULT or 'Hourglass Dust'), itemIcon(item), owned
end
