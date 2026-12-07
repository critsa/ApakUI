--[[ Taking over from the game's own bags.

The game keeps doing what it does: its bag frames still "open" and "close" (so IsBagOpen and the highlighted bag buttons
stay right), but they hang from a frame that is never shown, so nothing is seen. Our windows follow: after each of the
game's functions that opens or closes bags, ours shows if the game thinks a bag is open. The bank frame is told to
ignore its events (we open the bank ourselves), and junk is sold when a vendor opens, if the setting says so. --]]

local _, ns = ...

local views = ns.views

-- The game's bag frames go where they cannot be seen. (They are not protected.)
local hidden = CreateFrame('Frame')
hidden:Hide()
for index = 1, NUM_CONTAINER_FRAMES or 13 do
	local frame = _G['ContainerFrame' .. index]
	if frame then
		frame:SetParent(hidden)
	end
end

local function AnyBagOpen()
	for bag = 0, NUM_BAG_SLOTS or 4 do
		if IsBagOpen(bag) then
			return true
		end
	end
	return false
end

local function SetShown(window, shown)
	if shown and not window:IsShown() then
		window:Show()
	elseif not shown and window:IsShown() then
		window:Hide()
	end
end

--- The game's backpack button and bag slot buttons glow while their bag is open. The game lights and clears them in its own bag
-- frames' OnShow / OnHide, which never run here (those frames hang from a frame that is never shown): a click lights the
-- backpack, and closing the bags with the key left it lit. So they are set from what the game says is open.
local function BagButtons()
	-- Lit only while OUR window is up as well: closing it with Escape hides it before the game's idea of "open" has
	-- caught up, and the buttons stayed lit.
	local shown = views.bags.window:IsShown()
	local pack = _G.MainMenuBarBackpackButton
	if pack and pack.SetChecked then
		pack:SetChecked(shown and IsBagOpen(0) and true or false)
	end
	for bag = 1, NUM_BAG_SLOTS or 4 do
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

--- Shows or hides the windows: they follow the game's bags, the bank, and the unlock window.
function ns.Sync()
	if ns.muteSync then
		return -- (a right-click on a bag button is being undone: see BagTools.lua)
	end
	-- (unlocking the frames does not open them: the windows can be dragged by their background any time they are open)
	SetShown(views.bags.window, AnyBagOpen())
	SetShown(views.bank.window, ns.bankWanted)
	ns.SetDraggable(views.bags, ns.unlocked)
	ns.SetDraggable(views.bank, ns.unlocked)
	BagButtons() -- (after the window: they follow it)
	Settle()
end

--- The close button, and the Escape key, of a window.
function ns.CloseWindow(view)
	if view == views.bags then
		if CloseAllBags then
			CloseAllBags() -- (the game's, so its idea of what is open stays right; our hook then hides the window)
		end
		SetShown(view.window, false)
	else
		ns.bankWanted = false
		SetShown(view.window, false)
	end
end

--- A window was hidden (by anything): the game's bags and the bank interaction are closed with it.
function ns.WindowHidden(view)
	if view == views.bags then
		if AnyBagOpen() and CloseAllBags and not ns.unlocked then
			CloseAllBags()
		end
		BagButtons()
		Settle()
	else
		ns.bankWanted = false
		if ns.atBank and CloseBankFrame and not ns.unlocked then
			CloseBankFrame()
		end
	end
end

for _, name in ipairs({ 'ToggleBackpack', 'ToggleAllBags', 'OpenAllBags', 'CloseAllBags', 'ToggleBag', 'OpenBag', 'CloseBag',
	'OpenBackpack', 'CloseBackpack' }) do
	if _G[name] then
		hooksecurefunc(name, ns.Sync)
	end
end

-- The bank: the game's frame ignores its events; the bank window opens in its place.
if _G.BankFrame then
	BankFrame:UnregisterAllEvents()
end
if _G.ReagentBankFrame then
	ReagentBankFrame:UnregisterAllEvents()
end

-- Junk: a vendor opens, the grey items are sold (except the ones you moved somewhere else by hand).
local function SellJunk()
	if not ns.db.autoSellJunk then
		return
	end
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for slot = 1, GetContainerNumSlots(bag) do
			if not (MerchantFrame and MerchantFrame:IsShown()) then
				return
			end
			local texture, _, _, quality, _, _, _, _, noValue, itemID = GetContainerItemInfo(bag, slot)
			if texture and quality == 0 and not noValue then
				itemID = itemID or GetContainerItemID(bag, slot)
				-- (an item you moved by hand into another section, or into Inventory, is kept)
				local hand = itemID and ns.store.assign[itemID]
				if itemID and (not hand or hand == 'trash' or hand == 'cleanup') then
					UseContainerItem(bag, slot)
				end
			end
		end
	end
end
ns.SellJunk = SellJunk

local events = CreateFrame('Frame')
for _, event in ipairs({ 'BANKFRAME_OPENED', 'BANKFRAME_CLOSED', 'MERCHANT_SHOW' }) do
	events:RegisterEvent(event)
end
events:SetScript('OnEvent', function(_, event)
	if event == 'BANKFRAME_OPENED' then
		ns.BankOpened()
		if OpenAllBags then
			OpenAllBags() -- (the game's: the bags open with the bank, as they always did)
		end
		ns.Sync()
	elseif event == 'BANKFRAME_CLOSED' then
		ns.BankClosed()
		ns.Sync()
	else
		SellJunk()
	end
end)

ns.Sync()
