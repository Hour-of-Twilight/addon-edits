local E, L, V, P, G = unpack(select(2, ...)); --Import: Engine, Locales, PrivateDB, ProfileDB, GlobalDB
local UF = E:GetModule("UnitFrames")

--Lua functions
--WoW API / Variables
local CreateFrame = CreateFrame

function UF.HealthClipFrame_HealComm(frame)
	local pred = frame.HealCommBar
	if pred then
		UF:SetAlpha_HealComm(pred, true)
		UF:SetVisibility_HealComm(pred)
	end
end

function UF:SetAlpha_HealComm(obj, show)
	obj.myBar:SetAlpha(show and 1 or 0)
	obj.otherBar:SetAlpha(show and 1 or 0)
end

function UF:SetVisibility_HealComm(obj)
	-- the first update is from `HealthClipFrame_HealComm`
	-- we set this variable to allow `Configure_HealComm` to
	-- update the elements overflow lock later on by option
	if not obj.allowClippingUpdate then
		obj.allowClippingUpdate = true
	end

	if obj.maxOverflow > 1 then
		obj.myBar:SetParent(obj.health)
		obj.otherBar:SetParent(obj.health)
	else
		obj.myBar:SetParent(obj.parent)
		obj.otherBar:SetParent(obj.parent)
	end
end

function UF:Construct_HealComm(frame)
	local health = frame.Health
	local parent = health.ClipFrame

	local myBar = CreateFrame("StatusBar", nil, parent)
	local otherBar = CreateFrame("StatusBar", nil, parent)

	myBar:SetFrameLevel(11)
	otherBar:SetFrameLevel(11)

	UF.statusbars[myBar] = true
	UF.statusbars[otherBar] = true

	local texture = (not health.isTransparent and health:GetStatusBarTexture()) or E.media.blankTex
	UF:Update_StatusBar(myBar, texture)
	UF:Update_StatusBar(otherBar, texture)

	local healPrediction = {
		myBar = myBar,
		otherBar = otherBar,
		PostUpdate = UF.UpdateHealComm,
		PostDisable = function(element) UF.HoT_HideAbsorb(element) end, -- HoT
		maxOverflow = 1,
		health = health,
		parent = parent,
		frame = frame
	}

	UF:SetAlpha_HealComm(healPrediction)

	return healPrediction
end

function UF:Configure_HealComm(frame)
	if frame.db.healPrediction and frame.db.healPrediction.enable then
		local healPrediction = frame.HealCommBar
		local myBar = healPrediction.myBar
		local otherBar = healPrediction.otherBar
		local c = self.db.colors.healPrediction
		healPrediction.maxOverflow = 1 + (c.maxOverflow or 0)

		if healPrediction.allowClippingUpdate then
			UF:SetVisibility_HealComm(healPrediction)
		end

		if not frame:IsElementEnabled("HealComm4") then
			frame:EnableElement("HealComm4")
		end

		if frame.db.health then
			local health = frame.Health
			local orientation = frame.db.health.orientation or health:GetOrientation()

			myBar:SetOrientation(orientation)
			otherBar:SetOrientation(orientation)

			if orientation == "HORIZONTAL" then
				local width = health:GetWidth()
				width = (width > 0 and width) or health.WIDTH
				local healthTexture = health:GetStatusBarTexture()

				myBar:Size(width, 0)
				myBar:ClearAllPoints()
				myBar:Point("TOP", health, "TOP")
				myBar:Point("BOTTOM", health, "BOTTOM")
				myBar:Point("LEFT", healthTexture, "RIGHT")

				otherBar:Size(width, 0)
				otherBar:ClearAllPoints()
				otherBar:Point("TOP", health, "TOP")
				otherBar:Point("BOTTOM", health, "BOTTOM")
				otherBar:Point("LEFT", myBar:GetStatusBarTexture(), "RIGHT")
			else
				local height = health:GetHeight()
				height = (height > 0 and height) or health.HEIGHT
				local healthTexture = health:GetStatusBarTexture()

				myBar:Size(0, height)
				myBar:ClearAllPoints()
				myBar:Point("LEFT", health, "LEFT")
				myBar:Point("RIGHT", health, "RIGHT")
				myBar:Point("BOTTOM", healthTexture, "TOP")

				otherBar:Size(0, height)
				otherBar:ClearAllPoints()
				otherBar:Point("LEFT", health, "LEFT")
				otherBar:Point("RIGHT", health, "RIGHT")
				otherBar:Point("BOTTOM", myBar:GetStatusBarTexture(), "TOP")
			end
		end

		myBar:SetStatusBarColor(c.personal.r, c.personal.g, c.personal.b, c.personal.a)
		otherBar:SetStatusBarColor(c.others.r, c.others.g, c.others.b, c.others.a)
	elseif frame:IsElementEnabled("HealComm4") then
		frame:DisableElement("HealComm4")
	end
end

local function UpdateFillBar(frame, previousTexture, bar, amount)
	if amount == 0 then
		bar:Hide()
		return previousTexture
	end

	local orientation = frame:GetOrientation()
	bar:ClearAllPoints()
	if orientation == "HORIZONTAL" then
		bar:SetPoint("TOPLEFT", previousTexture, "TOPRIGHT")
		bar:SetPoint("BOTTOMLEFT", previousTexture, "BOTTOMRIGHT")
	else
		bar:SetPoint("BOTTOMRIGHT", previousTexture, "TOPRIGHT")
		bar:SetPoint("BOTTOMLEFT", previousTexture, "TOPLEFT")
	end

	local totalWidth, totalHeight = frame:GetSize()
	if orientation == "HORIZONTAL" then
		bar:Width(totalWidth)
	else
		bar:Height(totalHeight)
	end

	return bar:GetStatusBarTexture()
end

--[[ HoT: absorb shields and heal absorbs on ElvUI's health bars, as HoT's own unit frames draw them, following
	HoT's Settings > Health Prediction options (cvars). ElvUI's own myBar/otherBar keep drawing incoming heals
	(now from HoT's UnitGetIncomingHeals, Libraries/oUF_Plugins/oUF_HealComm4). ]]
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
local function place(tex, bar, a, b, vertical)
	a, b = math.max(0, math.min(1, a)), math.max(0, math.min(1, b))
	local len = vertical and bar:GetHeight() or bar:GetWidth()
	if b <= a or len <= 0 then tex:Hide() return end
	tex:ClearAllPoints()
	if vertical then
		tex:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, a * len)
		tex:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, a * len)
		tex:SetHeight((b - a) * len)
	else
		tex:SetPoint("TOPLEFT", bar, "TOPLEFT", a * len, 0)
		tex:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", a * len, 0)
		tex:SetWidth((b - a) * len)
	end
	tex:Show()
end

local function HoT_CreateAbsorb(element)
	local health = element.health
	local holder = CreateFrame("Frame", nil, health)
	holder:SetAllPoints(health)
	holder:SetFrameLevel(element.myBar:GetFrameLevel() + 1) -- above ElvUI's incoming heal bars
	local p = { holder = holder }
	p.absorb = holder:CreateTexture(nil, "OVERLAY")
	p.absorb:SetTexture("Interface\\RaidFrame\\Shield-Fill")
	p.healAbsorb = holder:CreateTexture(nil, "OVERLAY")
	p.healAbsorb:SetTexture("Interface\\RaidFrame\\Absorb-Fill", true) -- tiles
	p.absorbText = holder:CreateFontString(nil, "OVERLAY")
	p.absorbText:FontTemplate(nil, 10, "OUTLINE")
	p.absorbText:SetPoint("RIGHT", health, "RIGHT", -3, 0)
	element.hotAbsorb = p
	return p
end

local function HoT_HideAbsorb(element)
	local p = element.hotAbsorb
	if p then p.absorb:Hide() p.healAbsorb:Hide() p.absorbText:Hide() end
end

local function HoT_UpdateAbsorb(element, unit, shownHeal)
	if not UnitGetTotalAbsorbs then return end
	local p = element.hotAbsorb or HoT_CreateAbsorb(element)
	local health, maxHealth = UnitHealth(unit or ""), UnitHealthMax(unit or "")
	if not unit or not UnitExists(unit) or maxHealth <= 0 or UnitIsDeadOrGhost(unit)
		or (UnitIsPlayer(unit) and not UnitIsConnected(unit)) then
		HoT_HideAbsorb(element)
		return
	end

	local bar = element.health
	local vertical = bar:GetOrientation() == "VERTICAL"
	local absorb = UnitGetTotalAbsorbs(unit) or 0
	local absorbAmount = absorb
	local healAbsorb = math.min(UnitGetTotalHealAbsorbs and UnitGetTotalHealAbsorbs(unit) or 0, health)
	shownHeal = shownHeal or 0

	p.absorb:SetVertexColor(cvarColor("healPredictionAbsorbColor"))
	p.healAbsorb:SetVertexColor(cvarColor("healPredictionHealAbsorbColor"))
	p.absorbText:SetTextColor(cvarColor("healPredictionAbsorbTextColor"))

	-- heal absorb: the part of the health fill that heals must first refill
	place(p.healAbsorb, bar, (health - healAbsorb) / maxHealth, health / maxHealth, vertical)

	-- absorb shield: after health and the incoming heals ElvUI draws; at full health only with "Absorb at Full Health"
	if not cvarOn("healPredictionAbsorb", true) then absorb = 0 end
	if cvarOn("healPredictionAbsorbFullHealth", false) and health + shownHeal + absorb >= maxHealth then
		place(p.absorb, bar, 1 - math.min(absorb, maxHealth) / maxHealth, 1, vertical)
	else
		local a0 = (health + shownHeal) / maxHealth
		place(p.absorb, bar, a0, a0 + absorb / maxHealth, vertical)
	end

	if cvarOn("healPredictionAbsorbText", false) and absorbAmount > 0 then
		p.absorbText:SetText(E:ShortValue(absorbAmount))
		p.absorbText:Show()
	else
		p.absorbText:Hide()
	end
end

function UF:UpdateHealComm(unit, myIncomingHeal, allIncomingHeal)
	local health = self.health
	local previousTexture = health:GetStatusBarTexture()

	previousTexture = UpdateFillBar(health, previousTexture, self.myBar, myIncomingHeal)
	UpdateFillBar(health, previousTexture, self.otherBar, allIncomingHeal)

	-- HoT: absorbs (allIncomingHeal is the "others" part here; the bars above show my + others)
	HoT_UpdateAbsorb(self, unit or (self.frame and self.frame.unit), (myIncomingHeal or 0) + (allIncomingHeal or 0))
end

-- HoT: called by oUF_HealComm4 when the element is disabled (ElvUI's heal prediction option off)
function UF.HoT_HideAbsorb(element)
	HoT_HideAbsorb(element)
end