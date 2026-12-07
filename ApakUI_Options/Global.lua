--[[ Global (as in SuF): tick several frames and change them together.
The tabs are the same ones as on each frame's page (UnitTabs.lua), showing
only what every ticked frame has. Position and the Party tab stay on each
frame's own page.
--]]

local _, ns = ...
local UF, Label, Check, Heading, Tabs = ns.UF, ns.Label, ns.Check, ns.Heading, ns.Tabs

-- The boss frames are bars only: a portrait chosen for many frames never goes into theirs.
local PORTRAIT = { portrait = true, portraitSet = true, portraitShape = true, portraitBefore = true, npcPortrait = true }

-- A stand-in for one frame's settings: reads from the first of `keys` and
-- writes to all of them. A table inside (e.g. the custom colour) gets a
-- stand-in of its own, so changing it also reaches every frame.
local function Proxy(units, keys, path)
	path = path or {}
	local function Resolve(key)
		local settings = units[key]
		for _, field in ipairs(path) do
			settings = settings and settings[field]
		end
		return settings
	end
	return setmetatable({}, {
		__index = function(_, field)
			local first = Resolve(keys[1])
			local value = first and first[field]
			if type(value) == 'table' then
				local inner = { unpack(path) }
				inner[#inner + 1] = field
				return Proxy(units, keys, inner)
			end
			for index = 2, #keys do
				local other = Resolve(keys[index])
				local info = UF().UnitInfo[keys[index]]
				local skip = info and #path == 0 and ((info.boss and PORTRAIT[field]) or (info.parent and field == 'scale'))
				if other and not skip and other[field] ~= value then
					ns.differs = true
				end
			end
			return value
		end,
		__newindex = function(_, field, value)
			for _, key in ipairs(keys) do
				local settings = Resolve(key)
				local info = UF().UnitInfo[key]
				if settings and not (info and info.boss and #path == 0 and PORTRAIT[field]) then
					-- Pet and ToT are the main frame drawn smaller: a scale set for everyone
					-- keeps their usual proportion (0.449) instead of making them as big.
					local set = value
					if field == 'scale' and #path == 0 and type(value) == 'number' and info and info.parent then
						local defaults = UF().Defaults.units
						set = math.max(0.1, value * defaults[key].scale / defaults.player.scale)
					end
					settings[field] = set
				end
			end
		end,
	})
end
ns.Proxy = Proxy

local function GlobalPage(parent)
	Heading(parent, 'All unit frames: change several at once')
	if not (UF() and UF().db) then
		return
	end
	local units = UF().db.units
	-- Raid cells have their own sizes and auras: they are set on their own page.
	local list = {}
	for _, info in ipairs(UF().UnitInfo) do
		if not info.raid then
			list[#list + 1] = info
		end
	end
	local ticked = {} -- key = true (all of them to start with)
	for _, info in ipairs(list) do
		ticked[info.key] = true
	end
	local checks = {}
	-- The tabs are built once per combination of ticked frames (e.g.
	-- "player,target"), the first time it is ticked, then reused.
	local sets = {}
	local empty = Label(parent, '|cff999999Tick one or more frames above.|r', 16, -96, 'GameFontHighlight')

	local function Show()
		local keys = {}
		for _, info in ipairs(list) do
			if ticked[info.key] then
				keys[#keys + 1] = info.key
			end
		end
		local id = table.concat(keys, ',')
		if #keys > 0 and not sets[id] then
			local frame = CreateFrame('Frame', nil, parent)
			frame:SetPoint('TOPLEFT', 0, -72)
			frame:SetPoint('BOTTOMRIGHT')
			-- (no "Frame" tab here: size and scale belong to each frame's own page; changing them for every frame at
			-- once is too easy to do by accident. Tabs with nothing to show for these frames are left out.)
			local scope = ns.Scope(keys)
			scope.global = true -- (the General tab then also has the settings for every frame)
			Tabs(frame, ns.TabsFor(scope, false), scope, Proxy(units, keys))
			sets[id] = frame
		end
		for setId, frame in pairs(sets) do
			frame:SetShown(setId == id)
		end
		empty:SetShown(#keys == 0)
		for _, check in ipairs(checks) do
			check:SetChecked(ticked[check.key] or false)
		end
	end

	local x = 16
	for _, info in ipairs(list) do
		local check = Check(parent, info.label, x, -40, function()
			return ticked[info.key] or false
		end, function(value)
			if IsShiftKeyDown() then
				for _, other in ipairs(list) do
					ticked[other.key] = value or nil
				end
			else
				ticked[info.key] = value or nil
			end
			Show()
		end)
		check.key = info.key
		checks[#checks + 1] = check
		x = x + 40 + #info.label * 7 -- room for the checkbox and its name
	end
	Label(parent, '|cff999999A change goes into every ticked frame as it is, once: afterwards each frame keeps its own value.\nShift-click: tick or untick all. |cffff9933(differs)|r|cff999999: the ticked frames have different values; the first one\'s shows.|r', 16, -66,
		'GameFontHighlightSmall')
	Show()
end

ns.Options:AddPage('global', 'Unit Frames', GlobalPage)
