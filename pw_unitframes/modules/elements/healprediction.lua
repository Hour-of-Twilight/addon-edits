local addon = select(2,...);

-- HoT: incoming heals and absorbs, drawn like HoT's own unit frames (HoT's "Health Prediction" settings).
-- Used for pw_unitframes' own party/arena target health bars, whose min/max is a percentage, so HoT's
-- HealPrediction_Attach can't lay them out. The Blizzard frames this addon restyles already get HoT's display.
local HoTPred, bars = {}, {}
addon.HoTPred = HoTPred

local function cvarOn(name, default)
    local ok, v = pcall(GetCVar, name)
    if not ok or v == nil or v == "" then return default end
    return v ~= "0" and v ~= "false"
end

local function cvarColor(name)
    local ok, v = pcall(GetCVar, name)
    if not ok or type(v) ~= "string" or #v ~= 6 then
        v = HEAL_PREDICTION_DEFAULT_COLORS and HEAL_PREDICTION_DEFAULT_COLORS[name] or "ffffff"
    end
    return (tonumber(v:sub(1, 2), 16) or 255) / 255, (tonumber(v:sub(3, 4), 16) or 255) / 255,
           (tonumber(v:sub(5, 6), 16) or 255) / 255
end

-- Puts tex along the bar from fraction a to fraction b of its length (0 = where the fill starts).
local function place(tex, bar, a, b, vertical, reverse)
    a, b = math.max(0, math.min(1, a)), math.max(0, math.min(1, b))
    local len = vertical and bar:GetHeight() or bar:GetWidth()
    if b <= a or len <= 0 then tex:Hide() return end
    tex:ClearAllPoints()
    if vertical then
        local edge, s = reverse and "TOP" or "BOTTOM", reverse and -1 or 1
        tex:SetPoint(edge .. "LEFT", bar, edge .. "LEFT", 0, s * a * len)
        tex:SetPoint(edge .. "RIGHT", bar, edge .. "RIGHT", 0, s * a * len)
        tex:SetHeight((b - a) * len)
    else
        local edge, s = reverse and "RIGHT" or "LEFT", reverse and -1 or 1
        tex:SetPoint("TOP" .. edge, bar, "TOP" .. edge, s * a * len, 0)
        tex:SetPoint("BOTTOM" .. edge, bar, "BOTTOM" .. edge, s * a * len, 0)
        tex:SetWidth((b - a) * len)
    end
    tex:Show()
end

local function colorize(p)
    p.myHeal:SetTexture(cvarColor("healPredictionMyHealColor"))
    p.otherHeal:SetTexture(cvarColor("healPredictionOtherHealColor"))
    p.absorb:SetVertexColor(cvarColor("healPredictionAbsorbColor"))
    p.healAbsorb:SetVertexColor(cvarColor("healPredictionHealAbsorbColor"))
    p.absorbText:SetTextColor(cvarColor("healPredictionAbsorbTextColor"))
    p.healText:SetTextColor(cvarColor("healPredictionHealTextColor"))
end

local function create(bar)
    local p = {}
    p.myHeal = bar:CreateTexture(nil, "OVERLAY")
    p.otherHeal = bar:CreateTexture(nil, "OVERLAY")
    p.absorb = bar:CreateTexture(nil, "OVERLAY")
    p.absorb:SetTexture("Interface\\RaidFrame\\Shield-Fill")
    p.healAbsorb = bar:CreateTexture(nil, "OVERLAY")
    p.healAbsorb:SetTexture("Interface\\RaidFrame\\Absorb-Fill", true)  -- tiles
    p.absorbText = bar:CreateFontString(nil, "OVERLAY", "TextStatusBarText")
    p.healText = bar:CreateFontString(nil, "OVERLAY", "TextStatusBarText")
    p.absorbText:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
    p.healText:SetPoint("LEFT", bar, "LEFT", 3, 0)
    colorize(p)
    return p
end

local function hideAll(p)
    p.myHeal:Hide() p.otherHeal:Hide() p.absorb:Hide() p.healAbsorb:Hide()
    p.absorbText:Hide() p.healText:Hide()
end

-- Call after every health update of `bar`, and when it gets a new unit.
function HoTPred.Update(bar, unit, vertical, reverse, deficit)
    if not UnitGetIncomingHeals then return end
    bar.hotPred = bar.hotPred or create(bar)
    bars[bar] = { unit, vertical, reverse, deficit }
    local p = bar.hotPred
    local health, maxHealth = UnitHealth(unit or ""), UnitHealthMax(unit or "")
    if not unit or not UnitExists(unit) or (UnitIsPlayer(unit) and not UnitIsConnected(unit)) or maxHealth <= 0
            or UnitIsDeadOrGhost(unit) or not bar:IsVisible() then
        hideAll(p) return
    end
    local allHeal = UnitGetIncomingHeals(unit) or 0
    local myHeal = UnitGetIncomingHeals(unit, "player") or 0
    local absorb = UnitGetTotalAbsorbs(unit) or 0
    local healAbsorb = math.min(UnitGetTotalHealAbsorbs(unit) or 0, health)
    local absorbAmount, healAmount = absorb, allHeal
    if not cvarOn("healPredictionAbsorb", true) then absorb = 0 end
    allHeal = math.min(allHeal, maxHealth - health + healAbsorb)       -- never past full health
    myHeal = math.min(myHeal, allHeal)
    local overlap = cvarOn("healPredictionAbsorbFullHealth", false)
    if overlap then
        absorb = math.min(absorb, maxHealth)
    else
        absorb = math.min(absorb, math.max(0, maxHealth - math.max(health, health - healAbsorb + allHeal)))
    end

    -- fractions measured from where the bar's health fill starts (a deficit bar measures from the other end)
    local rev = reverse
    if deficit then rev = not rev end
    local e, ha = health / maxHealth, healAbsorb / maxHealth
    local h0 = e - ha                                    -- heals fill up from what the heal absorb leaves
    place(p.healAbsorb, bar, h0 + allHeal / maxHealth, e, vertical, rev)  -- what incoming heals don't cover
    place(p.myHeal, bar, h0, h0 + myHeal / maxHealth, vertical, rev)
    place(p.otherHeal, bar, h0 + myHeal / maxHealth, h0 + allHeal / maxHealth, vertical, rev)
    if overlap and health + absorb >= maxHealth then
        place(p.absorb, bar, 1 - absorb / maxHealth, 1, vertical, rev)
    else
        local a0 = math.max(e, h0 + allHeal / maxHealth)
        place(p.absorb, bar, a0, a0 + absorb / maxHealth, vertical, rev)
    end
    if cvarOn("healPredictionAbsorbText", false) and absorbAmount > 0 then
        p.absorbText:SetText(absorbAmount)
        p.absorbText:Show()
    else
        p.absorbText:Hide()
    end
    if cvarOn("healPredictionHealText", false) and healAmount > 0 and health < maxHealth then
        p.healText:SetText("+" .. healAmount)
        p.healText:Show()
    else
        p.healText:Hide()
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_HEAL_ABSORB_AMOUNT_CHANGED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:RegisterEvent("CVAR_UPDATE")
ev:SetScript("OnEvent", function(_, event, unit)
    for bar, a in pairs(bars) do
        if event == "CVAR_UPDATE" or a[1] == unit then
            if event == "CVAR_UPDATE" and bar.hotPred then colorize(bar.hotPred) end
            HoTPred.Update(bar, a[1], a[2], a[3], a[4])
        end
    end
end)
