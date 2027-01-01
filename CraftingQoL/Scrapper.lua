-- Gear Forge Extended: the scrapper fills itself with what you picked up recently, and one Scrap click works
-- through it all (the player, 5 Dec 2026).
--
-- Hour of Twilight's scrapper is the Scrapping tab of its crafting window (FrameXML\CraftingUI.lua): nine slots on
-- the server, filled by putting an item on the cursor and calling CraftingAddCursorScrapItem(slot), as dragging
-- one there does. When the Scrapping tab opens, and again after each Scrap, the empty slots are filled with items
-- picked up in the last hour (Items.lua):
--   - gear (armour, weapons, jewellery, cloaks, trinkets), and
--   - recycle items: their tooltip says they can be recycled for scrap, or they are known to be made for it (Rusted
--     Relic),
-- never artifacts or legendaries, never the scrap currency itself, never quest items, and never an item you took
-- back out of a slot this session. A favourite dragged into a slot blocks scrapping until it is taken out.
--
-- Beyond the server's nine, up to 27 more wait in a queue, shown as three more 3x3 blocks around the nine (one
-- 6x6 block). A right-click in the bags while the nine are full queues the item. Pressing Scrap scraps the nine,
-- then moves the next nine in and scraps them too, until the queue is empty or the server refuses.

local _G = _G
local pairs, ipairs, time, tonumber, wipe, tremove = pairs, ipairs, time, tonumber, wipe, table.remove
local find, lower, match, format = string.find, string.lower, string.match, string.format
local floor = math.floor
local CreateFrame = CreateFrame
local GetContainerItemInfo = GetContainerItemInfo
local GetContainerItemLink = GetContainerItemLink
local GetContainerNumSlots = GetContainerNumSlots
local GetItemInfo = GetItemInfo

local _, GFE = ...
local Items = GFE.Items

local SCRAP_SLOTS = 9
local QUEUE_SLOTS = 27
local MODE_SCRAP = 1
local NEVER_QUALITY = {[5] = true, [7] = true} -- legendary, artifact

-- items made for scrapping whose tooltip doesn't say so, by item number (the player, 5 Dec 2026)
local SCRAP_ITEMS = {
	[98174] = true, -- Rusted Relic
}

local Scrapper = {}
GFE.Scrapper = Scrapper

-- What other addons may ask (a bag addon greys queued items out): GearForgeExtended:IsQueued(bag, slot), and
-- GearForgeExtended.OnQueueChanged, a function of theirs called whenever the queue changes.
local API = _G.GearForgeExtended or {}      -- (Favourites.lua, loaded first, adds IsFavourite and FavouriteBanner)
_G.GearForgeExtended = API
_G.CraftingQoL = API   -- the addon's new name; GearForgeExtended stays for other addons that use it
function API:IsQueued(bag, slot)
	return Scrapper:IsQueued(bag, slot)
end
local function AnnounceQueue()
	if API.OnQueueChanged then API.OnQueueChanged() end
end

local removedByHand = {} -- links taken back out of a slot this session

-- one number per bag slot
local function SlotKey(bag, slot)
	return bag * 100 + (slot or 0)
end

-------------------------------------------------------------------------------
-- Which items go in
-------------------------------------------------------------------------------

local function IsRecycleItem(link)
	for _, line in ipairs(Items:Lines(link)) do
		local text = lower(line)
		if find(text, "recycl", 1, true) or find(text, "for scrap", 1, true) then
			return true
		end
	end
	return false
end

-- may this item go into the scrapper?
function Scrapper:Wanted(link)
	if removedByHand[link] then return false end
	if GFE.Favourites and GFE.Favourites:Is(link) then return false end      -- favourites are never scrapped
	local when = Items:AcquiredAt(link)
	if not when or time() - when > Items.RECENT_SECONDS then return false end

	local _, _, quality, _, _, itemType, _, _, equipLoc = GetItemInfo(link)
	if not quality or NEVER_QUALITY[quality] then return false end
	local scrapCurrency = _G.CraftingGetScrapCurrency and CraftingGetScrapCurrency()
	if scrapCurrency and tonumber(match(link, "item:(%d+)")) == scrapCurrency then return false end

	-- quest items never go in (a quest robe is armour too)
	if Items:HasLine(link, "Quest Item") then return false end

	-- shirts go in too (the player, 6 Dec 2026: "make it so that shirts get added to the auto scrapper"); tabards not
	local isGear = (itemType == "Armor" or itemType == "Weapon") and equipLoc and equipLoc ~= ""
		and equipLoc ~= "INVTYPE_BAG" and equipLoc ~= "INVTYPE_TABARD"
	return isGear or SCRAP_ITEMS[tonumber(match(link, "item:(%d+)"))] or IsRecycleItem(link)
end

-- may the item in this bag slot go in? Of identical copies, only as many as were picked up
function Scrapper:WantedHere(bag, slot, link)
	return self:Wanted(link) and Items:IsNewCopy(bag, slot, link)
end

-- the bag slots already sitting in the scrapper, and the free slot numbers
local function ScrapperState()
	local placed, free = {}, {}
	for index = 1, SCRAP_SLOTS do
		local entry, _, bag, bagSlot = CraftingGetScrapItem(index)
		if entry and entry ~= 0 and bag then
			placed[SlotKey(bag, bagSlot)] = true
		else
			free[#free + 1] = index
		end
	end
	return placed, free
end

local function ScrapperOpen()
	return _G.CraftingIsOpen and CraftingIsOpen() and _G.CraftingGetMode and CraftingGetMode() == MODE_SCRAP
end

-- every bag slot holding an item, as (bag, slot, link)
local function EachBagItem(visit)
	for bag = 0, 4 do
		for slot = 1, GetContainerNumSlots(bag) or 0 do
			local link = GetContainerItemLink(bag, slot)
			if link and visit(bag, slot, link) then return true end
		end
	end
	return false
end

-------------------------------------------------------------------------------
-- The queue: kept only while the scrapper is open; each entry is a bag slot and the item that was in it
-------------------------------------------------------------------------------

local queue = {}
Scrapper.queue = queue

local function StillThere(entry)
	return GetContainerItemLink(entry.bag, entry.slot) == entry.link
end

-- is this bag slot waiting in the queue? (the bag greys queued items out, the player, 5 Dec 2026)
function Scrapper:IsQueued(bag, slot)
	for _, entry in ipairs(queue) do
		if entry.bag == bag and entry.slot == slot then return true end
	end
	return false
end

-- drop queue entries whose item has gone or moved
local function TidyQueue()
	for i = #queue, 1, -1 do
		if not StillThere(queue[i]) then tremove(queue, i) end
	end
end

local function FavouriteRefused(link)
	if not (GFE.Favourites and GFE.Favourites:Is(link)) then return false end
	UIErrorsFrame:Clear()
	UIErrorsFrame:AddMessage("That item is a favourite: it is never scrapped (Alt + right-click to unmark it).",
		1.0, 0.82, 0.3, 1.0, 3)
	return true
end

function Scrapper:AddToQueue(bag, slot)
	local link = GetContainerItemLink(bag, slot)
	if not link or #queue >= QUEUE_SLOTS or self:IsQueued(bag, slot) then return false end
	if FavouriteRefused(link) then return false end
	local placed = ScrapperState()
	if placed[SlotKey(bag, slot)] then return false end
	queue[#queue + 1] = {bag = bag, slot = slot, link = link}
	return true
end

function Scrapper:RemoveFromQueue(index)
	local entry = tremove(queue, index)
	if entry then removedByHand[entry.link] = true end
end

-- once the server's nine are taken, the wanted items left over wait in the queue
local function FillQueue()
	local placed = ScrapperState()
	EachBagItem(function(bag, slot, link)
		if #queue >= QUEUE_SLOTS then return true end
		if not placed[SlotKey(bag, slot)] and not Scrapper:IsQueued(bag, slot) and Scrapper:WantedHere(bag, slot, link) then
			queue[#queue + 1] = {bag = bag, slot = slot, link = link}
		end
	end)
end

-------------------------------------------------------------------------------
-- Filling the server's nine
-------------------------------------------------------------------------------

local function Place(bag, slot, index)
	PickupContainerItem(bag, slot)
	CraftingAddCursorScrapItem(index)
	if CursorHasItem() then ClearCursor() end
end

local function Locked(bag, slot)
	local _, _, locked = GetContainerItemInfo(bag, slot)
	return locked
end

-- put one item into one free slot: the queue's first, else a wanted item from the bags; the server's slot update
-- brings the next one. Returns "placed", "wait" (the server or the cursor is still busy) or false (nothing more)
function Scrapper:FillOne()
	if not ScrapperOpen() then return false end
	if (_G.CraftingIsBusy and CraftingIsBusy()) or CursorHasItem() then return "wait" end
	TidyQueue()
	local placed, free = ScrapperState()
	if #free == 0 then
		FillQueue()
		return false
	end
	-- the queue's first free item; one already in the nine leaves the queue, a locked one (moved a moment ago)
	-- keeps its place for the next try (the bug audit, 5 Dec 2026: it used to drop out of the queue)
	local i = 1
	while queue[i] do
		local entry = queue[i]
		if placed[SlotKey(entry.bag, entry.slot)] then
			tremove(queue, i)
		elseif Locked(entry.bag, entry.slot) then
			i = i + 1
		else
			tremove(queue, i)
			Place(entry.bag, entry.slot, free[1])
			return "placed"
		end
	end
	if queue[1] then return "wait" end
	local found = EachBagItem(function(bag, slot, link)
		if not Locked(bag, slot) and not placed[SlotKey(bag, slot)] and self:WantedHere(bag, slot, link) then
			Place(bag, slot, free[1])
			return true
		end
	end)
	return found and "placed" or false
end

-- fill the free slots one at a time, a moment apart, while the Scrapping tab is open
local filler = CreateFrame("Frame")
local filling, wait, giveUp = false, 0, 0
filler:SetScript("OnUpdate", function(_, elapsed)
	if not filling then return end
	wait, giveUp = wait - elapsed, giveUp - elapsed
	if wait > 0 then return end
	wait = 0.15
	local result = Scrapper:FillOne()
	if not result or giveUp <= 0 then
		filling = false
		if Scrapper.RefreshQueue then Scrapper:RefreshQueue() end
	end
end)
function Scrapper:Fill()
	if ScrapperOpen() then filling, wait, giveUp = true, 0.2, 10 end
end
function Scrapper:Filling() return filling end

-------------------------------------------------------------------------------
-- One Scrap click works through the queue: after each batch the next nine move in and are scrapped too, until
-- nothing is left or the server refuses (then it stops and the reason shows as usual). Scrapping is a cast, so the
-- scrapper stays busy for a moment after each batch (in game, 5 Dec 2026: the chain gave up there). Each step waits
-- its turn: the batch gone and the scrapper free, then the next nine moved in, then placed and free, then Scrap.
-- A step taking over 15 seconds ends the run.
-------------------------------------------------------------------------------

local CHAIN_STEP_SECONDS = 15
local chainScrap, scrappingOurselves = false, false
local chainStep, chainWaited = nil, 0
local chain = CreateFrame("Frame")
chain:SetScript("OnUpdate", function(_, elapsed)
	if not chainStep then return end
	chainWaited = chainWaited + elapsed
	if not ScrapperOpen() or chainWaited > CHAIN_STEP_SECONDS then
		chainStep, chainScrap = nil, false
		return
	end
	local busy = _G.CraftingIsBusy and CraftingIsBusy()
	if chainStep == "empty" then
		if not busy and CraftingGetNumScrapItems() == 0 then
			chainStep, chainWaited = "fill", 0
			Scrapper:Fill()
		end
	elseif chainStep == "fill" then
		if not filling and not busy then
			if CraftingGetNumScrapItems() > 0 then
				chainStep = nil
				scrappingOurselves = true
				CraftingScrap()
			else
				chainStep, chainScrap = nil, false
			end
		end
	end
end)

-------------------------------------------------------------------------------
-- A right-click in the bags while the nine are full goes into the queue
-------------------------------------------------------------------------------

-- the bag slot last right-clicked (UseContainerItem)
local lastUsedBag, lastUsedSlot, lastUsedAt
hooksecurefunc("UseContainerItem", function(bag, slot)
	lastUsedBag, lastUsedSlot, lastUsedAt = bag, slot, time()
end)

-- The server answers "There is no free slot for that item." (error 1); the answer can come during the click
-- itself, before the click is noted (then only a second click worked, in game), so it is handled a frame later.
local noSlotAnswer = CreateFrame("Frame")
noSlotAnswer:Hide()
noSlotAnswer:SetScript("OnUpdate", function(self)
	self:Hide()
	if lastUsedBag and time() - lastUsedAt <= 2 and Scrapper:AddToQueue(lastUsedBag, lastUsedSlot) then
		Scrapper:RefreshQueue()
		UIErrorsFrame:Clear()
		UIErrorsFrame:AddMessage("Added to the scrap queue.", 0.44, 0.9, 0.88, 1.0, 2)
	end
	lastUsedBag = nil
end)

-------------------------------------------------------------------------------
-- Noticing an item taken back out by hand: what was in the slots before an update
-------------------------------------------------------------------------------

-- A favourite in the scrapper's slots (dragged in by hand, or marked while in there) blocks scrapping: the Scrap
-- button greys out and its tooltip says why, and a Scrap asked for any other way is refused, until the favourite is
-- taken out (the player, 6 Dec 2026: "it blocks the scrapping option and when you hover over the greyed out scrap
-- button a hover description will tell you it's because a favourited item is in the scrapper"). One waiting in the
-- queue leaves it.

-- the first favourite in the scrapper's slots, or nil
function Scrapper:FavouriteInSlots()
	if not (GFE.Favourites and ScrapperOpen()) then return end
	for index = 1, SCRAP_SLOTS do
		local entry, _, bag, bagSlot = CraftingGetScrapItem(index)
		if entry and entry ~= 0 and bag then
			local link = GetContainerItemLink(bag, bagSlot)
			if link and GFE.Favourites:Is(link) then return link end
		end
	end
end

local BLOCKED_TITLE = "Scrapping is blocked"
local function BlockedReason(link)
	return "A favourite is in the scrapper: "..link..". Take it out to scrap the rest, or Alt + right-click it in "
		.."your bags to unmark it."
end

-- the Scrap button: greyed out, as the game shows it with the scrapper empty, while a favourite is in the slots. The
-- game turns it back on by its own means (in game, 6 Dec 2026: it showed as ready to scrap), so it is held off on
-- every frame meanwhile.
local holder = CreateFrame("Frame")
holder:Hide()
holder:SetScript("OnUpdate", function(self)
	local button = _G.CraftingScrapBtn
	if not (button and button.gfeBlocked) then self:Hide() return end
	if button:IsEnabled() then button:Disable() end
end)

function Scrapper:UpdateScrapButton()
	local button = _G.CraftingScrapBtn
	if not button then return end
	local favourite = self:FavouriteInSlots()
	if not button.gfeHooked then
		button.gfeHooked = true
		hooksecurefunc(button, "Enable", function(self)
			if self.gfeBlocked then self:Disable() end
		end)
		if button.SetEnabled then
			hooksecurefunc(button, "SetEnabled", function(self)
				if self.gfeBlocked then self:Disable() end
			end)
		end
		-- the reason shows only as the button's hover text (the player, 6 Dec 2026: not at the top of the window),
		-- on a cover over it while blocked: a greyed-out button may not see the mouse, the cover does
		local cover = CreateFrame("Frame", nil, button:GetParent() or button)
		cover:SetAllPoints(button)
		cover:SetFrameLevel(button:GetFrameLevel() + 5)
		cover:EnableMouse(true)
		cover:Hide()
		cover:SetScript("OnEnter", function(self)
			if not button.gfeBlocked then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(BLOCKED_TITLE, 1, 0.3, 0.3)
			GameTooltip:AddLine(BlockedReason(button.gfeBlocked), 1, 1, 1, true)
			GameTooltip:Show()
		end)
		cover:SetScript("OnLeave", function() GameTooltip:Hide() end)
		button.gfeCover = cover
	end
	if favourite then
		button.gfeBlocked = favourite
		button:Disable()
		button.gfeCover:Show()
		holder:Show()
	elseif button.gfeBlocked then
		button.gfeBlocked = nil
		button.gfeCover:Hide()
		GameTooltip:Hide()
		button:Enable()
	end
end

-- a favourite leaves the queue, and one in the slots blocks the Scrap button
function Scrapper:DropFavourites()
	if not GFE.Favourites then return end
	for i = #queue, 1, -1 do
		if GFE.Favourites:Is(queue[i].link) then tremove(queue, i) end
	end
	AnnounceQueue()
	self:UpdateScrapButton()
end

local lastInSlots, scrapping = {}, false
local function RememberSlots()
	local now = {}
	for index = 1, SCRAP_SLOTS do
		local entry, _, bag, bagSlot = CraftingGetScrapItem(index)
		if entry and entry ~= 0 and bag then
			local link = GetContainerItemLink(bag, bagSlot)
			if link then now[link] = true end
		end
	end
	if not scrapping and not filling then
		for link in pairs(lastInSlots) do
			if not now[link] then removedByHand[link] = true end
		end
	end
	lastInSlots = now
end

local events = CreateFrame("Frame")
events:RegisterEvent("HOT_CRAFTING_OPEN")
events:RegisterEvent("HOT_CRAFTING_SLOTS_UPDATE")
events:RegisterEvent("HOT_CRAFTING_SCRAP_RESULT")
events:RegisterEvent("HOT_CRAFTING_CLOSE")
events:RegisterEvent("HOT_CRAFTING_ERROR")
events:SetScript("OnEvent", function(_, event, arg1)
	if event == "HOT_CRAFTING_OPEN" then
		lastInSlots = {}
		Scrapper:Fill()
		Scrapper:UpdateScrapButton()
	elseif event == "HOT_CRAFTING_CLOSE" then
		local button = _G.CraftingScrapBtn
		if button then
			button.gfeBlocked = nil
			if button.gfeCover then button.gfeCover:Hide() end
		end
		wipe(queue)
		chainScrap, chainStep = false, nil
		AnnounceQueue()
	elseif event == "HOT_CRAFTING_SLOTS_UPDATE" then
		if arg1 == MODE_SCRAP then
			lastUsedBag = nil -- the last right-click was taken into the nine
			Scrapper:DropFavourites()
			RememberSlots()
			scrapping = false
			if filling then wait = 0 end
		end
	elseif event == "HOT_CRAFTING_ERROR" then
		if arg1 == 1 and ScrapperOpen() then noSlotAnswer:Show() end
	elseif event == "HOT_CRAFTING_SCRAP_RESULT" then
		-- the scrapped items are gone, not taken out by hand, whichever of the two updates comes first
		lastInSlots = {}
		scrapping = false
		if arg1 ~= 0 then
			chainScrap = false -- refused: stop, the reason shows as usual
		elseif chainScrap then
			TidyQueue()
			if #queue > 0 then
				chainStep, chainWaited = "empty", 0 -- the next batch, once this one is gone
			else
				chainScrap = false
			end
		end
		-- the next nine: the chain fills them itself once the batch is gone (filling here as well beat it to the
		-- empty slots and the chain waited for "empty" in vain); otherwise refill now
		if not chainStep then Scrapper:Fill() end
	end
end)

-- switching to the Scrapping tab fills it too; pressing Scrap must not count as taking items out by hand
if _G.CraftingSetMode then
	hooksecurefunc("CraftingSetMode", function(mode)
		if mode == MODE_SCRAP then Scrapper:Fill() end
	end)
end
if _G.CraftingScrap then
	local gameScrap = _G.CraftingScrap
	_G.CraftingScrap = function(...)
		local favourite = Scrapper:FavouriteInSlots()
		if favourite then
			-- a favourite is in the slots: nothing is scrapped (see Scrapper:FavouriteInSlots)
			scrappingOurselves, chainScrap, chainStep = false, false, nil
			Scrapper:UpdateScrapButton()
			return false
		end
		scrapping = true
		if scrappingOurselves then
			scrappingOurselves = false
		else
			chainScrap = true -- the player's click: work through the whole queue
		end
		return gameScrap(...)
	end
end

-- /hotscrap: what counts as picked up recently, how long ago, and whether it may go into the scrapper
SLASH_HOTSCRAP1 = "/hotscrap"
SlashCmdList.HOTSCRAP = function()
	local say = function(text) DEFAULT_CHAT_FRAME:AddMessage("|cff6fe6e0CraftingQoL:|r "..text) end
	local now, any = time(), false
	for link, when in pairs(Items:Recent()) do
		any = true
		local minutes = floor((now - when) / 60)
		say(link.." - "..minutes.." min ago"..(Scrapper:Wanted(link) and "" or " (not for the scrapper)"))
	end
	if not any then say("nothing picked up in the last hour (items you had at login don't count)") end
end

-------------------------------------------------------------------------------
-- The scrapper's slots: one 6x6 block. The server's nine (CraftingScrapButton1-9, made by Hour of Twilight's
-- CraftingUI.lua) become its top-left 3x3; 27 queue slots in the same style fill the other quarters, in order
-- top-right, bottom-left, bottom-right ("4 times 3x3 blocks placed in a square", "make it look like one block").
-- The grid sits where the nine sat, in the dark lower panel; the window grows taller on the Scrapping tab so it and
-- the Scrap button fit (Forge.lua).
-------------------------------------------------------------------------------

local GRID_SLOT, GRID_GAP, GRID_PAD = 44, 4, 5
local queueButtons = {}

local function Cell(row, column)
	return GRID_PAD + column * (GRID_SLOT + GRID_GAP), -(GRID_PAD + row * (GRID_SLOT + GRID_GAP))
end

-- real slot n (1-9): the top-left quarter; queue slot k (1-27): the other quarters in order
local function RealCell(n)
	return floor((n - 1) / 3), (n - 1) % 3
end
local function QueueCell(k)
	local quarter = floor((k - 1) / 9) + 1 -- 1 top-right, 2 bottom-left, 3 bottom-right
	local i = (k - 1) % 9
	return floor(quarter / 2) * 3 + floor(i / 3), (quarter % 2) * 3 + i % 3
end

local function StyleSlot(slot)
	slot:SetBackdrop({
		bgFile = "Interface\\BUTTONS\\WHITE8X8.BLP",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 8, edgeSize = 16,
		insets = {left = 4, right = 4, top = 4, bottom = 4},
	})
	slot:SetBackdropColor(0.12, 0.12, 0.12, 0.95)
	slot:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.9)
end

function Scrapper:RefreshQueue()
	TidyQueue()
	AnnounceQueue()
	for k, button in ipairs(queueButtons) do
		local entry = queue[k]
		if entry then
			local icon = select(10, GetItemInfo(entry.link))
			local _, count = GetContainerItemInfo(entry.bag, entry.slot)
			button.texture:SetTexture(icon or "")
			button.count:SetText((count and count > 1) and count or "")
			button:SetBackdropBorderColor(1, 0.8, 0, 0.9)
		else
			button.texture:SetTexture("")
			button.count:SetText("")
			button:SetBackdropBorderColor(0.5, 0.5, 0.5, 0.9)
		end
	end
	if self.waitingText then
		self.waitingText:SetText(#queue > 0 and format("%d waiting - right-click one to take it out", #queue) or "")
	end
end

-- the bag slot an item on the cursor came from, so it can be dropped onto a queue slot
local pickedBag, pickedSlot
hooksecurefunc("PickupContainerItem", function(bag, slot) pickedBag, pickedSlot = bag, slot end)

local function MakeQueueButton(container, k)
	local button = CreateFrame("Button", "GearForgeExtendedQueueButton"..k, container)
	button:SetSize(GRID_SLOT, GRID_SLOT)
	button:SetPoint("TOPLEFT", container, "TOPLEFT", Cell(QueueCell(k)))
	StyleSlot(button)
	local highlight = button:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
	highlight:SetAllPoints()
	highlight:SetBlendMode("ADD")
	highlight:SetAlpha(0.6)
	button.texture = button:CreateTexture(nil, "ARTWORK")
	button.texture:SetPoint("CENTER")
	button.texture:SetSize(GRID_SLOT - 12, GRID_SLOT - 12)
	button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	button.count:SetPoint("BOTTOMRIGHT", -4, 4)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local function DropCursor()
		if CursorHasItem() and pickedBag then
			if Scrapper:AddToQueue(pickedBag, pickedSlot) then ClearCursor() end
			Scrapper:RefreshQueue()
		end
	end
	button:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then
			Scrapper:RemoveFromQueue(k)
			Scrapper:RefreshQueue()
		else
			DropCursor()
		end
	end)
	button:SetScript("OnReceiveDrag", DropCursor)
	button:SetScript("OnEnter", function(self)
		local entry = queue[k]
		if entry then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetBagItem(entry.bag, entry.slot)
			GameTooltip:Show()
		end
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return button
end

local function BuildGrid()
	local first = _G.CraftingScrapButton1
	local scrapFrame = _G.CraftingScrapFrame
	if not first or not scrapFrame or Scrapper.gridBuilt then return end
	Scrapper.gridBuilt = true

	local container = first:GetParent()
	local side = GRID_PAD * 2 + 6 * GRID_SLOT + 5 * GRID_GAP
	container:SetSize(side, side)
	for n = 1, SCRAP_SLOTS do
		local slot = _G["CraftingScrapButton"..n]
		if slot then
			slot:SetSize(GRID_SLOT, GRID_SLOT)
			slot:ClearAllPoints()
			slot:SetPoint("TOPLEFT", container, "TOPLEFT", Cell(RealCell(n)))
			if slot.texture then slot.texture:SetSize(GRID_SLOT - 12, GRID_SLOT - 12) end
		end
	end
	-- the queue slots go on the same layer as the real nine (beneath it, the window's art hid them)
	for k = 1, QUEUE_SLOTS do
		local button = MakeQueueButton(container, k)
		button:SetFrameStrata(first:GetFrameStrata())
		button:SetFrameLevel(first:GetFrameLevel())
		queueButtons[k] = button
	end
	-- under the grid: how many wait in the queue, then the Scrap button
	Scrapper.waitingText = scrapFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	Scrapper.waitingText:SetPoint("TOP", container, "BOTTOM", 0, -5)
	Scrapper.waitingText:SetTextColor(0.44, 0.9, 0.88)
	local scrapButton = _G.CraftingScrapBtn
	if scrapButton then
		scrapButton:ClearAllPoints()
		scrapButton:SetPoint("TOP", container, "BOTTOM", 0, -22)
	end

	Scrapper:RefreshQueue()
end

-- Hour of Twilight builds its crafting window at login (CraftingUI.OnLoad); the grid goes in right after
if _G.CraftingUI and CraftingUI.OnLoad then
	hooksecurefunc(CraftingUI, "OnLoad", BuildGrid)
end
local gridEvents = CreateFrame("Frame")
gridEvents:RegisterEvent("PLAYER_LOGIN")
gridEvents:RegisterEvent("HOT_CRAFTING_OPEN")
gridEvents:RegisterEvent("BAG_UPDATE")
gridEvents:SetScript("OnEvent", function(_, event)
	BuildGrid()
	if event == "BAG_UPDATE" and Scrapper.gridBuilt then Scrapper:RefreshQueue() end
end)
