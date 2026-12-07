--[[ Units > Aura Filters: what shows on the frames' buff and debuff icons.
  Global aura filters: ignore buffs / debuffs without a duration (all frames).
  Whitelist / Blacklist: named lists of spells, each for the frames you tick.
    Whitelist: a frame with a whitelist shows ONLY those spells (My buffs / Only my debuffs still apply to them).
    Blacklist: never show.
Saved in the profile; every change reaches the frames at once.
--]]

local _, ns = ...
local UF, Label, Check, Dropdown, Button, ConfirmButton, Heading, Tabs, Reload =
	ns.UF, ns.Label, ns.Check, ns.Dropdown, ns.Button, ns.ConfirmButton, ns.Heading, ns.Tabs, ns.Reload

local function Changed()
	UF().UpdateAuraFilters()
end

-- A text box: Enter runs `onEnter(text)`, Escape runs `onEscape`.
local function Input(parent, x, y, width, onEnter, onEscape)
	local box = CreateFrame('EditBox', nil, parent, 'InputBoxTemplate')
	box:SetPoint('TOPLEFT', x, y)
	box:SetSize(width, 20)
	box:SetAutoFocus(false)
	box:SetScript('OnEnterPressed', function(self)
		onEnter(self:GetText() or '')
	end)
	box:SetScript('OnEscapePressed', function(self)
		self:ClearFocus()
		if onEscape then
			onEscape()
		end
	end)
	return box
end

local function GlobalTab(parent)
	local filters = UF().db.auraFilters
	Label(parent, 'For every frame', 16, -8)
	local noBuffs = Check(parent, 'Ignore buffs without duration', 16, -30, function()
		return filters.noDurationBuffs
	end, function(value)
		filters.noDurationBuffs = value
		Changed()
	end)
	local noDebuffs = Check(parent, 'Ignore debuffs without duration', 16, -56, function()
		return filters.noDurationDebuffs
	end, function(value)
		filters.noDurationDebuffs = value
		Changed()
	end)
	for _, check in ipairs({ noBuffs, noDebuffs }) do
		ns.Tip(check, 'Without duration: auras that never run out (auras, stances, some passives). Spells in a whitelist are not hidden by this.')
	end
	Label(parent, 'Party and Raid cells', 16, -140)
	local crucial = Check(parent, 'Always show the debuffs I can dispel and the boss debuffs', 16, -162, function()
		return filters.keepCrucial ~= false
	end, function(value)
		filters.keepCrucial = value
		Changed()
	end)
	ns.Tip(crucial, 'A frame with a whitelist shows only that list: this keeps the debuffs you can dispel (Curse, Poison, Magic...) and the encounter ones showing, and colouring the cell. Only a blacklist hides them.')
end

local ROW = 20
local scrollCount = 0 -- pages are built again after a profile change: new names

-- One tab for whitelists or blacklists (kind 'white' / 'black').
local function ListTab(parent, kind)
	local ufns = UF()
	local filters = ufns.db.auraFilters
	local store = kind == 'white' and filters.whitelists or filters.blacklists
	local word = kind == 'white' and 'whitelist' or 'blacklist'
	local selected -- name of the list being edited

	local function Current()
		return selected and store[selected]
	end

	Label(parent, kind == 'white'
		and '|cff999999A frame with a whitelist shows ONLY these spells. "My buffs" / "Only my debuffs" still apply.|r'
		or '|cff999999Never show these spells.|r', 16, -8, 'GameFontHighlightSmall')

	-- Body: the selected list (built below, shown when there is one).
	local body = CreateFrame('Frame', nil, parent)
	body:SetPoint('TOPLEFT', 0, -112)
	body:SetPoint('BOTTOMRIGHT')
	local empty = Label(parent, 'No ' .. word .. 's yet.', 16, -78, 'GameFontHighlight')
	local status = Label(body, '', 220, -96, 'GameFontHighlightSmall')

	local Refresh -- defined below

	-- Create: the button opens a name box; Enter or OK makes the list.
	local nameBox, okButton
	local function CloseNameBox()
		nameBox:Hide()
		okButton:Hide()
		nameBox:SetText('')
	end
	local function Create(text)
		local name = text:gsub('|', ''):match('^%s*(.-)%s*$')
		if name == '' then
			return
		end
		if store[name] then
			status:SetText('|cffff6060A ' .. word .. ' named "' .. name .. '" already exists.|r')
			return
		end
		local frames = {}
		for _, info in ipairs(ufns.UnitInfo) do
			frames[info.key] = true -- every frame to start with
		end
		store[name] = { frames = frames, spells = {} }
		selected = name
		CloseNameBox()
		nameBox:ClearFocus()
		status:SetText('')
		Refresh()
		Changed()
	end
	Button(parent, 'Create new ' .. word, 16, -30, function()
		nameBox:Show()
		okButton:Show()
		nameBox:SetFocus()
	end)
	nameBox = Input(parent, 216, -32, 150, Create, CloseNameBox)
	okButton = Button(parent, 'OK', 374, -30, function()
		Create(nameBox:GetText() or '')
	end)
	okButton:SetWidth(60)
	CloseNameBox()

	-- Pick the list to edit, or delete it.
	local menu = Dropdown(parent, 'Edit ' .. word, 16, -64, function()
		local list = {}
		for name in pairs(store) do
			list[#list + 1] = { name, name }
		end
		table.sort(list, function(a, b) return a[1] < b[1] end)
		return list
	end, function()
		return selected or ''
	end, function(name)
		selected = name
		status:SetText('')
		Refresh()
	end)
	local delete = ConfirmButton(parent, 'Delete this ' .. word, 300, -78, function()
		if selected then
			store[selected] = nil
			selected = nil
			Refresh()
			Changed()
		end
	end)

	-- Which frames it is for.
	Label(body, 'Applies to', 16, 0)
	for index, info in ipairs(ufns.UnitInfo) do
		local column, row = (index - 1) % 4, math.floor((index - 1) / 4)
		Check(body, info.label, 16 + column * 140, -18 - row * 24, function()
			local list = Current()
			return list and list.frames[info.key] or false
		end, function(value)
			local list = Current()
			if list then
				list.frames[info.key] = value or nil
				Changed()
			end
		end)
	end

	-- Add a spell by its ID; the game gives its name.
	Label(body, 'Add spell  |cff999999(spell ID)|r', 16, -76)
	local spellBox
	local function Add(text)
		local list, id = Current(), tonumber(text)
		if not list then
			return
		end
		if not id then
			status:SetText('|cffff6060Type a spell ID (a number).|r')
			return
		end
		local name = GetSpellInfo(id)
		if not name then
			status:SetText('|cffff6060No spell with ID ' .. id .. '.|r')
			return
		end
		if list.spells[id] then
			status:SetText(name .. ' is already in this ' .. word .. '.')
			return
		end
		list.spells[id] = name
		status:SetText('|cff60ff60Added: ' .. name .. ' (' .. id .. ')|r')
		spellBox:SetText('')
		Refresh()
		Changed()
	end
	spellBox = Input(body, 22, -94, 110, Add)
	Button(body, 'Add', 140, -92, function()
		Add(spellBox:GetText() or '')
	end):SetWidth(70)

	-- The spells in the list: icon, name, ID, Remove. Scrolls when long.
	-- Named: the game's scroll template may look its scrollbar up by name.
	scrollCount = scrollCount + 1
	local scroll = CreateFrame('ScrollFrame', 'ApakUI_AuraList' .. scrollCount, body, 'UIPanelScrollFrameTemplate')
	scroll:SetPoint('TOPLEFT', 16, -124)
	scroll:SetPoint('BOTTOMRIGHT', -30, 8)
	local content = CreateFrame('Frame', nil, scroll)
	content:SetSize(520, 1)
	scroll:SetScrollChild(content)
	local none = Label(content, '|cff999999No spells yet.|r', 4, -4, 'GameFontHighlightSmall')
	local rows = {}

	local function Row(index)
		local row = rows[index]
		if row then
			return row
		end
		row = CreateFrame('Frame', nil, content)
		row:SetSize(520, ROW)
		row:SetPoint('TOPLEFT', 0, -(index - 1) * ROW)
		row.icon = row:CreateTexture(nil, 'ARTWORK')
		row.icon:SetSize(16, 16)
		row.icon:SetPoint('LEFT', 2, 0)
		row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		row.text = row:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
		row.text:SetPoint('LEFT', row.icon, 'RIGHT', 6, 0)
		local remove = CreateFrame('Button', nil, row, 'UIPanelButtonTemplate')
		remove:SetSize(70, 18)
		remove:SetPoint('RIGHT', -4, 0)
		remove:SetText('Remove')
		remove:SetScript('OnClick', function()
			local list = Current()
			if list and row.id then
				list.spells[row.id] = nil
				Refresh()
				Changed()
			end
		end)
		row.remove = remove
		rows[index] = row
		return row
	end

	function Refresh()
		local any = next(store) ~= nil
		if selected and not store[selected] then
			selected = nil
		end
		if any and not selected then
			local names = {}
			for name in pairs(store) do
				names[#names + 1] = name
			end
			table.sort(names)
			selected = names[1]
		end
		empty:SetShown(not any)
		menu:SetShown(any)
		delete:SetShown(any)
		body:SetShown(any)
		if not any then
			return
		end
		Reload(menu) -- shows the selected name
		Reload(body) -- re-reads the "Applies to" ticks

		local spells = {}
		for id, name in pairs(Current().spells) do
			spells[#spells + 1] = { id = id, name = name }
		end
		table.sort(spells, function(a, b)
			if a.name ~= b.name then
				return a.name < b.name
			end
			return a.id < b.id
		end)
		for index, spell in ipairs(spells) do
			local row = Row(index)
			local _, _, icon = GetSpellInfo(spell.id)
			row.icon:SetTexture(icon or [[Interface\Icons\INV_Misc_QuestionMark]])
			row.text:SetText(spell.name .. '  |cff999999' .. spell.id .. '|r')
			row.id = spell.id
			row:Show()
		end
		for index = #spells + 1, #rows do
			rows[index]:Hide()
			rows[index].id = nil
		end
		none:SetShown(#spells == 0)
		content:SetHeight(math.max(1, #spells * ROW))
	end

	Refresh()
end

-- The filters, with their three tabs.
function ns.AuraFiltersInto(parent)
	if not (UF() and UF().db and UF().db.auraFilters) then
		Label(parent, 'The Unit Frames module is disabled or failed to load.', 16, -14, 'GameFontHighlight')
		return
	end
	Tabs(parent, {
		{ 'Global aura filters', GlobalTab, 140 },
		{ 'Whitelist', function(frame) ListTab(frame, 'white') end },
		{ 'Blacklist', function(frame) ListTab(frame, 'black') end },
	})
end

-- A page of its own under Unit Frames: they are the filters of those frames.
ns.Options:AddPage('aurafilters', 'Aura filters', function(parent)
	ns.Heading(parent, 'Aura filters')
	ns.AuraFiltersInto(parent)
end, nil, 'global')
