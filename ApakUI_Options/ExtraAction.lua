--[[ Extra Action: where the game's extra action button (boss encounters, toys, quests) and the zone ability button
  (garrison...) stand. Listed under Action Bars (EachBar.lua adds it). --]]

local _, ns = ...
local Core = ApakUI
local Label, Check, Dropdown, Slider, Heading = ns.Label, ns.Check, ns.Dropdown, ns.Slider, ns.Heading

local POINTS = ns.Points('BOTTOM')

function ns.ExtraActionPage(parent)
	Heading(parent, 'Extra Action Button')
	local AB = Core.Actionbars
	if not (AB and AB.db) then
		Label(parent, 'The Action Bars module is disabled or failed to load.\nTurn it on in General (needs /reload).', 16, -50,
			'GameFontHighlight')
		return
	end
	local db = AB.db
	local function Changed()
		AB.ApplyExtra()
	end
	Check(parent, 'Place it myself  |cff999999(off: the game decides where it appears)|r', 16, -50, function()
		return db.extraMove
	end, function(value)
		db.extraMove = value
		Changed()
	end)
	Check(parent, 'Hide button art  |cff999999(the picture round the button)|r', 16, -312, function()
		return db.extraHideArt
	end, function(value)
		db.extraHideArt = value
		if AB.ApplyExtraArt then
			AB.ApplyExtraArt()
		end
	end)
	local point = Dropdown(parent, 'Screen point', 16, -96, POINTS, function()
		return db.extraPoint or 'BOTTOM'
	end, function(value)
		db.extraPoint = value
		Changed()
	end)
	local offsetX = Slider(parent, 'X offset  |cff999999(px, + = right)|r', 16, -156, { -2000, 2000 }, 1, function()
		return db.extraX or 0
	end, function(value)
		db.extraX = value
		Changed()
	end, nil, 100)
	local offsetY = Slider(parent, 'Y offset  |cff999999(px, + = up)|r', 16, -208, { -1200, 1200 }, 1, function()
		return db.extraY or 160
	end, function(value)
		db.extraY = value
		Changed()
	end, nil, 100)
	local scale = Slider(parent, 'Scale  |cff999999(%)|r', 16, -260, { 50, 200 }, 5, function()
		return db.extraScale or 100
	end, function(value)
		db.extraScale = value
		Changed()
	end)
	ns.EnableWhen(function()
		return db.extraMove
	end, point, offsetX, offsetY, scale)
	Label(parent, '|cff999999The button the game shows for some boss fights, toys and quests, and the zone ability button (garrison...), which stands right above it. "Unlock frames" (top right) shows a sample of where it would appear; drag it to move it (this turns "Place it myself" on). In a fight the change waits until it ends.|r',
		16, -352, 'GameFontHighlightSmall', 590)
end
