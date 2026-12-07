--[[ The windows: the bags and the bank.

One window per view: a title, the buttons (Bank, Arrange), a search box, the sections, and at the bottom the free slots and
the money. They are plain frames; only the item buttons inside are the game's. While the unit frames are unlocked the
windows show and drag; their place is saved as a point of the screen. --]]

local _, ns = ...
local Core = ApakUI

local PAD, TOP, BOTTOM = ns.CHROME.pad, ns.CHROME.top, ns.CHROME.bottom
local MIN_WIDTH = 360 -- (the top line: the character, Clear new, the magnifier, Bank, Arrange and the close button)

local function Button(parent, text, width)
	local button = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
	button:SetSize(width, 20)
	button:SetText(text)
	return button
end

local function Place(view)
	local window = view.window
	local place = view.name == 'bags' and ns.db.bags or ns.db.bank
	local scale = select(5, ns.Metrics(view))
	scale = scale > 0 and scale or 1
	window:SetScale(scale)
	window:ClearAllPoints()
	window:SetPoint(place.point, UIParent, place.point, place.x / scale, place.y / scale)
end
ns.PlaceWindow = Place

--- Saves where the window is, as the place of its bottom right corner (the origin of the sections: it grows up and to the
-- left from there), and hangs it from there.
local function Anchor(view)
	local window = view.window
	local right, bottom = window:GetRight(), window:GetBottom()
	if not (right and bottom) then
		return
	end
	local place = view.name == 'bags' and ns.db.bags or ns.db.bank
	local scale = window:GetScale()
	place.point = 'BOTTOMRIGHT'
	place.x, place.y = right * scale - UIParent:GetWidth(), bottom * scale
	Place(view)
end

-- Free and total slots of a view's bags.
local function Slots(view)
	local free, total = 0, 0
	for _, bag in ipairs(view.bags) do
		if bag ~= REAGENTBANK_CONTAINER then
			free = free + (GetContainerNumFreeSlots(bag) or 0)
			total = total + (GetContainerNumSlots(bag) or 0)
		end
	end
	return free, total
end

local function Extras(view)
	local window = view.window
	if view.offline then
		window.free:SetText('|cff999999' .. (ns.OfflineName(view) or 'Bank') .. ' (saved)|r')
	else
		local free, total = Slots(view)
		window.free:SetText(free .. ' / ' .. total .. ' free')
	end
	if window.money then
		local money = GetMoney()
		if view.char then
			money = ns.store.chars[view.char] and ns.store.chars[view.char].money or 0 -- (the money the character had)
		end
		window.money:SetText(GetCoinTextureString and GetCoinTextureString(money) or tostring(money))
	end
	if window.clearNew then
		window.clearNew:SetShown(ns.HasFresh() and not view.offline)
	end
end

--- Brings a window up to date and lays it out: reads what changed, paints it, places the sections, sizes the window.
function ns.UpdateView(view)
	local changed = ns.Refresh(view)
	if changed then
		ns.PaintView(view)
	end
	if changed or view.relayout then
		view.relayout = nil
		local width, height = ns.Layout(view)
		local window = view.window
		window:SetSize(math.max(MIN_WIDTH, width + 2 * PAD), height + TOP + BOTTOM)
		window.content:SetSize(math.max(1, width), math.max(1, height))
		local place = view.name == 'bags' and ns.db.bags or ns.db.bank
		if place.point ~= 'BOTTOMRIGHT' then
			Anchor(view) -- (a place saved from another point: the same spot, told from the bottom right corner)
		end
	end
	Extras(view)
end

-- Ctrl + right-click on an item: which section it belongs to ---------------------------------------------------------

local menuFrame
local function OpenMenu(button)
	local entry = button.entry
	if not entry or entry.empty then
		return
	end
	menuFrame = menuFrame or CreateFrame('Frame', 'ApakUIBagsMenu', UIParent, 'UIDropDownMenuTemplate')
	local itemID = entry.itemID
	local list = { { text = GetItemInfo(itemID) or ('Item ' .. itemID), isTitle = true, notCheckable = true } }
	-- (not the "Equipment Sets" section: the game says which set an item is in)
	for _, section in ipairs(ns.db.sections) do
		local rule = section.rule ~= 'sets' and ns.RULES[section.rule]
		if rule then
			list[#list + 1] = { text = 'Move to: ' .. rule.name, notCheckable = true, func = function()
				ns.Assign(itemID, rule.key)
				ns.Regroup()
			end }
		end
	end
	list[#list + 1] = { text = 'Move to: Inventory', notCheckable = true, func = function()
		ns.Assign(itemID, 'inventory')
		ns.Regroup()
	end }
	list[#list + 1] = { text = 'Not new any more', notCheckable = true, func = function()
		ns.Assign(itemID, 'known')
		ns.Regroup()
	end }
	list[#list + 1] = { text = 'Back to automatic', notCheckable = true, func = function()
		ns.store.assign[itemID] = nil
		ns.Regroup()
	end }
	EasyMenu(list, menuFrame, 'cursor', 0, 0, 'MENU')
end

function ns.SlotClick(button, mouse)
	if mouse == 'RightButton' and IsControlKeyDown() then
		OpenMenu(button)
	end
end

-- The window ------------------------------------------------------------------------------------------------------

local function Save(view)
	view.window:StopMovingOrSizing()
	Anchor(view)
	if ns.OnDropped then
		ns.OnDropped()
	end
end

--- The background and the outline of a window (settings `bgColor`, `bgAlpha`, `frameCornerStyle`, `frameCornerSize`).
local function Background(window)
	local style = ns.db.frameCornerStyle == 'bevel' and 'bevel' or 'radius'
	local n = ns.Shapes.Whole(ns.db.frameCornerSize or 3)
	window.fill:Set(window, style, n, ns.db.bgColor, ns.db.bgAlpha)
	window.line:Set(window, style, n, 1)
	window.line:SetColor(ns.FRAME_LINE)
end

--- The window's panel: a filled rectangle with rounded or cut corners and a thin outline (Shapes.lua).
local function Panel(window)
	window.fill = ns.Shapes.Fill(window, 'BACKGROUND', 0)
	window.line = ns.Shapes.Border(window, 'BORDER', 0)
	Background(window)
end

local function NewWindow(view, name, title)
	local window = CreateFrame('Frame', name, UIParent)
	window:SetFrameStrata('HIGH')
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag('LeftButton') -- (always movable: drag the background or the title)
	window:SetScript('OnDragStart', window.StartMoving)
	window:SetScript('OnDragStop', function()
		Save(view)
	end)
	window:Hide()
	view.window = window
	Panel(window)

	-- The top line: the character (a click on it lists the other ones), then from the right: close, Arrange (bags), Bank.
	window.title = window:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
	window.title:SetPoint('TOPLEFT', PAD, -10)
	window.title:SetText(title)
	window.charArrow = window:CreateTexture(nil, 'OVERLAY')
	window.charArrow:SetTexture([[Interface\ChatFrame\ChatFrameExpandArrow]])
	window.charArrow:SetSize(16, 16)
	window.charArrow:SetPoint('LEFT', window.title, 'RIGHT', 2, 0)
	window.charButton = CreateFrame('Button', nil, window)
	window.charButton:SetPoint('TOPLEFT', window.title, 'TOPLEFT', -3, 3)
	window.charButton:SetPoint('BOTTOMRIGHT', window.charArrow, 'BOTTOMRIGHT', 3, -3)
	window.charButton:SetScript('OnClick', function(self)
		ns.OpenCharMenu(view, self)
	end)
	window.charButton:SetScript('OnEnter', function()
		window.title:SetTextColor(1, 1, 1)
	end)
	window.charButton:SetScript('OnLeave', function()
		window.title:SetTextColor(1, 0.82, 0)
	end)
	window.close = CreateFrame('Button', nil, window, 'UIPanelCloseButton')
	window.close:SetPoint('TOPRIGHT', 0, 0)
	window.close:SetScript('OnClick', function()
		ns.CloseWindow(view)
	end)

	-- Arrange: drag the headers of the sections (Arrange.lua).
	window.arrange = Button(window, 'Arrange', 60)
	window.arrange:SetPoint('RIGHT', window.close, 'LEFT', 6, 0)
	window.arrange:SetScript('OnClick', function()
		ns.ToggleArrange()
	end)

	window.content = CreateFrame('Frame', nil, window)
	window.content:SetPoint('TOPRIGHT', -PAD, -TOP)
	window.content:SetSize(1, 1)

	window.free = window:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
	window.free:SetPoint('BOTTOMLEFT', PAD, 12)
	window.free:SetJustifyH('LEFT')

	-- The search box (the game's own search; the buttons dim what does not match).
	window.search = CreateFrame('EditBox', name .. 'Search', window, 'InputBoxTemplate')
	window.search:SetHeight(18)
	window.search:SetPoint('TOPLEFT', PAD + 6, -38) -- (a line of its own, right below the buttons)
	window.search:SetPoint('TOPRIGHT', -PAD, -38)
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
	window:SetScript('OnHide', function()
		if view.char then
			ns.SetViewChar(view, nil) -- (it opens on this character again)
		end
		window.search:SetText('')
		SetItemSearch('')
		ns.WindowHidden(view)
	end)
	window:SetScript('OnShow', function()
		ns.Open(view)
		ns.UpdateView(view)
	end)
	tinsert(UISpecialFrames, name) -- (Escape closes it)
	return window
end

ns.NewWindow = NewWindow

-- The characters ----------------------------------------------------------------------------------------------------

-- The list of the characters a window can show, by realm: this character (live) and the ones that saved what they hold.
local charMenu
local function CharRows(view)
	local all = view.name == 'bags' and ns.store.bags or ns.store.bank
	local me = ns.CharKey()
	local seen, byRealm, realms = {}, {}, {}
	local function Add(key)
		local name, realm = key:match('^(.-) %- (.+)$')
		if name and not seen[key] then
			seen[key] = true
			if not byRealm[realm] then
				byRealm[realm] = {}
				realms[#realms + 1] = realm
			end
			table.insert(byRealm[realm], { key = key, name = name })
		end
	end
	Add(me)
	for key in pairs(all) do
		Add(key)
	end
	local myRealm = me:match('^.- %- (.+)$')
	table.sort(realms, function(a, b)
		if (a == myRealm) ~= (b == myRealm) then
			return a == myRealm
		end
		return a < b
	end)
	local rows = {}
	for _, realm in ipairs(realms) do
		rows[#rows + 1] = { realm = realm }
		table.sort(byRealm[realm], function(a, b)
			return a.name < b.name
		end)
		for _, character in ipairs(byRealm[realm]) do
			rows[#rows + 1] = character
		end
	end
	return rows
end

--- The pop-up of the character button: realms as headings, the characters under them. A click on one shows it (read only).
function ns.OpenCharMenu(view, owner)
	if not charMenu then
		charMenu = CreateFrame('Frame', nil, UIParent)
		charMenu:SetFrameStrata('TOOLTIP')
		charMenu.edge = charMenu:CreateTexture(nil, 'BACKGROUND')
		charMenu.edge:SetPoint('TOPLEFT', -1, 1)
		charMenu.edge:SetPoint('BOTTOMRIGHT', 1, -1)
		charMenu.edge:SetColorTexture(0.35, 0.35, 0.4, 0.8)
		charMenu.back = charMenu:CreateTexture(nil, 'BORDER')
		charMenu.back:SetAllPoints()
		charMenu.back:SetColorTexture(0.04, 0.04, 0.06, 0.98)
		charMenu.catcher = CreateFrame('Button', nil, UIParent)
		charMenu.catcher:SetFrameStrata('FULLSCREEN_DIALOG')
		charMenu.catcher:SetAllPoints(UIParent)
		charMenu.catcher:RegisterForClicks('AnyUp')
		charMenu.catcher:SetScript('OnClick', function()
			charMenu:Hide()
		end)
		charMenu:SetScript('OnHide', function()
			charMenu.catcher:Hide()
		end)
		charMenu.items = {}
	end
	local rows = CharRows(view)
	local current = view.char or ns.CharKey()
	local width = 150
	for i, row in ipairs(rows) do
		local item = charMenu.items[i]
		if not item then
			item = CreateFrame('Button', nil, charMenu)
			item:SetHeight(17)
			item.text = item:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
			item.hover = item:CreateTexture(nil, 'HIGHLIGHT')
			item.hover:SetAllPoints()
			item.hover:SetColorTexture(1, 1, 1, 0.12)
			item:SetScript('OnClick', function(self)
				if self.key then
					charMenu:Hide()
					ns.SetViewChar(view, self.key)
				end
			end)
			charMenu.items[i] = item
		end
		item:ClearAllPoints()
		item:SetPoint('TOPLEFT', 4, -4 - (i - 1) * 17)
		item:SetPoint('TOPRIGHT', -4, -4 - (i - 1) * 17)
		item.text:ClearAllPoints()
		item.key = row.key
		if row.realm then
			item.text:SetPoint('LEFT', 2, 0)
			item.text:SetText(row.realm)
			item.text:SetTextColor(1, 0.82, 0)
			item.hover:Hide()
		else
			item.text:SetPoint('LEFT', 12, 0)
			item.text:SetText(row.name .. (row.key == ns.CharKey() and '  |cff999999(you)|r' or ''))
			local info = ns.store.chars[row.key]
			local color = info and info.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.class]
			if row.key == current then
				item.text:SetTextColor(0.3, 1, 0.4)
			elseif color then
				item.text:SetTextColor(color.r, color.g, color.b)
			else
				item.text:SetTextColor(1, 1, 1)
			end
			item.hover:Show()
		end
		item:Show()
		width = math.max(width, item.text:GetStringWidth() + 40)
	end
	for i = #rows + 1, #charMenu.items do
		charMenu.items[i]:Hide()
	end
	charMenu:SetSize(width, #rows * 17 + 8)
	charMenu:SetScale(view.window:GetEffectiveScale() / UIParent:GetEffectiveScale())
	charMenu:ClearAllPoints()
	charMenu:SetPoint('TOPLEFT', owner, 'BOTTOMLEFT', 0, -2)
	charMenu.catcher:Show()
	charMenu:Show()
end

-- The bags window -------------------------------------------------------------------------------------------------

local bags = ns.views.bags
local bagsWindow = NewWindow(bags, 'ApakUIBagsFrame', UnitName('player') or 'Bags')
bagsWindow.money = bagsWindow:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
bagsWindow.money:SetPoint('BOTTOMRIGHT', -PAD, 12)
-- Over the gold: the gold of every character, by realm (Counts.lua).
bagsWindow.moneyHover = CreateFrame('Frame', nil, bagsWindow)
bagsWindow.moneyHover:SetPoint('TOPLEFT', bagsWindow.money, 'TOPLEFT', -4, 4)
bagsWindow.moneyHover:SetPoint('BOTTOMRIGHT', bagsWindow.money, 'BOTTOMRIGHT', 4, -4)
bagsWindow.moneyHover:EnableMouse(true)
bagsWindow.moneyHover:SetScript('OnEnter', function(self)
	ns.ShowMoneyTooltip(self)
end)
bagsWindow.moneyHover:SetScript('OnLeave', function()
	GameTooltip:Hide()
end)
bagsWindow.bankButton = Button(bagsWindow, 'Bank', 46)
bagsWindow.bankButton:SetPoint('RIGHT', bagsWindow.arrange, 'LEFT', -4, 0)
local find = ns.CreateFindButton(bagsWindow, bagsWindow.bankButton) -- (the magnifier: find an item on all the characters)
bagsWindow.bankButton:SetScript('OnClick', function()
	ns.ToggleBank()
end)
-- "Clear new": nothing is new from now on.
bagsWindow.clearNew = Button(bagsWindow, 'Clear new', 64)
bagsWindow.clearNew:SetPoint('RIGHT', find or bagsWindow.bankButton, 'LEFT', -4, 0)
bagsWindow.clearNew:SetScript('OnClick', function()
	ns.ClearNew()
end)
local moneyEvents = CreateFrame('Frame')
moneyEvents:RegisterEvent('PLAYER_MONEY')
moneyEvents:SetScript('OnEvent', function()
	if ns.SaveMoney then
		ns.SaveMoney() -- (kept for the gold tooltip, even with the window closed)
	end
	if bagsWindow:IsShown() then
		Extras(bags)
	end
end)

-- Dragging, while the unit frames are unlocked ----------------------------------------------------------------------

function ns.SetDraggable(view, on)
	-- (the windows move any time, by dragging their background: nothing to switch)
end

--- After a setting changed (the settings window): every window reads them again.
function ns.Apply()
	if ns.MarkDirty then
		ns.MarkDirty() -- (every slot is painted again: a look setting may have changed)
	end
	for _, view in pairs(ns.views) do
		if view.window then
			Background(view.window)
			Place(view)
			view.relayout = true
			if view.window:IsShown() then
				ns.UpdateView(view)
			end
		end
	end
end

local UF = Core.UnitFrames
local function Unlocked()
	return (UF and UF.db and not UF.db.locked and UF.GroupConfig('bars')) and true or false
end
if UF and UF.SetLocked then
	hooksecurefunc(UF, 'SetLocked', function()
		ns.unlocked = Unlocked()
		ns.Sync()
	end)
	ns.unlocked = Unlocked()
end

Core:OnProfileChanged(function()
	ns.db = ns.Upgrade(Core:GetModuleDB('Bags', ns.Defaults))
	ns.Apply()
end)

ns.Apply()
