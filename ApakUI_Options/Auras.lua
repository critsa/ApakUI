--[[ Auras: the filters of the unit frames' auras (the three tabs that used to be a page of their own) and where the
game's own buffs and debuffs of your character stand (module ApakUI_Minimap, Auras.lua). --]]

local _, ns = ...
local Core = ApakUI
local Label, Check, Dropdown, Slider = ns.Label, ns.Check, ns.Dropdown, ns.Slider

local ANCHORS = { { 'minimap', 'The minimap (default)' }, { 'screen', 'The screen' } }
local PLACES = {
	{ 'left-top', 'Left of it, at the top' }, { 'left-middle', 'Left of it, in the middle' }, { 'left-bottom', 'Left of it, at the bottom' },
	{ 'right-top', 'Right of it, at the top' }, { 'right-middle', 'Right of it, in the middle' }, { 'right-bottom', 'Right of it, at the bottom' },
	{ 'above-left', 'Above it, at the left' }, { 'above-middle', 'Above it, in the middle' }, { 'above-right', 'Above it, at the right' },
	{ 'below-left', 'Below it, at the left' }, { 'below-middle', 'Below it, in the middle' }, { 'below-right', 'Below it, at the right' },
}
local POINTS = ns.Points()

-- One group (the buffs or the debuffs): a column of settings.
local function Column(frame, db, Changed, x, prefix, title, defaultPlace)
	local function Key(name)
		return prefix .. name
	end
	ns.Section(frame, title, x, -8)
	Check(frame, 'Place them', x, -36, function()
		return db[Key('Move')] ~= false
	end, function(value)
		db[Key('Move')] = value
		Changed()
	end)
	local anchor = Dropdown(frame, 'Anchored to', x, -74, ANCHORS, function()
		return db[Key('Anchor')] or 'minimap'
	end, function(value)
		db[Key('Anchor')] = value
		Changed()
	end)
	local placed = Dropdown(frame, 'Side  |cff999999(of the minimap)|r', x, -124, PLACES, function()
		return db[Key('Place')] or defaultPlace
	end, function(value)
		db[Key('Place')] = value
		Changed()
	end)
	local point = Dropdown(frame, 'Screen point', x, -174, POINTS, function()
		return db[Key('Relative')] or 'TOPRIGHT'
	end, function(value)
		db[Key('Relative')] = value
		Changed()
	end)
	local offsetX = Slider(frame, 'X offset  |cff999999(px, + = right)|r', x, -224, { -2000, 2000 }, 1, function()
		return db[Key('X')] or 0
	end, function(value)
		db[Key('X')] = value
		Changed()
	end, nil, 100)
	local offsetY = Slider(frame, 'Y offset  |cff999999(px, + = up)|r', x, -284, { -1200, 1200 }, 1, function()
		return db[Key('Y')] or 0
	end, function(value)
		db[Key('Y')] = value
		Changed()
	end, nil, 100)
	local scale = Slider(frame, 'Scale  |cff999999(%)|r', x, -344, { 50, 200 }, 5, function()
		return db[Key('Scale')] or 100
	end, function(value)
		db[Key('Scale')] = value
		Changed()
	end)
	local gap = Slider(frame, 'Icon spacing  |cff999999(px)|r', x, -404, { 0, 30 }, 1, function()
		return db[Key('Gap')] or 5
	end, function(value)
		db[Key('Gap')] = value
		Changed()
	end)
	local function Moving()
		return db[Key('Move')] ~= false
	end
	local function OnScreen()
		return db[Key('Anchor')] == 'screen'
	end
	ns.EnableWhen(Moving, anchor, offsetX, offsetY, scale, gap)
	ns.EnableWhen(function()
		return Moving() and not OnScreen()
	end, placed)
	ns.EnableWhen(function()
		return Moving() and OnScreen()
	end, point)
end

local function PositionTab(frame)
	local MM = Core.Minimap
	if not (MM and MM.db) then
		Label(frame, 'The Minimap module is disabled or failed to load.\nTurn it on in General (needs /reload).', 16, -14,
			'GameFontHighlight')
		return
	end
	local db = MM.db
	local function Changed()
		MM.ApplyAuras()
	end
	Column(frame, db, Changed, 16, 'buff', 'Buffs', 'left-top')
	Column(frame, db, Changed, 300, 'debuff', 'Debuffs', 'left-bottom')
	Check(frame, "Dressed icons  |cff999999(a crisp border: grey on a buff, the type's colour on a debuff. Off: the game's own look)|r", 16, -452, function()
		return db.auraDress ~= false
	end, function(value)
		db.auraDress = value
		if MM.DressAuras then
			MM.DressAuras()
		end
	end)
	Label(frame, '|cff999999The icons the game shows for your character. By default they stand beside the minimap and follow it: '
		.. 'the buffs at its top, the debuffs at its bottom (the end of the map itself, not of the icon bar under it). '
		.. 'Debuffs: the first row stands on that line, more rows go down. "Unlock frames" (top right) shows a random assortment of samples.|r',
		16, -490, 'GameFontHighlightSmall', 590)
end

-- A tab of Map / Minimap / Auras (that module owns these icons).
ns.BuffsTab = PositionTab
