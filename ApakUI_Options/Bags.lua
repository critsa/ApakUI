--[[ Bags: the bag mode, what the windows show, their sizes and looks (modules ApakUI_Bags / ApakUI_OneBag).
Every change shows at once. "Unlock frames" (top right of the window) drags them. --]]

local _, ns = ...
local Core = ApakUI
local Label, Check, Slider, Button, Heading, Dropdown = ns.Label, ns.Check, ns.Slider, ns.Button, ns.Heading, ns.Dropdown

-- OneBag: all the bags in one plain window, a few settings.
local CORNERS = { { 'radius', 'Radius (rounded)' }, { 'bevel', 'Bevel (cut)' } }

local function OneBagPage(parent, O)
	local db = O.db
	local function Get(field)
		return function()
			return db[field]
		end
	end
	local function Set(field)
		return function(value)
			db[field] = value
			O.Apply()
		end
	end
	Slider(parent, 'Bag slots in a row', 16, -110, { 4, 30 }, 1, Get('columns'), Set('columns'))
	Slider(parent, 'Slot size  |cff999999(px)|r', 300, -110, { 24, 48 }, 1, Get('size'), Set('size'))
	Slider(parent, 'Slot spacing  |cff999999(px)|r', 16, -166, { 0, 10 }, 1, Get('spacing'), Set('spacing'))
	Slider(parent, 'Bank slots in a row', 300, -166, { 4, 30 }, 1, Get('bankColumns'), Set('bankColumns'))
	Check(parent, 'Separate bags  |cff999999(each bag starts on a new row)|r', 16, -230, Get('separate'), Set('separate'))
	Dropdown(parent, 'Sort button order', 16, -270, { { 'default', "The game's order" }, { 'reverse', 'Reverse (from the last bag / slot)' } },
		Get('sortMode'), Set('sortMode'))
	Dropdown(parent, 'Slot corners', 16, -330, CORNERS, Get('slotCornerStyle'), Set('slotCornerStyle'))
	Slider(parent, 'Slot corner size  |cff999999(px at a 36 px slot)|r', 300, -330, { 0, 12 }, 1, Get('slotCornerSize'), Set('slotCornerSize'))
	Dropdown(parent, 'Window corners', 16, -386, CORNERS, Get('frameCornerStyle'), Set('frameCornerStyle'))
	Slider(parent, 'Window corner size  |cff999999(px)|r', 300, -386, { 0, 16 }, 1, Get('frameCornerSize'), Set('frameCornerSize'))
	Check(parent, 'Item level  |cff999999(on weapons and armour)|r', 16, -442, Get('showIlvl'), Set('showIlvl'))
	Check(parent, 'Sell the grey items when a vendor opens', 16, -468, Get('autoSellJunk'), Set('autoSellJunk'))
	Check(parent, 'Item tooltips: totals of my characters (bags, bank, guild bank, void)', 16, -494, Get('itemCounts'), Set('itemCounts'))
	Check(parent, 'Gold and item tooltips: characters of all realms  |cff999999(off: this realm only)|r', 16, -520, Get('allRealms'), Set('allRealms'))
	local help = Label(parent, '|cff999999One bag: all the slots of the backpack and the bags in one window (and the bank in another), with the game item buttons.\nThe search dims what does not match. Sort puts the items in order. Right-click a bag button of the bar: empty it, or leave it out of sorting. Drag a window by its background to move it.|r',
		16, -564, 'GameFontHighlightSmall', 540)
	help:SetJustifyH('LEFT')
end

-- The rules-based mode: two tabs, General (what shows) and Window (sizes and looks). The sections themselves are made in
-- the bags window (Arrange).
local FILL_H = { { 'rtl', 'Right to left' }, { 'ltr', 'Left to right' } }
local FILL_V = { { 'btt', 'Bottom to top' }, { 'ttb', 'Top to bottom' } }
local REAGENT = { { 'below', 'Below the bank slots' }, { 'left', 'Left of the bank slots' }, { 'right', 'Right of the bank slots' } }

local function Controls(B)
	local db = B.db
	local function Get(field)
		return function()
			return db[field]
		end
	end
	local function Set(field)
		return function(value)
			db[field] = value
			B.Apply()
		end
	end
	return db, Get, Set
end

local function GeneralTab(parent, B)
	local _, Get, Set = Controls(B)
	Check(parent, 'Sell the grey items when a vendor opens', 16, -10, Get('autoSellJunk'), Set('autoSellJunk'))
	Check(parent, 'Show the item level', 16, -36, Get('showIlvl'), Set('showIlvl'))
	Check(parent, 'Show the stack size', 16, -62, Get('showCount'), Set('showCount'))
	Check(parent, 'Show the empty slots (in Inventory)', 16, -88, Get('showEmpty'), Set('showEmpty'))
	Check(parent, 'Show the section titles', 16, -114, Get('showTitles'), Set('showTitles'))
	Check(parent, 'Show the dividers', 16, -140, Get('showDividers'), Set('showDividers'))
	Check(parent, 'Item tooltips: totals of my characters (bags, bank, guild bank, void)', 16, -166, Get('itemCounts'), Set('itemCounts'))
	Check(parent, 'Gold and item tooltips: characters of all realms  |cff999999(off: this realm only)|r', 16, -192, Get('allRealms'), Set('allRealms'))
	Dropdown(parent, 'Horizontal slot fill  |cff999999(your sections)|r', 16, -232, FILL_H, Get('fillH'), Set('fillH'))
	Dropdown(parent, 'Vertical slot fill  |cff999999(your sections)|r', 300, -232, FILL_V, Get('fillV'), Set('fillV'))
	ns.ConfirmButton(parent, 'Forget my hand assignments', 16, -296, function()
		for itemID in pairs(B.store.assign) do
			B.store.assign[itemID] = nil
		end
		B.Regroup()
	end)
	ns.ConfirmButton(parent, 'Reset the section layout', 300, -296, function()
		B.ResetLayout()
	end)
	local help = Label(parent, '|cff999999Arrange (button on the bags window): "Add section" above or left of Inventory makes a section and gives it a rule.\nLeft-click a group for all of it, right-click it for one of its rules. "Rule" on a section changes it;\nclicking its ticked rule removes the section. Drag a section header to move it; "Sort" sets its order.\nInventory keeps every item in the slot you put it in. The bank shows the same sections.\nCtrl + right-click an item to move it to another section.|r',
		16, -336, 'GameFontHighlightSmall', 540)
	help:SetJustifyH('LEFT')
end

local function WindowTab(parent, B)
	local db, Get, Set = Controls(B)
	local function Sizes(y, title, columns, size, spacing, gap, scale)
		ns.Section(parent, title, 16, y, 560)
		Slider(parent, 'Slots in a row', 16, y - 24, { 4, 30 }, 1, Get(columns), Set(columns))
		Slider(parent, 'Slot size  |cff999999(px)|r', 300, y - 24, { 24, 48 }, 1, Get(size), Set(size))
		Slider(parent, 'Slot spacing  |cff999999(px)|r', 16, y - 80, { 0, 10 }, 1, Get(spacing), Set(spacing))
		Slider(parent, 'Section spacing  |cff999999(px)|r', 300, y - 80, { 0, 30 }, 1, Get(gap), Set(gap))
		Slider(parent, 'Scale', 16, y - 136, { 0.5, 2 }, 0.05, Get(scale), Set(scale), true)
	end
	Sizes(-8, 'Inventory', 'columns', 'size', 'spacing', 'sectionGap', 'scale')
	Sizes(-206, 'Bank', 'bankColumns', 'bankSize', 'bankSpacing', 'bankSectionGap', 'bankScale')
	Dropdown(parent, 'Reagent bank (in the bank window)', 300, -342, REAGENT, Get('reagentSide'), Set('reagentSide'))
	ns.Section(parent, 'Look', 16, -404, 560)
	Slider(parent, 'Window background opacity', 16, -428, { 0, 1 }, 0.05, Get('bgAlpha'), Set('bgAlpha'), true)
	ns.ColorButton(parent, 'Window background colour', 300, -442, function()
		return db.bgColor.r, db.bgColor.g, db.bgColor.b
	end, function(r, g, b)
		db.bgColor.r, db.bgColor.g, db.bgColor.b = r, g, b
		B.Apply()
	end, function()
		local c = B.Defaults.bgColor
		db.bgColor.r, db.bgColor.g, db.bgColor.b = c.r, c.g, c.b
		B.Apply()
	end)
	Dropdown(parent, 'Slot corners', 16, -488, CORNERS, Get('slotCornerStyle'), Set('slotCornerStyle'))
	Slider(parent, 'Slot corner size  |cff999999(px at a 36 px slot)|r', 300, -488, { 0, 12 }, 1, Get('slotCornerSize'), Set('slotCornerSize'))
	Dropdown(parent, 'Window corners', 16, -544, CORNERS, Get('frameCornerStyle'), Set('frameCornerStyle'))
	Slider(parent, 'Window corner size  |cff999999(px)|r', 300, -544, { 0, 16 }, 1, Get('frameCornerSize'), Set('frameCornerSize'))
end

local function Page(parent)
	Heading(parent, 'Bags')
	-- The mode: a change needs /reload (the one that is not chosen is never loaded, so it costs nothing).
	Dropdown(parent, 'Bag mode  |cffffd200(needs /reload)|r', 16, -40, { { 'rules', 'Rules-based (sections, bank, arrange)' },
		{ 'one', 'OneBag (all bags in one window, light)' } }, function()
		return Core.db.bagMode == 'one' and 'one' or 'rules'
	end, function(value)
		Core.db.bagMode = value
	end, true)
	if Core.db.bagMode == 'one' then
		local O = Core.OneBag
		if O and O.db then
			OneBagPage(parent, O)
		else
			Label(parent, 'The Bags module is disabled or failed to load.\nTurn it on in General (needs /reload).', 16, -110,
				'GameFontHighlight')
		end
		return
	end
	local B = Core.Bags
	if not (B and B.db) then
		Label(parent, 'The Bags module is disabled or failed to load.\nTurn it on in General (needs /reload).', 16, -110,
			'GameFontHighlight')
		return
	end
	-- The tabs go below the mode choice.
	local box = CreateFrame('Frame', nil, parent)
	box:SetPoint('TOPLEFT', 0, -50)
	box:SetSize(600, 760)
	ns.Tabs(box, { { 'General', GeneralTab }, { 'Window', WindowTab } }, B)
end

ns.Options:AddPage('bags', 'Bags', Page)
