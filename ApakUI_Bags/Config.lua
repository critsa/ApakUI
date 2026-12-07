--[[ Defaults and the rules a section can have. --]]

local _, ns = ...

-- The rules: five groups, each with its sub-rules. You add sections yourself (Arrange > Add section) and give each ONE
-- rule: a whole group (one mixed box) or one sub-rule. With no section at all, everything is in Inventory.
ns.GROUPS = {
	{ key = 'core', name = 'Core Gear & Equipment', subs = {
		{ key = 'sets', name = 'Equipment Sets' }, -- (assigned on its own: one section for each set)
		{ key = 'soulbound', name = 'Soulbound Gear' },
		{ key = 'boe', name = 'BoE / BoA Gear' },
		{ key = 'transmog', name = 'Transmog' },
	} },
	{ key = 'combatutil', name = 'Combat & Utility Consumables', subs = {
		{ key = 'combat', name = 'Combat Consumables' },
		{ key = 'health', name = 'Health & Recovery' },
		{ key = 'utility', name = 'Utility & Teleportation' },
	} },
	{ key = 'progress', name = 'Progression, Currencies & Quests', subs = {
		{ key = 'quest', name = 'Quest Items' },
		{ key = 'openable', name = 'Openable & Caches' },
		{ key = 'currency', name = 'Currencies & Tokens' },
	} },
	{ key = 'crafting', name = 'Crafting & Economy', subs = {
		{ key = 'current', name = 'Current Expansion Reagents' },
		{ key = 'legacy', name = 'Legacy Reagents' },
		{ key = 'tools', name = 'Profession Tools' },
	} },
	{ key = 'cleanup', name = 'Cleanup & Junk', subs = {
		{ key = 'new', name = 'New Items' },
		{ key = 'trash', name = 'Vendor Trash & Grey Items' },
	} },
}
ns.RULES = {} -- key -> { key, name, group (the key of its group; a group has none) }
for _, group in ipairs(ns.GROUPS) do
	ns.RULES[group.key] = group
	for _, rule in ipairs(group.subs) do
		rule.group = group.key
		ns.RULES[rule.key] = rule
	end
end
-- When an item fits more than one assigned rule, the first of this list wins (a rule assigned on its own always beats a
-- rule that is only there because its group is assigned).
ns.PRIORITY = { 'new', 'trash', 'quest', 'sets', 'transmog', 'boe', 'soulbound', 'utility', 'health', 'combat', 'openable',
	'currency', 'tools', 'current', 'legacy' }

-- The corners of the slots and of the window frames: plain lines and four corner pictures (Shapes.lua, Media/Corner / Fill / Ring /
-- Bevel .tga: the same pictures as the Action Bars).
ns.Media = { Shapes = [[Interface\AddOns\ApakUI_Bags\Media\]] }
ns.FRAME_LINE = { 0.5, 0.5, 0.5 } -- the outline of a window (#808080, as the Action Bars)

ns.Defaults = {
	scale = 1,
	columns = 8,        -- slots per row inside a section
	size = 32,          -- a slot, px
	spacing = 4,        -- between slots, px
	-- the bank window has its own sizes (its sections are the ones of the bags)
	bankColumns = 8, bankSize = 32, bankSpacing = 4, bankScale = 1, bankSectionGap = 10,
	-- where the windows hang from the screen (a point of the window on the same point of the screen, then x / y)
	bags = { point = 'BOTTOMRIGHT', x = -12, y = 130 },
	bank = { point = 'TOPLEFT', x = 50, y = -50 },
	bgColor = { r = 0.02, g = 0.02, b = 0.03 }, -- the colour of the windows' background
	bgAlpha = 0.95,       -- and how solid it is (0 to 1)
	slotCornerStyle = 'radius', slotCornerSize = 3,   -- the corners of the slots: 'radius' (rounded) or 'bevel' (cut), px at a 36 px slot
	frameCornerStyle = 'radius', frameCornerSize = 3, -- the corners of the windows
	showTitles = true,    -- the title of each section (and the room it takes)
	showDividers = true,  -- the line under a title and between sections side by side
	sectionGap = 10,      -- px between sections (rows, and side by side)
	fillH = 'rtl',        -- the sections above / below Inventory fill their slots 'rtl' (from the right) or 'ltr'
	fillV = 'btt',        -- the columns left / right of Inventory fill 'btt' (from the bottom) or 'ttb'
	showEmpty = true,     -- the empty slots of the bags are shown (at the end of Inventory)
	showCount = true,     -- the stack size (the number of items in a stack) in a corner of the slot
	showIlvl = true,     -- the item level of weapons and armour, in a corner of the slot
	reagentSide = 'below', -- the reagent bank in the bank window: below the bank slots, or 'left' / 'right' of them
	itemCounts = true,    -- item tooltips list the total of all the characters (bags, bank, guild bank, void storage)
	allRealms = false,    -- the gold and item tooltips: false = the characters of this realm, true = of every realm
	autoSellJunk = true,  -- sell the grey items when a vendor opens
	sections = {},        -- the sections you added: { { id = 1, rule = 'core' }, ... }
	nextSection = 0,
	-- (`top` and `left`, where the sections are, are only saved once there is something to remember)
}

--- The sizes of a window: slots in a row, slot size, gap between slots, gap between sections, scale.
function ns.Metrics(view)
	local db = ns.db
	if view and view.name == 'bank' then
		return db.bankColumns, db.bankSize, db.bankSpacing, db.bankSectionGap, db.bankScale
	end
	return db.columns, db.size, db.spacing, db.sectionGap, db.scale
end

--- A profile saved by the version with fixed sections (it has `off`): once, its sizes carry over to the bank, one gap
-- replaces the two, the General checkboxes start all ticked, and the old sections are forgotten (only Inventory).
function ns.Upgrade(db)
	-- (rows with sections on any side, of the first version with rules: what was left of Inventory stays on the left, the
	-- rest goes above)
	if db.rows then
		local top, left = {}, {}
		local inventory
		for r, row in ipairs(db.rows) do
			for _, key in ipairs(row) do
				if key == 'inventory' then
					inventory = r
				end
			end
		end
		for r = #db.rows, 1, -1 do
			local list = top
			for i = #db.rows[r], 1, -1 do
				local key = db.rows[r][i]
				if key == 'inventory' then
					list = r == inventory and left or top
				elseif key ~= 'reagent' then
					local out = (r == inventory and list == left) and left or top
					out[#out + 1] = key
				end
			end
		end
		db.top, db.left, db.rows, db.sectionCols = top, left, nil, nil
	end
	if db.off == nil then
		return db
	end
	db.sectionGap = math.max(db.sectionGap or 0, db.columnGap or 0)
	db.bankColumns, db.bankSize, db.bankSpacing = db.columns, db.size, db.spacing
	db.bankScale, db.bankSectionGap = db.scale, db.sectionGap
	db.autoSellJunk, db.showIlvl, db.showCount, db.showEmpty = true, true, true, true
	db.showTitles, db.showDividers, db.itemCounts = true, true, true
	db.off, db.layout, db.columnGap, db.fillRight, db.fillBottom = nil, nil, nil, nil, nil
	db.sectionCols, db.sectionSort = nil, nil
	return db
end

-- The owner's own setup (character Aggroapaki, 21 Nov 2026) is the default: only what differs from the values above.
-- (Applied by ApakUI.Overlay; the simulator sets APAKUI_PLAIN_DEFAULTS to test the base defaults.)
local OWNER = {
	bgAlpha = 0.85, bgColor = { r = 0.0627450980392157, g = 0.0666666666666667, b = 0.0823529411764706 },
	columns = 14, sectionGap = 2, size = 34, spacing = 1,
	bankColumns = 14, bankSectionGap = 2, bankSize = 34, bankSpacing = 1,
	bags = { point = 'BOTTOMRIGHT', x = -129, y = 130 },
	bank = { point = 'CENTER', x = 114.217109680176, y = 114.062858581543 },
}
ApakUI.Overlay(ns.Defaults, OWNER)
