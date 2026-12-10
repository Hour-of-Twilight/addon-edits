local stats = {"Intellect", "Strength", "Agility", "Spirit", "Stamina", "Haste", "Crit", "Spell Power", "Hit",
    "Spell Damage", "Spell Penetration", "Mana per 5", "Life Leech"}
local secondaryTokens = {
    Haste = "ITEM_MOD_HASTE_RATING_SHORT", Crit = "ITEM_MOD_CRIT_RATING_SHORT",
    ["Spell Power"] = "ITEM_MOD_SPELL_POWER_SHORT", Hit = "ITEM_MOD_HIT_RATING_SHORT",
    ["Spell Damage"] = "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT",
    ["Spell Penetration"] = "ITEM_MOD_SPELL_PENETRATION_SHORT",
    ["Mana per 5"] = "ITEM_MOD_MANA_REGENERATION_SHORT",
    ["Life Leech"] = "ITEM_MOD_LIFE_LEECH_RATING_SHORT",
}
local character, weights, refreshCatalog, readAltRanges
local minimapButton
local primaryCount = 5
local pool = {}
local known, statByToken, titles = {}, {}, {}
for i, stat in ipairs(stats) do
    pool[stat] = i <= primaryCount and "main" or "secondary"
    known[stat] = true
    statByToken[secondaryTokens[stat] or ("ITEM_MOD_" .. stat:upper() .. "_SHORT")] = stat
end
local aliases = {
    ["spell power"] = "Spell Power",
    ["spell damage"] = "Spell Damage", ["bonus damage"] = "Spell Damage",
    ["spell penetration"] = "Spell Penetration", ["mana per 5 sec"] = "Mana per 5",
    ["mana per 5"] = "Mana per 5", ["life leech rating"] = "Life Leech",
    ["health leech rating"] = "Life Leech", ["life leech"] = "Life Leech",
    ["restores mana per 5 sec"] = "Mana per 5", ["haste rating"] = "Haste",
    ["critical strike rating"] = "Crit", ["hit rating"] = "Hit",
    ["% increased armor"] = "Armor%",
}

local function registerStat(token)
    if statByToken[token] then return statByToken[token] end
    local raw = token:match("^ITEM_MOD_(.+)_SHORT$")
    if not raw and not token:match("^RESISTANCE%d+_NAME$") then return end
    local title = _G[token]
    if type(title) ~= "string" then title = (raw or token):gsub("_", " "):lower() end
    local stat = aliases[title:lower()] or token
    statByToken[token] = stat
    if not known[stat] then
        known[stat] = true
        pool[stat] = "secondary"
        titles[stat] = title
        stats[#stats + 1] = stat
        weights[stat] = tonumber(weights[stat]) or 0
    end
    return stat
end

local function weightTotals()
    local total = {main = 0, secondary = 0}
    for _, stat in ipairs(stats) do
        local group = pool[stat]
        if group == "main" or character.confirmed[stat] then
            total[group] = total[group] + weights[stat]
        end
    end
    return total
end

local armorTypes = {Any=true, Cloth=true, Leather=true, Mail=true, Plate=true}

local function buildChecksum(text)
    local sum = 0
    for i = 1, #text do sum = (sum * 31 + text:byte(i)) % 65521 end
    return string.format("%04X", sum)
end

local function encodeKey(key)
    return (key:gsub("[^%w_:%- ]", function(c) return string.format("%%%02X", c:byte()) end))
end

local function exportBuild()
    local entries = {}
    for _, stat in ipairs(stats) do
        if weights[stat] > 0 and (pool[stat] == "main" or character.confirmed[stat]) then
            entries[#entries+1] = encodeKey(stat) .. "=" .. weights[stat]
        end
    end
    table.sort(entries)
    local body = table.concat({"HOTSW1", weights.armorType or "Any", weights.armorPriority,
        table.concat(entries, ";")}, "/")
    return body .. "#" .. buildChecksum(body)
end

local function importBuild(code)
    local body, check = code:match("^%s*(HOTSW1/[^#]*)#(%x%x%x%x)%s*$")
    if not body or buildChecksum(body) ~= check:upper() then return false end
    local armor, priority, entries = body:match("^HOTSW1/(%a+)/(%d+)/([^/]*)$")
    priority = tonumber(priority)
    if not armorTypes[armor] or not priority or priority > 10 then return false end
    local incoming = {}
    if entries ~= "" then
        for field in (entries .. ";"):gmatch("(.-);") do
            local raw, value = field:match("^(.+)=(%d+)$")
            value = tonumber(value)
            if not raw or not value or value < 1 or value > 10 then return false end
            local stat = raw:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex,16)) end)
            if #stat > 256 or stat:find("[%c|]") or encodeKey(stat) ~= raw or incoming[stat] then return false end
            if not known[stat] and not (stat:match("^roll:.+") or stat:match("^ITEM_MOD_[A-Z0-9_]+_SHORT$")
                or stat:match("^RESISTANCE%d+_NAME$")) then return false end
            incoming[stat] = value
        end
    end
    -- Validate the complete code before changing this character's settings.
    for _, stat in ipairs(stats) do weights[stat] = 0 end
    for stat, value in pairs(incoming) do
        if not known[stat] then
            known[stat], pool[stat] = true, "secondary"
            titles[stat] = _G[stat] or stat:gsub("^roll:", ""):gsub("^ITEM_MOD_", ""):gsub("_SHORT$", ""):gsub("_", " ")
            stats[#stats+1] = stat
        end
        if pool[stat] == "secondary" then character.confirmed[stat] = titles[stat] or stat end
        weights[stat] = value
    end
    weights.armorType, weights.armorPriority = armor, priority
    return true
end

-- Settings: a panel on HoT's Settings > AddOns tab (Interface Options on other clients). Settings apply as
-- they change: HoT never calls a panel's cancel.
local function settingsPage(frameName, name, parentName)
    local page = CreateFrame("Frame", frameName, UIParent)
    page.name = name
    page.parent = parentName
    page:Hide()
    InterfaceOptions_AddCategory(page)
    return page
end

local function pageHeading(page, text)
    local heading = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 16, -16)
    heading:SetText(text)
end

local function optionsCard(parent)
    local card = CreateFrame("Frame", nil, parent)
    card:SetBackdrop({bgFile = [[Interface\Buttons\WHITE8X8]], edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
        edgeSize = 12, insets = {left = 3, right = 3, top = 3, bottom = 3}})
    card:SetBackdropColor(0.025, 0.067, 0.072, 0.95)
    card:SetBackdropBorderColor(0.82, 0.65, 0.36, 0.8)
    return card
end

local root = settingsPage("HoTStatWeightsRoot", "HoT Stat Weights")
local guide = settingsPage("HoTStatWeightsGuide", "How It Works", root.name)
pageHeading(guide, guide.name)
do
    local scroll = CreateFrame("ScrollFrame", "HoTStatWeightsGuideScroll", guide, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", guide, "TOPLEFT", 16, -52)
    scroll:SetPoint("BOTTOMRIGHT", guide, "BOTTOMRIGHT", -32, 12)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    local sections = {}
    local function example(title, description, gold, green)
        local card = optionsCard(content)
        local icon
        if gold or green then
            icon = card:CreateTexture(nil, "ARTWORK")
            icon:SetTexture("Interface\\Icons\\INV_Chest_Chain")
            icon:SetSize(48, 48)
            icon:SetPoint("TOPLEFT", 16, -14)
        end
        if gold then
            local arrow = card:CreateTexture(nil, "OVERLAY")
            arrow:SetTexture("Interface\\AddOns\\HoT_StatWeights\\GoldRollArrow")
            arrow:SetSize(18, 18)
            arrow:SetPoint("TOPLEFT", icon, "TOPLEFT", 1, -1)
        end
        if green then
            local arrow = card:CreateTexture(nil, "OVERLAY")
            arrow:SetTexture("Interface\\CraftingFrame\\UpgradeArrow")
            arrow:SetVertexColor(0, 1, 0)
            arrow:SetSize(18, 20)
            arrow:SetPoint("TOPRIGHT", icon, "TOPRIGHT", -1, -1)
        end
        local heading = card:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        local inset = icon and 78 or 16
        heading:SetPoint("TOPLEFT", inset, -14)
        heading:SetJustifyH("LEFT")
        heading:SetTextColor(1, 0.81, 0.49)
        heading:SetText(title)
        local body = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        body:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -6)
        body:SetJustifyH("LEFT")
        body:SetText(description)
        sections[#sections + 1] = {card = card, heading = heading, body = body, inset = inset, icon = icon}
    end
    example("Reading Stat Rolls",
        "Hover over an item to see how each stat rolled. If Spirit ranges from 60 to 80, a roll of 70 fills half the bar (50%). |cffffcf70Overall Roll|r averages the percentages of all stats with a variable range. Fixed stats are skipped.")
    example("Setting Your Priorities",
        "Select |cff80e4dbBuild Score|r under HoT Stat Weights in the AddOns menu. Give each stat a priority from |cff80e4db0 to 10|r. Set a stat to 0 to ignore it. With Spirit at 8, Stamina at 2 and the other main stats off, Spirit gets 80% of the main-stat weight and Stamina gets 20%. Secondary stats share their own |cff80e4db100% pool|r.")
    example("How Build Score is calculated",
        "|cffffcf70Build Score = (main stat points + secondary stat points + armor points) x armor type multiplier|r\n\n"
        .. "|cff80e4dbStat points|r = actual stat value on the item x its priority / total priority in its group. Add the points from each stat. The group total includes all enabled priorities, even for stats missing from the item. A group with all priorities at 0 contributes 0 points.\n\n"
        .. "|cff80e4dbArmor points|r = item armor x armor priority / 100. At priority 5, every 100 armor adds 5 points.\n\n"
        .. "|cff80e4dbArmor type multiplier|r = |cff6de6811.10|r when an eligible armor piece matches your preferred type. This adds 10% to the entire subtotal. All other items use 1.00, as does the Any setting.")
    example("Worked example",
        "A cloth chest has 40 Spirit, 20 Stamina, 10 Haste and 200 armor. With Spirit at 8 and Stamina at 2, its main stats give 40 x 0.8 + 20 x 0.2 = |cff80e4db36 points|r. If Haste is your only enabled secondary, it adds all |cff80e4db10 points|r. Armor priority 5 adds 200 x 5 / 100 = |cff80e4db10 points|r.\n\n"
        .. "With Cloth selected, the score is (36 + 10 + 10) x 1.10 = |cffffcf7061.6 points|r. If your equipped chest scores 56, the tooltip shows |cff6de681+10.0%|r: (61.6 - 56) / 56 x 100. When the comparison score is zero, the tooltip shows the gain in points.")
    example("Gold arrow  |  High Overall Roll",
        "The |cffffcf70top-left arrow|r marks an orange Overall Roll (|cffff993390% or higher|r). It appears regardless of your build weights.", true, false)
    example("Green arrow  |  Build Score upgrade",
        "The |cff6de681top-right arrow|r appears when a bag item scores higher than the equipped gear it would replace. The comparison uses your current stat weights and armor settings. Hover over the item to see the difference in Build Score.", false, true)
    example("Both arrows",
        "An item can earn both arrows independently. For example, a ring with a |cffff993394% Overall Roll|r and a |cff6de681positive Build Score difference|r shows both.", true, true)
    example("Unlocking Secondary Stats",
        "Hover over gear with a roll range for a secondary stat. That stat appears under |cff80e4dbSecondary Stats|r. Give it a |cff80e4dbpriority above 0|r to include it in your Build Score.")
    example("Saving and Sharing Builds",
        "Each character can keep up to five profiles. Switch builds with the Active profile menu. Enter a name and choose New profile to start with all priorities at zero, or Rename to change its name. Export and Import apply to the active profile.")
    local function fit(text, width)
        text:SetWidth(width)
        if text.SetWordWrap then text:SetWordWrap(true) end
        text:SetHeight(0)
        text:SetHeight(math.ceil(text:GetStringHeight()) + 2)
    end
    local function fitGuideText()
        local width = scroll:GetWidth()
        if width <= 96 then return end
        content:SetWidth(width)
        local y = 4
        for _, section in ipairs(sections) do
            section.card:SetPoint("TOPLEFT", content, "TOPLEFT", 1, -y)
            section.card:SetWidth(width - 2)
            local textWidth = width - 2 - section.inset - 16
            fit(section.heading, textWidth)
            fit(section.body, textWidth)
            local textHeight = section.heading:GetHeight() + 6 + section.body:GetHeight()
            local height = math.max(section.icon and 48 or 0, textHeight) + 28
            section.card:SetHeight(height)
            y = y + height + 10
        end
        content:SetHeight(y)
    end
    guide:HookScript("OnShow", fitGuideText)
    scroll:HookScript("OnSizeChanged", fitGuideText)
end
local panel = settingsPage("HoTStatWeightsPanel", "Build Score", root.name)
local bagRefresh = CreateFrame("Frame")
bagRefresh:Hide()
local catalysts = {
    "Bandit", "Bastion", "Champion", "Crusader", "Grove", "Hierophant", "Marauder",
    "Physician", "Prophet", "Skirmisher", "Soldier", "Sorcerer", "Spellbreaker", "Warden",
    "Catalyst: Uncommon", "Catalyst: Rare", "Catalyst: Epic", "Catalyst: Legendary",
    "Catalyst: Level Boost", "Catalyst: Notable Talent",
}
local catalystNames = {}
for _, name in ipairs(catalysts) do
    catalystNames[name] = name
    if not name:match("^Catalyst:") then
        catalystNames["Catalyst of the " .. name] = name
    end
end
do
    local settings = settingsPage("HoTStatWeightsSettings", "Settings", root.name)
    pageHeading(settings, settings.name)

    local function divider(card, offset, opacity)
        local line = card:CreateTexture(nil, "ARTWORK")
        line:SetTexture(0.82, 0.65, 0.36, opacity)
        line:SetPoint("TOPLEFT", card, "TOPLEFT", 16, offset)
        line:SetPoint("TOPRIGHT", card, "TOPRIGHT", -16, offset)
        line:SetHeight(1)
    end

    local function section(title, iconPath)
        local card = optionsCard(settings)
        local icon = card:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(iconPath)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetSize(22, 22)
        icon:SetPoint("TOPLEFT", 16, -13)
        local heading = card:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        heading:SetPoint("LEFT", icon, "RIGHT", 9, 0)
        heading:SetTextColor(1, 0.81, 0.49)
        heading:SetText(title)
        divider(card, -44, 0.55)
        return card
    end

    local function toggle(card, name, title, offset)
        local control = CreateFrame("CheckButton", name, card, "InterfaceOptionsCheckButtonTemplate")
        control:SetPoint("TOPLEFT", 14, offset)
        _G[name .. "Text"]:SetText(title)
        return control
    end

    local display = section("Display", [[Interface\Icons\INV_Misc_Spyglass_03]])
    display:SetPoint("TOPLEFT", 16, -51)
    display:SetHeight(156)
    local bags = section("Bags", [[Interface\Icons\INV_Misc_Bag_10]])
    bags:SetPoint("TOPLEFT", display, "BOTTOMLEFT", 0, -12)

    local check = toggle(display, "HoTStatWeightsMinimapCheck", "Show minimap button", -51)
    divider(display, -83, 0.22)
    local compact = toggle(display, "HoTStatWeightsCompactCheck", "Compact mode", -91)
    local hint = display:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", compact, "BOTTOMLEFT", 28, -1)
    hint:SetJustifyH("LEFT")
    hint:SetTextColor(0.71, 0.77, 0.76)
    hint:SetText("Show only Overall Roll and Build Score when available.")
    compact:SetScript("OnClick", function(self)
        if weights then character.compactMode = self:GetChecked() and true or false end
    end)
    local arrows = toggle(bags, "HoTStatWeightsHideBagArrows", "Hide bag arrows", -51)
    arrows:SetScript("OnClick", function(self)
        if not weights then return end
        character.hideBagArrows = self:GetChecked() and true or false
        bagRefresh:Show()
    end)
    divider(bags, -83, 0.22)
    local highlight = toggle(bags, "HoTStatWeightsHighlightCatalyst", "Highlight catalyst in bags", -93)
    local catalystDrop = CreateFrame("Frame", "HoTStatWeightsCatalyst", bags, "UIDropDownMenuTemplate")
    UIDropDownMenu_SetWidth(catalystDrop, 166)
    if UIDropDownMenu_JustifyText then UIDropDownMenu_JustifyText(catalystDrop, "LEFT") end
    local function layoutSettings()
        local width = math.min(620, math.max(260, settings:GetWidth() - 40))
        display:SetWidth(width)
        bags:SetWidth(width)
        hint:SetWidth(width - 58)
        catalystDrop:ClearAllPoints()
        if width >= 440 then
            catalystDrop:SetPoint("LEFT", highlight, "LEFT", 220, -2)
            bags:SetHeight(136)
        else
            catalystDrop:SetPoint("TOPLEFT", highlight, "BOTTOMLEFT", 11, -2)
            bags:SetHeight(164)
        end
    end
    settings:HookScript("OnSizeChanged", layoutSettings)
    layoutSettings()
    UIDropDownMenu_Initialize(catalystDrop, function()
        for _, name in ipairs(catalysts) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = name
            info.value = name
            info.func = function(_, value)
                if not character then return end
                character.selectedCatalyst = value
                UIDropDownMenu_SetSelectedValue(catalystDrop, value)
                UIDropDownMenu_SetText(catalystDrop, value)
                bagRefresh:Show()
            end
            info.arg1 = name
            UIDropDownMenu_AddButton(info)
        end
    end)
    highlight:SetScript("OnClick", function(self)
        if not character then return end
        character.highlightCatalyst = self:GetChecked() and true or false
        bagRefresh:Show()
    end)
    settings:HookScript("OnShow", function()
        if weights then
            check:SetChecked(character.showMinimapButton)
            compact:SetChecked(character.compactMode == true)
            arrows:SetChecked(character.hideBagArrows == true)
            highlight:SetChecked(character.highlightCatalyst == true)
            local selected = catalystNames[character.selectedCatalyst]
            UIDropDownMenu_SetSelectedValue(catalystDrop, selected)
            UIDropDownMenu_SetText(catalystDrop, selected or "Select catalyst")
        end
    end)
    check:SetScript("OnClick", function(self)
        if not weights or not minimapButton then return end
        character.showMinimapButton = self:GetChecked() and true or false
        if character.showMinimapButton then minimapButton:Show() else minimapButton:Hide() end
    end)
end
do
    local function metadata(field, fallback)
        if type(GetAddOnMetadata) == "function" then
            local ok, value = pcall(GetAddOnMetadata, "HoT_StatWeights", field)
            if ok and type(value) == "string" and value ~= "" then return value end
        end
        return fallback
    end
    local function centeredLine(text, size, offset)
        local line = root:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        local font, _, flags = line:GetFont()
        if font then line:SetFont(font, size, flags) end
        line:SetPoint("TOP", root, "TOP", 0, -offset)
        line:SetText(text)
    end
    centeredLine("|cffffd477" .. root.name .. "|r", 28, 38)
    centeredLine("Version " .. metadata("Version", "1.0"), 17, 76)
    centeredLine("Created by", 16, 130)
    local authors = metadata("Author", "Phil and OpenAI Codex")
    authors = authors:gsub("Phil", "|cffffcf70Phil|r"):gsub("OpenAI Codex", "|cff65e2d5OpenAI Codex|r")
    centeredLine(authors, 22, 157)
end

local function openSettings()
    _G.InterfaceOptionsFrame_OpenToCategory(panel) -- HoT opens its Settings window at this panel
end

local ARMOR_TYPES = {"Any", "Cloth", "Leather", "Mail", "Plate"}
local built, content, scroll, layout, update
local mainSliders, secondarySliders, sliderCount = {}, {}, 0
local headers, cards = {}, {}
-- HoT's own logo, shipped with the client (the login and character screens use it); transparent background
local LOGO = "Interface\\Logo\\fulllogo transparent_512"
local GOLD, TEAL_FILL = {1, 0.85, 0.56}, {0.12, 0.79, 0.72}
local logo, title
local intro, noSecondary, armorDrop, armorSlider, codeBox, exportButton, importButton, codeHint

local function newSlider(onChange)
    sliderCount = sliderCount + 1
    local name = "HoTStatWeightsSlider" .. sliderCount
    local slider = CreateFrame("Slider", name, content, "OptionsSliderTemplate")
    slider:SetMinMaxValues(0, 10)
    slider:SetValueStep(1)
    _G[name .. "Low"]:SetText("0")
    _G[name .. "High"]:SetText("10")
    slider.label = _G[name .. "Text"]
    local thumb = slider:GetThumbTexture()
    if thumb then thumb:SetVertexColor(1, 0.84, 0.49) end
    slider.fill = slider:CreateTexture(nil, "ARTWORK")
    slider.fill:SetTexture(TEAL_FILL[1], TEAL_FILL[2], TEAL_FILL[3], 0.85)
    slider.fill:SetHeight(4)
    slider.fill:SetPoint("LEFT", slider, "LEFT", 7, 0)
    slider:SetScript("OnValueChanged", function(self, value)
        if self.updating then return end
        onChange(self, math.floor(value + 0.5))
    end)
    return slider
end

local function paintFill(slider)
    local value = slider:GetValue() or 0
    slider.fill:SetWidth(math.max(1, (slider:GetWidth() - 14) * value / 10))
    if value > 0 then slider.fill:Show() else slider.fill:Hide() end
end

local function statSlider(list)
    local slider = newSlider(function(self, value)
        if not self.stat then return end
        weights[self.stat] = value
        update()
    end)
    list[#list + 1] = slider
    return slider
end

-- Secondary stats the player has discovered on gear, sorted by name.
local function secondaryStats()
    local list = {}
    for i = primaryCount + 1, #stats do
        if character.confirmed[stats[i]] then list[#list + 1] = stats[i] end
    end
    table.sort(list, function(a, b)
        local left, right = (titles[a] or a):lower(), (titles[b] or b):lower()
        if left == right then return a < b end
        return left < right
    end)
    return list
end

local profileDrop, profileName, newButton, deleteButton, profileLabel, nameLabel
local MAX_PROFILES = 5

local function selectProfile(index)
    character.activeProfile = index
    weights = character.profiles[index].build
    for _, stat in ipairs(stats) do weights[stat] = weights[stat] or 0 end
    UIDropDownMenu_SetSelectedValue(profileDrop, index)
    UIDropDownMenu_SetText(profileDrop, character.profiles[index].name)
    profileName:SetText(character.profiles[index].name)
    profileName:ClearFocus()
    codeBox:SetText("")
    if #character.profiles < MAX_PROFILES then newButton:Enable() else newButton:Disable() end
    if #character.profiles > 1 then deleteButton:Enable() else deleteButton:Disable() end
    update()
    layout()
end

StaticPopupDialogs["HOTSW_DELETE_PROFILE"] = {
    text = 'Permanently delete the profile "%s" and its weights?',
    button1 = "Delete profile", button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(dialog)
        local index = character.activeProfile
        if character.profiles[index] ~= dialog.data or #character.profiles <= 1 then return end
        table.remove(character.profiles, index)
        selectProfile(math.min(index, #character.profiles))
    end,
}

StaticPopupDialogs["HOTSW_RESET_WEIGHTS"] = {
    text = 'Set all main stat, secondary stat and armor priorities in "%s" to 0?',
    button1 = "Reset weights", button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(dialog)
        if character.profiles[character.activeProfile] ~= dialog.data then return end
        for _, stat in ipairs(stats) do weights[stat] = 0 end
        weights.armorPriority = 0
        selectProfile(character.activeProfile)
    end,
}

local function confirmProfileAction(action)
    local profile = character.profiles[character.activeProfile]
    local dialog = StaticPopup_Show(action, profile.name)
    if dialog then dialog.data = profile end
end

local function saveProfileName(createNew)
    if createNew and #character.profiles >= MAX_PROFILES then return end
    local name = profileName:GetText():match("^%s*(.-)%s*$")
    if name == "" or name:find("[%c|]") then
        print("HoT Stat Weights: Enter a valid profile name.")
        return
    end
    local function taken(candidate)
        for i, profile in ipairs(character.profiles) do
            if (createNew or i ~= character.activeProfile) and profile.name:lower() == candidate:lower() then return true end
        end
    end
    if createNew and name == character.profiles[character.activeProfile].name then
        name = "Build"
        local n = 2
        while taken(name .. " " .. n) do n = n + 1 end
        name = name .. " " .. n
    elseif taken(name) then
        print("HoT Stat Weights: A profile with that name already exists.")
        return
    end
    if createNew then
        local build = {scale = 10, armorType = "Any", armorPriority = 0}
        table.insert(character.profiles, {name = name, build = build})
        selectProfile(#character.profiles)
    else
        character.profiles[character.activeProfile].name = name
        selectProfile(character.activeProfile)
    end
end

update = function()
    bagRefresh:Show()
    local totals = weightTotals()
    local function show(slider, stat)
        local value = weights[stat]
        local total = totals[pool[stat]]
        slider.stat = stat
        slider.updating = true
        slider:SetValue(value)
        slider.updating = nil
        slider.label:SetFormattedText("%s  |cffffd166%d|r  |cff8fb3b0%.0f%%|r", titles[stat] or stat, value,
            total > 0 and value * 100 / total or 0)
        slider:Show()
        paintFill(slider)
    end
    for i = 1, primaryCount do show(mainSliders[i], stats[i]) end
    local secondary = secondaryStats()
    for i, stat in ipairs(secondary) do show(secondarySliders[i] or statSlider(secondarySliders), stat) end
    for i = #secondary + 1, #secondarySliders do
        secondarySliders[i].stat = nil
        secondarySliders[i]:Hide()
    end
    if #secondary == 0 then noSecondary:Show() else noSecondary:Hide() end
    armorSlider.updating = true
    armorSlider:SetValue(weights.armorPriority)
    armorSlider.updating = nil
    armorSlider.label:SetFormattedText("Armor priority  |cffffd166%d|r  |cff8fb3b0100 Armor = %d points|r",
        weights.armorPriority, weights.armorPriority)
    paintFill(armorSlider)
    UIDropDownMenu_SetSelectedValue(armorDrop, weights.armorType or "Any")
    UIDropDownMenu_SetText(armorDrop, weights.armorType or "Any")
end

-- Places everything top to bottom for the current width (two columns of sliders).
layout = function()
    local width = scroll:GetWidth()
    if not width or width <= 0 then
        -- not sized yet (the Settings window lays the panel out after showing it): try again next frame
        scroll:SetScript("OnUpdate", function(self)
            self:SetScript("OnUpdate", nil)
            if self:GetWidth() > 0 then layout() end
        end)
        return
    end
    content:SetWidth(width)
    -- HoT's Settings window re-parents the panel, which resets frame levels: keep the cards under the controls
    local base = content:GetFrameLevel()
    for _, card in ipairs(cards) do card:SetFrameLevel(base + 1) end
    for _, control in ipairs({armorDrop, armorSlider, codeBox, exportButton, importButton}) do
        control:SetFrameLevel(base + 3)
    end
    for _, list in ipairs({mainSliders, secondarySliders}) do
        for _, slider in ipairs(list) do slider:SetFrameLevel(base + 3) end
    end
    local column = (width - 72) / 2
    intro:SetWidth(math.min(width - 60, 560))
    local y = -(4 + logo:GetHeight() + 2 + title:GetHeight() + 8 + intro:GetHeight() + 18)

    local top
    local function beginCard(index)
        top = y
        headers[index]:ClearAllPoints()
        headers[index]:SetPoint("TOPLEFT", content, "TOPLEFT", 20, y - 12)
        y = y - 40
    end
    local function endCard(index)
        cards[index]:ClearAllPoints()
        cards[index]:SetPoint("TOPLEFT", content, "TOPLEFT", 6, top)
        cards[index]:SetPoint("TOPRIGHT", content, "TOPRIGHT", -6, top)
        cards[index]:SetHeight(top - y + 4)
        y = y - 16
    end
    local function sliders(list)
        local shown = 0
        for _, slider in ipairs(list) do
            if slider:IsShown() then
                local col, row = shown % 2, math.floor(shown / 2)
                slider:ClearAllPoints()
                slider:SetPoint("TOPLEFT", content, "TOPLEFT", 26 + col * (column + 20), y - 14 - row * 48)
                slider:SetWidth(column - 12)
                paintFill(slider)
                shown = shown + 1
            end
        end
        y = y - math.ceil(shown / 2) * 48
    end
    beginCard(5)
    profileDrop:SetPoint("TOPLEFT", profileLabel, "BOTTOMLEFT", -16, -3)
    nameLabel:ClearAllPoints()
    if width >= 480 then
        nameLabel:SetPoint("TOPLEFT", cards[5], "TOPLEFT", math.floor(width / 2), -40)
    else
        nameLabel:SetPoint("TOPLEFT", cards[5], "TOPLEFT", 20, -132)
        y = y - 92
    end
    y = y - 86
    endCard(5)
    beginCard(1)
    sliders(mainSliders)
    endCard(1)
    beginCard(2)
    if noSecondary:IsShown() then
        noSecondary:ClearAllPoints()
        noSecondary:SetPoint("TOPLEFT", content, "TOPLEFT", 26, y)
        noSecondary:SetWidth(width - 52)
        y = y - noSecondary:GetHeight() - 12
    end
    sliders(secondarySliders)
    endCard(2)
    beginCard(3)
    armorDrop:ClearAllPoints()
    armorDrop:SetPoint("TOPLEFT", content, "TOPLEFT", 8, y - 4)
    armorSlider:ClearAllPoints()
    armorSlider:SetPoint("TOPLEFT", content, "TOPLEFT", 26 + column + 20, y - 14)
    armorSlider:SetWidth(column - 12)
    paintFill(armorSlider)
    y = y - 48
    endCard(3)
    beginCard(4)
    codeHint:ClearAllPoints()
    codeHint:SetPoint("TOPLEFT", content, "TOPLEFT", 26, y)
    codeHint:SetWidth(width - 52)
    y = y - codeHint:GetHeight() - 8
    codeBox:ClearAllPoints()
    codeBox:SetPoint("TOPLEFT", content, "TOPLEFT", 32, y)
    codeBox:SetPoint("RIGHT", content, "RIGHT", -26, 0)
    y = y - 28
    exportButton:ClearAllPoints()
    exportButton:SetPoint("TOPLEFT", content, "TOPLEFT", 26, y)
    importButton:ClearAllPoints()
    importButton:SetPoint("LEFT", exportButton, "RIGHT", 8, 0)
    y = y - 34
    endCard(4)
    content:SetHeight(-y)
end

local function build()
    built = true
    scroll = CreateFrame("ScrollFrame", "HoTStatWeightsPanelScroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -30, 8)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function() layout() end)

    logo = content:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(LOGO)
    logo:SetTexCoord(0, 1, 0.125, 0.875) -- the art fills rows 32-224 of the 512x256 image
    logo:SetSize(256, 96)
    logo:SetPoint("TOP", content, "TOP", 0, -4)
    title = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOP", logo, "BOTTOM", 0, -2)
    title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    title:SetText("Stat Weights")
    intro = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    intro:SetPoint("TOP", title, "BOTTOM", 0, -8)
    intro:SetJustifyH("CENTER")
    intro:SetTextColor(0.84, 0.9, 0.89)
    intro:SetText("Set how much each stat matters to your build. |cff80e4db0|r is off. Choose a priority from |cff80e4db1 to 10|r to include it. "
        .. "Main and secondary stats each have their own |cff80e4db100%|r pool.")

    for index, text in ipairs({"Main Stats", "Secondary Stats", "Armor", "Build Code", "Build Profiles"}) do
        -- a dark teal card with a gold border behind each section (the look of the original window)
        local card = CreateFrame("Frame", nil, content)
        card:SetFrameLevel(content:GetFrameLevel())
        card:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14, insets = {left = 3, right = 3, top = 3, bottom = 3}})
        card:SetBackdropColor(0.025, 0.067, 0.072, 0.92)
        card:SetBackdropBorderColor(0.82, 0.65, 0.36)
        cards[index] = card
        -- drawn on its card, so it's always above the card's background
        headers[index] = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        headers[index]:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        headers[index]:SetText(text)
    end
    profileDrop = CreateFrame("Frame", "HoTStatWeightsProfile", cards[5], "UIDropDownMenuTemplate")
    UIDropDownMenu_SetWidth(profileDrop, 160)
    UIDropDownMenu_Initialize(profileDrop, function()
        for index, profile in ipairs(character.profiles) do
            local info = UIDropDownMenu_CreateInfo()
            info.text, info.value = profile.name, index
            info.checked = index == character.activeProfile
            info.func = function() selectProfile(index) end
            UIDropDownMenu_AddButton(info)
        end
    end)
    UIDropDownMenu_SetText(profileDrop, character.profiles[character.activeProfile].name)
    profileLabel = cards[5]:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    profileLabel:SetPoint("TOPLEFT", cards[5], "TOPLEFT", 20, -40)
    profileLabel:SetText("Active profile")
    nameLabel = cards[5]:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    nameLabel:SetText("Profile name")
    profileName = CreateFrame("EditBox", "HoTStatWeightsProfileName", cards[5], "InputBoxTemplate")
    profileName:SetSize(150, 22)
    profileName:SetPoint("TOPLEFT", nameLabel, "BOTTOMLEFT", 4, -8)
    profileName:SetAutoFocus(false)
    profileName:SetMaxLetters(32)
    profileName:SetText(character.profiles[character.activeProfile].name)
    profileName:SetScript("OnEnterPressed", function() saveProfileName(false) end)
    profileName:SetScript("OnEscapePressed", function(self)
        self:SetText(character.profiles[character.activeProfile].name)
        self:ClearFocus()
    end)
    local rename = CreateFrame("Button", nil, cards[5], "UIPanelButtonTemplate")
    rename:SetSize(74, 22)
    rename:SetPoint("TOPLEFT", profileName, "BOTTOMLEFT", -4, -9)
    rename:SetText("Rename")
    rename:SetScript("OnClick", function() saveProfileName(false) end)
    newButton = CreateFrame("Button", nil, cards[5], "UIPanelButtonTemplate")
    newButton:SetSize(100, 22)
    newButton:SetPoint("LEFT", rename, "RIGHT", 4, 0)
    newButton:SetText("New profile")
    newButton:SetScript("OnClick", function() saveProfileName(true) end)
    if #character.profiles >= MAX_PROFILES then newButton:Disable() end
    deleteButton = CreateFrame("Button", nil, cards[5], "UIPanelButtonTemplate")
    deleteButton:SetSize(98, 22)
    deleteButton:SetPoint("TOPLEFT", profileLabel, "BOTTOMLEFT", 0, -39)
    deleteButton:SetText("Delete profile")
    deleteButton:SetScript("OnClick", function() confirmProfileAction("HOTSW_DELETE_PROFILE") end)
    if #character.profiles <= 1 then deleteButton:Disable() end
    local reset = CreateFrame("Button", nil, cards[5], "UIPanelButtonTemplate")
    reset:SetSize(98, 22)
    reset:SetPoint("LEFT", deleteButton, "RIGHT", 6, 0)
    reset:SetText("Reset weights")
    reset:SetScript("OnClick", function() confirmProfileAction("HOTSW_RESET_WEIGHTS") end)

    for i = 1, primaryCount do statSlider(mainSliders) end
    noSecondary = cards[2]:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    noSecondary:SetJustifyH("LEFT")
    noSecondary:SetText("None discovered yet. Hover gear with rolled secondary stats to add them here.")

    armorDrop = CreateFrame("Frame", "HoTStatWeightsArmorType", content, "UIDropDownMenuTemplate")
    UIDropDownMenu_SetWidth(armorDrop, 140)
    UIDropDownMenu_Initialize(armorDrop, function()
        for _, kind in ipairs(ARMOR_TYPES) do
            local info = UIDropDownMenu_CreateInfo()
            info.text, info.value = kind, kind
            info.checked = (weights.armorType or "Any") == kind
            info.func = function()
                weights.armorType = kind
                update()
            end
            UIDropDownMenu_AddButton(info)
        end
    end)
    armorSlider = newSlider(function(_, value)
        weights.armorPriority = value
        update()
    end)

    codeHint = cards[4]:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    codeHint:SetJustifyH("LEFT")
    codeHint:SetText("Export copies the active profile's weights to the box (Ctrl+C). To replace this profile's weights, paste a code and press Import.")
    codeBox = CreateFrame("EditBox", "HoTStatWeightsBuildCode", content, "InputBoxTemplate")
    codeBox:SetHeight(20)
    codeBox:SetAutoFocus(false)
    codeBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    codeBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    exportButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    exportButton:SetSize(110, 22)
    exportButton:SetText("Export")
    exportButton:SetScript("OnClick", function()
        codeBox:SetText(exportBuild())
        codeBox:SetFocus()
        codeBox:HighlightText()
    end)
    importButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    importButton:SetSize(110, 22)
    importButton:SetText("Import")
    importButton:SetScript("OnClick", function()
        if importBuild(codeBox:GetText()) then
            print("HoT Stat Weights: Build imported.")
            update()
            layout()
        else
            print("HoT Stat Weights: That isn't a complete build code. Paste the whole HOTSW1 code.")
        end
    end)

end

panel:SetScript("OnShow", function()
    if not weights then return end
    if not built then build() end
    update()
    layout()
end)

-- A newly discovered secondary stat appears straight away if the panel is open.
refreshCatalog = function()
    if built and panel:IsVisible() then
        update()
        layout()
    end
end


local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function()
    HoTBuildWeights = HoTBuildWeights or {}
    character = HoTBuildWeights
    if not character.profiles then
        character.profiles = {{name = "Default", build = {}}}
        character.activeProfile = 1
        local build = character.profiles[1].build
        for _, stat in ipairs(stats) do build[stat], character[stat] = character[stat], nil end
        for stat in pairs(character.confirmed or {}) do
            if character[stat] ~= nil then build[stat], character[stat] = character[stat], nil end
        end
        for _, key in ipairs({"armorType", "armorPriority", "scale", "ITEM_MOD_STAMINA_SHORT"}) do
            build[key], character[key] = character[key], nil
        end
    end
    weights = character.profiles[character.activeProfile].build
    if weights.Stamina == nil then weights.Stamina = weights.ITEM_MOD_STAMINA_SHORT end
    weights.ITEM_MOD_STAMINA_SHORT = nil
    character.confirmed = character.confirmed or {}
    local duplicates = {}
    for stat, label in pairs(character.confirmed) do
        if stat ~= "Spell Power" and (stat == "roll:spell power" or
            (type(label) == "string" and label:lower():match("^%s*spell power%s*$"))) then
            duplicates[#duplicates + 1] = stat
        end
    end
    for _, stat in ipairs(duplicates) do
        weights["Spell Power"] = math.max(tonumber(weights["Spell Power"]) or 0, tonumber(weights[stat]) or 0)
        character.confirmed["Spell Power"] = "Spell Power"
        weights[stat], character.confirmed[stat] = nil, nil
    end
    for stat, label in pairs(character.confirmed) do
        if not known[stat] then
            known[stat], pool[stat], titles[stat] = true, "secondary", label
            stats[#stats + 1] = stat
        end
    end
    for _, stat in ipairs(stats) do
        local value = tonumber(weights[stat]) or 0
        if weights.scale ~= 10 and value > 0 then value = math.max(1, value / 10) end
        weights[stat] = math.max(0, math.min(10, math.floor(value + 0.5)))
    end
    weights.scale = 10
    weights.armorPriority = math.max(0, math.min(10, math.floor(tonumber(weights.armorPriority) or 0)))
    if character.showMinimapButton == nil then character.showMinimapButton = true end
    minimapButton = CreateFrame("Button", "HoTStatWeightsMinimapButton", Minimap)
    minimapButton:SetSize(32, 32)
    -- Drag it around the edge of the minimap; the angle is saved per character.
    local function placeMinimapButton()
        local angle = math.rad(tonumber(character.minimapAngle) or 225)
        local radius = Minimap:GetWidth() / 2 + 5
        minimapButton:ClearAllPoints()
        minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
    end
    placeMinimapButton()
    minimapButton:RegisterForDrag("LeftButton")
    minimapButton:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            character.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx)) % 360
            placeMinimapButton()
        end)
    end)
    minimapButton:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    minimapButton:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    local icon = minimapButton:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER")
    local ring = minimapButton:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(54, 54)
    ring:SetPoint("TOPLEFT")
    minimapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    minimapButton:SetScript("OnClick", openSettings)
    minimapButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("HoT Stat Weights")
        GameTooltip:AddLine("Click to open settings.", 1, 1, 1)
        GameTooltip:AddLine("Drag to move around the minimap.", 1, 1, 1)
        GameTooltip:Show()
    end)
    minimapButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if not character.showMinimapButton then minimapButton:Hide() end
end)

local slots = {
    INVTYPE_HEAD=1, INVTYPE_NECK=2, INVTYPE_SHOULDER=3, INVTYPE_BODY=4,
    INVTYPE_CHEST=5, INVTYPE_ROBE=5, INVTYPE_WAIST=6, INVTYPE_LEGS=7,
    INVTYPE_FEET=8, INVTYPE_WRIST=9, INVTYPE_HAND=10, INVTYPE_FINGER=11,
    INVTYPE_TRINKET=13, INVTYPE_CLOAK=15, INVTYPE_WEAPON=16, INVTYPE_2HWEAPON=16,
    INVTYPE_WEAPONMAINHAND=16, INVTYPE_WEAPONOFFHAND=17, INVTYPE_SHIELD=17,
    INVTYPE_HOLDABLE=17, INVTYPE_RANGED=18, INVTYPE_RANGEDRIGHT=18,
    INVTYPE_THROWN=18, INVTYPE_RELIC=18,
}

local function rollName(label)
    local name = label:lower():gsub("^%s+", ""):gsub("%s+$", "")
    return (aliases[name] or name):lower()
end

-- Roll ranges. HoT adds them to item tooltips only while its "show roll ranges without Alt" setting
-- (GetItemRollRangesAlwaysShown, cvar itemRollRangesAlwaysShown) is on or Alt is held. Read them from a
-- hidden tooltip, turning the setting on only while that tooltip is built, so the player's own setting and
-- HoT's visible tooltips stay as they are.
local function rangesShown()
    if GetItemRollRangesAlwaysShown then return GetItemRollRangesAlwaysShown() and true or false end
    local ok, value = pcall(GetCVar, "itemRollRangesAlwaysShown")
    return ok and tostring(value) == "1"
end

local function setRangesShown(on)
    if SetItemRollRangesAlwaysShown then
        SetItemRollRangesAlwaysShown(on)
    else
        pcall(SetCVar, "itemRollRangesAlwaysShown", on and "1" or "0")
    end
end

local scanner
local function scanRolls(link)
    scanner = scanner or CreateFrame("GameTooltip", "HoTBuildRollScanner", UIParent, "GameTooltipTemplate")
    local wasShown = rangesShown()
    if not wasShown then setRangesShown(true) end
    scanner:SetOwner(UIParent, "ANCHOR_NONE")
    scanner:ClearLines()
    local ok = pcall(scanner.SetHyperlink, scanner, link)
    if not wasShown then setRangesShown(false) end
    local rows, readable, rolls = {}, 0, {}
    if ok then rows, readable, rolls = readAltRanges(scanner) end
    scanner:Hide()
    return rows, readable, rolls
end

local armorSlots = {INVTYPE_HEAD=true, INVTYPE_SHOULDER=true, INVTYPE_CHEST=true, INVTYPE_ROBE=true,
    INVTYPE_WRIST=true, INVTYPE_HAND=true, INVTYPE_WAIST=true, INVTYPE_LEGS=true, INVTYPE_FEET=true}
local function score(link, total)
    local name, _, _, _, _, _, subtype, _, loc = GetItemInfo(link)
    if not name then return end
    local values = GetItemStats(link)
    if not values then return end
    local sum = 0
    local spellPower
    for token, value in pairs(values) do
        local stat = registerStat(token)
        if stat and (pool[stat] == "main" or character.confirmed[stat]) and weights[stat] > 0 and type(value) == "number" then
            if stat == "Spell Power" then
                spellPower = math.max(spellPower or 0, value)
            else
                sum = sum + weights[stat] * value / total[pool[stat]]
            end
        end
    end
    for stat in pairs(character.confirmed) do
        if (stat:sub(1,5) == "roll:" or (stat == "Spell Power" and not spellPower)) and weights[stat] > 0 then
            local _, _, rolls = scanRolls(link)
            for _, roll in ipairs(rolls) do
                local name = rollName(roll.label)
                local key = "roll:" .. name
                if name == "spell power" then
                    spellPower = spellPower or roll.value
                elseif character.confirmed[key] then
                    sum = sum + weights[key] * roll.value / total.secondary
                end
            end
            break
        end
    end
    if spellPower and character.confirmed["Spell Power"] and weights["Spell Power"] > 0 then
        sum = sum + weights["Spell Power"] * spellPower / total.secondary
    end
    local armor = values.RESISTANCE0_NAME or values.ITEM_MOD_ARMOR_SHORT or 0
    sum = sum + armor * weights.armorPriority / 100
    if armorSlots[loc] and weights.armorType == subtype then return sum * 1.10 end
    return sum
end

local function equipped(slot, total)
    local link = GetInventoryItemLink("player", slot)
    if link then return score(link, total), link end
    if not GetInventoryItemID("player", slot) then return 0 end
end

local function baseline(link, loc, slot, total)
    local first, firstLink = equipped(slot, total)
    if first == nil or firstLink == link then return first end
    if loc == "INVTYPE_FINGER" or loc == "INVTYPE_TRINKET" then
        local other, otherLink = equipped(slot + 1, total)
        if other == nil or otherLink == link then return other end
        return math.min(first, other)
    end
    if slot == 16 or slot == 17 then
        local main = GetInventoryItemLink("player", 16)
        local mainLoc = main and select(9, GetItemInfo(main))
        local dual = CanDualWield and CanDualWield()
        local off, offLink = equipped(17, total)
        if offLink == link then return off end
        -- An equipped two-hander plus an off-hand indicates a dual-wield two-hand setup.
        local twoHandPair = mainLoc == "INVTYPE_2HWEAPON" and offLink
        if loc == "INVTYPE_2HWEAPON" and not twoHandPair then
            if off == nil then return end
            return first + off
        elseif (loc == "INVTYPE_WEAPON" and dual and mainLoc ~= "INVTYPE_2HWEAPON") or
                (loc == "INVTYPE_2HWEAPON" and twoHandPair) then
            if off == nil then return end
            return math.min(first, off)
        elseif slot == 17 and mainLoc == "INVTYPE_2HWEAPON" and not offLink then
            return score(main, total)
        end
    end
    return first
end

local function addBuildScore(tip, link)
    if not weights then return end
    local total = weightTotals()
    local loc = select(9, GetItemInfo(link))
    local slot = slots[loc]
    if not slot then return end
    local value = score(link, total)
    if total.main == 0 and total.secondary == 0 and weights.armorPriority == 0 then return end
    if value == nil then return end
    local current = baseline(link, loc, slot, total)
    local text = string.format("%.1f", value)
    tip.hotBuildPoints = text
    if current ~= nil and tip ~= ShoppingTooltip1 and tip ~= ShoppingTooltip2 then
        local difference = value - current
        local color = difference > 0 and "6de681" or difference < 0 and "ff7777" or "aaaaaa"
        local change = current > 0 and string.format("%+.1f%%", difference * 100 / current)
            or string.format("%+.1f pts", difference)
        text = string.format("%s   |cff%s(%s)|r", text, color, change)
    end
    tip:AddDoubleLine("Build Score", text, 1, 0.82, 0.35, 1, 1, 1)
    tip.hotBuildRow = tip:NumLines()
end

local frame = CreateFrame("Frame")

-- Use the same slot comparison as the tooltip, including rings and weapon pairs.
local orangeRoll = 90
local function displayedPercent(value)
    return tonumber(string.format("%.0f", value))
end
local function rollPercent(roll)
    if roll.high > roll.low then
        return 100 * ((roll.baseValue or roll.value) - roll.low) / (roll.high - roll.low)
    end
end
local function overallRoll(rolls)
    local sum, count = 0, 0
    for _, roll in ipairs(rolls) do
        local percent = rollPercent(roll)
        if percent then sum, count = sum + percent, count + 1 end
    end
    if count > 0 then return sum / count end
end
do
    local goldByLink = {}
    local catalystTip
    local function matchesCatalyst(link, bag, slot, selected)
        local name, _, _, _, _, _, _, _, equipLoc = GetItemInfo(link)
        if name and (not equipLoc or equipLoc == "") then return false end
        if GetItemStatGroup and not selected:match("^Catalyst:") then
            local _, group = GetItemStatGroup(link)
            if catalystNames[group] == selected then return true end
            if catalystNames[group] then return false end
        end
        catalystTip = catalystTip or CreateFrame("GameTooltip", "HoTStatWeightsCatalystScanner", UIParent, "GameTooltipTemplate")
        catalystTip:SetOwner(UIParent, "ANCHOR_NONE")
        catalystTip:ClearLines()
        catalystTip:SetBagItem(bag, slot)
        local matches = false
        for i = 2, catalystTip:NumLines() do
            local line = _G[catalystTip:GetName() .. "TextLeft" .. i]
            local value = line and line:GetText()
            if value then
                value = value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%s*(.-)%s*$")
                if catalystNames[value] == selected then
                    matches = true
                    break
                end
            end
        end
        catalystTip:Hide()
        return matches
    end
    local catalystShineCount = 0
    local function markCatalyst(button, link, bag, slot)
        if not AutoCastShine_AutoCastStart or not AutoCastShine_AutoCastStop then return end
        local selected = character.highlightCatalyst and catalystNames[character.selectedCatalyst]
        local matches = selected and link and matchesCatalyst(link, bag, slot, selected)
        local shine = button.hotCatalystShine
        if matches then
            if not shine then
                catalystShineCount = catalystShineCount + 1
                shine = CreateFrame("Frame", "HoTStatWeightsCatalystShine" .. catalystShineCount,
                    button, "AutoCastShineTemplate")
                shine:ClearAllPoints()
                shine:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
                shine:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
                shine:EnableMouse(false)
                button.hotCatalystShine = shine
            end
            if not shine.hotCatalystActive then
                AutoCastShine_AutoCastStart(shine)
                if not shine.hotCatalystBoost then
                    local boost = CreateFrame("Frame", nil, shine)
                    boost:SetAllPoints(shine)
                    -- Two 62.5% layers bring the nominal intensity from 1.5x to 2.25x.
                    boost:SetAlpha(0.625)
                    for i = 1, 16 do
                        local spark = _G[shine:GetName() .. i]
                        if spark and spark:GetTexture() then
                            for layer = 1, 2 do
                                local light = boost:CreateTexture(nil, "OVERLAY", nil, layer)
                                light:SetTexture(spark:GetTexture())
                                light:SetTexCoord(spark:GetTexCoord())
                                light:SetAllPoints(spark)
                                light:SetBlendMode("ADD")
                                light:SetVertexColor(spark:GetVertexColor())
                                light:SetAlpha(spark:GetAlpha())
                            end
                        end
                    end
                    shine.hotCatalystBoost = boost
                end
                shine.hotCatalystBoost:Show()
                shine.hotCatalystActive = true
            end
        elseif shine and shine.hotCatalystActive then
            shine.hotCatalystBoost:Hide()
            AutoCastShine_AutoCastStop(shine)
            shine.hotCatalystActive = nil
        end
    end
    local function goldRoll(link)
        if not link or not slots[select(9, GetItemInfo(link))] then return false end
        if goldByLink[link] == nil then
            local _, _, rolls = scanRolls(link)
            local average = overallRoll(rolls)
            goldByLink[link] = average ~= nil and displayedPercent(average) >= orangeRoll
            if #rolls == 0 and GetItemStatGroup then GetItemStatGroup(link) end
        end
        return goldByLink[link]
    end
    local function mark(button, bag, slot, totals, results)
        if not button then return end
        local link = GetContainerItemLink(bag, slot)
        markCatalyst(button, link, bag, slot)
        if character.hideBagArrows then
            if button.hotGoldRoll then button.hotGoldRoll:Hide() end
            if button.hotBuildUpgrade then button.hotBuildUpgrade:Hide() end
            return
        end
        local gold = button.hotGoldRoll
        if goldRoll(link) then
            if not gold then
                gold = button:CreateTexture(nil, "OVERLAY", nil, 7)
                gold:SetTexture("Interface\\AddOns\\HoT_StatWeights\\GoldRollArrow")
                gold:SetSize(16, 16)
                gold:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
                button.hotGoldRoll = gold
            end
            gold:Show()
        elseif gold then
            gold:Hide()
        end
        local better = link and results[link]
        if link and better == nil then
            local loc = select(9, GetItemInfo(link))
            local slot = slots[loc]
            local value = slot and score(link, totals)
            local current = value and value > 0 and baseline(link, loc, slot, totals)
            better = type(current) == "number" and value > current
            results[link] = better
        end
        local arrow = button.hotBuildUpgrade
        if better then
            if not arrow then
                arrow = button:CreateTexture(nil, "OVERLAY", nil, 7)
                arrow:SetTexture("Interface\\CraftingFrame\\UpgradeArrow")
                arrow:SetSize(15, 17)
                arrow:SetPoint("TOPRIGHT", button, "TOPRIGHT", -1, -1)
                arrow:SetVertexColor(0, 1, 0)
                button.hotBuildUpgrade = arrow
            end
            arrow:Show()
        elseif arrow then
            arrow:Hide()
        end
    end

    local function queue()
        bagRefresh:Show()
    end
    local function watch(container)
        if container and not container.hotBuildWatching then
            container:HookScript("OnShow", queue)
            container.hotBuildWatching = true
        end
    end
    bagRefresh:SetScript("OnUpdate", function(self)
        self:Hide()
        if not weights then return end
        local totals, results = weightTotals(), {}
        local elv = _G.ElvUI_ContainerFrame
        watch(elv)
        if elv and elv:IsVisible() and elv.Bags then
            for bag = 0, NUM_BAG_SLOTS do
                local buttons = elv.Bags[bag]
                if buttons then
                    for slot = 1, GetContainerNumSlots(bag) do
                        mark(buttons[slot], bag, slot, totals, results)
                    end
                end
            end
        end
        for i = 1, NUM_CONTAINER_FRAMES do
            local name = "ContainerFrame" .. i
            local container = _G[name]
            watch(container)
            if container and container:IsVisible() then
                local bag = container:GetID()
                if bag >= 0 and bag <= NUM_BAG_SLOTS then
                    for index = 1, GetContainerNumSlots(bag) do
                        local button = _G[name .. "Item" .. index]
                        if button then mark(button, bag, button:GetID(), totals, results) end
                    end
                end
            end
        end
    end)
    bagRefresh:SetScript("OnEvent", function(_, event, itemId)
        if event == "HOT_ITEM_STAT_GROUP_UPDATE" then
            for link in pairs(goldByLink) do
                if tonumber(link:match("item:(%d+)")) == tonumber(itemId) then goldByLink[link] = nil end
            end
        elseif event == "BAG_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
            wipe(goldByLink)
        end
        queue()
    end)
    for _, event in ipairs({"PLAYER_ENTERING_WORLD", "BAG_UPDATE", "PLAYER_EQUIPMENT_CHANGED",
            "GET_ITEM_INFO_RECEIVED", "HOT_ITEM_STAT_GROUP_UPDATE"}) do
        pcall(bagRefresh.RegisterEvent, bagRefresh, event)
    end
end

readAltRanges = function(tip)
    local rows = {}
    local rolls = {}
    local readable = 0
    for i = 1, tip:NumLines() do
        local parts = {}
        for _, side in ipairs({"Left", "Right"}) do
            local font = _G[tip:GetName() .. "Text" .. side .. i]
            local text = font and font:IsShown() and font:GetText()
            if text then parts[#parts + 1] = text end
        end
        local line = table.concat(parts, " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        if line:match("^Stat Weights") or line == "Stat Rolls" then break end
        if line:find("%S") then readable = readable + 1 end
        local normalized = line:gsub("–", "-"):gsub("—", "-")
        local prefix, low, high, suffix = normalized:match("^(.-)%s*[%(%[]%s*([%+%-]?%d+%.?%d*)%%?%s*%-%s*([%+%-]?%d+%.?%d*)%%?%s*[%)%]](.*)$")
        if prefix then
            rows[#rows + 1] = line
            local before, amount, after = prefix:match("^(.-)([%+%-]?%d+%.?%d*)(.*)$")
            local value = tonumber(amount)
            low, high = tonumber(low), tonumber(high)
            local baseValue = value
            local isDps = prefix:lower():find("damage per second", 1, true)
            if value then
                local bonus = suffix:match("^%s*%+%s*(%d+%.?%d*)")
                if bonus then
                    baseValue = tonumber(string.format("%.1f", value - tonumber(bonus)))
                end
            end
            if baseValue and low <= baseValue and baseValue <= high then
                local label = (before .. after):gsub("^%s*%+?%s*", ""):gsub("%s+$", ""):gsub("%s+", " ")
                if isDps then label = "DPS" end
                if label ~= "" then
                    rolls[#rolls + 1] = {label = label, value = value, baseValue = baseValue, low = low, high = high}
                end
            end
        end
    end
    return rows, readable, rolls
end

local function rollColor(percent)
    if percent >= orangeRoll then return "ff8000" end
    if percent >= 70 then return "a335ee" end
    if percent >= 50 then return "0070dd" end
    if percent >= 30 then return "1eff00" end
    if percent >= 15 then return "ffffff" end
    return "9d9d9d"
end

local function addRollRow(tip, label, prefix, value, r, g, b)
    local artifact = ITEM_QUALITY_COLORS[6]
    if not value then
        local fixed = prefix ~= "" and (artifact.hex .. prefix .. "|rFixed") or "Fixed"
        tip:AddDoubleLine(label, fixed, r, g, b, 1, 1, 1)
        return
    end
    local percent = displayedPercent(value)
    local color = rollColor(percent)
    local width, gap = 54, 9
    tip:AddDoubleLine(label, " ", r, g, b, 1, 1, 1)
    local row = tip:NumLines()
    local anchor = _G[tip:GetName() .. "TextRight" .. row]
    if not anchor then return end
    tip.hotBars = tip.hotBars or {}
    local bar = tip.hotBars[row]
    if not bar then
        bar = CreateFrame("Frame", nil, tip)
        bar:SetSize(width, 7)
        local track = bar:CreateTexture(nil, "BACKGROUND")
        track:SetTexture(0.06, 0.06, 0.07, 1)
        track:SetAllPoints()
        bar.fill = bar:CreateTexture(nil, "ARTWORK")
        bar.fill:SetPoint("LEFT", 1, 0)
        bar.fill:SetHeight(5)
        bar.percent = bar:CreateFontString(nil, "OVERLAY")
        bar.maximum = bar:CreateFontString(nil, "OVERLAY")
        bar.maximum:SetPoint("RIGHT", bar, "LEFT", -gap, 0)
        tip.hotBars[row] = bar
    end
    bar:ClearAllPoints()
    bar.percent:SetFont(anchor:GetFont())
    bar.maximum:SetFont(anchor:GetFont())
    bar.maximum:SetTextColor(artifact.r, artifact.g, artifact.b)
    bar.maximum:SetText(prefix:match("^%S*"))
    bar.percent:SetText("100%")
    local column = math.ceil(bar.percent:GetStringWidth())
    bar:SetPoint("RIGHT", anchor, "RIGHT", -column-gap, 0)
    bar.percent:SetPoint("RIGHT", anchor, "RIGHT")
    bar.percent:SetFormattedText("|cff%s%d%%|r", color, percent)
    -- Let the native tooltip measure an invisible ASCII run. The visible columns are separate regions.
    bar.anchor = anchor
    bar.originalAlpha = anchor:GetAlpha()
    anchor:SetAlpha(0)
    anchor:SetText("0000")
    local unit = math.max(1, anchor:GetStringWidth()/4)
    local needed = math.max(28, bar.maximum:GetStringWidth()) + gap*2 + width + column
    anchor:SetText(string.rep("0", math.ceil(needed/unit)))
    bar.fill:SetTexture(tonumber(color:sub(1,2),16)/255, tonumber(color:sub(3,4),16)/255,
        tonumber(color:sub(5,6),16)/255, 1)
    if percent > 0 then
        bar.fill:SetWidth((width-2) * math.min(percent, 100) / 100)
        bar.fill:Show()
    else
        bar.fill:Hide()
    end
    bar:Show()
end

local function displayRolls(tip, rolls)
    if not rolls or tip.hotRollPositions then return end
    tip.hotRollPositions = true
    tip:AddLine(" ")
    if not (weights and character.compactMode) then
        tip:AddLine("Stat Rolls", 0.7, 0.8, 1)
        for _, roll in ipairs(rolls) do
            local percent = rollPercent(roll)
            local label = roll.label:lower():find("damage per second", 1, true) and "DPS" or roll.label
            addRollRow(tip, label, string.format("%g-%g   ", roll.low, roll.high), percent, 1, 1, 1)
        end
        tip:AddLine(" ")
    end
    addRollRow(tip, "Overall Roll", "", overallRoll(rolls), 1, 0.82, 0.35)
end

local function captureRolls(tip)
    local _, link = tip:GetItem()
    if not link then return end
    local _, _, rolls = scanRolls(link)
    if #rolls == 0 then
        -- HoT asks the server for an item's roll data the first time it's needed. GetItemStatGroup marks the
        -- item so HOT_ITEM_STAT_GROUP_UPDATE fires when the data arrives (see the event handler below).
        if GetItemStatGroup then GetItemStatGroup(link) end
        return
    end
    local loc = select(9, GetItemInfo(link))
    if weights and slots[loc] then
        local names = {}
        for token in pairs(GetItemStats(link) or {}) do
            local stat = registerStat(token)
            if stat then
                names[rollName(titles[stat] or stat)] = stat
                if type(_G[token]) == "string" then names[rollName(_G[token])] = stat end
            end
        end
        local changed = false
        for _, roll in ipairs(rolls) do
            local name = rollName(roll.label)
            local key = names[name]
            if roll.high > roll.low and name ~= "armor" and name ~= "dps"
                and pool[key] ~= "main" and pool[roll.label] ~= "main" then
                local fallback = "roll:" .. name
                if name == "spell power" then
                    key = "Spell Power"
                elseif character.confirmed[fallback] or not key then
                    key = fallback
                end
                if not character.confirmed[key] then
                    character.confirmed[key] = titles[key] or (known[key] and key) or roll.label
                    if not known[key] then
                        known[key], pool[key], titles[key] = true, "secondary", roll.label
                        stats[#stats + 1] = key
                        weights[key] = 0
                    end
                    changed = true
                end
            end
        end
        if changed then refreshCatalog() end
    end
    displayRolls(tip, rolls)
    return true
end

local function tooltip(tip)
    if tip.hotRollShown then return end
    local _, link = tip:GetItem()
    if not link or select(9, GetItemInfo(link)) == "INVTYPE_TABARD" then return end
    tip.hotRollShown = true
    tip.hotAltRead = captureRolls(tip)
    tip.hotRangeAttempts = 0
    addBuildScore(tip, link)
end

-- Roll data can arrive from the server a moment after the first hover: try again a few times.
local function pollAlt(tip, elapsed)
    if not tip.hotRollShown or tip.hotAltRead then return end
    if tip.hotRangeAttempts >= 20 then return end
    tip.hotAltWait = (tip.hotAltWait or 0) + elapsed
    if tip.hotAltWait < 0.25 then return end
    tip.hotAltWait = 0
    tip.hotRangeAttempts = tip.hotRangeAttempts + 1
    tip.hotAltRead = captureRolls(tip)
    if tip.hotAltRead then tip:Show() end
end

local hookedTips = {}

-- Roll data arrived for an item: show its rolls in any open tooltip that is still waiting for them.
local rollData = CreateFrame("Frame")
pcall(rollData.RegisterEvent, rollData, "HOT_ITEM_STAT_GROUP_UPDATE")
rollData:SetScript("OnEvent", function(_, _, itemId)
    for _, tip in ipairs(hookedTips) do
        if tip:IsShown() and tip.hotRollShown and not tip.hotAltRead then
            local _, link = tip:GetItem()
            if link and tonumber(link:match("item:(%d+)")) == tonumber(itemId) then
                tip.hotAltRead = captureRolls(tip)
                if tip.hotAltRead then tip:Show() end
            end
        end
    end
end)

frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function()
    for _, tip in ipairs({GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2}) do
        tip:HookScript("OnTooltipCleared", function(t)
            if t.hotBars then
                for _, bar in pairs(t.hotBars) do
                    if bar.anchor then
                        bar.anchor:SetAlpha(bar.originalAlpha)
                        bar.anchor = nil
                    end
                    bar:Hide()
                end
            end
            t.hotBuildRow, t.hotBuildPoints = nil, nil
            t.hotRollShown = nil
            t.hotRollPositions, t.hotAltRead, t.hotAltWait = nil, nil, nil
        end)
        hookedTips[#hookedTips + 1] = tip
        tip:HookScript("OnTooltipSetItem", tooltip)
        -- The setter identifies the actual equipment slot even when a bag copy has the same link.
        hooksecurefunc(tip, "SetInventoryItem", function(t, unit, slot)
            if not t.hotBuildRow or not UnitIsUnit(unit, "player") or slot < 1 or slot > 19 then return end
            local right = _G[t:GetName() .. "TextRight" .. t.hotBuildRow]
            if right then right:SetText(t.hotBuildPoints) end
        end)
        tip:HookScript("OnUpdate", pollAlt)
    end
end)
