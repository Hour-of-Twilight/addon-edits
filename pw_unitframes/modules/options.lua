local addon = select(2,...);
local config = addon.config;

--[[
	HoT: options panel for HoT's Settings window (Esc menu > Settings > AddOns tab). pw_unitframes had no
	in-game settings; everything lived in core/config.lua. Settings here are saved in _appdata.options (the
	addon's account-wide SavedVariables) and override the config.lua defaults when the addon loads
	(modules/init.lua calls addon.LoadSettings, then addon.ApplySettings). They apply immediately: HoT's
	Settings window never calls panel.cancel or panel.default. Frame sizes and party target visibility can't
	change in combat, so those wait until combat ends.
]]

-- /* settings shown in the panel: config section, key */
local SETTINGS = {
	-- portraits
	{'global', 'classportraits'},
	-- frame sizes
	{'player', 'scale'}, {'target', 'scale'}, {'focus', 'scale'}, {'party', 'scale'}, {'targettarget', 'scale'},
	-- party
	{'party', 'show_buffs'}, {'party', 'show_debuffs'}, {'party', 'castbar_show'}, {'targettarget', 'partytargets'},
	-- names and levels
	{'player', 'name'}, {'player', 'level'}, {'target', 'name'}, {'target', 'level'},
	-- player frame
	{'player', 'elite'},
}

local function get(section, key) return config[section][key] end

local function set(section, key, value)
	config[section][key] = value
	if _appdata then
		_appdata.options = _appdata.options or {}
		_appdata.options[section..'.'..key] = value
	end
end

-- /* called at ADDON_LOADED (modules/init.lua), before the frames are set up */
function addon.LoadSettings()
	_appdata.options = _appdata.options or {}
	local saved = _appdata.options
	-- the first version of this panel saved the portrait choice on its own
	if _appdata.classportraits ~= nil and saved['global.classportraits'] == nil then
		saved['global.classportraits'] = _appdata.classportraits
	end
	_appdata.classportraits = nil
	for _, s in ipairs(SETTINGS) do
		local value = saved[s[1]..'.'..s[2]]
		if value ~= nil then config[s[1]][s[2]] = value end
	end
end

-- /* apply the settings to the frames */
local function show_alpha(obj, on) if obj then obj:SetAlpha(on and 1 or 0) end end

local pending
local function apply_protected()
	-- sizes and party target visibility touch secure frames: not in combat
	if InCombatLockdown() then
		if not pending then
			pending = CreateFrame('Frame')
			pending:SetScript('OnEvent', function(self)
				self:UnregisterEvent('PLAYER_REGEN_ENABLED')
				apply_protected()
			end)
		end
		pending:RegisterEvent('PLAYER_REGEN_ENABLED')
		return
	end
	PlayerFrame:SetScale(config.player.scale)
	TargetFrame:SetScale(config.target.scale)
	FocusFrame:SetScale(config.focus.scale)
	for i = 1, MAX_PARTY_MEMBERS do
		local frame = _G['PartyMemberFrame'..i]
		if frame then frame:SetScale(config.party.scale) end
		local partytarget = _G['PartyTargetFrame'..i]
		if partytarget then
			if config.targettarget.partytargets then partytarget:Show() else partytarget:Hide() end
		end
	end
	for _, frame in ipairs({TargetFrameToT, FocusFrameToT}) do
		if frame then frame:SetScale(config.targettarget.scale) end
	end
end

function addon.ApplySettings()
	apply_protected()

	-- player frame border: elite dragon or plain (as modules/player.lua; not while the vehicle art is shown)
	if PlayerFrame.state ~= 'vehicle' then
		addon.check_texture(PlayerFrameTexture, config.player.elite and config.media.targetElite or config.media.targetFrame)
	end

	-- names and levels (the target settings also style the focus frame, see modules/target.lua)
	show_alpha(PlayerName, config.player.name)
	show_alpha(PlayerLevelText, config.player.level)
	for _, frame in ipairs({TargetFrame, FocusFrame}) do
		show_alpha(frame.name, config.target.name)
		show_alpha(frame.levelText, config.target.level)
	end

	-- party auras, cast bars and targets
	local party = config.party
	for i = 1, MAX_PARTY_MEMBERS do
		local frame = _G['PartyMemberFrame'..i]
		for k = 1, MAX_PARTY_DEBUFFS do show_alpha(_G['PartyMemberFrame'..i..'Debuff'..k], party.show_debuffs) end
		if party.show_buffs then
			if frame and frame:IsShown() and frame.unit and RefreshBuffs then RefreshBuffs(frame, frame.unit, MAX_PARTY_BUFFS) end
		else
			for j = 1, MAX_PARTY_BUFFS do
				local buff = _G['PartyMemberFrame'..i..'Buff'..j]
				if buff then buff:Hide() end
			end
		end
		local castbar = _G['PartyCastingBar'..i]
		if castbar and not party.castbar_show then castbar:Hide() end
		local partytarget = _G['PartyTargetFrame'..i]
		if partytarget and not config.targettarget.partytargets then partytarget:SetAlpha(0) end
	end

	if addon.RefreshPortraits then addon.RefreshPortraits() end
end

--[[ /* panel */ ]]
local panel = CreateFrame('Frame', 'pw_unitframesOptionsPanel', UIParent)
panel.name = 'pw_unitframes'
panel:Hide()

-- scroll frame filling the panel (HoT's Settings canvas is larger than the stock options container)
local scroll = CreateFrame('ScrollFrame', 'pw_unitframesOptionsScroll', panel, 'UIPanelScrollFrameTemplate')
scroll:SetPoint('TOPLEFT', panel, 'TOPLEFT', 0, -4)
scroll:SetPoint('BOTTOMRIGHT', panel, 'BOTTOMRIGHT', -28, 4)
local content = CreateFrame('Frame', nil, scroll)
content:SetSize(400, 600)
scroll:SetScrollChild(content)

local controls, lastItems, sliders = {}, {}, nil

local function text(parent, font, r, g, b)
	local fs = content:CreateFontString(nil, 'ARTWORK', font)
	fs:SetJustifyH('LEFT')
	if r then fs:SetTextColor(r, g, b) end
	return fs
end

-- column helpers: left column runs from the left edge to the centre, right column from the centre to the right
local function place(obj, anchor, y, column, x, stretch)
	if anchor then
		obj:SetPoint('TOPLEFT', anchor, 'BOTTOMLEFT', x or 0, y)
	elseif column == 'right' then
		obj:SetPoint('TOPLEFT', content, 'TOP', 10 + (x or 0), y)
	else
		obj:SetPoint('TOPLEFT', content, 'TOPLEFT', 16 + (x or 0), y)
	end
	if stretch then
		if column == 'right' then obj:SetPoint('RIGHT', content, 'RIGHT', -16, 0)
		else obj:SetPoint('RIGHT', content, 'TOP', -10, 0) end
	end
	lastItems[column] = obj
end

local function header(label, anchor, y, column)
	local fs = text(content, 'GameFontNormal')
	fs:SetText(label)
	place(fs, anchor, y, column)
	return fs
end

local function description(label, anchor, column, x)
	local fs = text(content, 'GameFontHighlightSmall', .7, .7, .7)
	fs:SetText(label)
	place(fs, anchor, -2, column, x, true)
	return fs
end

local function checkbox(section, key, label, desc, anchor, y, column)
	local name = 'pw_unitframesOptions_'..section..'_'..key
	local cb = CreateFrame('CheckButton', name, content, 'OptionsCheckButtonTemplate')
	place(cb, anchor, y, column)
	_G[name..'Text']:SetText(label)
	cb:SetScript('OnClick', function(self)
		set(section, key, self:GetChecked() and true or false)
		addon.ApplySettings()
	end)
	cb.refresh = function() cb:SetChecked(get(section, key)) end
	tinsert(controls, cb)
	if desc then return description(desc, cb, column, 26) end
	return cb
end

local function slider(section, key, label, anchor, y, column)
	local name = 'pw_unitframesOptions_'..section..'_'..key
	local s = CreateFrame('Slider', name, content, 'OptionsSliderTemplate')
	place(s, anchor, y, column) -- width set by layout() to fill the column
	s:SetMinMaxValues(.5, 2)
	s:SetValueStep(.02)
	_G[name..'Low']:SetText('0.5')
	_G[name..'High']:SetText('2.0')
	local function caption(value) _G[name..'Text']:SetText(format('%s: %.2f', label, value)) end
	s:SetScript('OnValueChanged', function(self, value)
		value = floor(value * 50 + .5) / 50
		caption(value)
		if self.loading or value == get(section, key) then return end
		set(section, key, value)
		addon.ApplySettings()
	end)
	s.refresh = function()
		s.loading = true
		s:SetValue(get(section, key))
		caption(get(section, key))
		s.loading = nil
	end
	tinsert(controls, s)
	sliders = sliders or {}
	tinsert(sliders, s)
	return s
end

-- title (full width)
local title = text(content, 'GameFontNormalLarge')
title:SetText('pw_unitframes')
title:SetPoint('TOPLEFT', content, 'TOPLEFT', 16, -12)
local subtitle = text(content, 'GameFontHighlightSmall')
subtitle:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -8)
subtitle:SetPoint('RIGHT', content, 'RIGHT', -16, 0)
subtitle:SetText('Changes apply immediately. Frame sizes and party targets change after combat if you are fighting.')

local TOP = -64 -- below the title, where both columns start

-- left column: portraits
local h = header('Portraits', nil, TOP, 'left')
local function radio(name, label, desc, anchor, y)
	local button = CreateFrame('CheckButton', name, content, 'UIRadioButtonTemplate')
	place(button, anchor, y, 'left')
	_G[name..'Text']:SetFontObject('GameFontHighlight')
	_G[name..'Text']:SetText(label)
	button.desc = description(desc, button, 'left', 22)
	return button
end
local archetype = radio('pw_unitframesOptionsPortraitArchetype', 'Archetype icons',
	"Players show their archetype's icon (Timewalker, Warden, Historian, ...). NPCs keep their normal portrait.",
	h, -8)
local character = radio('pw_unitframesOptionsPortraitCharacter', 'Character portraits',
	'Players show their normal character portrait.', archetype.desc, -10)
local function set_classportraits(value)
	set('global', 'classportraits', value)
	archetype:SetChecked(value)
	character:SetChecked(not value)
	if addon.RefreshPortraits then addon.RefreshPortraits() end
end
archetype:SetScript('OnClick', function() set_classportraits(true) end)
character:SetScript('OnClick', function() set_classportraits(false) end)
archetype.refresh = function()
	local on = config.global.classportraits and true or false
	archetype:SetChecked(on)
	character:SetChecked(not on)
end
tinsert(controls, archetype)

-- left column: frame positions (the same mover as /mover, core/anchor.lua)
h = header('Frame positions', character.desc, -20, 'left')
h:SetPoint('TOPLEFT', character.desc, 'BOTTOMLEFT', -22, -20)
local moveButton = CreateFrame('Button', 'pw_unitframesOptionsMoveFrames', content, 'UIPanelButtonTemplate')
moveButton:SetSize(140, 22)
place(moveButton, h, -8, 'left')
moveButton:SetText('Move Frames')
local moveDesc = description('Closes this window and shows a box over every frame; drag them where you want. '
	..'Click Lock in the console to save, or Reset to restore the default layout. '
	..'Also available by typing /mover in chat. Not available in combat.', moveButton, 'left')
moveButton:SetScript('OnClick', function()
	if InCombatLockdown() then
		return UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT, 1, .1, .1)
	end
	-- close the Settings window (and the Esc menu behind it) so the frames can be seen and dragged
	if DHOptionsFrame and DHOptionsFrame:IsShown() then DHOptionsFrame:Hide() end
	if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then HideUIPanel(InterfaceOptionsFrame) end
	if GameMenuFrame and GameMenuFrame:IsShown() then HideUIPanel(GameMenuFrame) end
	addon:toggle_anchors()
end)

-- left column: party
h = header('Party', moveDesc, -20, 'left')
local last = checkbox('party', 'show_buffs', 'Party buffs', nil, h, -6, 'left')
last = checkbox('party', 'show_debuffs', 'Party debuffs', nil, last, -2, 'left')
last = checkbox('party', 'castbar_show', 'Party cast bars', nil, last, -2, 'left')
last = checkbox('targettarget', 'partytargets', 'Party targets',
	'Small frames beside the party showing what each member is targeting.', last, -2, 'left')

-- right column: frame sizes
h = header('Frame sizes', nil, TOP, 'right')
last = slider('player', 'scale', 'Player', h, -24, 'right')
last = slider('target', 'scale', 'Target', last, -30, 'right')
last = slider('focus', 'scale', 'Focus', last, -30, 'right')
last = slider('party', 'scale', 'Party', last, -30, 'right')
last = slider('targettarget', 'scale', 'Target of target', last, -30, 'right')

-- right column: names and levels
h = header('Names and levels', last, -28, 'right')
last = checkbox('player', 'name', 'Player name', nil, h, -6, 'right')
last = checkbox('player', 'level', 'Player level', nil, last, -2, 'right')
last = checkbox('target', 'name', 'Target & focus name', nil, last, -2, 'right')
last = checkbox('target', 'level', 'Target & focus level', nil, last, -2, 'right')

-- right column: player frame
h = header('Player frame', last, -20, 'right')
last = checkbox('player', 'elite', 'Player frame dragon',
	'The gold elite dragon around your own portrait. Off: the plain frame border.', h, -6, 'right')

-- size the scroll child: full width, tall enough for the longer column
local function layout()
	local w = scroll:GetWidth()
	if w and w > 0 then
		content:SetWidth(w)
		for _, s in ipairs(sliders or {}) do s:SetWidth(math.max(140, w / 2 - 26)) end -- right column width
	end
	local top = content:GetTop()
	if not top then return end
	local bottom = top
	for _, obj in pairs(lastItems) do
		local b = obj:GetBottom()
		if b and b < bottom then bottom = b end
	end
	content:SetHeight(top - bottom + 20)
end
scroll:SetScript('OnSizeChanged', layout)

local function refresh()
	for _, c in ipairs(controls) do c.refresh() end
	layout()
	-- positions are only known after the first frame on screen: measure again then
	content:SetScript('OnUpdate', function(self)
		self:SetScript('OnUpdate', nil)
		layout()
	end)
end
panel:SetScript('OnShow', refresh)
panel.refresh = refresh

InterfaceOptions_AddCategory(panel)
