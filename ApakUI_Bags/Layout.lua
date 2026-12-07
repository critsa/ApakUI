--[[ Where the sections and the buttons go.

A section is a header (title and a line under it) and a grid of slots. Inventory sits at the BOTTOM RIGHT of the window:
that corner is the origin. Your sections go only ABOVE it (`db.top`, strips stacked upwards, the first one next to
Inventory) or to its LEFT (`db.left`, columns stacked leftwards, the first one next to Inventory), one per strip.

A strip is always as wide as Inventory: with more items than one line holds, it wraps to more lines. The columns reach
from the bottom to the top of the window, beside the strips, and take as many slots side by side as they need to stay
that tall.

The sections fill their slots from the origin: `fillH` (right to left, or left to right) and `fillV` (bottom to top, or top
to bottom). Inventory always reads from the top left. In the bank, the reagent bank is part of the base: below the bank
slots, or beside them (`reagentSide`).

A section's buttons are placed again only when what is in it, or the order of it, or its size, changed: a count that went
from 5 to 4 moves nothing, and moving a whole section moves its buttons with it (they hang from the section). --]]

local _, ns = ...

local HEADER = 16
ns.CHROME = { pad = 12, top = 62, bottom = 34 } -- room round the sections: set by Frame.lua's window
ns.HEADER = HEADER

local unpack = unpack or table.unpack
local ARRANGE_GAP = 14 -- while arranging: at least this much between the sections
local ARRANGE_COLUMN = 130 -- while arranging: a column left of Inventory is at least this wide
local LINE = { 0.35, 0.35, 0.4, 0.8 }

local function Small(parent, text, width)
	local button = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
	button:SetSize(width, 14)
	button:SetText(text)
	return button
end

-- The sorting modes of a section, in the order of the pop-up of its Sort button (the first is the default).
local SORT_MODES = {
	{ 'none', 'Slot (default)' },
	{ 'quality', 'iLvl > Quality > name > slot' },
	{ 'name', 'Name' },
}
local SORT_W, SORT_H = 46, 14 -- the Sort button
local RULE_W = 46 -- the Rule button (beside Sort, on the sections you added)
local ADD_W, ADD_H = 96, 24 -- the room for the "Add section" buttons, while arranging
local STACK = 20 -- while arranging: the Sort (and Rule) button goes under the name and its line; the slots' room is this much lower

local function SectionFrame(view, category)
	local frames = view.sectionFrames
	if not frames then
		frames = {}
		view.sectionFrames = frames
	end
	local frame = frames[category.key]
	if not frame then
		frame = CreateFrame('Frame', nil, view.window.content)
		frame.key = category.key
		frame.title = frame:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
		frame.title:SetPoint('TOPLEFT', 0, 0)
		frame.title:SetJustifyH('LEFT')
		-- The line under the title, the divider on the left (when another section is beside), and the arranging fill.
		frame.line = frame:CreateTexture(nil, 'ARTWORK')
		frame.line:SetColorTexture(unpack(LINE))
		frame.line:SetPoint('TOPLEFT', 0, -(HEADER - 3))
		frame.line:SetPoint('TOPRIGHT', 0, -(HEADER - 3))
		frame.line:SetHeight(1)
		frame.divider = frame:CreateTexture(nil, 'ARTWORK')
		frame.divider:SetColorTexture(unpack(LINE))
		frame.divider:SetWidth(1)
		frame.fill = frame:CreateTexture(nil, 'BACKGROUND')
		frame.fill:SetAllPoints()
		frame.fill:SetColorTexture(0.3, 0.5, 0.9, 0.12)
		frame.fill:Hide()
		-- Arranging: the header is a handle to drag, with - and + for the width of the section (slots in a row).
		frame.handle = CreateFrame('Button', nil, frame)
		frame.handle:SetPoint('TOPLEFT')
		frame.handle:SetPoint('TOPRIGHT')
		frame.handle:SetHeight(HEADER)
		frame.handle:SetFrameLevel(frame:GetFrameLevel() + 5)
		frame.handle:RegisterForDrag('LeftButton')
		frame.handle:SetScript('OnDragStart', function()
			ns.BeginDrag(view, category.key)
		end)
		frame.handle:SetScript('OnDragStop', function()
			ns.EndDrag()
		end)
		frame.handle:Hide()
		frame.sort = Small(frame.handle, 'Sort >', SORT_W)
		frame.sort:SetHeight(SORT_H)
		frame.sort:SetScript('OnClick', function(self)
			ns.OpenSortMenu(self, category.key)
		end)
		if category.id then
			frame.rule = Small(frame.handle, 'Rule >', RULE_W)
			frame.rule:SetHeight(SORT_H)
			frame.rule:SetPoint('LEFT', frame.sort, 'RIGHT', 2, 0)
			frame.rule:SetScript('OnClick', function(self)
				ns.OpenRuleMenu(self, { id = category.id })
			end)
		end
		frames[category.key] = frame
	end
	return frame
end

-- The keys of a section's items, compared with the last time (no table made: the old list is kept and refilled).
local function SameOrder(old, list)
	if #old ~= #list then
		return false
	end
	for i = 1, #list do
		if old[i] ~= ns.Key(list[i].bag, list[i].slot) then
			return false
		end
	end
	return true
end

-- Sorting of a section: its own mode, set while arranging (the button on its header). Quality (then name) is the usual.
function ns.SectionSort(key)
	return ns.db.sectionSort and ns.db.sectionSort[key] or 'none'
end

function ns.SetSort(key, mode)
	ns.db.sectionSort = ns.db.sectionSort or {}
	ns.db.sectionSort[key] = mode ~= 'none' and mode or nil -- (the default is not saved)
	ns.Regroup() -- (the sections are sorted again)
end

-- The pop-up of the Sort button: the modes to choose from. A full-screen catcher behind it closes it on any click outside.
local menu
function ns.OpenSortMenu(owner, key)
	if not menu then
		menu = CreateFrame('Frame', nil, UIParent)
		menu:SetFrameStrata('TOOLTIP')
		menu:SetClampedToScreen(true) -- (the button of the reagent bank is at the bottom of its window)
		menu:SetSize(160, #SORT_MODES * 18 + 8)
		menu.edge = menu:CreateTexture(nil, 'BACKGROUND')
		menu.edge:SetPoint('TOPLEFT', -1, 1)
		menu.edge:SetPoint('BOTTOMRIGHT', 1, -1)
		menu.edge:SetColorTexture(unpack(LINE))
		menu.back = menu:CreateTexture(nil, 'BORDER')
		menu.back:SetAllPoints()
		menu.back:SetColorTexture(0.04, 0.04, 0.06, 0.98)
		menu.catcher = CreateFrame('Button', nil, UIParent)
		menu.catcher:SetFrameStrata('FULLSCREEN_DIALOG')
		menu.catcher:SetAllPoints(UIParent)
		menu.catcher:RegisterForClicks('AnyUp')
		menu.catcher:SetScript('OnClick', function()
			menu:Hide()
		end)
		menu:SetScript('OnHide', function()
			menu.catcher:Hide()
		end)
		menu.items = {}
		for i, mode in ipairs(SORT_MODES) do
			local item = CreateFrame('Button', nil, menu)
			item:SetPoint('TOPLEFT', 4, -4 - (i - 1) * 18)
			item:SetPoint('TOPRIGHT', -4, -4 - (i - 1) * 18)
			item:SetHeight(18)
			item.text = item:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
			item.text:SetPoint('LEFT', 4, 0)
			item.text:SetText(mode[2])
			item.hover = item:CreateTexture(nil, 'HIGHLIGHT')
			item.hover:SetAllPoints()
			item.hover:SetColorTexture(1, 1, 1, 0.12)
			item:SetScript('OnClick', function()
				ns.SetSort(menu.key, mode[1])
				menu:Hide()
			end)
			menu.items[i] = item
		end
	end
	menu.key = key
	local current = ns.SectionSort(key)
	for i, mode in ipairs(SORT_MODES) do
		if mode[1] == current then
			menu.items[i].text:SetTextColor(1, 0.82, 0)
		else
			menu.items[i].text:SetTextColor(1, 1, 1)
		end
	end
	menu:ClearAllPoints()
	menu:SetPoint('TOPLEFT', owner, 'TOPRIGHT', 2, 0)
	menu.catcher:Show()
	menu:Show()
end

--- Can the section be put somewhere (even when it is empty)? The reagent bank has its own setting.
local function Arrangeable(category)
	return category.id and not category.spare -- (`spare`: the box for a set without a name, only when it holds something)
end

--- Where your sections are: the keys above Inventory and the keys to its left, each nearest first. Only the ones that
-- show: those that hold something, and while arranging the empty ones too (so they can be placed).
function ns.Places(view, arranging)
	local present, order = {}, {}
	for _, category in ipairs(ns.SECTIONS) do
		local list = view.sections[category.key]
		if category.id and ((list and #list > 0) or (arranging and Arrangeable(category))) then
			present[category.key] = true
			order[#order + 1] = category.key
		end
	end
	local top, left, placed = {}, {}, {}
	local function Take(saved, out)
		for _, key in ipairs(saved or {}) do
			if present[key] and not placed[key] then
				out[#out + 1] = key
				placed[key] = true
			end
		end
	end
	Take(ns.db.top, top)
	Take(ns.db.left, left)
	-- A section without a place (a new set, after a reset): right after the section before it, else on top.
	for index, key in ipairs(order) do
		if not placed[key] then
			local list, at = top, #top
			for before = index - 1, 1, -1 do
				local found
				for _, side in ipairs({ top, left }) do
					for i, k in ipairs(side) do
						if k == order[before] then
							list, at, found = side, i, true
						end
					end
				end
				if found then
					break
				end
			end
			table.insert(list, at + 1, key)
			placed[key] = true
		end
	end
	return top, left
end

-- The "Add section" buttons: past the last section above Inventory, and past the last one to its left (while arranging).
local function AddButtons(view, shown, topFrame, leftFrame)
	local buttons = view.addButtons
	if not buttons then
		if not shown then
			return
		end
		buttons = {}
		view.addButtons = buttons
		for _, side in ipairs({ 'above', 'left' }) do
			local button = Small(view.window.content, 'Add section', ADD_W - 10)
			button:SetHeight(ADD_H - 5)
			button.side = side
			button:SetScript('OnClick', function(self)
				ns.OpenRuleMenu(self, { side = self.side })
			end)
			buttons[side] = button
		end
	end
	if shown then
		buttons.above:ClearAllPoints()
		buttons.above:SetPoint('BOTTOM', topFrame, 'TOP', 0, 4)
		buttons.left:ClearAllPoints()
		buttons.left:SetPoint('RIGHT', leftFrame, 'LEFT', -6, 0)
	end
	buttons.above:SetShown(shown)
	buttons.left:SetShown(shown)
end

local REAGENT_COLUMNS = 7 -- the reagent bank beside the bank slots is this many slots wide (98 slots: 14 lines)

--- Places every section and its buttons. Returns the width and the height of what was placed.
function ns.Layout(view)
	local db = ns.db
	local columnsInRow, size, spacing, sectionGap, scale = ns.Metrics(view)
	local step = size + spacing
	local arranging = (ns.arranging and view.name == 'bags') and true or false -- (the bank follows the bags: it is not arranged itself)
	local layoutKey = size * 10000 + spacing * 100 + (db.fillH == 'rtl' and 1 or 0) + (db.fillV == 'btt' and 2 or 0)
	-- Titles (and the room they take), dividers and gaps are settings; while arranging the titles always show.
	local titles = arranging or db.showTitles
	local header = titles and HEADER or 0
	local stack = arranging and STACK or 0
	local gap = math.max(sectionGap, spacing) -- (never closer than the slots are to each other)
	if arranging then
		gap = math.max(gap, ARRANGE_GAP) -- (room between the blocks, so it is clear what is what)
	end
	layoutKey = layoutKey * 2 + (titles and 1 or 0) -- (the slots hang lower or higher: place them again)
	layoutKey = layoutKey * 64 + ns.Shapes.Whole(db.slotCornerSize or 3) * 2 + (db.slotCornerStyle == 'bevel' and 1 or 0) -- (the slots' corners: fit them again)
	local force = view.layoutKey ~= layoutKey
	view.layoutKey = layoutKey
	-- Arranging: only the titles show (the slots are hidden); done: they come back.
	if (view.arrangeShown or false) ~= arranging then
		force = true
	end
	view.arrangeShown = arranging
	for _, holder in pairs(view.holders or {}) do
		holder:SetShown(not arranging)
	end
	for _, ghost in pairs(view.ghosts or {}) do
		if arranging then
			ghost:Hide()
		end
	end

	local categories = {}
	for _, category in ipairs(ns.SECTIONS) do
		categories[category.key] = category
	end
	local function Count(key)
		local list = view.sections[key]
		return list and #list or 0
	end
	local function Wide(columns)
		return columns * step - spacing
	end
	local function Tall(lines)
		return header + stack + Wide(lines)
	end
	local function Fit(width)
		return math.max(1, math.floor((width + spacing) / step))
	end
	-- A section's box: what its title says, and how wide the title and the buttons need (arranging).
	local function Box(key)
		local category = categories[key]
		local frame = SectionFrame(view, category)
		local filled = view.filled and view.filled[key] or Count(key)
		if frame.count ~= filled then
			frame.count = filled
			frame.title:SetText(category.name .. '  |cff999999' .. filled .. '|r')
		end
		local needs = 0
		if arranging then
			local buttons = SORT_W + (category.id and RULE_W + 2 or 0)
			needs = math.max(math.ceil(frame.title:GetStringWidth()) + 10, buttons + 8)
		end
		return { key = key, frame = frame, n = Count(key), list = view.sections[key], needs = needs }
	end

	local top, left = ns.Places(view, arranging)

	-- The base: Inventory, in the bank with the reagent bank below it or beside it.
	local inventory = Box('inventory')
	inventory.columns = columnsInRow
	inventory.width = math.max(Wide(columnsInRow), inventory.needs)
	inventory.height = Tall(math.max(1, math.ceil(inventory.n / columnsInRow)))
	local baseW, baseH = inventory.width, inventory.height
	local reagent, side
	if view.name == 'bank' and Count('reagent') > 0 then
		reagent = Box('reagent')
		side = (db.reagentSide == 'left' or db.reagentSide == 'right') and db.reagentSide or 'below'
		reagent.columns = side == 'below' and columnsInRow or REAGENT_COLUMNS
		reagent.width = Wide(reagent.columns)
		reagent.height = Tall(math.max(1, math.ceil(reagent.n / reagent.columns)))
		if side == 'below' then
			baseW, baseH = math.max(baseW, reagent.width), baseH + gap + reagent.height
		else
			baseW, baseH = baseW + gap + reagent.width, math.max(baseH, reagent.height)
		end
	end

	-- Above: strips never wider than the base; with more items than one line holds, they wrap upwards.
	local oneLine = Fit(baseW)
	local strips, totalH = {}, baseH
	for i, key in ipairs(top) do
		local s = Box(key)
		s.width, s.columns = baseW, oneLine
		s.height = Tall(arranging and 1 or math.max(1, math.ceil(s.n / s.columns)))
		totalH = totalH + gap + s.height
		strips[i] = s
	end
	-- Left: columns as tall as the whole window (base and strips), as wide as their items then need.
	local columns, totalW = {}, baseW
	local lines = Fit(totalH - header - stack)
	for i, key in ipairs(left) do
		local s = Box(key)
		s.columns = math.max(1, math.ceil(s.n / lines))
		s.width = arranging and math.max(s.needs, ARRANGE_COLUMN) or Wide(s.columns)
		s.height = totalH
		totalW = totalW + gap + s.width
		columns[i] = s
	end
	-- Arranging: room for the "Add section" buttons, past the last section above and on the left (the origin stays).
	if arranging then
		totalW = totalW + ADD_W
		totalH = totalH + ADD_H
	end

	-- The places, counted from the bottom right corner.
	local function At(s, right, bottom)
		s.x, s.y = totalW - right - s.width, totalH - bottom - s.height
	end
	if side == 'below' then
		At(reagent, 0, 0)
		At(inventory, 0, reagent.height + gap)
	elseif side == 'right' then
		At(reagent, 0, 0)
		At(inventory, reagent.width + gap, 0)
	else
		At(inventory, 0, 0)
		if reagent then
			At(reagent, inventory.width + gap, 0)
		end
	end
	local up = baseH
	for _, s in ipairs(strips) do
		At(s, 0, up + gap)
		up = up + gap + s.height
	end
	local across = baseW
	for _, s in ipairs(columns) do
		s.column = true
		At(s, across + gap, 0)
		across = across + gap + s.width
	end

	local all = { inventory }
	all[#all + 1] = reagent
	for _, s in ipairs(strips) do
		all[#all + 1] = s
	end
	for _, s in ipairs(columns) do
		all[#all + 1] = s
	end
	local live = {}
	for _, s in ipairs(all) do
		local frame, key = s.frame, s.key
		local base = key == 'inventory' or key == 'reagent'
		live[key] = true
		frame:ClearAllPoints()
		frame:SetPoint('TOPLEFT', view.window.content, 'TOPLEFT', s.x, -s.y)
		frame:SetSize(s.width, s.height)
		frame.shownColumns = s.columns
		frame.title:SetWidth(math.max(8, s.width))
		frame.title:SetWordWrap(false)
		frame.title:SetShown(titles)
		frame.line:ClearAllPoints()
		frame.line:SetPoint('TOPLEFT', 0, -(header - 3))
		frame.line:SetPoint('TOPRIGHT', 0, -(header - 3))
		frame.line:SetShown(titles and db.showDividers)
		-- (a column has a divider on its right; so has the left one of the two in a base side by side)
		local divided = s.column or (side == 'left' and key == 'reagent') or (side == 'right' and key == 'inventory')
		frame.divider:ClearAllPoints()
		frame.divider:SetPoint('TOPRIGHT', gap / 2, 0)
		frame.divider:SetHeight(s.height)
		frame.divider:SetShown(divided and db.showDividers)
		frame.fill:SetShown(arranging)
		frame.handle:SetShown(arranging)
		frame.handle:SetHeight(HEADER + stack)
		frame.sort:ClearAllPoints()
		frame.sort:SetPoint('TOPLEFT', frame, 'TOPLEFT', 2, -(HEADER + 1))
		frame:Show()
		local placed = view.placed[key]
		if not placed then
			placed = {}
			view.placed[key] = placed
		end
		if s.n == 0 then
			for k = #placed, 1, -1 do
				placed[k] = nil -- (an empty section forgets its order: its buttons must be shown again when it fills)
			end
		elseif not arranging and (force or frame.placedColumns ~= s.columns or frame.placedWidth ~= s.width
			or frame.placedHeight ~= s.height or not SameOrder(placed, s.list)) then
			frame.placedColumns, frame.placedWidth, frame.placedHeight = s.columns, s.width, s.height
			for k = #placed, 1, -1 do
				placed[k] = nil
			end
			local fromRight = not base and db.fillH == 'rtl'
			local fromBottom = not base and db.fillV == 'btt'
			for k = 1, s.n do
				local entry = s.list[k]
				local button = ns.ButtonAt(view, entry.bag, entry.slot)
				local r, c = math.floor((k - 1) / s.columns), (k - 1) % s.columns
				local x = fromRight and (s.width - size - c * step) or (c * step)
				local y = fromBottom and (s.height - size - r * step) or (header + r * step)
				button:ClearAllPoints()
				button:SetPoint('TOPLEFT', frame, 'TOPLEFT', x, -y)
				button:SetSize(size, size)
				ns.FitSlot(button, size)
				button:Show()
				placed[k] = ns.Key(entry.bag, entry.slot)
			end
		end
	end
	-- The sections that are not in the list now are hidden.
	for key, frame in pairs(view.sectionFrames or {}) do
		if not live[key] then
			frame:Hide()
			local placed = view.placed[key]
			for k = #(placed or ''), 1, -1 do
				placed[k] = nil
			end
		end
	end
	local topFrame = strips[#strips] and strips[#strips].frame or inventory.frame
	local leftFrame = columns[#columns] and columns[#columns].frame or inventory.frame
	AddButtons(view, arranging, topFrame, leftFrame)
	return totalW, totalH
end
