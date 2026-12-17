-- Gear Forge Extended: Hour of Twilight's Gear Forge window (CraftingUI, the game's own code), with changes on top
-- (the player, 5 Dec 2026):
--   * the glow marks the slot you have selected (the one whose list shows below), not every empty required slot
--     as the game draws it ("the other way doesn't make sense"); a filled slot stays unlit, as the game has it
--   * the two catalyst slots can be clicked like Pattern and Material: the list below then shows the catalysts in
--     your bags (anything the forge takes as one, CraftingGetCatalystInfo), and clicking one puts it in that slot
--   * the window grows taller on the Scrapping tab, for the scrapper's 6x6 grid (Scrapper.lua), its art drawn
--     in three bands so only the plain middle stretches

local _, GFE = ...

local _G = _G
local hooksecurefunc = hooksecurefunc
local ipairs, tonumber, sort, floor, ceil, max, min = ipairs, tonumber, table.sort, math.floor, math.ceil, math.max, math.min
local find, lower, match, format = string.find, string.lower, string.match, string.format
local CreateFrame = CreateFrame
local GetContainerItemInfo = GetContainerItemInfo
local GetContainerItemLink = GetContainerItemLink
local GetContainerNumSlots = GetContainerNumSlots
local GetItemCount = GetItemCount
local GetItemInfo = GetItemInfo

local SLOT_TYPES = {"pattern", "material", "catalyst1", "catalyst2"}
local SLOT_NAMES = {catalyst1 = "Primary Catalyst", catalyst2 = "Secondary Catalyst"}

-- the forge's catalyst kinds (CraftingUI.lua's CATALYST_* numbers), in the order the list shows them
local KIND_ORDER = {"all", 2, 1, 3, 4}
local KIND_TEXT = {
	all = "All Catalysts",
	[1] = "Quality Catalysts",
	[2] = "Stat Group Catalysts",
	[3] = "Item Level Catalysts",
	[4] = "Talent Catalysts",
}
local KIND_RANK = {[2] = 1, [1] = 2, [3] = 3, [4] = 4}

local PER_ROW, CELL = 6, 70 -- as the game lays out its pattern and material lists

local function CatalystIndex(browseType)
	return (browseType == "catalyst1" and 1) or (browseType == "catalyst2" and 2) or nil
end

-------------------------------------------------------------------------------
-- The selected slot's glow
-------------------------------------------------------------------------------

local function UpdateSlotGlows()
	local ui = _G.CraftingUI
	if not ui or not ui.buttons then return end
	for index, browseType in ipairs(SLOT_TYPES) do
		local slot = ui.buttons[index]
		if slot and slot.glowTexture then
			if ui.browseType == browseType and not slot.entry then
				slot.glowTexture:Show()
			else
				slot.glowTexture:Hide()
			end
		end
	end
end

-------------------------------------------------------------------------------
-- The catalyst list
-------------------------------------------------------------------------------

local pool = {}
local emptyText

-- every catalyst in the bags, once per item, with where one of them lies
local function BagCatalysts()
	local list, seen = {}, {}
	if not _G.CraftingGetCatalystInfo then return list end
	for bag = 0, 4 do
		for bagSlot = 1, GetContainerNumSlots(bag) or 0 do
			local link = GetContainerItemLink(bag, bagSlot)
			local entry = link and tonumber(match(link, "item:(%d+)"))
			if entry then
				local info = seen[entry]
				if not info then
					local kind = CraftingGetCatalystInfo(entry)
					if kind then
						info = {entry = entry, kind = kind, name = GetItemInfo(link) or "", places = {}}
						seen[entry] = info
						list[#list + 1] = info
					else
						seen[entry] = false
					end
				end
				if info then info.places[#info.places + 1] = {bag, bagSlot} end
			end
		end
	end
	sort(list, function(a, b)
		local ra, rb = KIND_RANK[a.kind] or 9, KIND_RANK[b.kind] or 9
		if ra ~= rb then return ra < rb end
		return a.name < b.name
	end)
	return list
end

local function InSlot(index)
	if not _G.CraftingGetCatalyst then return nil end
	local entry, _, bag, bagSlot = CraftingGetCatalyst(index)
	return entry, bag, bagSlot
end

-- Puts one of these bag slots' catalyst into catalyst slot index (taking out what is there), as dragging one
-- there does; skips a locked slot and the one already in the other catalyst slot. True if one went in.
local function PlaceCatalyst(index, places)
	local _, otherBag, otherSlot = InSlot(3 - index)
	for _, place in ipairs(places) do
		local bag, bagSlot = place[1], place[2]
		local _, _, locked = GetContainerItemInfo(bag, bagSlot)
		if not locked and not (bag == otherBag and bagSlot == otherSlot) then
			if InSlot(index) then CraftingRemoveCatalyst(index) end
			ClearCursor()
			PickupContainerItem(bag, bagSlot)
			if CursorHasItem() then CraftingAddCursorCatalyst(index) end
			if CursorHasItem() then ClearCursor() end
			return true
		end
	end
	return false
end

local function PutInSlot(info)
	local ui = _G.CraftingUI
	local index = CatalystIndex(ui.browseType)
	if not index or _G.CraftingIsBusy and CraftingIsBusy() then return end
	if InSlot(index) == info.entry then return end
	if PlaceCatalyst(index, info.places) then
		PlaySound("INTERFACESOUND_GAMEGENERICBUTTONPRESS")
	end
end

-------------------------------------------------------------------------------
-- The catalysts last used come back by themselves (the player, 5 Dec 2026): when a craft succeeds, what was in the
-- two catalyst slots is remembered (this character's saved file); when the forge opens, on the Crafting tab, and
-- right after each craft, an empty catalyst slot gets that catalyst back if one is in the bags. A slot left empty
-- in that craft stays empty; one you fill or empty by hand is left as you set it until the next craft or opening.
-- It goes in the moment it can ("it should check for when it can add it back and then do it instantly"): tried
-- at once, then again on every frame and every bag, lock or slot change until it is in, for up to 5 seconds.
-------------------------------------------------------------------------------

local MODE_CRAFT = 0
local REFILL_SECONDS = 5

local function LastUsed()
	local saved = GFE:Saved()
	saved.lastCatalysts = saved.lastCatalysts or {}
	return saved.lastCatalysts
end

-- the bag slots holding this catalyst
local function PlacesOf(entry)
	for _, info in ipairs(BagCatalysts()) do
		if info.entry == entry then return info.places end
	end
	return {}
end

local function ForgeOpenOnCrafting()
	return _G.CraftingIsOpen and CraftingIsOpen() and _G.CraftingGetMode and CraftingGetMode() == MODE_CRAFT
end

local refill = CreateFrame("Frame")
refill:Hide()
local refillLeft, tried, afterCraft = 0, {}, false
local beingUsed = {} -- the bag slots whose catalysts the last craft used: {bag, slot, link, count}

-- Right after a craft the used catalyst may still sit in its bag slot for a moment; that slot is skipped until the
-- game shows it used (the item gone or its stack smaller), so the one being used up is never put back.
local function FreePlaces(places)
	local free = {}
	for _, place in ipairs(places) do
		local skip = false
		for _, used in ipairs(beingUsed) do
			if used.bag == place[1] and used.slot == place[2] then
				local _, count = GetContainerItemInfo(used.bag, used.slot)
				skip = GetContainerItemLink(used.bag, used.slot) == used.link and count == used.count
			end
		end
		if not skip then free[#free + 1] = place end
	end
	return free
end

-- Puts back what it can now; true while something is still to come (the forge busy, the cursor or the catalyst
-- not free yet, or the other slot's catalyst waiting for this one to be taken). One catalyst at a time: the server
-- takes each before the next can go in.
local function TryRefill()
	if not ForgeOpenOnCrafting() then return false end
	if (_G.CraftingIsBusy and CraftingIsBusy()) or CursorHasItem() then return true end
	local wanted = LastUsed()
	for index = 1, 2 do
		local entry = wanted[index]
		if entry and not tried[index] then
			if not InSlot(index) then
				local places = PlacesOf(entry)
				local free = FreePlaces(places)
				if #places == 0 then
					tried[index] = true -- none left in the bags
				elseif #free == 0 then
					return true -- only the one being used up: wait until it is gone
				elseif PlaceCatalyst(index, free) then
					tried[index] = true
					if _G.CraftingUI and CraftingUI.RefreshCraftSlots then CraftingUI.RefreshCraftSlots() end
					return true
				else
					return true -- the catalyst is locked a moment longer
				end
			elseif afterCraft then
				return true -- the used one has not left the slot yet
			end
		end
	end
	return false
end

local function StartRefill(isAfterCraft)
	refillLeft, tried, afterCraft = REFILL_SECONDS, {}, isAfterCraft and true or false
	if not afterCraft then beingUsed = {} end
	if TryRefill() then refill:Show() else refill:Hide() end
end

refill:SetScript("OnUpdate", function(self, elapsed)
	refillLeft = refillLeft - elapsed
	if refillLeft <= 0 or not TryRefill() then self:Hide() end
end)

-- What is in the catalyst slots when Craft is pressed, kept as last used once the craft succeeds. Read just before
-- the game's craft call, which already empties the slots (in game, 5 Dec 2026: read after it, nothing was saved).
local craftingWith, craftingFrom
if _G.CraftingCraft then
	local gameCraft = _G.CraftingCraft
	_G.CraftingCraft = function(...)
		craftingWith, craftingFrom = {}, {}
		for index = 1, 2 do
			local entry, bag, bagSlot = InSlot(index)
			craftingWith[index] = entry or false
			if entry and bag then
				local _, count = GetContainerItemInfo(bag, bagSlot)
				craftingFrom[#craftingFrom + 1] = {bag = bag, slot = bagSlot, link = GetContainerItemLink(bag, bagSlot),
					count = count}
			end
		end
		return gameCraft(...)
	end
end

-- /hotforge: which catalysts are remembered as last used, and what is in the slots now
SLASH_HOTFORGE1 = "/hotforge"
SlashCmdList.HOTFORGE = function()
	local function Name(entry)
		return entry and ((GetItemInfo(entry)) or ("item "..entry)) or "none"
	end
	local wanted = LastUsed()
	DEFAULT_CHAT_FRAME:AddMessage(format("|cff6fe6e0CraftingQoL:|r remembered %s / %s; in the slots now %s / %s",
		Name(wanted[1]), Name(wanted[2]), Name(InSlot(1)), Name(InSlot(2))))
end

local refillEvents = CreateFrame("Frame")
refillEvents:RegisterEvent("HOT_CRAFTING_OPEN")
refillEvents:RegisterEvent("HOT_CRAFTING_RESULT")
refillEvents:RegisterEvent("HOT_CRAFTING_SLOTS_UPDATE")
refillEvents:RegisterEvent("BAG_UPDATE")
refillEvents:RegisterEvent("ITEM_LOCK_CHANGED")
refillEvents:SetScript("OnEvent", function(_, event, result)
	if event == "HOT_CRAFTING_OPEN" then
		StartRefill(false)
	elseif event == "HOT_CRAFTING_RESULT" then
		if result == 0 and craftingWith then
			local wanted = LastUsed()
			wanted[1], wanted[2] = craftingWith[1], craftingWith[2]
			beingUsed = craftingFrom or {}
			StartRefill(true)
		end
		craftingWith, craftingFrom = nil, nil
	elseif refill:IsShown() and not TryRefill() then
		refill:Hide()
	end
end)
-- switching to the Crafting tab fills them too
if _G.CraftingSetMode then
	hooksecurefunc("CraftingSetMode", function(mode)
		if mode == MODE_CRAFT then StartRefill(false) end
	end)
end

-- a list button made as the game makes its own (CraftingUI.lua, AcquireBrowserButton), with a count
local function PoolButton(index)
	local ui = _G.CraftingUI
	local button = pool[index]
	if button then return button end
	button = CreateFrame("Button", "GearForgeExtendedCatalystButton"..index, ui.browserScrollChild)
	button:SetSize(64, 64)
	button.texture = button:CreateTexture(nil, "BACKGROUND")
	button.texture:SetPoint("CENTER", -2, 2)
	button.texture:SetSize(52, 52)
	local border = button:CreateTexture(nil, "ARTWORK")
	border:SetTexture(ui.Textures.slotIcon)
	border:SetAllPoints()
	button.selected = button:CreateTexture(nil, "OVERLAY")
	button.selected:SetTexture("Interface\\Buttons\\CheckButtonHilight")
	button.selected:SetBlendMode("ADD")
	button.selected:SetAllPoints()
	button.selected:Hide()
	local highlight = button:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
	highlight:SetBlendMode("ADD")
	highlight:SetAllPoints()
	button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	button.count:SetPoint("BOTTOMRIGHT", -9, 9)
	button:RegisterForClicks("LeftButtonUp")
	button:SetScript("OnClick", function(self)
		if self.info and not self.unavailable then PutInSlot(self.info) end
	end)
	button:SetScript("OnEnter", function(self)
		if not self.info then return end
		local place = self.info.places[1]
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetBagItem(place[1], place[2])
		if self.unavailable then
			GameTooltip:AddLine("In the other catalyst slot.", 1, 0.3, 0.3)
		elseif not self.selected:IsShown() then
			GameTooltip:AddLine("Click: put it in the "..(SLOT_NAMES[_G.CraftingUI.browseType] or "catalyst").." slot",
				0.43, 0.9, 0.88)
		end
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	pool[index] = button
	return button
end

local function HidePool()
	for _, button in ipairs(pool) do button:Hide() end
	if emptyText then emptyText:Hide() end
end

local function RefreshCatalysts()
	local ui = _G.CraftingUI
	local index = CatalystIndex(ui.browseType)
	if not index or not ui.browserScrollChild then return end
	for _, button in ipairs(ui.browserButtons or {}) do button:Hide() end

	local filter = ui.filters[ui.browseType] or "all"
	local search = ui.searchText or ""
	local here = InSlot(index)
	local other = InSlot(3 - index)
	local visible = 0
	for _, info in ipairs(BagCatalysts()) do
		local show = filter == "all" or info.kind == filter
		if show and search ~= "" then
			show = find(lower(info.name), search, 1, true) ~= nil
		end
		if show then
			visible = visible + 1
			local button = PoolButton(visible)
			button.info = info
			local icon = select(10, GetItemInfo(info.entry)) or GetItemIcon(info.entry)
			button.texture:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			local count = GetItemCount(info.entry)
			button.count:SetText(count > 1 and count or "")
			button.unavailable = other == info.entry and here ~= info.entry
			button.texture:SetDesaturated(button.unavailable)
			button.texture:SetAlpha(button.unavailable and 0.4 or 1)
			if here == info.entry then button.selected:Show() else button.selected:Hide() end
			local row = floor((visible - 1) / PER_ROW)
			local col = (visible - 1) - row * PER_ROW
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", ui.browserScrollChild, "TOPLEFT", col * CELL, -row * CELL)
			button:Show()
		end
	end
	for i = visible + 1, #pool do pool[i]:Hide() end

	if not emptyText then
		emptyText = ui.browserScrollChild:CreateFontString(nil, "OVERLAY", "GameFontDisable")
		emptyText:SetPoint("TOP", ui.browserScrollChild, "TOP", -10, -20)
	end
	if visible == 0 then
		emptyText:SetText(search ~= "" and "No catalysts match the search." or "No catalysts in your bags.")
		emptyText:Show()
	else
		emptyText:Hide()
	end

	-- the scroll range, as the game sets it for its own lists
	local scrollFrame = ui.browserScrollFrame
	local height = max(ceil(visible / PER_ROW) * CELL, scrollFrame:GetHeight())
	ui.browserScrollChild:SetHeight(height)
	local scrollBar = scrollFrame.ScrollBar
	if scrollBar then
		local maxScroll = max(0, height - scrollFrame:GetHeight())
		scrollBar:SetMinMaxValues(0, maxScroll)
		scrollBar:SetValue(min(scrollBar:GetValue(), maxScroll))
	end
	UIDropDownMenu_SetSelectedValue(ui.filterDropdown, filter)
	UIDropDownMenu_SetText(ui.filterDropdown, KIND_TEXT[filter] or KIND_TEXT.all)
end

local function InitializeCatalystDropdown()
	local ui = _G.CraftingUI
	local browseType = ui.browseType
	local info = UIDropDownMenu_CreateInfo()
	for _, key in ipairs(KIND_ORDER) do
		info.text = KIND_TEXT[key]
		info.value = key
		info.checked = (ui.filters[browseType] or "all") == key
		info.func = function(self)
			ui.filters[browseType] = self.value
			ui.RefreshBrowser()
		end
		UIDropDownMenu_AddButton(info)
	end
end

-- the game's list knows patterns and materials only; with a catalyst slot selected, the catalyst list shows instead
local function TakeOverBrowser(ui)
	local gameRefresh = ui.RefreshBrowser
	ui.RefreshBrowser = function(...)
		if CatalystIndex(ui.browseType) then
			return RefreshCatalysts()
		end
		HidePool()
		return gameRefresh(...)
	end
	local gameSetBrowseType = ui.SetBrowseType
	ui.SetBrowseType = function(browseType, ...)
		if CatalystIndex(browseType) then
			ui.browseType = browseType
			ui.filters[browseType] = ui.filters[browseType] or "all"
			UIDropDownMenu_Initialize(ui.filterDropdown, InitializeCatalystDropdown)
			return ui.RefreshBrowser()
		end
		return gameSetBrowseType(browseType, ...)
	end
end

-- the catalyst slots: a glow like the first two have, and a left click (with nothing on the cursor) opens their list
local function SetUpCatalystSlots()
	local ui = _G.CraftingUI
	for index = 3, 4 do
		local slot = ui.buttons and ui.buttons[index]
		if slot and not slot.hotCatalystSlot then
			slot.hotCatalystSlot = true
			if not slot.glowTexture and slot.texture then
				local glow = slot:CreateTexture(nil, "ARTWORK")
				glow:SetTexture("Interface\\BUTTONS\\CheckButtonGlow")
				glow:SetBlendMode("ADD")
				glow:SetAlpha(0.8)
				glow:SetPoint("CENTER", slot.texture, "CENTER", 0, -10)
				glow:SetWidth(slot.texture:GetWidth() * 2)
				glow:SetHeight(slot.texture:GetHeight() * 2.5)
				glow:Hide()
				slot.glowTexture = glow
			end
			slot:HookScript("OnClick", function(self, button)
				if button == "LeftButton" then
					ui.SetBrowseType(SLOT_TYPES[index])
				end
			end)
		end
	end
end

-------------------------------------------------------------------------------
-- The window: taller on the Scrapping tab, its art drawn in three bands
-------------------------------------------------------------------------------

-- With the scrapper's 6x6 grid (Scrapper.lua) the Scrapping tab needs this much height: the grid starts where
-- Hour of Twilight's nine did, with a line for the queue count and the Scrap button under it, all above the
-- bottom bar (measured in game, 5 Dec 2026: grid top ~341, bottom bar ~89 high)
local MODE_SCRAP = 1
local SCRAP_HEIGHT = 800

-- The window's art is one picture; stretched to a taller window, the parchment grew and the divider rail ran
-- through the grid. It is drawn as three bands instead: the parchment, divider and lamp rail at the top and the
-- bottom bar keep their size, only the plain dark body in between stretches. At the normal height the bands meet
-- exactly as the one picture did.
local ART = "Interface\\CraftingFrame\\frame.blp"
local ART_LEFT, ART_RIGHT = 0.1259765625, 0.876953125 -- Hour of Twilight's own crop of the sides
local ART_TOP_END, ART_BOTTOM_START = 560 / 1024, 880 / 1024

local window, normalHeight

local function BandArt(main)
	local original
	for _, region in ipairs({main:GetRegions()}) do
		if region.GetTexture and region:GetTexture() and find(lower(region:GetTexture()), "craftingframe", 1, true) then
			original = region
		end
	end
	if not original then return end
	local fullHeight = main:GetHeight()
	original:Hide()
	local function Band(top, bottom)
		local band = main:CreateTexture(nil, "BACKGROUND")
		band:SetTexture(ART)
		band:SetTexCoord(ART_LEFT, ART_RIGHT, top, bottom)
		return band
	end
	local topBand = Band(0, ART_TOP_END)
	topBand:SetPoint("TOPLEFT")
	topBand:SetPoint("TOPRIGHT")
	topBand:SetHeight(fullHeight * ART_TOP_END)
	local bottomBand = Band(ART_BOTTOM_START, 1)
	bottomBand:SetPoint("BOTTOMLEFT")
	bottomBand:SetPoint("BOTTOMRIGHT")
	bottomBand:SetHeight(fullHeight * (1 - ART_BOTTOM_START))
	local middle = Band(ART_TOP_END, ART_BOTTOM_START)
	middle:SetPoint("TOPLEFT", topBand, "BOTTOMLEFT")
	middle:SetPoint("BOTTOMRIGHT", bottomBand, "TOPRIGHT")
end

-- taller while the Scrapping tab shows, its own height otherwise
local function SizeWindow(mode)
	if not window or not normalHeight then return end
	window:SetHeight(mode == MODE_SCRAP and SCRAP_HEIGHT or normalHeight)
end

local function SetUpWindow()
	local ui = _G.CraftingUI
	if window or not ui or not ui.main then return end
	window = ui.main
	normalHeight = window:GetHeight()
	BandArt(window)
	if _G.CraftingGetMode then SizeWindow(CraftingGetMode()) end
end

-------------------------------------------------------------------------------
-- Setting it all up
-------------------------------------------------------------------------------

local function AfterSlotsRefresh()
	SetUpCatalystSlots()
	UpdateSlotGlows()
	local ui = _G.CraftingUI
	if CatalystIndex(ui.browseType) and ui.browserFrame and ui.browserFrame:IsShown() then
		RefreshCatalysts()
	end
end

if _G.CraftingUI then
	local ui = _G.CraftingUI
	if type(ui.RefreshBrowser) == "function" and type(ui.SetBrowseType) == "function" then
		TakeOverBrowser(ui)
	end
	if type(ui.RefreshCraftSlots) == "function" then
		hooksecurefunc(ui, "RefreshCraftSlots", AfterSlotsRefresh)
	end
	if type(ui.SetBrowseType) == "function" then
		hooksecurefunc(ui, "SetBrowseType", UpdateSlotGlows)
	end

	-- Hour of Twilight builds its crafting window the first time it opens (CraftingUI.OnLoad); its layout goes in
	-- right after
	if type(ui.OnLoad) == "function" then
		hooksecurefunc(ui, "OnLoad", SetUpWindow)
	end
	if _G.CraftingSetMode then
		hooksecurefunc("CraftingSetMode", SizeWindow)
	end

	local events = CreateFrame("Frame")
	events:RegisterEvent("PLAYER_LOGIN")
	events:RegisterEvent("HOT_CRAFTING_OPEN")
	events:RegisterEvent("BAG_UPDATE")
	events:SetScript("OnEvent", function(_, event)
		SetUpWindow()
		-- the catalyst list follows the bags while it shows
		if event == "BAG_UPDATE" and CatalystIndex(ui.browseType) and ui.main and ui.main:IsShown()
			and ui.browserFrame and ui.browserFrame:IsShown() then
			RefreshCatalysts()
		end
	end)
end
