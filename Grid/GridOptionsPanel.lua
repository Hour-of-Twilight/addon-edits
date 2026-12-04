--[[--------------------------------------------------------------------
	GridOptionsPanel.lua
	HoT: settings panel for HoT's Settings window (Esc > Settings > AddOns > Grid).

	Grid's settings are an Ace2 options table (Grid.options) that its modules fill in at runtime
	(layouts, frames, indicators, statuses, profiles). Before, they could only be changed with
	/grid typed in chat (the Waterfall/Dewdrop menus aren't included). This panel draws the same
	table: sections on the left, the selected section's settings on the right. It calls the same
	get/set functions as /grid, so everything applies immediately (HoT's Settings window never calls
	panel.cancel or panel.default) and stays in step with /grid. "/grid config" opens it.
----------------------------------------------------------------------]]

local Grid = Grid
if not Grid or not Grid.options then return end

local TREE_WIDTH = 180
local ROW_GAP = 8

--{{{ Ace2 option helpers

local function OptName(o)
	return o.guiName or o.name or ""
end

-- calls an Ace2 get/set/func/hidden/disabled value the way AceConsole does
local function Call(handler, f, passValue, ...)
	if type(f) == "function" then
		if passValue ~= nil then return f(passValue, ...) end
		return f(...)
	elseif type(f) == "string" and handler and type(handler[f]) == "function" then
		if passValue ~= nil then return handler[f](handler, passValue, ...) end
		return handler[f](handler, ...)
	end
end

local function Check(handler, v, passValue)
	if type(v) == "function" or type(v) == "string" then
		return Call(handler, v, passValue) and true or false
	end
	return v and true or false
end

local function IsHidden(o, handler)
	return Check(handler, o.hidden, o.passValue) or Check(handler, o.guiHidden, o.passValue)
end

local function SortedKeys(args)
	local keys = {}
	for k, o in pairs(args) do
		if type(o) == "table" and o.type then keys[#keys + 1] = k end
	end
	local function order(o)
		local n = tonumber(o.order) or 100
		if n < 0 then n = 100000 + n end -- Ace2: negative orders go last
		return n
	end
	table.sort(keys, function(a, b)
		local oa, ob = order(args[a]), order(args[b])
		if oa ~= ob then return oa < ob end
		return tostring(OptName(args[a])) < tostring(OptName(args[b]))
	end)
	return keys
end

local function HasVisibleGroups(o, handler)
	if type(o.args) ~= "table" then return false end
	for _, child in pairs(o.args) do
		if type(child) == "table" and child.type == "group" and not IsHidden(child, child.handler or handler) then
			return true
		end
	end
	return false
end

-- walks a path ({ "frame", "text2" }) down Grid.options; returns option, handler, disabled
local function Resolve(path)
	local o = Grid.options
	local handler = o.handler or Grid
	local disabled = Check(handler, o.disabled, o.passValue)
	for _, key in ipairs(path) do
		local child = o.args and o.args[key]
		if type(child) ~= "table" then return nil end
		o = child
		handler = o.handler or handler
		disabled = disabled or Check(handler, o.disabled, o.passValue)
	end
	return o, handler, disabled
end

local function PathKey(path)
	return table.concat(path, "\001")
end

--}}}
--{{{ panel and layout frames

local panel = CreateFrame("Frame", "GridOptionsPanel", UIParent)
panel.name = "Grid"
panel:Hide()

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("Grid")

local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
subtitle:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
subtitle:SetJustifyH("LEFT")
subtitle:SetText("Choose a section on the left. Changes apply immediately. The same settings are available with /grid.")

local treeBox = CreateFrame("Frame", nil, panel)
treeBox:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -56)
treeBox:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 10, 10)
treeBox:SetWidth(TREE_WIDTH + 26)
treeBox:SetBackdrop({
	bgFile = "Interface\\ChatFrame\\ChatFrameBackground", tile = true, tileSize = 16,
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
	insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
treeBox:SetBackdropColor(0, 0, 0, 0.4)
treeBox:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)

local treeScroll = CreateFrame("ScrollFrame", "GridOptionsPanelTree", treeBox, "UIPanelScrollFrameTemplate")
treeScroll:SetPoint("TOPLEFT", 4, -6)
treeScroll:SetPoint("BOTTOMRIGHT", -26, 6)
local treeContent = CreateFrame("Frame", nil, treeScroll)
treeContent:SetWidth(TREE_WIDTH)
treeContent:SetHeight(1)
treeScroll:SetScrollChild(treeContent)

local contentScroll = CreateFrame("ScrollFrame", "GridOptionsPanelContent", panel, "UIPanelScrollFrameTemplate")
contentScroll:SetPoint("TOPLEFT", treeBox, "TOPRIGHT", 8, -4)
contentScroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -30, 10)
local content = CreateFrame("Frame", nil, contentScroll)
content:SetWidth(400)
content:SetHeight(1)
contentScroll:SetScrollChild(content)

--}}}
--{{{ state

local selected = {}          -- path of the selected group
local expanded = { [""] = true }
local rendering = false
local Render                  -- forward

local refreshFrame = CreateFrame("Frame")
refreshFrame:Hide()
refreshFrame:SetScript("OnUpdate", function(self)
	self:Hide()
	if panel:IsVisible() then Render() end
end)
-- redraw on the next frame: setting a value can change which options exist (statuses, indicators, profiles)
local function QueueRefresh()
	refreshFrame:Show()
end

local function ShowTooltip(self)
	local o = self.opt
	if not o then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(OptName(o), 1, 1, 1)
	if o.desc and o.desc ~= OptName(o) then
		GameTooltip:AddLine(o.desc, nil, nil, nil, true)
	end
	GameTooltip:Show()
end

local function HideTooltip()
	GameTooltip:Hide()
end

--}}}
--{{{ widget pools

local pools, used = {}, {}

local function Acquire(kind, create)
	pools[kind] = pools[kind] or {}
	used[kind] = used[kind] or 0
	used[kind] = used[kind] + 1
	local w = pools[kind][used[kind]]
	if not w then
		w = create(used[kind])
		pools[kind][used[kind]] = w
	end
	w:ClearAllPoints()
	w:Show()
	return w
end

local function ReleaseAll()
	for kind, list in pairs(pools) do
		for _, w in ipairs(list) do
			w:Hide()
			w.opt = nil
		end
		used[kind] = 0
	end
end

local function NewLabel(parent, font)
	local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontNormalSmall")
	fs:SetJustifyH("LEFT")
	return fs
end

local creators = {}

function creators.header(i)
	local f = CreateFrame("Frame", nil, content)
	f:SetHeight(24)
	f.text = NewLabel(f, "GameFontNormal")
	f.text:SetPoint("BOTTOMLEFT", 0, 6)
	f.line = f:CreateTexture(nil, "ARTWORK")
	f.line:SetTexture(1, 1, 1, 0.2)
	f.line:SetHeight(1)
	f.line:SetPoint("BOTTOMLEFT", 0, 2)
	f.line:SetPoint("BOTTOMRIGHT", 0, 2)
	return f
end

function creators.toggle(i)
	local name = "GridOptionsPanelCheck" .. i
	local cb = CreateFrame("CheckButton", name, content, "InterfaceOptionsCheckButtonTemplate")
	cb.label = _G[name .. "Text"]
	cb.label:SetJustifyH("LEFT")
	cb:SetScript("OnEnter", ShowTooltip)
	cb:SetScript("OnLeave", HideTooltip)
	cb:SetScript("OnClick", function(self)
		if rendering or not self.opt then return end
		Call(self.handler, self.opt.set, self.opt.passValue, self:GetChecked() and true or false)
		QueueRefresh()
	end)
	return cb
end

local function RoundToStep(o, v)
	local min, step = o.min or 0, o.step
	if step and step > 0 then
		v = math.floor((v - min) / step + 0.5) * step + min
	end
	return v
end

local function FormatRange(o, v)
	if o.isPercent then
		return string.format("%d%%", math.floor(v * 100 + 0.5))
	elseif o.step and o.step >= 1 then
		return string.format("%d", v)
	end
	return string.format("%.2f", v)
end

function creators.range(i)
	local name = "GridOptionsPanelSlider" .. i
	local s = CreateFrame("Slider", name, content, "OptionsSliderTemplate")
	s.label = _G[name .. "Text"]
	s.low = _G[name .. "Low"]
	s.high = _G[name .. "High"]
	s.value = s:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	s.value:SetPoint("TOP", s, "BOTTOM", 0, 2)
	s:SetScript("OnEnter", ShowTooltip)
	s:SetScript("OnLeave", HideTooltip)
	s:SetScript("OnValueChanged", function(self, v)
		if not self.opt then return end
		v = RoundToStep(self.opt, v)
		self.value:SetText(FormatRange(self.opt, v))
		if rendering or v == self.current then return end
		self.current = v
		Call(self.handler, self.opt.set, self.opt.passValue, v)
	end)
	s:SetScript("OnMouseUp", QueueRefresh)
	return s
end

local function ValidateItems(o)
	local items = {}
	if type(o.validate) == "table" then
		for k, v in pairs(o.validate) do
			if type(k) == "number" then
				items[#items + 1] = { key = v, label = tostring(v) } -- Ace2: an array sets its values
			else
				items[#items + 1] = { key = k, label = tostring(v) } -- a map sets its keys
			end
		end
	end
	table.sort(items, function(a, b) return a.label < b.label end)
	return items
end

local function DropDown_Fill(dd)
	local o = dd.opt
	if not o then return end
	local current = o.get and Call(dd.handler, o.get, o.passValue)
	for _, item in ipairs(ValidateItems(o)) do
		local info = UIDropDownMenu_CreateInfo()
		info.text = item.label
		info.arg1 = item.key
		info.checked = (item.key == current)
		info.func = function(_, key)
			Call(dd.handler, o.set, o.passValue, key)
			QueueRefresh()
		end
		UIDropDownMenu_AddButton(info)
	end
end

function creators.dropdown(i)
	local name = "GridOptionsPanelDropDown" .. i
	local f = CreateFrame("Frame", nil, content)
	f:SetHeight(48)
	f.label = NewLabel(f)
	f.label:SetPoint("TOPLEFT", 4, 0)
	f.dd = CreateFrame("Frame", name, f, "UIDropDownMenuTemplate")
	f.dd:SetPoint("TOPLEFT", f, "TOPLEFT", -14, -14)
	f.button = _G[name .. "Button"]
	local dd = f.dd
	f.dd.init = function() DropDown_Fill(dd) end -- a closure: doesn't depend on the arguments the client passes
	f:EnableMouse(true)
	f:SetScript("OnEnter", ShowTooltip)
	f:SetScript("OnLeave", HideTooltip)
	return f
end

function creators.input(i)
	local name = "GridOptionsPanelEdit" .. i
	local f = CreateFrame("Frame", nil, content)
	f:SetHeight(44)
	f.label = NewLabel(f)
	f.label:SetPoint("TOPLEFT", 4, 0)
	f.edit = CreateFrame("EditBox", name, f, "InputBoxTemplate")
	f.edit:SetAutoFocus(false)
	f.edit:SetHeight(20)
	f.edit:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -16)
	f.edit:SetPoint("RIGHT", f, "RIGHT", -4, 0)
	f.edit:SetScript("OnEnterPressed", function(self)
		local o = f.opt
		if o then
			local text = self:GetText()
			if text ~= "" or o.get then
				Call(f.handler, o.set, o.passValue, text)
			end
			QueueRefresh()
		end
		self:ClearFocus()
	end)
	f.edit:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
		QueueRefresh()
	end)
	f.edit:SetScript("OnEnter", function() ShowTooltip(f) end)
	f.edit:SetScript("OnLeave", HideTooltip)
	return f
end

local function OpenColorPicker(swatch)
	local o, handler = swatch.opt, swatch.handler
	local r, g, b, a = Call(handler, o.get, o.passValue)
	r, g, b, a = r or 1, g or 1, b or 1, a or 1
	local function apply()
		local nr, ng, nb = ColorPickerFrame:GetColorRGB()
		local na = o.hasAlpha and (1 - OpacitySliderFrame:GetValue()) or nil
		Call(handler, o.set, o.passValue, nr, ng, nb, na)
		swatch.color:SetVertexColor(nr, ng, nb, na or 1)
	end
	ColorPickerFrame.func = apply
	ColorPickerFrame.opacityFunc = apply
	ColorPickerFrame.hasOpacity = o.hasAlpha and true or false
	ColorPickerFrame.opacity = 1 - a
	ColorPickerFrame.previousValues = { r, g, b, a }
	ColorPickerFrame.cancelFunc = function(prev)
		Call(handler, o.set, o.passValue, prev[1], prev[2], prev[3], o.hasAlpha and prev[4] or nil)
		QueueRefresh()
	end
	ColorPickerFrame:SetColorRGB(r, g, b)
	ColorPickerFrame:SetFrameStrata("FULLSCREEN_DIALOG") -- above the Settings window
	ShowUIPanel(ColorPickerFrame)
end

function creators.color(i)
	local f = CreateFrame("Button", nil, content)
	f:SetHeight(26)
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetWidth(18)
	f.bg:SetHeight(18)
	f.bg:SetPoint("LEFT", 4, 0)
	f.bg:SetTexture(1, 1, 1, 1)
	f.color = f:CreateTexture(nil, "ARTWORK")
	f.color:SetWidth(16)
	f.color:SetHeight(16)
	f.color:SetPoint("CENTER", f.bg, "CENTER")
	f.color:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
	f.label = NewLabel(f, "GameFontHighlight")
	f.label:SetPoint("LEFT", f.bg, "RIGHT", 8, 0)
	f.label:SetPoint("RIGHT", f, "RIGHT", 0, 0)
	f:SetScript("OnEnter", ShowTooltip)
	f:SetScript("OnLeave", HideTooltip)
	f:SetScript("OnClick", function(self)
		if self.opt then OpenColorPicker(self) end
	end)
	return f
end

StaticPopupDialogs["GRID_OPTIONS_PANEL_CONFIRM"] = {
	text = "%s",
	button1 = YES,
	button2 = NO,
	OnAccept = function(self, data) if data then data() end end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 1,
}

function creators.execute(i)
	local name = "GridOptionsPanelButton" .. i
	local b = CreateFrame("Button", name, content, "UIPanelButtonTemplate")
	b:SetHeight(22)
	b:SetScript("OnEnter", ShowTooltip)
	b:SetScript("OnLeave", HideTooltip)
	b:SetScript("OnClick", function(self)
		local o, handler = self.opt, self.handler
		if not o then return end
		if self.navigate then -- a sub-section button
			selected = self.navigate
			expanded[PathKey(self.parentPath)] = true
			QueueRefresh()
			return
		end
		local function run()
			Call(handler, o.func, o.passValue)
			QueueRefresh()
		end
		local confirm = o.confirm
		if confirm then
			if confirm == true then
				confirm = string.format("%s?", o.desc or OptName(o))
			end
			StaticPopup_Show("GRID_OPTIONS_PANEL_CONFIRM", confirm, nil, run)
		else
			run()
		end
	end)
	return b
end

function creators.tree(i)
	local b = CreateFrame("Button", nil, treeContent)
	b:SetHeight(18)
	b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	b.sel = b:CreateTexture(nil, "BACKGROUND")
	b.sel:SetAllPoints()
	b.sel:SetTexture(1, 0.82, 0, 0.25)
	b.toggle = NewLabel(b, "GameFontHighlightSmall")
	b.toggle:SetWidth(12)
	b.text = NewLabel(b, "GameFontHighlightSmall")
	b.text:SetPoint("RIGHT", b, "RIGHT", -2, 0)
	b:SetScript("OnEnter", ShowTooltip)
	b:SetScript("OnLeave", HideTooltip)
	b:SetScript("OnClick", function(self)
		local key = PathKey(self.path)
		if PathKey(selected) == key then
			if self.hasChildren then expanded[key] = not expanded[key] end
		else
			selected = self.path
			if self.hasChildren then expanded[key] = true end
		end
		Render()
	end)
	return b
end

--}}}
--{{{ tree

local function CopyPath(path, key)
	local p = {}
	for i, k in ipairs(path) do p[i] = k end
	if key then p[#p + 1] = key end
	return p
end

local treeY
local function AddTreeRow(o, handler, path, depth)
	local b = Acquire("tree", creators.tree)
	b.opt, b.path = o, path
	b.hasChildren = HasVisibleGroups(o, handler)
	local key = PathKey(path)
	b:SetPoint("TOPLEFT", treeContent, "TOPLEFT", 0, -treeY)
	b:SetPoint("RIGHT", treeContent, "RIGHT", 0, 0)
	b.toggle:SetPoint("LEFT", b, "LEFT", 4 + depth * 12, 0)
	b.toggle:SetText(b.hasChildren and (expanded[key] and "-" or "+") or "")
	b.text:SetPoint("LEFT", b.toggle, "RIGHT", 2, 0)
	b.text:SetText(depth == 0 and "Grid" or OptName(o))
	local disabled = select(3, Resolve(path))
	b.text:SetTextColor(disabled and 0.5 or 1, disabled and 0.5 or 1, disabled and 0.5 or 1)
	if key == PathKey(selected) then b.sel:Show() else b.sel:Hide() end
	treeY = treeY + 18

	if b.hasChildren and expanded[key] then
		for _, k in ipairs(SortedKeys(o.args)) do
			local child = o.args[k]
			local h = child.handler or handler
			if child.type == "group" and not IsHidden(child, h) then
				AddTreeRow(child, h, CopyPath(path, k), depth + 1)
			end
		end
	end
end

--}}}
--{{{ content

local function Place(w, x, y, width)
	w:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
	if width then w:SetWidth(width) end
end

local function SetEnabled(w, enabled)
	w:SetAlpha(enabled and 1 or 0.5)
	w:EnableMouse(enabled)
end

-- builds one control; returns the frame and the height it needs
local function BuildControl(o, handler, disabled, colWidth)
	local t = o.type
	local name = OptName(o)

	if t == "toggle" then
		local cb = Acquire("toggle", creators.toggle)
		cb.opt, cb.handler = o, handler
		cb.label:SetText(name)
		cb.label:SetWidth(colWidth - 32)
		cb:SetChecked(Call(handler, o.get, o.passValue) and true or false)
		if disabled then cb:Disable() else cb:Enable() end
		cb.label:SetTextColor(disabled and 0.5 or 1, disabled and 0.5 or 1, disabled and 0.5 or 1)
		return cb, 28

	elseif t == "range" then
		local s = Acquire("range", creators.range)
		s.opt, s.handler = o, handler
		local min, max = o.min or 0, o.max or 1
		s:SetMinMaxValues(min, max)
		if max <= min then max = min + 1 end
		s:SetMinMaxValues(min, max)
		local step = o.step or ((max - min) / 100)
		s:SetValueStep(step > 0 and step or 0.01)
		s.label:SetText(name)
		s.low:SetText(FormatRange(o, min))
		s.high:SetText(FormatRange(o, max))
		local v = tonumber(Call(handler, o.get, o.passValue)) or min
		s.current = v
		s:SetValue(v)
		s.value:SetText(FormatRange(o, v))
		SetEnabled(s, not disabled)
		s.width = colWidth - 24
		return s, 56

	elseif t == "text" and type(o.validate) == "table" then
		local f = Acquire("dropdown", creators.dropdown)
		f.opt, f.handler = o, handler
		f.dd.opt, f.dd.handler = o, handler
		f.label:SetText(name)
		UIDropDownMenu_Initialize(f.dd, f.dd.init)
		UIDropDownMenu_SetWidth(f.dd, math.max(120, colWidth - 50))
		local current = o.get and Call(handler, o.get, o.passValue)
		local text = current ~= nil and (o.validate[current] or tostring(current)) or ""
		UIDropDownMenu_SetText(f.dd, type(text) == "string" and text or tostring(text))
		if disabled then f.button:Disable() else f.button:Enable() end
		f:SetAlpha(disabled and 0.5 or 1)
		return f, 52

	elseif t == "text" then
		local f = Acquire("input", creators.input)
		f.opt, f.handler = o, handler
		f.label:SetText(name)
		local current = o.get and Call(handler, o.get, o.passValue)
		f.edit:SetText(current ~= nil and tostring(current) or "")
		f.edit:ClearFocus()
		SetEnabled(f.edit, not disabled)
		f:SetAlpha(disabled and 0.5 or 1)
		return f, 46

	elseif t == "color" then
		local f = Acquire("color", creators.color)
		f.opt, f.handler = o, handler
		f.label:SetText(name)
		local r, g, b, a = Call(handler, o.get, o.passValue)
		f.color:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
		SetEnabled(f, not disabled)
		return f, 28

	elseif t == "execute" then
		local b = Acquire("execute", creators.execute)
		b.opt, b.handler, b.navigate = o, handler, nil
		b:SetText(name)
		b:SetWidth(math.min(colWidth - 8, math.max(120, b:GetTextWidth() + 30)))
		if disabled then b:Disable() else b:Enable() end
		return b, 30
	end
end

local function SectionButton(child, handler, path, key, colWidth)
	local b = Acquire("execute", creators.execute)
	b.opt, b.handler = child, handler
	b.navigate, b.parentPath = CopyPath(path, key), path
	b:SetText(OptName(child) .. " >")
	b:SetWidth(math.min(colWidth - 8, math.max(120, b:GetTextWidth() + 30)))
	b:Enable()
	return b, 30
end

local function RenderContent()
	local o, handler, disabled = Resolve(selected)
	if not o or o.type ~= "group" and o ~= Grid.options then
		selected = {}
		o, handler, disabled = Resolve(selected)
	end

	local width = content:GetWidth()
	local colWidth = math.floor((width - 30) / 2)
	local xs = { 10, 20 + colWidth }
	local y, col, rowHeight = 4, 1, 0

	local function newRow()
		if col ~= 1 then
			y = y + rowHeight + ROW_GAP
			col, rowHeight = 1, 0
		end
	end

	local function add(w, h)
		Place(w, xs[col], y, nil)
		if w.width then w:SetWidth(w.width) w.width = nil end
		if w:GetObjectType() == "Frame" and w.label and not w.edit then
			w:SetWidth(colWidth)
		elseif w.edit then
			w:SetWidth(colWidth)
		elseif w:GetObjectType() == "Button" and w.color then
			w:SetWidth(colWidth)
		end
		rowHeight = math.max(rowHeight, h)
		if col == 1 then
			col = 2
		else
			y = y + rowHeight + ROW_GAP
			col, rowHeight = 1, 0
		end
	end

	-- section title and description
	local head = Acquire("header", creators.header)
	head.text:SetText(#selected == 0 and "Grid" or OptName(o))
	Place(head, 10, y, width - 20)
	y = y + 28
	head.line:Show()

	local sections = {}
	for _, key in ipairs(SortedKeys(o.args or {})) do
		local child = o.args[key]
		local h = child.handler or handler
		if not IsHidden(child, h) then
			local childDisabled = disabled or Check(h, child.disabled, child.passValue)
			if child.type == "group" then
				sections[#sections + 1] = { child = child, handler = h, key = key }
			elseif child.type == "header" then
				newRow()
				local hf = Acquire("header", creators.header)
				hf.text:SetText(OptName(child))
				hf.line:Show()
				Place(hf, 10, y, width - 20)
				y = y + 28
			else
				local w, height = BuildControl(child, h, childDisabled, colWidth)
				if w then add(w, height) end
			end
		end
	end
	newRow()

	if #sections > 0 then
		local hf = Acquire("header", creators.header)
		hf.text:SetText(#selected == 0 and "Sections" or "More settings")
		hf.line:Show()
		Place(hf, 10, y + 4, width - 20)
		y = y + 34
		for _, s in ipairs(sections) do
			local b, height = SectionButton(s.child, s.handler, selected, s.key, colWidth)
			add(b, height)
		end
		newRow()
	end

	content:SetHeight(y + 20)
end

function Render()
	if rendering then return end
	rendering = true
	ReleaseAll()
	treeY = 2
	AddTreeRow(Grid.options, Grid.options.handler or Grid, {}, 0)
	treeContent:SetHeight(treeY + 4)
	RenderContent()
	rendering = false
end

--}}}
--{{{ registration

contentScroll:SetScript("OnSizeChanged", function(self, w)
	if w and w > 0 then
		content:SetWidth(w)
		if panel:IsVisible() then QueueRefresh() end
	end
end)

panel:SetScript("OnShow", function()
	local w = contentScroll:GetWidth()
	if w and w > 0 then content:SetWidth(w) end
	Render()
end)

panel.refresh = function() if panel:IsVisible() then Render() end end
panel.okay = function() end

InterfaceOptions_AddCategory(panel)

function Grid:OpenOptionsPanel()
	-- HoT: the global is wrapped by HoT to open its Settings window at this panel
	_G.InterfaceOptionsFrame_OpenToCategory(panel)
end

-- "/grid config" opens this panel (only when Waterfall isn't there to provide it)
if not Grid.options.args.config then
	Grid.options.args.config = {
		type = "execute",
		name = "Configure",
		desc = "Open Grid's settings panel.",
		guiHidden = true,
		func = function() Grid:OpenOptionsPanel() end,
	}
end

--}}}
