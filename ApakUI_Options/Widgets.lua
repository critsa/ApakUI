--[[ The building blocks of the /apaui window: checkboxes, sliders, menus,
colour pickers, tabs. Native widgets only, no libraries. Every page file uses
these through the addon's shared table (ns).
--]]

local _, ns = ...
local Core = ApakUI

--- The Unit Frames module (nil if it is disabled or failed to load).
function ns.UF()
	return Core.UnitFrames
end
local UF = ns.UF

--- Redraws colours and portraits.
function ns.Refresh()
	if UF() then
		UF().Refresh()
	end
end
local Refresh = ns.Refresh

--- Re-applies sizes and positions (after combat, if in combat).
function ns.Apply()
	if UF() then
		UF().Apply()
	end
end

--- Moves the frames only (X / Y changes): much lighter than Apply, which redoes everything.
function ns.Reposition()
	if UF() then
		if UF().Reposition then
			UF().Reposition()
		else
			UF().Apply()
		end
	end
end

-- Settings that only take effect after /reload: the window counts the ones that differ from what they were and shows a
-- Reload button (Window.lua sets ns.OnReloadCount).
local pending = {} -- control = { what it was before the first change }
function ns.NoteReload(control, before, now)
	local first = pending[control]
	if not first then
		first = { before or false }
		pending[control] = first
	end
	if (now or false) == first[1] then
		pending[control] = nil
	end
	local count = 0
	for _ in pairs(pending) do
		count = count + 1
	end
	if ns.OnReloadCount then
		ns.OnReloadCount(count)
	end
end

--- Something on the page may have appeared or gone: settings that depend on another are greyed or not, and the
-- window measures the page again (for the scrollbar).
function ns.Remeasure()
	ns.UpdateEnabled()
	ns.UpdateOwn()
	if ns.OnRemeasure then
		ns.OnRemeasure()
	end
end

-- Explanations show when the mouse is over a control or its name, not as grey text on the page.
local function ShowTip(self)
	local widget = self.apakTipOwner
	if not (widget and widget.apakTip and GameTooltip) then
		return
	end
	local lines = {} -- (a line made by a function can have nothing to say right now)
	for _, line in ipairs(widget.apakTip) do
		if type(line) == 'function' then
			line = line()
		end
		if line and line ~= '' then
			lines[#lines + 1] = line
		end
	end
	if #lines == 0 then
		return
	end
	GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
	GameTooltip:SetText(widget.apakTitle or '', 1, 0.82, 0, 1, true)
	for _, line in ipairs(lines) do
		GameTooltip:AddLine(line, 1, 1, 1, true)
	end
	GameTooltip:Show()
end
local function HideTip()
	if GameTooltip then
		GameTooltip:Hide()
	end
end

--- Adds a line to the tooltip of a control (`text`: a string, or a function that returns one).
function ns.Tip(widget, text)
	if not widget.apakTip then
		widget.apakTip = {}
		local hover = {}
		for _, frame in ipairs(widget.apakHover or { widget }) do
			hover[#hover + 1] = frame
		end
		if widget.title then -- the name above a slider or a menu is only text: a frame over it takes the mouse
			local over = CreateFrame('Frame', nil, widget.title:GetParent())
			over:SetPoint('TOPLEFT', widget.title, 'TOPLEFT')
			over:SetPoint('BOTTOMRIGHT', widget.title, 'BOTTOMRIGHT')
			over:EnableMouse(true)
			hover[#hover + 1] = over
		end
		for _, frame in ipairs(hover) do
			frame.apakTipOwner = widget
			frame:HookScript('OnEnter', ShowTip)
			frame:HookScript('OnLeave', HideTip)
		end
	end
	widget.apakTip[#widget.apakTip + 1] = text
	return widget
end

-- A small yellow square after the name of a setting: here it has a value of its own. A click gives it up.
local ownMarks = {}
function ns.UpdateOwn()
	for _, mark in ipairs(ownMarks) do
		mark:SetShown(mark.isOwn() and true or false)
	end
end

function ns.OwnMark(widget, isOwn, clear, tip)
	local mark = CreateFrame('Button', nil, widget)
	mark:SetSize(12, 12)
	mark:SetPoint('LEFT', widget.label or widget.title, 'RIGHT', 5, 0)
	local square = mark:CreateTexture(nil, 'ARTWORK')
	square:SetSize(8, 8)
	square:SetPoint('CENTER')
	square:SetColorTexture(1, 0.82, 0, 1)
	local glow = mark:CreateTexture(nil, 'HIGHLIGHT')
	glow:SetAllPoints()
	glow:SetColorTexture(1, 1, 1, 0.35)
	mark.isOwn = isOwn
	mark:SetScript('OnClick', function()
		if GameTooltip then
			GameTooltip:Hide() -- (the square goes away from under the mouse)
		end
		clear()
		ns.Remeasure()
	end)
	mark.apakTitle = "This bar's own value"
	ns.Tip(mark, tip)
	widget:HookScript('OnShow', function()
		mark:SetShown(isOwn() and true or false)
	end)
	mark:SetShown(isOwn() and true or false)
	widget.ownMark = mark
	ownMarks[#ownMarks + 1] = mark
	return widget
end

-- A grey note inside a name, like "(px, 0 = square)": the unit stays in the name, the explanation goes to the tooltip.
local NUDGE = 'Drag and let go: the knob returns to the middle and the move stays. Type a number for an exact value.'
local function SplitLabel(label)
	local head, note, tail = label:match('^(.-)%s*|cff999999(.-)|r(.*)$')
	if not head then
		return label
	end
	note = note:match('^%((.*)%)$') or note
	note = note:gsub(';?%s*needs /reload', ''):gsub(';?%s*drag, it springs back', '')
	if note == '' then
		return head .. tail
	end
	if note == 'px' or note == '%' then
		return label
	end
	local unit = ''
	local rest = note:match('^px[,;]?%s+(.+)$')
	if rest then
		unit, note = ' |cff999999(px)|r', rest
	elseif #note <= 8 then
		return label
	end
	return head .. unit .. tail, note:sub(1, 1):upper() .. note:sub(2)
end

local function Title(widget, label)
	widget.apakTitle = label:gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '')
end

-- The nine points of the screen (or of a frame), in one order everywhere. `default`: the one to mark as such.
local POINT_NAMES = {
	{ 'TOPLEFT', 'Top left' }, { 'TOP', 'Top centre' }, { 'TOPRIGHT', 'Top right' },
	{ 'LEFT', 'Left' }, { 'CENTER', 'Centre' }, { 'RIGHT', 'Right' },
	{ 'BOTTOMLEFT', 'Bottom left' }, { 'BOTTOM', 'Bottom centre' }, { 'BOTTOMRIGHT', 'Bottom right' },
}
function ns.Points(default)
	local list = {}
	for index, point in ipairs(POINT_NAMES) do
		list[index] = { point[1], point[1] == default and (point[2] .. ' (default)') or point[2] }
	end
	return list
end

-- A line of red text on the page, where something could not be done; it goes away by itself.
function ns.Notice(parent, x, y, width)
	local text = parent:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
	text:SetPoint('TOPLEFT', x, y)
	if width then
		text:SetWidth(width)
		text:SetJustifyH('LEFT')
		text:SetWordWrap(true)
	end
	local last = 0
	return function(message)
		last = last + 1
		local mine = last
		text:SetText(message and ('|cffff6060' .. message .. '|r') or '')
		C_Timer.After(6, function()
			if mine == last then
				text:SetText('')
			end
		end)
	end, text
end

--- Greys a control out (or back), whatever its kind.
function ns.SetEnabled(widget, enabled)
	local alpha = enabled and 1 or 0.35
	if widget.apakKind == 'check' then
		ns.SetCheckEnabled(widget, enabled)
	elseif widget.apakKind == 'slider' then
		widget:EnableMouse(enabled)
		widget:SetAlpha(alpha)
		widget.box:EnableMouse(enabled)
		widget.box:SetAlpha(alpha)
		widget.title:SetAlpha(alpha)
	elseif widget.apakKind == 'dropdown' then
		if enabled then
			UIDropDownMenu_EnableDropDown(widget)
		else
			UIDropDownMenu_DisableDropDown(widget)
		end
		widget.title:SetAlpha(alpha)
	else
		widget:SetEnabled(enabled)
	end
end

-- Controls that only count while something else is on.
local watchers = {}
function ns.UpdateEnabled()
	for _, watch in ipairs(watchers) do
		local enabled = watch.test() and true or false
		if watch.enabled ~= enabled then
			watch.enabled = enabled
			for _, widget in ipairs(watch.widgets) do
				ns.SetEnabled(widget, enabled)
			end
		end
	end
end

--- The controls given are greyed out while `test()` is not true.
function ns.EnableWhen(test, ...)
	watchers[#watchers + 1] = { test = test, widgets = { ... } }
	ns.UpdateEnabled()
end

-- Where the widgets of a page / tab were put (by their x, y), so AutoRule can see whether it is laid out in two columns.
local function Track(parent, x, y)
	local list = parent.apakItems
	if not list then
		list = {}
		parent.apakItems = list
	end
	list[#list + 1] = { x, y }
end

-- The right column of a page starts at x = 300, written that way in every page; its controls are drawn RIGHT_GAP px further right,
-- so the text on the right of the column divider (x = 297) is not touching it. (Every control goes through here once.)
local RIGHT_GAP = 14
local function RightX(x)
	if x >= 296 and x <= 330 then
		return x + RIGHT_GAP
	end
	return x
end

--- A thin horizontal line (a divider between groups of settings).
function ns.Rule(parent, x, y, width)
	x = RightX(x)
	local line = parent:CreateTexture(nil, 'ARTWORK')
	line:SetColorTexture(0.35, 0.35, 0.4, 0.8)
	line:SetPoint('TOPLEFT', x, y)
	line:SetSize(width, 1)
	return line
end

-- The widgets of a frame and of the frames inside it that hang from its top left corner (a group of controls, the panel on the
-- right of a tab, the tabs inside it), with their place counted from the first frame's corner.
local function Collect(frame, dx, dy, out, skipTabs)
	for _, item in ipairs(frame.apakItems or {}) do
		out[#out + 1] = { item[1] + dx, item[2] + dy }
	end
	if frame.GetChildren then
		for _, child in ipairs({ frame:GetChildren() }) do
			-- (a page does not draw a line for what is inside its tabs: each tab has its own)
			if child.GetPoint and not (skipTabs and child.apakTab) then
				local point, relative, relPoint, x, y = child:GetPoint(1)
				if point == 'TOPLEFT' and relPoint == 'TOPLEFT' and (relative == frame or relative == nil) then
					Collect(child, dx + (x or 0), dy + (y or 0), out, skipTabs)
				end
			end
		end
	end
end

--- The vertical divider between the two columns of a page / tab, drawn when its widgets (and the ones in the panels inside it)
-- stand in exactly two columns (x = 16 and x = 300: anything else, like three columns of checkboxes, is left alone).
-- It runs along the right column.
function ns.AutoRule(frame)
	if frame.apakColumnRule then
		return
	end
	local items = {}
	Collect(frame, 0, 0, items, not frame.apakTab)
	local left, right, top, bottom = 0, 0, nil, nil
	for _, item in ipairs(items) do
		local x, y = item[1], item[2]
		if x <= 40 then
			left = left + 1
		elseif x >= 280 and x <= 345 then
			right = right + 1
			top = math.max(top or -9999, y)
			bottom = math.min(bottom or 9999, y)
		else
			return
		end
	end
	if left < 2 or right < 2 then
		return
	end
	local line = frame:CreateTexture(nil, 'ARTWORK')
	line:SetColorTexture(0.35, 0.35, 0.4, 0.8)
	line:SetPoint('TOPLEFT', 297, top + 4)
	line:SetSize(1, top - bottom + 44)
	frame.apakColumnRule = line
end

--- A column divider placed by hand, for the part of a page that really has two columns.
function ns.Divider(frame, top, bottom)
	local line = frame:CreateTexture(nil, 'ARTWORK')
	line:SetColorTexture(0.35, 0.35, 0.4, 0.8)
	line:SetPoint('TOPLEFT', 297, top)
	line:SetSize(1, top - bottom)
	return line
end

-- Unit Frames page, several frames ticked: a name says when they do not agree (the value shown is the first one's).
-- The stand-in of Global.lua raises ns.differs while a value is read.
local function Mark(text, label, get)
	ns.differs = false
	get()
	if ns.differs ~= (text.apakDiffers or false) then
		text.apakDiffers = ns.differs
		text:SetText(ns.differs and (label .. ' |cffff9933(differs)|r') or label)
	end
end

-- `width`: a note that wraps inside a column (left aligned) instead of running across the page, over a divider.
local function MakeLabel(parent, text, x, y, font, width)
	Track(parent, x, y)
	local label = parent:CreateFontString(nil, 'ARTWORK', font or 'GameFontNormal')
	label:SetPoint('TOPLEFT', x, y)
	if width then
		label:SetWidth(width)
		label:SetJustifyH('LEFT')
		label:SetWordWrap(true)
	end
	label:SetText(text)
	return label
end
function ns.Label(parent, text, x, y, font, width)
	return MakeLabel(parent, text, RightX(x), y, font, width)
end
local Label = MakeLabel -- (for the controls below, which have shifted their x already)

function ns.Check(parent, label, x, y, get, set, needsReload)
	local note
	label, note = SplitLabel(label)
	x = RightX(x)
	Track(parent, x, y)
	local button = CreateFrame('CheckButton', nil, parent, 'UICheckButtonTemplate')
	button:SetPoint('TOPLEFT', x, y)
	button:SetSize(26, 26)
	local text = button:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
	text:SetPoint('LEFT', button, 'RIGHT', 4, 0)
	local shown = needsReload and (label .. ' |cffffd200(needs /reload)|r') or label
	text:SetText(shown)
	button.label = text
	button.apakKind = 'check'
	Title(button, label)
	button:SetHitRectInsets(0, -((text:GetStringWidth() or 0) + 4), 0, 0)
	if note then
		ns.Tip(button, note)
	end
	button:SetScript('OnShow', function(self)
		self:SetChecked(get())
		Mark(text, shown, get)
	end)
	button:SetScript('OnClick', function(self)
		local before
		if needsReload then
			before = get()
		end
		if set(self:GetChecked() and true or false) == false then
			self:SetChecked(get())
		end
		if needsReload then
			ns.NoteReload(self, before, get())
		end
		Mark(text, shown, get)
		ns.Remeasure()
	end)
	return button
end

--- Greys a checkbox out (can't be clicked) or back.
function ns.SetCheckEnabled(button, enabled)
	button:SetEnabled(enabled)
	button.label:SetFontObject(enabled and 'GameFontHighlight' or 'GameFontDisable')
end

-- `choices` is a list of { value, label } or a function returning one (so lists
-- that grow, like SharedMedia fonts, are read fresh each time the menu opens).
-- Long lists are split into alphabetical sub-menus of 20, because menus in this
-- client can't scroll.
local PER_MENU = 20
local dropdownCount = 0

-- A choice can have a third value, the file of a bar texture: its row of the menu then shows the texture, like Details.
-- The game reuses the rows of its menus, so every new row hides the picture first (it is shown again for the rows that have one).
local function LastButton(level)
	local list = _G['DropDownList' .. (level or 1)]
	return list and _G['DropDownList' .. (level or 1) .. 'Button' .. (list.numButtons or 0)]
end
hooksecurefunc('UIDropDownMenu_AddButton', function(_, level)
	local button = LastButton(level)
	if button and button.apakPreview then
		button.apakPreview:Hide()
	end
end)
local function ShowPreview(level, file)
	local button = LastButton(level)
	if not button then
		return
	end
	local preview = button.apakPreview
	if not preview then
		preview = button:CreateTexture(nil, 'BACKGROUND')
		preview:SetPoint('TOPLEFT', 0, 0)
		preview:SetPoint('BOTTOMRIGHT', 0, 0)
		preview:SetVertexColor(0.22, 0.42, 0.72, 0.95)
		button.apakPreview = preview
	end
	preview:SetTexture(file)
	preview:Show()
end
-- The choice lists whose menu stays open when a choice is clicked (fonts and textures: to compare them); it closes with a click
-- anywhere outside of it.
local KEEP_OPEN = setmetatable({}, { __mode = 'k' })
function ns.KeepOpen(choices)
	KEEP_OPEN[choices] = true
	return choices
end

--- The check marks of the open menu lists show `value` (a menu that stays open does not redraw them by itself).
local function MarkChosen(value)
	for level = 1, 3 do
		for i = 1, UIDROPDOWNMENU_MAXBUTTONS or 32 do
			local button = _G['DropDownList' .. level .. 'Button' .. i]
			if button and button:IsShown() and button.arg1 ~= nil then
				local check, uncheck = _G[button:GetName() .. 'Check'], _G[button:GetName() .. 'UnCheck']
				if check then
					check:SetShown(button.arg1 == value)
				end
				if uncheck then
					uncheck:SetShown(button.arg1 ~= value)
				end
			end
		end
	end
end

function ns.Dropdown(parent, label, x, y, choices, get, set, needsReload)
	local note
	label, note = SplitLabel(label)
	x = RightX(x)
	local keepOpen = KEEP_OPEN[choices]
	dropdownCount = dropdownCount + 1
	local title = Label(parent, label, x + 4, y)

	local menu = CreateFrame('Frame', 'ApakUI_OptionsDropdown' .. dropdownCount, parent, 'UIDropDownMenuTemplate')
	menu.title = title
	menu:SetPoint('TOPLEFT', x - 14, y - 14)
	UIDropDownMenu_SetWidth(menu, 220)
	menu.apakKind = 'dropdown'
	Title(menu, label)
	menu.apakHover = { _G['ApakUI_OptionsDropdown' .. dropdownCount .. 'Button'] }
	if note then
		ns.Tip(menu, note)
	end

	local function List()
		return type(choices) == 'function' and choices() or choices
	end

	local function Show()
		Mark(title, label, get)
		local current = get()
		UIDropDownMenu_SetText(menu, tostring(current))
		for _, choice in ipairs(List()) do
			if choice[1] == current then
				UIDropDownMenu_SetText(menu, choice[2])
			end
		end
	end

	UIDropDownMenu_Initialize(menu, function(_, level, first)
		level = level or 1
		local list = List()
		if level == 1 and #list > PER_MENU then
			for start = 1, #list, PER_MENU do
				local last = math.min(start + PER_MENU - 1, #list)
				local info = UIDropDownMenu_CreateInfo()
				info.text = list[start][2] .. '  ...  ' .. list[last][2]
				info.hasArrow, info.notCheckable, info.menuList = true, true, start
				UIDropDownMenu_AddButton(info, level)
			end
			return
		end
		local from = first or 1
		local to = first and math.min(first + PER_MENU - 1, #list) or #list
		for index = from, to do
			local choice = list[index]
			local info = UIDropDownMenu_CreateInfo()
			info.text = choice[2]
			info.checked = choice[1] == get()
			info.arg1 = choice[1]
			info.keepShownOnClick = keepOpen
			info.func = function()
				local before
				if needsReload then
					before = get()
				end
				set(choice[1])
				if needsReload then
					ns.NoteReload(menu, before, get())
				end
				ns.Remeasure()
				Show()
				if keepOpen then
					MarkChosen(choice[1])
				else
					CloseDropDownMenus()
				end
			end
			UIDropDownMenu_AddButton(info, level)
			if choice[3] then
				ShowPreview(level, choice[3])
			end
		end
	end)
	menu:HookScript('OnShow', Show)
	return menu
end

--- Choices for a font ('font') or bar texture ('statusbar') menu.
function ns.MediaChoices(kind)
	return ns.KeepOpen(function()
		local list = {}
		for _, name in ipairs(UF().MediaList(kind)) do
			list[#list + 1] = { name, name, kind == 'statusbar' and UF().MediaPath(kind, name) or nil }
		end
		return list
	end)
end

-- Opens the game's colour picker. `onChange(r, g, b)` runs while picking, and
-- with the starting colour again if the picker is cancelled.
-- The game's picker (7.3.5) has only the wheel and a brightness bar. A strip under it adds
-- R, G, B (0-255) and Hex boxes: they follow the wheel, and typing in one moves it.
local colorInputs
local function ColorInputs()
	if colorInputs or not (ColorPickerFrame.HookScript and ColorPickerFrame.GetColorRGB) then
		return
	end
	local strip = CreateFrame('Frame', nil, ColorPickerFrame)
	-- A panel to the right of the picker, one box per row. (The game's window cannot be
	-- widened: its border is made of fixed-size pieces.)
	strip:SetPoint('TOPLEFT', ColorPickerFrame, 'TOPRIGHT', -2, -12)
	strip:SetSize(150, 150)
	local back = strip:CreateTexture(nil, 'BACKGROUND')
	back:SetAllPoints()
	back:SetColorTexture(0, 0, 0, 0.85)

	local boxes = {}
	local function Refresh()
		local r, g, b = ColorPickerFrame:GetColorRGB()
		local values = { math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5) }
		for index = 1, 3 do
			if not boxes[index]:HasFocus() then
				boxes[index]:SetText(values[index])
			end
		end
		if not boxes.hex:HasFocus() then
			boxes.hex:SetText(string.format('%02x%02x%02x', values[1], values[2], values[3]))
		end
	end
	local function Set(r, g, b)
		ColorPickerFrame:SetColorRGB(r / 255, g / 255, b / 255)
		if ColorPickerFrame.func then
			ColorPickerFrame.func() -- (the wheel normally does this itself; twice is harmless)
		end
	end
	local function Box(label, y, width, letters)
		local text = strip:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
		text:SetPoint('TOPLEFT', strip, 'TOPLEFT', 16, -y - 4)
		text:SetText(label)
		local box = CreateFrame('EditBox', nil, strip, 'InputBoxTemplate')
		box:SetSize(width, 20)
		box:SetPoint('LEFT', strip, 'TOPLEFT', 44, -y - 10)
		box:SetAutoFocus(false)
		box:SetMaxLetters(letters)
		box:SetScript('OnEscapePressed', function(self)
			self:ClearFocus()
			Refresh()
		end)
		return box
	end
	for index, label in ipairs({ 'R', 'G', 'B' }) do
		local box = Box(label, 8 + (index - 1) * 32, 52, 3)
		box:SetNumeric(true)
		local function Commit()
			local r, g, b = ColorPickerFrame:GetColorRGB()
			local v = { math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5) }
			v[index] = math.max(0, math.min(255, tonumber(box:GetText()) or v[index]))
			Set(v[1], v[2], v[3])
			Refresh()
		end
		box:SetScript('OnEnterPressed', function(self)
			Commit()
			self:ClearFocus()
		end)
		box:SetScript('OnEditFocusLost', Commit)
		boxes[index] = box
	end
	local hex = Box('#', 8 + 3 * 32, 84, 6)
	local function CommitHex()
		local text = (hex:GetText() or ''):gsub('#', '')
		if #text == 6 and text:match('^%x+$') then
			Set(tonumber(text:sub(1, 2), 16), tonumber(text:sub(3, 4), 16), tonumber(text:sub(5, 6), 16))
		end
		Refresh()
	end
	hex:SetScript('OnEnterPressed', function(self)
		CommitHex()
		self:ClearFocus()
	end)
	hex:SetScript('OnEditFocusLost', CommitHex)
	boxes.hex = hex

	-- Drag the picker by its title (the game's own one is fixed in place).
	ColorPickerFrame:SetMovable(true)
	ColorPickerFrame:SetClampedToScreen(true)
	local handle = CreateFrame('Frame', nil, ColorPickerFrame)
	handle:SetPoint('CENTER', ColorPickerFrame, 'TOP', 0, 0)
	handle:SetSize(190, 32)
	handle:EnableMouse(true)
	handle:RegisterForDrag('LeftButton')
	handle:SetScript('OnDragStart', function()
		ColorPickerFrame:StartMoving()
	end)
	handle:SetScript('OnDragStop', function()
		ColorPickerFrame:StopMovingOrSizing()
	end)

	ColorPickerFrame:HookScript('OnShow', Refresh)
	if ColorPickerWheel and ColorPickerWheel.HookScript then
		ColorPickerWheel:HookScript('OnColorSelect', Refresh)
	end
	colorInputs = boxes
	return boxes
end

local function PickColor(r, g, b, onChange)
	ColorInputs()
	ColorPickerFrame.hasOpacity = false
	ColorPickerFrame.opacityFunc = nil
	ColorPickerFrame.func = function()
		onChange(ColorPickerFrame:GetColorRGB())
	end
	ColorPickerFrame.cancelFunc = function()
		onChange(r, g, b)
	end
	ColorPickerFrame:SetColorRGB(r, g, b)
	ColorPickerFrame:Hide()
	ColorPickerFrame:Show()
end
ns.PickColor = PickColor

function ns.ColorSwatch(parent, label, x, y, color)
	x = RightX(x)
	Track(parent, x, y)
	local button = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
	button:SetPoint('TOPLEFT', x, y)
	button:SetSize(170, 24)
	button:SetText(label)

	local swatch = parent:CreateTexture(nil, 'ARTWORK')
	swatch:SetPoint('LEFT', button, 'RIGHT', 8, 0)
	swatch:SetSize(24, 24)

	local function Apply()
		swatch:SetColorTexture(color.r, color.g, color.b)
		Refresh()
	end
	button:SetScript('OnShow', Apply)
	button:SetScript('OnClick', function()
		PickColor(color.r, color.g, color.b, function(r, g, b)
			color.r, color.g, color.b = r, g, b
			Apply()
		end)
	end)
	return button, swatch
end

--- A colour setting: a button with the colour beside it. Click picks one; right-click puts the default back.
-- `get()` gives r, g, b; `set(r, g, b)` saves; `reset()` goes back to the default.
function ns.ColorButton(parent, label, x, y, get, set, reset)
	local button = ns.Button(parent, label, x, y, function() end)
	button:SetWidth(170)
	button:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	local swatch = parent:CreateTexture(nil, 'ARTWORK')
	swatch:SetPoint('LEFT', button, 'RIGHT', 8, 0)
	swatch:SetSize(24, 24)
	local function Paint()
		swatch:SetColorTexture(get())
	end
	button:SetScript('OnShow', Paint)
	button:SetScript('OnClick', function(_, mouse)
		if mouse == 'RightButton' then
			reset()
			Paint()
			return
		end
		local r, g, b = get()
		PickColor(r, g, b, function(nr, ng, nb)
			set(nr, ng, nb)
			Paint()
		end)
	end)
	Title(button, label)
	ns.Tip(button, 'Click: pick a colour. Right-click: back to the default.')
	button.Paint = Paint
	Paint()
	return button
end

--- The heading of a group of settings: its name with a thin line under it.
function ns.Section(parent, text, x, y, width)
	local label = ns.Label(parent, text, x, y, 'GameFontNormal')
	ns.Rule(parent, x, y - 15, width or 262)
	return label
end

-- One colour of General > Colours: a swatch and its name.
-- Left-click picks a colour, right-click puts the default back.
function ns.ColorEntry(parent, entry, x, y)
	x = RightX(x)
	Track(parent, x, y)
	local button = CreateFrame('Button', nil, parent)
	button:SetPoint('TOPLEFT', x, y)
	button:SetSize(180, 22)
	button:RegisterForClicks('LeftButtonUp', 'RightButtonUp')

	local edge = button:CreateTexture(nil, 'BORDER')
	edge:SetPoint('LEFT')
	edge:SetSize(20, 20)
	edge:SetColorTexture(0.6, 0.6, 0.6)
	local swatch = button:CreateTexture(nil, 'ARTWORK')
	swatch:SetPoint('TOPLEFT', edge, 'TOPLEFT', 1, -1)
	swatch:SetPoint('BOTTOMRIGHT', edge, 'BOTTOMRIGHT', -1, 1)
	local text = button:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
	text:SetPoint('LEFT', edge, 'RIGHT', 6, 0)
	text:SetText(entry.label)
	local highlight = button:CreateTexture(nil, 'HIGHLIGHT')
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 1, 1, 0.08)

	local function ShowColor()
		local c = entry.color
		swatch:SetColorTexture(c[1], c[2], c[3])
	end
	button:SetScript('OnShow', ShowColor)
	button:SetScript('OnClick', function(_, mouse)
		if mouse == 'RightButton' then
			UF().ResetColor(entry)
			ShowColor()
			return
		end
		local c = entry.color
		PickColor(c[1], c[2], c[3], function(r, g, b)
			UF().SetColor(entry, r, g, b)
			ShowColor()
		end)
	end)
	return button
end

-- A slider built from the game's own slider art (no template needed).
-- `percent` shows the value as a percentage (for scale).
-- `nudge` (px): a slider for places (X, Y) that would be too touchy with the whole range on one bar. The knob
-- stays in the middle; dragging it moves the value by up to `nudge` (all the way to a side = that much),
-- and when the mouse is released the knob springs back to the middle and the move stays. Drag again for more.
-- The number box shows the real value, and typing a number sets it exactly (within `limits`).
function ns.Slider(parent, label, x, y, limits, step, get, set, percent, nudge)
	local note
	label, note = SplitLabel(label)
	if percent and not label:find('%', 1, true) then
		label = label .. ' |cff999999(%)|r' -- (not a sign right of the number box: it touched the column divider)
	end
	x = RightX(x)
	local title = Label(parent, label, x, y)
	local slider = CreateFrame('Slider', nil, parent)
	slider:SetPoint('TOPLEFT', x, y - 18)
	slider:SetSize(200, 17) -- 200 + number box fits two columns in the 590 px page
	slider:SetOrientation('HORIZONTAL')
	slider:SetHitRectInsets(0, 0, -6, -6)
	slider:SetBackdrop({
		bgFile = [[Interface\Buttons\UI-SliderBar-Background]],
		edgeFile = [[Interface\Buttons\UI-SliderBar-Border]],
		tile = true, tileSize = 8, edgeSize = 8,
		insets = { left = 3, right = 3, top = 6, bottom = 6 },
	})
	slider:SetThumbTexture([[Interface\Buttons\UI-SliderBar-Button-Horizontal]])
	slider:SetMinMaxValues(nudge and -nudge or limits[1], nudge and nudge or limits[2])
	slider:SetValueStep(step)

	-- Exact value: type a number and press Enter (scale is typed in %).
	local box = CreateFrame('EditBox', nil, parent, 'InputBoxTemplate')
	box:SetPoint('LEFT', slider, 'RIGHT', 16, 0)
	box:SetSize(54, 20)
	box:SetAutoFocus(false)
	box:SetJustifyH('CENTER')
	slider.apakKind, slider.title, slider.box = 'slider', title, box
	slider.apakHover = { slider, box }
	Title(slider, label)
	if note then
		ns.Tip(slider, note)
	end
	if nudge then
		ns.Tip(slider, NUDGE)
	end

	local function ShowValue(v)
		if percent then
			box:SetText(tostring(math.floor(v * 100 + 0.5)))
		else
			box:SetText(v % 1 == 0 and tostring(math.floor(v)) or string.format('%.1f', v))
		end
	end

	box:SetScript('OnEnterPressed', function(self)
		local v = tonumber(self:GetText())
		if v then
			if percent then
				v = v / 100
			end
			v = math.floor(v / step + 0.5) * step
			v = math.max(limits[1], math.min(limits[2], v))
			if nudge then
				set(v)
			else
				slider:SetValue(v) -- the slider saves it, exactly as if dragged
			end
		end
		self:ClearFocus()
		ShowValue(get())
	end)
	box:SetScript('OnEscapePressed', function(self)
		self:ClearFocus()
		ShowValue(get())
	end)

	slider:SetScript('OnShow', function(self)
		self.loading = true
		self:SetValue(nudge and 0 or get())
		self.loading = false
		ShowValue(get())
		Mark(title, label, get)
	end)
	slider:SetScript('OnValueChanged', function(self, v)
		v = math.floor(v / step + 0.5) * step
		if nudge then
			if not self.loading and self.base then
				local target = math.max(limits[1], math.min(limits[2], self.base + v))
				ShowValue(target)
				if target ~= get() then
					set(target)
					Mark(title, label, get)
				end
			end
			return
		end
		ShowValue(v)
		if not self.loading and v ~= get() then
			set(v)
			Mark(title, label, get)
		end
	end)
	if nudge then
		slider:SetScript('OnMouseDown', function(self)
			self.base = get() -- what the drag adds to
		end)
		slider:SetScript('OnMouseUp', function(self)
			self.base = nil
			self.loading = true
			self:SetValue(0) -- the knob springs back; the move stays
			self.loading = false
			ShowValue(get())
		end)
	end
	return slider
end

-- A number field: type a value and press Enter.
function ns.NumberBox(parent, label, x, y, get, set)
	x = RightX(x)
	Label(parent, label, x, y)
	local box = CreateFrame('EditBox', nil, parent, 'InputBoxTemplate')
	box:SetPoint('TOPLEFT', x + 6, y - 16)
	box:SetSize(90, 20)
	box:SetAutoFocus(false)
	local function ShowValue()
		box:SetText(string.format('%.1f', get()))
	end
	box:SetScript('OnShow', ShowValue)
	box:SetScript('OnEnterPressed', function(self)
		local v = tonumber(self:GetText())
		if v then
			set(v)
		end
		self:ClearFocus()
		ShowValue()
	end)
	box:SetScript('OnEscapePressed', function(self)
		self:ClearFocus()
		ShowValue()
	end)
	return box
end

function ns.Button(parent, label, x, y, onClick)
	x = RightX(x)
	Track(parent, x, y)
	local button = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
	button:SetPoint('TOPLEFT', x, y)
	button:SetSize(190, 24)
	button:SetText(label)
	button:SetScript('OnClick', function(...)
		onClick(...)
		ns.Remeasure()
	end)
	return button
end

-- A button for things that can't be undone: the first click asks ("Click again
-- to confirm"), a second click within 4 seconds does it.
function ns.ConfirmButton(parent, label, x, y, onConfirm)
	x = RightX(x)
	Track(parent, x, y)
	local button, armed = nil, 0 -- armed: number of the current request, 0 = none
	local function Disarm()
		armed = 0
		button:SetText(label)
	end
	button = ns.Button(parent, label, x, y, function()
		if armed > 0 then
			Disarm()
			onConfirm()
			return
		end
		local request = math.random(1000000)
		armed = request
		button:SetText('|cffff6060Click again to confirm|r')
		C_Timer.After(4, function()
			if armed == request then
				Disarm()
			end
		end)
	end)
	button:HookScript('OnHide', Disarm)
	return button
end

function ns.Heading(parent, text)
	local title = parent:CreateFontString(nil, 'ARTWORK', 'GameFontNormalLarge')
	title:SetPoint('TOPLEFT', 16, -14)
	title:SetText(text)
	return title
end

-- Re-reads every control on a page (after a reset).
function ns.Reload(page)
	page:Hide()
	page:Show()
end

-- A row of tab buttons under the page heading; each tab is built once.
-- `tabs` is a list of { title, build(frame, ...), width (optional) }; extra
-- arguments go to build.
function ns.Tabs(parent, tabs, ...)
	local frames, buttons = {}, {}
	local x = 16
	local function SelectTab(index)
		for i, frame in ipairs(frames) do
			frame:SetShown(i == index)
			buttons[i].highlight:SetShown(i == index)
		end
		ns.Remeasure()
	end
	for index, tab in ipairs(tabs) do
		local button = CreateFrame('Button', nil, parent)
		local width = tab[3] or (#tabs > 7 and 66 or (#tabs > 6 and 74 or 88)) -- six tabs of 88 fit in the page, seven of 74, eight of 66
		button:SetSize(width, 22)
		button:SetPoint('TOPLEFT', x, -40)
		x = x + width + 4
		button:SetNormalFontObject('GameFontNormal')
		button:SetHighlightFontObject('GameFontHighlight')
		button:SetText(tab[1])
		button.highlight = button:CreateTexture(nil, 'BACKGROUND')
		button.highlight:SetAllPoints()
		button.highlight:SetColorTexture(0.2, 0.35, 0.6, 0.6)
		local edge = button:CreateTexture(nil, 'BACKGROUND', nil, -1)
		edge:SetAllPoints()
		edge:SetColorTexture(1, 1, 1, 0.06)
		button:SetScript('OnClick', function()
			SelectTab(index)
		end)
		buttons[index] = button

		local frame = CreateFrame('Frame', nil, parent)
		frame.apakTab = true
		frame:SetPoint('TOPLEFT', 0, -70)
		frame:SetPoint('BOTTOMRIGHT')
		frame:Hide()
		tab[2](frame, ...)
		ns.AutoRule(frame)
		frames[index] = frame
	end
	SelectTab(1)
end
