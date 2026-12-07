--[[ Your sections and the menu that gives them a rule.

Arrange mode shows an "Add section" button above Inventory and one on its left: its menu lists the five groups (left click: a section
with the whole group; right click: the sub-rules, for one of them). A rule can be in one section only: what is taken is
greyed, "(already assigned)"; a greyed group still opens its sub-rules. The "Rule" button on a section opens the same menu
with its rule ticked: a click on it removes the section, a click on another one changes it. --]]

local _, ns = ...
local views = ns.views

local function Index(id)
	for i, section in ipairs(ns.db.sections) do
		if section.id == id then
			return i, section
		end
	end
end

--- The keys a section has on screen (an "Equipment Sets" one has one for each set).
local function KeysOf(id)
	local keys = {}
	for _, category in ipairs(ns.SECTIONS) do
		if category.id == id and not category.spare then
			keys[#keys + 1] = category.key
		end
	end
	return keys
end

local function Belongs(key, id)
	return key == 's' .. id or key:match('^s' .. id .. ':') ~= nil
end

-- Takes a section's keys out of a list; returns where the first one was.
local function TakeOut(list, id)
	local at
	for i = #list, 1, -1 do
		if Belongs(list[i], id) then
			table.remove(list, i)
			at = i
		end
	end
	return at
end

local function PutIn(list, keys, at)
	for n, key in ipairs(keys) do
		table.insert(list, at + n - 1, key)
	end
end

local function Forget(id)
	local saved = ns.db.sectionSort
	for key in pairs(saved or {}) do
		if Belongs(key, id) then
			saved[key] = nil
		end
	end
end

-- The sections changed: the list is made again and every window shows it.
local function Changed()
	ns.BuildSections()
	for _, view in pairs(views) do
		view.relayout = true
	end
	ns.Apply()
end

local function NewSection(rule, index)
	ns.db.nextSection = (ns.db.nextSection or 0) + 1
	local section = { id = ns.db.nextSection, rule = rule }
	table.insert(ns.db.sections, index or (#ns.db.sections + 1), section)
	return section
end

--- A new section with `rule`, past the last one above Inventory ('above') or on its left ('left').
function ns.AddSection(rule, side)
	if not ns.RULES[rule] or ns.assigned[rule] then
		return
	end
	local top, left = ns.Places(views.bags, true)
	local section = NewSection(rule)
	ns.BuildSections()
	local list = side == 'left' and left or top
	PutIn(list, KeysOf(section.id), #list + 1)
	ns.db.top, ns.db.left = top, left
	Changed()
	return section.id
end

--- Takes a section away (its items go where the other rules say, or to Inventory).
function ns.RemoveSection(id)
	local index = Index(id)
	if not index then
		return
	end
	table.remove(ns.db.sections, index)
	TakeOut(ns.db.top or {}, id)
	TakeOut(ns.db.left or {}, id)
	Forget(id)
	Changed()
end

--- Gives a section another rule, in the same place; the rule it already has: the section is removed.
function ns.SetRule(id, rule)
	local index, section = Index(id)
	if not index then
		return
	end
	if section.rule == rule then
		return ns.RemoveSection(id)
	end
	if not ns.RULES[rule] or ns.assigned[rule] then
		return
	end
	local top, left = ns.Places(views.bags, true)
	local list, at = top, TakeOut(top, id)
	if not at then
		list, at = left, TakeOut(left, id)
	end
	table.remove(ns.db.sections, index)
	Forget(id)
	local new = NewSection(rule, index)
	ns.BuildSections()
	PutIn(list, KeysOf(new.id), at or (#list + 1))
	ns.db.top, ns.db.left = top, left
	Changed()
	return new.id
end

--- 'current' (the section `id` has it), 'taken' (another section has it) or 'free'.
function ns.RuleState(rule, id)
	local _, section = Index(id)
	if section and section.rule == rule then
		return 'current'
	end
	return ns.assigned[rule] and 'taken' or 'free'
end

-- The menu ------------------------------------------------------------------------------------------------------------

local LINE = { 0.35, 0.35, 0.4, 0.8 }
local ROW = 18
local menu, sub

local function Box(parent)
	local box = CreateFrame('Frame', nil, parent)
	box:SetFrameStrata('TOOLTIP')
	box:EnableMouse(true)
	box:SetClampedToScreen(true)
	box.edge = box:CreateTexture(nil, 'BACKGROUND')
	box.edge:SetPoint('TOPLEFT', -1, 1)
	box.edge:SetPoint('BOTTOMRIGHT', 1, -1)
	box.edge:SetColorTexture(LINE[1], LINE[2], LINE[3], LINE[4])
	box.back = box:CreateTexture(nil, 'BORDER')
	box.back:SetAllPoints()
	box.back:SetColorTexture(0.04, 0.04, 0.06, 0.98)
	box.items = {}
	return box
end

local Fill

local function Choose(rule)
	local context = menu.context
	menu:Hide()
	if context.id then
		ns.SetRule(context.id, rule)
	else
		ns.AddSection(rule, context.side)
	end
end

local function Item(box, index)
	local item = box.items[index]
	if not item then
		item = CreateFrame('Button', nil, box)
		item:SetPoint('TOPLEFT', 4, -4 - (index - 1) * ROW)
		item:SetPoint('TOPRIGHT', -4, -4 - (index - 1) * ROW)
		item:SetHeight(ROW)
		item:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
		item.tick = item:CreateTexture(nil, 'ARTWORK')
		item.tick:SetTexture([[Interface\Buttons\UI-CheckBox-Check]])
		item.tick:SetSize(16, 16)
		item.tick:SetPoint('LEFT', 0, 0)
		item.text = item:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
		item.text:SetPoint('LEFT', 18, 0)
		item.hover = item:CreateTexture(nil, 'HIGHLIGHT')
		item.hover:SetAllPoints()
		item.hover:SetColorTexture(1, 1, 1, 0.12)
		item:SetScript('OnClick', function(self, mouse)
			if self.isGroup and mouse == 'RightButton' then
				Fill(sub, self.group.subs)
				sub:ClearAllPoints()
				sub:SetPoint('TOPLEFT', self, 'TOPRIGHT', 5, 4)
				sub:Show()
			elseif mouse == 'LeftButton' and self.state ~= 'taken' then
				Choose(self.rule)
			end
		end)
		box.items[index] = item
	end
	return item
end

function Fill(box, rules)
	local isGroup = box == menu
	local width = 160
	for index, rule in ipairs(rules) do
		local item = Item(box, index)
		local state = ns.RuleState(rule.key, menu.context.id)
		item.rule, item.state, item.isGroup, item.group = rule.key, state, isGroup, isGroup and rule or nil
		local text = isGroup and (index .. '. ' .. rule.name) or rule.name
		if state == 'taken' then
			text = text .. ' (already assigned)'
			item.text:SetTextColor(0.5, 0.5, 0.5)
		elseif state == 'current' then
			item.text:SetTextColor(1, 0.82, 0)
		else
			item.text:SetTextColor(1, 1, 1)
		end
		item.text:SetText(isGroup and (text .. '  >') or text)
		item.tick:SetShown(state == 'current')
		item:Show()
		width = math.max(width, (item.text:GetStringWidth() or 0) + 34)
	end
	for index = #rules + 1, #box.items do
		box.items[index]:Hide()
	end
	local height = #rules * ROW + 8
	if isGroup then
		box.hint:ClearAllPoints()
		box.hint:SetPoint('BOTTOMLEFT', 8, 6)
		height = height + 16
		width = math.max(width, (box.hint:GetStringWidth() or 0) + 20)
	end
	box:SetSize(width, height)
end

--- The menu of the "Add section" button (context = { side = ... }) or of a section's "Rule" button ({ id = ... }).
function ns.OpenRuleMenu(owner, context)
	if not menu then
		menu = Box(UIParent)
		menu.hint = menu:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
		menu.hint:SetText('Click: the whole group. Right-click: one of its rules.')
		sub = Box(menu)
		menu.sub = sub
		menu.catcher = CreateFrame('Button', nil, UIParent)
		menu.catcher:SetFrameStrata('FULLSCREEN_DIALOG')
		menu.catcher:SetAllPoints(UIParent)
		menu.catcher:RegisterForClicks('AnyUp')
		menu.catcher:SetScript('OnClick', function()
			menu:Hide()
		end)
		menu:SetScript('OnHide', function()
			menu.catcher:Hide()
			sub:Hide()
		end)
		ns.ruleMenu = menu -- (for the simulator)
	end
	menu.context = context
	sub:Hide()
	Fill(menu, ns.GROUPS)
	menu:ClearAllPoints()
	menu:SetPoint('TOPLEFT', owner, 'BOTTOMLEFT', 0, -2)
	menu.catcher:Show()
	menu:Show()
end

-- Leaving Arrange (or closing the window) closes the menu.
hooksecurefunc(ns, 'ToggleArrange', function()
	if menu and not ns.arranging then
		menu:Hide()
	end
end)
hooksecurefunc(ns, 'WindowHidden', function(view)
	if menu and view == views.bags then
		menu:Hide()
	end
end)
