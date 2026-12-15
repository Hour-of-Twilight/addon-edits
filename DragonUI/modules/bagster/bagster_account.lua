-- HoT: Hour of Twilight's account bank in a bagster window, the way bagster_guild.lua shows the guild bank.
--
-- HoT's own window (AccountBankFrame) runs the account bank: depositing with a right-click in the bags and
-- dropping a picked-up item into the bags only work while it is shown. So while bagster is applied it stays
-- shown, but off screen and no longer a UI panel, and this window drives it through HoT's functions
-- (AccountBankTab_OnClick, AccountBankItemButton_OnClick, ...).
local addon = select(2, ...)
local mod = addon.BagsterModule

local format = string.format
local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max

local QUEST_ITEM_SEARCH = format("t:%s|%s", select(12, GetAuctionItemClasses()) or "Quest", "quest")
local COLUMNS, ROWS = 14, 7 -- seven sections of two columns, as in HoT's window

local function Supported()
    return AccountBankFrame and GetAccountBankInfo and AccountBankItemButton_OnClick and AccountBankTab_OnClick
        and AccountBank_GetCurrentTab and AccountBank_HasPending and true
end

local function TakingOver()
    return mod.BagsterModule.applied and mod.DB and Supported()
end

local function GetInfo()
    local numTabs, maxTabs, numSections, slotsPerSection, sectionItem, sectionOwned, tabItem, tabOwned, tabCost = GetAccountBankInfo()
    return numTabs or 0, maxTabs or 0, numSections or ACCOUNT_BANK_COLUMNS or 7, slotsPerSection or ACCOUNT_BANK_SLOTS_PER_COLUMN or 14,
        sectionItem or 0, sectionOwned or 0, tabItem or 0, tabOwned or 0, tabCost or 0
end

local function CurrencyIcon(itemId)
    return itemId > 0 and GetItemIcon(itemId) or [[Interface\Icons\INV_Misc_QuestionMark]]
end

-- the slot HoT has picked up, mirrored: HoT keeps it but only tells whether there is one
local pending

local function RunSlotAction(handler, button, ...)
    local tab = AccountBank_GetCurrentTab()
    local had = AccountBank_HasPending()
    handler(button, ...)
    if AccountBank_HasPending() then
        if not had then
            pending = { tab = tab, slot = button:GetID() }
        end
    else
        pending = nil
    end
    if mod.accountFrame and mod.accountFrame:IsShown() then
        mod.accountFrame.itemFrame:UpdateAll()
    end
end

-- ============================================================================
-- ACCOUNT ITEM SLOT
-- ============================================================================

do
    local AccountItemSlot = mod:NewClass("Button")
    mod.AccountItemSlot = AccountItemSlot

    function AccountItemSlot:New(parent, slot)
        local item = self:Bind(CreateFrame("Button", format("DragonUI_BagsterAccountItem%d", slot), parent, "ItemButtonTemplate"))
        item:SetID(slot)

        -- HoT: click registration, the stack split callback and the tooltip refresh
        AccountBankItemButton_OnLoad(item)
        local splitStack = item.SplitStack
        item.SplitStack = function(button, split)
            RunSlotAction(splitStack, button, split)
        end

        local border = item:CreateTexture(nil, "OVERLAY")
        border:SetSize(67, 67)
        border:SetPoint("CENTER", item, "CENTER", 0, -1)
        border:SetTexture([[Interface\Buttons\UI-ActionButton-Border]])
        border:SetBlendMode("ADD")
        border:SetDrawLayer("OVERLAY", 3)
        border:Hide()
        item.border = border

        item:SetScript("OnClick", self.OnClick)
        item:SetScript("OnDragStart", self.OnDragStart)
        item:SetScript("OnReceiveDrag", self.OnReceiveDrag)
        item:SetScript("OnEnter", self.OnEnter)
        item:SetScript("OnLeave", self.OnLeave)
        item:SetScript("OnHide", self.OnHide)

        mod.BagsterRetailItemSlot(item)
        return item
    end

    function AccountItemSlot:OnClick(button)
        RunSlotAction(AccountBankItemButton_OnClick, self, button)
    end

    function AccountItemSlot:OnDragStart()
        RunSlotAction(AccountBankItemButton_OnDragStart, self)
    end

    function AccountItemSlot:OnReceiveDrag()
        RunSlotAction(AccountBankItemButton_OnClick, self, "LeftButton")
    end

    function AccountItemSlot:OnEnter()
        AccountBankItemButton_OnEnter(self)
    end

    function AccountItemSlot:OnLeave()
        GameTooltip:Hide()
        ResetCursor()
    end

    function AccountItemSlot:OnHide()
        if self.hasStackSplit and self.hasStackSplit == 1 then
            StackSplitFrame:Hide()
        end
    end

    function AccountItemSlot:MatchesSearch()
        local search = self:GetParent().search
        if not search then return true end
        local link = self.hasItem
        return (link and mod.ItemSearch:Find(link, search)) and true or false
    end

    function AccountItemSlot:UpdateBorder()
        local border = self.border
        local link = self.hasItem
        local cfg = mod.GetModuleConfig()

        if link then
            if (not cfg or cfg.glow_quest ~= false) and mod.ItemSearch:Find(link, QUEST_ITEM_SEARCH) then
                border:SetVertexColor(1, 0.82, 0.2, (cfg and cfg.glow_alpha) or 1)
                border:Show()
                return
            end
            local _, _, quality = GetItemInfo(link)
            if (not cfg or cfg.glow_quality ~= false) and quality and quality > 1 then
                local r, g, b = GetItemQualityColor(quality)
                border:SetVertexColor(r, g, b, (cfg and cfg.glow_alpha) or 1)
                border:Show()
                return
            end
        end
        border:Hide()
    end

    function AccountItemSlot:Update()
        local tab, slot = AccountBank_GetCurrentTab(), self:GetID()
        local itemId, count, link = GetAccountBankItemInfo(tab, slot)
        if itemId then
            local _, fullLink = GetItemInfo(link)
            self.hasItem = fullLink or link
            SetItemButtonTexture(self, GetItemIcon(itemId))
        else
            self.hasItem = nil
            SetItemButtonTexture(self, nil)
        end
        SetItemButtonCount(self, count or 0)

        local matches = self:MatchesSearch()
        local picked = pending and pending.tab == tab and pending.slot == slot
        SetItemButtonDesaturated(self, picked or not matches)
        self:SetAlpha(matches and 1 or 0.3)
        self:UpdateBorder()
        if addon.UpdateItemLevelSlot then
            addon.UpdateItemLevelSlot(self, self.hasItem, nil, "guildbank")
        end

        if GameTooltip:IsOwned(self) then
            self:OnEnter()
        end
    end
end

-- ============================================================================
-- ACCOUNT ITEM FRAME (the current tab: sections of two columns, down each column like HoT's window)
-- ============================================================================

do
    local AccountItemFrame = mod:NewClass("Frame")
    mod.AccountItemFrame = AccountItemFrame

    local function LockButton_OnClick(self)
        AccountBankSectionUnlock_OnClick(self:GetParent()) -- HoT: confirms, then unlocks section GetID() of the current tab
    end

    local function CreateLock(parent, section)
        local lock = CreateFrame("Frame", nil, parent)
        lock:SetID(section)
        lock:EnableMouse(true)
        lock:SetFrameLevel(parent:GetFrameLevel() + 5)

        local shade = lock:CreateTexture(nil, "BACKGROUND")
        shade:SetAllPoints(lock)
        shade:SetTexture(0, 0, 0, 0.6)

        local icon = lock:CreateTexture(nil, "ARTWORK")
        icon:SetTexture([[Interface\LFGFrame\UI-LFG-ICON-LOCK]])
        icon:SetSize(22, 27)
        icon:SetPoint("CENTER", 0, 40)

        lock.text = lock:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        lock.text:SetWidth(70)
        lock.text:SetPoint("TOP", icon, "BOTTOM", 0, -6)

        local price = CreateFrame("Button", nil, lock)
        price:SetSize(16, 16)
        price:SetPoint("TOP", lock.text, "BOTTOM", 0, -4)
        price.icon = price:CreateTexture(nil, "ARTWORK")
        price.icon:SetAllPoints(price)
        price:SetScript("OnEnter", function(b) AccountBankCurrency_OnEnter(b, "section") end)
        price:SetScript("OnLeave", GameTooltip_Hide)
        lock.price = price

        local button = CreateFrame("Button", nil, lock, "UIPanelButtonTemplate")
        button:SetSize(70, 21)
        button:SetPoint("TOP", price, "BOTTOM", 0, -6)
        button:SetText(ACCOUNT_BANK_UNLOCK or "Unlock")
        button:SetScript("OnClick", LockButton_OnClick)
        lock.button = button

        return lock
    end

    local function CreateBuyPanel(f)
        local p = CreateFrame("Frame", nil, f)
        p:SetAllPoints(f)
        p:Hide()

        local text = p:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        text:SetPoint("BOTTOM", p, "CENTER", 0, 30)
        text:SetText(ACCOUNT_BANK_PURCHASE_TAB_TEXT or "Do you wish to purchase this tab?")

        p.numTabs = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        p.numTabs:SetPoint("TOP", text, "BOTTOM", 0, -2)

        -- cost, currency, amount and button sit in one row, centred by UpdateBuyPanel
        p.row = CreateFrame("Frame", nil, p)
        p.row:SetHeight(21)
        p.row:SetPoint("TOP", p.numTabs, "BOTTOM", 0, -10)
        p.cost = p.row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        p.cost:SetPoint("LEFT", p.row, "LEFT", 0, 0)
        p.cost:SetText(COSTS_LABEL)

        p.icon = CreateFrame("Button", nil, p.row)
        p.icon:SetSize(14, 14)
        p.icon:SetPoint("LEFT", p.cost, "RIGHT", 6, 0)
        p.icon.texture = p.icon:CreateTexture(nil, "ARTWORK")
        p.icon.texture:SetAllPoints(p.icon)
        p.icon:SetScript("OnEnter", function(b) AccountBankCurrency_OnEnter(b, "tab") end)
        p.icon:SetScript("OnLeave", GameTooltip_Hide)

        p.amount = p.row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        p.amount:SetPoint("LEFT", p.icon, "RIGHT", 4, 0)

        p.button = CreateFrame("Button", nil, p.row, "UIPanelButtonTemplate")
        p.button:SetSize(124, 21)
        p.button:SetPoint("LEFT", p.amount, "RIGHT", 12, 0)
        p.button:SetText(BANKSLOTPURCHASE)
        p.button:SetScript("OnClick", function()
            PlaySound("igMainMenuOption")
            AccountBank_ConfirmBuyTab()
        end)

        p.requirement = p:CreateFontString(nil, "ARTWORK", "GameFontRedSmall")
        p.requirement:SetPoint("TOP", p.numTabs, "BOTTOM", 0, -44)
        p.requirement:SetText(ACCOUNT_BANK_TAB_REQUIREMENT or "Unlock every section of your tabs to buy a new one.")
        return p
    end

    function AccountItemFrame:New(parent)
        local f = self:Bind(CreateFrame("Frame", nil, parent))
        f.items = {}
        f.locks = {}
        f.buyPanel = CreateBuyPanel(f)

        f.updater = CreateFrame("Frame", nil, f)
        f.updater:Hide()
        f.updater:SetScript("OnUpdate", function(u)
            u:Hide()
            f:Layout()
        end)

        f:SetScript("OnShow", function(self)
            self:Refresh()
        end)
        return f
    end

    function AccountItemFrame:RequestLayout()
        self.updater:Show()
    end

    function AccountItemFrame:SetSearch(text)
        text = (text and text ~= '') and text or nil
        if self.search ~= text then
            self.search = text
            self:UpdateAll()
        end
    end

    function AccountItemFrame:UpdateAll()
        for _, item in pairs(self.items) do
            if item:IsShown() then
                item:Update()
            end
        end
    end

    -- sections, locks and the buy panel for the current tab
    function AccountItemFrame:Refresh()
        local numTabs, _, numSections, slotsPerSection, _, sectionOwned = GetInfo()
        local tab = AccountBank_GetCurrentTab()
        local buying = tab > numTabs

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
        local _, _, _, _, sectionItem = GetInfo()

        for section = 1, numSections do
            local unlocked = not buying and IsAccountBankSectionUnlocked(tab, section)
            for i = 1, slotsPerSection do
                local slot = (section - 1) * slotsPerSection + i
                local item = self.items[slot] or mod.AccountItemSlot:New(self, slot)
                self.items[slot] = item
                if unlocked then item:Show() else item:Hide() end
            end

            local lock = self.locks[section] or CreateLock(self, section)
            self.locks[section] = lock
            if buying or unlocked then
                lock:Hide()
            elseif section == nextSection then
                lock.text:SetText(format(ACCOUNT_BANK_SECTION_COST or "Costs %d", sectionCost))
                lock.price.icon:SetTexture(CurrencyIcon(sectionItem))
                lock.price:Show()
                if sectionOwned >= sectionCost then lock.button:Enable() else lock.button:Disable() end
                lock.button:Show()
                lock:Show()
            else
                lock.text:SetText(ACCOUNT_BANK_SECTION_ORDER_TEXT or "Unlock the left sections first")
                lock.price:Hide()
                lock.button:Hide()
                lock:Show()
            end
        end
        for slot = numSections * slotsPerSection + 1, #self.items do
            self.items[slot]:Hide()
        end
        for section = numSections + 1, #self.locks do
            self.locks[section]:Hide()
        end

        if buying then
            self:UpdateBuyPanel()
            self.buyPanel:Show()
        else
            self.buyPanel:Hide()
            self:UpdateAll()
        end
        self:RequestLayout()
    end

    function AccountItemFrame:UpdateBuyPanel()
        local p = self.buyPanel
        local numTabs, maxTabs, numSections, _, _, _, tabItem, tabOwned, tabCost = GetInfo()

        local complete = true
        for tab = 1, numTabs do
            for section = 1, numSections do
                if not IsAccountBankSectionUnlocked(tab, section) then
                    complete = false
                end
            end
        end

        p.numTabs:SetText(format(ACCOUNT_BANK_TABS_PURCHASED or "Number of tabs purchased: %d/%d", numTabs, maxTabs))
        p.icon.texture:SetTexture(CurrencyIcon(tabItem))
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

    function AccountItemFrame:Layout()
        local width, height = self:GetWidth(), self:GetHeight()
        if width <= 0 or height <= 0 then return end

        local cfg = mod.GetModuleConfig()
        local spacing = (cfg and cfg.item_spacing) or 2
        local size = 36 + spacing * 2
        local gap = 4 -- between sections
        local _, _, numSections, slotsPerSection = GetInfo()
        local rows = ceil(slotsPerSection / 2)
        local cols = numSections * 2

        -- Icons grow with the frame (1.5x hard cap, resize is clamped there too)
        local scale = min(width / (cols * size + (numSections - 1) * gap), height / (rows * size), 1.5)

        for slot, item in pairs(self.items) do
            local section = ceil(slot / slotsPerSection)
            local i = slot - (section - 1) * slotsPerSection
            local col = (section - 1) * 2 + floor((i - 1) / rows)
            local row = (i - 1) % rows
            item:ClearAllPoints()
            item:SetScale(scale)
            item:SetPoint("TOPLEFT", self, "TOPLEFT", size * col + gap * (section - 1) / scale + spacing,
                -(size * row + spacing))
        end

        for section, lock in pairs(self.locks) do
            lock:ClearAllPoints()
            lock:SetPoint("TOPLEFT", self, "TOPLEFT", (size * (section - 1) * 2 + spacing) * scale + gap * (section - 1), -spacing * scale)
            lock:SetSize((size * 2 - spacing * 2) * scale, (size * rows - spacing * 2) * scale)
        end
    end
end

-- ============================================================================
-- ACCOUNT FRAME
-- ============================================================================

do
    local AccountFrame = mod:NewClass("Frame")
    mod.AccountFrame = AccountFrame

    local function CreateTabButton(f, i)
        local tab = CreateFrame("CheckButton", f:GetName() .. "SideTab" .. i, f)
        mod.SetupSideTabButton(tab)
        tab:SetID(i)
        if i > 1 then
            tab:SetPoint("TOP", f.tabButtons[i - 1], "BOTTOM", 0, -10)
        else
            tab:SetPoint("TOPLEFT", f, "TOPRIGHT", 1, -60)
        end
        tab:RegisterForClicks("anyUp")
        -- HoT: left click selects (or the buy tab), right click renames an owned tab
        tab:SetScript("OnClick", function(self, button)
            AccountBankTab_OnClick(nil, button, self:GetID())
            f:UpdateTabs()
        end)
        tab:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.tooltip, nil, nil, nil, nil, 1)
            if self.tooltipHint then
                GameTooltip:AddLine(self.tooltipHint, 0.5, 0.5, 0.5, 1)
            end
            GameTooltip:Show()
        end)
        return tab
    end

    local function CreateCurrency(f, kind)
        local b = CreateFrame("Button", nil, f)
        b:SetHeight(16)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(14, 14)
        b.icon:SetPoint("LEFT")
        b.count = b:CreateFontString(nil, "ARTWORK", "NumberFontNormalRight")
        b.count:SetPoint("LEFT", b.icon, "RIGHT", 3, 0)
        b:SetScript("OnEnter", function(self) AccountBankCurrency_OnEnter(self, kind) end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        return b
    end

    function AccountFrame:New()
        local name = "DragonUI_BagsterFrame4"
        local f = self:Bind(CreateFrame("Frame", name, UIParent))
        -- set before any child exists: children then all sit above the bank window's (same strata), so one
        -- window covers the other instead of their slots and buttons interleaving
        f:SetFrameLevel(40)
        f.sets = mod.DB.account
        f:SetSize(f.sets.w or 640, f.sets.h or 420)
        f:SetResizable(true)
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:SetFrameStrata("HIGH")
        f:SetMinResize(430, 290)
        f:SetHitRectInsets(0, 35, 0, 10)
        f:Hide()

        local portraitTex = f:CreateTexture(name .. "Icon", "BACKGROUND")
        portraitTex:SetSize(62, 62)

        CreateFrame("Button", name .. "CloseButton", f, "UIPanelCloseButton"):SetPoint("TOPRIGHT", f, "TOPRIGHT", -20, -20)

        local iconBtn = CreateFrame("Button", name .. "IconButton", f)
        mod.SetupIconButton(iconBtn, f)

        local titleBtn = CreateFrame("Button", name .. "Title", f)
        mod.SetupDragFrame(titleBtn, f)
        f.title = titleBtn

        local searchEb = CreateFrame("EditBox", name .. "Search", f, "InputBoxTemplate")
        mod.SetupSearchBox(searchEb, f)
        searchEb:SetPoint("TOPLEFT", f, "TOPLEFT", 60, -31)
        searchEb:SetWidth(200)

        local resetBtn = CreateFrame("Button", name .. "Reset", f)
        mod.SetupResetButton(resetBtn)
        resetBtn:SetPoint("RIGHT", searchEb, "RIGHT", -5, 0)
        resetBtn:SetFrameLevel(searchEb:GetFrameLevel() + 2)
        resetBtn:SetScript("OnClick", function()
            searchEb:ClearFocus()
            searchEb:SetText(SEARCH)
            f:SetSearch(nil)
        end)

        local resizeBtn = CreateFrame("Button", name .. "Resize", f)
        resizeBtn:SetSize(16, 16)
        resizeBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
        resizeBtn:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        resizeBtn:GetNormalTexture():SetAllPoints(resizeBtn)
        resizeBtn:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
        resizeBtn:GetPushedTexture():SetAllPoints(resizeBtn)
        resizeBtn:SetFrameLevel(resizeBtn:GetFrameLevel() + 4)
        resizeBtn:GetNormalTexture():SetVertexColor(1, 0.82, 0)
        resizeBtn:SetScript("OnMouseDown", function(self) self:GetParent():StartSizing() end)
        resizeBtn:SetScript("OnMouseUp", function(self) self:GetParent():StopMovingOrSizing() end)

        f.itemFrame = mod.AccountItemFrame:New(f)
        f.itemFrame:SetPoint("TOPLEFT", 14, -62)

        f.tabButtons = {}

        -- bottom band: the two account bank currencies, like the inventory's tokens
        f.tabCurrency = CreateCurrency(f, "tab")
        f.tabCurrency:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -24, 10)
        f.sectionCurrency = CreateCurrency(f, "section")
        f.sectionCurrency:SetPoint("RIGHT", f.tabCurrency, "LEFT", -12, 0)

        f:SetScript("OnShow", self.OnShow)
        f:SetScript("OnHide", self.OnHide)
        f:SetScript("OnSizeChanged", self.OnSizeChanged)

        tinsert(UISpecialFrames, name)
        mod.BagsterSkinFrame(f)
        -- the skin pins its background to frame level 0, under the bank window's slots; keep it under this one only
        if f._BagSkin_NineSlice and f._BagSkin_NineSlice.Bg then
            f._BagSkin_NineSlice.Bg:SetFrameLevel(f:GetFrameLevel() - 1)
        end
        f.title:SetText(ACCOUNT_BANK_TITLE or "Account Bank")

        local skinnedIcon = _G[name .. "IconButton"]
        if skinnedIcon and skinnedIcon.icon then
            skinnedIcon:SetScript("OnShow", nil)
            skinnedIcon:SetScript("OnEvent", nil)
            SetPortraitToTexture(skinnedIcon.icon, ACCOUNT_BANK_DEFAULT_ICON or [[Interface\Icons\INV_Misc_Bag_10_Blue]])
        end

        f:LoadPosition()
        f:UpdateItemFrameSize()
        return f
    end

    function AccountFrame:SetSearch(text)
        self.itemFrame:SetSearch(text)
    end

    function AccountFrame:OnTitleEnter(title)
        GameTooltip:SetOwner(title, "ANCHOR_LEFT")
        GameTooltip:SetText(ACCOUNT_BANK_TITLE or "Account Bank", 1, 1, 1)
        GameTooltip:AddLine(mod.L.MoveTip)
        GameTooltip:AddLine(mod.L.ResetPositionTip)
        GameTooltip:Show()
    end

    function AccountFrame:SavePosition(point, parent, relPoint, x, y)
        if point then
            self.sets.position = { point, nil, relPoint, x, y }
        else
            self.sets.position = nil
        end
        self:LoadPosition()
    end

    function AccountFrame:LoadPosition()
        self:ClearAllPoints()
        if self.sets.position then
            local point, _, relPoint, x, y = unpack(self.sets.position)
            self:SetPoint(point, UIParent, relPoint, x, y)
        else
            self:SetPoint("LEFT", UIParent, "LEFT", 24, 0)
        end
    end

    function AccountFrame:OnSizeChanged()
        self.sets.w = self:GetWidth()
        self.sets.h = self:GetHeight()
        self:UpdateItemFrameSize()
    end

    function AccountFrame:UpdateItemFrameSize()
        -- Clamp resizing to where the grid hits its 1.5x icon cap
        local cfg = mod.GetModuleConfig()
        local spacing = (cfg and cfg.item_spacing) or 2
        local size = (36 + spacing * 2) * 1.5
        self:SetMaxResize(COLUMNS * size + 6 * 4 + 34, ROWS * size + 104)

        self.itemFrame:SetWidth(self:GetWidth() - 30)
        self.itemFrame:SetHeight(self:GetHeight() - 100)
        self.itemFrame:RequestLayout()
    end

    function AccountFrame:UpdateTabs()
        local numTabs, maxTabs = GetInfo()
        local current = AccountBank_GetCurrentTab()
        local shown = min(maxTabs, ACCOUNT_BANK_TAB_BUTTONS or 6)

        for i = 1, shown do
            local tab = self.tabButtons[i]
            if not tab then
                tab = CreateTabButton(self, i)
                self.tabButtons[i] = tab
            end
            local icon
            if i <= numTabs then
                local name, tabIcon = GetAccountBankTabInfo(i)
                if not name or name == "" then
                    name = format(ACCOUNT_BANK_TAB_NUMBER or "Tab %d", i)
                end
                icon = tabIcon or ACCOUNT_BANK_DEFAULT_ICON
                tab.tooltip = name
                tab.tooltipHint = ACCOUNT_BANK_HINT
            elseif i == numTabs + 1 then
                icon = ACCOUNT_BANK_NEW_TAB_ICON or [[Interface\GuildBankFrame\UI-GuildBankFrame-NewTab]]
                tab.tooltip = ACCOUNT_BANK_BUY_TAB or "Purchase New Tab"
                tab.tooltipHint = nil
            end
            if icon then
                tab:SetNormalTexture(icon)
                local nt = tab:GetNormalTexture()
                nt:SetTexCoord(0.06, 0.94, 0.06, 0.94)
                nt:ClearAllPoints()
                nt:SetAllPoints(tab)
                tab:SetChecked(i == current)
                tab:Show()
            else
                tab:Hide()
            end
        end
        for i = shown + 1, #self.tabButtons do
            self.tabButtons[i]:Hide()
        end
    end

    function AccountFrame:UpdateCurrencies()
        local _, _, _, _, sectionItem, sectionOwned, tabItem, tabOwned = GetInfo()
        local function set(b, itemId, owned)
            b.icon:SetTexture(CurrencyIcon(itemId))
            b.count:SetText(owned)
            b:SetWidth(17 + b.count:GetStringWidth())
        end
        set(self.sectionCurrency, sectionItem, sectionOwned)
        set(self.tabCurrency, tabItem, tabOwned)
    end

    function AccountFrame:Refresh()
        self:UpdateTabs()
        self:UpdateCurrencies()
        self.itemFrame:Refresh()
    end

    function AccountFrame:OnShow() -- HoT's window plays the open and close sounds
        self:Refresh()
        self:UpdateItemFrameSize()
    end

    function AccountFrame:OnHide()
        -- HoT's window closes the account bank, and the banker unless its bank window is up
        if AccountBankFrame:IsShown() then
            AccountBankFrame:Hide()
        end
    end
end

-- ============================================================================
-- LIFECYCLE
-- ============================================================================

local stockPanel -- HoT's UIPanelWindows entry, while bagster has it

-- bagster_system calls this on apply (true) and restore (false)
function mod.SetAccountBankTakeover(enable)
    if not Supported() then return end
    if enable then
        if UIPanelWindows["AccountBankFrame"] then
            stockPanel = UIPanelWindows["AccountBankFrame"]
            UIPanelWindows["AccountBankFrame"] = nil -- a panel would take the left of the screen
        end
    else
        if mod.accountFrame then
            mod.accountFrame:Hide()
        end
        if stockPanel then
            UIPanelWindows["AccountBankFrame"] = stockPanel
            stockPanel = nil
        end
        AccountBankFrame:SetAlpha(1)
    end
end

if Supported() then
    AccountBankFrame:SetClampedToScreen(false)
    AccountBankFrame:HookScript("OnShow", function(self)
        if not TakingOver() then return end
        self:ClearAllPoints()
        self:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -4000, 0)
        self:SetAlpha(0)
        if not mod.accountFrame then
            mod.accountFrame = mod.AccountFrame:New()
        end
        mod.accountFrame:Show()
    end)
    AccountBankFrame:HookScript("OnHide", function()
        pending = nil
        if mod.accountFrame then
            mod.accountFrame:Hide()
        end
    end)

    -- the tab rename window is anchored to HoT's window
    AccountBankPopupFrame:HookScript("OnShow", function(self)
        if mod.accountFrame and mod.accountFrame:IsShown() then
            self:ClearAllPoints()
            self:SetPoint("TOPLEFT", mod.accountFrame, "TOPRIGHT", 42, 0)
        end
    end)

    -- HoT redraws its window on every change; redraw this one with it
    hooksecurefunc("AccountBankFrame_Update", function()
        if mod.accountFrame and mod.accountFrame:IsShown() then
            mod.accountFrame:Refresh()
        end
    end)
    hooksecurefunc("AccountBankFrame_UpdateSlots", function()
        if not AccountBank_HasPending() then
            pending = nil
        end
        if mod.accountFrame and mod.accountFrame:IsShown() then
            mod.accountFrame.itemFrame:UpdateAll()
        end
    end)
end
