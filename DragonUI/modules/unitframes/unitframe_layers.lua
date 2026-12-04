-- Copyright (c) 2026 NeticSoul. Licensed under the MIT License; see LICENSE.

local addon = select(2, ...)

local kit = addon.UnitFrameLayersKit
local MODULE_KEY = "unitframe_layers"

local LayersModule = { initialized = false, applied = false }
LayersModule.PredictManaCost = kit.PredictManaCost

if addon.RegisterModule then
    addon:RegisterModule(MODULE_KEY, LayersModule, addon.L["Unit Frame Layers"],
        addon.L["Animated health loss, missing health and mana cost on unit frames"])
end

local BAR_FILL = kit.STATUSBAR

local layered = {}       -- unit frame -> private state
local trackedNames = {}  -- tracked name -> unit frame
local installedHooks = {}
local lastHealth = {}    -- native health bar -> last observed UnitHealth
local lastShownPower = {} -- native mana bar -> last displayed power
local lossOf = {}        -- native health bar -> loss bar
local feedbackOf = {}    -- native mana bar -> feedback widget
local fullPowerOf = {}   -- native mana bar -> full-power widget

local function isLive()
    return addon:IsModuleEnabled(MODULE_KEY)
end

local function unitFor(st)
    return st.frame.unit or st.fallbackUnit
end

local function roundAway(x)
    if x >= 0 then
        return math.floor(x + 0.5)
    end
    return math.ceil(x - 0.5)
end

function addon.UFL_ShouldShowMissingHealthForUnit(unit)
    if type(unit) ~= "string" or not UnitExists(unit) then return false end
    if unit == "pet" then return false end
    if unit:find("^partypet%d+$") or unit:find("^raidpet%d+$") then return false end
    return not UnitCanAttack("player", unit)
end

local function textFormatFor(unit)
    local key = unit
    if type(key) == "string" and key:find("^party%d+$") then
        key = "party"
    end
    local profile = addon.db and addon.db.profile
    local frames = profile and profile.unitframe
    local entry = frames and key and frames[key]
    if type(entry) == "table" and entry.textFormat then
        return entry.textFormat
    end
    return "both"
end

local function updateMissingText(st, health, maxHealth)
    local label = st.missingText
    if not label then return end
    local cfg = addon:GetModuleConfig(MODULE_KEY)
    local missing = maxHealth - health
    local unit = unitFor(st)
    if not (cfg and cfg.missing_health == true and missing > 0
        and addon.UFL_ShouldShowMissingHealthForUnit(unit)) then
        label:Hide()
        return
    end

    local ts = addon.TextSystem
    local amount = missing
    if ts and ts.AbbreviateLargeNumbers then
        amount = ts.AbbreviateLargeNumbers(missing)
    end
    label:SetText("-" .. amount)

    local fmt = textFormatFor(unit)
    if fmt ~= st.anchoredFormat then
        local bar = st.frame.DragonUI_HealthBar or st.healthBar
        label:ClearAllPoints()
        if fmt == "both" then
            label:SetPoint("CENTER", bar, "CENTER", 0, 0)
            label:SetJustifyH("CENTER")
        else
            label:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
            label:SetJustifyH("RIGHT")
        end
        st.anchoredFormat = fmt
    end
    label:Show()
end

local function paint(st)
    local native = st.healthBar
    local health = native:GetValue()
    local _, maxHealth = native:GetMinMaxValues()
    if not maxHealth or maxHealth <= 0 then return end

    updateMissingText(st, health, maxHealth)
end

local SPELLCAST_EVENTS = {
    UNIT_SPELLCAST_START = true,
    UNIT_SPELLCAST_STOP = true,
    UNIT_SPELLCAST_FAILED = true,
    UNIT_SPELLCAST_SUCCEEDED = true,
}

local function placeManaCost(st)
    local seg = st.manaCost
    local cost = st.cost or 0
    local bar = st.frame.DragonUI_ManaBar or st.manaBar
    local _, barMax = bar:GetMinMaxValues()
    if cost == 0 or not barMax or barMax <= 0 then
        seg:Hide()
        return
    end
    local fill = bar:GetStatusBarTexture()
    seg:ClearAllPoints()
    seg:SetPoint("TOPLEFT", fill, "TOPRIGHT", 0, 0)
    seg:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT", 0, 0)
    seg:SetWidth(cost / barMax * bar:GetWidth())
    seg:Show()
end

-- The bar fields this taints are rewritten by Blizzard's secure updater before any secure read.
local function settleManaCost(st)
    UnitFrameManaBar_Update(st.manaBar, unitFor(st))
    placeManaCost(st)
end

-- A remembered cost survives while the unit keeps casting anything, even another spell.
local function keepOrDropCost(st)
    local unit = unitFor(st)
    if not (st.cost and unit and UnitCastingInfo(unit)) then
        st.cost = nil
    end
end

-- The client knows the real cost of every spell the player has; the share table only lists some NPC spells.
local function ownSpellCost(spellName, rank)
    if not spellName then return nil end
    local _, _, _, cost, _, powerType = GetSpellInfo((rank and rank ~= "") and (spellName .. "(" .. rank .. ")") or spellName)
    if not cost then
        _, _, _, cost, _, powerType = GetSpellInfo(spellName)
    end
    if cost and cost > 0 and powerType == 0 then return cost end
    return nil
end

local function onSpellcast(st, event, caster)
    local spellName, rank, _, _, startTime, endTime = UnitCastingInfo(caster)
    if event == "UNIT_SPELLCAST_START" and startTime ~= endTime then
        local unit = unitFor(st)
        local amount
        if UnitIsPlayer(unit) then
            amount = ownSpellCost(spellName, rank)
        else
            amount = kit.PredictManaCost(unit, spellName)
        end
        if not amount or st.manaBar.powerType ~= 0 then
            amount = 0
        end
        st.cost = amount
    else
        keepOrDropCost(st)
    end
    settleManaCost(st)
end

local function buildElements(st, frame)
    local box = CreateFrame("Frame", nil, frame)
    box:SetAllPoints(frame)
    box:SetFrameLevel(1)

    st.manaCost = box:CreateTexture(nil, "BORDER")
    st.manaCost:SetTexture(BAR_FILL)
    st.manaCost:SetVertexColor(0.0, 0.447, 1.0)
    st.manaCost:Hide()
end

local function addPlayerExtras(st, frame, native, mana)
    local cfg = addon:GetModuleConfig(MODULE_KEY)
    if not (cfg and cfg.animated_loss == false) then
        st.lossBar = kit.NewLossBar(frame, native)
        lossOf[native] = st.lossBar
    end
    if cfg and cfg.builder_spender and mana then
        feedbackOf[mana], fullPowerOf[mana] = kit.NewPowerWidgets(frame, mana)
    end
end

local function takeOverUpdates(st)
    local native, mana = st.healthBar, st.manaBar
    if not st.savedUpdates then
        st.savedUpdates = true
        st.oldHealthUpdate = native:GetScript("OnUpdate")
        st.oldManaUpdate = mana and mana:GetScript("OnUpdate")
    end
    -- Bars that got their OnUpdate before the hooks existed still point at the unhooked function.
    native:SetScript("OnUpdate", UnitFrameHealthBar_OnUpdate)
    if mana then
        mana:SetScript("OnUpdate", UnitFrameManaBar_OnUpdate)
    end
end

local function fallbackUnitFor(name)
    local slot = name:match("^PartyMemberFrame(%d+)$")
    if slot then return "party" .. slot end
    slot = name:match("^PartyMemberFrame(%d+)PetFrame$")
    if slot then return "partypet" .. slot end
    return nil
end

local function attach(frame)
    if not frame then return nil end
    local known = layered[frame]
    if known then return known end
    local name = frame.GetName and frame:GetName()
    if not name then return nil end

    local native = frame.healthbar or _G[name .. "HealthBar"]
    local fallbackUnit = not frame.unit and fallbackUnitFor(name) or nil
    local unit = frame.unit or fallbackUnit
    if not native or not unit then return nil end
    local mana = frame.manabar or _G[name .. "ManaBar"]

    local st = { frame = frame, name = name, healthBar = native, manaBar = mana, fallbackUnit = fallbackUnit }
    local shownBar = frame.DragonUI_HealthBar or native

    buildElements(st, frame)

    if unit == "player" or unit == "target" then
        st.hasCostOverlay = true
        st.manaCost:ClearAllPoints()
        for event in pairs(SPELLCAST_EVENTS) do
            frame:RegisterEvent(event)
        end
    else
        st.manaCost:Hide()
    end

    frame:RegisterEvent("UNIT_MAXHEALTH")

    -- A player frame first seen in a vehicle ("vehicle" token) never gets the player extras.
    if unit == "player" then
        addPlayerExtras(st, frame, native, mana)
    end

    if not st.missingText then
        local label = shownBar:CreateFontString(nil, "OVERLAY", "TextStatusBarText")
        label:SetTextColor(1, 0.3, 0.3)
        label:SetPoint("RIGHT", shownBar, "RIGHT", -4, 0)
        label:SetJustifyH("RIGHT")
        label:Hide()
        st.missingText = label
    end

    takeOverUpdates(st)

    layered[frame] = st
    trackedNames[name] = frame

    paint(st)
    return st
end

local EAGER_FRAMES = {
    "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame", "TargetFrameToT", "FocusFrameToT",
}
for i = 1, 4 do
    EAGER_FRAMES[#EAGER_FRAMES + 1] = "PartyMemberFrame" .. i
end
for i = 1, 4 do
    EAGER_FRAMES[#EAGER_FRAMES + 1] = "PartyMemberFrame" .. i .. "PetFrame"
end

-- Blizzard post-hooks are permanent; each one is inert while the module is off.

local function skipBar(bar)
    if bar.disconnected or bar.lockValues then return true end
    local unit = bar.unit
    if not unit then return true end
    return bar.ignoreNoUnit and not UnitGUID(unit)
end

local function afterHealthTick(bar)
    if not isLive() or skipBar(bar) then return end
    local current = UnitHealth(bar.unit)
    local previous = lastHealth[bar]
    if previous == nil then
        previous = bar.currValue or current
        lastHealth[bar] = previous
    end
    local loss = lossOf[bar]
    if current ~= previous then
        if loss then
            kit.LossHealthChanged(loss, previous, current)
        end
        local owner = layered[bar:GetParent()]
        if owner then
            paint(owner)
        end
        lastHealth[bar] = current
    end
    if loss then
        kit.LossStep(loss, current)
    end
end

local function afterManaTick(bar)
    if not isLive() or skipBar(bar) then return end
    local shown = UnitPower(bar.unit, bar.powerType)
    local owner = layered[bar:GetParent()]
    local cost = owner and owner.cost
    if cost then
        shown = shown - roundAway(cost)
    end
    -- Only write on a real difference: every write touches Blizzard's bar from addon code.
    if bar:GetValue() ~= shown or bar.forceUpdate then
        if bar.forceUpdate then
            bar.forceUpdate = nil
        end
        bar:SetValue(shown)
        bar.currValue = shown
        TextStatusBar_UpdateTextString(bar)
    end
    local before = lastShownPower[bar] or 0
    if before ~= shown then
        local fb = feedbackOf[bar]
        if fb then
            kit.FeedbackChanged(fb, before, shown)
        end
        local fp = fullPowerOf[bar]
        if fp and fp.active then
            kit.FullPowerChanged(fp, shown)
        end
        lastShownPower[bar] = shown
    end
end

-- Health bars get every unit's UNIT_HEALTH/UNIT_MAXHEALTH; Blizzard ignores the ones not for bar.unit.
local function afterHealthUpdate(bar, unit)
    if not bar or unit ~= bar.unit or not isLive() then return end
    local loss = lossOf[bar]
    if loss then
        kit.LossSyncRange(loss)
    end
    local owner = layered[bar:GetParent()]
    if owner then
        paint(owner)
    end
end

local function afterFrameUpdate(frame)
    if not isLive() then return end
    local st = layered[frame]
    if not st then return end
    paint(st)
    -- Elsewhere this would only repeat the UnitFrameManaBar_Update that UnitFrame_Update just ran.
    if st.manaBar and st.hasCostOverlay then
        keepOrDropCost(st)
        settleManaCost(st)
    end
end

-- The player's bar also gets other units' max-power events; only its own unit may set the maximum.
local function afterManaUpdate(bar, unit)
    if not isLive() or not bar or not unit or bar.lockValues or unit ~= bar.unit then return end
    local fp = fullPowerOf[bar]
    if fp then
        kit.FullPowerSetMax(fp, UnitPowerMax(unit, bar.powerType))
    end
    local fb = feedbackOf[bar]
    -- Reseeded on a power swap so a shapeshift is not animated as a spend or a gain.
    if fb and unit == "player" and kit.PowerWidgetsFollow(fb, fp) then
        lastShownPower[bar] = UnitPower(unit, bar.powerType)
    end
end

local function afterFrameEvent(frame, event, eventUnit)
    if not isLive() then return end
    local st = layered[frame] or attach(frame)
    if not st then return end
    local unit = unitFor(st)
    -- No RegisterUnitEvent in 3.3.5a: each frame hears every unit's UNIT_* events, paint reads only its own.
    if not (eventUnit and unit and eventUnit ~= unit and strfind(event, "^UNIT_")) then
        paint(st)
    end
    if SPELLCAST_EVENTS[event] and st.manaBar and eventUnit then
        if unit and UnitIsUnit(eventUnit, unit) then
            onSpellcast(st, event, eventUnit)
        end
    end
end

-- Blizzard global, diagnostic key, post-hook.
local HOOKS = {
    { "UnitFrameHealthBar_OnUpdate", "UnitFrameHealthBar_OnUpdate_override", afterHealthTick },
    { "UnitFrameManaBar_OnUpdate", "UnitFrameManaBar_OnUpdate_override", afterManaTick },
    { "UnitFrameHealthBar_Update", "UnitFrameHealthBar_Update", afterHealthUpdate },
    { "UnitFrame_Update", "UnitFrame_Update", afterFrameUpdate },
    { "UnitFrameManaBar_Update", "UnitFrameManaBar_Update", afterManaUpdate },
    { "UnitFrame_OnEvent", "UnitFrame_OnEvent", afterFrameEvent },
}

local function installHooks()
    for i = 1, #HOOKS do
        local global, key, post = HOOKS[i][1], HOOKS[i][2], HOOKS[i][3]
        if not installedHooks[key] and type(_G[global]) == "function" then
            hooksecurefunc(global, post)
            installedHooks[key] = true
        end
    end
end

local function showPowerWidgets(st, shown)
    local mana = st.manaBar
    if not mana then return end
    local feedback, fullPower = feedbackOf[mana], fullPowerOf[mana]
    if feedback then
        if shown then feedback.frame:Show() else feedback.frame:Hide() end
    end
    if fullPower then
        if shown then fullPower.frame:Show() else fullPower.frame:Hide() end
    end
end

-- attach() returns a cached frame as is, so a frame restored earlier needs its live parts back.
local function reattach(st)
    if not st.restored then return end
    st.restored = nil
    takeOverUpdates(st)
    showPowerWidgets(st, true)
    paint(st)
end

local function applyLayers()
    if LayersModule.applied then return end
    installHooks()
    for i = 1, #EAGER_FRAMES do
        local frame = _G[EAGER_FRAMES[i]]
        if frame then
            attach(frame)
        end
    end
    for _, frame in pairs(trackedNames) do
        local st = layered[frame]
        if st then reattach(st) end
    end
    LayersModule.applied = true
    LayersModule.initialized = true
end

-- Leaves the UNIT_* registrations (inert extra traffic) and the attached state alone.
local function restoreFrame(st)
    st.manaCost:Hide()
    if st.missingText then
        st.missingText:Hide()
    end
    if st.lossBar then
        kit.LossCancel(st.lossBar)
    end
    showPowerWidgets(st, false)
    if st.savedUpdates then
        st.healthBar:SetScript("OnUpdate", st.oldHealthUpdate)
        if st.manaBar then
            st.manaBar:SetScript("OnUpdate", st.oldManaUpdate)
        end
    end
    st.restored = true
end

local function restoreLayers()
    if not LayersModule.applied then return end
    for _, frame in pairs(trackedNames) do
        local st = layered[frame]
        if st then
            restoreFrame(st)
        end
    end
    LayersModule.applied = false
end

function addon.RefreshUnitFrameLayers()
    if isLive() then
        applyLayers()
    else
        restoreLayers()
    end
end

local bootstrap = CreateFrame("Frame")
bootstrap:RegisterEvent("PLAYER_LOGIN")
bootstrap:SetScript("OnEvent", function(self)
    if isLive() then
        applyLayers()
    end
    self:UnregisterEvent("PLAYER_LOGIN")
end)

local DIAG_TAG = "|cFF00FF00[DragonUI UFL]|r "
local DIAG_OK = "|cFF00FF00OK|r"
local DIAG_FAIL = "|cFFFF0000FAIL|r"

-- Raw print keeps the output fixed; addon:Print would add its own prefix in front of the tag.
local function emit(text)
    print(DIAG_TAG .. text)
end

local function verdict(flag)
    return flag and DIAG_OK or DIAG_FAIL
end

local function describeFrame(label, st)
    local frame, native = st.frame, st.healthBar
    local unit = unitFor(st)
    emit("Frame: " .. label)
    emit("  unit: " .. tostring(unit))
    emit("  myManaCostPredictionBar: " .. verdict(st.manaCost))
    if st.lossBar then
        emit("  AnimatedLossBar: " .. DIAG_OK)
    end
    if native then
        local current = native:GetScript("OnUpdate") == UnitFrameHealthBar_OnUpdate
        emit("  healthbar OnUpdate is UFL override: " .. verdict(current))
    end
    emit("  UNIT_MAXHEALTH registered: " .. verdict(frame:IsEventRegistered("UNIT_MAXHEALTH")))

    if unit and UnitExists(unit) then
        local _, maxHealth = native:GetMinMaxValues()
        emit("  Health: " .. tostring(native:GetValue()) .. " / " .. tostring(maxHealth))
        emit("  myIncomingHeal: " .. tostring(UnitGetIncomingHeals(unit, "player")))
        emit("  allIncomingHeal: " .. tostring(UnitGetIncomingHeals(unit)))
        emit("  totalAbsorb: " .. tostring(UnitGetTotalAbsorbs(unit)))
        emit("  HoT heal prediction attached: "
            .. verdict((st.frame.DragonUI_HealthBar or native).healPrediction))
    end
end

function addon.DiagnoseUnitFrameLayers()
    emit("=== UnitFrameLayers Diagnostic ===")
    emit("Module enabled: " .. verdict(isLive()))
    emit("Module applied: " .. verdict(LayersModule.applied))
    emit("Module initialized: " .. verdict(LayersModule.initialized))
    local cfg = addon:GetModuleConfig(MODULE_KEY)
    emit("Config table: " .. verdict(cfg))
    if cfg then
        emit("  animated_loss: " .. tostring(cfg.animated_loss))
        emit("  builder_spender: " .. tostring(cfg.builder_spender))
    end

    emit("Hooks:")
    for i = 1, #HOOKS do
        local key = HOOKS[i][2]
        if installedHooks[key] then
            emit("  " .. key .. ": true")
        end
    end

    local labels = {}
    for label in pairs(trackedNames) do
        labels[#labels + 1] = label
    end
    table.sort(labels)
    for i = 1, #labels do
        describeFrame(labels[i], layered[trackedNames[labels[i]]])
    end
    emit("Total tracked frames: " .. #labels)

    emit("Global UnitFrameHealthBar_OnUpdate overridden: "
        .. verdict(installedHooks.UnitFrameHealthBar_OnUpdate_override))
    emit("Global UnitFrameManaBar_OnUpdate overridden: "
        .. verdict(installedHooks.UnitFrameManaBar_OnUpdate_override))
    emit("=== End Diagnostic ===")
end
