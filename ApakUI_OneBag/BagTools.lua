--[[ Tools for the bags themselves (the bag buttons of the bar: the backpack and the four bags):

 - A right-click on a bag's button opens a small menu (a click anywhere else closes it, so a stray right-click does nothing):
   "Empty this bag": moves everything in that bag into the free slots of the other bags, so the bag can be replaced (the game
   only lets an empty bag be replaced). Not for the backpack.
   "Ignore sorting": the game's own flag of a bag ("ignore this bag" when cleaning up): the Sort button leaves that bag's items
   where they are. (The game's functions for it are looked at when the menu opens: if this client has none, the item says so.)
 - Sort (the button of the window): the game's sort, in the game's order or reversed (`sortMode`: the game's own "sort right to
   left" setting, set just before the sort).
 The game opens / closes a bag on any click on its button: a right-click is put back, then the menu opens. --]]

local _, ns = ...

local views = ns.views
local NUM_BAGS = NUM_BAG_SLOTS or 4

local function Say(text)
	if ApakUI and ApakUI.Print then
		ApakUI.Print(text)
	else
		print(text)
	end
end

-- Sorting --------------------------------------------------------------------------------------------------------------

--- Before the game sorts: its order is set (bags marked "ignore" are not touched by the game's sort).
function ns.PrepareSort()
	if ns.db.sortMode == 'reverse' then
		if SetSortBagsRightToLeft then
			SetSortBagsRightToLeft(true)
		else
			Say('This client has no "sort right to left": sorting in the normal order.')
		end
	elseif SetSortBagsRightToLeft then
		SetSortBagsRightToLeft(false)
	end
end

--- The Sort button of the bags window.
function ns.Sort()
	ns.PrepareSort()
	SortBags()
end

local FLAG = LE_BAG_FILTER_FLAG_IGNORE_CLEANUP

--- Can the "ignore sorting" flag of a bag be read and set here?
local function IgnoreAvailable(bag)
	if bag == 0 then
		return GetBackpackAutosortDisabled and SetBackpackAutosortDisabled and true or false
	end
	return GetBagSlotFlag and SetBagSlotFlag and FLAG and true or false
end

local function IgnoreGet(bag)
	if bag == 0 then
		return GetBackpackAutosortDisabled() and true or false
	end
	return GetBagSlotFlag(bag, FLAG) and true or false
end

local function IgnoreSet(bag, on)
	if bag == 0 then
		SetBackpackAutosortDisabled(on)
	else
		SetBagSlotFlag(bag, FLAG, on)
	end
end
ns.IgnoreGet, ns.IgnoreSet, ns.IgnoreAvailable = IgnoreGet, IgnoreSet, IgnoreAvailable

-- Emptying a bag -----------------------------------------------------------------------------------------------------

local job
local mover = CreateFrame('Frame')
mover:Hide()

--- A free slot for the item (a bag of a kind only takes what is of its kind), or nil.
local function FreeSlot(item, link)
	local family = link and GetItemFamily and GetItemFamily(link) or 0
	for b = 0, NUM_BAGS do
		if b ~= item.bag then
			local _, bagType = GetContainerNumFreeSlots(b)
			bagType = bagType or 0
			local fits = bagType == 0 or (bit and bit.band(family or 0, bagType) ~= 0)
			if fits then
				for slot = 1, GetContainerNumSlots(b) do
					local key = b * 1000 + slot
					if not item.used[key] and not GetContainerItemID(b, slot) then
						return b, slot, key
					end
				end
			end
		end
	end
end

local function Count(bag)
	local n = 0
	for slot = 1, GetContainerNumSlots(bag) do
		if GetContainerItemID(bag, slot) then
			n = n + 1
		end
	end
	return n
end

local function Finish()
	mover:Hide()
	local left = Count(job.bag)
	if left == 0 then
		Say('The bag is empty: you can replace it.')
	else
		Say(left .. ' item(s) are still in the bag: no room for them in the other bags.')
	end
	job = nil
end

mover:SetScript('OnUpdate', function(_, elapsed)
	if not job then
		mover:Hide()
		return
	end
	job.wait = job.wait - elapsed
	if job.wait > 0 then
		return
	end
	job.wait = 0.12
	if CursorHasItem() then
		return -- (the cursor is busy: wait for it)
	end
	local bag = job.bag
	for slot = 1, GetContainerNumSlots(bag) do
		local id = GetContainerItemID(bag, slot)
		if id and not job.done[slot] then
			local _, _, locked, _, _, _, link = GetContainerItemInfo(bag, slot)
			if locked then
				return -- (the game is still moving it: next time)
			end
			job.done[slot] = true
			local toBag, toSlot, key = FreeSlot(job, link)
			if toBag then
				PickupContainerItem(bag, slot)
				PickupContainerItem(toBag, toSlot)
				if CursorHasItem() then
					ClearCursor() -- (it did not go: put back)
				else
					job.used[key] = true
				end
			end
			return -- (one item each time)
		end
	end
	Finish()
end)

--- Moves everything in a bag into the other bags.
function ns.EmptyBag(bag)
	if job or bag < 1 or bag > NUM_BAGS then
		return
	end
	if InCombatLockdown() then
		Say('Not in combat.')
		return
	end
	if (GetContainerNumSlots(bag) or 0) == 0 then
		return
	end
	if Count(bag) == 0 then
		Say('The bag is already empty.')
		return
	end
	job = { bag = bag, used = {}, done = {}, wait = 0 }
	mover:Show()
end

-- Over a bag: its slots light up in the window ---------------------------------------------------------------------------------

local lit = {}
--- Lights the slots that belong to a bag in the open window (nil: puts the lights out).
function ns.HighlightBag(bag)
	for button in pairs(lit) do
		button.apakLight:Hide()
		lit[button] = nil
	end
	local view = views.bags
	if not bag or not (view.window and view.window:IsShown()) or view.char then
		return
	end
	for _, button in pairs(view.buttons[bag] or {}) do
		if button:IsShown() then
			if not button.apakLight then
				button.apakLight = button:CreateTexture(nil, 'OVERLAY', nil, 6)
				button.apakLight:SetAllPoints()
				button.apakLight:SetColorTexture(1, 0.9, 0.4, 0.4)
			end
			button.apakLight:Show()
			lit[button] = true
		end
	end
end

-- The Action Bars module draws its own backpack button (over the game's) and tells us when the mouse is on it.
ApakUI.OnBagHover = ns.HighlightBag

-- The menu of a right-click on a bag ----------------------------------------------------------------------------------------

local menu
local function Item(parent, y, onClick)
	local item = CreateFrame('Button', nil, parent)
	item:SetPoint('TOPLEFT', 3, -y)
	item:SetPoint('TOPRIGHT', -3, -y)
	item:SetHeight(22)
	item.text = item:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
	item.text:SetPoint('LEFT', 6, 0)
	item.hover = item:CreateTexture(nil, 'HIGHLIGHT')
	item.hover:SetAllPoints()
	item.hover:SetColorTexture(1, 1, 1, 0.12)
	item:SetScript('OnClick', onClick)
	return item
end

local function OpenMenu(owner, bag)
	if not menu then
		menu = CreateFrame('Frame', nil, UIParent)
		menu:SetFrameStrata('TOOLTIP')
		menu:SetClampedToScreen(true)
		menu.edge = menu:CreateTexture(nil, 'BACKGROUND')
		menu.edge:SetPoint('TOPLEFT', -1, 1)
		menu.edge:SetPoint('BOTTOMRIGHT', 1, -1)
		menu.edge:SetColorTexture(0.35, 0.35, 0.4, 0.9)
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
		menu.empty = Item(menu, 3, function()
			menu:Hide()
			ns.EmptyBag(menu.bag)
		end)
		menu.empty.text:SetText('Empty this bag')
		menu.ignore = Item(menu, 25, function()
			menu:Hide()
			if IgnoreAvailable(menu.bag) then
				IgnoreSet(menu.bag, not IgnoreGet(menu.bag))
			end
		end)
	end
	menu.bag = bag
	-- the backpack cannot be emptied (it cannot be replaced)
	menu.empty:SetShown(bag > 0)
	menu.ignore:ClearAllPoints()
	menu.ignore:SetPoint('TOPLEFT', 3, bag > 0 and -25 or -3)
	menu.ignore:SetPoint('TOPRIGHT', -3, bag > 0 and -25 or -3)
	if IgnoreAvailable(bag) then
		menu.ignore.text:SetText((IgnoreGet(bag) and '|cff69ccf0[x]|r' or '[ ]') .. ' Ignore sorting')
	else
		menu.ignore.text:SetText('|cff808080Ignore sorting (not in this client)|r')
	end
	menu:SetSize(170, (bag > 0 and 50 or 28))
	menu:SetScale(owner:GetEffectiveScale() / UIParent:GetEffectiveScale())
	menu:ClearAllPoints()
	menu:SetPoint('TOPLEFT', owner, 'BOTTOMLEFT', 0, -2)
	menu.catcher:Show()
	menu:Show()
end
ns.OpenBagMenu = OpenMenu

-- The bag buttons of the bar: right-click = the menu -----------------------------------------------------------------------

local function Hook(button, bag, toggle)
	if not button or button.apakBagTools then
		return
	end
	button.apakBagTools = true
	local wasOpen = false
	button:RegisterForClicks('AnyUp')
	-- The game opens / closes the bag on any click: put it back, then the menu.
	button:HookScript('PreClick', function(_, mouse)
		if mouse == 'RightButton' then
			wasOpen = IsBagOpen(bag) and true or false
			ns.muteSync = true
		end
	end)
	button:HookScript('PostClick', function(self, mouse)
		if mouse ~= 'RightButton' then
			return
		end
		if (IsBagOpen(bag) and true or false) ~= wasOpen and toggle then
			toggle(bag)
		end
		ns.muteSync = nil
		ns.Sync()
		if not CursorHasItem() then
			OpenMenu(self, bag)
		end
	end)
	button:HookScript('OnEnter', function(self)
		ns.HighlightBag(bag)
		if GameTooltip:IsOwned(self) then
			GameTooltip:AddLine('Right-click: menu', 0.7, 0.7, 0.7)
			GameTooltip:Show()
		end
	end)
	button:HookScript('OnLeave', function()
		ns.HighlightBag(nil)
	end)
end

Hook(_G.MainMenuBarBackpackButton, 0, function()
	if ToggleBackpack then
		ToggleBackpack()
	end
end)
for i = 0, NUM_BAGS - 1 do
	Hook(_G['CharacterBag' .. i .. 'Slot'], i + 1, function(bag)
		if ToggleBag then
			ToggleBag(bag)
		end
	end)
end
