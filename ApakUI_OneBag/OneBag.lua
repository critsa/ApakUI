--[[ OneBag: all the bags of the character in one plain window, and the bank in another.

No sections or rules: the slots of the backpack and the four bags, in order, in rows of `columns`; with `separate`, every bag
starts on a new row, with a small gap above it. The bank window is the same for the bank, its bags and the reagent bank (the
reagent bank is always a block of its own). The item buttons are the game's own templates (a child of a frame whose id is the
bag, the slot is the button's id), so clicks, dragging, tooltips and using items are the game's.

Light on purpose: nothing is made until a window is first shown, the events are only listened to while a window is shown, and a
burst of events is one repaint per frame. A repaint writes down what the bags hold (Store.lua) for the item totals.

The game's own bag frames keep "opening" (so IsBagOpen and the bag buttons stay right) but hang from a frame that is never shown;
the bank's bags (not ours) are put back on the screen. The game's bank frame ignores its events: our bank window opens in its place. --]]

local _, ns = ...
local Core = ApakUI

ns.db = Core:GetModuleDB('OneBag', ns.Defaults)
Core.OneBag = ns

local PAD, TOP, MIN_WIDTH, BAG_GAP = 10, 58, 230, 5
local NUM_BAGS, NUM_BANK = NUM_BAG_SLOTS or 4, NUM_BANKBAGSLOTS or 7
local BANK, REAGENT = BANK_CONTAINER or -1, REAGENTBANK_CONTAINER or -3
local TEMPLATES = { [BANK] = 'BankItemButtonGenericTemplate', [REAGENT] = 'ReagentBankItemButtonGenericTemplate' }
local QUALITY = ITEM_QUALITY_COLORS or {}
-- The item level numbers: brighter than the game's own colours for epic, legendary and artifact (the game's dark purple
-- cannot be read over a purple border). The other qualities keep the game's colours.
local ILVL_COLOR = { [4] = { r = 1, g = 0.5, b = 0.94 }, [5] = { r = 1, g = 0.66, b = 0 }, [6] = { r = 1, g = 0.82, b = 0 } }
local NEUTRAL = { r = 0.38, g = 0.38, b = 0.42 }
local QUEST = { r = 1, g = 0.82, b = 0 }
local WHITE = { r = 1, g = 1, b = 1 }
local BACK = { 0.063, 0.067, 0.082 }
local Shapes = ns.Shapes

local bagList = {}
for bag = 0, NUM_BAGS do
	bagList[#bagList + 1] = bag
end
local bankList = { BANK }
for bag = NUM_BAGS + 1, NUM_BAGS + NUM_BANK do
	bankList[#bankList + 1] = bag
end
bankList[#bankList + 1] = REAGENT

local function NewView(name, bags, title, bottom)
	return { name = name, bags = bags, title = title, bottom = bottom, buttons = {}, ghosts = {}, counts = {}, dirty = {}, save = true }
end
local views = { bags = NewView('bags', bagList, 'Bags', 26), bank = NewView('bank', bankList, 'Bank', 54) }
ns.views = views

local updater
local made = 0

-- The slots -------------------------------------------------------------------------------------------------------------

local function Mute(piece)
	if piece and piece.Hide then
		piece:Hide()
		-- (the game shows them again whenever it updates a button: hide them again after it did; never replace its methods)
		hooksecurefunc(piece, 'Show', piece.Hide)
		hooksecurefunc(piece, 'SetShown', piece.Hide)
	end
end

local function Skin(button, name)
	local normal = button.GetNormalTexture and button:GetNormalTexture()
	if normal then
		normal:SetAlpha(0)
	end
	button.apakBack = button:CreateTexture(nil, 'BACKGROUND', nil, -1)
	button.apakBack:SetColorTexture(0.04, 0.04, 0.05)
	button.apakIcon = button.icon or _G[name .. 'IconTexture']
	button.apakMask = Shapes.Mask(button, 'OVERLAY', -2) -- (the corners are the colour of the window)
	button.apakBorder = Shapes.Border(button, 'OVERLAY', -1)
	-- The stack size and the item level are our own text: the template's is hidden (the game shows it by its own rules).
	Mute(button.Count or button.count or _G[name .. 'Count'])
	button.apakCount = button:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
	button.apakCount:SetPoint('BOTTOMRIGHT', -2, 2)
	button.apakIlvl = button:CreateFontString(nil, 'OVERLAY', 'NumberFontNormalSmall')
	button.apakIlvl:SetPoint('TOPLEFT', 3, -3)
	button.apakCooldown = button.Cooldown or button.cooldown or _G[name .. 'Cooldown']
	Mute(button.IconBorder); Mute(button.IconQuestTexture); Mute(button.JunkIcon); Mute(button.BattlepayItemTexture)
	Mute(button.NewItemTexture); Mute(button.flash)
	for _, suffix in ipairs({ 'IconQuestTexture', 'IconBorder', 'NewItemTexture', 'BattlepayItemTexture', 'Flash', 'JunkIcon',
		'IconOverlay', 'Stock' }) do
		Mute(_G[name .. suffix])
	end
end

local function Fit(button, size)
	local style = ns.db.slotCornerStyle == 'bevel' and 'bevel' or 'radius'
	local n = Shapes.Whole(ns.db.slotCornerSize or 3)
	if button.apakFitted == size and button.apakStyle == style and button.apakN == n then
		return
	end
	button.apakFitted, button.apakStyle, button.apakN = size, style, n
	-- (drawn for a 36 px slot, grows with it)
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
	button.apakMask:Set(icon or button, style, math.max(0, inner), BACK)
end

-- The frame that holds a bag's buttons (its id is the bag).
local function Holder(view, bag)
	local window = view.window
	window.holders = window.holders or {}
	local holder = window.holders[bag]
	if not holder then
		holder = CreateFrame('Frame', nil, window)
		holder:SetAllPoints(window)
		holder:SetID(bag)
		window.holders[bag] = holder
	end
	return holder
end

-- Live or from afar: a window shows the real bags, or what a character saved (the bank away from the bank, or another character's
-- bags / bank). The saved ones are plain buttons ("ghosts") with the item's picture, count and tooltip; nothing can be moved.
local QUESTION = [[Interface\Icons\INV_Misc_QuestionMark]]

local function ViewKey(view)
	return view.char or ns.CharKey()
end

local function Offline(view)
	return view.char ~= nil or (view.name == 'bank' and not ns.atBank)
end

local function Ghost(view, bag, slot)
	local button = CreateFrame('Button', nil, view.window)
	button.bag, button.slot = bag, slot
	button.apakBack = button:CreateTexture(nil, 'BACKGROUND', nil, -1)
	button.apakBack:SetColorTexture(0.04, 0.04, 0.05)
	button.apakIcon = button:CreateTexture(nil, 'ARTWORK')
	button.apakIcon:SetAllPoints() -- (Fit puts it inside the outline)
	button.apakMask = Shapes.Mask(button, 'OVERLAY', -2)
	button.apakBorder = Shapes.Border(button, 'OVERLAY', -1)
	button.apakCount = button:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
	button.apakCount:SetPoint('BOTTOMRIGHT', -2, 2)
	button.apakIlvl = button:CreateFontString(nil, 'OVERLAY', 'NumberFontNormalSmall')
	button.apakIlvl:SetPoint('TOPLEFT', 3, -3)
	button:SetScript('OnEnter', function(self)
		if self.link then
			GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
			GameTooltip:SetHyperlink(self.link)
			GameTooltip:Show()
		end
	end)
	button:SetScript('OnLeave', function()
		GameTooltip:Hide()
	end)
	return button
end

--- The button of a slot (made when first asked for): the game's, or a ghost when the window shows a saved one.
local function Button(view, bag, slot)
	local pool = Offline(view) and 'ghosts' or 'buttons'
	view[pool][bag] = view[pool][bag] or {}
	local list = view[pool][bag]
	local button = list[slot]
	if not button then
		if pool == 'ghosts' then
			button = Ghost(view, bag, slot)
		else
			made = made + 1
			local name = 'ApakUIOneBagItem' .. made
			button = CreateFrame('Button', name, Holder(view, bag), TEMPLATES[bag] or 'ContainerFrameItemButtonTemplate')
			button:SetID(slot)
			button.bag, button.slot = bag, slot
			Skin(button, name)
		end
		list[slot] = button
	end
	return button
end

-- The item level of a weapon or a piece of armour (what the game's tooltip says: the link carries upgrades and bonuses). Cached
-- by link; an item the game has not loaded yet gives nil (not cached: asked again next time).
local IGNORED_SLOTS = { INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_TABARD = true, INVTYPE_BODY = true }
local ilvls = {}

local function ItemLevel(link)
	if not link or not GetItemInfoInstant or not GetDetailedItemLevelInfo then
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
	return nil
end

--- Paints a button with what is in its slot. Returns the item's count and link (they are written down for the totals).
local function Paint(button)
	local texture, count, locked, quality, _, _, link, filtered = GetContainerItemInfo(button.bag, button.slot)
	local icon = button.apakIcon
	if icon then
		icon:SetTexture(texture)
		icon:SetDesaturated(locked and true or false)
	end
	button.apakCount:SetText(count and count > 1 and (count > 9999 and '*' or count) or '')
	local color = NEUTRAL
	if texture then
		local quest = GetContainerItemQuestInfo and GetContainerItemQuestInfo(button.bag, button.slot)
		if quest then
			color = QUEST
		elseif quality and quality > 1 and QUALITY[quality] then
			color = QUALITY[quality]
		end
	end
	if button.apakColor ~= color then -- (the outline is eight textures: only touched when the colour changed)
		button.apakColor = color
		button.apakBorder:SetColor(color)
	end
	local level = texture and ns.db.showIlvl and ItemLevel(link)
	if level then
		local c = ILVL_COLOR[quality] or QUALITY[quality] or WHITE
		button.apakIlvl:SetTextColor(c.r, c.g, c.b)
		button.apakIlvl:SetText(level)
	else
		button.apakIlvl:SetText('')
	end
	button:SetAlpha(filtered and 0.25 or 1) -- (the search dims what does not match)
	return count, link
end

local function Cooldown(button)
	local cooldown = button.apakCooldown
	if cooldown and CooldownFrame_Set and GetContainerItemCooldown then
		local start, duration, enable = GetContainerItemCooldown(button.bag, button.slot)
		CooldownFrame_Set(cooldown, start, duration, enable)
	end
end

--- Paints the slots of a bag. At the bank, what the bag holds is written down (the item totals of the tooltips use it).
local function PaintBag(view, bag)
	local list = view.buttons[bag]
	local data = view.save and {}
	for slot = 1, view.counts[bag] or 0 do
		local button = list and list[slot]
		if button then
			local count, link = Paint(button)
			if data and link then
				data[slot] = count .. '|' .. link
			end
			Cooldown(button)
		end
	end
	if data then
		view.saved[bag] = data
		ns.SavedOf(ns.store.sizes)[bag] = view.counts[bag] -- (how big the bag was: a saved bag is shown with its empty slots)
		view.savedChanged = true
	end
end

--- Paints a ghost with what was saved in its slot ("count|link").
local function PaintGhost(view, button, packed)
	local count, link = nil, nil
	if packed then
		count, link = packed:match('^(%d+)|(.+)$')
	end
	button.link = link
	local color = NEUTRAL
	if link then
		local _, _, quality, _, _, _, _, _, _, texture = GetItemInfo(link)
		if not texture then
			view.waiting = true -- (shown again when the game has the item's data)
			texture, quality = QUESTION, 1
		end
		button.apakIcon:SetTexture(texture)
		if quality and quality > 1 and QUALITY[quality] then
			color = QUALITY[quality]
		end
		count = tonumber(count)
		button.apakCount:SetText(count and count > 1 and (count > 9999 and '*' or count) or '')
		local level = ns.db.showIlvl and ItemLevel(link)
		if level then
			local c = ILVL_COLOR[quality] or QUALITY[quality] or WHITE
			button.apakIlvl:SetTextColor(c.r, c.g, c.b)
			button.apakIlvl:SetText(level)
		else
			button.apakIlvl:SetText('')
		end
	else
		button.apakIcon:SetTexture(nil)
		button.apakCount:SetText('')
		button.apakIlvl:SetText('')
	end
	if button.apakColor ~= color then
		button.apakColor = color
		button.apakBorder:SetColor(color)
	end
end

--- How many slots a saved bag had (what it saved, or else as many as its last item says).
local function SavedSize(key, bag, data)
	local sizes = ns.store.sizes[key]
	if sizes and sizes[bag] then
		return sizes[bag]
	end
	local n = 0
	for slot in pairs(data or {}) do
		n = math.max(n, slot)
	end
	return n
end

--- What the window shows: the saved bags of a character.
local function SavedOfView(view)
	return (view.name == 'bags' and ns.store.bags or ns.store.bank)[ViewKey(view)] or {}
end

-- The layout ------------------------------------------------------------------------------------------------------------

local function Footer(view)
	local window = view.window
	if Offline(view) then
		window.free:SetText('|cff999999' .. (ViewKey(view):match('^(.-) %- ') or '') .. ' (saved)|r')
		if window.money then
			local info = ns.store.chars[ViewKey(view)]
			local money = info and info.money or 0
			window.money:SetText(GetCoinTextureString and GetCoinTextureString(money) or tostring(money))
		end
		return
	end
	local free, total = 0, 0
	for _, bag in ipairs(view.bags) do
		if bag ~= REAGENT then
			free = free + (GetContainerNumFreeSlots(bag) or 0)
			total = total + (GetContainerNumSlots(bag) or 0)
		end
	end
	window.free:SetText(free .. ' / ' .. total .. ' free')
	if window.money then
		window.money:SetText(GetCoinTextureString and GetCoinTextureString(GetMoney()) or tostring(GetMoney()))
	end
end

--- The title of a window: whose it is (a click on it lists the characters).
local function Title(view)
	local window = view.window
	local name = ViewKey(view):match('^(.-) %- ') or UnitName('player')
	if view.name == 'bags' then
		window.title:SetText(name)
	elseif Offline(view) then
		window.title:SetText(name .. "'s bank")
	else
		window.title:SetText('Bank')
	end
end

-- The blocks of slots, each a list of bags: with `separate` every bag is one; the reagent bank always is.
local function Blocks(view)
	local blocks, current = {}, nil
	for _, bag in ipairs(view.bags) do
		local n = view.counts[bag]
		if n > 0 then
			if bag == REAGENT or ns.db.separate or not current then
				current = { bag }
				blocks[#blocks + 1] = current
				if bag == REAGENT then
					current = nil
				end
			else
				current[#current + 1] = bag
			end
		end
	end
	return blocks
end

--- Puts every slot in its place, and sizes the window. (Only when the size of a bag, or a setting, changed.)
function ns.Layout(view)
	local db, window = ns.db, view.window
	local size, space = db.size, db.spacing
	local columns = math.max(1, view.name == 'bank' and db.bankColumns or db.columns)
	local step = size + space
	local offline = Offline(view)
	local saved = offline and SavedOfView(view)
	for _, bag in ipairs(view.bags) do
		view.counts[bag] = offline and SavedSize(ViewKey(view), bag, saved[bag]) or (GetContainerNumSlots(bag) or 0)
	end
	-- (every button of the other kind goes away: the game's buttons, or the ghosts)
	for _, pool in ipairs({ view.buttons, view.ghosts }) do
		for _, list in pairs(pool) do
			for _, button in pairs(list) do
				button:Hide()
			end
		end
	end
	local col, y, total, first = 0, 0, 0, true
	for _, block in ipairs(Blocks(view)) do
		if not first then
			if col > 0 then
				col, y = 0, y + step
			end
			y = y + BAG_GAP
		end
		first = false
		for _, bag in ipairs(block) do
			for slot = 1, view.counts[bag] do
				if col == columns then
					col, y = 0, y + step
				end
				local button = Button(view, bag, slot)
				button:ClearAllPoints()
				button:SetPoint('TOPLEFT', window, 'TOPLEFT', PAD + col * step, -(TOP + y))
				button:SetSize(size, size)
				Fit(button, size)
				button:Show()
				col = col + 1
				total = total + 1
			end
		end
	end
	local used = math.min(columns, math.max(total, 1))
	local width = used * step - space
	local height = total > 0 and (y + size) or 0
	window:SetSize(math.max(view.name == 'bank' and 240 or MIN_WIDTH, width + 2 * PAD), height + TOP + view.bottom)
	window.laidOut = true
end

--- Everything that changed is read again (all of it after a layout).
local function Refresh(view)
	local relayout = not view.window.laidOut
	local offline = Offline(view)
	-- Another character (or live <-> saved): everything is laid out and painted again.
	local shown = offline and ViewKey(view) or false
	if view.shown ~= shown then
		view.shown = shown
		relayout = true
		view.waiting = nil
	end
	Title(view)
	if view.window.bankRow then
		view.window.bankRow:SetShown(not offline)
		view.window.reagents:SetShown(not offline)
	end
	if offline then
		if relayout then
			ns.Layout(view)
			local saved = SavedOfView(view)
			for _, bag in ipairs(view.bags) do
				local list = view.ghosts[bag]
				for slot = 1, view.counts[bag] do
					PaintGhost(view, list[slot], saved[bag] and saved[bag][slot])
				end
			end
		end
		for bag in pairs(view.dirty) do
			view.dirty[bag] = nil
		end
		Footer(view)
		return
	end
	for _, bag in ipairs(view.bags) do
		if (GetContainerNumSlots(bag) or 0) ~= (view.counts[bag] or 0) then
			relayout = true
		end
	end
	view.saved = view.saved or ns.SavedOf(view.name == 'bags' and ns.store.bags or ns.store.bank)
	if relayout then
		ns.Layout(view)
		for _, bag in ipairs(view.bags) do
			PaintBag(view, bag)
		end
	else
		for bag in pairs(view.dirty) do
			PaintBag(view, bag)
		end
	end
	for bag in pairs(view.dirty) do
		view.dirty[bag] = nil
	end
	if view.savedChanged and view.save then
		view.savedChanged = nil
		ns.SaveInfo()
		if view.name == 'bags' then
			ns.SaveEquipped() -- (what is worn counts as in the bags)
		end
		ns.CountsChanged()
	end
	Footer(view)
end

--- A settings change: everything is laid out and painted again.
function ns.Apply()
	for _, view in pairs(views) do
		if view.window then
			for _, pool in ipairs({ view.buttons, view.ghosts }) do
				for _, list in pairs(pool) do
					for _, button in pairs(list) do
						button.apakFitted = nil
					end
				end
			end
			ns.Background(view.window)
			view.window.laidOut = nil
			if view.window:IsShown() then
				Refresh(view)
			end
		end
	end
	ns.SyncJunk()
end

--- One repaint per frame, however many events came. `bag` nil: all the bags of the windows that are shown.
local function Mark(bag)
	for _, view in pairs(views) do
		if view.window and view.window:IsShown() then
			if bag == nil then
				for _, b in ipairs(view.bags) do
					view.dirty[b] = true
				end
			else
				for _, b in ipairs(view.bags) do
					if b == bag then
						view.dirty[bag] = true
					end
				end
			end
		end
	end
	updater:Show()
end
ns.MarkDirty = Mark

local function Cooldowns()
	for _, view in pairs(views) do
		if view.window and view.window:IsShown() and not Offline(view) then
			for _, bag in ipairs(view.bags) do
				local list = view.buttons[bag]
				for slot = 1, view.counts[bag] or 0 do
					if list and list[slot] then
						Cooldown(list[slot])
					end
				end
			end
		end
	end
end

-- The windows (made when first shown) -----------------------------------------------------------------------------------

local function Place(view)
	local place = ns.db[view.name]
	view.window:ClearAllPoints()
	view.window:SetPoint(place.point, UIParent, place.point, place.x, place.y)
end

local function Save(view)
	local window = view.window
	window:StopMovingOrSizing()
	local point, _, relPoint, x, y = window:GetPoint()
	if point and relPoint then
		local place = ns.db[view.name]
		place.point, place.x, place.y = relPoint, x, y
		Place(view)
	end
end

local function AnyBagOpen()
	for _, bag in ipairs(bagList) do
		if IsBagOpen(bag) then
			return true
		end
	end
	return false
end

local EVENTS = {
	bags = { 'BAG_UPDATE', 'BAG_UPDATE_COOLDOWN', 'ITEM_LOCK_CHANGED', 'PLAYER_MONEY', 'INVENTORY_SEARCH_UPDATE', 'GET_ITEM_INFO_RECEIVED' },
	bank = { 'BAG_UPDATE', 'BAG_UPDATE_COOLDOWN', 'ITEM_LOCK_CHANGED', 'INVENTORY_SEARCH_UPDATE', 'PLAYERBANKSLOTS_CHANGED',
		'PLAYERBANKBAGSLOTS_CHANGED', 'PLAYERREAGENTBANKSLOTS_CHANGED', 'REAGENTBANK_PURCHASED', 'GET_ITEM_INFO_RECEIVED' },
}

-- The row of the bank's own bags (the game's buttons, moved into the bank window): a click on one puts a bag in it, or buys it.
local function BankBagButtons()
	for i = 1, NUM_BANK do
		local button = _G['BankFrameBag' .. i]
		if button then
			if BankFrameItemButton_Update then
				BankFrameItemButton_Update(button)
			end
		end
	end
	if UpdateBagSlotStatus then
		UpdateBagSlotStatus()
	end
end

-- The characters: a click on the title lists them (this one first), a click on one shows what it saved (read only).
local menuFrame
local function CharMenu(view, owner)
	local all = view.name == 'bags' and ns.store.bags or ns.store.bank
	local me = ns.CharKey()
	local _, myRealm = me:match('^(.-) %- (.+)$')
	local seen, rows = { [me] = true }, {}
	for key in pairs(all) do
		if not seen[key] and key:match('^(.-) %- (.+)$') then
			seen[key] = true
			rows[#rows + 1] = key
		end
	end
	table.sort(rows, function(a, b)
		local na, ra = a:match('^(.-) %- (.+)$')
		local nb, rb = b:match('^(.-) %- (.+)$')
		if (ra == myRealm) ~= (rb == myRealm) then
			return ra == myRealm
		end
		if ra ~= rb then
			return ra < rb
		end
		return na < nb
	end)
	menuFrame = menuFrame or CreateFrame('Frame', 'ApakUIOneBagMenu', UIParent, 'UIDropDownMenuTemplate')
	local function Item(key)
		local name, realm = key:match('^(.-) %- (.+)$')
		local info = ns.store.chars[key]
		local color = info and info.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.class]
		local text = name .. (realm ~= myRealm and (' - ' .. realm) or '')
		if color then
			text = string.format('|cff%02x%02x%02x', math.floor(color.r * 255 + 0.5), math.floor(color.g * 255 + 0.5), math.floor(color.b * 255 + 0.5)) .. text .. '|r'
		end
		return { text = text, notCheckable = true, func = function()
			view.char = key ~= me and key or nil
			view.window.laidOut = nil
			Refresh(view)
		end }
	end
	local list = { Item(me) }
	for _, key in ipairs(rows) do
		list[#list + 1] = Item(key)
	end
	EasyMenu(list, menuFrame, 'cursor', 0, 0, 'MENU')
end

--- The window's background and outline: a filled rectangle with rounded or cut corners and a thin line (settings `frameCornerStyle`, `frameCornerSize`).
function ns.Background(window)
	local style = ns.db.frameCornerStyle == 'bevel' and 'bevel' or 'radius'
	local n = Shapes.Whole(ns.db.frameCornerSize or 3)
	window.fill:Set(window, style, n, BACK, 0.92)
	window.line:Set(window, style, n, 1)
	window.line:SetColor(ns.FRAME_LINE)
end

local function NewWindow(view)
	local name = view.name == 'bags' and 'ApakUIOneBag' or 'ApakUIOneBagBank'
	local window = CreateFrame('Frame', name, UIParent)
	view.window = window
	window:Hide() -- (frames start shown: hidden now, before any OnHide exists, so nothing closes the bags)
	window:SetFrameStrata('MEDIUM')
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window.fill = Shapes.Fill(window, 'BACKGROUND', 0)
	window.line = Shapes.Border(window, 'BORDER', 0)
	ns.Background(window)
	window:RegisterForDrag('LeftButton')
	window:SetScript('OnDragStart', function(self)
		self:StartMoving()
	end)
	window:SetScript('OnDragStop', function()
		Save(view)
	end)

	window.title = window:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
	window.title:SetPoint('TOPLEFT', PAD, -10)
	window.title:SetText(view.title)
	window.charArrow = window:CreateTexture(nil, 'OVERLAY')
	window.charArrow:SetTexture([[Interface\ChatFrame\ChatFrameExpandArrow]])
	window.charArrow:SetSize(16, 16)
	window.charArrow:SetPoint('LEFT', window.title, 'RIGHT', 2, 0)
	window.charButton = CreateFrame('Button', nil, window)
	window.charButton:SetPoint('TOPLEFT', window.title, 'TOPLEFT', -3, 3)
	window.charButton:SetPoint('BOTTOMRIGHT', window.charArrow, 'BOTTOMRIGHT', 3, -3)
	window.charButton:SetScript('OnClick', function(self)
		CharMenu(view, self)
	end)
	window.close = CreateFrame('Button', nil, window, 'UIPanelCloseButton')
	window.close:SetPoint('TOPRIGHT', 0, 0)
	window.close:SetScript('OnClick', function()
		if view.name == 'bags' then
			if CloseAllBags then
				CloseAllBags() -- (the game's, so its idea of what is open stays right; our hook then hides the window)
			end
			window:Hide()
		else
			ns.bankWanted = false
			window:Hide()
		end
	end)
	window.sort = CreateFrame('Button', nil, window, 'UIPanelButtonTemplate')
	window.sort:SetSize(44, 20)
	window.sort:SetText('Sort')
	window.sort:SetPoint('RIGHT', window.close, 'LEFT', 6, 0)
	window.sort:SetScript('OnClick', function()
		if Offline(view) then
			return -- (another character's bags, or the bank from afar: only a picture)
		end
		if view.name == 'bags' then
			ns.Sort()
		else
			ns.PrepareSort()
			SortBankBags()
			if IsReagentBankUnlocked and IsReagentBankUnlocked() and SortReagentBankBags then
				SortReagentBankBags()
			end
		end
	end)
	-- The search: the game's own (what does not match is dimmed).
	window.search = CreateFrame('EditBox', name .. 'Search', window, 'InputBoxTemplate')
	window.search:SetHeight(18)
	window.search:SetPoint('TOPLEFT', PAD + 6, -34)
	window.search:SetPoint('TOPRIGHT', -PAD, -34)
	window.search:SetAutoFocus(false)
	window.search:SetScript('OnTextChanged', function(self)
		SetItemSearch(self:GetText())
	end)
	window.search:SetScript('OnEscapePressed', function(self)
		self:SetText('')
		self:ClearFocus()
	end)
	window.search:SetScript('OnEnterPressed', function(self)
		self:ClearFocus()
	end)
	window.free = window:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
	window.free:SetPoint('BOTTOMLEFT', PAD, 10)
	if view.name == 'bags' then
		-- The bank, from anywhere: what it held the last time you were there.
		window.bankButton = CreateFrame('Button', nil, window, 'UIPanelButtonTemplate')
		window.bankButton:SetSize(44, 20)
		window.bankButton:SetText('Bank')
		window.bankButton:SetPoint('RIGHT', window.sort, 'LEFT', -2, 0)
		ns.CreateFindButton(window, window.bankButton) -- (the magnifier: find an item on all the characters)
		window.bankButton:SetScript('OnClick', function()
			if views.bank.window and views.bank.window:IsShown() then
				ns.bankWanted = false
			else
				ns.bankWanted = true
				views.bank.char = nil
			end
			ns.Sync()
		end)
		window.money = window:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
		window.money:SetPoint('BOTTOMRIGHT', -PAD, 10)
		-- the gold of all the characters, in a tooltip
		local over = CreateFrame('Button', nil, window)
		over:SetPoint('TOPLEFT', window.money, 'TOPLEFT', -2, 2)
		over:SetPoint('BOTTOMRIGHT', window.money, 'BOTTOMRIGHT', 2, -2)
		over:SetScript('OnEnter', function(self)
			ns.ShowMoneyTooltip(self)
		end)
		over:SetScript('OnLeave', function()
			GameTooltip:Hide()
		end)
	else
		-- The bank's bags, and the reagent bank's button.
		local row = CreateFrame('Frame', nil, window)
		row:SetSize(NUM_BANK * 26, 24)
		row:SetPoint('BOTTOMLEFT', PAD, 26)
		window.bankRow = row
		for i = 1, NUM_BANK do
			local slot = _G['BankFrameBag' .. i]
			if slot then
				slot:SetParent(row)
				slot:ClearAllPoints()
				slot:SetPoint('LEFT', row, 'LEFT', (i - 1) * 26, 0)
				slot:SetScale(0.7)
				slot:Show()
			end
		end
		window.reagents = CreateFrame('Button', nil, window, 'UIPanelButtonTemplate')
		window.reagents:SetSize(120, 20)
		window.reagents:SetPoint('BOTTOMRIGHT', -PAD, 8)
		window.reagents:SetScript('OnClick', function()
			if IsReagentBankUnlocked and not IsReagentBankUnlocked() then
				StaticPopup_Show('CONFIRM_BUY_REAGENTBANK_TAB')
			else
				DepositReagentBank()
			end
		end)
	end

	window:SetScript('OnShow', function()
		for _, event in ipairs(EVENTS[view.name]) do
			window:RegisterEvent(event)
		end
		if view.name == 'bank' then
			local unlocked = IsReagentBankUnlocked and IsReagentBankUnlocked()
			window.reagents:SetText(unlocked and 'Deposit reagents' or 'Buy reagent bank')
			BankBagButtons()
		end
		window.laidOut = nil -- (what happened while it was hidden was not heard: everything is read again)
		view.shown = nil
		Refresh(view)
	end)
	window:SetScript('OnHide', function()
		for _, event in ipairs(EVENTS[view.name]) do
			window:UnregisterEvent(event)
		end
		window.search:SetText('')
		SetItemSearch('')
		view.char = nil -- (it opens on this character again)
		if view.name == 'bags' then
			if AnyBagOpen() and CloseAllBags then
				CloseAllBags()
			end
			if ns.BagButtons then
				ns.BagButtons()
			end
		else
			ns.bankWanted = false
			if ns.atBank and CloseBankFrame then
				CloseBankFrame()
			end
		end
	end)
	window:SetScript('OnEvent', function(_, event, arg1)
		if event == 'BAG_UPDATE' or event == 'ITEM_LOCK_CHANGED' then
			Mark(arg1)
		elseif event == 'BAG_UPDATE_COOLDOWN' then
			Cooldowns()
		elseif event == 'GET_ITEM_INFO_RECEIVED' then
			if view.waiting then
				view.waiting = nil
				window.laidOut = nil
				updater:Show()
			end
		elseif event == 'PLAYER_MONEY' then
			ns.SaveInfo()
			Footer(view)
		elseif event == 'PLAYERBANKSLOTS_CHANGED' then
			Mark(BANK)
		elseif event == 'PLAYERBANKBAGSLOTS_CHANGED' then
			for bag = NUM_BAGS + 1, NUM_BAGS + NUM_BANK do
				Mark(bag)
			end
			BankBagButtons()
		elseif event == 'PLAYERREAGENTBANKSLOTS_CHANGED' or event == 'REAGENTBANK_PURCHASED' then
			Mark(REAGENT)
			if view.name == 'bank' then
				window.reagents:SetText((IsReagentBankUnlocked and IsReagentBankUnlocked()) and 'Deposit reagents' or 'Buy reagent bank')
			end
		else
			Mark(nil) -- the search changed: every slot is painted again
		end
	end)
	tinsert(UISpecialFrames, name) -- (Escape closes it)
	Place(view)
	return window
end

updater = CreateFrame('Frame')
updater:Hide()
updater:SetScript('OnUpdate', function(self)
	self:Hide()
	for _, view in pairs(views) do
		if view.window and view.window:IsShown() then
			Refresh(view)
		end
	end
end)

-- Following the game's bags ---------------------------------------------------------------------------------------------

-- The game's bag frames go where they cannot be seen (they are not protected); the bank's bags go back on the screen.
local hidden = CreateFrame('Frame')
hidden:Hide()
for index = 1, NUM_CONTAINER_FRAMES or 13 do
	local frame = _G['ContainerFrame' .. index]
	if frame then
		frame:SetParent(hidden)
	end
end
if _G.ContainerFrame_GenerateFrame then
	hooksecurefunc('ContainerFrame_GenerateFrame', function(frame, _, id)
		if frame and id then
			frame:SetParent(id <= NUM_BAGS and hidden or UIParent)
		end
	end)
end

--- The game's backpack button and bag slot buttons glow while their bag is open (the game does it in its own frames' OnShow /
-- OnHide, which never run here).
local function BagButtons()
	-- Lit only while OUR window is up as well: closing it with Escape hides it before the game's idea of "open" has
	-- caught up, and the buttons stayed lit.
	local shown = views.bags.window and views.bags.window:IsShown()
	local pack = _G.MainMenuBarBackpackButton
	if pack and pack.SetChecked then
		pack:SetChecked(shown and IsBagOpen(0) and true or false)
	end
	for bag = 1, NUM_BAGS do
		local button = _G['CharacterBag' .. (bag - 1) .. 'Slot']
		if button and button.SetChecked then
			button:SetChecked(shown and IsBagOpen(bag) and true or false)
		end
	end
end

-- Once more a moment later: whatever the game lights or clears while closing is settled by then.
local settling
local function Settle()
	if settling or not C_Timer then
		return
	end
	settling = true
	C_Timer.After(0.05, function()
		settling = nil
		BagButtons()
	end)
end
ns.BagButtons = function()
	BagButtons()
	Settle()
end

local function SetShown(view, want)
	if want and not view.window then
		NewWindow(view)
	end
	local window = view.window
	if window then
		if want and not window:IsShown() then
			window:Show()
		elseif not want and window:IsShown() then
			window:Hide()
		end
	end
end

--- Shows or hides the windows: the bags follow the game's, the bank is shown at the bank.
function ns.Sync()
	if ns.muteSync then
		return -- (a right-click on a bag button is being undone: see BagTools.lua)
	end
	SetShown(views.bags, AnyBagOpen())
	SetShown(views.bank, ns.bankWanted and true or false)
	BagButtons() -- (after the window: they follow it)
	Settle()
end

for _, name in ipairs({ 'ToggleBackpack', 'ToggleAllBags', 'OpenAllBags', 'CloseAllBags', 'ToggleBag', 'OpenBag', 'CloseBag',
	'OpenBackpack', 'CloseBackpack' }) do
	if _G[name] then
		hooksecurefunc(name, ns.Sync)
	end
end

-- The bank: the game's frames ignore their events; our window opens in their place.
if _G.BankFrame then
	BankFrame:UnregisterAllEvents()
end
if _G.ReagentBankFrame then
	ReagentBankFrame:UnregisterAllEvents()
end

-- Grey items: a vendor opens, they are sold (if the setting says so). The event is only listened to while it is on.
local function SellJunk()
	if not ns.db.autoSellJunk then
		return
	end
	for bag = 0, NUM_BAGS do
		for slot = 1, GetContainerNumSlots(bag) do
			if not (MerchantFrame and MerchantFrame:IsShown()) then
				return
			end
			local texture, _, _, quality, _, _, _, _, noValue = GetContainerItemInfo(bag, slot)
			if texture and quality == 0 and not noValue then
				UseContainerItem(bag, slot)
			end
		end
	end
end
ns.SellJunk = SellJunk

local events = CreateFrame('Frame')
ns.events = events
events:RegisterEvent('BANKFRAME_OPENED')
events:RegisterEvent('BANKFRAME_CLOSED')
events:SetScript('OnEvent', function(_, event)
	if event == 'BANKFRAME_OPENED' then
		ns.atBank, ns.bankWanted = true, true
		views.bank.char = nil
		if OpenAllBags then
			OpenAllBags() -- (the game's: the bags open with the bank, as they always did)
		end
		ns.Sync()
	elseif event == 'BANKFRAME_CLOSED' then
		ns.atBank, ns.bankWanted = false, false
		ns.Sync()
	else
		SellJunk()
	end
end)

function ns.SyncJunk()
	if ns.db.autoSellJunk then
		events:RegisterEvent('MERCHANT_SHOW')
	else
		events:UnregisterEvent('MERCHANT_SHOW')
	end
end

-- Another profile has its own settings.
Core:OnProfileChanged(function()
	ns.db = Core:GetModuleDB('OneBag', ns.Defaults)
	for _, view in pairs(views) do
		if view.window then
			Place(view)
		end
	end
	ns.Apply()
end)

ns.SyncJunk()
ns.Sync()
