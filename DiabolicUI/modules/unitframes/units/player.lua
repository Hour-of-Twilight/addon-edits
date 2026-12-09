local Addon, Engine = ...
local Module = Engine:GetModule("UnitFrames")
local UnitFrameWidget = Module:SetWidget("Unit: Player")

local UnitFrame = Engine:GetHandler("UnitFrame")
local Orb = Engine:GetHandler("Orb")
local StatusBar = Engine:GetHandler("StatusBar")

-- Lua API
local unpack, pairs = unpack, pairs

-- WoW API
local CreateFrame = CreateFrame
	
local LeftOrb = function(self, unit)
	local config = Module:GetStaticConfig("UnitFrames").visuals.units.player
	local db = Module:GetConfig("UnitFrames") 

	self:Size(unpack(config.left.size))
	self:Place(unpack(config.left.position))

	-- Health
	-------------------------------------------------------------------
	local orb_config = config.left.orbs.health
	local Health = Orb:New(self)
	Health:SetSize(unpack(orb_config.size))
	Health:SetPoint(unpack(orb_config.position))

	Health:SetStatusBarTexture(orb_config.layers.gradient.texture, "bar")
	Health:SetStatusBarTexture(orb_config.layers.moon.texture, "moon")
	Health:SetStatusBarTexture(orb_config.layers.smoke.texture, "smoke")
	Health:SetStatusBarTexture(orb_config.layers.shade.texture, "shade")

	Health:SetSparkTexture(orb_config.spark.texture)
	Health:SetSparkSize(unpack(orb_config.spark.size))
	Health:SetSparkOverflow(orb_config.spark.overflow)
	Health:SetSparkFlash(unpack(orb_config.spark.flash))
	Health:SetSparkFlashSize(unpack(orb_config.spark.flash_size))
	Health:SetSparkFlashTexture(orb_config.spark.flash_texture)

	Health.frequent = 1/120

	Health.Value = Health:GetOverlay():CreateFontString(nil, "OVERLAY")
	Health.Value:SetFontObject(config.texts.health.font_object)
	Health.Value:SetPoint(unpack(config.texts.health.position))
	Health.Value:SetTextColor(unpack(config.texts.health.color))
	Health.Value.showPercent = false
	Health.Value.showDeficit = false
	Health.Value.showMaximum = true
	
	Health.PostUpdate = function(self)
		local min, max = self:GetMinMaxValues()
		local value = self:GetValue()
		if UnitAffectingCombat("player") then
			self.Value:Show()
		else
			self.Value:Hide()
		end
	end
	
	-- CastBar
	-------------------------------------------------------------------
	local CastBar = StatusBar:New(self)
	CastBar:Hide()
	CastBar:SetSize(unpack(config.castbar.size))
	CastBar:SetStatusBarTexture(config.castbar.texture)
	CastBar:SetStatusBarColor(unpack(config.castbar.color))
	CastBar:SetSparkTexture(config.castbar.spark.texture)
	CastBar:SetSparkSize(unpack(config.castbar.spark.size))
	CastBar:SetSparkFlash(unpack(config.castbar.spark.flash))
	--CastBar:SetSmoothHZ(20/1000) -- needs to be more immediate than health/power changes
	CastBar:DisableSmoothing(true)
	
	self.Place(CastBar, unpack(config.castbar.position)) -- borrow the placement function which responds to keywords
	
	CastBar.Backdrop = CastBar:GetScaffold():CreateTexture(nil, "BACKGROUND")
	CastBar.Backdrop:SetSize(unpack(config.castbar.backdrop.size))
	CastBar.Backdrop:SetPoint(unpack(config.castbar.backdrop.position))
	CastBar.Backdrop:SetTexture(config.castbar.backdrop.texture)
	
	CastBar.SafeZone = CastBar:GetScaffold():CreateTexture(nil, "ARTWORK")
	CastBar.SafeZone:SetPoint("RIGHT")
	CastBar.SafeZone:SetPoint("TOP")
	CastBar.SafeZone:SetPoint("BOTTOM")
	CastBar.SafeZone:SetTexture(.7, 0, 0, .25)
	CastBar.SafeZone:SetWidth(0.0001)
	CastBar.SafeZone:Hide()
	
	--CastBar.SafeZone.Delay = CastBar:GetScaffold():CreateFontString(nil, "OVERLAY")
	--CastBar.SafeZone.Delay:SetFontObject(config.castbar.safezone.delay.font_object)
	--CastBar.SafeZone.Delay:SetPoint(unpack(config.castbar.safezone.delay.position))

	CastBar.Name = CastBar:GetScaffold():CreateFontString(nil, "OVERLAY")
	CastBar.Name:SetFontObject(config.castbar.name.font_object)
	CastBar.Name:SetPoint(unpack(config.castbar.name.position))

	CastBar.Overlay = CreateFrame("Frame", nil, CastBar:GetScaffold())
	CastBar.Overlay:SetAllPoints()

	CastBar.Border = CastBar.Overlay:CreateTexture(nil, "BORDER")
	CastBar.Border:SetSize(unpack(config.castbar.border.size))
	CastBar.Border:SetPoint(unpack(config.castbar.border.position))
	CastBar.Border:SetTexture(config.castbar.border.texture)

	
	self.Health = Health
	self.CastBar = CastBar

	-- HoT: combo points belong to the player, and HoT shows them at the player frame by default
	-- ("Combo Point Frame" setting). Same pips as the target frame, above the health globe.
	-------------------------------------------------------------------
	local MAX_COMBO_POINTS = MAX_COMBO_POINTS or 5
	local ComboPoints = CreateFrame("Frame", nil, self)
	local cw, ch, cp = 28, 10, 2
	local combo_r, combo_g, combo_b = .6, .15, .025
	local combo_r_last, combo_g_last, combo_b_last = .9686274509803922, .674509803921568, .1450980392156863
	ComboPoints:SetScale(.75)
	ComboPoints:SetSize(cw*MAX_COMBO_POINTS + cp*(MAX_COMBO_POINTS-1), ch)
	ComboPoints:SetPoint("BOTTOM", self, "TOP", 0, 44/.75)
	for i = 1, MAX_COMBO_POINTS do
		local ComboPoint = CreateFrame("Frame", nil, ComboPoints)
		ComboPoint:Hide()
		ComboPoint:SetSize(cw, ch)
		ComboPoint:SetPoint("BOTTOMLEFT", (cw + cp)*(i-1), 0)
		ComboPoint:SetBackdrop({
			bgFile = [[Interface\ChatFrame\ChatFrameBackground]],
			edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
			tile = false,
			edgeSize = 8,
			insets = { left = 2.5, right = 1.5, top = 2.5, bottom = 1.5 }
		})
		local r, g, b
		if i == 1 then
			r, g, b = combo_r, combo_g, combo_b
		elseif i == MAX_COMBO_POINTS then
			r, g, b = combo_r_last, combo_g_last, combo_b_last
		else
			r = combo_r + ((combo_r_last-combo_r)/(MAX_COMBO_POINTS - 2))*(i - 1)
			g = combo_g + ((combo_g_last-combo_g)/(MAX_COMBO_POINTS - 2))*(i - 1)
			b = combo_b + ((combo_b_last-combo_b)/(MAX_COMBO_POINTS - 2))*(i - 1)
		end
		ComboPoint:SetBackdropColor(r, g, b, 1)
		ComboPoint:SetBackdropBorderColor(0, 0, 0, 1)
		ComboPoints[i] = ComboPoint
	end
	self.ComboPoints = ComboPoints
	
end

local RightOrb = function(self, unit)
	local config = Module:GetStaticConfig("UnitFrames").visuals.units.player
	local db = Module:GetConfig("UnitFrames") 
	
	self:Size(unpack(config.right.size))
	self:Place(unpack(config.right.position))


	-- Power
	-------------------------------------------------------------------
	local orb_config = config.right.orbs.power
	local Power = Orb:New(self)
	Power:SetSize(unpack(orb_config.size))
	Power:SetPoint(unpack(orb_config.position))

	Power:SetStatusBarTexture(orb_config.layers.gradient.texture, "bar")
	Power:SetStatusBarTexture(orb_config.layers.moon.texture, "moon")
	Power:SetStatusBarTexture(orb_config.layers.smoke.texture, "smoke")
	Power:SetStatusBarTexture(orb_config.layers.shade.texture, "shade")

	Power:SetSparkTexture(orb_config.spark.texture)
	Power:SetSparkSize(unpack(orb_config.spark.size))
	Power:SetSparkOverflow(orb_config.spark.overflow)
	Power:SetSparkFlash(unpack(orb_config.spark.flash))
	Power:SetSparkFlashSize(unpack(orb_config.spark.flash_size))
	Power:SetSparkFlashTexture(orb_config.spark.flash_texture)

	Power.Value = Power:GetOverlay():CreateFontString(nil, "OVERLAY")
	Power.Value:SetFontObject(config.texts.power.font_object)
	Power.Value:SetPoint(unpack(config.texts.power.position))
	Power.Value:SetTextColor(unpack(config.texts.power.color))
	Power.Value.showPercent = false
	Power.Value.showDeficit = false
	Power.Value.showMaximum = true
	
	Power.frequent = 1/120
	
	Power.PostUpdate = function(self)
		local min, max = self:GetMinMaxValues()
		local value = self:GetValue()
		if UnitAffectingCombat("player") then
			self.Value:Show()
		else
			self.Value:Hide()
		end
	end
	
	self.Power = Power

	-- HoT: split globe. Every HoT player has mana and Focus (a HoT resource replacing rage and
	-- energy), and HoT's player frame shows health, mana and Focus. Mana fills the left half of the
	-- power globe and Focus the right half; the Focus element gives mana the whole globe back when
	-- there is no Focus to show (vehicles).
	-------------------------------------------------------------------
	local Focus = Orb:New(self)
	Focus:SetSize(unpack(orb_config.size))
	Focus:SetPoint(unpack(orb_config.position))

	Focus:SetStatusBarTexture(orb_config.layers.gradient.texture, "bar")
	Focus:SetStatusBarTexture(orb_config.layers.moon.texture, "moon")
	Focus:SetStatusBarTexture(orb_config.layers.smoke.texture, "smoke")
	Focus:SetStatusBarTexture(orb_config.layers.shade.texture, "shade")

	Focus:SetSparkTexture(orb_config.spark.texture)
	Focus:SetSparkSize(unpack(orb_config.spark.size))
	Focus:SetSparkOverflow(orb_config.spark.overflow)
	Focus:SetSparkFlash(unpack(orb_config.spark.flash))
	Focus:SetSparkFlashSize(unpack(orb_config.spark.flash_size))
	Focus:SetSparkFlashTexture(orb_config.spark.flash_texture)

	Power:SetCrop("LEFT")
	Focus:SetCrop("RIGHT")

	-- a thin line between the halves
	Focus.Divider = Focus:GetOverlay():CreateTexture(nil, "BACKGROUND")
	Focus.Divider:SetTexture(0, 0, 0, .75)
	Focus.Divider:SetSize(2, orb_config.size[2] * .9)
	Focus.Divider:SetPoint("CENTER", Focus:GetScaffold(), "CENTER", 0, 0)

	Focus.Value = Focus:GetOverlay():CreateFontString(nil, "OVERLAY")
	Focus.Value:SetFontObject(config.texts.focus.font_object)
	Focus.Value:SetPoint(unpack(config.texts.focus.position))
	Focus.Value:SetTextColor(unpack(config.texts.focus.color))
	Focus.Value:Hide()

	Focus.frequent = 1/120

	self.Focus = Focus
	
end

UnitFrameWidget.OnEnable = function(self)
	local config = self:GetStaticConfig("UnitFrames").visuals.units.player
	local db = self:GetConfig("UnitFrames") 

	self.Left = UnitFrame:New("player", Engine:GetFrame(), LeftOrb) -- health / main
	self.Right = UnitFrame:New("player", Engine:GetFrame(), RightOrb) -- power
	
	-- Disable Blizzard's castbars for player 
	self:GetHandler("BlizzardUI"):GetElement("CastBars"):Remove("player")
end

UnitFrameWidget.GetFrame = function(self)
	return self.Left, self.Right
end

