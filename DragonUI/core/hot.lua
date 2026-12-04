local addon = select(2, ...)

local HoT = {}
addon.HoT = HoT

HoT.REMOVED_MODULES = {
    talents = true,
    altmoney = true,
    levelupenhance = true,
    versioncheck = true,
}

HoT.ARCHETYPE_TOKENS = {
    [12] = "TIMEWALKER",
    [13] = "SUB_WARDEN",
    [14] = "SUB_HISTORIAN",
    [15] = "SUB_WEAVER",
    [16] = "SUB_WATCHER",
    [17] = "SUB_RANGER",
    [18] = "SUB_SAVAGE",
}

HoT.ARCHETYPE_IDS = {}
for id, token in pairs(HoT.ARCHETYPE_TOKENS) do
    HoT.ARCHETYPE_IDS[token] = id
end

HoT.ARCHETYPE_ORDER = {
    "TIMEWALKER", "SUB_WARDEN", "SUB_WATCHER", "SUB_WEAVER", "SUB_HISTORIAN", "SUB_RANGER", "SUB_SAVAGE",
}

function HoT.Class(unit)
    local name, token = UnitClass(unit)
    if token and UnitIsPlayer(unit) then
        local id = GetUnitSubclass(unit)
        return GetTimewalkerSubclassStr(id), HoT.ARCHETYPE_TOKENS[id or 12] or "TIMEWALKER"
    end
    return name, token
end

function HoT.ClassToken(unit)
    local _, token = HoT.Class(unit)
    return token
end

function HoT.ClassName(token)
    local id = HoT.ARCHETYPE_IDS[token]
    if id then return GetTimewalkerSubclassStr(id) end
    return LOCALIZED_CLASS_NAMES_MALE[token] or token
end

function HoT.ClassColor(unit)
    local token = HoT.ClassToken(unit)
    return token and RAID_CLASS_COLORS[token], token
end

local CLASS_SHEET = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
local ICON_CROP = 0.08

function HoT.SetClassIcon(texture, token)
    local id = HoT.ARCHETYPE_IDS[token]
    if id then
        texture:SetTexture(GetTimewalkerSubclassIcon(id))
        texture:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
        return true
    end
    local coords = token and CLASS_ICON_TCOORDS[token]
    if not coords then return false end
    texture:SetTexture(CLASS_SHEET)
    texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    return true
end

function HoT.SetClassPortrait(texture, token)
    local id = HoT.ARCHETYPE_IDS[token]
    if id then
        SetPortraitToTexture(texture, GetTimewalkerSubclassIcon(id))
        texture:SetTexCoord(0, 1, 0, 1)
        return true
    end
    return HoT.SetClassIcon(texture, token)
end

function HoT.UnitLevel(unit)
    local level = UnitLevel(unit)
    if level and level >= 0 then
        local dungeonLevel = GetUnitDungeonLevel(unit)
        if dungeonLevel and dungeonLevel > 0 then return dungeonLevel end
    end
    return level
end

function HoT.CharacterLevel(unit)
    return TrueLevel(unit or "player")
end

function HoT.LevelColor(level)
    return GetTargetDifficultyColor(level, GetOurItemLevel())
end

function HoT.CanGainXP()
    return CanGainTalentXP() and not IsXPUserDisabled()
end

function HoT.ComboAnchor()
    local value = GetCVar("comboPointAnchor")
    return type(value) == "string" and value:lower() == "target" and "target" or "player"
end

local classListeners = {}
local playerToken

function HoT.OnClassChanged(callback)
    classListeners[#classListeners + 1] = callback
end

local classWatcher = CreateFrame("Frame")
classWatcher:RegisterEvent("UNIT_LEVEL")
classWatcher:RegisterEvent("PLAYER_ENTERING_WORLD")
classWatcher:RegisterEvent("HOT_TALENT_LEARN_RESPONSE")
classWatcher:RegisterEvent("HOT_TALENT_UNLEARN_RESPONSE")
classWatcher:RegisterEvent("HOT_TALENT_RESET")
classWatcher:RegisterEvent("HOT_TALENT_LEARNT_UPDATE")
classWatcher:SetScript("OnEvent", function(_, event, unit)
    if event ~= "UNIT_LEVEL" then unit = "player" end
    if not unit then return end
    if unit == "player" then
        local token = HoT.ClassToken("player")
        if token == playerToken then return end
        playerToken = token
    end
    for i = 1, #classListeners do
        local ok, err = pcall(classListeners[i], unit)
        if not ok then geterrorhandler()(err) end
    end
end)

local function IsTrackedSlot(slot)
    for _, tracked in pairs(CharIlevelItemSlots) do
        if tracked == slot then return true end
    end
    return false
end

function HoT.UpgradeInfo(link)
    if not link then return false end
    local _, _, _, itemLevel, _, _, _, _, equipLoc = GetItemInfo(link)
    if not itemLevel or itemLevel <= 0 or not equipLoc or equipLoc == "" then return false end
    local slot = ConvertEquipSlotStringToNumericId(equipLoc)
    if not slot then return false end
    local best = GetMaxItemLevelForSlot(slot)
    if best == 0 then best = GetCurrentItemLevelForSlot(slot) end
    local tracked = IsTrackedSlot(slot)
    if itemLevel > best and (tracked or best > 0) then
        return true, itemLevel - best, tracked
    end
    return false
end

function HoT.UpdateUpgradeArrow(button, link)
    local isUpgrade, _, tracked = HoT.UpgradeInfo(link)
    local arrow = button.HoT_UpgradeArrow
    if not (isUpgrade and tracked) then
        if arrow then arrow:Hide() end
        return
    end
    if not arrow then
        local holder = CreateFrame("Frame", nil, button)
        holder:SetAllPoints(button)
        holder:SetFrameLevel(button:GetFrameLevel() + 5)
        arrow = holder:CreateTexture(nil, "OVERLAY")
        arrow:SetTexture("Interface\\CraftingFrame\\UpgradeArrow")
        arrow:SetSize(13, 15)
        arrow:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
        arrow:SetVertexColor(0, 1, 0, 0.9)
        button.HoT_UpgradeArrow = arrow
    end
    arrow:Show()
end

function HoT.AddUpgradeTooltip(tooltip, link)
    local isUpgrade, improvement = HoT.UpgradeInfo(link)
    if not isUpgrade then return end
    tooltip:AddLine(" ")
    tooltip:AddLine("|TInterface\\CraftingFrame\\UpgradeArrow:16:16:0:0|t |cFF00FF00Upgrade|r")
    tooltip:AddLine(format("+%d item %s over max equipped.", improvement, improvement == 1 and "level" or "levels"),
        1, 1, 1)
    tooltip:Show()
end
