-- Gem Recycler: a bigger trade skill window.
--
-- HoT's gem-crafting tutorial points into the stock TradeSkillFrame, so this file never replaces it. It only
-- re-lays out the stock window: wider (recipe list on the left, details on the right), many more recipe
-- rows, and for Jewelcrafting some gem extras: owned/socketed tags on recipes, the gem's tooltip on hover,
-- and a research overview in the bottom slot.
--
-- It stands aside when another addon already redesigns this window (HourOfTwilightUI, Skillet, ATSW).

local ADDON, ns = ...

-- Positions come from HoT's own window (recorded in game): 384 x 512, list at y -96, buttons at y -422.
local STOCK_W = 384
local WIDTH = 730
local NUM_ROWS = 19                         -- HoT shows 8
local LIST_TOP, LIST_BOTTOM = -96, -400     -- recipe list and details run between these
local RIGHT_X = 370                         -- left edge of the details column
local DETAIL_GAP = 8                        -- details start this far below the list top
local SLICE_L, SLICE_R = 0.78, 0.97         -- button row of HoT's bottom-left art (inside the Create slot), stretched
local RIGHT_L, RIGHT_R = 4 / 128, 40 / 128  -- plain left part of HoT's right art pieces, stretched to fill the gap
local CAP_W, CAP_TOP = 16, 136              -- strip of the bottom-right art that ends the Create slot
local OTHERS = { "HourOfTwilightUI", "Skillet", "AdvancedTradeSkillWindow", "ATSW" }

local applied = false
local overview, tags = nil, {}
local socketed = {}                         -- itemID -> true for gems in the active loadout's sockets

local function ItemIdFromLink(link)
	return link and tonumber(link:match("item:(%d+)"))
end

local function IsJewelcrafting()
	return GetTradeSkillLine() == "Jewelcrafting"
end

local function OtherAddonOwnsWindow()
	for _, name in ipairs(OTHERS) do
		if IsAddOnLoaded(name) then return name end
	end
end

-- Moves a stock widget, keeping its name and scripts.
local function Place(widget, ...)
	if not widget then return end
	widget:ClearAllPoints()
	widget:SetPoint(...)
end

local function HideTextures(frame)
	if not frame then return end
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:GetObjectType() == "Texture" then region:Hide() end
	end
end

---------------------------------------------------------------------------
-- Socketed gems (HoT gem socket API)
---------------------------------------------------------------------------
local function RefreshSocketed()
	wipe(socketed)
	if type(GetGemSocketInfo) ~= "function" or type(GetGemSocketEntryCount) ~= "function" then return end
	-- slot ids are not list indexes, so look a little past the entry count
	local entries = GetGemSocketEntryCount() or 0
	for slot = 0, entries + 20 do
		local itemId, state = GetGemSocketInfo(slot)
		if itemId and itemId > 0 and state == 1 then
			socketed[itemId] = true
		end
	end
end

---------------------------------------------------------------------------
-- Recipe row extras
---------------------------------------------------------------------------
local function PaintTags()
	if not applied then return end
	local jc = IsJewelcrafting()
	local offset = FauxScrollFrame_GetOffset(TradeSkillListScrollFrame)
	for i = 1, NUM_ROWS do
		local button, tag = _G["TradeSkillSkill" .. i], tags[i]
		local text = ""
		if jc and button and button:IsShown() and tag then
			local index = offset + i
			local _, kind = GetTradeSkillInfo(index)
			if kind and kind ~= "header" then
				local id = ItemIdFromLink(GetTradeSkillItemLink(index))
				if id then
					local parts = {}
					if socketed[id] then parts[#parts + 1] = "|cff66ccffSocketed|r" end
					local have = GetItemCount(id)
					if have and have > 0 then parts[#parts + 1] = "|cff33ff33x" .. have .. "|r" end
					text = table.concat(parts, " ")
				end
			end
		end
		if tag then tag:SetText(text) end
	end
end

local function Row_OnEnter(self)
	if not IsJewelcrafting() then return end
	local index = self:GetID()
	local _, kind = GetTradeSkillInfo(index)
	if not kind or kind == "header" then return end
	local link = GetTradeSkillItemLink(index)
	if not link then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetHyperlink(link)
	local id = ItemIdFromLink(link)
	if id and (socketed[id] or GetItemCount(id) > 0) then
		GameTooltip:AddLine(" ")
		if socketed[id] then GameTooltip:AddLine("Socketed in your current loadout", 0.4, 0.8, 1) end
		local have = GetItemCount(id)
		if have > 0 then GameTooltip:AddLine("In your bags: " .. have, 0.2, 1, 0.2) end
	end
	GameTooltip:Show()
end

local function Row_OnLeave(self)
	if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

---------------------------------------------------------------------------
-- Research overview (in the slot between Create and Exit)
---------------------------------------------------------------------------
local function RefreshOverview()
	if not overview then return end
	local db = ns.db
	if not (IsJewelcrafting() and db) then
		overview:Hide()
		return
	end
	overview:Show()

	local raw = db.rawGemId and GetItemCount(db.rawGemId) or 0
	local shards = ns.ShardCount and ns.ShardCount() or 0   -- currency, plus any shards still in the bags
	local details = { "Raw Power Gems: " .. raw, "Power Gem Shards: " .. shards }
	if db.shardsPerRaw then
		details[2] = details[2] .. " (makes " .. math.floor(shards / db.shardsPerRaw) .. " more)"
	end

	local counts, order = {}, {}
	for _, kind in pairs(db.gemType) do
		if not counts[kind] then
			counts[kind] = 0
			order[#order + 1] = kind
		end
		counts[kind] = counts[kind] + 1
	end
	table.sort(order)
	for _, kind in ipairs(order) do
		details[#details + 1] = "Discovered " .. kind .. ": " .. counts[kind]
	end
	-- each entry is its own text, spread over the slot with equal gaps: full names first (at the normal
	-- size, then one point smaller), short names only as a last resort; full names also stay in the tooltip
	local function Entries(short)
		local list = {}   -- raw gems and shards are only in the tooltip, so the gem types fit at full length
		for _, kind in ipairs(order) do
			list[#list + 1] = (short and kind:sub(1, 3) or kind) .. " |cffffffff" .. counts[kind] .. "|r"
		end
		return list
	end
	local MIN_GAP = 8
	local font, size, flags = GameFontNormalSmall:GetFont()
	local room = overview:GetWidth()
	local list, fsize, widths, total
	for _, try in ipairs({ { false, 0 }, { false, 1 }, { true, 0 }, { true, 1 } }) do
		list, fsize, widths, total = Entries(try[1]), size - try[2], {}, 0
		overview.measure:SetFont(font, fsize, flags)
		for i, s in ipairs(list) do
			overview.measure:SetText(s)   -- one-line copy, so the width is the real one
			widths[i] = overview.measure:GetStringWidth()
			total = total + widths[i]
		end
		if room > 0 and total + MIN_GAP * (#list + 1) <= room then break end
	end
	local gap = math.max((room - total) / (#list + 1), 2)
	local x = gap
	for i, s in ipairs(list) do
		local fs = overview.parts[i]
		if not fs then
			fs = overview:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
			overview.parts[i] = fs
		end
		fs:SetFont(font, fsize, flags)
		fs:SetText(s)
		fs:ClearAllPoints()
		fs:SetPoint("LEFT", overview, "LEFT", math.floor(x + 0.5), 0)
		fs:Show()
		x = x + widths[i] + gap
	end
	for i = #list + 1, #overview.parts do overview.parts[i]:Hide() end
	overview.details = details
end

-- When every recipe fits, the game hides the whole list scroll frame and with it HoT's scroll groove.
-- The groove stays: the frame is shown again with nothing to scroll (no thumb, arrows disabled), and the
-- row highlight keeps the narrow width that leaves room for it.
local function KeepGroove()
	local scroll, bar = TradeSkillListScrollFrame, TradeSkillListScrollFrameScrollBar
	if not (scroll and bar) then return end
	local thumb = bar:GetThumbTexture()
	if scroll:IsShown() then
		if thumb then thumb:Show() end
		return
	end
	scroll:Show()
	if thumb then thumb:Hide() end
	local up, down = _G[bar:GetName() .. "ScrollUpButton"], _G[bar:GetName() .. "ScrollDownButton"]
	if up then up:Disable() end
	if down then down:Disable() end
	if TradeSkillHighlightFrame then TradeSkillHighlightFrame:SetWidth(293) end
end

local function Refresh()
	KeepGroove()
	PaintTags()
	RefreshOverview()
end

---------------------------------------------------------------------------
-- Layout recorder: saves how HoT draws its own trade skill window (art files, sizes, anchors) into the
-- saved variables, so the bigger layout can be rebuilt from HoT's own art. Runs once, before any change.
---------------------------------------------------------------------------
local function PointsOf(obj)
	local out = {}
	for i = 1, obj:GetNumPoints() do
		local p, rel, rp, x, y = obj:GetPoint(i)
		out[i] = string.format("%s %s %s %.1f %.1f", tostring(p), rel and (rel:GetName() or "unnamed") or "nil",
			tostring(rp), x or 0, y or 0)
	end
	return out
end

local function DescribeRegion(r)
	local d = {
		type = r:GetObjectType(), name = r:GetName(), shown = r:IsShown() and 1 or 0,
		w = math.floor(r:GetWidth() + 0.5), h = math.floor(r:GetHeight() + 0.5), points = PointsOf(r),
	}
	if d.type == "Texture" then
		d.file = r:GetTexture()
		d.coords = { r:GetTexCoord() }
		d.layer = r:GetDrawLayer()
		local cr, cg, cb, ca = r:GetVertexColor()
		d.color = string.format("%.2f %.2f %.2f %.2f", cr or 1, cg or 1, cb or 1, ca or 1)
	elseif d.type == "FontString" then
		d.text = r:GetText()
	end
	return d
end

local function DescribeFrame(f, depth)
	local d = DescribeRegion(f)
	d.level = f:GetFrameLevel()
	d.strata = f:GetFrameStrata()
	if f.GetBackdrop and f:GetBackdrop() then
		local b = f:GetBackdrop()
		d.backdrop = { bg = b.bgFile, edge = b.edgeFile, edgeSize = b.edgeSize }
	end
	d.regions = {}
	for _, r in ipairs({ f:GetRegions() }) do
		d.regions[#d.regions + 1] = DescribeRegion(r)
	end
	if depth > 0 then
		d.children = {}
		for _, c in ipairs({ f:GetChildren() }) do
			d.children[#d.children + 1] = DescribeFrame(c, depth - 1)
		end
	end
	return d
end

local function RecordLayout()
	local db = ns.db
	if not db or db.layoutDump then return end
	db.layoutDump = {
		build = (select(2, GetBuildInfo())),
		rowsDisplayed = TRADE_SKILLS_DISPLAYED, rowHeight = TRADE_SKILL_HEIGHT,
		frame = DescribeFrame(TradeSkillFrame, 2),
	}
	print("|cff33ff99Gem Recycler|r: recorded the trade skill window layout. Type /reload once so it gets saved.")
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------
local LAYOUT_READY = true

local function Apply()
	if applied or not TradeSkillFrame or type(TradeSkillFrame_Update) ~= "function" then return end
	if OtherAddonOwnsWindow() then return end
	if not LAYOUT_READY then return end
	applied = true
	local host = TradeSkillFrame
	local extra = WIDTH - STOCK_W           -- how much wider than HoT's 384

	-- Art: HoT's own four corner pieces stay where they are (they are anchored to the corners); the gap
	-- the wider frame opens between them is filled with a slice of the same art.
	host:SetWidth(WIDTH)
	-- Copies rows [srcTop, srcTop + height) of the slice to rows [top, top + height) of the gap below `y`.
	local function Filler(source, y, top, height, srcTop, l, r)
		if not source then return end
		local t = host:CreateTexture(nil, "BORDER")
		t:SetTexture(source:GetTexture())
		t:SetTexCoord(l, r, srcTop / 256, (srcTop + height) / 256)
		t:SetSize(extra, height)
		t:SetPoint("TOPLEFT", host, "TOPLEFT", 256, y - top)
	end
	-- HoT draws a scroll groove as a top piece and a bottom piece sized for its short lists; on taller
	-- lists the plain middle of the same art fills the gap between them
	local function FillGroove(scroll)
		local top, bottom
		for _, r in ipairs({ scroll:GetRegions() }) do
			if r:GetObjectType() == "Texture" and (r:GetTexture() or ""):find("UI%-ClassTrainer%-ScrollBar") then
				local _, rel, relPoint = r:GetPoint(1)
				if relPoint == "TOPRIGHT" then top = r elseif relPoint == "BOTTOMRIGHT" then bottom = r end
			end
		end
		if not (top and bottom) then return end
		local mid = scroll:CreateTexture(nil, "BACKGROUND")
		mid:SetTexture(top:GetTexture())
		mid:SetTexCoord(0, 0.46875, 0.4, 0.6)
		mid:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, 0)
		mid:SetPoint("BOTTOMRIGHT", bottom, "TOPRIGHT", 0, 0)
		-- HoT hides the groove when there is nothing to scroll; the middle piece follows it
		if not top:IsShown() then mid:Hide() end
		hooksecurefunc(top, "Show", function() mid:Show() end)
		hooksecurefunc(top, "Hide", function() mid:Hide() end)
	end

	local topLeft, topRight, botLeft, botRight
	for _, r in ipairs({ host:GetRegions() }) do
		if r:GetObjectType() == "Texture" then
			local file = r:GetTexture() or ""
			if file:find("UI%-ClassTrainer%-TopLeft") then topLeft = r end
			if file:find("UI%-ClassTrainer%-TopRight") then topRight = r end
			if file:find("UI%-TradeSkill%-BotLeft") then botLeft = r end
			if file:find("UI%-ClassTrainer%-BotRight") then botRight = r end
			-- the bar between list and details: the list now runs the full height instead
			if file:find("UI%-ClassTrainer%-HorizontalBar") then r:Hide() end
		end
	end
	Filler(topRight, 0, 0, 256, 0, RIGHT_L, RIGHT_R)
	-- the button row of HoT's bottom art stretches into one long slot from Create to Exit; the research
	-- overview sits in it
	Filler(botRight, -256, 0, CAP_TOP, 0, RIGHT_L, RIGHT_R)
	Filler(botLeft, -256, CAP_TOP, 256 - CAP_TOP, CAP_TOP, SLICE_L, SLICE_R)
	-- Create gets the end of its own slot back: the left edge of HoT's bottom-right piece holds the end of
	-- the Create slot and the joint to the next one, so that strip is copied right after Create
	if botRight then
		local cap = host:CreateTexture(nil, "ARTWORK")
		cap:SetTexture(botRight:GetTexture())
		cap:SetTexCoord(0, CAP_W / 128, CAP_TOP / 256, 1)
		cap:SetSize(CAP_W, 256 - CAP_TOP)
		cap:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", 256, 0)
	end

	-- left column keeps HoT's own positions (the dropdowns stay at the top right, where HoT anchors them)
	-- HoT centres the "1/75" text under the title; keep it on the rank bar where it was
	Place(TradeSkillRankFrameSkillRank, "TOP", TradeSkillRankFrame, "TOP", -15, -1)
	-- a little room between the title band and the rank bar; the filter row and search box follow it
	Place(TradeSkillRankFrame, "TOPLEFT", host, "TOPLEFT", 75, -42)
	Place(TradeSkillFrameAvailableFilterCheckButton, "TOPLEFT", host, "TOPLEFT", 70, -58)
	Place(TradeSkillFrameEditBox, "TOPRIGHT", TradeSkillRankFrame, "BOTTOMRIGHT", 2, -4)

	-- more recipe rows: Blizzard's update loop reads TRADE_SKILLS_DISPLAYED each time it runs
	local stockRows = TRADE_SKILLS_DISPLAYED or 8
	for i = stockRows + 1, NUM_ROWS do
		if not _G["TradeSkillSkill" .. i] then
			local b = CreateFrame("Button", "TradeSkillSkill" .. i, host, "TradeSkillSkillButtonTemplate")
			b:SetPoint("TOPLEFT", _G["TradeSkillSkill" .. (i - 1)], "BOTTOMLEFT", 0, 0)
			b:Hide()
		end
	end
	TRADE_SKILLS_DISPLAYED = NUM_ROWS
	local rowH = TRADE_SKILL_HEIGHT or 16
	Place(TradeSkillListScrollFrame, "TOPLEFT", host, "TOPLEFT", STOCK_W - 67 - 296, LIST_TOP)
	TradeSkillListScrollFrame:SetHeight(NUM_ROWS * rowH)
	FillGroove(TradeSkillListScrollFrame)

	for i = 1, NUM_ROWS do
		local b = _G["TradeSkillSkill" .. i]
		if b then
			local tag = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			tag:SetPoint("RIGHT", b, "RIGHT", -4, 0)
			tag:SetJustifyH("RIGHT")
			tags[i] = tag
			b:HookScript("OnEnter", Row_OnEnter)
			b:HookScript("OnLeave", Row_OnLeave)
		end
	end


	-- a little room under the header band for the recipe icon
	Place(TradeSkillDetailScrollFrame, "TOPLEFT", host, "TOPLEFT", RIGHT_X, LIST_TOP - DETAIL_GAP)
	TradeSkillDetailScrollFrame:SetHeight(LIST_TOP - DETAIL_GAP - LIST_BOTTOM)
	FillGroove(TradeSkillDetailScrollFrame)

	-- bottom buttons stay in the wells of HoT's art: Create All, amount and Create where HoT has them (left),
	-- Exit in its own well, which moved right with the right-hand art piece
	Place(TradeSkillCancelButton, "CENTER", host, "TOPRIGHT", 305 - STOCK_W, -422)

	-- research overview: one line in the long slot between Create and Exit, details on hover
	overview = CreateFrame("Frame", nil, host)
	overview:SetPoint("LEFT", TradeSkillCreateButton, "RIGHT", CAP_W, 0)
	overview:SetPoint("RIGHT", TradeSkillCancelButton, "LEFT", -4, 0)
	overview:SetHeight(20)
	overview:EnableMouse(true)
	overview.parts = {}   -- one text per entry, placed by RefreshOverview
	-- invisible single-anchored copy of the line, only used to measure its width
	overview.measure = overview:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	overview.measure:SetPoint("LEFT", UIParent, "RIGHT", 100, 0)
	overview.measure:SetAlpha(0)
	overview:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("Gem research")
		for _, line in ipairs(self.details or {}) do GameTooltip:AddLine(line, 1, 1, 1) end
		GameTooltip:Show()
	end)
	overview:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- the slot only gets its real width once the window is laid out: pick the line again then
	overview:SetScript("OnSizeChanged", function() RefreshOverview() end)


	hooksecurefunc("TradeSkillFrame_Update", Refresh)
	host:HookScript("OnShow", function()
		if type(RequestGemSocketList) == "function" then RequestGemSocketList() end
	end)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("BAG_UPDATE")
events:RegisterEvent("CURRENCY_DISPLAY_UPDATE")   -- shards are a currency
events:RegisterEvent("HOT_GEM_SOCKET_UPDATE")
events:RegisterEvent("TRADE_SKILL_SHOW")
local recorder = CreateFrame("Frame")
recorder:Hide()
recorder:SetScript("OnUpdate", function(self)
	-- one frame after the window opened, so HoT has finished drawing it
	self:Hide()
	if TradeSkillFrame and TradeSkillFrame:IsShown() then RecordLayout() end
end)
events:SetScript("OnEvent", function(_, event, name)
	if event == "TRADE_SKILL_SHOW" then
		if not applied then recorder:Show() end
	elseif event == "ADDON_LOADED" then
		if name == "Blizzard_TradeSkillUI" then Apply() end
	elseif event == "PLAYER_LOGIN" then
		-- the trade skill UI may have loaded before us
		if IsAddOnLoaded("Blizzard_TradeSkillUI") then Apply() end
	elseif event == "HOT_GEM_SOCKET_UPDATE" then
		RefreshSocketed()
		if applied and TradeSkillFrame:IsShown() then Refresh() end
	elseif event == "BAG_UPDATE" or event == "CURRENCY_DISPLAY_UPDATE" then
		if applied and TradeSkillFrame:IsShown() then Refresh() end
	end
end)
