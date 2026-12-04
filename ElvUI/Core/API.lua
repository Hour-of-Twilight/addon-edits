local E, L, V, P, G = unpack(select(2, ...)); --Import: Engine, Locales, PrivateDB, ProfileDB, GlobalDB

--Lua functions
local _G = _G
local wipe, date = wipe, date
local format, select, type, ipairs, pairs = format, select, type, ipairs, pairs
local strmatch, strfind, tonumber, tostring = strmatch, strfind, tonumber, tostring
local tinsert, tremove = table.insert, table.remove
--WoW API / Variables
local GetActiveTalentGroup = GetActiveTalentGroup
local GetCVarBool = GetCVarBool
local GetFunctionCPUUsage = GetFunctionCPUUsage
local GetTalentTabInfo = GetTalentTabInfo
local RequestBattlefieldScoreData = RequestBattlefieldScoreData
local UnitGroupRolesAssigned = UnitGroupRolesAssigned
local UnitHasVehicleUI = UnitHasVehicleUI
local IsInInstance = IsInInstance
local IsSpellKnown = IsSpellKnown

local MAX_TALENT_TABS = MAX_TALENT_TABS
local NONE = NONE

do -- other non-english locales require this
	E.UnlocalizedClasses = {}
	for k, v in pairs(_G.LOCALIZED_CLASS_NAMES_MALE) do E.UnlocalizedClasses[v] = k end
	for k, v in pairs(_G.LOCALIZED_CLASS_NAMES_FEMALE) do E.UnlocalizedClasses[v] = k end

	function E:UnlocalizedClassName(className)
		return (className and className ~= "") and E.UnlocalizedClasses[className]
	end
end

local ServerClassDisplayMap = {
    [0] = "Timewalker",
    [1] = "Warrior",
    [2] = "Paladin",
    [3] = "Hunter",
    [4] = "Rogue",
    [5] = "Priest",
    [6] = "Death Knight",
    [7] = "Shaman",
    [8] = "Mage",
    [9] = "Warlock",
    [10] = "Druid",
    [11] = "Druid",
    [12] = "Timewalker",
    [13] = "Warden",
    [14] = "Historian",
    [15] = "Weaver",
    [16] = "Watcher",
    [17] = "Ranger",
    [18] = "Savage",
}

local ServerClassTokenMap = {
    [0] = "WARLOCK",
    [1] = "WARRIOR",
    [2] = "PALADIN",
    [3] = "HUNTER",
    [4] = "ROGUE",
    [5] = "PRIEST",
    [6] = "DEATHKNIGHT",
    [7] = "SHAMAN",
    [8] = "MAGE",
    [9] = "WARLOCK",
    [10] = "DRUID",
    [11] = "DRUID",
    -- HoT: HoT's own archetype tokens (in RAID_CLASS_COLORS / ElvUF.colors.class with HoT's colours), not WotLK
    -- classes: a Timewalker showed as a Warlock, a Warden as a Warrior, and so on.
    [12] = "TIMEWALKER",
    [13] = "SUB_WARDEN",
    [14] = "SUB_HISTORIAN",
    [15] = "SUB_WEAVER",
    [16] = "SUB_WATCHER",
    [17] = "SUB_RANGER",
    [18] = "SUB_SAVAGE",
}

-- HoT: archetype ids by token, for the archetype icons (GetTimewalkerSubclassIcon)
E.HoTArchetypeIDs = {
    TIMEWALKER = 12, SUB_WARDEN = 13, SUB_HISTORIAN = 14, SUB_WEAVER = 15,
    SUB_WATCHER = 16, SUB_RANGER = 17, SUB_SAVAGE = 18,
}

E.ServerClassDisplayMap = ServerClassDisplayMap
E.ServerClassTokenMap = ServerClassTokenMap

function E:GetServerClassInfo(unit)
    local localizedClass, classToken = UnitClass(unit)
    local displayName = localizedClass
    local subclassID

    if type(GetUnitSubclass) == "function" then
        local cachedSubclassID = GetUnitSubclass(unit)
        if cachedSubclassID ~= nil then
            subclassID = tonumber(cachedSubclassID)
            displayName = ServerClassDisplayMap[subclassID] or displayName
            classToken = ServerClassTokenMap[subclassID] or classToken
        elseif classToken and UnitIsPlayer(unit) then
            -- HoT: archetype not known yet (it arrives with UNIT_LEVEL): a player is a Timewalker until then.
            -- Their UnitClass token can be a stale stock class.
            displayName, classToken = ServerClassDisplayMap[12], "TIMEWALKER"
        end
    end

    return displayName, classToken, subclassID
end

-- HoT: class token for colouring/icons: the archetype for players, the stock class for NPCs
function E:HoTClassToken(unit)
    if not unit then return end
    local _, classToken = self:GetServerClassInfo(unit)
    return classToken
end

-- HoT: the level HoT's own UI shows for a unit. You: your item level, GetOurItemLevel() (HoT caps it at 300 on the
-- character window). Other players: their dungeon level (what HoT's frames show). NPCs: UnitLevel (HoT's scaled
-- level; bosses -1). Falls back to UnitLevel until the server's values arrive.
function E:HoTUnitLevel(unit)
    if not unit then return end
    if type(GetOurItemLevel) == "function" and UnitIsUnit(unit, "player") then
        local ilvl = GetOurItemLevel()
        if ilvl and ilvl > 0 then
            return math.min(math.floor(ilvl), 300)
        end
    elseif type(GetUnitDungeonLevel) == "function" and UnitIsPlayer(unit) then
        local level = GetUnitDungeonLevel(unit)
        if level and level > 0 then
            return level
        end
    end
    return UnitLevel(unit)
end

-- HoT: oUF's health/power class colouring uses this for players (Libraries/oUF/elements/health.lua, power.lua)
if E.oUF then
    E.oUF.HoTClassToken = function(unit) return E:HoTClassToken(unit) end
    E.oUF.HoTArchetypeIcon = function(classToken) return E:HoTArchetypeIcon(classToken) end
end

-- HoT: archetype icon (root talent icon) for a HoT token, or nil for stock classes / non-HoT clients
function E:HoTArchetypeIcon(classToken)
    local id = classToken and self.HoTArchetypeIDs[classToken]
    if id and type(GetTimewalkerSubclassIcon) == "function" then
        return GetTimewalkerSubclassIcon(id)
    end
end

function E:GetServerClassToken(unit)
    local _, classToken = self:GetServerClassInfo(unit)
    return classToken
end

function E:GetServerClassName(unit)
    local displayName = self:GetServerClassInfo(unit)
    return displayName
end

function E:GetServerClassID(unit)
    local _, _, subclassID = self:GetServerClassInfo(unit)
    return subclassID
end

function E:GetServerClassColor(unit)
    local classToken = self:GetServerClassToken(unit)
    return classToken and ((CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[classToken]) or RAID_CLASS_COLORS[classToken])
end

function E:FormatUnitNameForCache(unit)
    local name = UnitName(unit)
    if not name or name == "" then return nil end
    return name
end

function E:GetCachedUnitItemLevel(unit)
    if type(GetUnitItemLevel) ~= "function" then return nil end
    return GetUnitItemLevel(unit)
end

function E:GetServerClassTag(unit)
    local displayName, _, subclassID = self:GetServerClassInfo(unit)
    if subclassID ~= nil then
        return displayName, subclassID
    end

    local localizedClass = UnitClass(unit)
    return localizedClass
end

function E:IsServerClasslessClient()
    return type(GetUnitSubclass) == "function"
end

function E:RefreshMyServerClass()
    E.myLocalizedClass, E.myclass = UnitClass("player")
    E.myServerClassName, E.myServerClassToken, E.myServerClassID = E:GetServerClassInfo("player")
end

function E:PLAYER_LOGIN()
    self:RefreshMyServerClass()
end

-- HoT: the archetype arrives after login (UNIT_LEVEL) and changes with the first talent point or a reset.
-- When it changes, re-apply ElvUI's class-coloured borders/values (E:MyClassColor).
function E:HoT_ArchetypeUpdate(event, unit)
    if event == "UNIT_LEVEL" and unit ~= "player" then return end
    local old = self.myServerClassToken
    self:RefreshMyServerClass()
    if self.initialized and self.myServerClassToken ~= old then
        self:UpdateMedia()
        self:UpdateBorderColors()
        self:UpdateBackdropColors()
    end
end


function E:IsFoolsDay()
	return strfind(date(), "04/01/") and not E.global.aprilFools
end

function E:ScanTooltipTextures(clean, grabTextures)
	local textures
	for i = 1, 10 do
		local tex = _G["ElvUI_ScanTooltipTexture"..i]
		local texture = tex and tex:GetTexture()
		if texture then
			if grabTextures then
				if not textures then textures = {} end
				textures[i] = texture
			end
			if clean then
				tex:SetTexture()
			end
		end
	end

	return textures
end

function E:CheckTalentTree(tree)
	local talentTree = self.TalentTree
	if not talentTree then return false end

	if type(tree) == "number" then
		return tree == talentTree
	elseif type(tree) == "table" then
		for _, index in ipairs(tree) do
			if index == talentTree then
				return true
			end
		end
	end
end

function E:GetPlayerRole()
	local isTank, isHealer, isDamage = UnitGroupRolesAssigned("player")

	if isTank or isHealer or isDamage then
		return isTank and "TANK" or isHealer and "HEALER" or isDamage and "DAMAGER"
	else
		if self.HealingClasses[self.myclass] ~= nil and self:CheckTalentTree(self.HealingClasses[E.myclass]) then
			return "HEALER"
		elseif E.Role == "Tank" then
			return "TANK"
		else
			return "DAMAGER"
		end
	end
end

function E:GetTalentSpecInfo(isInspect)
	local talantGroup = GetActiveTalentGroup(isInspect)
	local maxPoints, specIdx, specName, specIcon = 0, 0

	for i = 1, MAX_TALENT_TABS do
		local name, icon, pointsSpent = GetTalentTabInfo(i, isInspect, nil, talantGroup)
		if maxPoints < pointsSpent then
			maxPoints = pointsSpent
			specIdx = i
			specName = name
			specIcon = icon
		end
	end

	if not specName then
		specName = NONE
	end
	if not specIcon then
		specIcon = "Interface\\Icons\\INV_Misc_QuestionMark"
	end

	return specIdx, specName, specIcon
end

function E:CheckRole(event)
	local talentTree = self:GetTalentSpecInfo()
	local role
	local classRole = self.ClassRole and self.ClassRole[self.myclass]

	if type(classRole) == "string" then
		role = classRole
	elseif type(classRole) == "table" and talentTree then
		if self.myclass == "DRUID" and talentTree == 2 then
			role = select(5, GetTalentInfo(talentTree, 22)) > 0 and "Tank" or "Melee"
		elseif self.myclass == "DEATHKNIGHT" and talentTree == 2 then
			role = select(5, GetTalentInfo(talentTree, 25)) > 0 and "Tank" or "Melee"
		else
			role = classRole[talentTree]
		end
	end

	if not role then
		role = "Melee"
	end

	-- HoT: classless with a custom talent tree, so neither the class nor stock talents say anything. Use the role
	-- assigned in the group (dungeon finder / role check), else whichever of spell power and attack power is
	-- higher (Caster or Melee). Used for the crit/haste/hit data texts, buff reminder and tank threat colours.
	if type(GetUnitSubclass) == "function" then
		local isTank, isHealer = UnitGroupRolesAssigned("player")
		if isTank then
			role = "Tank"
		elseif isHealer then
			role = "Caster"
		else
			local base, posBuff, negBuff = UnitAttackPower("player")
			local attackPower = (base or 0) + (posBuff or 0) + (negBuff or 0)
			local spellPower = 0
			for school = 2, 7 do
				spellPower = math.max(spellPower, GetSpellBonusDamage(school) or 0)
			end
			role = (spellPower > attackPower) and "Caster" or "Melee"
		end
		self:HoT_UpdateDispels()
	end

	if self.Role ~= role then
		self.Role = role
		self.TalentTree = talentTree
		self.callbacks:Fire("RoleChanged")
	end

	if type(GetUnitSubclass) ~= "function" and E.myclass == "SHAMAN" and self.DispelClasses and self.DispelClasses[self.myclass] then -- HoT: see HoT_UpdateDispels
		if talentTree == 3 and IsSpellKnown(51886) then
			self.DispelClasses[self.myclass].Curse = true
		else
			self.DispelClasses[self.myclass].Curse = false
		end
	end

	if event == "SPELL_UPDATE_USABLE" then
		self:UnregisterEvent(event)
	end
end

-- HoT: classless; the debuff types you can dispel come from the dispel spells you know, not from a class list.
-- GetSpellInfo(name) only returns something for spells in your spellbook. Stock dispels only: HoT spells with
-- other names aren't recognised.
local HOT_DISPEL_SPELLS = {
	[4987]  = {Poison = true, Magic = true, Disease = true}, -- Cleanse
	[1152]  = {Poison = true, Disease = true},               -- Purify
	[527]   = {Magic = true},                                -- Dispel Magic
	[528]   = {Disease = true},                              -- Cure Disease
	[552]   = {Disease = true},                              -- Abolish Disease
	[475]   = {Curse = true},                                -- Remove Curse (mage)
	[2782]  = {Curse = true},                                -- Remove Curse (druid)
	[8946]  = {Poison = true},                               -- Cure Poison (druid)
	[2893]  = {Poison = true},                               -- Abolish Poison
	[526]   = {Poison = true, Disease = true},               -- Cure Toxins
	[51886] = {Poison = true, Disease = true, Curse = true}, -- Cleanse Spirit
}

function E:HoT_UpdateDispels()
	local known = {}
	for spellID, types in pairs(HOT_DISPEL_SPELLS) do
		local name = GetSpellInfo(spellID)
		if name and GetSpellInfo(name) then
			for debuffType in pairs(types) do known[debuffType] = true end
		end
	end
	self.DispelClasses[self.myclass] = known
end

function E:IsDispellableByMe(debuffType)
	if not self.DispelClasses[self.myclass] then return end

	if self.DispelClasses[self.myclass][debuffType] then return true end
end

do
	local LBF = E.Libs.LBF
	local LBFGroupToTableElement = {
		["ActionBars"] = "actionbar",
		["Auras"] = "auras"
	}

	function E:LBFCallback(SkinID, _, _, Group)
		if not E.private then return end

		local element = LBFGroupToTableElement[Group]
		if element then
			if E.private[element].lbf.enable then
				E.private[element].lbf.skin = SkinID
			end
		end
	end

	if LBF then
		LBF:RegisterSkinCallback("ElvUI", E.LBFCallback, E)
	end
end

do
	local CPU_USAGE = {}
	local function CompareCPUDiff(showall, minCalls)
		local greatestUsage, greatestCalls, greatestName, newName, newFunc
		local greatestDiff, lastModule, mod, usage, calls, diff = 0

		for name, oldUsage in pairs(CPU_USAGE) do
			newName, newFunc = strmatch(name, "^([^:]+):(.+)$")
			if not newFunc then
				E:Print("CPU_USAGE:", name, newFunc)
			else
				if newName ~= lastModule then
					mod = E:GetModule(newName, true) or E
					lastModule = newName
				end
				usage, calls = GetFunctionCPUUsage(mod[newFunc], true)
				diff = usage - oldUsage
				if showall and (calls > minCalls) then
					E:Print("Name("..name..") Calls("..calls..") Diff("..(diff > 0 and format("%.3f", diff) or 0)..")")
				end
				if (diff > greatestDiff) and calls > minCalls then
					greatestName, greatestUsage, greatestCalls, greatestDiff = name, usage, calls, diff
				end
			end
		end

		if greatestName then
			E:Print(greatestName.." had the CPU usage of: "..(greatestUsage > 0 and format("%.3f", greatestUsage) or 0).."ms. And has been called "..greatestCalls.." times.")
		else
			E:Print("CPU Usage: No CPU Usage differences found.")
		end

		wipe(CPU_USAGE)
	end

	function E:GetTopCPUFunc(msg)
		if not GetCVarBool("scriptProfile") then
			E:Print("For `/cpuusage` to work, you need to enable script profiling via: `/console scriptProfile 1` then reload. Disable after testing by setting it back to 0.")
			return
		end

		local module, showall, delay, minCalls = strmatch(msg, "^(%S+)%s*(%S*)%s*(%S*)%s*(.*)$")
		local checkCore, mod = (not module or module == "") and "E"

		showall = (showall == "true" and true) or false
		delay = (delay == "nil" and nil) or tonumber(delay) or 5
		minCalls = (minCalls == "nil" and nil) or tonumber(minCalls) or 15

		wipe(CPU_USAGE)
		if module == "all" then
			for moduName, modu in pairs(self.modules) do
				for funcName, func in pairs(modu) do
					if (funcName ~= "GetModule") and (type(func) == "function") then
						CPU_USAGE[moduName..":"..funcName] = GetFunctionCPUUsage(func, true)
					end
				end
			end
		else
			if not checkCore then
				mod = self:GetModule(module, true)
				if not mod then
					self:Print(module.." not found, falling back to checking core.")
					mod, checkCore = self, "E"
				end
			else
				mod = self
			end
			for name, func in pairs(mod) do
				if (name ~= "GetModule") and type(func) == "function" then
					CPU_USAGE[(checkCore or module)..":"..name] = GetFunctionCPUUsage(func, true)
				end
			end
		end

		self:Delay(delay, CompareCPUDiff, showall, minCalls)
		self:Print("Calculating CPU Usage differences (module: "..(checkCore or module)..", showall: "..tostring(showall)..", minCalls: "..tostring(minCalls)..", delay: "..tostring(delay)..")")
	end
end

function E:RegisterObjectForVehicleLock(object, originalParent)
	if not object or not originalParent then
		E:Print("Error. Usage: RegisterObjectForVehicleLock(object, originalParent)")
		return
	end

	object = _G[object] or object
	--Entering/Exiting vehicles will often happen in combat.
	--For this reason we cannot allow protected objects.
	if object.IsProtected and object:IsProtected() then
		E:Print("Error. Object is protected and cannot be changed in combat.")
		return
	end

	--Check if we are already in a vehicles
	if UnitHasVehicleUI("player") then
		object:SetParent(E.HiddenFrame)
	end

	--Add object to table
	E.VehicleLocks[object] = originalParent
end

function E:UnregisterObjectForVehicleLock(object)
	if not object then
		E:Print("Error. Usage: UnregisterObjectForVehicleLock(object)")
		return
	end

	object = _G[object] or object
	--Check if object was registered to begin with
	if not E.VehicleLocks[object] then return end

	--Change parent of object back to original parent
	local originalParent = E.VehicleLocks[object]
	if originalParent then
		object:SetParent(originalParent)
	end

	--Remove object from table
	E.VehicleLocks[object] = nil
end

function E:EnterVehicleHideFrames(_, unit)
	if unit ~= "player" then return end

	for object in pairs(E.VehicleLocks) do
		object:SetParent(E.HiddenFrame)
	end
end

function E:ExitVehicleShowFrames(_, unit)
	if unit ~= "player" then return end

	for object, originalParent in pairs(E.VehicleLocks) do
		object:SetParent(originalParent)
	end
end

E.CreatedSpinnerFrames = {}

function E:CreateSpinnerFrame()
	local frame = CreateFrame("Frame")
	frame:EnableMouse(true)
	frame:Hide()

	frame.Background = frame:CreateTexture(nil, "BACKGROUND")
	frame.Background:SetTexture(0, 0, 0, 0.5)
	frame.Background:SetAllPoints()

	frame.Framing = frame:CreateTexture()
	frame.Framing:Size(48)
	frame.Framing:SetTexture(E.Media.Textures.StreamFrame)
	frame.Framing:SetPoint("CENTER")

	frame.Circle = frame:CreateTexture(nil, "BORDER")
	frame.Circle:Size(48)
	frame.Circle:SetTexture(E.Media.Textures.StreamCircle)
	frame.Circle:SetVertexColor(1, .82, 0)
	frame.Circle:SetPoint("CENTER")

	frame.Circle.Anim = frame.Circle:CreateAnimationGroup()
	frame.Circle.Anim:SetLooping("REPEAT")
	frame.Circle.Anim.Rotation = frame.Circle.Anim:CreateAnimation("Rotation")
	frame.Circle.Anim.Rotation:SetDuration(1)
	frame.Circle.Anim.Rotation:SetDegrees(-360)

	frame.Spark = frame:CreateTexture(nil, "OVERLAY")
	frame.Spark:Size(48)
	frame.Spark:SetTexture(E.Media.Textures.StreamSpark)
	frame.Spark:SetPoint("CENTER")

	frame.Spark.Anim = frame.Spark:CreateAnimationGroup()
	frame.Spark.Anim:SetLooping("REPEAT")
	frame.Spark.Anim.Rotation = frame.Spark.Anim:CreateAnimation("Rotation")
	frame.Spark.Anim.Rotation:SetDuration(1)
	frame.Spark.Anim.Rotation:SetDegrees(-360)

	return frame
end

function E:StartSpinnerFrame(parent, left, top, right, bottom)
	if parent.SpinnerFrame then return end

	local frame = #self.CreatedSpinnerFrames > 0 and tremove(self.CreatedSpinnerFrames) or self:CreateSpinnerFrame()

	frame:SetParent(parent)
	frame:SetFrameLevel(parent:GetFrameLevel() + 10)
	frame:ClearAllPoints()
	if top or bottom or left or right then
		frame:Point("TOPLEFT", left or 0, -top or 0)
		frame:Point("BOTTOMRIGHT", -right or 0, bottom or 0)
	else
		frame:SetAllPoints()
	end

	frame:Show()
	frame.Circle.Anim.Rotation:Play()
	frame.Spark.Anim.Rotation:Play()

	parent.SpinnerFrame = frame
end

function E:StopSpinnerFrame(parent)
	if not parent.SpinnerFrame then return end

	local frame = parent.SpinnerFrame
	frame:Hide()
	frame.Circle.Anim:Stop()
	frame.Spark.Anim:Stop()

	parent.SpinnerFrame = nil
	tinsert(self.CreatedSpinnerFrames, frame)
end

function E:RequestBGInfo()
	RequestBattlefieldScoreData()
end

function E:PLAYER_ENTERING_WORLD()
	if not self.MediaUpdated then
		self:UpdateMedia()
		self.MediaUpdated = true
	end

	local _, instanceType = IsInInstance()
	if instanceType == "pvp" then
		self.BGTimer = self:ScheduleRepeatingTimer("RequestBGInfo", 5)
		self:RequestBGInfo()
	elseif self.BGTimer then
		self:CancelTimer(self.BGTimer)
		self.BGTimer = nil
	end
end

function E:PLAYER_LEVEL_UP(_, level)
	E.mylevel = level
	E:RefreshMyServerClass()
end

function E:LoadAPI()
	self:RegisterEvent("PLAYER_LOGIN")
	self:RegisterEvent("PLAYER_LEVEL_UP")
	-- HoT: archetype arrives / changes (see E:HoT_ArchetypeUpdate)
	if type(GetUnitSubclass) == "function" then
		-- HoT: role and dispels come from your group role, stats and spellbook (see E:CheckRole)
		self:RegisterEvent("SPELLS_CHANGED", "CheckRole")
		self:RegisterEvent("PLAYER_ROLES_ASSIGNED", "CheckRole")
		self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", "CheckRole")
		self:RegisterEvent("UNIT_LEVEL", "HoT_ArchetypeUpdate")
		for _, event in ipairs({"HOT_TALENT_LEARN_RESPONSE", "HOT_TALENT_RESET", "HOT_TALENT_LEARNT_UPDATE"}) do
			pcall(self.RegisterEvent, self, event, "HoT_ArchetypeUpdate")
		end
	end
	self:RegisterEvent("PLAYER_ENTERING_WORLD")
	self:RegisterEvent("SPELL_UPDATE_USABLE", "CheckRole")
	self:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED", "CheckRole")
	self:RegisterEvent("PLAYER_TALENT_UPDATE", "CheckRole")
--	self:RegisterEvent("CHARACTER_POINTS_CHANGED", "CheckRole")
--	self:RegisterEvent("UNIT_INVENTORY_CHANGED", "CheckRole")
--	self:RegisterEvent("UPDATE_BONUS_ACTIONBAR", "CheckRole")
	self:RegisterEvent("UNIT_ENTERED_VEHICLE", "EnterVehicleHideFrames")
	self:RegisterEvent("UNIT_EXITED_VEHICLE", "ExitVehicleShowFrames")
	self:RegisterEvent("UI_SCALE_CHANGED", "PixelScaleChanged")

	if date("%d%m") ~= "0104" then
		E.global.aprilFools = nil
	end

	do -- setup cropIcon texCoords
		local opt = E.db.general.cropIcon
		local modifier = 0.04 * opt
		for i, v in ipairs(E.TexCoords) do
			if i % 2 == 0 then
				E.TexCoords[i] = v - modifier
			else
				E.TexCoords[i] = v + modifier
			end
		end
	end
end