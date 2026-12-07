--[[ The Media page: every colour the addon uses (Colours tab) and the fonts and bar textures
(Fonts & Textures tab). Frames can still use their own font and texture in their Health and resource bars tab.
--]]

local _, ns = ...
local UF, Apply = ns.UF, ns.Apply
local Label, Dropdown, Slider, Button = ns.Label, ns.Dropdown, ns.Slider, ns.Button
local ColorEntry, MediaChoices = ns.ColorEntry, ns.MediaChoices
local Heading, Tabs, Reload = ns.Heading, ns.Tabs, ns.Reload

-- Every colour the frames use, by section (like SuF's Colors). Changes show at once.
-- Left-click a colour to change it, right-click to put the default back.
local function ColoursTab(parent)
	local groups = UF().ColorGroups
	local panels, buttons = {}, {}
	local current
	local function SelectGroup(index)
		current = index
		for i, panel in ipairs(panels) do
			panel:SetShown(i == index)
			buttons[i].highlight:SetShown(i == index)
		end
	end
	local width = math.min(104, math.floor(600 / math.max(1, #groups)) - 4)
	for index, group in ipairs(groups) do
		local button = CreateFrame('Button', nil, parent)
		button:SetSize(width, 20)
		button:SetPoint('TOPLEFT', 16 + (index - 1) * (width + 4), -8)
		button:SetNormalFontObject('GameFontNormalSmall')
		button:SetHighlightFontObject('GameFontHighlightSmall')
		button:SetText(group.title)
		button.highlight = button:CreateTexture(nil, 'BACKGROUND')
		button.highlight:SetAllPoints()
		button.highlight:SetColorTexture(0.2, 0.35, 0.6, 0.6)
		local edge = button:CreateTexture(nil, 'BACKGROUND', nil, -1)
		edge:SetAllPoints()
		edge:SetColorTexture(1, 1, 1, 0.06)
		button:SetScript('OnClick', function()
			SelectGroup(index)
		end)
		buttons[index] = button

		local panel = CreateFrame('Frame', nil, parent)
		panel:SetPoint('TOPLEFT', 0, -34)
		panel:SetPoint('BOTTOMRIGHT', 0, 60)
		panel:Hide()
		local top = -4
		if group.note then
			Label(panel, '|cff999999' .. group.note .. '|r', 16, top, 'GameFontHighlightSmall')
			top = top - 22
		end
		-- Three columns, filled left to right.
		for i, entry in ipairs(group) do
			local column, row = (i - 1) % 3, math.floor((i - 1) / 3)
			ColorEntry(panel, entry, 16 + column * 190, top - row * 28)
		end
		panels[index] = panel
	end

	Button(parent, 'Reset this section', 16, -380, function()
		local ns = UF()
		for _, entry in ipairs(groups[current]) do
			ns.ResetColor(entry)
		end
		Reload(panels[current])
	end)
	Label(parent, '|cff999999Click a colour to change it, right-click to reset it.|r', 220, -384, 'GameFontHighlightSmall')
	SelectGroup(1)
end

-- Font and bar texture for all frames. A frame can override them in its own "Bars" tab.
local function FontsTab(parent)
	local ns = UF()
	local db = ns.db
	local x = 16
	Dropdown(parent, 'Font (all frames)', x, -16, MediaChoices('font'), function()
		return db.font
	end, function(value)
		db.font = value
		ns.ApplyMedia()
	end)
	-- (the font size is set on each frame's own page, Health and resource bars tab; All frames sets them all)
	Dropdown(parent, 'Bar texture (all frames)', x, -66, MediaChoices('statusbar'), function()
		return db.barTexture
	end, function(value)
		db.barTexture = value
		ns.ApplyMedia()
	end)

	-- Frames with "Use own" ticked (their Health and resource bars tab) ignore the font and texture
	-- above; say which, so a change here that "does nothing" is explained.
	local note = Label(parent, '', x + 4, -122, 'GameFontHighlightSmall')
	note:SetWidth(520)
	note:SetJustifyH('LEFT')
	local function UpdateNote()
		local own = {}
		for _, info in ipairs(ns.UnitInfo) do
			if db.units[info.key] and db.units[info.key].mediaOverride then
				own[#own + 1] = info.label .. (info.raid and ' (1-30)' or '')
			end
			if info.raid and db.units.raid40 and db.units.raid40.mediaOverride then
				own[#own + 1] = info.label .. ' (31+)'
			end
		end
		if #own > 0 then
			note:SetText('|cffff9933Not used by: ' .. table.concat(own, ', ')
				.. '|r |cff999999(own font & texture, see their Health and resource bars tab)|r')
		else
			note:SetText('')
		end
	end
	parent:HookScript('OnShow', UpdateNote)
	UpdateNote()
end

local function MediaPage(parent)
	Heading(parent, 'Media')
	if not (UF() and UF().db) then
		ns.Label(parent, 'The Unit Frames module is disabled or failed to load.', 16, -50, 'GameFontHighlight')
		return
	end
	Tabs(parent, { { 'Colours', ColoursTab }, { 'Fonts & Textures', FontsTab, 130 } })
end

-- Right after General in the list (this file comes second in the .toc).
ns.Options:AddPage('media', 'Media', MediaPage)
