local E, L, V, P, G = unpack(select(2, ...)) --Import: Engine, Locales, PrivateDB, ProfileDB, GlobalDB
local S = E:GetModule("Skins")

-- HoT: Hour of Twilight's account bank (FrameXML AccountBankFrame), laid out like the guild bank; skinned to match it

--Lua functions
local _G = _G
local unpack = unpack
--WoW API / Variables
local GetItemInfo = GetItemInfo
local GetItemQualityColor = GetItemQualityColor

S:AddCallback("Skin_HoT_AccountBank", function()
	if not AccountBankFrame then return end
	if not E.private.skins.blizzard.enable or not E.private.skins.blizzard.abank then return end

	local COLUMNS = ACCOUNT_BANK_COLUMNS or 7
	local SLOTS = ACCOUNT_BANK_SLOTS_PER_COLUMN or 14

	AccountBankFrame:Width(639)
	-- the guild bank's height leaves room for its deposit/withdraw row, which the account bank has none of:
	-- 7 rows of slots end 380 below the top, so the inset (34 above the bottom) closes right under them
	AccountBankFrame:Height(414)
	for _, name in ipairs({"AccountBankFrameLeft", "AccountBankFrameRight", "AccountBankTabTitleBackground",
		"AccountBankTabTitleBackgroundLeft", "AccountBankTabTitleBackgroundRight"}) do
		_G[name]:SetTexture(nil)
	end
	AccountBankFrame:CreateBackdrop("Transparent")
	AccountBankFrame.backdrop:Point("TOPLEFT", 11, -12)
	AccountBankFrame.backdrop:Point("BOTTOMRIGHT", 0, 8)

	S:HookScript(AccountBankFrame, "OnShow", function(self)
		S:SetUIPanelWindowInfo(self, "width", nil, 35)
		S:SetBackdropHitRect(self)
		S:Unhook(self, "OnShow")
	end)

	AccountBankFrame.inset = CreateFrame("Frame", nil, AccountBankFrame)
	AccountBankFrame.inset:SetTemplate("Default")
	AccountBankFrame.inset:Point("TOPLEFT", 19, -64)
	AccountBankFrame.inset:Point("BOTTOMRIGHT", -8, 34)
	AccountBankFrame.inset:SetFrameLevel(AccountBankFrame:GetFrameLevel())

	S:HandleCloseButton(AccountBankCloseButton, AccountBankFrame.backdrop)
	S:HandleButton(AccountBankFramePurchaseButton)

	for i = 1, ACCOUNT_BANK_TAB_BUTTONS or 6 do
		local tab = _G["AccountBankTab"..i]
		local button = _G["AccountBankTab"..i.."Button"]
		local texture = _G["AccountBankTab"..i.."ButtonIconTexture"]

		tab:StripTextures(true)

		button:StripTextures()
		button:SetTemplate()
		button:StyleButton()

		button:GetCheckedTexture():SetTexture(1, 1, 1, 0.3)
		button:GetCheckedTexture():SetInside()

		texture:SetInside()
		texture:SetTexCoord(unpack(E.TexCoords))
		texture:SetDrawLayer("ARTWORK")
	end

	local buttonMap = {}

	for column = 1, COLUMNS do
		local columnFrame = _G["AccountBankColumn"..column]
		columnFrame:StripTextures()
		S:HandleButton(_G["AccountBankColumn"..column.."LockButton"])

		for index = 1, SLOTS do
			local button = _G["AccountBankColumn"..column.."Button"..index]
			local icon = _G["AccountBankColumn"..column.."Button"..index.."IconTexture"]
			local texture = _G["AccountBankColumn"..column.."Button"..index.."NormalTexture"]
			local count = _G["AccountBankColumn"..column.."Button"..index.."Count"]

			if texture then
				texture:SetTexture(nil)
			end

			button:StyleButton()
			button:SetTemplate("Default", true)

			icon:SetInside()
			icon:SetTexCoord(unpack(E.TexCoords))
			icon:SetDrawLayer("OVERLAY")

			count:SetDrawLayer("OVERLAY")

			buttonMap[button:GetID()] = button
		end

		if column > 1 then
			columnFrame:Point("TOPLEFT", _G["AccountBankColumn"..(column - 1)], "TOPRIGHT", -14, 0)
		end
		_G["AccountBankColumn"..column.."Button8"]:Point("TOPLEFT", _G["AccountBankColumn"..column.."Button1"], "TOPRIGHT", 6, 0)

		-- the lock covers the whole (now overlapping) column; fit it to this section's slots
		local lock = _G["AccountBankColumn"..column.."Lock"]
		lock:ClearAllPoints()
		lock:Point("TOPLEFT", _G["AccountBankColumn"..column.."Button1"], "TOPLEFT", 0, 0)
		lock:Point("BOTTOMRIGHT", _G["AccountBankColumn"..column.."Button"..SLOTS], "BOTTOMRIGHT", 0, 0)
	end
	AccountBankColumn1:Point("TOPLEFT", 25, -70)

	-- quality borders, as on the skinned guild bank
	hooksecurefunc("AccountBankFrame_UpdateSlots", function()
		local tab = AccountBank_GetCurrentTab and AccountBank_GetCurrentTab() or 1
		for slot, button in pairs(buttonMap) do
			local _, _, link = GetAccountBankItemInfo(tab, slot)
			local quality = link and select(3, GetItemInfo(link))

			if quality and quality > 1 then
				button:SetBackdropBorderColor(GetItemQualityColor(quality))
			else
				button:SetBackdropBorderColor(unpack(E.media.bordercolor))
			end
		end
	end)

	-- Reposition
	AccountBankTab1:Point("TOPLEFT", AccountBankFrame, "TOPRIGHT", E.PixelMode and -3 or -1, -36)
	for i = 2, ACCOUNT_BANK_TAB_BUTTONS or 6 do
		_G["AccountBankTab"..i]:Point("TOPLEFT", _G["AccountBankTab"..(i - 1)], "BOTTOMLEFT", 0, 7)
	end

	AccountBankCurrencyLabel:Point("BOTTOMLEFT", AccountBankFrame, "BOTTOMLEFT", 22, 18)

	-- Popup (rename a tab)
	S:HandleIconSelectionFrame(AccountBankPopupFrame, ACCOUNT_BANK_ICONS_SHOWN or 16, "AccountBankPopupButton", "AccountBankPopup")
	S:SetBackdropHitRect(AccountBankPopupFrame)

	S:HandleScrollBar(AccountBankPopupScrollFrameScrollBar)

	AccountBankPopupFrame:Point("TOPLEFT", AccountBankFrame, "TOPRIGHT", 24, 0)

	local nameLable, iconLable = select(5, AccountBankPopupFrame:GetRegions())
	if nameLable and nameLable.Point then nameLable:Point("TOPLEFT", 24, -18) end
	if iconLable and iconLable.Point then iconLable:Point("TOPLEFT", 24, -60) end

	AccountBankPopupEditBox:Point("TOPLEFT", 32, -35)

	AccountBankPopupScrollFrame:CreateBackdrop("Transparent")
	AccountBankPopupScrollFrame.backdrop:Point("TOPLEFT", 91, -10)
	AccountBankPopupScrollFrame.backdrop:Point("BOTTOMRIGHT", -19, 5)
	AccountBankPopupScrollFrame:Point("TOPRIGHT", -30, -66)

	AccountBankPopupScrollFrameScrollBar:Point("TOPLEFT", AccountBankPopupScrollFrame, "TOPRIGHT", -16, -29)
	AccountBankPopupScrollFrameScrollBar:Point("BOTTOMLEFT", AccountBankPopupScrollFrame, "BOTTOMRIGHT", -16, 24)

	AccountBankPopupButton1:Point("TOPLEFT", 24, -82)

	AccountBankPopupCancelButton:Point("BOTTOMRIGHT", -28, 35)
	AccountBankPopupOkayButton:Point("RIGHT", AccountBankPopupCancelButton, "LEFT", -3, 0)
end)
