--[[
	item.lua
		An account bank item slot. Clicks, drags and stack splits go through HoT's own handlers
		(AccountBankItemButton_*), which work on the tab HoT's window has selected.
--]]

local Bagnon = LibStub('AceAddon-3.0'):GetAddon('Bagnon')
local AccountBank = Bagnon.AccountBank
local ItemSlot = Bagnon.Classy:New('Button')
ItemSlot:Hide()
Bagnon.AccountItemSlot = ItemSlot

local ItemSearch = LibStub('LibItemSearch-1.0')
local EMPTY_SLOT_TEXTURE = [[Interface\PaperDoll\UI-Backpack-EmptySlot]]
local QUEST_ITEM_SEARCH = string.format('t:%s|%s', select(12, GetAuctionItemClasses()), 'quest')


--[[ Constructor ]]--

function ItemSlot:New(slot, frameID, parent)
	local item = self:Bind(CreateFrame('Button', 'BagnonAccountItemSlot' .. slot, parent, 'ItemButtonTemplate'))
	item:SetID(slot)
	item.frameID = frameID

	-- HoT: click registration, the stack split callback and the tooltip refresh
	AccountBankItemButton_OnLoad(item)
	local splitStack = item.SplitStack
	item.SplitStack = function(button, split)
		AccountBank:RunSlotAction(splitStack, button, split)
	end

	local border = item:CreateTexture(nil, 'OVERLAY')
	border:SetWidth(67)
	border:SetHeight(67)
	border:SetPoint('CENTER', item)
	border:SetTexture([[Interface\Buttons\UI-ActionButton-Border]])
	border:SetBlendMode('ADD')
	border:Hide()
	item.border = border

	item:SetScript('OnClick', item.OnClick)
	item:SetScript('OnDragStart', item.OnDragStart)
	item:SetScript('OnReceiveDrag', item.OnReceiveDrag)
	item:SetScript('OnEnter', item.OnEnter)
	item:SetScript('OnLeave', item.OnLeave)
	item:SetScript('OnHide', item.OnHide)

	return item
end


--[[ Frame Events ]]--

function ItemSlot:OnClick(button)
	AccountBank:RunSlotAction(AccountBankItemButton_OnClick, self, button)
end

function ItemSlot:OnDragStart()
	AccountBank:RunSlotAction(AccountBankItemButton_OnDragStart, self)
end

function ItemSlot:OnReceiveDrag()
	AccountBank:RunSlotAction(AccountBankItemButton_OnClick, self, 'LeftButton')
end

function ItemSlot:OnEnter()
	AccountBankItemButton_OnEnter(self)
end

function ItemSlot:OnLeave()
	GameTooltip:Hide()
	ResetCursor()
end

function ItemSlot:OnHide()
	if self.hasStackSplit and self.hasStackSplit == 1 then
		StackSplitFrame:Hide()
	end
end


--[[ Update ]]--

function ItemSlot:Update()
	local tab = AccountBank:GetCurrentTab()
	local itemId, count, link = GetAccountBankItemInfo(tab, self:GetID())

	if itemId then
		local _, fullLink = GetItemInfo(link)
		self.hasItem = fullLink or link
		SetItemButtonTexture(self, GetItemIcon(itemId))
		SetItemButtonCount(self, count)
	else
		self.hasItem = nil
		SetItemButtonTexture(self, Bagnon.Settings:ShowingEmptyItemSlotTextures() and EMPTY_SLOT_TEXTURE or nil)
		SetItemButtonCount(self, 0)
	end
	self.picked = AccountBank:IsPending(tab, self:GetID())

	self:UpdateSearch()

	if GameTooltip:IsOwned(self) then
		self:OnEnter()
	end
end

function ItemSlot:GetItem()
	return self.hasItem
end

-- picked up (waiting to be dropped somewhere) or faded out by the search
function ItemSlot:UpdateSearch()
	local search = Bagnon.Settings:GetTextSearch()
	local fade = false
	if search and search ~= '' then
		local link = self:GetItem()
		fade = not (link and ItemSearch:Find(link, search))
	end

	self:SetAlpha(fade and 0.4 or 1)
	SetItemButtonDesaturated(self, (fade or self.picked) and 1 or nil, 0.5, 0.5, 0.5)
	if fade then
		self.border:Hide()
	else
		self:UpdateBorder()
	end
end

function ItemSlot:UpdateBorder()
	local border = self.border
	local link = self:GetItem()
	local alpha = Bagnon.Settings:GetHighlightOpacity()

	if link and Bagnon.Settings:HighlightingItemsByQuality() then
		local _, _, quality = GetItemInfo(link)
		if quality and quality > 1 then
			local r, g, b = GetItemQualityColor(quality)
			border:SetVertexColor(r, g, b, alpha)
			border:Show()
			return
		end
	end

	if link and Bagnon.Settings:HighlightingQuestItems() and ItemSearch:Find(link, QUEST_ITEM_SEARCH) then
		border:SetVertexColor(1, 1, 0, alpha)
		border:Show()
		return
	end

	border:Hide()
end
