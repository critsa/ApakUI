--[[ Tools for the bags themselves:

 - "Empty": a right-click on a bag's button moves everything in that bag into the free slots of the other bags, so the bag can be
   replaced (the game only lets an empty bag be replaced). For the four bags of the bar (the game's own buttons, the right-click
   used to open / close the bag: that is put back) and for the bank bags (the window below).
 - "Bank Bags": a button on the bank window that opens a small window with the seven bank bag slots: the ones bought show their
   bag, the ones not bought yet are red, and a click on one of those asks the game's question to buy it. --]]

local _, ns = ...

local views = ns.views
local bank = views.bank
local NUM_BAGS, NUM_BANK = NUM_BAG_SLOTS or 4, NUM_BANKBAGSLOTS or 7
local BANK = BANK_CONTAINER or -1

local function Say(text)
	if ApakUI and ApakUI.Print then
		ApakUI.Print(text)
	else
		print(text)
	end
end

-- Emptying a bag -----------------------------------------------------------------------------------------------------

local job
local mover = CreateFrame('Frame')
mover:Hide()

--- The bags the items of `bag` may go to: the other bags (a bank bag: the bank and the other bank bags).
local function Destinations(bag)
	local list = {}
	if bag > NUM_BAGS then
		list[#list + 1] = BANK
		for b = NUM_BAGS + 1, NUM_BAGS + NUM_BANK do
			list[#list + 1] = b
		end
	else
		for b = 0, NUM_BAGS do
			list[#list + 1] = b
		end
	end
	for i = #list, 1, -1 do
		if list[i] == bag then
			table.remove(list, i)
		end
	end
	return list
end

--- A free slot for the item (a bag of a kind only takes what is of its kind), or nil.
local function FreeSlot(item, link)
	local family = link and GetItemFamily and GetItemFamily(link) or 0
	for _, b in ipairs(item.destinations) do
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
	if job then
		return
	end
	local isBankBag = bag > NUM_BAGS
	if bag < 1 or bag > NUM_BAGS + NUM_BANK then
		return
	end
	if InCombatLockdown() then
		Say("Not in combat.")
		return
	end
	if isBankBag and not ns.atBank then
		Say('The bank must be open.')
		return
	end
	if (GetContainerNumSlots(bag) or 0) == 0 then
		return
	end
	if Count(bag) == 0 then
		Say('The bag is already empty.')
		return
	end
	job = { bag = bag, destinations = Destinations(bag), used = {}, done = {}, wait = 0 }
	mover:Show()
end

-- Over a bag: its slots light up in the window ---------------------------------------------------------------------------------

local lit = {}
--- Lights the slots that belong to a bag in the open windows (nil: puts the lights out).
function ns.HighlightBag(bag)
	for button in pairs(lit) do
		button.apakLight:Hide()
		lit[button] = nil
	end
	if not bag then
		return
	end
	for _, view in pairs(views) do
		if view.window and view.window:IsShown() and view.shown then
			for _, button in ipairs(view.shown) do
				if button.bag == bag then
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
	end
end

-- The Action Bars module draws its own backpack button (over the game's) and tells us when the mouse is on it.
ApakUI.OnBagHover = ns.HighlightBag

-- The menu of a right-click on a bag: "Empty this bag" (a click elsewhere closes it, so a stray right-click does nothing) -----------

local emptyMenu
local function OpenEmptyMenu(owner, bag)
	if not emptyMenu then
		local menu = CreateFrame('Frame', nil, UIParent)
		menu:SetFrameStrata('TOOLTIP')
		menu:SetSize(130, 26)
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
		menu.item = CreateFrame('Button', nil, menu)
		menu.item:SetPoint('TOPLEFT', 3, -3)
		menu.item:SetPoint('BOTTOMRIGHT', -3, 3)
		menu.item.text = menu.item:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
		menu.item.text:SetPoint('CENTER')
		menu.item.text:SetText('Empty this bag')
		menu.item.hover = menu.item:CreateTexture(nil, 'HIGHLIGHT')
		menu.item.hover:SetAllPoints()
		menu.item.hover:SetColorTexture(1, 1, 1, 0.12)
		menu.item:SetScript('OnClick', function()
			menu:Hide()
			ns.EmptyBag(menu.bag)
		end)
		emptyMenu = menu
	end
	emptyMenu.bag = bag
	emptyMenu:SetScale(owner:GetEffectiveScale() / UIParent:GetEffectiveScale())
	emptyMenu:ClearAllPoints()
	emptyMenu:SetPoint('TOPLEFT', owner, 'BOTTOMLEFT', 0, -2)
	emptyMenu.catcher:Show()
	emptyMenu:Show()
end

-- The four bags of the bar: right-click = Empty -----------------------------------------------------------------------

-- The free slots of each bag, as a number on top of its button (the four bags of the bar here, the bank bags in their window).
local function FreeText(parent)
	local text = parent:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
	text:SetPoint('TOP', parent, 'TOP', 0, -2)
	text:SetJustifyH('CENTER')
	return text
end

local function ShowFree(text, bag)
	local slots = GetContainerNumSlots(bag) or 0
	if slots > 0 then
		local free = GetContainerNumFreeSlots(bag) or 0
		text:SetText(free)
		text:SetTextColor(free == 0 and 1 or 0.6, free == 0 and 0.3 or 1, free == 0 and 0.3 or 0.6)
	else
		text:SetText('')
	end
end

local function RefreshBarFree()
	for i = 0, NUM_BAGS - 1 do
		local button = _G['CharacterBag' .. i .. 'Slot']
		if button then
			if not button.apakFree then
				button.apakFree = FreeText(button)
			end
			ShowFree(button.apakFree, i + 1)
		end
	end
end

local function HookBagButtons()
	for i = 0, NUM_BAGS - 1 do
		local button = _G['CharacterBag' .. i .. 'Slot']
		if button and not button.apakEmpty then
			button.apakEmpty = true
			local bag, wasOpen = i + 1, false
			button:RegisterForClicks('AnyUp')
			-- The game opens / closes the bag on any click: put it back, then empty.
			button:HookScript('PreClick', function(_, mouse)
				if mouse == 'RightButton' then
					wasOpen = IsBagOpen(bag) and true or false
					ns.muteSync = true
				end
			end)
			button:HookScript('PostClick', function(button, mouse)
				if mouse ~= 'RightButton' then
					return
				end
				if (IsBagOpen(bag) and true or false) ~= wasOpen and ToggleBag then
					ToggleBag(bag)
				end
				ns.muteSync = nil
				ns.Sync()
				if not CursorHasItem() then
					OpenEmptyMenu(button, bag)
				end
			end)
			button:HookScript('OnLeave', function()
				ns.HighlightBag(nil)
			end)
			button:HookScript('OnEnter', function()
				ns.HighlightBag(bag)
				if GameTooltip:IsOwned(button) then
					GameTooltip:AddLine('Right-click: menu (empty this bag)', 0.7, 0.7, 0.7)
					GameTooltip:Show()
				end
			end)
		end
	end
end
HookBagButtons()
-- (the backpack too: its slots are bag 0)
if _G.MainMenuBarBackpackButton then
	MainMenuBarBackpackButton:HookScript('OnEnter', function()
		ns.HighlightBag(0)
	end)
	MainMenuBarBackpackButton:HookScript('OnLeave', function()
		ns.HighlightBag(nil)
	end)
end

-- The bank bags window ------------------------------------------------------------------------------------------------

local window = bank.window
local SLOT, GAP, PAD = 36, 6, 10
local EMPTY_BAG = [[Interface\PaperDoll\UI-PaperDoll-Slot-Bag]]

local panel = CreateFrame('Frame', nil, window)
panel:SetFrameStrata('DIALOG')
panel:SetSize(NUM_BANK * SLOT + (NUM_BANK - 1) * GAP + 2 * PAD, SLOT + 2 * PAD + 16)
panel:SetPoint('TOPLEFT', window, 'BOTTOMLEFT', 0, -4) -- (under the bank window, not over its slots)
panel:EnableMouse(true) -- (a click on it does not fall through to the window)
panel:Hide()
panel.edge = panel:CreateTexture(nil, 'BACKGROUND')
panel.edge:SetPoint('TOPLEFT', -1, 1)
panel.edge:SetPoint('BOTTOMRIGHT', 1, -1)
panel.edge:SetColorTexture(0.35, 0.35, 0.4, 0.9)
panel.back = panel:CreateTexture(nil, 'BORDER')
panel.back:SetAllPoints()
panel.back:SetColorTexture(0.03, 0.03, 0.05, 0.98)
panel.title = panel:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
panel.title:SetPoint('TOPLEFT', PAD, -6)
panel.title:SetText('Bank Bags')
panel.hint = panel:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
panel.hint:SetPoint('TOPRIGHT', -PAD, -6)
panel.hint:SetText('right-click: menu')

local function InvSlot(i)
	return BankButtonIDToInvSlotID(i, 1)
end

local function Bought(i)
	return i <= (GetNumBankSlots() or 0)
end

local function Buy()
	-- (the question reads the price from here: the game's own bank frame sets it, but it never opens; see Bank.lua)
	if _G.BankFrame and GetBankSlotCost and GetNumBankSlots then
		BankFrame.nextSlotCost = GetBankSlotCost(GetNumBankSlots())
	end
	StaticPopup_Show('CONFIRM_BUY_BANK_SLOT')
end

local slots = {}
local function Refresh()
	for i, button in ipairs(slots) do
		ShowFree(button.free, NUM_BAGS + i)
		local bought = Bought(i)
		local texture = bought and GetInventoryItemTexture('player', InvSlot(i)) or nil
		button.icon:SetTexture(texture or EMPTY_BAG)
		button.icon:SetDesaturated(not bought)
		button.red:SetShown(not bought)
	end
end

for i = 1, NUM_BANK do
	local button = CreateFrame('Button', nil, panel)
	button:SetSize(SLOT, SLOT)
	button:SetPoint('TOPLEFT', PAD + (i - 1) * (SLOT + GAP), -(PAD + 12))
	button:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	button:RegisterForDrag('LeftButton')
	button.edge = button:CreateTexture(nil, 'BACKGROUND')
	button.edge:SetAllPoints()
	button.edge:SetColorTexture(0.4, 0.4, 0.45)
	button.back = button:CreateTexture(nil, 'BORDER')
	button.back:SetPoint('TOPLEFT', 1, -1)
	button.back:SetPoint('BOTTOMRIGHT', -1, 1)
	button.back:SetColorTexture(0.05, 0.05, 0.07)
	button.icon = button:CreateTexture(nil, 'ARTWORK')
	button.icon:SetPoint('TOPLEFT', 3, -3)
	button.icon:SetPoint('BOTTOMRIGHT', -3, 3)
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	button.free = FreeText(button)
	button.red = button:CreateTexture(nil, 'OVERLAY') -- (not bought yet)
	button.red:SetPoint('TOPLEFT', 1, -1)
	button.red:SetPoint('BOTTOMRIGHT', -1, 1)
	button.red:SetColorTexture(1, 0.1, 0.1, 0.4)
	button.hover = button:CreateTexture(nil, 'HIGHLIGHT')
	button.hover:SetAllPoints()
	button.hover:SetColorTexture(1, 1, 1, 0.15)
	button:SetScript('OnClick', function(button, mouse)
		if not Bought(i) then
			Buy()
		elseif mouse == 'RightButton' then
			OpenEmptyMenu(button, NUM_BAGS + i)
		elseif CursorHasItem() then
			PutItemInBag(InvSlot(i))
		else
			PickupBagFromSlot(InvSlot(i))
		end
	end)
	button:SetScript('OnDragStart', function()
		if Bought(i) then
			PickupBagFromSlot(InvSlot(i))
		end
	end)
	button:SetScript('OnReceiveDrag', function()
		if Bought(i) then
			PutItemInBag(InvSlot(i))
		end
	end)
	button:SetScript('OnEnter', function(self)
		ns.HighlightBag(NUM_BAGS + i)
		GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
		if not Bought(i) then
			GameTooltip:SetText('Bank slot not bought')
			GameTooltip:AddLine('Click to buy it', 0.7, 0.7, 0.7)
			if GetBankSlotCost and GetCoinTextureString then
				GameTooltip:AddLine('Price: ' .. GetCoinTextureString(GetBankSlotCost(GetNumBankSlots()) or 0), 1, 1, 1)
			end
		elseif GetInventoryItemTexture('player', InvSlot(i)) then
			GameTooltip:SetInventoryItem('player', InvSlot(i))
			GameTooltip:AddLine('Right-click: menu (empty this bag)', 0.7, 0.7, 0.7)
		else
			GameTooltip:SetText('Empty bank bag slot')
		end
		GameTooltip:Show()
	end)
	button:SetScript('OnLeave', function()
		ns.HighlightBag(nil)
		GameTooltip:Hide()
	end)
	slots[i] = button
end

panel:SetScript('OnShow', Refresh)
local events = CreateFrame('Frame')
for _, event in ipairs({ 'PLAYERBANKBAGSLOTS_CHANGED', 'BANKFRAME_OPENED', 'BAG_UPDATE', 'PLAYER_ENTERING_WORLD' }) do
	events:RegisterEvent(event)
end
events:SetScript('OnEvent', function()
	RefreshBarFree()
	if panel:IsShown() then
		Refresh()
	end
end)
RefreshBarFree()

-- The button on the bank window (it sits left of the close button); only at the bank, where the bags can be changed.
window.bagsButton = CreateFrame('Button', nil, window, 'UIPanelButtonTemplate')
window.bagsButton:SetSize(80, 20)
window.bagsButton:SetText('Bank Bags')
window.bagsButton:SetPoint('RIGHT', window.close, 'LEFT', 0, 0)
window.bagsButton:SetScript('OnClick', function()
	panel:SetShown(not panel:IsShown())
end)

hooksecurefunc(ns, 'UpdateView', function(view)
	if view == bank then
		window.bagsButton:SetShown(not bank.offline)
		if bank.offline then
			panel:Hide()
		end
	end
end)

ns.bankBagsPanel = panel
