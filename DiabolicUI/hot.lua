-- HoT: Hour of Twilight helpers, shared by the rest of the addon as the "HoT" handler
-- (Engine:GetHandler("HoT")); the Engine table itself is write-protected.
local _, Engine = ...

local HoT = Engine:NewHandler("HoT")

local GetCVar, UnitClass, UnitIsPlayer = GetCVar, UnitClass, UnitIsPlayer
local math_max, math_min = math.max, math.min
local pairs, pcall, tonumber, type = pairs, pcall, tonumber, type

-- Classes ------------------------------------------------------------------
-- HoT is classless. A player's "class" is their archetype (picked by their first talent point);
-- before that, or while the server has not answered yet, they are a Timewalker.
-- The UnitClass token of a player is NOT used: it can be a stale stock class such as "WARRIOR".
local ARCHETYPE_TOKENS = {
	[12] = "TIMEWALKER", [13] = "SUB_WARDEN", [14] = "SUB_HISTORIAN", [15] = "SUB_WEAVER",
	[16] = "SUB_WATCHER", [17] = "SUB_RANGER", [18] = "SUB_SAVAGE",
}

HoT.UnitClass = function(unit)
	local name, token = UnitClass(unit)
	if token and UnitIsPlayer(unit) and type(GetUnitSubclass) == "function" then
		local id = GetUnitSubclass(unit)
		token = ARCHETYPE_TOKENS[id or 12] or "TIMEWALKER"
		name = GetTimewalkerSubclassStr and GetTimewalkerSubclassStr(id) or "Timewalker"
	end
	return name, token
end

-- Colour for a class token: HoT's RAID_CLASS_COLORS has every archetype.
HoT.ClassColor = function(token)
	local c = token and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
	if c then
		return c.r, c.g, c.b
	end
end

-- Combo points -------------------------------------------------------------
-- HoT's "Combo Point Frame" setting: "player" (default) or "target".
HoT.ComboAnchor = function()
	local ok, v = pcall(GetCVar, "comboPointAnchor")
	return (ok and type(v) == "string" and v:lower() == "target") and "target" or "player"
end

-- Heal prediction ----------------------------------------------------------
-- Incoming heals, absorb shields and heal absorbs, drawn like HoT's own unit frames
-- (FrameXML/HealPrediction.lua) and following HoT's "Health Prediction" settings (Settings > HoT UI).
-- Works on the addon's StatusBar handler (left to right) and on its Orb handler (fills bottom to top,
-- clipped to the globe). Like HoT: a shield that doesn't fit in the missing health shows as a glow at
-- the full end (the top of a globe), and a heal absorb bigger than the health as a glow at the empty end.
local settings = {}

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
	return { (tonumber(v:sub(1, 2), 16) or 255) / 255, (tonumber(v:sub(3, 4), 16) or 255) / 255,
		(tonumber(v:sub(5, 6), 16) or 255) / 255 }
end

-- amounts as HoT shows them: 950, 1.2k, 12k, 1.2m
local function formatAmount(amount)
	amount = math.floor(amount + .5)
	if amount >= 1000000 then
		return ("%.1f%s"):format(amount / 1000000, MEGA_SUFFIX or "m")
	elseif amount >= 10000 then
		return ("%d%s"):format(math.floor(amount / 1000), KILO_SUFFIX or "k")
	elseif amount >= 1000 then
		return ("%.1f%s"):format(amount / 1000, KILO_SUFFIX or "k")
	end
	return tostring(amount)
end

local predictions = {} -- every prediction display: recoloured and redrawn when settings change

local function colorize(p)
	local c = settings
	if p.orb then
		p.myHeal.tex:SetVertexColor(c.myHeal[1], c.myHeal[2], c.myHeal[3], .75)
		p.otherHeal.tex:SetVertexColor(c.otherHeal[1], c.otherHeal[2], c.otherHeal[3], .75)
		p.absorb.tex:SetVertexColor(c.absorb[1], c.absorb[2], c.absorb[3], .6)
		p.healAbsorb.tex:SetVertexColor(c.healAbsorb[1], c.healAbsorb[2], c.healAbsorb[3], .75)
		p.overAbsorbGlow.tex:SetVertexColor(c.absorb[1], c.absorb[2], c.absorb[3], 1)
		p.overHealAbsorbGlow.tex:SetVertexColor(c.healAbsorb[1], c.healAbsorb[2], c.healAbsorb[3], 1)
	else
		p.myHeal:SetTexture(c.myHeal[1], c.myHeal[2], c.myHeal[3])
		p.otherHeal:SetTexture(c.otherHeal[1], c.otherHeal[2], c.otherHeal[3])
		p.absorb:SetVertexColor(c.absorb[1], c.absorb[2], c.absorb[3])
		p.healAbsorb:SetVertexColor(c.healAbsorb[1], c.healAbsorb[2], c.healAbsorb[3])
		p.overAbsorbGlow:SetVertexColor(c.absorb[1], c.absorb[2], c.absorb[3])
		p.overHealAbsorbGlow:SetVertexColor(c.healAbsorb[1], c.healAbsorb[2], c.healAbsorb[3])
	end
	p.absorbText:SetTextColor(c.absorbText[1], c.absorbText[2], c.absorbText[3])
	p.healText:SetTextColor(c.healText[1], c.healText[2], c.healText[3])
end

local function readSettings()
	settings.absorbOn = cvarOn("healPredictionAbsorb", true)
	settings.overlap = cvarOn("healPredictionAbsorbFullHealth", false)
	settings.absorbTextOn = cvarOn("healPredictionAbsorbText", false)
	settings.healTextOn = cvarOn("healPredictionHealText", false)
	settings.myHeal = cvarColor("healPredictionMyHealColor")
	settings.otherHeal = cvarColor("healPredictionOtherHealColor")
	settings.absorb = cvarColor("healPredictionAbsorbColor")
	settings.healAbsorb = cvarColor("healPredictionHealAbsorbColor")
	settings.absorbText = cvarColor("healPredictionAbsorbTextColor")
	settings.healText = cvarColor("healPredictionHealTextColor")
	for p in pairs(predictions) do
		colorize(p)
		if p.unit then
			HoT.UpdateHealPrediction(p.bar, p.unit)
		end
	end
end
readSettings()

-- Orb band: a clipped copy of the globe texture showing fraction a..b of the globe's height.
local function createBand(orb, level, blend)
	local scaffold = orb:GetScaffold()
	local child = CreateFrame("Frame", nil, scaffold)
	child:SetSize(scaffold:GetSize())
	local clip = CreateFrame("ScrollFrame", nil, scaffold)
	clip:SetScrollChild(child)
	clip:SetWidth(scaffold:GetWidth())
	clip:SetFrameLevel(scaffold:GetFrameLevel() + level)
	local tex = child:CreateTexture(nil, "ARTWORK")
	tex:SetAllPoints()
	tex:SetTexture(scaffold.bar:GetTexture())
	if blend then
		tex:SetBlendMode(blend)
	end
	clip.tex, clip.child = tex, child
	clip:Hide()
	return clip
end

local function placeBand(band, scaffold, a, b)
	a, b = math_max(0, math_min(1, a)), math_max(0, math_min(1, b))
	local height = scaffold:GetHeight()
	if b <= a or height <= 0 then band:Hide() return end
	band.child:SetSize(scaffold:GetWidth(), height)
	band:SetWidth(scaffold:GetWidth())
	band:ClearAllPoints()
	band:SetPoint("BOTTOM", scaffold, "BOTTOM", 0, a * height)
	band:SetHeight((b - a) * height)
	band:SetVerticalScroll(height - b * height)
	band:Show()
end

-- Bar piece: a texture from fraction a to b of the bar's width (left to right).
local function placeBar(tex, frame, a, b)
	a, b = math_max(0, math_min(1, a)), math_max(0, math_min(1, b))
	local width = frame:GetWidth()
	if b <= a or width <= 0 then
		tex:Hide()
		if tex.overlay then tex.overlay:Hide() end
		return
	end
	tex:ClearAllPoints()
	tex:SetPoint("TOPLEFT", frame, "TOPLEFT", a * width, 0)
	tex:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", a * width, 0)
	tex:SetWidth((b - a) * width)
	tex:Show()
	if tex.overlay then -- HoT's striped shield overlay, tiled in 32 pixel squares
		tex.overlay:SetTexCoord(0, (b - a) * width / 32, 0, frame:GetHeight() / 32)
		tex.overlay:Show()
	end
end

local GLOW_CAP = .07 -- height of the over-shield and over-heal-absorb caps on a globe

local function create(bar)
	local p = { orb = bar:GetObjectType() == "Orb", bar = bar }
	local textParent
	if p.orb then
		-- above the globe's fill and shade (scaffold + 1 and + 2), below its overlay (scaffold + 5)
		p.healAbsorb = createBand(bar, 3)
		p.myHeal = createBand(bar, 3)
		p.otherHeal = createBand(bar, 3)
		p.absorb = createBand(bar, 4)
		p.overAbsorbGlow = createBand(bar, 4, "ADD")
		p.overHealAbsorbGlow = createBand(bar, 4, "ADD")
		textParent = bar:GetOverlay()
	else
		local frame = bar:GetScaffold()
		p.myHeal = frame:CreateTexture(nil, "ARTWORK")
		p.otherHeal = frame:CreateTexture(nil, "ARTWORK")
		p.absorb = frame:CreateTexture(nil, "ARTWORK")
		p.absorb:SetTexture([[Interface\RaidFrame\Shield-Fill]])
		p.absorb.overlay = frame:CreateTexture(nil, "OVERLAY")
		p.absorb.overlay:SetTexture([[Interface\RaidFrame\Shield-Overlay]], true)
		p.absorb.overlay:SetAllPoints(p.absorb)
		p.absorb.overlay:Hide()
		p.healAbsorb = frame:CreateTexture(nil, "ARTWORK")
		p.healAbsorb:SetTexture([[Interface\RaidFrame\Absorb-Fill]], true)
		p.overAbsorbGlow = frame:CreateTexture(nil, "OVERLAY")
		p.overAbsorbGlow:SetTexture([[Interface\RaidFrame\Shield-Overshield]])
		p.overAbsorbGlow:SetBlendMode("ADD")
		p.overAbsorbGlow:SetWidth(16)
		p.overAbsorbGlow:SetPoint("TOPLEFT", frame, "TOPRIGHT", -7, 0)
		p.overAbsorbGlow:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", -7, 0)
		p.overHealAbsorbGlow = frame:CreateTexture(nil, "OVERLAY")
		p.overHealAbsorbGlow:SetTexture([[Interface\RaidFrame\Absorb-Overabsorb]])
		p.overHealAbsorbGlow:SetBlendMode("ADD")
		p.overHealAbsorbGlow:SetWidth(16)
		p.overHealAbsorbGlow:SetPoint("TOPRIGHT", frame, "TOPLEFT", 7, 0)
		p.overHealAbsorbGlow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 7, 0)
		textParent = frame
	end
	p.absorbText = textParent:CreateFontString(nil, "OVERLAY", "TextStatusBarText")
	p.healText = textParent:CreateFontString(nil, "OVERLAY", "TextStatusBarText")
	if p.orb then
		p.healText:SetPoint("CENTER", textParent, "CENTER", 0, 10)
		p.absorbText:SetPoint("CENTER", textParent, "CENTER", 0, -10)
	else
		p.healText:SetPoint("LEFT", textParent, "LEFT", 3, 0)
		p.absorbText:SetPoint("RIGHT", textParent, "RIGHT", -3, 0)
	end
	predictions[p] = true
	colorize(p)
	return p
end

local function hideAll(p)
	p.myHeal:Hide() p.otherHeal:Hide() p.absorb:Hide() p.healAbsorb:Hide()
	if p.absorb.overlay then p.absorb.overlay:Hide() end
	p.overAbsorbGlow:Hide() p.overHealAbsorbGlow:Hide()
	p.absorbText:Hide() p.healText:Hide()
end

-- Call after every health update of `bar` (a StatusBar or Orb from the addon's handlers).
HoT.UpdateHealPrediction = function(bar, unit)
	if not UnitGetIncomingHeals then return end
	bar.hotPred = bar.hotPred or create(bar)
	local p = bar.hotPred
	p.unit = unit
	local health, maxHealth = UnitHealth(unit or ""), UnitHealthMax(unit or "")
	if not unit or not UnitExists(unit) or UnitIsDeadOrGhost(unit) or (UnitIsPlayer(unit) and not UnitIsConnected(unit))
			or maxHealth <= 0 then
		hideAll(p) return
	end
	local allHeal = UnitGetIncomingHeals(unit) or 0
	local myHeal = UnitGetIncomingHeals(unit, "player") or 0
	local absorb = UnitGetTotalAbsorbs(unit) or 0
	local healAbsorb = UnitGetTotalHealAbsorbs(unit) or 0
	local absorbAmount, healAmount = absorb, allHeal
	if not settings.absorbOn then absorb = 0 end

	-- the same rules as HoT's HealPrediction_Update
	local overHealAbsorb = health < healAbsorb
	healAbsorb = math_min(healAbsorb, health)
	allHeal = math_min(allHeal, maxHealth - health + healAbsorb) -- never past full health
	myHeal = math_min(myHeal, allHeal)
	local overAbsorb, overlap = false, false
	if health - healAbsorb + allHeal + absorb >= maxHealth or health + absorb >= maxHealth then
		overAbsorb = absorb > 0
		if settings.overlap then
			overlap = true
			overAbsorb = absorb > maxHealth
			absorb = math_min(absorb, maxHealth)
		elseif allHeal > healAbsorb then
			absorb = math_max(0, maxHealth - (health - healAbsorb + allHeal))
		else
			absorb = math_max(0, maxHealth - health)
		end
	end

	-- start from what the bar shows (it animates towards the real value)
	local e = health / maxHealth
	local min, max = bar:GetMinMaxValues()
	if bar._displayvalue and max and max > 0 then
		e = math_max(0, math_min(1, bar._displayvalue / max))
	end
	local ha = healAbsorb / maxHealth
	local h0 = e - ha
	local place, frame = placeBar, bar:GetScaffold()
	if p.orb then place = placeBand end
	place(p.healAbsorb, frame, h0 + allHeal / maxHealth, e)
	place(p.myHeal, frame, h0, h0 + myHeal / maxHealth)
	place(p.otherHeal, frame, h0 + myHeal / maxHealth, h0 + allHeal / maxHealth)
	if overlap then
		place(p.absorb, frame, 1 - absorb / maxHealth, 1)
	else
		local a0 = math_max(e, h0 + allHeal / maxHealth)
		place(p.absorb, frame, a0, a0 + absorb / maxHealth)
	end

	if p.orb then
		if overAbsorb then placeBand(p.overAbsorbGlow, frame, 1 - GLOW_CAP, 1) else p.overAbsorbGlow:Hide() end
		if overHealAbsorb then placeBand(p.overHealAbsorbGlow, frame, 0, GLOW_CAP) else p.overHealAbsorbGlow:Hide() end
	else
		if overAbsorb then p.overAbsorbGlow:Show() else p.overAbsorbGlow:Hide() end
		if overHealAbsorb then p.overHealAbsorbGlow:Show() else p.overHealAbsorbGlow:Hide() end
	end

	if settings.absorbTextOn and absorbAmount > 0 then
		p.absorbText:SetText(formatAmount(absorbAmount))
		p.absorbText:Show()
	else
		p.absorbText:Hide()
	end
	if settings.healTextOn and healAmount > 0 and health < maxHealth then
		p.healText:SetText("+" .. formatAmount(healAmount))
		p.healText:Show()
	else
		p.healText:Hide()
	end
end

-- HoT's Settings window calls HealPrediction_ApplyOptions when the Health Prediction options change
if type(HealPrediction_ApplyOptions) == "function" then
	hooksecurefunc("HealPrediction_ApplyOptions", readSettings)
end
local events = CreateFrame("Frame")
events:RegisterEvent("CVAR_UPDATE")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", readSettings)
