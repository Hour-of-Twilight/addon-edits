-- Item-level upgrade highlighting for clients that expose the equipment item-level APIs.
local addonName, addon = ...

local _G = _G
local GameTooltip = _G.GameTooltip
local GetItemInfo = _G.GetItemInfo
local type = _G.type

local mod = addon:NewModule('ItemUpgrade', 'AceEvent-3.0')
mod.uiName = 'Item upgrades'
mod.uiDesc = 'Highlight items that are higher level than the equipped item in their slot.'

local function IsTrackedSlot(slotId)
	local slots = _G.CharIlevelItemSlots
	if type(slots) ~= 'table' then return false end
	for _, slot in pairs(slots) do
		if slot == slotId then return true end
	end
	return false
end

local function GetUpgradeInfo(link)
	if not link
	or type(_G.ConvertEquipSlotStringToNumericId) ~= 'function'
	or type(_G.GetMaxItemLevelForSlot) ~= 'function'
	or type(_G.GetCurrentItemLevelForSlot) ~= 'function' then
		return
	end

	local _, actualLink, _, itemLevel, _, _, _, _, equipLoc = GetItemInfo(link)
	if not itemLevel or itemLevel <= 0 or not equipLoc or equipLoc == '' then return end

	local slotId = _G.ConvertEquipSlotStringToNumericId(equipLoc)
	if not slotId then return end

	local equippedLevel = _G.GetMaxItemLevelForSlot(slotId)
	if not equippedLevel or equippedLevel == 0 then
		equippedLevel = _G.GetCurrentItemLevelForSlot(slotId) or 0
	end

	local tracked = IsTrackedSlot(slotId)
	if itemLevel <= equippedLevel or (equippedLevel <= 0 and not tracked) then return end
	return {
		difference = itemLevel - equippedLevel,
		itemLevel = itemLevel,
		equippedLevel = equippedLevel,
		link = actualLink or link,
	}
end

function mod:UpdateButton(event, button)
	if not button or not button.GetItemLink then return end
	local info = GetUpgradeInfo(button:GetItemLink())
	button.upgradeInfo = info

	-- ItemButton.lua already owns and draws upgradeTexture based on isUpgrade.
	-- Reuse that texture rather than adding a second arrow overlay.
	button.isUpgrade = not not info
	if button.isUpgrade then
		if not button.upgradeTexture then
			local texture = button:CreateTexture(nil, 'OVERLAY')
			texture:SetTexture([[Interface\AddOns\AdiBags\assets\UpgradeArrow.tga]])
			texture:SetPoint('TOPLEFT', button.IconTexture or button, 10, -2)
			texture:SetSize(18, 18)
			button.upgradeTexture = texture
		end
		button.upgradeTexture:Show()
	elseif button.upgradeTexture then
		button.upgradeTexture:Hide()
	end
end

function mod:OnEnable()
	self:RegisterMessage('AdiBags_UpdateButton', 'UpdateButton')
	self:SendMessage('AdiBags_UpdateAllButtons')

	if not self.tooltipHooked then
		GameTooltip:HookScript('OnTooltipSetItem', function(tooltip)
			if not mod:IsEnabled() then return end
			local button = tooltip:GetOwner()
			local info = button and button.upgradeInfo
			if not info then return end

			local name = tooltip:GetName()
			if name then
				for i = 2, 20 do
					local line = _G[name .. 'TextLeft' .. i]
					local text = line and line:GetText()
					if text and text:find('Item Level Upgrade', 1, true) then return end
				end
			end

			tooltip:AddLine(' ')
			tooltip:AddLine('|TInterface\\CraftingFrame\\UpgradeArrow:16:16:0:0|t |cFF00FF00Item Level Upgrade|r', 1, 1, 1)
			tooltip:AddLine('|cFFFFFFFF|cFF80FF80+' .. info.difference .. '|r item levels over max equipped.|r', 0.8, 0.8, 0.8)
			tooltip:Show()
		end)
		self.tooltipHooked = true
	end
end
