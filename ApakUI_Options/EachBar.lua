--[[ Action Bars, bar by bar (module ApakUI_Actionbars). One page for each bar, listed under the
Action Bars page. A bar only keeps what is changed on its page; everything else follows the Action Bars
page. Looks change at once; sizes, gaps, places and directions of the bars wait for the end of combat
(the bars are protected). --]]

local _, ns = ...
local Core = ApakUI
local Label, Check, Dropdown, Slider, Heading = ns.Label, ns.Check, ns.Dropdown, ns.Slider, ns.Heading

local BARS = {
	{ 'main', 'Main bar' }, { 'bl', 'Bottom left bar' }, { 'br', 'Bottom right bar' },
	{ 'right', 'Right bar' }, { 'left', 'Right bar 2' }, { 'stance', 'Stance bar' }, { 'pet', 'Pet bar' },
}
local DEFAULT_VERTICAL = { right = true, left = true }
local STYLES = { { 'radius', 'Radius (rounded corners)' }, { 'bevel', 'Bevel (cut corners)' } }
local EMPTY = { { 'wings', 'Wings' }, { 'alliance', 'Alliance' }, { 'horde', 'Horde' }, { 'none', 'Transparent' } }
local OUTLINES = { { 'outline', 'Outline' }, { 'thick', 'Thick' }, { 'none', 'None' } }
local ORIENTATIONS = { { 'h', 'Horizontal' }, { 'v', 'Vertical' } }
local POINTS = ns.Points()

local POSITION = { anchor = true, relative = true, posX = true, posY = true, orientation = true }

-- What the bar shows with nothing of its own: its default place, else the value of the Action Bars page.
local function Inherited(AB, key, field)
	local default = AB.BarDefaults[key]
	if default and default[field] ~= nil then
		return default[field]
	end
	return AB.db[field]
end

local function IsOwn(AB, key, field)
	local own = AB.db.bars and AB.db.bars[key]
	if not own or own[field] == nil then
		return false
	end
	return not (field == 'anchor' and own[field] == 'auto')
end

--- The line of a tooltip on the Action Bars page: the bars that do not follow this setting.
function ns.NotUsedBy(AB, field)
	local names = {}
	for _, bar in ipairs(BARS) do
		if IsOwn(AB, bar[1], field) then
			names[#names + 1] = bar[2]
		end
	end
	if #names > 0 then
		return 'Not used by: ' .. table.concat(names, ', ') .. ' (own value, see its page).'
	end
end

-- The getter and setter of a setting of this bar (default: what a bar that has not set it shows). Choosing the value
-- the bar would have anyway leaves nothing of its own, so it goes on following the Action Bars page.
local function Binder(AB, key, Changed)
	return function(field, default)
		return function()
			local value = AB.Get(key, field)
			if value == nil then
				if type(default) == 'function' then
					return default()
				end
				return default
			end
			return value
		end, function(value)
			local shared = Inherited(AB, key, field)
			local same = value == shared
			if field == 'buttonSize' and shared then -- (kept as a %, chosen in px)
				same = math.abs(value - shared) * AB.BaseSize(key) / 100 < 0.5
			end
			if same then
				AB.Set(key, field, nil)
			else
				AB.Set(key, field, value)
			end
			ns.UpdateOwn()
			Changed()
		end
	end
end

-- How a value reads in the tooltip of the square. show: the choices of a menu, or a function.
local function Shown(value, show)
	if type(show) == 'function' then
		return show(value)
	elseif show then
		for _, choice in ipairs(show) do
			if choice[1] == value then
				return choice[2]
			end
		end
	end
	if type(value) == 'boolean' then
		return value and 'on' or 'off'
	end
	return tostring(value)
end

-- The yellow square of one setting of this bar. page: read again after the click.
local function Own(widget, AB, key, Changed, page, field, show)
	return ns.OwnMark(widget, function()
		return IsOwn(AB, key, field)
	end, function()
		AB.Set(key, field, nil)
		Changed()
		ns.Reload(page)
	end, function()
		local from = POSITION[field] and "Click: back to this bar's default" or 'Click: use the Action Bars value'
		return from .. ' (' .. Shown(Inherited(AB, key, field), show) .. ').'
	end)
end

local function FrameTab(frame, AB, key, Changed, page)
	local Bind = Binder(AB, key, Changed)
	local function Mine(widget, field, show)
		return Own(widget, AB, key, Changed, frame, field, show)
	end
	Mine(Check(frame, 'A panel behind this bar', 16, -10, Bind('background', true)), 'background')
	Mine(Dropdown(frame, 'Frame corners', 300, -6, STYLES, Bind('frameCornerStyle', 'radius')), 'frameCornerStyle', STYLES)
	Mine(Slider(frame, 'Frame corner size  |cff999999(px, 0 = square)|r', 16, -48, { 0, 12 }, 1, Bind('frameCornerSize', 3)), 'frameCornerSize')
	Mine(Slider(frame, 'Background opacity  |cff999999(%)|r', 300, -76, { 0, 100 }, 5, Bind('backdropAlpha', 100)), 'backdropAlpha')
	Mine(Slider(frame, 'Frame padding  |cff999999(px, round the buttons)|r', 16, -108, { 0, 24 }, 1, Bind('padding', 6)), 'padding')
	Mine(Slider(frame, 'Button spacing  |cff999999(px)|r', 300, -136, { 0, 20 }, 1, Bind('buttonGap', 6)), 'buttonGap')
	-- In px (the game's own size of this bar's buttons is 100 %); kept as a %, as before.
	local base = AB.BaseSize(key)
	local sizeGet, sizeSet = Bind('buttonSize', 100)
	Mine(Slider(frame, 'Button size  |cff999999(px)|r', 16, -168, { math.floor(base / 2), base * 2 }, 1, function()
		return math.floor(base * sizeGet() / 100 + 0.5)
	end, function(value)
		sizeSet(value / base * 100)
	end), 'buttonSize', function(value)
		return math.floor(base * value / 100 + 0.5) .. ' px'
	end)
	if key == 'stance' then -- the stance bar can be left to the game altogether
		Check(frame, 'Dress the stance bar', 16, -222, function()
			return AB.db.stance
		end, function(value)
			AB.db.stance = value
			Changed()
		end)
	end
	if key == 'pet' then -- the pet bar can be left to the game altogether
		Check(frame, 'Dress the pet bar', 16, -222, function()
			return AB.db.petBar ~= false
		end, function(value)
			AB.db.petBar = value
			Changed()
		end)
	end
	Label(frame, '|cff999999A yellow square marks a value of this bar only; click it to use the Action Bars value.|r', 16, -262,
		'GameFontHighlightSmall', 270)
	local reset = ns.ConfirmButton(frame, 'Reset looks to Action Bars', 16, -308, function()
		local own, fields = AB.db.bars and AB.db.bars[key], {}
		for field in pairs(own or {}) do
			if not POSITION[field] then
				fields[#fields + 1] = field
			end
		end
		for _, field in ipairs(fields) do
			own[field] = nil
		end
		Changed()
		ns.Reload(page) -- shown again: every control reads its value again
	end)
	ns.Tip(reset, 'Frame, Buttons and Texts of this bar follow the Action Bars page again. Its position stays.')
end

-- Where the bar goes and which way it runs.
local function PositionTab(frame, AB, key, Changed, page)
	local Bind = Binder(AB, key, Changed)
	local anchors = { { 'screen', 'The screen' } }
	for _, bar in ipairs(BARS) do
		if bar[1] ~= key then
			anchors[#anchors + 1] = { bar[1], 'The ' .. bar[2]:lower() }
		end
	end
	local function Mine(widget, field, show)
		return Own(widget, AB, key, Changed, frame, field, show)
	end
	local anchorGet, anchorSet = Bind('anchor', 'screen')
	Mine(Dropdown(frame, 'Anchored to', 16, -6, anchors, anchorGet, function(value)
		anchorSet(value)
		page:Hide() -- shown again: "relative to" shows what fits the new anchor
		page:Show()
	end), 'anchor', anchors)
	Mine(Dropdown(frame, 'Point  |cff999999(of the screen, or of what it is anchored to)|r', 16, -60, POINTS, Bind('relative', 'BOTTOM')), 'relative', POINTS)
	local getX, setX = Bind('posX', 0) -- (Bind gives two values: only the last argument of a call passes both)
	Mine(Slider(frame, 'X offset  |cff999999(px, + = right)|r', 16, -118, { -2000, 2000 }, 1, getX, setX, nil, 100), 'posX')
	local getY, setY = Bind('posY', 0)
	Mine(Slider(frame, 'Y offset  |cff999999(px, + = up)|r', 16, -170, { -1200, 1200 }, 1, getY, setY, nil, 100), 'posY')
	if key ~= 'vehicle' then -- (a single button has no direction)
		Mine(Dropdown(frame, 'Direction', 16, -222, ORIENTATIONS, Bind('orientation', DEFAULT_VERTICAL[key] and 'v' or 'h')), 'orientation', ORIENTATIONS)
	end
	Label(frame, '|cff999999The screen: the same point of the bar goes to that point of the screen (bottom centre: on the bottom edge).\n'
		.. 'Another bar: Top / Bottom = above / below it (left, centred or right), Left / Right = beside it, Centre = over it.\n'
		.. 'A bar always stays inside the screen. Each bar starts from the default place.|r', 16, -280, 'GameFontHighlightSmall', 540)
	ns.ConfirmButton(frame, 'Reset position', 16, -344, function()
		for field in pairs(POSITION) do
			if IsOwn(AB, key, field) then
				AB.Set(key, field, nil)
			end
		end
		Changed()
		ns.Reload(page)
	end)
end

local function ButtonsTab(frame, AB, key, Changed)
	local Bind = Binder(AB, key, Changed)
	local function Mine(widget, field, show)
		return Own(widget, AB, key, Changed, frame, field, show)
	end
	Mine(Dropdown(frame, 'Button corners', 16, -6, STYLES, Bind('cornerStyle', 'radius')), 'cornerStyle', STYLES)
	Mine(Slider(frame, 'Corner size  |cff999999(px, 0 = square)|r', 16, -62, { 0, 12 }, 1, Bind('cornerSize', 3)), 'cornerSize')
	Mine(Dropdown(frame, 'Empty buttons', 16, -112, EMPTY, Bind('empty', 'wings')), 'empty', EMPTY)
	Mine(Check(frame, 'Solid red / blue over the whole button  |cff999999(out of range / no mana)|r', 16, -166, Bind('unableFill', true)), 'unableFill')
	local overlay = Slider(frame, 'Overlay opacity  |cff999999(%)|r', 16, -206, { 0, 100 }, 5, Bind('unableFillAlpha', 60))
	Mine(overlay, 'unableFillAlpha')
	local fill = Bind('unableFill', true)
	ns.EnableWhen(function()
		return fill() ~= false
	end, overlay)
	Mine(Check(frame, 'Grey while on cooldown  |cff999999(not the global cooldown)|r', 16, -256, Bind('cooldownGrey', true)), 'cooldownGrey')
end

local function TextTab(frame, AB, key, Changed)
	local Bind = Binder(AB, key, Changed)
	local rows = {
		{ 'showHotkey', 'hotkeySize', 'Hotkeys', 'Hotkey size', true, 12 },
		{ 'showCount', 'countSize', 'Item counts', 'Count size', true, 14 },
		{ 'showName', 'nameSize', 'Macro names', 'Name size', true, 10 },
	}
	for index, row in ipairs(rows) do
		local y = -8 - (index - 1) * 52 -- (each size slider stands next to its own checkbox)
		Own(Check(frame, row[3], 16, y - 12, Bind(row[1], row[5])), AB, key, Changed, frame, row[1])
		local size = Slider(frame, row[4] .. '  |cff999999(px)|r', 150, y, { 6, 24 }, 1, Bind(row[2], row[6]))
		Own(size, AB, key, Changed, frame, row[2])
		local shown = Bind(row[1], row[5])
		ns.EnableWhen(shown, size)
	end
	Own(Dropdown(frame, 'Outline', 16, -172, OUTLINES, Bind('textOutline', 'outline')), AB, key, Changed, frame, 'textOutline', OUTLINES)
end

local function BarPage(key, label)
	return function(parent)
		Heading(parent, label)
		local AB = Core.Actionbars
		if not (AB and AB.db and AB.Get) then
			Label(parent, 'The Action Bars module is disabled or failed to load.\nTurn it on in General (needs /reload).', 16, -50,
				'GameFontHighlight')
			return
		end
		local function Changed()
			AB.ApplySkin()
		end
		ns.Tabs(parent, {
			{ 'Frame', function(frame) FrameTab(frame, AB, key, Changed, parent) end },
			{ 'Position', function(frame) PositionTab(frame, AB, key, Changed, parent) end },
			{ 'Buttons', function(frame) ButtonsTab(frame, AB, key, Changed) end },
			{ 'Texts', function(frame) TextTab(frame, AB, key, Changed) end },
		})
	end
end

-- The exit-vehicle button: only a place (it is one button the game shows inside a vehicle).
local function VehiclePage(parent)
	Heading(parent, 'Exit vehicle button')
	local AB = Core.Actionbars
	if not (AB and AB.db and AB.Get) then
		Label(parent, 'The Action Bars module is disabled or failed to load.\nTurn it on in General (needs /reload).', 16, -50,
			'GameFontHighlight')
		return
	end
	ns.Tabs(parent, {
		{ 'Position', function(frame)
			PositionTab(frame, AB, 'vehicle', function() AB.ApplySkin() end, parent)
			Label(frame, '|cff999999The button that takes you out of a vehicle. By default it stands right of the pet bar.\n'
				.. '"Unlock frames" (top right) shows a sample of it and of the pet bar. In a fight the change waits until it ends.|r',
				16, -384, 'GameFontHighlightSmall', 540)
		end },
	})
end

for _, bar in ipairs(BARS) do
	ns.Options:AddPage('bar_' .. bar[1], bar[2], BarPage(bar[1], bar[2]), nil, 'actionbars')
end
ns.Options:AddPage('bar_vehicle', 'Exit vehicle button', VehiclePage, nil, 'actionbars')
-- The game's extra action button and the encounter bar: not bars, but placed in the same way.
if ns.ExtraActionPage then
	ns.Options:AddPage('extraaction', 'Extra Action Button', ns.ExtraActionPage, nil, 'actionbars')
end
if ns.EncounterBarPage then
	ns.Options:AddPage('encounterbar', 'Encounter Bar', ns.EncounterBarPage, nil, 'actionbars')
end
ns.Options:AddPage('bagsmenu', 'Bags & Micromenu', ns.BagsMenuPage, nil, 'actionbars')
