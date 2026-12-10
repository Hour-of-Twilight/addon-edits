-- Gem Recycler: recycle gems one key press at a time on Hour of Twilight.
--
-- How it works: "Recycle Item" (spell 13262, stock Disenchant) needs one hardware click per cast, so this
-- addon cannot recycle everything at once. Each press of the "Recycle Next" button (or its key binding)
-- runs "/cast Recycle Item" + "/use <bag> <slot>" on the next safe gem, so you never aim at your bags.
--
-- A gem is "safe" when you can craft it again: the addon learns your discovered gems whenever you open
-- Jewelcrafting. Gems you can't craft (Prismatic Gems, or gems not discovered yet) are never picked by
-- "Recycle Next"; clicking them in the list asks for a second click first. Right-click a gem to keep it.

local ADDON, ns = ...                      -- ns is shared with JewelWindow.lua
local RECYCLE_SPELL_ID = 13262            -- HoT: Disenchant is "Recycle Item"
local SHARD_NAME = "Power Gem Shards"
local RAW_GEM_NAME = "Raw Power Gem"
local GEM_MARKER = "^On Socket:"           -- tooltip line every socketable gem has
local ARM_TIME = 5                         -- seconds a warned gem stays armed for the second click
local ROW_H, NUM_ROWS = 24, 8

local db                                    -- GemRecyclerCharDB
local gems = {}                             -- grouped bag contents, see ScanBags
local nextGem                               -- first safe gem, or nil
local shardCount = 0
local armed                                 -- { id = itemID, t = GetTime() }
local isGemCache = {}                       -- itemID -> true/false (tooltip result)

local frame, nextButton, statusText, shardText, scrollFrame, hintText, dockButton
local docked = false                        -- true while attached to the Jewelcrafting window
-- Stock TradeSkillFrame art has transparent margins; JewelWindow.lua changes these when it enlarges the window.
ns.dockX, ns.dockY = -34, -12
local rows = {}

local function SpellName()
	return GetSpellInfo(RECYCLE_SPELL_ID) or "Recycle Item"
end

local function ItemIdFromLink(link)
	return link and tonumber(link:match("item:(%d+)"))
end

local function SetStatus(msg, r, g, b)
	if statusText then
		statusText:SetText(msg or "")
		statusText:SetTextColor(r or 1, g or 0.82, b or 0)
	end
end

---------------------------------------------------------------------------
-- Gem detection (tooltip scan)
---------------------------------------------------------------------------
local scanTip = CreateFrame("GameTooltip", "GemRecyclerScanTip", nil, "GameTooltipTemplate")
scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")

local function IsSocketGem(bag, slot, itemID)
	local cached = isGemCache[itemID]
	if cached ~= nil then return cached end
	scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
	scanTip:ClearLines()
	scanTip:SetBagItem(bag, slot)
	local n = scanTip:NumLines()
	if n == 0 then return false end          -- item data not loaded yet: try again on the next scan
	local found = false
	for i = 2, n do
		local line = _G["GemRecyclerScanTipTextLeft" .. i]
		local text = line and line:GetText()
		if text and text:find(GEM_MARKER) then
			found = true
			break
		end
	end
	isGemCache[itemID] = found
	return found
end

---------------------------------------------------------------------------
-- Bag scan
---------------------------------------------------------------------------
local function GemState(id)
	if db.keep[id] then return "keep" end
	if db.craftable[id] then return "craftable" end
	return "uncraftable"
end

local function ScanBags()
	wipe(gems)
	nextGem = nil
	shardCount = 0
	local byId = {}
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, GetContainerNumSlots(bag) do
			local link = GetContainerItemLink(bag, slot)
			local id = ItemIdFromLink(link)
			if id then
				local texture, count, locked = GetContainerItemInfo(bag, slot)
				local name = GetItemInfo(link) or link:match("%[(.-)%]")
				if name == SHARD_NAME then
					shardCount = shardCount + (count or 1)
					db.shardId = id
				elseif IsSocketGem(bag, slot, id) then
					local g = byId[id]
					if not g then
						g = { id = id, name = name, icon = texture, count = 0, slots = {}, link = link }
						byId[id] = g
						gems[#gems + 1] = g
					end
					g.count = g.count + (count or 1)
					if not locked then
						g.slots[#g.slots + 1] = { bag = bag, slot = slot }
					end
				end
			end
		end
	end
	for _, g in ipairs(gems) do
		g.state = GemState(g.id)
		if not nextGem and g.state == "craftable" and g.slots[1] then
			nextGem = g
		end
	end
	-- craftable first, then can't-craft, then kept; alphabetical inside each group
	local order = { craftable = 1, uncraftable = 2, keep = 3 }
	table.sort(gems, function(a, b)
		if order[a.state] ~= order[b.state] then return order[a.state] < order[b.state] end
		return (a.name or "") < (b.name or "")
	end)
end

local function CountSafe()
	local n = 0
	for _, g in ipairs(gems) do
		if g.state == "craftable" then n = n + g.count end
	end
	return n
end

---------------------------------------------------------------------------
-- Learn craftable gems from the Jewelcrafting window
---------------------------------------------------------------------------
local function LearnRecipes()
	if not db or GetTradeSkillLine() ~= "Jewelcrafting" then return end
	local learned, header = 0, nil
	for i = 1, GetNumTradeSkills() do
		local name, kind = GetTradeSkillInfo(i)
		if kind == "header" then
			header = name
		elseif name then
			local id = ItemIdFromLink(GetTradeSkillItemLink(i))
			if id and not db.craftable[id] then
				db.craftable[id] = name
				learned = learned + 1
			end
			-- gem type (the list's category, e.g. Cunning) for the window's overview; research recipes skipped
			if id and header and name ~= RAW_GEM_NAME and not name:find("^Research ") then
				db.gemType[id] = header
			end
			if name == RAW_GEM_NAME then
				db.rawGemId = id
				for r = 1, GetTradeSkillNumReagents(i) do
					local rName, _, rCount = GetTradeSkillReagentInfo(i, r)
					if rName == SHARD_NAME and rCount and rCount > 0 then
						db.shardsPerRaw = rCount
					end
				end
			end
		end
	end
	return learned
end

---------------------------------------------------------------------------
-- Casting: secure buttons get their macro right before the click
---------------------------------------------------------------------------
local function CanCastNow()
	if UnitCastingInfo("player") or UnitChannelInfo("player") then
		return false, "Still recycling: wait for the cast bar."
	end
	local start, duration = GetSpellCooldown(SpellName())
	if start and duration and start > 0 and duration > 0 then
		return false, "Not ready yet."
	end
	if SpellIsTargeting() then
		SpellStopTargeting()
	end
	return true
end

-- Sets the button's macro to recycle `g`, or clears it. Out of combat only.
local function Prepare(button, g, needConfirm)
	button:SetAttribute("macrotext", nil)
	if not g then
		SetStatus("No gem to recycle.", 0.7, 0.7, 0.7)
		return
	end
	local spot = g.slots[1]
	if not spot then
		SetStatus(g.name .. " is busy, try again.", 1, 0.5, 0)
		return
	end
	local ok, why = CanCastNow()
	if not ok then
		SetStatus(why, 1, 0.5, 0)
		return
	end
	if needConfirm and not (armed and armed.id == g.id and GetTime() - armed.t <= ARM_TIME) then
		armed = { id = g.id, t = GetTime() }
		local msg = g.name .. " can't be crafted again (Prismatic or not discovered). Click again to recycle it for good."
		SetStatus(msg, 1, 0.2, 0.2)
		UIErrorsFrame:AddMessage(msg, 1, 0.2, 0.2)
		return
	end
	armed = nil
	button:SetAttribute("macrotext", "/cast " .. SpellName() .. "\n/use " .. spot.bag .. " " .. spot.slot)
	SetStatus("Recycling " .. g.name .. "...", 0.4, 1, 0.4)
end

local function ClearMacro(button)
	if not InCombatLockdown() then
		button:SetAttribute("macrotext", nil)
	end
end

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local Update

local function FindGem(id)
	for _, g in ipairs(gems) do
		if g.id == id then return g end
	end
end

local function Row_OnEnter(self)
	local g = self.gemId and FindGem(self.gemId)
	if not g then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetHyperlink(g.link)
	GameTooltip:AddLine(" ")
	if g.state == "uncraftable" then
		GameTooltip:AddLine("You can't craft this gem again.", 1, 0.3, 0.3)
	end
	GameTooltip:AddLine("Left-click: recycle one", 0.6, 0.8, 1)
	GameTooltip:AddLine(g.state == "keep" and "Right-click: stop keeping" or "Right-click: keep (never recycle)", 0.6, 0.8, 1)
	GameTooltip:Show()
end

local function Row_PreClick(self, button)
	if InCombatLockdown() then return end
	self:SetAttribute("macrotext", nil)
	if button ~= "LeftButton" then return end
	ScanBags()
	local g = self.gemId and FindGem(self.gemId)
	if g and g.state == "keep" then
		SetStatus(g.name .. " is on your keep list. Right-click it to remove it.", 1, 0.5, 0)
		return
	end
	Prepare(self, g, g and g.state ~= "craftable")
end

local function Row_PostClick(self, button)
	ClearMacro(self)
	if button == "RightButton" and self.gemId and not InCombatLockdown() then
		local id = self.gemId
		db.keep[id] = (not db.keep[id]) or nil
		ScanBags()
		Update()
	end
end

local function CreateRow(parent, i)
	local b = CreateFrame("Button", "GemRecyclerRow" .. i, parent, "SecureActionButtonTemplate")
	b:SetHeight(ROW_H)
	b:SetPoint("TOPLEFT", scrollFrame, "TOPLEFT", 0, -(i - 1) * ROW_H)
	b:SetPoint("RIGHT", scrollFrame, "RIGHT", 0, 0)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetAttribute("type1", "macro")         -- right-click has no secure action: it only toggles keep

	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(ROW_H - 4, ROW_H - 4)
	b.icon:SetPoint("LEFT", 2, 0)

	b.name = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	b.name:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
	b.name:SetPoint("RIGHT", b, "RIGHT", -78, 0)
	b.name:SetJustifyH("LEFT")

	b.state = b:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	b.state:SetPoint("RIGHT", -4, 0)
	b.state:SetJustifyH("RIGHT")

	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
	hl:SetBlendMode("ADD")
	hl:SetAllPoints()

	b:SetScript("PreClick", Row_PreClick)
	b:SetScript("PostClick", Row_PostClick)
	b:SetScript("OnEnter", Row_OnEnter)
	b:SetScript("OnLeave", GameTooltip_Hide)
	return b
end

local STATE_TEXT = {
	craftable   = { "Craftable",   0.3, 1, 0.3 },
	uncraftable = { "Can't craft", 1, 0.4, 0.2 },
	keep        = { "Keep",        0.6, 0.6, 0.6 },
}

function Update()
	if not frame or not frame:IsShown() then return end
	local offset = FauxScrollFrame_GetOffset(scrollFrame)
	FauxScrollFrame_Update(scrollFrame, #gems, NUM_ROWS, ROW_H)
	for i = 1, NUM_ROWS do
		local row, g = rows[i], gems[offset + i]
		if g then
			row.gemId = g.id
			row.icon:SetTexture(g.icon)
			row.name:SetText(g.count > 1 and (g.name .. " x" .. g.count) or g.name)
			local s = STATE_TEXT[g.state]
			row.state:SetText(s[1])
			row.state:SetTextColor(s[2], s[3], s[4])
			row:Show()
		else
			row.gemId = nil
			row:Hide()
		end
	end

	local safe = CountSafe()
	nextButton:SetText(safe > 0 and ("Recycle Next (" .. safe .. ")") or "Nothing to recycle")
	nextButton.icon:SetTexture(nextGem and nextGem.icon or nil)

	local shards = "Power Gem Shards: " .. shardCount
	if db.shardsPerRaw then
		shards = shards .. "  (" .. math.floor(shardCount / db.shardsPerRaw) .. " Raw Power Gems)"
	end
	shardText:SetText(shards)

	if next(db.craftable) == nil then
		hintText:SetText("Open Jewelcrafting once so I learn which gems you can craft.")
	elseif #gems == 0 then
		hintText:SetText("No gems in your bags.")
	else
		hintText:SetText("")
	end

	if InCombatLockdown() then
		SetStatus("Recycling is off during combat.", 1, 0.3, 0.3)
	end
end

local function CreateUI()
	frame = CreateFrame("Frame", "GemRecyclerFrame", UIParent)
	frame:SetSize(300, 360)
	frame:SetFrameStrata("DIALOG")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self)
		if not docked then self:StartMoving() end
	end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		if not docked then
			local point, _, relPoint, x, y = self:GetPoint(1)
			db.pos = { point, relPoint, x, y }
		end
	end)
	frame:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true, tileSize = 32, edgeSize = 32,
		insets = { left = 11, right = 12, top = 12, bottom = 11 },
	})
	frame:Hide()
	-- Not in UISpecialFrames: Esc would try to hide its secure buttons in combat and get blocked.

	local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	title:SetPoint("TOP", 0, -16)
	title:SetText("Gem Recycler")

	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -6, -6)
	close:SetScript("OnClick", function()
		if InCombatLockdown() then return end
		if docked then db.dockHidden = true end   -- stay closed next time Jewelcrafting opens
		frame:Hide()
	end)

	nextButton = CreateFrame("Button", "GemRecyclerNextButton", frame, "SecureActionButtonTemplate,UIPanelButtonTemplate")
	nextButton:SetSize(200, 30)
	nextButton:SetPoint("TOP", 12, -40)
	nextButton:RegisterForClicks("LeftButtonUp")
	nextButton:SetAttribute("type", "macro")
	nextButton.icon = nextButton:CreateTexture(nil, "ARTWORK")
	nextButton.icon:SetSize(28, 28)
	nextButton.icon:SetPoint("RIGHT", nextButton, "LEFT", -4, 0)
	nextButton:SetScript("PreClick", function(self)
		if InCombatLockdown() then return end
		ScanBags()
		Prepare(self, nextGem, false)
	end)
	nextButton:SetScript("PostClick", ClearMacro)
	nextButton:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Recycle Next")
		GameTooltip:AddLine("Recycles the next gem you can craft again.", 1, 1, 1, true)
		GameTooltip:AddLine("Gems you can't craft and kept gems are skipped.", 1, 1, 1, true)
		GameTooltip:AddLine("Set a key: Key Bindings > Gem Recycler.", 0.6, 0.8, 1, true)
		GameTooltip:Show()
	end)
	nextButton:SetScript("OnLeave", GameTooltip_Hide)

	shardText = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	shardText:SetPoint("TOP", 0, -78)

	statusText = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	statusText:SetPoint("TOPLEFT", 20, -94)
	statusText:SetPoint("TOPRIGHT", -20, -94)
	statusText:SetHeight(26)
	statusText:SetJustifyV("TOP")

	scrollFrame = CreateFrame("ScrollFrame", "GemRecyclerScroll", frame, "FauxScrollFrameTemplate")
	scrollFrame:SetPoint("TOPLEFT", 18, -124)
	scrollFrame:SetPoint("BOTTOMRIGHT", -38, 40)
	scrollFrame:SetScript("OnVerticalScroll", function(self, value)
		FauxScrollFrame_OnVerticalScroll(self, value, ROW_H, Update)
	end)
	for i = 1, NUM_ROWS do
		rows[i] = CreateRow(frame, i)
	end

	hintText = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")

	local help = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	help:SetPoint("BOTTOM", 0, 14)
	help:SetText("Right-click a gem to keep it")
	hintText:SetPoint("BOTTOMLEFT", 20, 28)
	hintText:SetPoint("BOTTOMRIGHT", -20, 28)

	frame:SetScript("OnShow", function()
		ScanBags()
		Update()
	end)
	frame:SetScript("OnHide", function()
		if dockButton and docked and TradeSkillFrame and TradeSkillFrame:IsShown() then dockButton:Show() end
	end)
end

---------------------------------------------------------------------------
-- Docking onto the Jewelcrafting window
-- The stock TradeSkillFrame still opens as normal (HoT's gem-crafting tutorial points into it);
-- the recycler just sits next to it.
---------------------------------------------------------------------------
local function PlaceFree()
	docked = false
	frame:ClearAllPoints()
	local p = db.pos
	if p then
		frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	else
		frame:SetPoint("CENTER", UIParent, "CENTER", 250, 0)
	end
end

local function IsJewelcraftingOpen()
	return TradeSkillFrame and TradeSkillFrame:IsShown() and GetTradeSkillLine() == "Jewelcrafting"
end

local function AttachToTradeSkill()
	docked = true
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", TradeSkillFrame, "TOPRIGHT", ns.dockX, ns.dockY)
	frame:Show()
	if dockButton then dockButton:Hide() end
end

-- Small gem button on the Jewelcrafting window that brings the recycler back after you closed it.
local function CreateDockButton()
	if dockButton or not TradeSkillFrame then return end
	dockButton = CreateFrame("Button", "GemRecyclerDockButton", TradeSkillFrame)
	dockButton:SetSize(28, 28)
	dockButton:SetPoint("TOPLEFT", TradeSkillFrame, "TOPRIGHT", ns.dockX + 2, ns.dockY - 24)
	dockButton:SetNormalTexture("Interface\\Icons\\INV_Misc_Gem_Variety_01")
	dockButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	dockButton:SetScript("OnClick", function()
		if InCombatLockdown() then return end
		db.dockHidden = nil
		AttachToTradeSkill()
	end)
	dockButton:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Show Gem Recycler")
		GameTooltip:Show()
	end)
	dockButton:SetScript("OnLeave", GameTooltip_Hide)
	dockButton:Hide()
end

local function Dock()
	if InCombatLockdown() or not TradeSkillFrame then return end
	CreateDockButton()
	if not IsJewelcraftingOpen() then
		-- another profession in the same window: step aside
		if docked then
			frame:Hide()
			PlaceFree()
		end
		dockButton:Hide()
		return
	end
	if db.dockHidden then
		if not frame:IsShown() then dockButton:Show() end
		return
	end
	AttachToTradeSkill()
end

local function Undock()
	if not docked or InCombatLockdown() then return end
	frame:Hide()
	PlaceFree()
end

function GemRecycler_Toggle()
	if not frame then return end
	if InCombatLockdown() then
		-- the window holds secure buttons, so it can't be shown or hidden during combat
		UIErrorsFrame:AddMessage("Gem Recycler can't open or close during combat.", 1, 0.3, 0.3)
		return
	end
	if frame:IsShown() then
		if docked then db.dockHidden = true end
		frame:Hide()
	elseif IsJewelcraftingOpen() then
		db.dockHidden = nil
		Dock()
	else
		frame:Show()
	end
end

BINDING_HEADER_GEMRECYCLER = "Gem Recycler"
_G["BINDING_NAME_CLICK GemRecyclerNextButton:LeftButton"] = "Recycle next gem"
BINDING_NAME_GEMRECYCLER_TOGGLE = "Show/hide Gem Recycler"

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local pending, dockPending = false, false
local events = CreateFrame("Frame")
local function RequestUpdate()
	pending = true
end
events:SetScript("OnUpdate", function(self, elapsed)
	if dockPending then
		-- one frame later: Blizzard_TradeSkillUI is loaded and its window shown by then
		dockPending = false
		Dock()
	end
	if pending and frame and frame:IsShown() then
		self.t = (self.t or 0) + elapsed
		if self.t > 0.2 then
			self.t, pending = 0, false
			ScanBags()
			Update()
		end
	end
end)

events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON then return end
		self:UnregisterEvent("ADDON_LOADED")
		GemRecyclerCharDB = GemRecyclerCharDB or {}
		db = GemRecyclerCharDB
		db.craftable = db.craftable or {}
		db.keep = db.keep or {}
		db.gemType = db.gemType or {}
		ns.db = db
		CreateUI()
		PlaceFree()
		for _, e in ipairs({ "BAG_UPDATE", "ITEM_LOCK_CHANGED", "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE",
			"TRADE_SKILL_CLOSE",
			"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
			"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_SUCCEEDED" }) do
			self:RegisterEvent(e)
		end
	elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_UPDATE" then
		if LearnRecipes() then RequestUpdate() end
		if event == "TRADE_SKILL_SHOW" then dockPending = true end
	elseif event == "TRADE_SKILL_CLOSE" then
		Undock()
	elseif event == "PLAYER_REGEN_DISABLED" then
		-- last chance to change secure attributes before combat locks them
		nextButton:SetAttribute("macrotext", nil)
		for i = 1, NUM_ROWS do rows[i]:SetAttribute("macrotext", nil) end
		Update()
	elseif event == "PLAYER_REGEN_ENABLED" then
		SetStatus("")
		RequestUpdate()
	elseif event:find("^UNIT_SPELLCAST") then
		if arg1 == "player" then
			if event == "UNIT_SPELLCAST_SUCCEEDED" then SetStatus("") end
			RequestUpdate()
		end
	else
		RequestUpdate()
	end
end)

SLASH_GEMRECYCLER1 = "/gemrecycler"
SLASH_GEMRECYCLER2 = "/grc"
SlashCmdList.GEMRECYCLER = function(msg)
	msg = (msg or ""):lower()
	if msg == "info" or msg == "help" then
		ns.ShowInfo()
	elseif msg == "reset" then
		wipe(db.craftable)
		print("|cff33ff99Gem Recycler|r: forgot the craftable gems. Open Jewelcrafting to learn them again.")
		RequestUpdate()
	else
		GemRecycler_Toggle()
	end
end
