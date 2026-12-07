--[[ Loot Frames: where the loot roll windows and the alert pop-ups stand, and how big they are (module ApakUI_Loot).
Every change is shown at once. "Unlock frames" (top right) shows a sample of each: drag it. --]]

local _, ns = ...
local Core = ApakUI
local Label, Check, Dropdown, Slider, Heading = ns.Label, ns.Check, ns.Dropdown, ns.Slider, ns.Heading

local POINTS = ns.Points('BOTTOM')

-- One column: the place and the scale of one of the two (`key` 'roll' or 'alerts').
local function Column(parent, LF, key, x, title)
	local function Get(field)
		return function()
			return LF.db[key][field]
		end
	end
	local function Set(field)
		return function(value)
			LF.db[key][field] = value
			LF.Apply()
		end
	end
	ns.Section(parent, title, x, -50)
	Dropdown(parent, 'Screen point', x, -84, POINTS, Get('point'), Set('point'))
	Slider(parent, 'X offset  |cff999999(px, + = right)|r', x, -154, { -4000, 4000 }, 1, Get('x'), Set('x'), nil, 100)
	Slider(parent, 'Y offset  |cff999999(px, + = up)|r', x, -210, { -4000, 4000 }, 1, Get('y'), Set('y'), nil, 100)
	Slider(parent, 'Scale', x, -266, { 0.25, 3 }, 0.05, Get('scale'), Set('scale'), true)
	return Get, Set
end

local function Page(parent)
	Heading(parent, 'Loot Frames')
	local LF = Core.Loot
	if not (LF and LF.db) then
		Label(parent, 'The Loot Frames module is disabled or failed to load.\nTurn it on in General (needs /reload).', 16, -50,
			'GameFontHighlight')
		return
	end
	Column(parent, LF, 'roll', 16, 'Loot roll windows')
	Slider(parent, 'Opacity', 16, -322, { 0, 1 }, 0.05, function()
		return LF.db.roll.opacity
	end, function(value)
		LF.db.roll.opacity = value
		LF.Apply()
	end, true)
	Slider(parent, 'Window spacing  |cff999999(px; the game: 100)|r', 16, -378, { 60, 200 }, 1, function()
		return LF.db.roll.spacing
	end, function(value)
		LF.db.roll.spacing = value
		LF.Apply()
	end)

	Column(parent, LF, 'alerts', 300, 'Alerts')
	Check(parent, 'Alerts stack above the roll windows  |cff999999(the game\'s way)|r', 300, -322, function()
		return LF.db.alertsOnRolls
	end, function(value)
		LF.db.alertsOnRolls = value
		LF.Apply()
	end)
	Label(parent, '|cff999999Alerts: the pop-ups for achievements, loot you won, a dungeon done...\n'
		.. '"Unlock frames" (top right) shows a sample of each: drag it.\nThe scale also changes the windows that are open now.|r',
		300, -356, 'GameFontHighlightSmall', 270)

	-- A drop of a sample gives new numbers: the sliders read them again.
	LF.OnDropped = function()
		if parent:IsShown() then
			parent:Hide()
			parent:Show()
		end
	end
end

ns.Options:AddPage('lootframes', 'Loot Frames', Page)
