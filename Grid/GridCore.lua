--[[--------------------------------------------------------------------
	GridCore.lua
----------------------------------------------------------------------]]

local _, ns = ...

if not ns.L then ns.L = { } end
local L = setmetatable(ns.L, {
	__index = function(t, k)
		t[k] = k
		return k
	end
})

local waterfall = AceLibrary:HasInstance("Waterfall-1.0") and AceLibrary("Waterfall-1.0")

--{{{  Initialization

local Grid = AceLibrary("AceAddon-2.0"):new("AceEvent-2.0", "AceDB-2.0", "AceDebug-2.0", "AceModuleCore-2.0", "AceConsole-2.0")
Grid:SetModuleMixins("AceDebug-2.0", "AceEvent-2.0", "AceModuleCore-2.0")
Grid:RegisterDB("GridDB")
Grid.debugFrame = ChatFrame1

_G.Grid = Grid
Grid.L = L

-- HoT: Hour of Twilight is classless. A player's "class" is their archetype (picked by their
-- first talent point); before that, or while the server has not answered yet, they are a Timewalker.
-- The UnitClass token of a player is NOT used: it can be a stale stock class such as "WARRIOR".
local HOT_ARCHETYPE_TOKENS = {
	[12] = "TIMEWALKER", [13] = "SUB_WARDEN", [14] = "SUB_HISTORIAN", [15] = "SUB_WEAVER",
	[16] = "SUB_WATCHER", [17] = "SUB_RANGER", [18] = "SUB_SAVAGE",
}
Grid.IS_HOT = type(GetUnitSubclass) == "function"  -- HoT: detect HoT by its API
-- HoT: the seven player "classes" on HoT, in display order, with their archetype ids
Grid.HOT_CLASSES = {
	{ token = "TIMEWALKER", id = 12 }, { token = "SUB_WARDEN", id = 13 },
	{ token = "SUB_HISTORIAN", id = 14 }, { token = "SUB_WEAVER", id = 15 },
	{ token = "SUB_WATCHER", id = 16 }, { token = "SUB_RANGER", id = 17 },
	{ token = "SUB_SAVAGE", id = 18 },
}
local HOT_DEFAULT_NAMES = {
	TIMEWALKER = "Timewalker", SUB_WARDEN = "Warden", SUB_HISTORIAN = "Historian", SUB_WEAVER = "Weaver",
	SUB_WATCHER = "Watcher", SUB_RANGER = "Ranger", SUB_SAVAGE = "Savage",
}

function Grid.HoTClassName(entry)
	return (GetTimewalkerSubclassStr and GetTimewalkerSubclassStr(entry.id)) or HOT_DEFAULT_NAMES[entry.token]
end

-- HoT: use instead of UnitClass(unit) wherever the class token is used as a key
function Grid.UnitClass(unit)
	local name, token = UnitClass(unit)
	if Grid.IS_HOT and token and UnitIsPlayer(unit) then
		local id = GetUnitSubclass(unit)
		token = HOT_ARCHETYPE_TOKENS[id or 12] or "TIMEWALKER"
		name = (GetTimewalkerSubclassStr and GetTimewalkerSubclassStr(id)) or HOT_DEFAULT_NAMES[token]
	end
	return name, token
end

--{{{ AceOptions table

Grid.options = {
	type = "group",
	handler = Grid,
	args = {
		["DebugHeader"] = {
			type = "header",
			order = 104,
		},
		["debug"] = {
			type = "group",
			name = L["Debugging"],
			desc = L["Module debugging menu."],
			order = 105,
			args = {},
		},
	},
}

if waterfall then
	Grid.options.args["config"] = {
		type = "execute",
		name = L["Configure"],
		desc = L["Configure Grid"],
		guiHidden = true,
		func = function()
				waterfall:Open("Grid")
		end,
	}

	waterfall:Register("Grid", "aceOptions", Grid.options, "title", "Grid Configuration")
end

--}}}
--{{{ AceDB defaults

Grid.defaults = {
	debug = false,
	minimap = { },
}

--}}}
--}}}
--{{{  Module prototype

Grid.modulePrototype.core = Grid

function Grid.modulePrototype:OnInitialize()
	if not self.db then
		self.core:RegisterDefaults(self.name, "profile", self.defaultDB or {})
		self.db = self.core:AcquireDBNamespace(self.name)
	end
	self.debugFrame = Grid.debugFrame
	self.debugging = self.db.profile.debug
	self:Debug("OnInitialize")
	self.core:AddModuleDebugMenu(self)
	self:RegisterModules()
	self:RegisterEvent("ADDON_LOADED")
end

function Grid.modulePrototype:OnEnable()
	self:RegisterEvent("ADDON_LOADED")
	self:EnableModules()
end

function Grid.modulePrototype:OnDisable()
	self:DisableModules()
end

function Grid.modulePrototype:Reset()
	self.debugging = self.db.profile.debug
	self:Debug("Reset")
	self:ResetModules()
end

function Grid.modulePrototype:RegisterModules()
	for name,module in self:IterateModules() do
		self:RegisterModule(name, module)
	end
end

function Grid.modulePrototype:RegisterModule(name, module)
	self:Debug("Registering "..name)

	if not module.db then
		self.core:RegisterDefaults(name, "profile", module.defaultDB or {})
		module.db = self.core:AcquireDBNamespace(name)
	end

	if module.extraOptions and not module.options then
		module.options = {
			type = "group",
			name = module.menuName or module.name,
			desc = string.format(L["Options for %s."], module.name),
			args = {},
		}
		for name, option in pairs(module.extraOptions) do
			module.options.args[name] = option
		end
	end

	if module.options then
		self.options.args[name] = module.options
	end

	self.core:AddModuleDebugMenu(module)
end

function Grid.modulePrototype:EnableModules()
	for name,module in self:IterateModules() do
		self:ToggleModuleActive(module, true)
	end
end

function Grid.modulePrototype:DisableModules()
	for name,module in self:IterateModules() do
		self:ToggleModuleActive(module, false)
	end
end

function Grid.modulePrototype:ResetModules()
    for name,module in self:IterateModules() do
	self:Debug("Resetting " .. name)
	module.db = self.core:AcquireDBNamespace(name)
	module:Reset()
    end
end

function Grid.modulePrototype:ADDON_LOADED(addon)
	local name = GetAddOnMetadata(addon, "X-".. self.name .. "Module")
	if not name then return end

	local module = (Grid:GetModule(self.name):HasModule(name) and Grid:GetModule(self.name):GetModule(name)) or _G[name]
	if not module or not module.name then return end

	module.external = true

	self:RegisterModule(module.name, module)
end

--}}}

local activeTalentGroup

function Grid:OnInitialize()
	self:RegisterDefaults("profile", Grid.defaults)
	self:RegisterChatCommand("/grid", self.options)

	local function NoDualSpec()
		-- HoT: stock dual talent specs are replaced by HoT's talent loadouts, so the
		-- "swap profile on spec change" option can never trigger there. Hide it on HoT.
		if Grid.IS_HOT then return true end
		return GetNumTalentGroups() == 1
	end

	self.options.args.profile.args.choose.order = 1
	self.options.args.profile.args.other.order = 2
	self.options.args.profile.args.copy.order = 3
	self.options.args.profile.args.delete.order = 4
	self.options.args.profile.args.reset.order = 5

	self.options.args.profile.args.spacer = {
		type = "header",
		order = 6,
		disabled = true,
		hidden = NoDualSpec,
	}
	self.options.args.profile.args.dualEnabled = {
		name = L["Enable dual profile"],
		desc = L["Automatically swap profiles when switching talent specs."],
		type = "toggle",
		order = 7,
		get = function() return self.db.char.enabled end,
		set = function(enabled)
			if enabled and not self.db.char.talentGroup then
				self.db.char.talentGroup = activeTalentGroup
				self.db.char.profile = self:GetProfile()
				self.db.char.enabled = true
			else
				self.db.char.enabled = enabled
				self:CheckDualSpecState()
			end
		end,
		hidden = NoDualSpec,
	}
	self.options.args.profile.args.dualProfile = {
		name = L["Dual profile"],
		desc = L["Select the profile to swap with the current profile when switching talent specs."],
		type = "text",
		order = 8,
		get = function() return self.db.char.profile or self:GetProfile() end,
		set = function(value) self.db.char.profile = value end,
		validate = self["acedb-profile-list"],
		hidden = NoDualSpec,
		disabled = function() return not self.db.char.enabled end,
	}

	-- we need to save debugging state over sessions :(
	self.debugging = self.db.profile.debug

	self:AddModuleDebugMenu(self)

	self:RegisterModules()

	self:RegisterEvent("ADDON_LOADED")
end

function Grid:OnEnable()
	self:RegisterEvent("ADDON_LOADED")

	self:EnableModules()

	self:RegisterEvent("PLAYER_REGEN_DISABLED")
	self:RegisterEvent("PLAYER_REGEN_ENABLED")
	self:RegisterEvent("PLAYER_ENTERING_WORLD")

	self:TriggerEvent("Grid_Enabled")

	activeTalentGroup = GetActiveTalentGroup()
	self:CheckDualSpecState()
	self:RegisterEvent("PLAYER_TALENT_UPDATE")

	-- HoT: archetypes arrive from the server after login / after a unit appears, and change when
	-- the player spends their first talent point or resets. Refresh class colours and class filters.
	if Grid.IS_HOT then
		self:RegisterEvent("UNIT_LEVEL", "HoT_ClassMayHaveChanged")
		self:RegisterEvent("HOT_TALENT_LEARN_RESPONSE", "HoT_ClassMayHaveChanged")
		self:RegisterEvent("HOT_TALENT_RESET", "HoT_ClassMayHaveChanged")
		self:RegisterEvent("HOT_TALENT_LEARNT_UPDATE", "HoT_ClassMayHaveChanged")
	end
end

-- HoT: batch the refreshes (UNIT_LEVEL can fire for many units at once)
function Grid:HoT_ClassMayHaveChanged()
	self:ScheduleEvent("Grid_HoTClassRefresh", "Grid_ColorsChanged", 0.5)
end

StaticPopupDialogs["GRID_DISABLED"] = {
	text = L["Grid is disabled: use '/grid standby' to enable."],
	button1 = "Okay",
	timeout = 0,
	whileDead = 1,
}

function Grid:OnDisable()
	self:Debug("OnDisable")
	StaticPopup_Show("GRID_DISABLED")
	self:Print(L["Grid is disabled: use '/grid standby' to enable."])
	self:TriggerEvent("Grid_Disabled")
	self:DisableModules()
end

function Grid:OnProfileEnable()
	self.debugging = self.db.profile.debug
	self:Debug("Loaded profile", "(", self:GetProfile(), ")")
	self:ResetModules()
end

function Grid:RegisterModules()
	for name,module in self:IterateModules() do
		self:RegisterModule(name, module)
	end
end

function Grid:RegisterModule(name, module)
	self:Debug("Registering "..name)

	if not module.db then
		self:RegisterDefaults(name, "profile", module.defaultDB or {})
		module.db = self:AcquireDBNamespace(name)
	end

	if module.options then
		self.options.args[name] = module.options
	end

	self:AddModuleDebugMenu(module)
end

function Grid:AddModuleDebugMenu(module)
	local debugMenu = Grid.options.args.debug

	debugMenu.args[module.name] = {
		type = "toggle",
		name = module.name,
		desc = string.format(L["Toggle debugging for %s."], module.name),
		get = function()
			return module.db.profile.debug
		end,
		set = function(v)
			module.db.profile.debug = v
			module.debugging = v
		end,
	}

end

function Grid:EnableModules()
	for name,module in self:IterateModules() do
		self:ToggleModuleActive(module, true)
	end
end

function Grid:DisableModules()
	for name,module in self:IterateModules() do
		self:ToggleModuleActive(module, false)
	end
end

function Grid:ResetModules()
	for name, module in self:IterateModules() do
		self:Debug("Resetting " .. name)
		module.db = self:AcquireDBNamespace(name)
		module:Reset()
	end
end

function Grid:CheckDualSpecState()
	if Grid.IS_HOT then return end -- HoT: no stock dual spec (see NoDualSpec)
	if self.db.char.enabled and self.db.char.talentGroup ~= activeTalentGroup then
		local currentProfile = self:GetProfile()
		local newProfile = self.db.char.profile
		self.db.char.talentGroup = activeTalentGroup
		if newProfile ~= currentProfile then
			self:SetProfile(newProfile)
			self.db.char.profile = currentProfile
		end
	end
end

--{{{ Event handlers

function Grid:PLAYER_ENTERING_WORLD()
	-- this is needed for zoning while in combat
	self:PLAYER_REGEN_ENABLED()
end

function Grid:PLAYER_REGEN_DISABLED()
	self:Debug("Entering combat")
	self:TriggerEvent("Grid_EnteringCombat")
	Grid.inCombat = true
end

function Grid:PLAYER_REGEN_ENABLED()
	Grid.inCombat = InCombatLockdown() == 1
	if not Grid.inCombat then
		self:Debug("Leaving combat")
		self:TriggerEvent("Grid_LeavingCombat")
	end
end

function Grid:PLAYER_TALENT_UPDATE()
	local newTalentGroup = GetActiveTalentGroup()
	if activeTalentGroup ~= newTalentGroup then
		activeTalentGroup = newTalentGroup
		self:CheckDualSpecState()
	end
end

function Grid:ADDON_LOADED(addon)
	local name = GetAddOnMetadata(addon, "X-".. self.name .. "Module")
	if not name then return end

	local module = getglobal(name)
	if not module or not module.name then return end

	module.external = true

	self:RegisterModule(module.name, module)
end

--}}}