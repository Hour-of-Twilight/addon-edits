--[[
	itemFrame.lua
		The slots of the selected account bank tab. A tab is split into sections of two columns, as in HoT's
		window; locked sections show their unlock cost. On the buy tab, the tab purchase panel shows instead.
--]]

local Bagnon = LibStub('AceAddon-3.0'):GetAddon('Bagnon')
local AccountBank = Bagnon.AccountBank
local ItemFrame = Bagnon.Classy:New('Frame')
ItemFrame:Hide()
Bagnon.AccountItemFrame = ItemFrame

ItemFrame.ITEM_SIZE = 37
ItemFrame.SECTION_GAP = 6


--[[ Constructor ]]--

function ItemFrame:New(frameID, parent)
	local f = self:Bind(CreateFrame('Frame', nil, parent))
	f:Hide() -- OnShow draws it when Bagnon places it
	f.frameID = frameID
	f.slots = {}
	f.locks = {}
	f:CreateBuyPanel()

	f:SetScript('OnShow', f.OnShow)
	f:SetScript('OnHide', f.OnHide)
	f:SetScript('OnSizeChanged', f.OnSizeChanged)

	return f
end


--[[ Messages ]]--

function ItemFrame:UpdateEvents()
	self:UnregisterAllMessages()
	if self:IsVisible() then
		self:RegisterMessage('ACCOUNT_BANK_UPDATE', 'Update')
		self:RegisterMessage('ACCOUNT_BANK_SLOTS_UPDATE', 'UpdateSlots')
		self:RegisterMessage('TEXT_SEARCH_UPDATE', 'UpdateSlots')
		self:RegisterMessage('ITEM_HIGHLIGHT_QUEST_UPDATE', 'UpdateSlots')
		self:RegisterMessage('ITEM_HIGHLIGHT_QUALITY_UPDATE', 'UpdateSlots')
		self:RegisterMessage('ITEM_HIGHLIGHT_OPACITY_UPDATE', 'UpdateSlots')
		self:RegisterMessage('SHOW_EMPTY_ITEM_SLOT_TEXTURE_UPDATE', 'UpdateSlots')
		self:RegisterMessage('ITEM_FRAME_SPACING_UPDATE', 'Update')
	end
end

function ItemFrame:OnShow()
	self:UpdateEvents()
	self:Update()
end

function ItemFrame:OnHide()
	self:UpdateEvents()
end

function ItemFrame:OnSizeChanged()
	self:SendMessage('ITEM_FRAME_SIZE_CHANGE', self.frameID)
end


--[[ Layout ]]--

function ItemFrame:GetSpacing()
	return Bagnon.FrameSettings:Get(self.frameID):GetItemFrameSpacing()
end

-- slot ids run down each section's left column, then its right column (as in HoT's window)
function ItemFrame:Update()
	if not self:IsVisible() then return end

	local numTabs, _, numSections, slotsPerSection, _, sectionOwned = AccountBank:GetInfo()
	local tab = AccountBank:GetCurrentTab()
	local buying = tab > numTabs
	local rows = math.ceil(slotsPerSection / 2)
	local size = self.ITEM_SIZE + self:GetSpacing()
	local sectionWidth = size * 2 - self:GetSpacing()

	local nextSection, sectionCost
	if not buying then
		for section = 1, numSections do
			if not IsAccountBankSectionUnlocked(tab, section) then
				nextSection = section
				break
			end
		end
		sectionCost = select(4, GetAccountBankTabInfo(tab)) or 0
	end
	local _, currencyIcon = AccountBank:GetSectionCurrency()

	for section = 1, numSections do
		local left = (section - 1) * (sectionWidth + self.SECTION_GAP)
		local unlocked = not buying and IsAccountBankSectionUnlocked(tab, section)

		for i = 1, slotsPerSection do
			local slot = (section - 1) * slotsPerSection + i
			local item = self.slots[slot] or Bagnon.AccountItemSlot:New(slot, self.frameID, self)
			self.slots[slot] = item
			local col, row = math.floor((i - 1) / rows), (i - 1) % rows
			item:ClearAllPoints()
			item:SetPoint('TOPLEFT', self, 'TOPLEFT', left + col * size, -row * size)
			if unlocked then item:Show() else item:Hide() end
		end

		local lock = self:GetLock(section)
		lock:ClearAllPoints()
		lock:SetPoint('TOPLEFT', self, 'TOPLEFT', left, 0)
		lock:SetWidth(sectionWidth)
		lock:SetHeight(size * rows - self:GetSpacing())
		if buying or unlocked then
			lock:Hide()
		else
			lock:Update(section == nextSection, sectionCost, sectionOwned, currencyIcon)
			lock:Show()
		end
	end

	-- hide slots of sections the server no longer reports
	for slot = numSections * slotsPerSection + 1, #self.slots do
		self.slots[slot]:Hide()
	end
	for section = numSections + 1, #self.locks do
		self.locks[section]:Hide()
	end

	self:SetWidth(numSections * (sectionWidth + self.SECTION_GAP) - self.SECTION_GAP)
	self:SetHeight(size * rows - self:GetSpacing())

	if buying then
		self:UpdateBuyPanel()
		self.buyPanel:Show()
	else
		self.buyPanel:Hide()
		self:UpdateSlots()
	end
end

function ItemFrame:UpdateSlots()
	if not self:IsVisible() then return end
	for _, item in pairs(self.slots) do
		if item:IsShown() then
			item:Update()
		end
	end
end


--[[ Section locks ]]--

local function LockButton_OnClick(self)
	AccountBankSectionUnlock_OnClick(self:GetParent()) -- HoT: confirms, then unlocks section GetID() of the current tab
end

local function LockPrice_OnEnter(self)
	AccountBankCurrency_OnEnter(self, 'section')
end

function ItemFrame:GetLock(section)
	local lock = self.locks[section]
	if lock then return lock end

	lock = CreateFrame('Frame', nil, self)
	lock:SetID(section)
	lock:EnableMouse(true)
	lock:SetFrameLevel(self:GetFrameLevel() + 3)

	local shade = lock:CreateTexture(nil, 'BACKGROUND')
	shade:SetAllPoints(lock)
	shade:SetTexture(0, 0, 0, 0.6)

	local icon = lock:CreateTexture(nil, 'ARTWORK')
	icon:SetTexture([[Interface\LFGFrame\UI-LFG-ICON-LOCK]])
	icon:SetWidth(22)
	icon:SetHeight(27)
	icon:SetPoint('CENTER', 0, 40)

	local text = lock:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
	text:SetWidth(70)
	text:SetPoint('TOP', icon, 'BOTTOM', 0, -6)
	lock.text = text

	local price = CreateFrame('Button', nil, lock)
	price:SetWidth(16)
	price:SetHeight(16)
	price:SetPoint('TOP', text, 'BOTTOM', 0, -4)
	price.icon = price:CreateTexture(nil, 'ARTWORK')
	price.icon:SetAllPoints(price)
	price:SetScript('OnEnter', LockPrice_OnEnter)
	price:SetScript('OnLeave', GameTooltip_Hide)
	lock.price = price

	local button = CreateFrame('Button', nil, lock, 'UIPanelButtonTemplate')
	button:SetWidth(70)
	button:SetHeight(21)
	button:SetPoint('TOP', price, 'BOTTOM', 0, -6)
	button:SetText(ACCOUNT_BANK_UNLOCK or 'Unlock')
	button:SetScript('OnClick', LockButton_OnClick)
	lock.button = button

	function lock:Update(isNext, cost, owned, currencyIcon)
		if isNext then
			self.text:SetText(format(ACCOUNT_BANK_SECTION_COST or 'Costs %d', cost))
			self.price.icon:SetTexture(currencyIcon)
			self.price:Show()
			if owned >= cost then self.button:Enable() else self.button:Disable() end
			self.button:Show()
		else
			self.text:SetText(ACCOUNT_BANK_SECTION_ORDER_TEXT or 'Unlock the left sections first')
			self.price:Hide()
			self.button:Hide()
		end
	end

	self.locks[section] = lock
	return lock
end


--[[ Tab purchase ]]--

function ItemFrame:CreateBuyPanel()
	local p = CreateFrame('Frame', nil, self)
	p:SetAllPoints(self)
	p:Hide()

	local text = p:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
	text:SetPoint('BOTTOM', p, 'CENTER', 0, 30)
	text:SetText(ACCOUNT_BANK_PURCHASE_TAB_TEXT or 'Do you wish to purchase this tab?')

	p.numTabs = p:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
	p.numTabs:SetPoint('TOP', text, 'BOTTOM', 0, -2)

	-- cost, currency, amount and button sit in one row, centred by UpdateBuyPanel
	p.row = CreateFrame('Frame', nil, p)
	p.row:SetHeight(21)
	p.row:SetPoint('TOP', p.numTabs, 'BOTTOM', 0, -10)
	p.cost = p.row:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
	p.cost:SetPoint('LEFT', p.row, 'LEFT', 0, 0)
	p.cost:SetText(COSTS_LABEL)

	p.icon = CreateFrame('Button', nil, p.row)
	p.icon:SetWidth(14)
	p.icon:SetHeight(14)
	p.icon:SetPoint('LEFT', p.cost, 'RIGHT', 6, 0)
	p.icon.texture = p.icon:CreateTexture(nil, 'ARTWORK')
	p.icon.texture:SetAllPoints(p.icon)
	p.icon:SetScript('OnEnter', function(b) AccountBankCurrency_OnEnter(b, 'tab') end)
	p.icon:SetScript('OnLeave', GameTooltip_Hide)

	p.amount = p.row:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
	p.amount:SetPoint('LEFT', p.icon, 'RIGHT', 4, 0)

	p.button = CreateFrame('Button', nil, p.row, 'UIPanelButtonTemplate')
	p.button:SetWidth(124)
	p.button:SetHeight(21)
	p.button:SetPoint('LEFT', p.amount, 'RIGHT', 12, 0)
	p.button:SetText(BANKSLOTPURCHASE)
	p.button:SetScript('OnClick', function()
		PlaySound('igMainMenuOption')
		AccountBank_ConfirmBuyTab()
	end)

	p.requirement = p:CreateFontString(nil, 'ARTWORK', 'GameFontRedSmall')
	p.requirement:SetPoint('TOP', p.numTabs, 'BOTTOM', 0, -44)
	p.requirement:SetText(ACCOUNT_BANK_TAB_REQUIREMENT or 'Unlock every section of your tabs to buy a new one.')

	self.buyPanel = p
end

function ItemFrame:UpdateBuyPanel()
	local p = self.buyPanel
	local numTabs, maxTabs, numSections, _, _, _, _, tabOwned, tabCost = AccountBank:GetInfo()
	local _, tabIcon = AccountBank:GetTabCurrency()

	local complete = true
	for tab = 1, numTabs do
		for section = 1, numSections do
			if not IsAccountBankSectionUnlocked(tab, section) then
				complete = false
			end
		end
	end

	p.numTabs:SetText(format(ACCOUNT_BANK_TABS_PURCHASED or 'Number of tabs purchased: %d/%d', numTabs, maxTabs))
	p.icon.texture:SetTexture(tabIcon)
	p.amount:SetText(tabCost)
	p.row:SetWidth(p.cost:GetStringWidth() + 6 + 14 + 4 + p.amount:GetStringWidth() + 12 + p.button:GetWidth())
	if complete then p.requirement:Hide() else p.requirement:Show() end
	if complete and tabOwned >= tabCost then
		p.amount:SetTextColor(HIGHLIGHT_FONT_COLOR.r, HIGHLIGHT_FONT_COLOR.g, HIGHLIGHT_FONT_COLOR.b)
		p.button:Enable()
	else
		p.amount:SetTextColor(RED_FONT_COLOR.r, RED_FONT_COLOR.g, RED_FONT_COLOR.b)
		p.button:Disable()
	end
end
