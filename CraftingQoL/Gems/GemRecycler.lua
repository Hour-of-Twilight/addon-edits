-- Gem Recycler: recycle gems one key press at a time on Hour of Twilight.
--
-- How it works: "Recycle Item" (spell 13262, stock Disenchant) needs one hardware click per cast, so this
-- addon cannot recycle everything at once. Each press of the "Recycle Next" button (or its key binding)
-- runs "/cast Recycle Item" + "/use <bag> <slot>" on the next safe gem, so you never aim at your bags.
--
-- A gem is "safe" when you can craft it again: the addon learns your discovered gems whenever you open
-- Jewelcrafting. Gems you can't craft (Prismatic Gems, or gems not discovered yet) are never picked by
-- "Recycle Next"; clicking them in the list asks for confirmation in a popup first. Right-click a gem to keep it.
--
-- Part of Gear Forge Extended (merged in 1.2): gems marked as favourites (Alt + right-click in the bags) are never recycled and
-- show its banner. "Only new gems" limits Recycle Next to gems picked up in the last hour (New.lua).

local ADDON, ns = ...                      -- ns is shared with JewelWindow.lua
local RECYCLE_SPELL_ID = 13262            -- HoT: Disenchant is "Recycle Item"
local SHARD_NAME = "Power Gem Shards"
local RAW_GEM_NAME = "Raw Power Gem"

-- Power Gem Shards are a currency on HoT now (shown on the backpack), not an item in the bags.
-- Counted from the currency list; shards still lying in the bags as items are added on top.
local function IsShardName(name)
	name = name and name:lower()
	return name == "power gem shards" or name == "power gem shard"
end

local function CurrencyShards()
	if type(GetCurrencyListSize) ~= "function" then return 0 end
	for i = 1, GetCurrencyListSize() do
		local name, isHeader, _, _, _, count = GetCurrencyListInfo(i)
		if not isHeader and IsShardName(name) then return count or 0 end
	end
	return 0
end
local GEM_MARKER = "^On Socket:"           -- tooltip line every socketable gem has
local ROW_H, NUM_ROWS = 24, 12            -- NUM_ROWS: rows made; as many show as the list has room for

local db                                    -- GemRecyclerCharDB
local gems = {}                             -- grouped bag contents, see ScanBags
local nextGem                               -- first safe gem, or nil
local shardCount = 0
local isGemCache = {}                       -- itemID -> true/false (tooltip result)

local FAVOURITE_BANNER = "Interface\\AddOns\\CraftingQoL\\Media\\FavouriteBanner"

local frame, nextButton, statusText, shardText, scrollFrame, hintText, dockButton, newOnlyCheck
local docked = false                        -- true while attached to the Jewelcrafting window
-- Stock TradeSkillFrame art has transparent margins; JewelWindow.lua changes these when it enlarges the window.
ns.dockX, ns.dockY = -32, -13         -- HoT's art: window top at row 13, right edge 35 in from the frame's right; 2 px gap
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
ns.IsSocketGem = IsSocketGem

-- a favourite? (Favourites.lua, through the GearForgeExtended API)
local function IsFavourite(link)
	local api = _G.GearForgeExtended
	return (api and api.IsFavourite and link and api:IsFavourite(link)) and true or false
end

---------------------------------------------------------------------------
-- Bag scan
---------------------------------------------------------------------------
local function GemState(g)
	if g.favourite then return "favourite" end
	if db.keep[g.id] then return "keep" end
	if db.craftable[g.id] then return "craftable" end
	return "uncraftable"
end

-- how many of this gem Recycle Next may take: all, or with "Only new gems" just the new ones
local function Recyclable(g)
	if g.state ~= "craftable" then return 0 end
	if db.newOnly then return math.min(g.count, g.new) end
	return g.count
end

local function ScanBags()
	wipe(gems)
	nextGem = nil
	shardCount = CurrencyShards()
	local byId = {}
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, GetContainerNumSlots(bag) do
			local link = GetContainerItemLink(bag, slot)
			local id = ItemIdFromLink(link)
			if id then
				local texture, count, locked = GetContainerItemInfo(bag, slot)
				local name = GetItemInfo(link) or link:match("%[(.-)%]")
				if IsShardName(name) then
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
					-- identical gems share one link, so one favourite copy makes them all favourites
					if IsFavourite(link) then g.favourite = true end
					if not locked then
						g.slots[#g.slots + 1] = { bag = bag, slot = slot }
					end
				end
			end
		end
	end
	for _, g in ipairs(gems) do
		g.state = GemState(g)
		g.new = ns.NewCount and ns.NewCount(g.id, g.count) or 0
		if not nextGem and Recyclable(g) > 0 and g.slots[1] then
			nextGem = g
		end
	end
	-- craftable first, then can't-craft, then kept and favourites; alphabetical inside each group
	local order = { craftable = 1, uncraftable = 2, keep = 3, favourite = 3 }
	table.sort(gems, function(a, b)
		if order[a.state] ~= order[b.state] then return order[a.state] < order[b.state] end
		return (a.name or "") < (b.name or "")
	end)
end

local function CountSafe()
	local n = 0
	for _, g in ipairs(gems) do
		n = n + Recyclable(g)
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
					if IsShardName(rName) and rCount and rCount > 0 then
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

-- Confirmation popup for gems you can't craft again. Recycling is a protected cast, so the popup's Recycle
-- button is a secure button of its own: clicking it recycles straight away (a normal popup's Accept can't).
-- It looks like HoT's own popups (StaticPopup1's border and background) and closes when combat starts.
local confirm
local FindGem

local function CreateConfirm()
	confirm = CreateFrame("Frame", "GemRecyclerConfirm", UIParent)
	confirm:SetSize(320, 116)
	confirm:SetPoint("TOP", UIParent, "TOP", 0, -135)
	confirm:SetFrameStrata("DIALOG")
	confirm:SetToplevel(true)
	confirm:EnableMouse(true)
	local look = StaticPopup1 and StaticPopup1.GetBackdrop and StaticPopup1:GetBackdrop()
	confirm:SetBackdrop(look or {
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true, tileSize = 32, edgeSize = 32,
		insets = { left = 11, right = 12, top = 12, bottom = 11 },
	})
	confirm:Hide()
	tinsert(UISpecialFrames, "GemRecyclerConfirm")   -- Esc closes it (it is always closed during combat)

	confirm.gemText = confirm:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	confirm.gemText:SetPoint("TOP", 0, -18)
	confirm.text = confirm:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	confirm.text:SetPoint("TOP", confirm.gemText, "BOTTOM", 0, -6)
	confirm.text:SetWidth(280)
	confirm.text:SetText("This is an uncraftable prismatic gem, are you sure you want to recycle it?")

	local yes = CreateFrame("Button", "GemRecyclerConfirmYes", confirm, "SecureActionButtonTemplate,UIPanelButtonTemplate")
	yes:SetSize(128, 21)
	yes:SetPoint("BOTTOMRIGHT", confirm, "BOTTOM", -6, 16)
	yes:SetText("Recycle")
	yes:RegisterForClicks("LeftButtonUp")
	yes:SetAttribute("type", "macro")
	yes:SetScript("PreClick", function(self)
		self:SetAttribute("macrotext", nil)
		if InCombatLockdown() then return end
		ScanBags()
		local g = confirm.gemId and FindGem(confirm.gemId)
		local spot = g and g.slots[1]
		local ok, why = CanCastNow()
		if not spot then
			SetStatus("That gem is no longer in your bags.", 1, 0.5, 0)
		elseif not ok then
			SetStatus(why, 1, 0.5, 0)
		else
			self:SetAttribute("macrotext", "/cast " .. SpellName() .. "\n/use " .. spot.bag .. " " .. spot.slot)
			SetStatus("Recycling " .. g.name .. "...", 0.4, 1, 0.4)
		end
	end)
	yes:SetScript("PostClick", function(self)
		if InCombatLockdown() then return end
		self:SetAttribute("macrotext", nil)
		confirm:Hide()
	end)

	local no = CreateFrame("Button", nil, confirm, "UIPanelButtonTemplate")
	no:SetSize(128, 21)
	no:SetPoint("BOTTOMLEFT", confirm, "BOTTOM", 6, 16)
	no:SetText(CANCEL)
	no:SetScript("OnClick", function()
		if not InCombatLockdown() then confirm:Hide() end
	end)

	confirm:SetScript("OnHide", function() confirm.gemId = nil end)
end

local function AskToRecycle(g)
	if InCombatLockdown() then return end
	if not confirm then CreateConfirm() end
	confirm.gemId = g.id
	confirm.gemText:SetText(g.link or g.name)
	confirm:SetHeight(76 + confirm.text:GetHeight() + confirm.gemText:GetHeight())
	confirm:Show()
	PlaySound("igMainMenuOpen")
end

local function HideConfirm()
	if confirm and confirm:IsShown() and not InCombatLockdown() then confirm:Hide() end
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
	if needConfirm then
		AskToRecycle(g)   -- the popup's own Recycle button does the recycling
		return
	end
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

function FindGem(id)   -- local, declared above the confirmation popup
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
	if g.new > 0 then
		GameTooltip:AddLine(g.new .. " picked up in the last hour.", 0.3, 1, 0.3)
	end
	if g.state == "favourite" then
		GameTooltip:AddLine("Favourite: never recycled.", 1, 0.82, 0)
		GameTooltip:AddLine("Alt + right-click it in your bags to unmark it.", 0.6, 0.8, 1)
		GameTooltip:Show()
		return
	end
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
	if g and g.state == "favourite" then
		SetStatus(g.name .. " is a favourite. Alt + right-click it in your bags to unmark it.", 1, 0.5, 0)
		return
	end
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

	-- Gear Forge Extended's favourite banner, small, in the icon's top-left corner
	b.banner = b:CreateTexture(nil, "OVERLAY")
	b.banner:SetTexture(FAVOURITE_BANNER)
	b.banner:SetSize(7, 13)
	b.banner:SetPoint("TOPLEFT", b.icon, "TOPLEFT", 1, 1)
	b.banner:Hide()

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
	favourite   = { "Favourite",   1, 0.82, 0 },
}

function Update()
	if not frame or not frame:IsShown() then return end
	local offset = FauxScrollFrame_GetOffset(scrollFrame)
	local shown = math.min(NUM_ROWS, math.floor(scrollFrame:GetHeight() / ROW_H))
	FauxScrollFrame_Update(scrollFrame, #gems, shown, ROW_H)
	for i = 1, NUM_ROWS do
		local row, g = rows[i], i <= shown and gems[offset + i] or nil
		if g then
			row.gemId = g.id
			row.icon:SetTexture(g.icon)
			local text = g.count > 1 and (g.name .. " x" .. g.count) or g.name
			if g.new > 0 then
				text = text .. " |cff33ff99(" .. (g.count > 1 and (g.new .. " new") or "new") .. ")|r"
			end
			row.name:SetText(text)
			if g.state == "favourite" then row.banner:Show() else row.banner:Hide() end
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
	nextButton:SetText(safe > 0 and ("Recycle Next (" .. safe .. ")")
		or (db.newOnly and "No new gems to recycle" or "Nothing to recycle"))
	newOnlyCheck:SetChecked(db.newOnly and true or false)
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

-- The window's look: built from HoT's own Jewelcrafting window art (the four UI-ClassTrainer / UI-TradeSkill
-- pieces HoT reskinned), so the two windows match: the same metal frame, title band, X box, stone header,
-- dark inner panel and bottom slot. Measured from the art itself (13 Dec 2026). In that art (384 x 512 as one
-- picture) the window runs from row 13 to row 440 and its right edge is column 349.
-- The panel shows rows 13..440 at 1:1. Across, it shows the right end of the art (columns 300..350: right
-- border and X box), the same strip mirrored on the left (where the ? button sits in the mirrored box), and
-- columns 76..276 in between (to the right of HoT's portrait circle).
local ART = {
	TL = { "Interface\\ClassTrainerFrame\\UI-ClassTrainer-TopLeft", 256 },
	TR = { "Interface\\ClassTrainerFrame\\UI-ClassTrainer-TopRight", 128 },
	BL = { "Interface\\TradeSkillFrame\\UI-TradeSkill-BotLeft", 256 },
	BR = { "Interface\\ClassTrainerFrame\\UI-ClassTrainer-BotRight", 128 },
}
local ART_TOP, ART_BOTTOM = 13, 440       -- rows of the art the panel shows
local CAP_FROM, CAP_W = 300, 50           -- right-end strip (art columns 300..350), mirrored for the left end
local MID_FROM, MID_W = 76, 200           -- middle columns 76..276
local SLOT_ROW = 409                      -- the bottom slot row starts here; its middle is one stretched slot
local SLOT_L, SLOT_R = 200, 248           -- plain part of a slot in the bottom-left art
local PANEL_W, PANEL_H = CAP_W + MID_W + CAP_W, ART_BOTTOM - ART_TOP

-- Draws art rectangle [x0,x1) x [y0,y1) (whole-picture pixels, one art piece only) at panel x,y with size w,h.
local function Piece(f, key, x0, y0, x1, y1, x, y, w, h, mirror)
	local art = ART[key]
	local ox = (key == "TR" or key == "BR") and 256 or 0
	local oy = (key == "BL" or key == "BR") and 256 or 0
	local l, r = (x0 - ox) / art[2], (x1 - ox) / art[2]
	local t, b = (y0 - oy) / 256, (y1 - oy) / 256
	local tex = f:CreateTexture(nil, "BACKGROUND")
	tex:SetTexture(art[1])
	if mirror then tex:SetTexCoord(r, l, t, b) else tex:SetTexCoord(l, r, t, b) end
	tex:SetSize(w, h)
	tex:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
	return tex
end

local function SkinLikeHoT(f)
	local function Rows(top, bottom, topKey, botKey)
		-- one horizontal band of the panel, art rows [top, bottom) from the given top or bottom pieces
		local key = top < 256 and topKey or botKey
		local y, h = top - ART_TOP, bottom - top
		local capKey = top < 256 and "TR" or "BR"
		Piece(f, capKey, CAP_FROM, top, CAP_FROM + CAP_W, bottom, 0, y, CAP_W, h, true)                  -- left end
		Piece(f, key, MID_FROM, top, 256, bottom, CAP_W, y, 256 - MID_FROM, h)                           -- middle
		Piece(f, capKey, 256, top, MID_FROM + MID_W, bottom, CAP_W + 256 - MID_FROM, y, MID_FROM + MID_W - 256, h)
		Piece(f, capKey, CAP_FROM, top, CAP_FROM + CAP_W, bottom, CAP_W + MID_W, y, CAP_W, h)            -- right end
	end
	-- Title band and stone header: HoT's art is shaded across its width, so joining strips from different
	-- columns shows seams there. These rows use one continuous stretch of the art (columns 76..`edge`), with
	-- only the end piece (X box / border, mirrored on the left) kept 1:1.
	local function Smooth(top, bottom, edge)
		local y, h, endW = top - ART_TOP, bottom - top, 350 - edge
		local k = (PANEL_W - 2 * endW) / (edge - MID_FROM)
		Piece(f, "TR", edge, top, 350, bottom, 0, y, endW, h, true)
		Piece(f, "TL", MID_FROM, top, 256, bottom, endW, y, (256 - MID_FROM) * k, h)
		Piece(f, "TR", 256, top, edge, bottom, endW + (256 - MID_FROM) * k, y, (edge - 256) * k, h)
		Piece(f, "TR", edge, top, 350, bottom, PANEL_W - endW, y, endW, h)
	end
	Smooth(ART_TOP, 34, 318)     -- title band: ends keep the band's rounded end and the X box
	Smooth(34, 110, 338)         -- stone header and the top of the dark panel: ends keep just the border
	Rows(110, 256, "TL", "BL")
	Rows(256, SLOT_ROW, "TL", "BL")
	-- bottom slot row: both ends 1:1, the middle one long slot
	local y, h = SLOT_ROW - ART_TOP, ART_BOTTOM - SLOT_ROW
	Piece(f, "BR", CAP_FROM, SLOT_ROW, CAP_FROM + CAP_W, ART_BOTTOM, 0, y, CAP_W, h, true)
	Piece(f, "BL", SLOT_L, SLOT_ROW, SLOT_R, ART_BOTTOM, CAP_W, y, MID_W, h)
	Piece(f, "BR", CAP_FROM, SLOT_ROW, CAP_FROM + CAP_W, ART_BOTTOM, CAP_W + MID_W, y, CAP_W, h)
end

local function CreateUI()
	frame = CreateFrame("Frame", "GemRecyclerFrame", UIParent)
	frame:SetSize(PANEL_W, PANEL_H)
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
	SkinLikeHoT(frame)
	frame:Hide()
	-- Not in UISpecialFrames: Esc would try to hide its secure buttons in combat and get blocked.

	local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	title:SetPoint("TOP", 0, -5)        -- in the title band
	title:SetText("Gem Recycler")

	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 5, 5)   -- in the X box, placed as HoT places the Jewelcrafting window's X
	close:SetScript("OnClick", function()
		if InCombatLockdown() then return end
		if docked then db.dockHidden = true end   -- stay closed next time Jewelcrafting opens
		frame:Hide()
	end)

	nextButton = CreateFrame("Button", "GemRecyclerNextButton", frame, "SecureActionButtonTemplate,UIPanelButtonTemplate")
	nextButton:SetSize(200, 30)
	nextButton:SetPoint("TOP", 12, -28)   -- in the stone header under the title band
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
		GameTooltip:AddLine("Gems you can't craft, kept gems and favourites are skipped.", 1, 1, 1, true)
		if db.newOnly then
			GameTooltip:AddLine("Only new gems: just the ones picked up in the last hour.", 0.3, 1, 0.3, true)
		end
		GameTooltip:AddLine("Set a key: Key Bindings > Gem Recycler.", 0.6, 0.8, 1, true)
		GameTooltip:Show()
	end)
	nextButton:SetScript("OnLeave", GameTooltip_Hide)

	shardText = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	shardText:SetPoint("TOP", 0, -64)

	statusText = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	statusText:SetPoint("TOPLEFT", 20, -90)    -- dark inner panel from here down
	statusText:SetPoint("TOPRIGHT", -20, -90)
	statusText:SetHeight(26)
	statusText:SetJustifyV("TOP")

	scrollFrame = CreateFrame("ScrollFrame", "GemRecyclerScroll", frame, "FauxScrollFrameTemplate")
	scrollFrame:SetPoint("TOPLEFT", 18, -118)
	scrollFrame:SetPoint("BOTTOMRIGHT", -38, 78)
	scrollFrame:SetScript("OnVerticalScroll", function(self, value)
		FauxScrollFrame_OnVerticalScroll(self, value, ROW_H, Update)
	end)
	for i = 1, NUM_ROWS do
		rows[i] = CreateRow(frame, i)
	end

	hintText = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")

	local help = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	help:SetPoint("BOTTOM", 0, 15)   -- in the bottom slot
	help:SetText("Right-click a gem to keep it")
	hintText:SetPoint("BOTTOMLEFT", 20, 38)
	hintText:SetPoint("BOTTOMRIGHT", -20, 38)

	-- "Only new gems": Recycle Next takes only gems picked up in the last hour (New.lua)
	newOnlyCheck = CreateFrame("CheckButton", "GemRecyclerNewOnly", frame, "UICheckButtonTemplate")
	newOnlyCheck:SetSize(24, 24)
	newOnlyCheck:SetPoint("BOTTOMLEFT", 16, 50)
	_G["GemRecyclerNewOnlyText"]:SetText("Only new gems (picked up in the last hour)")
	_G["GemRecyclerNewOnlyText"]:SetFontObject("GameFontHighlightSmall")
	newOnlyCheck:SetScript("OnClick", function(self)
		db.newOnly = self:GetChecked() and true or nil
		ScanBags()
		Update()
	end)
	newOnlyCheck:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Only new gems")
		GameTooltip:AddLine("Recycle Next takes only gems you looted, bought, crafted or got by mail or trade in the last hour.", 1, 1, 1, true)
		GameTooltip:AddLine("Gems from the bank or out of a socket don't count as new.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	newOnlyCheck:SetScript("OnLeave", GameTooltip_Hide)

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
	frame:SetHeight(PANEL_H)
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
	-- same art rows as the Jewelcrafting window, so top and bottom edges line up
	frame:SetHeight(PANEL_H)
	frame:Show()
	Update()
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
ns.RequestUpdate = RequestUpdate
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
		db.newGems = db.newGems or {}
		ns.db = db
		ns.ShardCount = function() return CurrencyShards() + (db.shardId and GetItemCount(db.shardId) or 0) end
		CreateUI()
		PlaceFree()
		-- Favourites.lua tells us when a favourite is marked or unmarked (keeping anyone else's callback)
		local gfe = _G.GearForgeExtended
		if gfe then
			local theirs = gfe.OnFavouritesChanged
			gfe.OnFavouritesChanged = function(...)
				if theirs then theirs(...) end
				RequestUpdate()
			end
		end
		for _, e in ipairs({ "BAG_UPDATE", "CURRENCY_DISPLAY_UPDATE", "ITEM_LOCK_CHANGED", "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE",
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
		-- last chance to change secure attributes and hide secure frames before combat locks them
		HideConfirm()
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
