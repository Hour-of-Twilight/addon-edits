-- HoT: Hour of Twilight's account bank window (FrameXML AccountBankFrame) in TBag's look: TBag's backdrop in the
-- bank window's colours instead of the guild bank art, and slots like TBag's (dark, thin quality border, tight).
-- TBag has no guild bank window of its own, so HoT's window and all its behaviour stay as they are.

local TBag = TBag
if not (TBag and AccountBankFrame and AccountBank_GetCurrentTab) then return end

local COLUMNS = ACCOUNT_BANK_COLUMNS or 7
local SLOTS = ACCOUNT_BANK_SLOTS_PER_COLUMN or 14

local frame = AccountBankFrame
local buttons = {}

-- the guild bank art goes; a TBag backdrop takes its place
for _, name in ipairs({"AccountBankFrameLeft", "AccountBankFrameRight", "AccountBankTabTitleBackground",
	"AccountBankTabTitleBackgroundLeft", "AccountBankTabTitleBackgroundRight"}) do
	_G[name]:SetTexture(nil)
end

local bg = CreateFrame("Frame", nil, frame)
bg:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -8)
bg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 8)
bg:SetFrameLevel(math.max(frame:GetFrameLevel() - 1, 0))
bg:SetBackdrop({
	bgFile = [[Interface\Tooltips\UI-Tooltip-Background]],
	edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
	tile = true, tileSize = 4, edgeSize = 4,
	insets = {left = 2, right = 2, top = 2, bottom = 2},
})

-- the tabs keep their buttons, not the guild bank tab art behind them
for i = 1, ACCOUNT_BANK_TAB_BUTTONS or 6 do
	for _, region in ipairs({_G["AccountBankTab"..i]:GetRegions()}) do
		if region:IsObjectType("Texture") then region:SetTexture(nil) end
	end
end

-- like TBag's windows: a free window you can drag (position kept by the client), not a Blizzard UI panel;
-- Escape still closes it
UIPanelWindows.AccountBankFrame = nil
tinsert(UISpecialFrames, "AccountBankFrame")
frame:SetMovable(true)
frame:SetClampedToScreen(true)
frame:RegisterForDrag("LeftButton")
frame:SetScript("OnDragStart", function(f) f:StartMoving() end)
frame:SetScript("OnDragStop", function(f)
	f:StopMovingOrSizing()
	f:SetUserPlaced(true)
end)

-- tabs inside the border, where TBag's windows keep their bag buttons: one row in the bottom left corner,
-- growing right as tabs are bought
local function LayoutTabs()
	local prev
	for i = 1, ACCOUNT_BANK_TAB_BUTTONS or 6 do
		local tab = _G["AccountBankTab"..i]
		if tab:IsShown() then
			tab:ClearAllPoints()
			if prev then
				tab:SetPoint("BOTTOMLEFT", prev, "BOTTOMRIGHT", 0, 0)
			else
				tab:SetPoint("BOTTOMLEFT", bg, "BOTTOMLEFT", 8, 2) -- its button sits 2 in and 8 up: 10 from the edges
			end
			prev = tab
		end
	end
end
hooksecurefunc("AccountBankFrame_UpdateTabs", LayoutTabs)

-- currencies in the bottom right, as in TBag's windows: the same row, anchored from its right end
AccountBankTabCurrencyCount:ClearAllPoints()
AccountBankTabCurrencyCount:SetPoint("RIGHT", bg, "BOTTOMRIGHT", -12, 27) -- level with the middle of the tabs
AccountBankTabCurrencyIcon:ClearAllPoints()
AccountBankTabCurrencyIcon:SetPoint("RIGHT", AccountBankTabCurrencyCount, "LEFT", -4, 0)
AccountBankTabCurrencyLabel:ClearAllPoints()
AccountBankTabCurrencyLabel:SetPoint("RIGHT", AccountBankTabCurrencyIcon, "LEFT", -5, 0)
AccountBankCurrencyCount:ClearAllPoints()
AccountBankCurrencyCount:SetPoint("RIGHT", AccountBankTabCurrencyLabel, "LEFT", -24, 0)
AccountBankCurrencyIcon:ClearAllPoints()
AccountBankCurrencyIcon:SetPoint("RIGHT", AccountBankCurrencyCount, "LEFT", -4, 0)
AccountBankCurrencyLabel:ClearAllPoints()
AccountBankCurrencyLabel:SetPoint("RIGHT", AccountBankCurrencyIcon, "LEFT", -5, 0)

AccountBankCloseButton:ClearAllPoints()
AccountBankCloseButton:SetPoint("TOPRIGHT", bg, "TOPRIGHT", 2, 2)

-- slots like TBag's: a dark square with a thin border, tinted by item quality, and 3 apart (HoT's are the guild
-- bank's beveled slots, 7 apart); sections 8 apart
local GAP, SECTION_GAP = 3, 8
local EDGE = {edgeFile = [[Interface\Buttons\WHITE8X8]], edgeSize = 2}

for column = 1, COLUMNS do
	local name = "AccountBankColumn"..column
	local columnFrame = _G[name]
	_G[name.."Background"]:SetTexture(nil)

	for i = 1, SLOTS do
		local button = _G[name.."Button"..i]
		local normal = button:GetNormalTexture()
		if normal then normal:SetTexture(nil) end

		local fill = button:CreateTexture(nil, "BACKGROUND")
		fill:SetAllPoints(button)
		fill:SetTexture(0.05, 0.05, 0.05, 0.85)

		local edge = CreateFrame("Frame", nil, button)
		edge:SetPoint("TOPLEFT", button, "TOPLEFT", -1, 1)
		edge:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 1, -1)
		edge:SetBackdrop(EDGE)
		button.tbagEdge = edge
		buttons[button:GetID()] = button

		if i == SLOTS / 2 + 1 then
			button:SetPoint("TOPLEFT", _G[name.."Button1"], "TOPRIGHT", GAP, 0)
		elseif i > 1 then
			button:SetPoint("TOPLEFT", _G[name.."Button"..(i - 1)], "BOTTOMLEFT", 0, -GAP)
		end
	end

	-- the next section starts SECTION_GAP after this one's slots (columns are 100 wide; slots start 7 in)
	if column > 1 then
		local width = 2 * _G[name.."Button1"]:GetWidth() + GAP
		columnFrame:SetPoint("TOPLEFT", _G["AccountBankColumn"..(column - 1)], "TOPRIGHT", width + SECTION_GAP - 100, 0)
	end

	-- the lock covers the whole column, padding included; fit it to the section's slots
	local lock = _G[name.."Lock"]
	lock:ClearAllPoints()
	lock:SetPoint("TOPLEFT", _G[name.."Button1"], "TOPLEFT", -1, 1)
	lock:SetPoint("BOTTOMRIGHT", _G[name.."Button"..SLOTS], "BOTTOMRIGHT", 1, -1)
end

-- size the window to the tighter grid: slots from 37 in and 73 down, 10 below them for the tab row
do
	local size = AccountBankColumn1Button1:GetWidth()
	local rows = SLOTS / 2
	local sectionWidth = 2 * size + GAP
	frame:SetWidth(37 + COLUMNS * sectionWidth + (COLUMNS - 1) * SECTION_GAP + 22)
	frame:SetHeight(73 + rows * size + (rows - 1) * GAP + 10 + 52)
end

local function Settings()
	return TBnkFrame and TBnkFrame.cfg
end

-- border colours as in TBag's slots: the item's quality, else dark grey
local function Tint(button, quality)
	if quality then
		local r, g, b = GetItemQualityColor(quality)
		button.tbagEdge:SetBackdropBorderColor(r, g, b, 1)
	else
		button.tbagEdge:SetBackdropBorderColor(0.2, 0.2, 0.2, 1)
	end
end

hooksecurefunc("AccountBankFrame_UpdateSlots", function()
	local cfg = Settings()
	local rarity = not cfg or cfg.show_rarity_color == 1
	local tab = AccountBank_GetCurrentTab()
	for slot, button in pairs(buttons) do
		local _, _, link = GetAccountBankItemInfo(tab, slot)
		local quality = rarity and link and select(3, GetItemInfo(link)) or nil
		Tint(button, quality)
	end
end)

frame:HookScript("OnShow", function()
	local cfg = Settings()
	if cfg then
		TBag:ColorFrame(cfg, bg, TBag.MAIN_BAR)
	else
		bg:SetBackdropColor(0, 0, 0, 0.8)
		bg:SetBackdropBorderColor(1, 1, 1, 0.8)
	end
end)
