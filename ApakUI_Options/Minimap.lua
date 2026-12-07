--[[ Minimap: the look of the game's minimap (module ApakUI_Minimap). Changes show at once. --]]

local _, ns = ...
local Core = ApakUI
local Label, Check, Dropdown, Slider, Heading = ns.Label, ns.Check, ns.Dropdown, ns.Slider, ns.Heading

local SHAPES = { { 'circle', 'Circle (default)' }, { 'square', 'Square' } }
local SLOTS = 14 -- buttons that can be listed
local ANCHORS = {
	{ 'screen', 'The screen' }, { 'main', 'The main bar' }, { 'bl', 'The bottom left bar' }, { 'br', 'The bottom right bar' },
	{ 'right', 'The right bar' }, { 'left', 'The right bar 2' }, { 'stance', 'The stance bar' },
}
local POINTS = ns.Points()

local function MapTab(frame, db, Changed)
	-- Everything the module does (the zone header, tracking, calendar, clock, mail, zoom, group finder eye, difficulty badge,
	-- Order Hall button) changes the game's own buttons: it is read when the game loads, so it takes a /reload.
	Check(frame, 'Enable this module  |cff999999(dresses the map and the buttons round it; needs /reload)|r', 16, -10, function()
		return db.parts ~= false
	end, function(value)
		db.parts = value
	end, true)
	Dropdown(frame, 'Shape', 16, -44, SHAPES, function()
		return db.shape
	end, function(value)
		db.shape = value
		Changed()
	end)
	Check(frame, 'The arrows at north, south, east and west', 300, -50, function()
		return db.cardinals
	end, function(value)
		db.cardinals = value
		Changed()
	end)
	Check(frame, 'The metal border', 300, -76, function()
		return db.border
	end, function(value)
		db.border = value
		Changed()
	end)
	Slider(frame, 'Header spacing  |cff999999(px, between the header and the map)|r', 300, -114, { 0, 60 }, 1, function()
		return db.headerGap or 0
	end, function(value)
		db.headerGap = value
		Changed()
	end)
	Slider(frame, 'Size  |cff999999(px)|r', 16, -114, { 100, 300 }, 5, function()
		return db.size
	end, function(value)
		db.size = value
		Changed()
	end)
	Dropdown(frame, 'Anchored to', 16, -174, ANCHORS, function()
		return db.anchor or 'screen'
	end, function(value)
		db.anchor = value
		Changed()
	end)
	local relative = Dropdown(frame, 'Point  |cff999999(of the screen, or of what it is anchored to)|r', 300, -174, POINTS, function()
		return db.relative or 'TOPRIGHT'
	end, function(value)
		db.relative = value
		Changed()
	end)
	Slider(frame, 'X offset  |cff999999(px, + = right)|r', 16, -234, { -2000, 2000 }, 1, function()
		return db.x
	end, function(value)
		db.x = value
		Changed()
	end, nil, 100)
	Slider(frame, 'Y offset  |cff999999(px, + = up)|r', 300, -234, { -1200, 1200 }, 1, function()
		return db.y
	end, function(value)
		db.y = value
		Changed()
	end, nil, 100)
	Check(frame, 'The ApakUI button on the map  |cff999999(opens these settings; the icon grabber collects it too)|r', 16, -300, function()
		return db.apakButton ~= false
	end, function(value)
		db.apakButton = value
		Changed() -- (applies the button too)
	end)
	ns.Tip(relative, 'The screen: the same point of the map goes to that point of the screen (top right: the corner).')
	ns.Tip(relative, 'An action bar: Top / Bottom = above / below it, Left / Right = beside it, Centre = over it.')
	ns.Tip(relative, 'The map stays on the screen with its zone name, and moves down when the Order Hall bar is shown.')
end

local function ButtonsTab(frame, db, Changed, MM)
	local grabbing = {}
	Check(frame, 'Collect the other minimap buttons in a bar under the map', 16, -10, function()
		return db.grabber ~= false
	end, function(value)
		db.grabber = value
		Changed()
	end)
	grabbing[#grabbing + 1] = Slider(frame, 'Bar width  |cff999999(px)|r', 16, -44, { 0, 500 }, 5, function()
		return db.grabberWidth
	end, function(value)
		db.grabberWidth = value
		Changed()
	end)
	grabbing[#grabbing + 1] = Slider(frame, 'Button size  |cff999999(px)|r', 300, -44, { 20, 60 }, 1, function()
		return db.grabberSize
	end, function(value)
		db.grabberSize = value
		Changed()
	end)
	grabbing[#grabbing + 1] = Slider(frame, 'Bar Y offset  |cff999999(px, + = up)|r', 16, -100, { -60, 60 }, 1, function()
		return db.grabberY
	end, function(value)
		db.grabberY = value
		Changed()
	end)
	grabbing[#grabbing + 1] = Dropdown(frame, 'Fill a row', 300, -100, { { 'right', 'Left to right' }, { 'left', 'Right to left (default)' } }, function()
		return db.grabberFill
	end, function(value)
		db.grabberFill = value
		Changed()
	end)
	grabbing[#grabbing + 1] = Dropdown(frame, 'Then the next rows go', 300, -150, { { 'down', 'Down (default)' }, { 'up', 'Up' } }, function()
		return db.grabberThen
	end, function(value)
		db.grabberThen = value
		Changed()
	end)
	grabbing[#grabbing + 1] = Slider(frame, 'Background opacity  |cff999999(%)|r', 16, -150, { 0, 100 }, 5, function()
		return db.grabberAlpha or 100
	end, function(value)
		db.grabberAlpha = value
		Changed()
	end)
	-- The bar's looks: the room round the icons, the gap between them and the rounded corners.
	grabbing[#grabbing + 1] = Slider(frame, 'Bar padding  |cff999999(px, round the buttons)|r', 16, -206, { 0, 30 }, 1, function()
		return db.grabberPad or 5
	end, function(value)
		db.grabberPad = value
		Changed()
	end)
	grabbing[#grabbing + 1] = Slider(frame, 'Button spacing  |cff999999(px)|r', 300, -206, { 0, 20 }, 1, function()
		return db.grabberGap or 4
	end, function(value)
		db.grabberGap = value
		Changed()
	end)
	grabbing[#grabbing + 1] = Slider(frame, 'Corner radius  |cff999999(px)|r', 16, -256, { 0, 20 }, 1, function()
		return db.grabberRadius or 6
	end, function(value)
		db.grabberRadius = value
		Changed()
	end)
	Label(frame, 'Tick the ones that must stay where they are:', 16, -318, 'GameFontNormal')
	local note = Label(frame, '', 16, -340, 'GameFontHighlightSmall')
	local slots = {}
	for index = 1, SLOTS do
		local column, row = (index - 1) % 2, math.floor((index - 1) / 2)
		local slot
		slot = Check(frame, '', 16 + column * 284, -356 - row * 24, function()
			return slot.name and db.grabberIgnore[slot.name] and true or false
		end, function(value)
			if slot.name then
				db.grabberIgnore[slot.name] = value or nil
				Changed()
			end
		end)
		slots[index] = slot
	end
	local function Refresh()
		local list = MM.knownButtons or {}
		note:SetText(#list == 0 and '|cff999999None found yet: other addons make their buttons a little after you log in.|r' or '')
		for index, slot in ipairs(slots) do
			slot.name = list[index]
			slot:SetShown(slot.name ~= nil)
			if slot.name then
				slot.label:SetText(slot.name)
				slot:SetChecked(db.grabberIgnore[slot.name] and true or false)
			end
		end
	end
	frame:SetScript('OnShow', Refresh)
	ns.Button(frame, 'Look again', 300, -262, function()
		MM.ApplyGrabber()
		Refresh()
	end)
end

-- The world map.
local function WorldMapTab(frame, db, Changed)
	Check(frame, 'Clear fog of war  |cff999999(every area you see on the map shows as explored)|r', 16, -10, function()
		return db.worldMapFog
	end, function(value)
		db.worldMapFog = value
		Changed()
	end)
	Check(frame, 'Coordinates  |cff999999(Cursor and Player, at the bottom centre of the map)|r', 16, -40, function()
		return db.worldMapCoords
	end, function(value)
		db.worldMapCoords = value
		Changed()
	end)
	Check(frame, 'Quest total tracker  |cff999999(XX/25 next to the navigation bar, shown while the quest log is open)|r', 16, -70, function()
		return db.worldMapQuests
	end, function(value)
		db.worldMapQuests = value
		Changed()
	end)
	local coords = Slider(frame, 'Coordinates size  |cff999999(px)|r', 16, -110, { 8, 40 }, 1, function()
		return db.worldMapSize or 14
	end, function(value)
		db.worldMapSize = value
		Changed()
	end)
	ns.EnableWhen(function()
		return db.worldMapCoords
	end, coords)
end

local function ObjectivesTab(frame, db, Changed, MM)
	local function Apply()
		if MM.ApplyObjectives then
			MM.ApplyObjectives()
		end
	end
	Check(frame, 'Place it myself  |cff999999(off: the game decides; default: left of the map, under two rows of debuffs)|r', 16, -10, function()
		return db.objMove ~= false
	end, function(value)
		db.objMove = value
		Apply()
	end)
	local objX = Slider(frame, 'X offset  |cff999999(px, + = right)|r', 16, -62, { -1000, 1000 }, 1, function()
		return db.objX or 0
	end, function(value)
		db.objX = value
		Apply()
	end, nil, 100)
	local objY = Slider(frame, 'Y offset  |cff999999(px, + = up)|r', 300, -62, { -1000, 1000 }, 1, function()
		return db.objY or 0
	end, function(value)
		db.objY = value
		Apply()
	end, nil, 100)
	Label(frame, '|cff999999The quest and objective list. Only its place is changed: it stands under two rows of debuffs, at the debuffs\' scale and gap (a bigger scale moves it down); it does not move when debuffs come and go. Everything in it is the game\'s own.|r', 16, -136,
		'GameFontHighlightSmall', 590)
	ns.EnableWhen(function()
		return db.objMove ~= false
	end, objX, objY)
end

local function MinimapPage(parent)
	Heading(parent, 'Map / Minimap / Auras')
	local MM = Core.Minimap
	if not (MM and MM.db) then
		Label(parent, 'The Minimap module is disabled or failed to load.\nTurn it on in General (needs /reload).', 16, -50,
			'GameFontHighlight')
		return
	end
	local db = MM.db
	db.grabberIgnore = db.grabberIgnore or {}
	local function Changed()
		MM.Apply()
		if MM.ApplyWorldMap then
			MM.ApplyWorldMap()
		end
	end
	ns.Tabs(parent, {
		{ 'Minimap', MapTab },
		{ 'Buttons', ButtonsTab },
		{ 'World map', WorldMapTab, 100 },
		{ 'Objectives', ObjectivesTab, 100 },
		{ 'Buffs & debuffs', function(frame) ns.BuffsTab(frame) end, 120 },
	}, db, Changed, MM)
end

ns.Options:AddPage('minimap', 'Map / Minimap / Auras', MinimapPage)
