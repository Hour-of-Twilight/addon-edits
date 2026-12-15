-- HoT: Hour of Twilight's account bank window (FrameXML AccountBankFrame) in TBag's look: TBag's backdrop in the
-- bank window's colours instead of the guild bank art, and slots built the way TBag builds its own.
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

-- tabs inside the border, where TBag's windows keep their bag buttons: a row under the slots, each tab under a
-- slot column and sized like the slots (tab N under column N, counting across sections)
local Sizes
local function LayoutTabs()
	local size, _, bkgrSize = Sizes()
	for i = 1, ACCOUNT_BANK_TAB_BUTTONS or 6 do
		local tab = _G["AccountBankTab"..i]
		local button = _G["AccountBankTab"..i.."Button"]
		local section, right = math.ceil(i / 2), (i % 2 == 0)
		-- the bottom slot of that column: Button7 (left half) or Button14 (right half)
		local slot = _G["AccountBankColumn"..section.."Button"..(right and SLOTS or SLOTS / 2)]
		button:SetWidth(size)
		button:SetHeight(size)
		local normal = _G[button:GetName().."NormalTexture"]
		if normal then
			normal:SetWidth(bkgrSize)
			normal:SetHeight(bkgrSize)
		end
		tab:ClearAllPoints()
		tab:SetPoint("TOPLEFT", slot, "BOTTOMLEFT", -2, -12 + 8) -- the tab's button sits 2 in and 8 down
	end
end
hooksecurefunc("AccountBankFrame_UpdateTabs", LayoutTabs)

-- currencies in the bottom right, as in TBag's windows: the same row, anchored from its right end
AccountBankTabCurrencyCount:ClearAllPoints()
AccountBankTabCurrencyCount:SetPoint("RIGHT", bg, "BOTTOMRIGHT", -10, 27) -- level with the middle of the tabs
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

-- slots built like TBag's bank slots (Bank:CalcButtonSize, TBag:AssignButtonsToFrame): each gets TBag's
-- background texture (TBag_ButtonBkgrTemplate) and keeps its slot border, both sized to TBag's numbers, and
-- TBag:SetRarityColor colours them. Sizes follow the TBag bank window's button size setting.
local SECTION_GAP = 8
local PAD = 10 -- between the border and the slots, tabs and currencies on every side
local BG_LEFT, BG_RIGHT = 12, 6 -- the backdrop's inset in HoT's window

for column = 1, COLUMNS do
	local name = "AccountBankColumn"..column
	_G[name.."Background"]:SetTexture(nil)
	for i = 1, SLOTS do
		local button = _G[name.."Button"..i]
		button:CreateTexture(button:GetName().."_bkgr", nil, "TBag_ButtonBkgrTemplate")
		buttons[button:GetID()] = button
	end
end

function Sizes()
	local bank = TBnkFrame
	local size = bank and bank.BF_WIDTH or 34
	local pad = bank and bank.BF_X_PAD or 1
	local bkgr = bank and bank.BGF_WIDTH or TBag:MakeEven(size * 1.6 + pad * 2, size)
	return size, pad, bkgr
end

local function Layout()
	local size, pad, bkgrSize = Sizes()
	local step = size + pad * 2 -- TBag's BF_PADWIDTH

	for column = 1, COLUMNS do
		local name = "AccountBankColumn"..column
		for i = 1, SLOTS do
			local button = _G[name.."Button"..i]
			button:SetWidth(size)
			button:SetHeight(size)
			local bkgr = _G[button:GetName().."_bkgr"]
			bkgr:ClearAllPoints()
			bkgr:SetPoint("TOPLEFT", button, "TOPLEFT", -pad, pad)
			bkgr:SetWidth(bkgrSize)
			bkgr:SetHeight(bkgrSize)
			local normal = _G[button:GetName().."NormalTexture"]
			if normal then
				normal:SetWidth(bkgrSize)
				normal:SetHeight(bkgrSize)
			end

			if i == SLOTS / 2 + 1 then
				button:SetPoint("TOPLEFT", _G[name.."Button1"], "TOPLEFT", step, 0)
			elseif i > 1 then
				button:SetPoint("TOPLEFT", _G[name.."Button"..(i - 1)], "TOPLEFT", 0, -step)
			end
		end

		-- the next section starts SECTION_GAP after this one's slots (columns are 100 wide; slots start 7 in)
		if column > 1 then
			_G[name]:SetPoint("TOPLEFT", _G["AccountBankColumn"..(column - 1)], "TOPRIGHT", step * 2 + SECTION_GAP - 100, 0)
		end

		-- the lock covers the whole column, padding included; fit it to the section's slots
		local lock = _G[name.."Lock"]
		lock:ClearAllPoints()
		lock:SetPoint("TOPLEFT", _G[name.."Button1"], "TOPLEFT", -pad, pad)
		lock:SetPoint("BOTTOMRIGHT", _G[name.."Button"..SLOTS], "BOTTOMRIGHT", pad, -pad)
	end

	-- the window fits the grid, PAD from the border; the first slot sits 7 in from its column
	AccountBankColumn1:SetPoint("TOPLEFT", frame, "TOPLEFT", BG_LEFT + PAD - 7, -70)
	local rows = SLOTS / 2
	local gridWidth = (COLUMNS - 1) * (step * 2 + SECTION_GAP) + step + size
	frame:SetWidth(BG_LEFT + PAD + gridWidth + PAD + BG_RIGHT)
	frame:SetHeight(73 + rows * step + 10 + 52)
end
Layout()
LayoutTabs()

local function Settings()
	return TBnkFrame and TBnkFrame.cfg
end

hooksecurefunc("AccountBankFrame_UpdateSlots", function()
	local cfg = Settings()
	local rarity = not cfg or cfg.show_rarity_color == 1
	local tab = AccountBank_GetCurrentTab()
	for slot, button in pairs(buttons) do
		local _, _, link = GetAccountBankItemInfo(tab, slot)
		local quality = rarity and link and select(3, GetItemInfo(link)) or nil
		TBag:SetRarityColor(quality, button:GetName())
	end
end)

frame:HookScript("OnShow", function()
	Layout() -- TBag's button size may have changed
	LayoutTabs()
	local cfg = Settings()
	if cfg then
		TBag:ColorFrame(cfg, bg, TBag.MAIN_BAR)
	else
		bg:SetBackdropColor(0, 0, 0, 0.8)
		bg:SetBackdropBorderColor(1, 1, 1, 0.8)
	end
end)
