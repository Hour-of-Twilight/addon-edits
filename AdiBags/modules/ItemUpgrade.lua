-- HoT: show upgrade highlights using the client's tracked equipment slots and item-level APIs.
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

	-- HoT: only show arrows for slots tracked by the client.
	if not IsTrackedSlot(slotId) then return end

	local equippedLevel = _G.GetMaxItemLevelForSlot(slotId)
	if not equippedLevel or equippedLevel == 0 then
		equippedLevel = _G.GetCurrentItemLevelForSlot(slotId) or 0
	end

	if itemLevel <= equippedLevel then return end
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
	button.isUpgrade = not not info
	if button.isUpgrade then
		if not button.upgradeTexture then
			-- HoT: match the upgrade arrow's art, size, tint, and placement.
			local texture = button:CreateTexture(nil, 'OVERLAY')
			texture:SetTexture([[Interface\CraftingFrame\UpgradeArrow]])
			texture:SetSize(13, 15)
			texture:SetPoint('TOPLEFT', button.IconTexture, 2, -2)
			texture:SetVertexColor(0, 1, 0, 0.9)
			button.upgradeTexture = texture
		end
		button.upgradeTexture:Show()
	elseif button.upgradeTexture then
		button.upgradeTexture:Hide()
	end
end

function mod:HOT_ITEM_LEVEL_UPDATE()
	-- HoT: item levels refresh after loading screens and equipment changes.
	self:SendMessage('AdiBags_UpdateAllButtons')
end

function mod:OnDisable()
	-- HoT: clear upgrade state immediately when this module is disabled.
	for _, bag in addon:IterateDefinedBags() do
		local frame = bag.frame
		if frame then
			for _, button in pairs(frame.buttons) do
				if button:IsStack() then
					button = button:GetRealButton()
				end
				if button then
					button.isUpgrade = nil
					button.upgradeInfo = nil
					if button.upgradeTexture then
						button.upgradeTexture:Hide()
					end
				end
			end
		end
	end
end

function mod:OnEnable()
	self:RegisterMessage('AdiBags_UpdateButton', 'UpdateButton')
	-- HoT: this event is absent on clients without HoT's item-level support.
	pcall(self.RegisterEvent, self, 'HOT_ITEM_LEVEL_UPDATE')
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
