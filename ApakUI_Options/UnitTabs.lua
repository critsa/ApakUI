--[[ The tabs of a frame's page, named as in SuF:
General (portrait, border) / Frame (size, position) / Bars (cast bar, own font
and bar texture) / Widget size / Auras, plus Party for the party frames.

Each tab is a builder: (parent, scope, db).
  scope: which frames the tab is for (see ns.Scope). On a frame's own page,
         that one frame; on the Global page, every ticked frame.
  db:    the settings to read and write. On Global, a stand-in that reads the
         first ticked frame and writes to all of them.
A control only shows if every frame in the scope has it, and sliders only
allow values every one of them accepts.
--]]

local _, ns = ...
local Section, Tip, EnableWhen, Divider = ns.Section, ns.Tip, ns.EnableWhen, ns.Divider
local UF, Refresh, Apply = ns.UF, ns.Refresh, ns.Apply
local Label, Check, Dropdown, Slider, NumberBox, Button = ns.Label, ns.Check, ns.Dropdown, ns.Slider, ns.NumberBox, ns.Button
local ColorSwatch, MediaChoices, Reload = ns.ColorSwatch, ns.MediaChoices, ns.Reload
local Rule = ns.Rule

-- Scope -------------------------------------------------------------------------

local Scope = {}
Scope.__index = Scope

--- A scope for these frame keys. `single` is set when it is one frame's own page.
function ns.Scope(keys, single)
	return setmetatable({ keys = keys, single = single and keys[1] or nil }, Scope)
end

--- True if `test(key, info)` holds for every frame in the scope.
function Scope:All(test)
	local info = UF().UnitInfo
	for _, key in ipairs(self.keys) do
		if not test(key, info[key]) then
			return false
		end
	end
	return true
end

function Scope:Main()
	return self:All(function(_, info) return info.main end)
end

function Scope:Small()
	return self:All(function(_, info) return not info.main end)
end

--- True if every frame in the scope is one of the given keys.
function Scope:Only(...)
	local allowed = {}
	for _, key in ipairs({ ... }) do
		allowed[key] = true
	end
	return self:All(function(key) return allowed[key] end)
end

--- The range every frame in the scope accepts. `pick(info, Limits)` gives one frame's.
function Scope:Range(pick)
	local L, low, high = UF().Limits, -math.huge, math.huge
	self:All(function(_, info)
		local range = pick(info, L)
		low, high = math.max(low, range[1]), math.min(high, range[2])
		return true
	end)
	return { low, math.max(low, high) }
end

local function SizeRange(field)
	return function(info, L)
		return (((info.raid or info.cell) and L.raid) or (info.main and L.main) or L.small)[field]
	end
end

local function NotRaid(_, info)
	return not info.raid
end

-- A frame with a portrait and bars (the group cells are not).
local function Boxed(_, info)
	return not (info.raid or info.cell)
end

local function CastRange(info, L)
	return info.main and L.castHeight or L.smallCastHeight
end

-- Choices -----------------------------------------------------------------------

local GROWTH = { { 'DOWN', 'Down (first frame at the top)' }, { 'UP', 'Up (first frame at the bottom)' } }

-- Class: players by class colour, your pet by yours, NPCs silver (elites/bosses gold).
local BORDERS = {
	{ 'class', 'Class (default)' }, { 'default', 'Colour of Media > Colours' }, { 'custom', 'Custom colour' },
}
-- What the portrait shows. The icon choices apply to players (NPCs then show the NPC portrait
-- below). "Portrait image" = the icon set + class or spec; "Extra spec options" (only for the
-- class choices) adds the small class icon next to the spec icon. Stored as `portrait`
-- (class / spec / specclass / 3d / 2d / none) and `portraitSet` (artwork / flat / cartoon).
local IMAGES = {
	{ 'class_artwork', 'Class icons only (default)' },
	{ 'class_flat', 'Flat Style Class' },
	{ 'class_cartoon', 'Flat Cartoonish Class' },
	{ 'spec_cartoon', 'Flat Cartoonish Spec' },
	{ '3d', '3D model for everyone' },
	{ '2d', '2D picture for everyone' },
}
local IMAGE_SETS = { class_artwork = 'artwork', class_flat = 'flat', class_cartoon = 'cartoon', spec_cartoon = 'cartoon' }

-- Without the ApakUI_Portraits addon there is no icon art: the frames use the game's own class and spec icons.
local function HasArt()
	local uf = UF()
	return not uf or not uf.HasPortraitArt or uf.HasPortraitArt()
end
local IMAGES_GAME = {
	{ 'class_artwork', 'Class icons (game)' },
	{ 'spec_cartoon', 'Spec icons (game)' },
	{ '3d', '3D model for everyone' },
	{ '2d', '2D picture for everyone' },
}
local function ImageChoices()
	return HasArt() and IMAGES or IMAGES_GAME
end

-- The choice the dropdown shows for a frame's settings.
local function ImageKey(db)
	local mode = db.portrait
	if mode == 'specclass' then
		mode = 'class' -- the extra spec options sit under the class choice
	end
	if mode == 'class' or mode == 'spec' then
		local set = db.portraitSet or 'artwork'
		if mode == 'spec' then
			set = 'cartoon' -- the only set with spec icons
		end
		if not HasArt() then
			-- (what is saved stays: only what is shown is the nearest choice there is without the art)
			set = mode == 'spec' and 'cartoon' or 'artwork'
		end
		return mode .. '_' .. set
	end
	return mode
end

-- The second dropdown: only with Flat Cartoonish Class (with the game's icons: with Class).
local EXTRA_SPEC = { { 'class', 'Class icon only' }, { 'specclass', 'Flat Cartoonish Spec and Class' } }
local EXTRA_SPEC_GAME = { { 'class', 'Class icon only' }, { 'specclass', 'Spec and Class (game icons)' } }
-- The portrait frame's shape (Frames 22). The Target and Focus are the Player's frame mirrored.
local SHAPES = {
	{ 'droplet', 'Droplet (default)' }, { 'circle', 'Circle' }, { 'square', 'Square' },
}
-- Pet and ToT have no square.
local SHAPES_SMALL = { { 'droplet', 'Droplet' }, { 'circle', 'Circle (default)' } }
-- What NPCs show with the three icon choices above.
local NPC_PORTRAITS = {
	{ '2d', '2D picture (default, lighter)' },
	{ '3d', '3D model' },
}
-- The health line (Frames 22: "Current | Percent" by default).
local HEALTH_FORMATS = {
	{ 'curpct', 'Current | Percent (default)' }, { 'full', 'Current / Max - Percent' },
	{ 'deficit', 'Deficit (missing health)' }, { 'percent', 'Percent only' }, { 'hidden', 'Hidden' },
}
-- The resource and the special resource lines.
local POWER_FORMATS = {
	{ 'percent', 'Percent (default)' }, { 'curpct', 'Current | Percent' }, { 'full', 'Current / Max - Percent' },
	{ 'cur', 'Current only' }, { 'hidden', 'Hidden' },
}
local POINTS = ns.Points()

-- Switching the heal / absorb bars: purely visual, so it works in combat too.
local function PredictionSetter(db, field)
	return function(value)
		db[field] = value
		UF().RefreshPrediction()
	end
end

-- A group of controls that is only shown while `test()` holds (a portrait's shape has no
-- meaning without a portrait, a cast bar's icon without a cast bar...). `Update` re-checks;
-- the tab re-checks too each time it is shown, since another tab can change the answer.
local function Group(parent, test)
	local group = CreateFrame('Frame', nil, parent)
	group:SetAllPoints(parent)
	function group:Update()
		self:SetShown(test() and true or false)
	end
	group:Update()
	parent:HookScript('OnShow', function()
		group:Update()
	end)
	return group
end

-- Reading and writing a field; writing applies sizes (after combat, if in combat).
local function Getter(db, field)
	return function()
		return db[field]
	end
end
local function Setter(db, field)
	return function(value)
		db[field] = value
		Apply()
	end
end

-- Tabs --------------------------------------------------------------------------

-- Raid General tab: how the groups are laid out. (Which size's settings show, 1-30 or 31+, is picked by the page's title.)
local RAID_GROWTH = { { 'DOWN', 'Down' }, { 'UP', 'Up' } }
local RAID_GROUP_GROWTH = { { 'RIGHT', 'Right' }, { 'LEFT', 'Left' } }
local RAID_SORT = {
	{ 'INDEX', 'Raid order' }, { 'NAME', 'Name' }, { 'ROLE', 'Role (tanks, healers, damage)' },
}

local function RaidGeneralTab(parent, scope, db)
	local L = UF().Limits
	Slider(parent, 'Frame spacing', 16, -10, L.raidSpacing, 1, Getter(db, 'spacing'), Setter(db, 'spacing'))
	Slider(parent, 'Group spacing', 16, -54, L.raidGroupSpacing, 1, Getter(db, 'groupSpacing'), Setter(db, 'groupSpacing'))
	Slider(parent, 'Groups per row', 16, -98, L.raidGroupsPerRow, 1, Getter(db, 'groupsPerRow'), Setter(db, 'groupsPerRow'))
	Check(parent, 'Group titles ("Group 1"...)', 16, -142, Getter(db, 'titles'), Setter(db, 'titles'))
	-- One setting for both layouts (it lives in the Raid's own table, which also holds "enabled").
	local shared = UF().db.units.raid
	local hideGame -- (turning it off only shows after a reload; turning it on works at once)
	hideGame = Check(parent, 'Hide the game\'s raid frames', 16, -168, function()
		return shared.hideBlizzard ~= false
	end, function(value)
		shared.hideBlizzard = value
		ns.NoteReload(hideGame, true, value)
		if value and UF().HideBlizzardRaid then
			UF().HideBlizzardRaid()
		end
	end)
	ns.Tip(hideGame, 'Turning it off needs /reload to bring them back.')

	local x = 300
	Label(parent, 'Groups to show', x, -8)
	for group = 1, 8 do
		local column, row = math.floor((group - 1) / 4), (group - 1) % 4
		Check(parent, 'Group ' .. group, x + column * 110, -26 - row * 24, function()
			return db.groups[group]
		end, function(value)
			db.groups[group] = value
			Apply()
		end)
	end
	Dropdown(parent, 'Order in a group', x, -130, RAID_SORT, Getter(db, 'sort'), Setter(db, 'sort'))
	Dropdown(parent, 'Frames in a group grow', x, -180, RAID_GROWTH, Getter(db, 'growth'), Setter(db, 'growth'))
	Dropdown(parent, 'Groups grow', x, -230, RAID_GROUP_GROWTH, Getter(db, 'groupGrowth'), Setter(db, 'groupGrowth'))
	Tip(hideGame, 'The same for both raid sizes.')
end

local PartyTab -- (below) the party's own settings are its General tab
local TextPlacementTabs -- (below) the texts' places, in the right half of Health and resource bars
local BossTab -- (below) the boss frames' own settings are a section of the General tab

local GLOBAL_BORDERS = {
	{ 'unit', 'Each frame decides (default)' }, { 'default', 'Default colour everywhere' },
	{ 'class', 'Class colour everywhere' }, { 'custom', 'Custom colour everywhere' },
}

-- Settings that belong to every frame at once (not to the ticked ones): the border colour for all frames and the
-- gap under the frames. They sit at the bottom of the General tab of the Unit Frames page.
local function EveryFrameSettings(parent, y)
	local ns = UF()
	local common = ns.db
	Section(parent, 'For every frame (also the ones not ticked)', 16, y)
	y = y - 22
	-- The colour button only exists while "Custom colour everywhere" is picked.
	local pick, swatch
	local function ShowPick()
		local custom = common.border == 'custom'
		pick:SetShown(custom)
		swatch:SetShown(custom)
	end
	Dropdown(parent, 'Border colour for all frames', 16, y, GLOBAL_BORDERS, function()
		return common.border
	end, function(value)
		common.border = value
		ShowPick()
		Refresh()
	end)
	pick, swatch = ColorSwatch(parent, 'Pick custom colour', 250, y - 16, common.customColor)
	ShowPick()
	parent:HookScript('OnShow', ShowPick) -- (another tick combination can have changed it)
	y = y - 52
	-- Gap between a frame and the cast bar / special resource under it.
	Slider(parent, 'Distance under frames', 16, y, ns.Limits.barSpacing, 1, function()
		return common.barSpacing
	end, function(value)
		common.barSpacing = value
		Apply()
	end)
end

-- General: one column. Bigger Health, the border, the portrait; on the Unit Frames page the settings for every
-- frame come last. Returns where the next control would go.
-- The portrait's settings: the shape (and "No portrait"), the picture, the extra spec options. Returns where the next control goes.
local function PortraitControls(parent, scope, db, x, y)
	local extra
	-- Shape and NPC picture only exist with a portrait.
	local portraitGroup = Group(parent, function()
		return db.portrait ~= 'none'
	end)
	local party = scope:Only('party') -- (a party frame has no room for the extra class icon: no second line of options)
	local function ShowExtra()
		if not extra then
			return
		end
		local set = db.portraitSet
		local show = (db.portrait == 'class' or db.portrait == 'specclass') and (set == 'cartoon' or not HasArt())
		extra.title:SetShown(show)
		extra:SetShown(show)
	end
	if scope:Only('party') or scope:All(function(_, info) return info.main or info.parent end) then
		local small = scope:All(function(_, info) return info.parent end)
		-- The shapes, and "No portrait" as the last choice (the frame is then just the bars).
		local shapes = {}
		for _, shape in ipairs(small and SHAPES_SMALL or SHAPES) do
			shapes[#shapes + 1] = shape
		end
		shapes[#shapes + 1] = { 'none', 'No portrait' }
		Dropdown(parent, scope:Only('party') and 'Portrait shape  |cff999999(left of each frame)|r' or 'Portrait shape  |cff999999(the Target and ToT are mirrored)|r', x, y, shapes, function()
			return db.portrait == 'none' and 'none' or db.portraitShape
		end, function(value)
			if value == 'none' then
				if db.portrait ~= 'none' then
					db.portraitBefore = db.portrait -- (what comes back when a shape is chosen again)
				end
				db.portrait = 'none'
			else
				if db.portrait == 'none' then
					db.portrait = db.portraitBefore or 'spec'
				end
				db.portraitShape = value
			end
			ShowExtra()
			portraitGroup:Update()
			Apply() -- the circle's border is a different piece, "No portrait" a different layout: placed again
		end)
		y = y - 52
	end
	-- (the picture choices only mean something with a portrait: the group hides with "No portrait")
	Dropdown(portraitGroup, HasArt() and 'Portrait image' or 'Portrait image  |cff999999(more styles: install ApakUI_Portraits)|r', x, y, ImageChoices, function()
		return ImageKey(db)
	end, function(value)
		local set = IMAGE_SETS[value]
		if set then
			local kind = value:match('^(%a+)_')
			-- Keep "with class" when the new choice is still a class one and had it on.
			if kind == 'class' and db.portrait == 'specclass' and (set == 'cartoon' or not HasArt()) and not party then
				kind = 'specclass'
			end
			db.portrait, db.portraitSet = kind, set
		else
			db.portrait = value -- 3d / 2d
		end
		ShowExtra()
		Apply()
	end)
	y = y - 52
	if not scope:Only('party') and scope:All(function(_, info) return not info.playersOnly end) then
		Dropdown(portraitGroup, 'NPC portrait  |cff999999(with the icon choices)|r', x, y, NPC_PORTRAITS,
			Getter(db, 'npcPortrait'), function(value)
				db.npcPortrait = value
				Refresh()
			end)
		y = y - 52
	end
	if not party then
		-- (only with the Flat Cartoonish class icon: it adds the spec icon)
		extra = Dropdown(portraitGroup, 'Extra spec options', x, y, function()
			if not HasArt() then
				return EXTRA_SPEC_GAME
			end
			return EXTRA_SPEC
		end, function()
			return db.portrait
		end, function(value)
			db.portrait = value
			Apply()
		end)
		ShowExtra()
		y = y - 52
	end
	return y
end

-- `narrow`: the body stands in a half of the page (the merged Frame tab): the custom colour button goes under the border menu.
local function UnitGeneralBody(parent, scope, db, narrow)
	if scope:Only('raid') then
		RaidGeneralTab(parent, scope, db)
		return -400
	end
	if scope:Only('party') then
		-- Group cells are filled with the class colour: no border, no portrait. The party's own settings are here.
		PartyTab(parent, scope, db)
		return -380
	end
	local x, y = 16, -8
	local notRaid = scope:All(NotRaid) -- (raid cells have no portrait, page 4)
	-- Bigger Health: no header zone, the health bar goes up to the top (example 2).
	if notRaid then
		Check(parent, 'Bigger health', x, y, Getter(db, 'biggerHealth'), Setter(db, 'biggerHealth'))
		y = y - 34
	end
	if scope:Only('player', 'target', 'focus', 'pet', 'targettarget') then
		local none = Check(parent, 'No resources', x, y + 4, Getter(db, 'hideResource'), Setter(db, 'hideResource'))
		Tip(none, 'No mana / energy / rage / focus / runic power bar and no text for it: the health bar takes its room.')
		y = y - 30
	end
	if scope:Only('player') then
		local special = Check(parent, 'Hide special resource', x, y + 4, Getter(db, 'hideSpecial'), Setter(db, 'hideSpecial'))
		Tip(special, 'No combo points, chi, holy power, shards, arcane charges, runes or special bar (Insanity, Maelstrom, Astral Power, Stagger...).')
		y = y - 30
	end
	-- The colour button only exists while "Custom colour" is picked.
	local pick, swatch
	local function ShowPick()
		local custom = db.border == 'custom'
		pick:SetShown(custom)
		swatch:SetShown(custom)
	end
	Dropdown(parent, 'Border', x, y, BORDERS, Getter(db, 'border'), function(value)
		db.border = value
		ShowPick()
		Refresh()
	end)
	if narrow then
		pick, swatch = ColorSwatch(parent, 'Pick custom colour', x, y - 50, db.customColor)
	else
		pick, swatch = ColorSwatch(parent, 'Pick custom colour', 250, y - 16, db.customColor)
	end
	ShowPick()
	y = y - (narrow and 84 or 52)
	if not notRaid then
		return y
	end
	if scope:Only('boss') then
		-- The boss frames have no portrait: just the bars. Here: how the five frames stack.
		local boss = CreateFrame('Frame', nil, parent)
		boss:SetPoint('TOPLEFT', 0, y)
		boss:SetPoint('BOTTOMRIGHT')
		BossTab(boss, scope, db)
		return y - 170
	end
	return PortraitControls(parent, scope, db, x, y)
end

local function UnitGeneralTab(parent, scope, db)
	local y = UnitGeneralBody(parent, scope, db)
	if scope.global then
		EveryFrameSettings(parent, y - 6)
	end
end

local function UnitFrameTab(parent, scope, db)
	local ns = UF()
	local main, small, raid = scope:Main(), scope:Small(), scope:Only('raid')
	local height = (raid and 'Height') or (scope:Only('boss') and 'Height') or (main and 'Height (also the portrait size)')
		or (small and 'Height (portrait size)') or 'Height'
	-- "All frames" has no Scale: one slider that rescales every frame at once is too easy to move by accident
	-- (each frame has its own Scale on its own page).
	local up = scope.single and 0 or 44
	if scope.single then
		Slider(parent, 'Scale', 16, -10, ns.Limits.scale, 0.01, Getter(db, 'scale'), Setter(db, 'scale'), true)
	end
	Slider(parent, 'Width', 16, -54 + up, scope:Range(SizeRange('width')), 1, Getter(db, 'width'), Setter(db, 'width'))
	Slider(parent, height, 16, -98 + up, scope:Range(SizeRange('height')), 1, Getter(db, 'height'), Setter(db, 'height'))

	-- Position belongs to one frame (as in SuF, Global has none).
	local key = scope.single
	if not key then
		Label(parent, '|cff999999Position: on each frame\'s own page.|r', 16, -146 + up, 'GameFontHighlightSmall')
		return
	end
	-- Pet and ToT hang under another frame; the rest have their own place.
	if not ns.UnitInfo[key].parent then
		Dropdown(parent, 'Screen point', 16, -146, POINTS, function()
			return db.point[1]
		end, function(value)
			ns.SetAnchor(key, value, db)
			Reload(parent)
		end)
		-- X and Y: springy sliders (a drag moves up to 100 and the knob springs back), as on the action bars;
		-- typing in the box sets the exact value.
		Slider(parent, 'X offset  |cff999999(px, + = right)|r', 16, -196, { -2500, 2500 }, 0.1, function() return db.point[4] end, function(value)
			db.point[4] = value
			ns.Reposition()
		end, nil, 100)
		Slider(parent, 'Y offset  |cff999999(px, + = up)|r', 16, -252, { -1500, 1500 }, 0.1, function() return db.point[5] end, function(value)
			db.point[5] = value
			ns.Reposition()
		end, nil, 100)
	else
		Label(parent, 'Position below the ' .. (key == 'pet' and 'player' or 'target') .. ' frame', 16, -146, 'GameFontHighlight')
		Slider(parent, 'X offset  |cff999999(px, + = right)|r', 16, -168, { -500, 500 }, 0.1, function() return db.offset.x end, function(value)
			db.offset.x = value
			ns.Reposition()
		end, nil, 100)
		Slider(parent, 'Y offset  |cff999999(px, + = up)|r', 16, -224, { -500, 500 }, 0.1, function() return db.offset.y end, function(value)
			db.offset.y = value
			ns.Reposition()
		end, nil, 100)
	end

	Button(parent, 'Reset size & position', 16, -318, function()
		ns.ResetFrame(db, key)
		Apply()
		Reload(parent)
	end)
	Label(parent, 'Tip: "Unlock frames" (top right) lets you drag them.', 16, -350, 'GameFontDisableSmall')
end

-- The Frame tab of a frame: its size and place on the left, what the General tab had (border, portrait...) on the right.
local function UnitMergedTab(parent, scope, db)
	UnitFrameTab(parent, scope, db)
	local right = CreateFrame('Frame', nil, parent)
	right:SetPoint('TOPLEFT', 298, 0) -- (the widgets of the body stand at x = 16 in it: 300 on the page)
	right:SetPoint('BOTTOMRIGHT')
	UnitGeneralBody(right, scope, db, true)
	local line = parent:CreateTexture(nil, 'ARTWORK')
	line:SetColorTexture(0.35, 0.35, 0.4, 0.8)
	line:SetPoint('TOPLEFT', 297, -4)
	line:SetPoint('BOTTOMLEFT', 297, 10)
	line:SetWidth(1)
	parent.apakColumnRule = line -- (so the automatic divider does not draw a second one)
end

-- Party: how the five frames stack, and when they show.
function PartyTab(parent, scope, db)
	local ns = UF()
	Label(parent, 'Group  |cff999999party, and raids of up to 5|r', 16, -10)
	Slider(parent, 'Frame spacing', 16, -30, ns.Limits.partySpacing, 1, Getter(db, 'spacing'), Setter(db, 'spacing'))
	Dropdown(parent, 'Grow', 16, -78, GROWTH, Getter(db, 'growth'), function(value)
		db.growth = value
		-- Anchor on the side the frames grow from, so the first one stays put.
		ns.SetAnchor('party', value == 'UP' and 'BOTTOMLEFT' or 'TOPLEFT')
		Apply()
		Reload(parent)
	end)

	-- The portrait (on the left of each frame, as tall as the frame), then who sees the frames. One column: it stands in the right
	-- half of the Frame tab.
	local x = 16
	local y = PortraitControls(parent, scope, db, x, -136) - 8
	Label(parent, 'Visibility', x, y)
	Check(parent, 'Show me always  |cff999999(even without a group)|r', x, y - 22, Getter(db, 'showSolo'), Setter(db, 'showSolo'))
	Check(parent, 'Show me in the party', x, y - 48, Getter(db, 'showPlayer'), Setter(db, 'showPlayer'))
	Check(parent, 'Hide in any raid', x, y - 74, Getter(db, 'hideInRaid'), Setter(db, 'hideInRaid'))
	Label(parent, '|cff999999Raids of 6 or more never show party frames. Hide in any raid: a raid of 1 to 5 uses the raid cells too.|r', x, y - 104, 'GameFontHighlightSmall', 270)
end

-- Boss frames: how the five stack.
function BossTab(parent, scope, db)
	local ns = UF()
	Label(parent, 'Boss frames  |cff999999in boss encounters|r', 16, -10)
	Slider(parent, 'Frame spacing', 16, -30, ns.Limits.partySpacing, 1, Getter(db, 'spacing'), Setter(db, 'spacing'))
	Dropdown(parent, 'Grow', 16, -78, GROWTH, Getter(db, 'growth'), function(value)
		db.growth = value
		-- Anchor on the side the frames grow from, so the first one stays put.
		ns.SetAnchor('boss', value == 'UP' and 'BOTTOMLEFT' or 'TOPLEFT')
		Apply()
		Reload(parent)
	end)
	Label(parent, '|cff999999Unlock frames to see five samples. A fight can have more: a frame is made for each boss. Auras: buffs the boss cast on itself, and my debuffs.|r', 16, -134, 'GameFontHighlightSmall', 270)
end

-- The texts' outline (each frame's own, like the font size).
local OUTLINES = {
	{ 'none', 'None' }, { 'outline', 'Outline (default)' }, { 'thick', 'Thick outline' }, { 'mono', 'Monochrome outline' },
}

-- Health and resource bars: one column. The font, its size and outline and the bar texture; then the health
-- text, the name length and the heal bars (the group cells have their own few).
local function UnitBarsTab(parent, scope, db)
	local ns = UF()
	local cells = scope:Only('raid') or scope:Only('party')
	local x, y = 16, -8
	-- On a frame's own page the font and the texture only count once "Use own" is ticked. On the Unit Frames
	-- page there is no checkbox: they are the settings for every frame (the same as Media > Fonts & Textures),
	-- except the frames that have "Use own" ticked on their own page.
	local single = scope.single
	local target = single and db or ns.db
	-- A font change reaches the group cells through their layout (their texts are placed again, with the new sizes).
	local function ApplyFonts()
		ns.ApplyMedia()
		if cells then
			ns.PlaceAllTexts()
		end
	end
	local function ApplyIfOwn()
		if not single or db.mediaOverride then
			ApplyFonts()
		end
	end
	if single then
		local ownMedia = Check(parent, 'Use own font and bar texture for this frame', x, y, Getter(db, 'mediaOverride'), function(value)
			db.mediaOverride = value
			ns.ApplyMedia()
		end)
		Tip(ownMedia, 'Unticked: Media > Fonts & Textures is used.')
		y = y - 46
	else
		Label(parent, 'For all frames, except those that\nhave their own font and texture ticked.', x + 4, y - 4, 'GameFontDisableSmall')
		y = y - 58
	end
	-- The two settings the tick is about: the font and the bar texture.
	local fontPick = Dropdown(parent, 'Font', x, y, MediaChoices('font'), Getter(target, 'font'), function(value)
		target.font = value
		ApplyIfOwn()
	end)
	y = y - 52
	local texturePick = Dropdown(parent, 'Bar texture', x, y, MediaChoices('statusbar'), Getter(target, 'barTexture'), function(value)
		target.barTexture = value
		ApplyIfOwn()
	end)
	y = y - 52
	if single then
		EnableWhen(function()
			return db.mediaOverride
		end, fontPick, texturePick)
	end
	-- Under these: the settings that are always this frame's own.
	y = y - 26
	-- (a frame's own page has these on the tab of each text, on the right: Name, Health, Resource, Special)
	local textTabs = single and not scope.global
	if not textTabs then
		Slider(parent, scope:Main() and 'Font size  |cff999999(cast bar text is 2 smaller)|r' or 'Font size', x, y,
			ns.Limits.fontSize, 1, Getter(db, 'fontSize'), function(value)
				db.fontSize = value
				ApplyFonts()
			end)
		y = y - 46
		Dropdown(parent, 'Font outline', x, y, OUTLINES, Getter(db, 'fontOutline'), function(value)
			db.fontOutline = value
			ApplyFonts()
		end)
		y = y - 52
	end
	if cells then
		-- (Health %, the font size and the outline are on the Name and Health tabs, on the right)
		Section(parent, 'Heal bars', x, y)
		Check(parent, 'Incoming heals', x, y - 22, Getter(db, 'healPrediction'), PredictionSetter(db, 'healPrediction'))
		Check(parent, 'Absorb shields', x, y - 48, Getter(db, 'absorbs'), PredictionSetter(db, 'absorbs'))
		Check(parent, 'Highlight the target', x, y - 76, Getter(db, 'highlight'), function(value)
			db.highlight = value
			Refresh()
		end)
		Slider(parent, 'Out of range opacity', x, y - 114, UF().Limits.rangeAlpha, 0.05, Getter(db, 'rangeAlpha'),
			Setter(db, 'rangeAlpha'), true)
	elseif scope:All(NotRaid) then
		if not textTabs then
			Dropdown(parent, 'Health text', x, y, HEALTH_FORMATS, Getter(db, 'healthFormat'), function(value)
				db.healthFormat = value
				UF().RefreshTexts()
			end)
			y = y - 52
			Slider(parent, 'Name length  |cff999999(0 = whole name)|r', x, y, UF().Limits.nameLength, 1,
				Getter(db, 'nameLength'), function(value)
					db.nameLength = value
					UF().RefreshTexts()
				end)
			y = y - 46
		end
		Section(parent, 'Heal bars', x, y)
		Check(parent, 'Incoming heals', x, y - 22, Getter(db, 'healPrediction'), PredictionSetter(db, 'healPrediction'))
		Check(parent, 'Absorb shields', x, y - 48, Getter(db, 'absorbs'), PredictionSetter(db, 'absorbs'))
		if scope:Only('player') then
			Check(parent, 'Tint the health bar for debuffs I can dispel', x, y - 76, Getter(db, 'dispelOverlay'), function(value)
				db.dispelOverlay = value
				UF().RefreshDispel()
			end)
		end
	end
	-- Where the texts stand: tabs on the right, for a frame's own page (not the cells, not the Unit Frames page).
	if single and not scope.global then
		TextPlacementTabs(parent, scope, db)
	end
end

-- Where one of a frame's texts stands: a place of its bar (top left ... bottom right) and an offset from it.
-- `key` is the text (name / health / power / special) in the frame's `textPos`.
local TEXT_NAMES = { name = 'Name', health = 'Health text', power = 'Resource text', special = 'Special resource text' }
-- What a text can be anchored to: a part of the same frame. Each text's own default one says "(default)".
local TEXT_ANCHORS = {
	{ 'header', 'The header' }, { 'health', 'The health bar' },
	{ 'power', 'The resource bar' }, { 'special', 'The special resource bar' }, { 'frame', 'The whole frame' },
}
-- The group cells have no header: their texts hang from the health fill, the power strip or the whole cell.
local CELL_TEXT_ANCHORS = { { 'health', 'The health fill' }, { 'power', 'The power strip' }, { 'frame', 'The whole cell' } }
local function TextPlaceTab(key)
	return function(parent, scope, db)
		local ns = UF()
		local cells = scope:Only('raid') or scope:Only('party')
		local function Defaults()
			return cells and ns.CellTextPos() or ns.TextPos()
		end
		local function Cfg()
			db.textPos = db.textPos or Defaults()
			db.textPos[key] = db.textPos[key] or Defaults()[key]
			return db.textPos[key]
		end
		local function Changed()
			ns.PlaceAllTexts()
		end
		-- (only the Player has a special resource bar)
		local defaultAnchor = Defaults()[key].anchor
		local anchors = {}
		for _, choice in ipairs(cells and CELL_TEXT_ANCHORS or TEXT_ANCHORS) do
			if choice[1] ~= 'special' or scope:Only('player') then
				anchors[#anchors + 1] = { choice[1], choice[2] .. (choice[1] == defaultAnchor and ' (default)' or '') }
			end
		end
		Dropdown(parent, TEXT_NAMES[key] .. ' anchored to', 16, -8, anchors, function()
			local anchor = Cfg().anchor
			return (anchor == nil or anchor == 'own') and defaultAnchor or anchor
		end, function(value)
			Cfg().anchor = value
			Changed()
		end)
		Dropdown(parent, 'Point  |cff999999(of what it is anchored to)|r', 16, -60, POINTS, function()
			return Cfg().point
		end, function(value)
			Cfg().point = value
			Changed()
		end)
		Slider(parent, 'X offset  |cff999999(px, + = right)|r', 16, -114, { -200, 200 }, 1, function()
			return Cfg().x
		end, function(value)
			Cfg().x = value
			Changed()
		end)
		Slider(parent, 'Y offset  |cff999999(px, + = up)|r', 16, -160, { -100, 100 }, 1, function()
			return Cfg().y
		end, function(value)
			Cfg().y = value
			Changed()
		end)
		Button(parent, 'Back to the default place', 16, -212, function()
			local default = Defaults()[key]
			local cfg = Cfg()
			cfg.anchor, cfg.point, cfg.x, cfg.y = default.anchor, default.point, default.x, default.y
			Changed()
			Reload(parent)
		end)
		Label(parent, '|cff999999The text is held between the two sides of what it is\nanchored to. The offset moves it from the place you chose.|r', 20, -248, 'GameFontHighlightSmall')
		-- The look and the content of this text. Its own size and outline: unset, they are the frame's.
		Rule(parent, 16, -292, 262)
		Label(parent, TEXT_NAMES[key], 16, -302, 'GameFontNormal')
		local function Own()
			db.textFont = db.textFont or {}
			db.textFont[key] = db.textFont[key] or {}
			return db.textFont[key]
		end
		local function ApplyText()
			ns.ApplyMedia()
			if cells then
				ns.PlaceAllTexts() -- (a cell's texts are sized when they are placed)
			end
		end
		Slider(parent, 'Font size', 16, -326, ns.Limits.fontSize, 1, function()
			return (db.textFont and db.textFont[key] and db.textFont[key].size) or (cells and key == 'health' and db.healthFontSize) or db.fontSize
		end, function(value)
			Own().size = value
			ApplyText()
		end)
		Dropdown(parent, 'Font outline', 16, -372, OUTLINES, function()
			return (db.textFont and db.textFont[key] and db.textFont[key].outline) or db.fontOutline
		end, function(value)
			Own().outline = value
			ApplyText()
		end)
		if cells then
			if key == 'health' then
				Check(parent, 'Show the health percent', 16, -424, Getter(db, 'healthText'), function(value)
					db.healthText = value
					Apply()
				end)
			end
		elseif key == 'name' then
			Slider(parent, 'Name length  |cff999999(0 = whole name)|r', 16, -424, ns.Limits.nameLength, 1, Getter(db, 'nameLength'), function(value)
				db.nameLength = value
				ns.RefreshTexts()
			end)
		elseif key == 'health' then
			Dropdown(parent, 'Health text', 16, -424, HEALTH_FORMATS, Getter(db, 'healthFormat'), function(value)
				db.healthFormat = value
				ns.RefreshTexts()
			end)
		elseif key == 'power' then
			Dropdown(parent, 'Resource text', 16, -424, POWER_FORMATS, Getter(db, 'powerFormat'), function(value)
				db.powerFormat = value
				ns.RefreshTexts()
			end)
		elseif key == 'special' then
			Dropdown(parent, 'Special resource text', 16, -424, POWER_FORMATS, Getter(db, 'specialFormat'), function(value)
				db.specialFormat = value
				ns.RefreshTexts()
			end)
		end
	end
end

-- The row of tabs for the texts of a frame, in the right half of the Health and resource bars tab.
function TextPlacementTabs(parent, scope, db)
	local info = UF().UnitInfo[scope.single]
	local tabs = { { 'Name', TextPlaceTab('name'), 76 } }
	if scope:Only('raid') or scope:Only('party') then -- (a cell has only the name and the health percent)
		tabs[#tabs + 1] = { 'Health', TextPlaceTab('health'), 76 }
	elseif info and not info.parent then -- (Pet and Target of Target have no numbers)
		tabs[#tabs + 1] = { 'Health', TextPlaceTab('health'), 76 }
		tabs[#tabs + 1] = { 'Resource', TextPlaceTab('power'), 76 }
	end
	if scope:Only('player') then
		tabs[#tabs + 1] = { 'Special', TextPlaceTab('special'), 76 }
	end
	local box = CreateFrame('Frame', nil, parent)
	box:SetPoint('TOPLEFT', 298, 0) -- (the heading, then the tabs under it, in the right half: clear of the page's own tabs)
	box:SetPoint('BOTTOMRIGHT')
	Label(box, 'Texts: where they stand', 16, -10, 'GameFontNormal')
	ns.Tabs(box, tabs, scope, db)
end

local DETACH_ANCHORS = {
	{ 'BOTTOM', 'Below the bars' }, { 'TOP', 'Above the bars' }, { 'LEFT', 'Left of the bars' }, { 'RIGHT', 'Right of the bars' },
	{ 'TOPLEFT', 'Top left corner' }, { 'TOPRIGHT', 'Top right corner' },
	{ 'BOTTOMLEFT', 'Bottom left corner' }, { 'BOTTOMRIGHT', 'Bottom right corner' },
	{ 'CENTER', 'On the bars (centre)' }, { 'SCREEN', 'Screen centre' },
}

local function UnitWidgetTab(parent, scope, db)
	parent.apakColumnRule = true -- (its dividers are placed by hand: some rows run across the whole page)
	local L = UF().Limits
	local rows = {}
	-- Frames with a portrait and bars (Pet and Target of Target too), not the group cells.
	local boxes = (scope:Main() or scope:All(Boxed)) and not scope:Only('party')
	if boxes then
		rows[#rows + 1] = { 'Power bar height', 'powerHeight', L.powerHeight }
		rows[#rows + 1] = { 'Room around the bars  |cff999999(and between them)|r', 'barGap', L.barGap }
		rows[#rows + 1] = { 'Corner radius  |cff999999(panel and bars)|r', 'cornerRadius', L.cornerRadius }
		if scope:Only('player') then
			rows[#rows + 1] = { 'Combo points height', 'comboHeight', L.comboHeight }
			rows[#rows + 1] = { 'Special bar height', 'specialHeight', L.specialHeight }
		end
	end
	if scope:Only('raid') or scope:Only('party') then
		rows[#rows + 1] = { 'Power bar height  |cff999999(0 = none)|r', 'powerHeight', L.raidPower }
		rows[#rows + 1] = { 'Corner radius  |cff999999(the cell corners)|r', 'cornerRadius', L.cornerRadius }
	end
	if scope:Only('party') then
		rows[#rows + 1] = { 'Party background  |cff999999(px, how far it reaches beyond the cells; 0 = none)|r', 'backSize', L.partyBack }
	end
	-- Three steps for the cells' power strip: everyone's (nothing ticked) -> only the healers' mana -> none. The
	-- first tick narrows it to the healers; "No resources" then takes theirs away too. (Stored as `noPower`:
	-- the strip is not for everyone, and `healerMana`: ...but the healers keep it.)
	if scope:Only('raid') or scope:Only('party') then
		local none = Group(parent, function()
			return db.noPower
		end)
		Divider(parent, -8, -70)
		Check(parent, "Show only healers' mana", 300, -10, Getter(db, 'noPower'), function(value)
			db.noPower = value
			db.healerMana = value -- (on: the healers only; off: everyone's again)
			none:Update()
			Apply()
		end)
		Check(none, 'No resources', 316, -40, function()
			return not db.healerMana
		end, function(value)
			db.healerMana = not value
			Apply()
		end)
	end
	for index, row in ipairs(rows) do
		-- (the cast bar's height only matters while there is a cast bar)
		local host = row[4] and Group(parent, function()
			return db.castbar
		end) or parent
		Slider(host, row[1], 16, -10 - (index - 1) * 44, row[3], 0.5, Getter(db, row[2]), Setter(db, row[2]))
	end

	-- The small class icon on the bar, used with the "Spec icons with class" portrait.
	if boxes then
		local x = 300
		-- Only with the portrait that shows the small class icon (spec icon with class).
		local icon = Group(parent, function()
			return db.portrait == 'specclass'
		end)
		Divider(icon, -8, -180)
		Label(icon, 'Class icon  |cff999999next to the spec icon|r', x, -10)
		Slider(icon, 'Scale', x, -30, L.classIconScale, 0.01, Getter(db, 'classIconScale'), Setter(db, 'classIconScale'), true)
		Slider(icon, 'X offset  |cff999999(px, + = right)|r', x, -74, L.classIconOffset, 1, Getter(db, 'classIconX'), Setter(db, 'classIconX'))
		Slider(icon, 'Y offset  |cff999999(px, + = up)|r', x, -118, L.classIconOffset, 1, Getter(db, 'classIconY'), Setter(db, 'classIconY'))
		Label(icon, '|cff999999Unlock frames to see it.|r', x, -164)
	end

	-- The raid marker icon (every frame has one), under a divider.
	local nextY
	do
		local top = 10 + #rows * 44
		if boxes then
			top = math.max(top, 176) -- (the class icon group on the right)
		end
		local y = -(top + 16)
		Section(parent, 'Marker size', 16, y - 14, 560)
		Slider(parent, 'Scale', 16, y - 44, L.markerScale, 0.01, Getter(db, 'markerScale'), Setter(db, 'markerScale'), true)
		Slider(parent, 'X offset  |cff999999(px, + = right)|r', 16, y - 92, L.markerOffset, 1, Getter(db, 'markerX'), Setter(db, 'markerX'))
		Slider(parent, 'Y offset  |cff999999(px, + = up)|r', 16, y - 140, L.markerOffset, 1, Getter(db, 'markerY'), Setter(db, 'markerY'))
		Label(parent, '|cff999999The raid marker icon. Unlock frames to see it.|r', 20, y - 186, 'GameFontHighlightSmall')
		nextY = y - 206
	end

	-- Third section (Player): the combo points and the special bars can leave the stack under the bars. Where to
	-- put them is a side of the bars (or the screen's centre) and a distance from it.
	if scope:Only('player') and nextY then
		Section(parent, 'Special resource', 16, nextY - 14, 560)
		local place = Group(parent, function()
			return db.detachSpecial
		end)
		Check(parent, 'Detach special resource / combo points', 16, nextY - 38, Getter(db, 'detachSpecial'), function(value)
			db.detachSpecial = value
			place:Update()
			Apply()
		end)
		Divider(place, nextY - 62, nextY - 142)
		local detachPick = Dropdown(place, 'Side', 16, nextY - 70, DETACH_ANCHORS, Getter(db, 'detachAnchor'), Setter(db, 'detachAnchor'))
		Slider(place, 'X offset  |cff999999(px, + = right)|r', 300, nextY - 62, L.detachOffset, 1, Getter(db, 'detachX'), Setter(db, 'detachX'))
		Slider(place, 'Y offset  |cff999999(px, + = up)|r', 300, nextY - 106, L.detachOffset, 1, Getter(db, 'detachY'), Setter(db, 'detachY'))
		Tip(detachPick, 'The side of the bars it sits on (it stays outside them), or the centre of the screen.')
	end
end

-- Raid cells: each layout (1-30, 31+) has its own values, the mockup's by default.
local DEBUFF_CHOICES = {
	{ 'dispel', 'Ones I can dispel + encounter debuffs (default)' },
	{ 'all', 'All debuffs' },
}

-- Where the auras of a group cell stand: the same choices as on the other frames ("Where they go"), with two more
-- sides inside the cell (the mockup's look: buffs inside at the top, debuffs inside at the bottom).
local CELL_AURA_SIDES = {
	{ 'INSIDE_TOP', 'Inside, at the top' }, { 'INSIDE_BOTTOM', 'Inside, at the bottom' },
	{ 'TOP', 'Above the cell' }, { 'BOTTOM', 'Below the cell' }, { 'LEFT', 'Left of the cell' }, { 'RIGHT', 'Right of the cell' },
}
local CELL_GROW_X = { { 'RIGHT', 'Left to right' }, { 'LEFT', 'Right to left' } }
local CELL_GROW_Y = { { 'UP', 'Bottom to top' }, { 'DOWN', 'Top to bottom' } }
local function CellAuraPlaces(parent, scope, db)
	local L = UF().Limits
	for _, group in ipairs({
		{ 'Debuffs', 'debuff', 16, 'The buffs', 'INSIDE_BOTTOM' },
		{ 'Buffs', 'buff', 300, 'The debuffs', 'INSIDE_TOP' },
	}) do
		local title, prefix, x, other, defaultSide = group[1], group[2], group[3], group[4], group[5]
		local otherKey = prefix == 'buff' and 'debuffs' or 'buffs'
		local sides = {}
		for _, side in ipairs(CELL_AURA_SIDES) do
			sides[#sides + 1] = { side[1], side[2] .. (side[1] == defaultSide and ' (default)' or '') }
		end
		Label(parent, title, x, -8)
		Dropdown(parent, 'Anchored to', x, -30, { { 'frame', 'The cell' }, { otherKey, other } },
			Getter(db, prefix .. 'Anchor'), Setter(db, prefix .. 'Anchor'))
		Dropdown(parent, 'Side', x, -80, sides, Getter(db, prefix .. 'Side'), Setter(db, prefix .. 'Side'))
		Dropdown(parent, 'Icons run', x, -130, CELL_GROW_X, Getter(db, prefix .. 'GrowX'), Setter(db, prefix .. 'GrowX'))
		Dropdown(parent, 'Lines stack', x, -180, CELL_GROW_Y, Getter(db, prefix .. 'GrowY'), Setter(db, prefix .. 'GrowY'))
		Slider(parent, 'Distance  |cff999999(px)|r', x, -230, L.auraGap, 1, Getter(db, prefix .. 'Gap'), Setter(db, prefix .. 'Gap'))
	end
end

local function RaidAuraTab(parent, scope, db)
	local L = UF().Limits
	-- Left: the debuffs. Right: the buffs. Under them: where they go.
	Label(parent, 'Debuffs', 16, -8)
	Check(parent, 'Show debuffs', 16, -30, Getter(db, 'debuffs'), Setter(db, 'debuffs'))
	Dropdown(parent, 'Which debuffs', 16, -64, DEBUFF_CHOICES, Getter(db, 'raidDebuffs'), Setter(db, 'raidDebuffs'))
	Slider(parent, 'How many', 16, -114, L.raidAuraCount, 1, Getter(db, 'debuffCount'), Setter(db, 'debuffCount'))
	Slider(parent, 'Size', 16, -158, L.raidAuraSize, 0.5, Getter(db, 'debuffSize'), Setter(db, 'debuffSize'))
	Slider(parent, 'Icons per line  |cff999999(0: one row)|r', 16, -202, { 0, 12 }, 1, Getter(db, 'debuffPerLine'), Setter(db, 'debuffPerLine'))

	local x = 300
	Label(parent, 'Buffs', x, -8)
	Check(parent, 'Show buffs', x, -30, Getter(db, 'buffs'), Setter(db, 'buffs'))
	Check(parent, 'My buffs (cast by me)', x, -56, Getter(db, 'buffsMine'), Setter(db, 'buffsMine'))
	Check(parent, 'Its own buffs (cast on itself)', x, -82, Getter(db, 'buffsOwn'), Setter(db, 'buffsOwn'))
	Label(parent, '|cff999999None ticked: all buffs. Both: both kinds.|r', x + 4, -106, 'GameFontHighlightSmall')
	Slider(parent, 'How many', x, -126, L.raidAuraCount, 1, Getter(db, 'buffCount'), Setter(db, 'buffCount'))
	Slider(parent, 'Size', x, -170, L.raidAuraSize, 0.5, Getter(db, 'buffSize'), Setter(db, 'buffSize'))
	Slider(parent, 'Icons per line  |cff999999(0: one row)|r', x, -214, { 0, 12 }, 1, Getter(db, 'buffPerLine'), Setter(db, 'buffPerLine'))

	-- One distance from the edges for both groups: it counts for the sides inside the cell.
	Section(parent, 'Both groups, inside the cell', 16, -264, 560)
	Slider(parent, 'Distance from the sides  |cff999999(px)|r', 16, -290, L.auraOffset, 0.5,
		Getter(db, 'auraOffsetX'), Setter(db, 'auraOffsetX'))
	Slider(parent, 'Distance from top / bottom  |cff999999(px)|r', x, -290, L.auraOffset, 0.5,
		Getter(db, 'auraOffsetY'), Setter(db, 'auraOffsetY'))
	parent.apakColumnRule = ns.Divider(parent, -4, -254) -- (by hand: it stops above the part below)

	Section(parent, 'Where they go', 16, -344, 560)
	local places = CreateFrame('Frame', nil, parent)
	places:SetPoint('TOPLEFT', 0, -366)
	places:SetPoint('BOTTOMRIGHT')
	CellAuraPlaces(places, scope, db)
	ns.Divider(places, -4, -266)
end
local function UnitAuraTab(parent, scope, db)
	if scope:Only('raid') or scope:Only('party') then
		return RaidAuraTab(parent, scope, db)
	end
	local L = UF().Limits
	local boss = scope:Only('boss')
	-- How a group's icons are counted depends on where it sits (set in the section below):
	-- above or below, it fills a width (N per line, M lines); beside the frame, a height
	-- (N per column, M columns). The tab re-reads this each time it is shown.
	local function Side(prefix)
		local side = db[prefix .. 'Side']
		return (side == 'LEFT' or side == 'RIGHT') and 'column' or 'line'
	end
	-- The groups of sliders (lines or columns): the "Side" dropdown below changes which one shows, at once.
	local groups = {}
	local function RefreshGroups()
		for _, group in ipairs(groups) do
			group:Update()
		end
	end
	local function GroupColumn(x, prefix, title, flag, noun)
		Label(parent, title, x, -8)
		Check(parent, 'Show ' .. noun, x, -42, Getter(db, flag), Setter(db, flag), true)
		local lines = Group(parent, function()
			return Side(prefix) == 'line'
		end)
		groups[#groups + 1] = lines
		Label(lines, '|cff999999Size follows the frame width|r', x, -24)
		Slider(lines, title .. ' per line', x, -72, L.auraPerLine, 1, Getter(db, prefix .. 'sPerLine'), Setter(db, prefix .. 'sPerLine'))
		Slider(lines, 'Lines', x, -116, L.auraLines, 1, Getter(db, prefix .. 'Lines'), Setter(db, prefix .. 'Lines'))
		local columns = Group(parent, function()
			return Side(prefix) == 'column'
		end)
		groups[#groups + 1] = columns
		Label(columns, '|cff999999Size follows the frame height|r', x, -24)
		Slider(columns, title .. ' per column', x, -72, L.auraPerColumn, 1, Getter(db, prefix .. 'sPerColumn'), Setter(db, prefix .. 'sPerColumn'))
		Slider(columns, 'Columns', x, -116, L.auraColumns, 1, Getter(db, prefix .. 'Columns'), Setter(db, prefix .. 'Columns'))
		Slider(parent, 'Icon spacing', x, -160, L.auraSpacing, 0.1, Getter(db, prefix .. 'Spacing'), Setter(db, prefix .. 'Spacing'))
		Slider(parent, 'Distance  |cff999999(px, to what it is anchored to)|r', x, -204, L.auraGap, 1, Getter(db, prefix .. 'Gap'), Setter(db, prefix .. 'Gap'))
		if boss then
			-- A limit on how big the icons grow, whatever the frame's height (0: the frame's height decides, as before).
			local key = prefix .. 'MaxSize'
			Slider(parent, 'Max height  |cff999999(px; 0: follows the frame height)|r', x, -248, L.auraMaxSize, 1, function()
				return db[key] or 0
			end, Setter(db, key))
		end
	end
	-- Left: debuffs. Right: buffs. (Where they sit: the section at the bottom of this tab.)
	local below = boss and 44 or 0 -- (the boss frames have the extra slider above)
	GroupColumn(16, 'debuff', 'Debuffs', 'debuffs', 'debuffs')
	Check(parent, 'Only my debuffs', 16, -248 - below, Getter(db, 'onlyMyDebuffs'), Setter(db, 'onlyMyDebuffs'))
	GroupColumn(300, 'buff', 'Buffs', 'buffs', 'buffs')
	Check(parent, 'Its own buffs (cast on itself)', 300, -248 - below, Getter(db, 'buffsOwn'), Setter(db, 'buffsOwn'))
	Check(parent, 'My buffs (cast by me)', 300, -274 - below, Getter(db, 'buffsMine'), Setter(db, 'buffsMine'))
	Label(parent, '|cff999999None ticked: all buffs. Both: both kinds.|r', 300, -304 - below)
	-- Where they go: a section of this tab (it was a tab of its own, almost the same name).
	Label(parent, 'Where they go', 16, -338 - below, 'GameFontNormalLarge')
	local places = CreateFrame('Frame', nil, parent)
	places:SetPoint('TOPLEFT', 0, -362 - below)
	places:SetPoint('BOTTOMRIGHT')
	AuraPlacesTab(places, scope, db, RefreshGroups)
end

-- Where the buffs and debuffs sit (Frames 22): on a side of the frame, or on a side of the other
-- group; how their icons and lines grow. A group placed on the other one takes the frame's side
-- while the other has no icons ("relative position rule").
local AURA_SIDES = { { 'TOP', 'Above' }, { 'BOTTOM', 'Below' }, { 'LEFT', 'Left of it' }, { 'RIGHT', 'Right of it' } }
local AURA_GROW_X = { { 'RIGHT', 'Left to right' }, { 'LEFT', 'Right to left' } }
local AURA_GROW_Y = { { 'UP', 'Bottom to top' }, { 'DOWN', 'Top to bottom' } }

function AuraPlacesTab(parent, scope, db, onSide)
	if not scope:All(function(_, info) return not info.cell and not info.raid end) then
		Label(parent, 'Party and Raid cells have fixed places for their auras.', 16, -14, 'GameFontHighlight')
		return
	end
	for _, group in ipairs({
		{ 'Debuffs', 'debuff', 16, 'The buffs' },
		{ 'Buffs', 'buff', 300, 'The debuffs' },
	}) do
		local title, prefix, x, other = group[1], group[2], group[3], group[4]
		local otherKey = prefix == 'buff' and 'debuffs' or 'buffs'
		Label(parent, title, x, -8)
		local placedOn = Dropdown(parent, 'Anchored to', x, -30, { { 'frame', 'The frame' }, { otherKey, other } },
			Getter(db, prefix .. 'Anchor'), Setter(db, prefix .. 'Anchor'))
		Tip(placedOn, 'Anchored to the other group: when that one has no icons, it takes the frame\'s side.')
		local setSide = Setter(db, prefix .. 'Side')
		Dropdown(parent, 'Side', x, -80, AURA_SIDES, Getter(db, prefix .. 'Side'), function(value)
			setSide(value)
			if onSide then
				onSide() -- (Above / Below count in lines, Left / Right in columns: the sliders above follow)
			end
		end)
		Dropdown(parent, 'Icons run', x, -130, AURA_GROW_X, Getter(db, prefix .. 'GrowX'), Setter(db, prefix .. 'GrowX'))
		Dropdown(parent, 'Lines stack', x, -180, AURA_GROW_Y, Getter(db, prefix .. 'GrowY'), Setter(db, prefix .. 'GrowY'))
	end
end

-- The cast bar: shown, its icon, and where it sits: free on the screen (its own scale and width,
-- dragged while unlocked) or attached to the frame (under it, following its width and scale).
local ICON_SIDES = { { 'LEFT', 'Left (default)' }, { 'RIGHT', 'Right' } }
local function CastTab(parent, scope, db)
	local ns = UF()
	if not scope:All(function(_, info) return not info.cell and not info.raid end) then
		Label(parent, 'Party and Raid cells have no cast bar.', 16, -14, 'GameFontHighlight')
		return
	end
	-- Every cast bar has the same settings, one column. Only Player, Target and Focus can come off their frame
	-- ("attach"); then they also have a scale and a width of their own.
	local x, y = 16, -10
	Check(parent, 'Show the cast bar', x, y, Getter(db, 'castbar'), function(value)
		db.castbar = value
	end, true)
	y = y - 26
	local shown = Group(parent, function()
		return db.castbar
	end)
	local castIcon = Check(shown, 'Spell icon', x, y, Getter(db, 'castIcon'), Setter(db, 'castIcon'))
	y = y - 26
	local iconSide = Dropdown(shown, 'Spell icon position', x, y, ICON_SIDES, function()
		return db.castIconSide or 'LEFT'
	end, function(value)
		db.castIconSide = value
		Apply()
	end)
	EnableWhen(function()
		return db.castIcon
	end, iconSide)
	y = y - 52
	local free, place
	local attachable = scope:Only('player', 'target', 'focus')
	if attachable then
		Check(shown, 'Attach to the frame', x, y, Getter(db, 'castAttach'), function(value)
			db.castAttach = value
			free:Update()
			place:Update()
			Apply()
		end)
		y = y - 26
	end
	Slider(shown, 'Height', x, y, scope:Range(CastRange), 0.5, Getter(db, 'castHeight'), Setter(db, 'castHeight'))
	y = y - 46
	Check(shown, 'Show spell name', x, y, Getter(db, 'castName'), Setter(db, 'castName'))
	y = y - 26
	Check(shown, 'Show cast time', x, y, Getter(db, 'castTime'), Setter(db, 'castTime'))
	y = y - 26
	if scope:Only('player') then
		Check(shown, 'Latency overlay  |cff999999(the lag at the end of the bar)|r', x, y,
			Getter(db, 'castLatency'), Setter(db, 'castLatency'))
		y = y - 26
	end
	Label(shown, '|cff999999The colours: Media > Colours > Cast bar.|r', x + 4, y - 2, 'GameFontHighlightSmall')
	y = y - 28
	if attachable then
		-- Only a cast bar that is not attached has its own scale, width and place.
		free = Group(shown, function()
			return not db.castAttach
		end)
		Slider(free, 'Scale', x, y, ns.Limits.castScale, 0.01, Getter(db, 'castScale'), Setter(db, 'castScale'), true)
		y = y - 46
		Slider(free, 'Width', x, y, ns.Limits.castWidth, 1, Getter(db, 'castWidth'), Setter(db, 'castWidth'))
		y = y - 46
		Button(free, 'Reset position', x, y, function()
			ns.ResetCastPosition(scope.keys)
		end)
		Label(free, '|cff999999Unlock frames, then drag the cast bar, or set its place on the right.|r', x + 4, y - 30, 'GameFontHighlightSmall')
		-- On the right: its place on the screen (the same place as dragging it), only while it is not attached.
		place = Group(shown, function()
			return not db.castAttach
		end)
		local function Point()
			return db.castPoint or { 'CENTER', 'UIParent', 'CENTER', 0, -300 }
		end
		local function SetOffset(index)
			return function(value)
				local p = Point()
				local new = { p[1], 'UIParent', p[3], p[4], p[5] }
				new[index] = value
				db.castPoint = new
				Apply()
			end
		end
		Label(place, 'Place on the screen', 300, -10, 'GameFontNormal')
		Dropdown(place, 'Screen point', 300, -36, POINTS, function()
			return Point()[3]
		end, function(value)
			ns.SetCastAnchor(scope.keys, value)
		end)
		Slider(place, 'X offset  |cff999999(px, + = right)|r', 300, -92, ns.Limits.castOffset, 1, function()
			return Point()[4]
		end, SetOffset(4))
		Slider(place, 'Y offset  |cff999999(px, + = up)|r', 300, -148, ns.Limits.castOffset, 1, function()
			return Point()[5]
		end, SetOffset(5))
	end
end

-- The tabs of every frame's page, in order (as in SuF).
ns.UnitTabs = {
	{ 'General', UnitGeneralTab },
	{ 'Frame', UnitFrameTab },
	{ 'Health and resource bars', UnitBarsTab, 160 },
	{ 'Widgets', UnitWidgetTab },
	{ 'Auras', UnitAuraTab },
}

-- The pages of single frames and All frames add this one (not Party and Raid: they have no cast bar).
ns.CastTab = { 'Cast bar', CastTab }

--- The tabs that have something to show for these frames (`scope`): no empty ones. Widgets only has
-- settings for the main frames and for the Party / Raid cells; the cast bar only for frames that have one.
-- `withFrame` = false leaves out the Frame tab (size and scale belong to each frame's own page).
function ns.TabsFor(scope, withFrame)
	local tabs = {}
	for _, tab in ipairs(ns.UnitTabs) do
		local merged = withFrame ~= false and not scope:Only('raid')
		local skip = (tab[1] == 'Frame' and (withFrame == false or merged))
			or (tab[1] == 'Auras' and scope.global) -- (auras are set on each frame's own page only)
			or (tab[1] == 'Widgets' and not (scope:Main() or scope:All(Boxed) or scope:Only('party') or scope:Only('raid')))
		if not skip then
			if merged and tab[1] == 'General' then
				tab = { 'Frame', UnitMergedTab } -- (the General tab joins the Frame tab: two columns)
			end
			tabs[#tabs + 1] = tab
		end
	end
	if scope:All(function(_, info) return not info.cell and not info.raid end) then
		tabs[#tabs + 1] = ns.CastTab
	end
	return tabs
end

-- Extra tab for group frames, after the shared ones. (The raid's group
-- settings are on its General tab.)
ns.GroupTab = {} -- (the party's settings are its General tab now)
