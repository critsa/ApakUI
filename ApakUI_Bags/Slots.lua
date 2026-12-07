--[[ The item buttons.

Each is one of the game's own item button templates, a child of a frame whose id is the bag and with the slot as its own
id: that is all the game's code needs to handle clicks, dragging, tooltips and using the item itself. They are made when a
slot first holds an item, and then kept: a button is only shown, moved and painted, never made again. --]]

local _, ns = ...

local TEMPLATES = { [-1] = 'BankItemButtonGenericTemplate', [-3] = 'ReagentBankItemButtonGenericTemplate' }
local counter = 0

local QUALITY = ITEM_QUALITY_COLORS or {}
-- The item level numbers: brighter than the game's own colours for epic, legendary and artifact (the game's dark purple
-- cannot be read over a purple border). The other qualities keep the game's colours.
local ILVL_COLOR = { [4] = { r = 1, g = 0.5, b = 0.94 }, [5] = { r = 1, g = 0.66, b = 0 }, [6] = { r = 1, g = 0.82, b = 0 } }
local NO_QUALITY = { r = 1, g = 1, b = 1 } -- (a plain item)
local QUEST = { r = 1, g = 0.82, b = 0 }
local NEUTRAL = { r = 0.38, g = 0.38, b = 0.42 } -- (the outline of a plain item)

-- The frame that holds a bag's buttons (its id is the bag).
local function Holder(view, bag)
	local holders = view.holders
	if not holders then
		holders = {}
		view.holders = holders
	end
	local holder = holders[bag]
	if not holder then
		holder = CreateFrame('Frame', nil, view.window)
		holder:SetAllPoints(view.window)
		holder:SetID(bag)
		if ns.arranging and view.name == 'bags' then
			holder:Hide() -- (the slots do not show while arranging)
		end
		holders[bag] = holder
	end
	return holder
end

-- The look: an outline of the item's quality colour (plain lines, a rounded or cut corner at each corner: Shapes.lua), the icon
-- inside it, and the window's colour over the icon's square corners.
local Shapes = ns.Shapes
local function Frame(button)
	button.apakBack = button:CreateTexture(nil, 'BACKGROUND', nil, -1)
	button.apakBack:SetColorTexture(0.04, 0.04, 0.05)
	button.apakMask = Shapes.Mask(button, 'OVERLAY', -2) -- (under the count, over the icon)
	button.apakBorder = Shapes.Border(button, 'OVERLAY', -1)
end

--- Puts the outline, the dark back, the icon and the corners for a slot of this size (everything is drawn for a 36 px slot and
-- grows with it). Again when the size or the corner setting changed.
function ns.FitSlot(button, size)
	local style = ns.db.slotCornerStyle == 'bevel' and 'bevel' or 'radius'
	local n = Shapes.Whole(ns.db.slotCornerSize or 3)
	if button.apakFitted == size and button.apakStyle == style and button.apakN == n then
		return
	end
	button.apakFitted, button.apakStyle, button.apakN = size, style, n
	local scale = size / 36
	local line = Shapes.THICK * scale
	button.apakBorder:Set(button, style, n, scale)
	button.apakBack:ClearAllPoints()
	button.apakBack:SetPoint('TOPLEFT', line, -line)
	button.apakBack:SetPoint('BOTTOMRIGHT', -line, line)
	local icon = button.apakIcon
	if icon then
		icon:ClearAllPoints()
		icon:SetPoint('TOPLEFT', line, -line)
		icon:SetPoint('BOTTOMRIGHT', -line, line)
		icon:SetTexCoord(0.04, 0.96, 0.04, 0.96)
	end
	-- What is left of the outline's corner inside the icon (a radius shrinks by the line, a 45 degree cut by 0.586 x the line).
	local inner = style == 'bevel' and (n * scale - 0.586 * line + 0.4 * scale) or (n * scale - line)
	button.apakMask:Set(icon or button, style, math.max(0, inner), ns.db.bgColor)
end

local function Skin(button, name)
	Frame(button)
	local icon = button.icon or _G[name .. 'IconTexture']
	button.apakIcon = icon
	if icon then
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	end
	-- The stack size is drawn by our own text: the template's one starts hidden, and the game hides and shows it by
	-- its own rules (it would stay empty here).
	local native = button.Count or button.count or _G[name .. 'Count']
	if native and native.Hide then
		native:Hide()
		hooksecurefunc(native, 'Show', native.Hide)
		hooksecurefunc(native, 'SetShown', native.Hide)
	end
	button.apakCount = button:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
	button.apakCount:SetPoint('BOTTOMRIGHT', -2, 2)
	button.apakIlvl = button:CreateFontString(nil, 'OVERLAY', 'NumberFontNormalSmall')
	button.apakIlvl:SetPoint('TOPLEFT', 3, -3)
	button.apakCooldown = button.Cooldown or button.cooldown or _G[name .. 'Cooldown']
	-- What the template draws that we do not want: its frame, the quality ring, the quest and junk marks.
	local normal = button.GetNormalTexture and button:GetNormalTexture()
	if normal then
		normal:SetAlpha(0)
	end
	local function Mute(piece)
		if piece and piece.Hide then
			piece:Hide()
			-- (the game shows them again whenever it updates a button: hide them again AFTER it did. Never replace
			-- their methods: that taints the game's own code, and its protected calls get blocked.)
			hooksecurefunc(piece, 'Show', piece.Hide)
			hooksecurefunc(piece, 'SetShown', piece.Hide)
		end
	end
	Mute(button.IconBorder); Mute(button.IconQuestTexture); Mute(button.JunkIcon); Mute(button.BattlepayItemTexture)
	Mute(button.NewItemTexture); Mute(button.flash)
	for _, suffix in ipairs({ 'IconQuestTexture', 'IconBorder', 'NewItemTexture', 'BattlepayItemTexture', 'Flash', 'JunkIcon',
		'IconOverlay', 'Stock' }) do
		Mute(_G[name .. suffix])
	end
	-- (OnMouseUp, not a hook on OnClick: the game's click handler of the item buttons calls protected functions, and anything
	-- wrapped around it is a taint risk.)
	button:HookScript('OnMouseUp', ns.SlotClick)
end

-- A bank shown from afar (saved items, nothing the game can drag or use): a plain button with the item's picture, a count
-- and the item's tooltip.
local function Ghost(view, bag, slot)
	local ghosts = view.ghosts
	if not ghosts then
		ghosts = {}
		view.ghosts = ghosts
	end
	local key = ns.Key(bag, slot)
	local button = ghosts[key]
	if not button then
		button = CreateFrame('Button', nil, view.window)
		button.bag, button.slot, button.view = bag, slot, view
		Frame(button)
		button.apakIcon = button:CreateTexture(nil, 'ARTWORK')
		button.apakIcon:SetAllPoints() -- (FitSlot puts it inside the outline)
		button.apakCount = button:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
		button.apakCount:SetPoint('BOTTOMRIGHT', -2, 2)
		button.apakIlvl = button:CreateFontString(nil, 'OVERLAY', 'NumberFontNormalSmall')
		button.apakIlvl:SetPoint('TOPLEFT', 3, -3)
		button:SetScript('OnEnter', function(self)
			if self.entry and self.entry.link then
				GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
				GameTooltip:SetHyperlink(self.entry.link)
				GameTooltip:Show()
			end
		end)
		button:SetScript('OnLeave', function()
			GameTooltip:Hide()
		end)
		ghosts[key] = button
	end
	return button
end

--- The button of a slot in a view (live ones are the game's, from afar they are ghosts).
function ns.ButtonAt(view, bag, slot)
	return (view.offline and view.ghosts or view.buttons)[ns.Key(bag, slot)]
end

--- The button of a slot (made when first asked for).
function ns.GetButton(view, bag, slot)
	if view.offline then
		return Ghost(view, bag, slot)
	end
	local key = ns.Key(bag, slot)
	local button = view.buttons[key]
	if not button then
		counter = counter + 1
		local name = 'ApakUIBagsItem' .. counter
		button = CreateFrame('Button', name, Holder(view, bag), TEMPLATES[bag] or 'ContainerFrameItemButtonTemplate')
		button:SetID(slot)
		button.bag, button.slot, button.view = bag, slot, view
		Skin(button, name)
		view.buttons[key] = button
	end
	return button
end

local function Cooldown(button)
	local cooldown = button.apakCooldown
	if cooldown and CooldownFrame_Set and GetContainerItemCooldown then
		local start, duration, enable = GetContainerItemCooldown(button.bag, button.slot)
		CooldownFrame_Set(cooldown, start, duration, enable)
	end
end

-- The item level of a weapon or a piece of armour (what the game's tooltip says, with upgrades and bonuses: the link
-- carries them). Cached by link; an item the game has not loaded yet gives nil (not cached: asked again next time).
local IGNORED_SLOTS = { INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_TABARD = true, INVTYPE_BODY = true }
local ilvls = {}

local function ItemLevel(link, itemID)
	if not link or not itemID or not GetItemInfoInstant or not GetDetailedItemLevelInfo then
		return nil
	end
	local known = ilvls[link]
	if known ~= nil then
		return known or nil
	end
	local _, _, _, equipSlot, _, classID = GetItemInfoInstant(link)
	if (classID ~= 2 and classID ~= 4) or not equipSlot or equipSlot == '' or IGNORED_SLOTS[equipSlot] then
		ilvls[link] = false
		return nil
	end
	local level = GetDetailedItemLevelInfo(link)
	if level and level > 0 then
		ilvls[link] = level
		return level
	end
	ns.waitingForInfo = true -- (the game has not loaded it yet: read and sort again when it has)
	return nil
end
ns.ItemLevel = ItemLevel -- (also what the sections are sorted by: Data.lua)

--- Paints a button with what the item in its slot is.
function ns.Paint(button, entry)
	button.entry = entry
	if button.apakIcon then
		button.apakIcon:SetTexture(entry.texture)
		button.apakIcon:SetDesaturated(entry.locked and true or false)
	end
	if button.apakCount then
		local count = entry.count or 0
		button.apakCount:SetText(ns.db.showCount and count > 1 and (count > 9999 and '*' or count) or '')
	end
	local ilvl = button.apakIlvl
	if ilvl then
		local level = ns.db.showIlvl and ItemLevel(entry.link, entry.itemID)
		if level then
			local color = ILVL_COLOR[entry.quality] or QUALITY[entry.quality] or NO_QUALITY
			ilvl:SetTextColor(color.r, color.g, color.b)
			ilvl:SetText(level)
		else
			ilvl:SetText('')
		end
	end
	local colored = entry.quest or entry.quality > 1
	local color = entry.quest and QUEST or (entry.quality > 1 and QUALITY[entry.quality]) or NO_QUALITY
	color = colored and color or NEUTRAL
	if button.apakColor ~= color then -- (the outline is eight textures: only touched when the colour changed)
		button.apakColor = color
		button.apakBorder:SetColor(color)
	end
	local bg = ns.db.bgColor
	local key = bg.r + bg.g * 3 + bg.b * 7
	if button.apakBg ~= key then
		button.apakBg = key
		button.apakMask:SetColor(bg) -- (the corners are the colour of the window)
	end
	button:SetAlpha(entry.filtered and 0.25 or 1)
	Cooldown(button)
end

--- Paints the slots of the bags that were read again, and hides the buttons of the slots that emptied.
-- `view.scanned[bag]` says which; the sections are in `view.sections`.
function ns.PaintView(view)
	local generation = (view.generation or 0) + 1
	view.generation = generation
	local scanned = view.scanned
	for bag in pairs(scanned) do
		local list = view.entries[bag]
		for i = 1, list.n do
			local entry = list[i]
			local button = ns.GetButton(view, entry.bag, entry.slot)
			button.generation = generation
			ns.Paint(button, entry)
		end
	end
	-- Hide the buttons of a scanned bag that no entry claimed this time, and list the new ones.
	local shown = view.shown
	if not shown then
		shown = {}
		view.shown = shown
	end
	local kept = 0
	for i = 1, #shown do
		local button = shown[i]
		if scanned[button.bag] and button.generation ~= generation then
			button:Hide()
			button.entry, button.inList = nil, nil
		else
			kept = kept + 1
			shown[kept] = button
		end
	end
	for i = kept + 1, #shown do
		shown[i] = nil
	end
	for bag in pairs(scanned) do
		local list = view.entries[bag]
		for i = 1, list.n do
			local button = ns.ButtonAt(view, list[i].bag, list[i].slot)
			if not button.inList then
				button.inList = true
				shown[#shown + 1] = button
			end
		end
	end
end

--- The cooldowns of every button that holds an item (the game says they changed).
function ns.PaintCooldowns()
	for _, view in pairs(ns.views) do
		if view.window and view.window:IsShown() and view.shown then
			for _, button in ipairs(view.shown) do
				Cooldown(button)
			end
		end
	end
end
