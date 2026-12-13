-- Gem Recycler: info popup (what the addon does, commands, where to report bugs).
-- Opens from the ? button on the recycler panel, with /grc info, and once by itself the first time a
-- character opens the recycler.
local ADDON, ns = ...

local DISCORD = "wulu01"
local WIDTH = 460
local PAD = 24                  -- left and right margin
local BULLET_W = 14             -- room for the bullet; wrapped lines line up after it
local COMMAND_W = 110           -- width of the command column
local GOLD, BLUE = "|cffffd100", "|cff66bbff"

-- { title, kind, lines }: kind "list" = bullet points, "commands" = { command, description } pairs
local SECTIONS = {
	{ "Recycling", "list", {
		"Click " .. GOLD .. "Recycle Next|r (or press its key) to recycle one gem. Each click casts Recycle Item on the next gem in your bags.",
		"Set the key in Key Bindings > Gem Recycler.",
		"Right-click a gem in the list to keep it. Kept gems are never recycled.",
		"Prismatic gems (the ones you cannot craft) ask for confirmation in a popup first, so you don't lose one by accident.",
		"Tick " .. GOLD .. "Only new gems|r to recycle only gems you picked up in the last hour. They show (new) in the list.",
		"Gems you mark as favourites (Alt + right-click in your bags) show a banner and are never recycled.",
	} },
	{ "Jewelcrafting window", "list", {
		"The recycler docks beside the Jewelcrafting window. If you close it, click the gem button on the window's edge to bring it back.",
		"The window is bigger and shows 19 recipes at a time.",
		BLUE .. "Socketed|r and xN mark the gems you already have.",
		"Hover over a recipe to see the gem's tooltip.",
		"The bottom bar shows your Raw Gems, Shards and discovered gems. Hover over it for details.",
	} },
	{ "Commands", "commands", {
		{ "/grc", "Show or hide the recycler." },
		{ "/grc info", "Show this window." },
		{ "/grc reset", "Forget which gems are craftable. Open Jewelcrafting to learn them again." },
	} },
	{ "Bugs and ideas", "text", {
		"Found a bug or have an idea? Send a message on Discord to:",
	} },
}

local info

local function NewText(font, width, color)
	local fs = info:CreateFontString(nil, "ARTWORK", font)
	fs:SetWidth(width)
	fs:SetJustifyH("LEFT")
	fs:SetJustifyV("TOP")
	if color then fs:SetTextColor(unpack(color)) end
	return fs
end

local function CreateInfo()
	info = CreateFrame("Frame", "GemRecyclerInfoFrame", UIParent)
	info:SetWidth(WIDTH)
	info:SetPoint("CENTER", 0, 60)
	info:SetFrameStrata("FULLSCREEN_DIALOG")
	info:SetToplevel(true)
	info:SetClampedToScreen(true)
	info:SetMovable(true)
	info:EnableMouse(true)
	info:RegisterForDrag("LeftButton")
	info:SetScript("OnDragStart", info.StartMoving)
	info:SetScript("OnDragStop", info.StopMovingOrSizing)
	info:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true, tileSize = 32, edgeSize = 32,
		insets = { left = 11, right = 12, top = 12, bottom = 11 },
	})
	info:Hide()
	tinsert(UISpecialFrames, "GemRecyclerInfoFrame")   -- Esc closes it (nothing secure in here)

	local title = info:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOP", 0, -18)
	local version = GetAddOnMetadata(ADDON, "Version")
	title:SetText("Gem Recycler" .. (version and ("  |cff808080(CraftingQoL " .. version .. ")|r") or ""))

	local close = CreateFrame("Button", nil, info, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -6, -6)

	-- every line is its own font string so wrapped text stays aligned; positions are set in Layout
	local items = {}   -- { region, x, gapAbove }
	local textW = WIDTH - 2 * PAD
	for s, section in ipairs(SECTIONS) do
		local head = NewText("GameFontNormal", textW)
		head:SetText(section[1])
		items[#items + 1] = { head, 0, s == 1 and 0 or 14 }
		for _, line in ipairs(section[3]) do
			if section[2] == "list" then
				local dot = NewText("GameFontHighlight", BULLET_W, { 1, 0.82, 0 })
				dot:SetText("-")
				local text = NewText("GameFontHighlight", textW - BULLET_W)
				text:SetText(line)
				items[#items + 1] = { dot, 0, 5, text }
				items[#items + 1] = { text, BULLET_W, nil }   -- same row as the bullet
			elseif section[2] == "commands" then
				local cmd = NewText("GameFontNormal", COMMAND_W)
				cmd:SetText(line[1])
				local text = NewText("GameFontHighlight", textW - COMMAND_W)
				text:SetText(line[2])
				items[#items + 1] = { cmd, 0, 5, text }
				items[#items + 1] = { text, COMMAND_W, nil }
			else
				local text = NewText("GameFontHighlight", textW)
				text:SetText(line)
				items[#items + 1] = { text, 0, 5 }
			end
		end
	end

	-- the Discord name in a box, so it can be selected and copied (Ctrl+C)
	local box = CreateFrame("EditBox", "GemRecyclerInfoDiscord", info, "InputBoxTemplate")
	box:SetSize(160, 22)
	box:SetAutoFocus(false)
	box:SetFontObject("GameFontHighlight")
	box:SetText(DISCORD)
	box:SetScript("OnTextChanged", function(self) if self:GetText() ~= DISCORD then self:SetText(DISCORD) end end)
	box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	local hint = info:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	hint:SetPoint("LEFT", box, "RIGHT", 10, 0)
	hint:SetText("Click it, then press Ctrl+C to copy.")

	local note = NewText("GameFontDisableSmall", textW)
	note:SetText("Gem Recycler (part of CraftingQoL) is a player-made addon, not an official Hour of Twilight addon.")

	local ok = CreateFrame("Button", nil, info, "UIPanelButtonTemplate")
	ok:SetSize(100, 24)
	ok:SetPoint("BOTTOM", 0, 20)
	ok:SetText(OKAY or "Okay")
	ok:SetScript("OnClick", function() info:Hide() end)

	-- lay everything out top to bottom (heights are only reliable once the frame is shown)
	info:SetScript("OnShow", function(self)
		local y = -48
		for _, item in ipairs(items) do
			local region, x, gap, rowMate = item[1], item[2], item[3], item[4]
			if gap then
				y = y - gap
				region:SetPoint("TOPLEFT", PAD + x, y)
				local h = region:GetStringHeight()
				if rowMate then h = math.max(h, rowMate:GetStringHeight()) end
				items.lastY, items.lastH = y, h
				y = y - h
			else
				region:SetPoint("TOPLEFT", PAD + x, items.lastY)
			end
		end
		box:SetPoint("TOPLEFT", PAD + 6, y - 6)
		y = y - 6 - 22
		note:SetPoint("TOPLEFT", PAD, y - 12)
		y = y - 12 - note:GetStringHeight()
		self:SetHeight(-y + 20 + 24 + 16)
	end)
end

function ns.ShowInfo()
	if not info then CreateInfo() end
	if info:IsShown() then info:Hide() else info:Show() end
end

-- the ? button on the recycler panel, and the first-time popup
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
	local panel = GemRecyclerFrame
	if not panel then return end
	local help = CreateFrame("Button", "GemRecyclerInfoButton", panel, "UIPanelButtonTemplate")
	help:SetSize(18, 18)
	help:SetPoint("CENTER", panel, "TOPLEFT", 13, -11)   -- in the left box of the title band (the X box, mirrored)
	help:SetText("?")
	help:SetScript("OnClick", ns.ShowInfo)
	help:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("About Gem Recycler")
		GameTooltip:AddLine("How it works and where to report bugs.", 1, 1, 1)
		GameTooltip:Show()
	end)
	help:SetScript("OnLeave", function() GameTooltip:Hide() end)

	panel:HookScript("OnShow", function()
		local db = ns.db
		if db and not db.infoSeen then
			db.infoSeen = true
			if not (info and info:IsShown()) then ns.ShowInfo() end
		end
	end)
end)
