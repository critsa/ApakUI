-- (A copy of ApakUI_Bags/Find.lua (this one is ApakUI_OneBag/Find.lua): the two bag modules are never loaded together, so the code is not twice in memory. Keep them the same.)
--[[ Find: a small window to look for an item on ALL the characters.

A button (a magnifier) on the bags window opens it. You type a part of a name and every place that holds a matching item is listed:

	[icon + number]   Item name   Character   what is where ("850 bank, 230 bags")

One line per item and character; the number on the icon is all that character holds. The guild bank is a line of its own per guild
(the number, the item, the guild's name, "Guild Bank"), so it is not repeated for every character of the guild. Where the data comes from: this character's bags and what it wears
are read from the game now; the bank of this character and everything of the other characters is what they saved when their bags / bank
were open (`store.bags`, `store.bank`: see Bank.lua / Store.lua). Nothing is kept here and nothing runs until the window is opened. --]]

local _, ns = ...
local Shapes = ns.Shapes

local VISIBLE, ROW = 12, 32 -- rows shown at once, and a row's height
local WIDTH = 500
local WHERE = { bank = 'bank', inv = 'bags', worn = 'worn' } -- (short: the last column is one line)
local GUILD = '|cff40ff40'
local LIGHT = '|cffe0e0e0'

local frame
local results, offset = {}, 0

-- What is searched ------------------------------------------------------------------------------------------------------

local KEYSTONE_ITEM = 138019 -- the Mythic Keystone: its link is `keystone:map:level:affixes`, with no `item:` number in it

local function ItemOf(link)
	return tonumber(link:match('item:(%d+)')) or (link:find('Hkeystone:', 1, true) and KEYSTONE_ITEM) or nil
end

--- One line per item and character (what it holds in the bags, the bank, worn: counts added up) whose item name contains `query`, and
-- one line per guild bank holding such an item.
local function Collect(query)
	local store = ns.store
	local me = ns.CharKey()
	local q = query:lower()
	local sums, list = {}, {}
	local function Consider(link, count, char, where)
		local name = link:match('%[(.-)%]')
		if not name or not name:lower():find(q, 1, true) then
			return
		end
		local itemID = ItemOf(link)
		if not itemID then
			return
		end
		local key = itemID .. '|' .. char
		local row = sums[key]
		if not row then
			row = { itemID = itemID, link = link, name = name, color = link:match('|c(%x%x%x%x%x%x%x%x)'), char = char, parts = {}, count = 0 }
			sums[key] = row
			list[#list + 1] = row
		end
		row.parts[where] = (row.parts[where] or 0) + count
		row.count = row.count + count
	end
	local function Saved(char, bags, kind)
		for bag, slots in pairs(bags) do
			local where = kind
			if kind == 'inv' then
				if bag == -2 then
					where = 'worn'
				elseif not (bag >= 0 and bag <= (NUM_BAG_SLOTS or 4)) then
					where = nil
				end
			end
			if where then
				for _, packed in pairs(slots) do
					local count, link = packed:match('^(%d+)|(.+)$')
					if link then
						Consider(link, tonumber(count), char, where)
					end
				end
			end
		end
	end
	-- Everybody else, and this character's bank: as saved.
	for char, bags in pairs(store.bags) do
		if char ~= me then
			Saved(char, bags, 'inv')
		end
	end
	for char, bags in pairs(store.bank) do
		Saved(char, bags, 'bank')
	end
	-- This character's bags and worn items: as they are now.
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for slot = 1, GetContainerNumSlots(bag) do
			local _, count, _, _, _, _, link = GetContainerItemInfo(bag, slot)
			if link then
				Consider(link, count or 1, me, 'inv')
			end
		end
	end
	for slot = 1, 19 do
		local link = GetInventoryItemLink('player', slot)
		if link then
			Consider(link, 1, me, 'worn')
		end
	end
	-- The guild banks (what was seen of them; only the item numbers were saved: the name is the game's).
	for guild, data in pairs(store.guilds or {}) do
		local items = {}
		for _, tab in pairs(data.tabs or {}) do
			for itemID, count in pairs(tab) do
				items[itemID] = (items[itemID] or 0) + count
			end
		end
		for itemID, count in pairs(items) do
			local name, link = GetItemInfo(itemID)
			if name and type(link) == 'string' and name:lower():find(q, 1, true) then
				list[#list + 1] = { itemID = itemID, link = link, name = name, color = link:match('|c(%x%x%x%x%x%x%x%x)'), guild = guild,
					char = '~' .. guild, parts = {}, count = count } -- ('~': after every character when sorted)
			end
		end
	end
	table.sort(list, function(a, b)
		if a.name ~= b.name then
			return a.name:lower() < b.name:lower()
		end
		if (a.char == me) ~= (b.char == me) then
			return a.char == me
		end
		return a.char < b.char
	end)
	return list
end

--- "850 bank, 230 bags" (bank first, worn last).
local function WhereText(parts)
	local text = {}
	for _, kind in ipairs({ 'bank', 'inv', 'worn' }) do
		if parts[kind] then
			text[#text + 1] = parts[kind] .. ' ' .. WHERE[kind]
		end
	end
	return table.concat(text, ', ')
end

ns.FindCollect = Collect -- (for the simulator)

--- "Name" in its class colour ("-Realm" in grey when it is another realm).
local function CharText(key)
	local name, realm = key:match('^(.-) %- (.+)$')
	name = name or key
	local _, myRealm = ns.CharKey():match('^(.-) %- (.+)$')
	local info = ns.store.chars[key]
	local class = info and info.class
	if key == ns.CharKey() then
		class = select(2, UnitClass('player'))
	end
	local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	local text = name
	if color then
		text = string.format('|cff%02x%02x%02x', math.floor(color.r * 255 + 0.5), math.floor(color.g * 255 + 0.5), math.floor(color.b * 255 + 0.5)) .. name .. '|r'
	end
	if realm and realm ~= myRealm then
		text = text .. LIGHT .. '-' .. realm .. '|r'
	end
	return text
end

-- The window --------------------------------------------------------------------------------------------------------------

local function Redraw()
	local total = #results
	local from = offset + 1
	for i = 1, VISIBLE do
		local row = frame.rows[i]
		local result = results[offset + i]
		if result then
			row.result = result
			row.icon:SetTexture(GetItemIcon(result.itemID) or [[Interface\Icons\INV_Misc_QuestionMark]])
			row.count:SetText(result.count > 1 and result.count or '')
			row.name:SetText((result.color and ('|c' .. result.color) or '|cffffffff') .. result.name .. '|r')
			row.char:SetText(result.guild and (GUILD .. result.guild .. '|r') or CharText(result.char))
			row.where:SetText(LIGHT .. (result.guild and 'Guild Bank' or WhereText(result.parts)) .. '|r')
			row:Show()
		else
			row.result = nil
			row:Hide()
		end
	end
	local query = frame.search:GetText()
	if query == '' then
		frame.info:SetText(LIGHT .. 'Type a part of an item name.|r')
	elseif total == 0 then
		frame.info:SetText(LIGHT .. 'Nothing found.|r')
	else
		frame.info:SetText(LIGHT .. from .. '-' .. math.min(total, offset + VISIBLE) .. ' of ' .. total .. (total > VISIBLE and '  (mouse wheel to scroll)' or '') .. '|r')
	end
	local more = math.max(0, total - VISIBLE)
	frame.scroll:SetMinMaxValues(0, more)
	frame.scroll:SetShown(more > 0)
	frame.scroll.setting = true
	frame.scroll:SetValue(offset)
	frame.scroll.setting = nil
end

local function Search()
	local query = frame.search:GetText():gsub('^%s+', ''):gsub('%s+$', '')
	results = query ~= '' and Collect(query) or {}
	offset = 0
	Redraw()
end

local function Scroll(delta)
	local more = math.max(0, #results - VISIBLE)
	local new = math.max(0, math.min(more, offset - delta))
	if new ~= offset then
		offset = new
		Redraw()
	end
end

local function NewRow(parent, index)
	local row = CreateFrame('Button', nil, parent)
	row:SetHeight(ROW)
	row:SetPoint('TOPLEFT', 0, -(index - 1) * ROW)
	row:SetPoint('TOPRIGHT', 0, -(index - 1) * ROW)
	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(ROW - 4, ROW - 4)
	row.icon:SetPoint('LEFT', 0, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.count = row:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
	row.count:SetPoint('BOTTOMRIGHT', row.icon, 'BOTTOMRIGHT', 1, 1)
	row.name = row:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
	row.name:SetPoint('LEFT', row.icon, 'RIGHT', 8, 0)
	row.name:SetWidth(170)
	row.name:SetJustifyH('LEFT')
	row.char = row:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
	row.char:SetPoint('LEFT', row.name, 'RIGHT', 8, 0)
	row.char:SetWidth(112)
	row.char:SetJustifyH('LEFT')
	row.where = row:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
	row.where:SetPoint('RIGHT', row, 'RIGHT', -6, 0)
	row.where:SetWidth(124)
	row.where:SetJustifyH('RIGHT')
	row.hover = row:CreateTexture(nil, 'BACKGROUND')
	row.hover:SetAllPoints()
	row.hover:SetColorTexture(1, 1, 1, 0.08)
	row.hover:Hide()
	row:SetScript('OnEnter', function(self)
		self.hover:Show()
		if self.result then
			GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
			GameTooltip:SetHyperlink(self.result.link)
			GameTooltip:Show()
		end
	end)
	row:SetScript('OnLeave', function(self)
		self.hover:Hide()
		GameTooltip:Hide()
	end)
	return row
end

local function Build()
	frame = CreateFrame('Frame', 'ApakUIFindWindow', UIParent)
	frame:SetSize(WIDTH, 112 + VISIBLE * ROW)
	frame:SetFrameStrata('DIALOG')
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag('LeftButton')
	frame:SetScript('OnDragStart', frame.StartMoving)
	frame:SetScript('OnDragStop', frame.StopMovingOrSizing)
	frame:SetPoint('CENTER', UIParent, 'CENTER', 0, 60)
	frame:EnableMouseWheel(true)
	frame:SetScript('OnMouseWheel', function(_, delta)
		Scroll(delta)
	end)
	frame:Hide()
	-- The look of the bag windows: a filled rectangle with rounded / cut corners and a thin outline.
	local style = ns.db.frameCornerStyle == 'bevel' and 'bevel' or 'radius'
	local n = Shapes.Whole(ns.db.frameCornerSize or 3)
	local bg = ns.db.bgColor or { r = 0.063, g = 0.067, b = 0.082 }
	frame.fill = Shapes.Fill(frame, 'BACKGROUND', 0)
	frame.fill:Set(frame, style, n, bg, math.max(ns.db.bgAlpha or 0.92, 0.92))
	frame.line = Shapes.Border(frame, 'BORDER', 0)
	frame.line:Set(frame, style, n, 1)
	frame.line:SetColor(ns.FRAME_LINE)

	frame.title = frame:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
	frame.title:SetPoint('TOPLEFT', 14, -12)
	frame.title:SetText('Find an item on all my characters')
	frame.close = CreateFrame('Button', nil, frame, 'UIPanelCloseButton')
	frame.close:SetPoint('TOPRIGHT', 0, 0)
	frame.close:SetScript('OnClick', function()
		frame:Hide()
	end)

	frame.search = CreateFrame('EditBox', 'ApakUIFindWindowSearch', frame, 'InputBoxTemplate')
	frame.search:SetHeight(18)
	frame.search:SetPoint('TOPLEFT', 20, -40)
	frame.search:SetPoint('TOPRIGHT', -14, -40)
	frame.search:SetAutoFocus(false)
	frame.search:SetScript('OnTextChanged', Search)
	frame.search:SetScript('OnEscapePressed', function()
		frame:Hide()
	end)
	frame.search:SetScript('OnEnterPressed', function(self)
		self:ClearFocus()
	end)

	frame.info = frame:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
	frame.info:SetPoint('TOPLEFT', 16, -64)

	local list = CreateFrame('Frame', nil, frame)
	list:SetPoint('TOPLEFT', 14, -84)
	list:SetPoint('TOPRIGHT', -26, -84)
	list:SetHeight(VISIBLE * ROW)
	frame.rows = {}
	for i = 1, VISIBLE do
		frame.rows[i] = NewRow(list, i)
	end

	-- A thin scroll bar at the right (the mouse wheel works anywhere in the window).
	local scroll = CreateFrame('Slider', nil, frame)
	scroll:SetOrientation('VERTICAL')
	scroll:SetPoint('TOPRIGHT', -12, -86)
	scroll:SetPoint('BOTTOMRIGHT', -12, 26)
	scroll:SetWidth(8)
	scroll:SetValueStep(1)
	if scroll.SetObeyStepOnDrag then
		scroll:SetObeyStepOnDrag(true)
	end
	scroll:SetMinMaxValues(0, 0)
	scroll:SetValue(0)
	local track = scroll:CreateTexture(nil, 'BACKGROUND')
	track:SetAllPoints()
	track:SetColorTexture(1, 1, 1, 0.08)
	scroll:SetThumbTexture([[Interface\Buttons\WHITE8X8]])
	local thumb = scroll:GetThumbTexture()
	if thumb then
		thumb:SetSize(8, 28)
		thumb:SetVertexColor(0.6, 0.6, 0.6)
	end
	scroll:SetScript('OnValueChanged', function(self, value)
		if self.setting then
			return
		end
		value = math.floor(value + 0.5)
		if value ~= offset then
			offset = value
			Redraw()
		end
	end)
	frame.scroll = scroll

	frame.hint = frame:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
	frame.hint:SetPoint('BOTTOMLEFT', 16, 10)
	frame.hint:SetText('|cffa0a0a0Bags, bank, worn items and the guild banks you visited. The other characters show what they saved when their bags / bank were last open.|r')
	frame.hint:SetWidth(WIDTH - 32)
	frame.hint:SetJustifyH('LEFT')

	frame:SetScript('OnShow', function()
		frame.search:SetText('')
		Search()
		frame.search:SetFocus()
	end)
	tinsert(UISpecialFrames, 'ApakUIFindWindow') -- (Escape closes it)
end

--- Opens or closes the window (made when first needed).
function ns.ToggleFind()
	if not frame then
		Build()
	end
	frame:SetShown(not frame:IsShown())
end

--- The magnifier button on a window: to the left of `anchor`.
function ns.CreateFindButton(window, anchor)
	local button = CreateFrame('Button', nil, window, 'UIPanelButtonTemplate')
	button:SetSize(26, 20)
	button:SetPoint('RIGHT', anchor, 'LEFT', -4, 0)
	local icon = button:CreateTexture(nil, 'OVERLAY')
	icon:SetTexture([[Interface\Common\UI-Searchbox-Icon]])
	icon:SetSize(14, 14)
	icon:SetPoint('CENTER', 0, 0)
	button:SetScript('OnClick', function()
		ns.ToggleFind()
	end)
	button:SetScript('OnEnter', function(self)
		GameTooltip:SetOwner(self, 'ANCHOR_TOP')
		GameTooltip:SetText('Find an item on all my characters')
		GameTooltip:Show()
	end)
	button:SetScript('OnLeave', function()
		GameTooltip:Hide()
	end)
	window.findButton = button
	return button
end
