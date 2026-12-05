-- HoT: Hour of Twilight compatibility helpers for X-Perl.
-- Hour of Twilight is classless. A player's "class" is their archetype (picked by their first talent
-- point); before that, or while the server has not answered yet, they are a Timewalker.
-- The UnitClass token of a player is NOT used: it can be a stale stock class such as "WARRIOR".
-- NPCs (and NPC companions) still report stock classes and keep them.

local HOT_ARCHETYPE_TOKENS = {
	[12] = "TIMEWALKER", [13] = "SUB_WARDEN", [14] = "SUB_HISTORIAN", [15] = "SUB_WEAVER",
	[16] = "SUB_WATCHER", [17] = "SUB_RANGER", [18] = "SUB_SAVAGE",
}
local HOT_ARCHETYPE_IDS = {
	TIMEWALKER = 12, SUB_WARDEN = 13, SUB_HISTORIAN = 14, SUB_WEAVER = 15,
	SUB_WATCHER = 16, SUB_RANGER = 17, SUB_SAVAGE = 18,
}

-- Detect HoT by its API, never by a class token
XPerl_IsHoT = type(GetUnitSubclass) == "function"

-- XPerl_SpellName(id) -> spell name, never nil.
-- HoT: HoT's client data lacks some stock spells, so GetSpellInfo(id) can return nil, and
-- "[GetSpellInfo(id)] = ..." in a table then fails with "table index is nil". A missing spell gets a
-- placeholder name that never matches a real aura, so that entry is simply unused.
function XPerl_SpellName(id)
	return GetSpellInfo(id) or ("XPerl_HoT_MissingSpell_"..tostring(id))
end

-- Ordered list of the HoT player "classes" (for option lists)
XPerl_HoTClassOrder = {"TIMEWALKER", "SUB_WARDEN", "SUB_HISTORIAN", "SUB_WEAVER", "SUB_WATCHER", "SUB_RANGER", "SUB_SAVAGE"}

-- XPerl_UnitClass(unit) -> localized name, token  (drop-in for UnitClass)
function XPerl_UnitClass(unit)
	local name, token = UnitClass(unit)
	if (XPerl_IsHoT and token and UnitIsPlayer(unit)) then
		local id = GetUnitSubclass(unit)
		token = HOT_ARCHETYPE_TOKENS[id or 12] or "TIMEWALKER"
		name = GetTimewalkerSubclassStr and GetTimewalkerSubclassStr(id) or "Timewalker"
	end
	return name, token
end

-- XPerl_HoTClassName(token) -> display name for a HoT token, or nil for stock tokens
function XPerl_HoTClassName(token)
	local id = token and HOT_ARCHETYPE_IDS[token]
	if (id) then
		return GetTimewalkerSubclassStr and GetTimewalkerSubclassStr(id) or token
	end
end

-- XPerl_IsHoTClass(token) -> true for TIMEWALKER and SUB_* tokens
function XPerl_IsHoTClass(token)
	return token and HOT_ARCHETYPE_IDS[token] and true or false
end

-- XPerl_SetClassIcon(texture, token)
-- An archetype's icon is the icon of its root talent ("Path of the ..."), a whole icon texture.
-- Stock tokens (NPCs) keep the stock class icon sheet.
local CLASS_SHEET = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
function XPerl_SetClassIcon(tex, token)
	local id = token and HOT_ARCHETYPE_IDS[token]
	if (id and GetTimewalkerSubclassIcon) then
		tex:SetTexture(GetTimewalkerSubclassIcon(id))
		tex:SetTexCoord(0, 1, 0, 1)
	else
		tex:SetTexture(CLASS_SHEET)
		tex:SetTexCoord(XPerl_ClassPos(token))
	end
end

-- XPerl_HoTMergeClassTables(tbl) -> one table with every per-class entry of tbl (cached per table).
-- Any HoT character can learn any of these spells. Entries that were limited to a unit of one stock
-- class (string values) become plain true, because no HoT player is a stock class.
local mergedCache = setmetatable({}, {__mode = "k"})
function XPerl_HoTMergeClassTables(tbl)
	local m = mergedCache[tbl]
	if (not m) then
		m = {}
		for class, list in pairs(tbl) do
			if (class ~= "ALL" and type(list) == "table") then
				for k, v in pairs(list) do
					if (v) then
						m[k] = true
					end
				end
			end
		end
		mergedCache[tbl] = m
	end
	return m
end

-- XPerl_HoTCurableTypes() -> {Magic = true, Curse = true, ...} for the dispels this character knows.
-- GetSpellInfo(name) only answers for spells in the player's spellbook.
local DISPELS = {
	[475]   = {"Curse"},						-- Remove Curse (mage)
	[2782]  = {"Curse"},						-- Remove Curse (druid)
	[527]   = {"Magic"},						-- Dispel Magic
	[528]   = {"Disease"},						-- Cure Disease
	[552]   = {"Disease"},						-- Abolish Disease
	[8946]  = {"Poison"},						-- Cure Poison
	[2893]  = {"Poison"},						-- Abolish Poison
	[1152]  = {"Poison", "Disease"},			-- Purify
	[4987]  = {"Magic", "Poison", "Disease"},	-- Cleanse
	[526]   = {"Poison", "Disease"},			-- Cure Toxins
	[51886] = {"Curse", "Poison", "Disease"},	-- Cleanse Spirit
}
local curable
function XPerl_HoTCurableTypes()
	if (not curable) then
		curable = {}
		for id, types in pairs(DISPELS) do
			local name = GetSpellInfo(id)
			if (name and GetSpellInfo(name)) then
				for _, t in ipairs(types) do
					curable[t] = true
				end
			end
		end
	end
	return curable
end

-- Re-check known dispels when the spellbook changes
local spellWatch = CreateFrame("Frame")
spellWatch:RegisterEvent("SPELLS_CHANGED")
spellWatch:RegisterEvent("LEARNED_SPELL_IN_TAB")
spellWatch:SetScript("OnEvent", function()
	curable = nil
end)

-- XPerl_LevelColour(unit, level) -> colour table for a unit's level.
-- HoT: GetQuestDifficultyColor is always yellow on HoT; colour by the unit's level against the
-- player's item level, the way HoT's own target frame does.
local FRIENDLY_LEVEL_COLOUR = {r = 1, g = 0.82, b = 0}
function XPerl_LevelColour(unit, level)
	if (GetTargetDifficultyColor and GetOurItemLevel) then
		if (unit and not UnitCanAttack("player", unit)) then	-- HoT: as TargetFrame_CheckLevel
			return FRIENDLY_LEVEL_COLOUR
		end
		return GetTargetDifficultyColor(level, GetOurItemLevel())
	end
	return (GetDifficultyColor or GetQuestDifficultyColor)(level)
end

function XPerl_UnitLevel(unit)	-- HoT: the level TargetFrame_CheckLevel shows
	local level = UnitLevel(unit)
	if (level >= 0 and GetUnitDungeonLevel) then
		local dungeonLevel = GetUnitDungeonLevel(unit)
		if (dungeonLevel and dungeonLevel > 0) then
			return dungeonLevel
		end
	end
	return level
end

-- Class colour lookup that falls back to HoT's RAID_CLASS_COLORS when CUSTOM_CLASS_COLORS lacks the HoT tokens
function XPerl_ClassColourTable(token)
	if (not token) then
		return nil
	end
	return (CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[token]) or RAID_CLASS_COLORS[token]
end

-- HoT: incoming heals and absorbs, drawn like HoT's own unit frames (follows HoT's "Health Prediction"
-- settings: Settings > HoT UI > Health Prediction). X-Perl's bars can be "inverse" (the fill shows missing
-- health), so this draws on the bar itself instead of using HealPrediction_Attach.
-- XPerl_HoTHealPrediction(bar, unit, deficit): call after every health update of `bar`.
local predBars = {}
local predOpts = {version = 0}

local function cvarOn(name, default)
	local ok, v = pcall(GetCVar, name)
	if (not ok or v == nil or v == "") then return default end
	return v ~= "0" and v ~= "false"
end

local function cvarColor(name)
	local ok, v = pcall(GetCVar, name)
	if (not ok or type(v) ~= "string" or #v ~= 6) then
		v = HEAL_PREDICTION_DEFAULT_COLORS and HEAL_PREDICTION_DEFAULT_COLORS[name] or "ffffff"
	end
	return (tonumber(v:sub(1, 2), 16) or 255) / 255, (tonumber(v:sub(3, 4), 16) or 255) / 255,
		(tonumber(v:sub(5, 6), 16) or 255) / 255
end

local function readOptions()	-- HoT: read once per settings change, not on every health update
	predOpts.absorb = cvarOn("healPredictionAbsorb", true)
	predOpts.fullHealth = cvarOn("healPredictionAbsorbFullHealth", false)
	predOpts.absorbText = cvarOn("healPredictionAbsorbText", false)
	predOpts.healText = cvarOn("healPredictionHealText", false)
	predOpts.version = predOpts.version + 1
end
readOptions()

local function shortNumber(n)
	if (n >= 1000000) then
		return format("%.1fM", n / 1000000)
	elseif (n >= 10000) then
		return format("%dK", n / 1000)
	elseif (n >= 1000) then
		return format("%.1fK", n / 1000)
	end
	return tostring(n)
end

-- Puts tex along the bar from fraction a to fraction b of its width (0 = where the health fill starts)
local function place(tex, bar, a, b, reverse, len)
	a, b = math.max(0, math.min(1, a)), math.max(0, math.min(1, b))
	if (b <= a or len <= 0) then tex:Hide() return end
	tex:ClearAllPoints()
	local edge, s = reverse and "RIGHT" or "LEFT", reverse and -1 or 1
	tex:SetPoint("TOP"..edge, bar, "TOP"..edge, s * a * len, 0)
	tex:SetPoint("BOTTOM"..edge, bar, "BOTTOM"..edge, s * a * len, 0)
	tex:SetWidth((b - a) * len)
	tex:Show()
end

local function colorize(p)
	p.myHeal:SetTexture(cvarColor("healPredictionMyHealColor"))
	p.otherHeal:SetTexture(cvarColor("healPredictionOtherHealColor"))
	p.absorb:SetVertexColor(cvarColor("healPredictionAbsorbColor"))
	p.healAbsorb:SetVertexColor(cvarColor("healPredictionHealAbsorbColor"))
	p.absorbText:SetTextColor(cvarColor("healPredictionAbsorbTextColor"))
	p.healText:SetTextColor(cvarColor("healPredictionHealTextColor"))
	p.version = predOpts.version
end

local function create(bar)
	local p = {}
	p.myHeal = bar:CreateTexture(nil, "OVERLAY")
	p.otherHeal = bar:CreateTexture(nil, "OVERLAY")
	p.absorb = bar:CreateTexture(nil, "OVERLAY")
	p.absorb:SetTexture("Interface\\RaidFrame\\Shield-Fill")
	p.healAbsorb = bar:CreateTexture(nil, "OVERLAY")
	p.healAbsorb:SetTexture("Interface\\RaidFrame\\Absorb-Fill", true)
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
	p.drawn = nil
end

function XPerl_HoTHealPrediction(bar, unit, deficit)
	if (not UnitGetIncomingHeals or not bar) then return end
	bar.hotPred = bar.hotPred or create(bar)
	local entry = predBars[bar]
	if (not entry) then
		entry = {}
		predBars[bar] = entry
	end
	entry[1], entry[2] = unit, deficit
	local p = bar.hotPred
	if (p.version ~= predOpts.version) then
		colorize(p)
		p.drawn = nil
	end
	local health, maxHealth = UnitHealth(unit or ""), UnitHealthMax(unit or "")
	if (not unit or not UnitExists(unit) or (UnitIsPlayer(unit) and not UnitIsConnected(unit)) or maxHealth <= 0
			or UnitIsDeadOrGhost(unit) or not bar:IsVisible()) then
		if (p.drawn ~= false) then
			hideAll(p)
			p.drawn = false
		end
		return
	end
	health = math.min(health, maxHealth)
	local allHeal = UnitGetIncomingHeals(unit) or 0
	local myHeal = UnitGetIncomingHeals(unit, "player") or 0
	local absorb = UnitGetTotalAbsorbs and UnitGetTotalAbsorbs(unit) or 0
	local healAbsorb = math.min(UnitGetTotalHealAbsorbs and UnitGetTotalHealAbsorbs(unit) or 0, health)
	local len = bar:GetWidth()
	local rev = deficit and true or false
	if (p.drawn and p.health == health and p.maxHealth == maxHealth and p.allHeal == allHeal and p.myHealIn == myHeal
			and p.absorbIn == absorb and p.healAbsorbIn == healAbsorb and p.len == len and p.rev == rev) then
		return	-- HoT: nothing changed since the last draw (the player frame calls this every frame)
	end
	p.drawn, p.health, p.maxHealth, p.allHeal, p.myHealIn = true, health, maxHealth, allHeal, myHeal
	p.absorbIn, p.healAbsorbIn, p.len, p.rev = absorb, healAbsorb, len, rev

	local absorbAmount, healAmount = absorb, allHeal
	if (not predOpts.absorb) then absorb = 0 end
	allHeal = math.min(allHeal, maxHealth - health + healAbsorb)	-- never past full health
	myHeal = math.min(myHeal, allHeal)
	local overlap = predOpts.fullHealth
	if (overlap) then
		absorb = math.min(absorb, maxHealth)
	else
		absorb = math.min(absorb, math.max(0, maxHealth - math.max(health, health - healAbsorb + allHeal)))
	end

	-- an inverse (deficit) bar's health starts from the right-hand end
	local e, ha = health / maxHealth, healAbsorb / maxHealth
	local h0 = e - ha
	place(p.healAbsorb, bar, h0 + allHeal / maxHealth, e, rev, len)
	place(p.myHeal, bar, h0, h0 + myHeal / maxHealth, rev, len)
	place(p.otherHeal, bar, h0 + myHeal / maxHealth, h0 + allHeal / maxHealth, rev, len)
	if (overlap and health + absorb >= maxHealth) then
		place(p.absorb, bar, 1 - absorb / maxHealth, 1, rev, len)
	else
		local a0 = math.max(e, h0 + allHeal / maxHealth)
		place(p.absorb, bar, a0, a0 + absorb / maxHealth, rev, len)
	end
	if (predOpts.absorbText and absorbAmount > 0) then
		p.absorbText:SetText(shortNumber(absorbAmount))	-- HoT: short numbers, as HoT's frames
		p.absorbText:Show()
	else
		p.absorbText:Hide()
	end
	if (predOpts.healText and healAmount > 0 and health < maxHealth) then
		p.healText:SetText("+"..shortNumber(healAmount))
		p.healText:Show()
	else
		p.healText:Hide()
	end
end

-- Hide a bar's display (frame emptied or no unit)
function XPerl_HoTHealPredictionHide(bar)
	if (bar and bar.hotPred) then
		hideAll(bar.hotPred)
		predBars[bar] = nil
	end
end

local function refreshAll()
	readOptions()
	for bar, a in pairs(predBars) do
		XPerl_HoTHealPrediction(bar, a[1], a[2])
	end
end

if (HealPrediction_ApplyOptions) then	-- HoT: Settings > HoT UI saves with SetCVar and no CVAR_UPDATE, then calls this
	hooksecurefunc("HealPrediction_ApplyOptions", refreshAll)
end

local predEvents = CreateFrame("Frame")
for _, e in ipairs({"UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_HEAL_ABSORB_AMOUNT_CHANGED"}) do
	pcall(predEvents.RegisterEvent, predEvents, e)
end
predEvents:RegisterEvent("CVAR_UPDATE")
predEvents:SetScript("OnEvent", function(self, event, unit)
	if (event == "CVAR_UPDATE") then
		refreshAll()
		return
	end
	for bar, a in pairs(predBars) do
		if (a[1] == unit) then
			XPerl_HoTHealPrediction(bar, a[1], a[2])
		end
	end
end)
