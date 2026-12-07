--[[ Arranging the sections (the Arrange button of the bags window).

While arranging, every section shows as a block: Inventory at the bottom right, the sections above it as wide as it, the
ones on its left as tall as it. The header of a block is a handle: drag it over another block above Inventory (its upper or
lower half) or left of it (its left or right half), or over Inventory itself (to be next to it, above or on the left).
Letting go saves it (`db.top`, `db.left`, with the profile; the bank follows). Each header has a Sort button (pop-up with
the sorting modes), a section you added also a Rule button (Rules.lua). Inventory is the base: it is not dragged. --]]

local _, ns = ...
local views = ns.views

local drag = { view = nil, key = nil, target = nil, where = nil }

local driver = CreateFrame('Frame')
driver:Hide()

local indicators = {}
local function Indicator(view)
	local indicator = indicators[view]
	if not indicator then
		indicator = view.window.content:CreateTexture(nil, 'OVERLAY')
		indicator:SetColorTexture(0.3, 0.9, 0.4, 0.55)
		indicators[view] = indicator
	end
	return indicator
end

-- The list ('top' or 'left') a section is in, and its place in it.
local function Find(top, left, key)
	for i, k in ipairs(top) do
		if k == key then
			return top, i
		end
	end
	for i, k in ipairs(left) do
		if k == key then
			return left, i
		end
	end
end

--- May the section be dropped there? Above Inventory a block takes it above or below itself, on the left to its left or
-- right; Inventory takes it above it or on its left.
function ns.CanDrop(view, key, target, where)
	if key == 'inventory' or key == 'reagent' or key == target or target == 'reagent' then
		return false
	end
	if target == 'inventory' then
		return where == 'above' or where == 'left'
	end
	local top, left = ns.Places(view, true)
	local list = Find(top, left, target)
	if list == top then
		return where == 'above' or where == 'below'
	end
	return list == left and (where == 'left' or where == 'right')
end

--- Where the cursor is over the block of `key`: 'left', 'right', 'above' or 'below' (nil: not over it).
local function Zone(view, frame, key)
	local scale = frame:GetEffectiveScale()
	local x, y = GetCursorPosition()
	x, y = x / scale, y / scale
	local l, r, t, b = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
	if not (l and r and t and b) then
		return nil
	end
	-- (a little beyond the edges: the gaps between blocks count as the block next to them)
	if x < l - 7 or x > r + 7 or y > t + 7 or y < b - 7 then
		return nil
	end
	local top, left = ns.Places(view, true)
	if key == 'inventory' then
		return (x - l) < (r - l) * 0.25 and 'left' or 'above'
	elseif Find(top, left, key) == top then
		return y > (t + b) / 2 and 'above' or 'below'
	end
	return x < (l + r) / 2 and 'left' or 'right'
end

local function Show(view, frame, where)
	local indicator = Indicator(view)
	indicator:ClearAllPoints()
	if where == 'left' then
		indicator:SetPoint('TOPLEFT', frame, 'TOPLEFT', -9, 0)
		indicator:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMLEFT', -3, 0)
	elseif where == 'right' then
		indicator:SetPoint('TOPLEFT', frame, 'TOPRIGHT', 3, 0)
		indicator:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', 9, 0)
	elseif where == 'above' then
		indicator:SetPoint('BOTTOMLEFT', frame, 'TOPLEFT', 0, 1)
		indicator:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', 0, 7)
	else
		indicator:SetPoint('TOPLEFT', frame, 'BOTTOMLEFT', 0, -1)
		indicator:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', 0, -7)
	end
	indicator:Show()
end

driver:SetScript('OnUpdate', function()
	local view = drag.view
	if not view then
		return
	end
	drag.target, drag.where = nil, nil
	for key, frame in pairs(view.sectionFrames) do
		if key ~= drag.key and frame:IsShown() then
			local where = Zone(view, frame, key)
			if where and ns.CanDrop(view, drag.key, key, where) then
				drag.target, drag.where = key, where
				Show(view, frame, where)
				return
			end
		end
	end
	Indicator(view):Hide()
end)

--- Puts a section next to another one (or to Inventory), and saves the places.
function ns.MoveSection(view, key, target, where)
	if not ns.CanDrop(view, key, target, where) then
		return
	end
	local top, left = ns.Places(view, true)
	local from, i = Find(top, left, key)
	if from then
		table.remove(from, i)
	end
	if target == 'inventory' then
		table.insert(where == 'above' and top or left, 1, key)
	else
		local list, at = Find(top, left, target)
		if not list then
			return
		end
		-- (further from Inventory: after it in its list)
		local further = where == 'above' or where == 'left'
		table.insert(list, further and at + 1 or at, key)
	end
	ns.db.top, ns.db.left = top, left
end

function ns.BeginDrag(view, key)
	if key == 'inventory' or key == 'reagent' then
		return
	end
	drag.view, drag.key, drag.target, drag.where = view, key, nil, nil
	driver:Show()
end

function ns.EndDrag()
	driver:Hide()
	local view = drag.view
	if view then
		Indicator(view):Hide()
		if drag.target then
			ns.MoveSection(view, drag.key, drag.target, drag.where)
			view.relayout = true
			if view.window:IsShown() then
				ns.UpdateView(view)
			end
		end
	end
	drag.view, drag.key, drag.target, drag.where = nil, nil, nil, nil
end

--- Back to the usual: all your sections above Inventory, in the order you made them.
function ns.ResetLayout()
	ns.db.top, ns.db.left, ns.db.sectionSort = nil, nil, nil
	ns.Apply()
end

-- The button of the windows -----------------------------------------------------------------------------------------

local function Refresh()
	for _, view in pairs(views) do
		if view.window then
			if view.window.arrange then
				view.window.arrange:SetText(ns.arranging and 'Done' or 'Arrange')
			end
			if not ns.arranging and ns.PlaceWindow then
				ns.PlaceWindow(view) -- (while arranging the window grew to the left: back on its saved point)
			end
			view.relayout = true
			if view.window:IsShown() then
				ns.UpdateView(view)
			end
		end
	end
end

function ns.ToggleArrange()
	ns.arranging = not ns.arranging
	Refresh()
end

-- A window that closes ends the arranging (the headers go back to what they were).
hooksecurefunc(ns, 'WindowHidden', function(view)
	if view == views.bags and ns.arranging then
		ns.arranging = false
		driver:Hide()
		for _, indicator in pairs(indicators) do
			indicator:Hide()
		end
		Refresh()
	end
end)
